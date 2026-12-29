#!target darwin
mod font

import libc
import allocator as ac
import objc.core_foundation as cf

// The languages of the system's settings, from the file they are kept in: a binary property list, a dictionary with an
// array of strings for `AppleLanguages`. CoreFoundation takes 2 ms to load and 1 MB, which a program without a window
// does not need otherwise.

const SYSTEM_LANGUAGES_KEY = 'AppleLanguages'

#linkid _NSGetExecutablePath
fn sl_executable_path(ptr<u8> path, ptr<u32> size):i32

type sl_plist_t = struct {
    int data
    int len
    // The bytes of an offset and of a reference, the number of objects, and where the table of their offsets is.
    int offset_bytes
    int ref_bytes
    int objects
    int table
}

// A big-endian number of `n` bytes at `at`; -1 outside the file.
fn sl_plist_t.number(self, int at, int n):int {
    if at < 0 || n < 1 || n > 8 || at > self.len - n { return -1 }
    var v = 0
    for i in 0..n { v = v << 8 | *((self.data + at + i) as anyptr as ptr<u8>) as int }
    return v
}

// Object `number`: where its contents are, its kind (the high half of its first byte) and its count; a kind of -1 when it
// is not there.
fn sl_plist_t.object(self, int number):(int, int, int) {
    if number < 0 || number >= self.objects { return (0, -1, 0) }
    var at = self.number(self.table + number * self.offset_bytes, self.offset_bytes)
    var head = self.number(at, 1)
    if head < 0 { return (0, -1, 0) }
    var count = head & 15
    at += 1
    if count == 15 {
        // The count is a number object of its own.
        var bytes = 1 << (self.number(at, 1) & 3)
        count = self.number(at + 1, bytes)
        at += 1 + bytes
    }
    if count < 0 || count > self.len { return (0, -1, 0) }
    return (at, head >> 4, count)
}

// The text of object `number`; '' when it is not one of ASCII, as language tags are.
fn sl_plist_t.text(self, int number):string {
    var (at, kind, count) = self.object(number)
    if kind != 5 || count == 0 || at + count > self.len { return '' }
    return string.alloc(&ac.heap, (self.data + at) as anyptr, count)
}

// The strings of `key` in the dictionary that the property list is; none when there are none, or anything else is there.
pub fn system_languages_in(anyptr data, int len, string key):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    if len < 40 || libc.memcmp(data, 'bplist00'.ref(), 8) != 0 { return out }
    var p = sl_plist_t{data: data as int, len: len}
    p.offset_bytes = p.number(len - 26, 1)
    p.ref_bytes = p.number(len - 25, 1)
    p.objects = p.number(len - 24, 8)
    p.table = p.number(len - 8, 8)
    if p.table < 0 || p.objects < 0 || p.objects > len { return out }
    var (at, kind, count) = p.object(p.number(len - 16, 8))
    if kind != 13 { return out }
    for i in 0..count {
        var name = p.text(p.number(at + i * p.ref_bytes, p.ref_bytes))
        var found = name == key
        name.deinit()
        if !found { continue }
        var (list, list_kind, texts) = p.object(p.number(at + (count + i) * p.ref_bytes, p.ref_bytes))
        if list_kind != 10 { return out }
        for k in 0..texts {
            var text = p.text(p.number(list + k * p.ref_bytes, p.ref_bytes))
            if text.len() == 0 {
                out.deinit()
                return vec<string>.alloc(&ac.heap, '', 0)
            }
            out.push(text)
        }
        return out
    }
    return out
}

// ~/Library/Preferences/<name>.plist; '' without a home.
fn sl_settings_file(string name):string {
    var home = libc.getenv('HOME'.to_cstr())
    if home as anyptr == null { return '' }
    var folder = string.from_cstr(&ac.heap, home)
    var file = font_str_concat3('/Library/Preferences/', name, '.plist')
    defer {
        folder.deinit()
        file.deinit()
    }
    return font_str_concat(folder, file)
}

fn sl_exists(string path):bool { return path.len() > 0 && libc.access(path.to_cstr(), 0 as i32) == 0 as i32 }

// Whether an organization sets anything for all programs, for everyone here or for this user.
fn sl_managed():bool {
    if sl_exists('/Library/Managed Preferences/.GlobalPreferences.plist') { return true }
    var user = libc.getenv('USER'.to_cstr())
    if user as anyptr == null { return sl_exists('/Library/Managed Preferences') }
    var name = string.from_cstr(&ac.heap, user)
    var file = font_str_concat3('/Library/Managed Preferences/', name, '/.GlobalPreferences.plist')
    defer {
        name.deinit()
        file.deinit()
    }
    return sl_exists(file)
}

// Whether this process may have languages other than the user's: an application can have its own in the system's settings,
// a program can have settings of its own, and an organization can set them.
fn sl_may_differ():bool {
    [u8; 1024] path = []
    u32 size = 1024
    if sl_executable_path(&path[0], &size) != 0 as i32 { return true }
    var program = string.from_cstr(&ac.heap, &path[0] as anyptr as libc.cstr)
    var name = program.len()
    for name > 0 && program[name - 1] != 47 { name -= 1 }
    var own_name = font_str_slice(program, name, program.len())
    var own = sl_settings_file(own_name)
    own_name.deinit()
    var differs = font_str_index_of(program, '.app/', 0) >= 0 || sl_exists(own) || sl_managed()
    program.deinit()
    own.deinit()
    return differs
}

// candidates.rs user_languages (sys_locale::get_locales): the languages of the system's settings, best first, as tags such
// as `zh-Hans-CN`.
pub fn system_languages():vec<string> {
    if !sl_may_differ() {
        var settings = sl_settings_file('.GlobalPreferences')
        defer settings.deinit()
        var opened = font_read_open(settings)
        if opened.ok {
            var file = font_read_data(opened)
            font_read_close(opened)
            if file.ok {
                var languages = system_languages_in(file.bytes, file.len, SYSTEM_LANGUAGES_KEY)
                if file.kind == FONT_DATA_OWNED { libc.free(file.bytes) } else { font_read_unmap(file.bytes, file.len) }
                if languages.len() > 0 { return languages }
                languages.deinit()
            }
        }
    }
    return so_strings(cf.cf_locale_copy_preferred_languages())
}
