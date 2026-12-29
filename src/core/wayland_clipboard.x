#!target linux
mod core

import allocator as ac
import libc

// The clipboard on Wayland (wl_data_device): a program offers what it copied in some types, and sends it through a pipe to who asks.
// What it copied goes with it when it ends, unless a clipboard manager took it, as for all programs. Only the program whose window has
// the keyboard is told of copies and may copy. Clipboard managers are told of all and may always, through ext-data-control or the
// protocol of wlroots that it was made from, as in wl-clipboard: platform_native_watch_clipboard.

// What can be there.
pub const PLATFORM_CLIPBOARD_TEXT = 0
pub const PLATFORM_CLIPBOARD_PNG = 1
// The URIs of files, a line each.
pub const PLATFORM_CLIPBOARD_FILES = 2
// That it is a password, as password managers say to those that keep what was copied.
pub const PLATFORM_CLIPBOARD_SECRET = 3

const WL_TYPES = 6
// The first three are those of a text, best first: ALLOWED_MIME_TYPES of smithay-clipboard, which winit programs use.
const WL_TYPE_PNG = 3
const WL_TYPE_FILES = 4
const WL_TYPE_SECRET = 5
// How file managers told each other of copied files before text/uri-list, and some still do.
const WL_TYPE_GNOME_FILES = 'x-special/gnome-copied-files'
// How long the other program may take for its next part, before it counts as hanging.
const WL_CLIPBOARD_MS = 1000

// Something offered, by a copy or a drag: a bit for each of WL_TYPES it has.
type wl_offer_t = struct {
    u32 id
    int has
    // It came through data control, whose requests have other numbers.
    bool control
    // This program's own copy.
    bool own
}

u32 g_wl_data_manager = 0
u32 g_wl_data_device = 0
[wl_offer_t; 8] g_wl_offers = []
// The offer of the clipboard, 0 when it is empty or not told; told only while a window has the keyboard.
u32 g_wl_selection = 0
u32 g_wl_drag = 0

// Data control: its global's name in the registry, whether it is ext's, and what is there while the program watches.
u32 g_wl_control_name = 0
bool g_wl_control_ext = false
u32 g_wl_control = 0
u32 g_wl_control_device = 0
u32 g_wl_control_selection = 0
// Whether what comes now is news.
bool g_wl_control_told = false
bool g_wl_clipboard_watched = false

// What this program copied last, while it has the clipboard: which of PLATFORM_CLIPBOARD_*, and with files what they are as a text.
u32 g_wl_source = 0
bool g_wl_source_control = false
int g_wl_copied_what = 0
string g_wl_copied = ''
string g_wl_copied_text = ''

#linkid pipe2
fn wl_c_pipe2(ptr<i32> fds, i32 flags):i32
#linkid signal
fn wl_c_signal(i32 signal, anyptr handler):anyptr

fn wl_clip_type(int index):string {
    if index == 0 { return 'text/plain;charset=utf-8' }
    if index == 1 { return 'UTF8_STRING' }
    if index == 2 { return 'text/plain' }
    if index == WL_TYPE_PNG { return 'image/png' }
    if index == WL_TYPE_FILES { return 'text/uri-list' }
    return 'x-kde-passwordManagerHint'
}

fn wl_clipboard_start():void {
    if g_wl_data_manager == 0 || g_wl_seat == 0 { return }
    g_wl_data_device = wl_new_id()
    wl_call2(g_wl_data_manager, 1, g_wl_data_device, g_wl_seat)
}

fn wl_control_global(u32 name, bool ext):void {
    if g_wl_control_ext { return }
    g_wl_control_name = name
    g_wl_control_ext = ext
}

fn wl_clipboard_watch(bool on):bool {
    if !wl_ready() { return false }
    g_wl_clipboard_watched = on
    if g_wl_control_name == 0 || g_wl_seat == 0 { return false }
    if on == (g_wl_control_device != 0) { return on }
    if on {
        if g_wl_control == 0 {
            var kind = 'zwlr_data_control_manager_v1'
            if g_wl_control_ext { kind = 'ext_data_control_manager_v1' }
            g_wl_control = wl_bind_global(g_wl_control_name, kind, 1)
        }
        g_wl_control_told = false
        g_wl_control_device = wl_new_id()
        wl_call2(g_wl_control, 1, g_wl_control_device, g_wl_seat)
        // It tells at once of what was there before.
        wl_roundtrip()
        g_wl_control_told = true
    } else {
        wl_offer_drop(g_wl_control_selection)
        g_wl_control_selection = 0
        wl_call(g_wl_control_device, 1)
        g_wl_control_device = 0
    }
    wl_flush()
    return on
}

fn wl_offer_at(u32 id):ptr<wl_offer_t> {
    for var i = 0; i < 8; i += 1 {
        if g_wl_offers[i].id == id { return &g_wl_offers[i] }
    }
    return null
}

fn wl_offer_drop(u32 id):void {
    if id == 0 { return }
    var offer = wl_offer_at(id)
    if offer == null { return }
    if offer.control { wl_call(id, 1) } else { wl_call(id, 2) }
    *offer = wl_offer_t{}
}

// An offer comes with its types, and then what it is for.
fn wl_offer_new(u32 id, bool control):void {
    var free = wl_offer_at(0)
    if free != null { *free = wl_offer_t{id: id, control: control} }
}

fn wl_data_event(int opcode, int at):void {
    if opcode == 0 {
        wl_offer_new(wl_word(at), false)
    } else if opcode == 1 {
        // Drops are not taken: the offer is only kept to be given back.
        g_wl_drag = wl_word(at + 16)
    } else if opcode == 2 {
        wl_offer_drop(g_wl_drag)
        g_wl_drag = 0
    } else if opcode == 5 {
        if g_wl_selection != wl_word(at) { wl_offer_drop(g_wl_selection) }
        g_wl_selection = wl_word(at)
        if g_wl_control_device == 0 { wl_clipboard_tell(g_wl_selection) }
    }
}

fn wl_control_event(int opcode, int at):void {
    if opcode == 0 {
        wl_offer_new(wl_word(at), true)
    } else if opcode == 1 {
        if g_wl_control_selection != wl_word(at) { wl_offer_drop(g_wl_control_selection) }
        g_wl_control_selection = wl_word(at)
        if g_wl_control_told { wl_clipboard_tell(g_wl_control_selection) }
    } else if opcode == 2 {
        // The seat is gone.
        wl_call(g_wl_control_device, 1)
        g_wl_control_device = 0
    } else if opcode == 3 {
        // What is selected with the pointer.
        wl_offer_drop(wl_word(at))
    }
}

fn wl_clipboard_tell(u32 selection):void {
    if !g_wl_clipboard_watched || selection == 0 { return }
    var offer = wl_offer_at(selection)
    if offer != null && !offer.own { wl_push(-1, PLATFORM_NATIVE_EVENT_CLIPBOARD, 0, 0, 0) }
}

// The type that marks a copy as this program's, which its own watching passes over.
fn wl_own_type():string {
    [u8; 24] name = []
    var n = 13
    libc.memcpy(&name[0] as anyptr, 'x-cpui/copied'.ref(), 13)
    var pid = libc.getpid() as int
    for pid > 0 {
        name[n] = (48 + pid % 10) as u8
        pid = pid / 10
        n += 1
    }
    return string.alloc(&ac.heap, &name[0] as anyptr, n)
}

fn wl_offer_event(ptr<wl_offer_t> offer, int opcode, int at):void {
    if opcode != 0 { return }
    for var i = 0; i < WL_TYPES; i += 1 {
        if wl_is(at, wl_clip_type(i)) { offer.has = offer.has | (1 << i) }
    }
    if g_wl_clipboard_watched && g_wl_source != 0 {
        var own = wl_own_type()
        if wl_is(at, own) { offer.own = true }
        own.deinit()
    }
}

fn wl_source_event(int opcode, int at):void {
    // Those of data control lack the first event, target.
    if g_wl_source_control { opcode += 1 }
    if opcode == 1 {
        var fd = wl_take_fd()
        if fd < 0 { return }
        if g_wl_copied_what == PLATFORM_CLIPBOARD_FILES && wl_is(at, WL_TYPE_GNOME_FILES) {
            wl_write_all(fd, 'copy\n')
            wl_write_all(fd, g_wl_copied)
        } else if g_wl_copied_what == PLATFORM_CLIPBOARD_FILES && !wl_is(at, wl_clip_type(WL_TYPE_FILES)) { wl_write_all(fd, g_wl_copied_text) } else { wl_write_all(fd, g_wl_copied) }
        libc.close(fd)
    } else if opcode == 2 {
        // Another program copied something.
        wl_source_drop()
    }
}

fn wl_source_drop():void {
    wl_call(g_wl_source, 1)
    // Its message with a file is send.
    if g_wl_source_control { wl_zombie_add(g_wl_source, 0) } else { wl_zombie_add(g_wl_source, 1) }
    g_wl_source = 0
    g_wl_copied.deinit()
    g_wl_copied = ''
    g_wl_copied_text.deinit()
    g_wl_copied_text = ''
}

// Writes `text` to a pipe. The reader may close it before the end, which would end this program (SIGPIPE).
fn wl_write_all(i32 fd, string text):void {
    // F_SETFL, O_NONBLOCK; SIGPIPE, SIG_IGN
    var nonblock = 2048
    var ignore = 1
    libc.fcntl(fd, 4, nonblock as anyptr)
    var before = wl_c_signal(13, ignore as anyptr)
    var at = 0
    for at < text.len() {
        var part = libc.write(fd, (text.ref() as int + at) as anyptr, (text.len() - at) as u64)
        if part > 0 {
            at += part as int
        } else {
            // POLLOUT; POLLERR says that the reader has closed the pipe.
            var p = wl_pollfd_t{fd: fd, events: 4}
            if wl_c_poll(&p as anyptr, 1, WL_CLIPBOARD_MS as i32) <= 0 || (p.revents & 8) != 0 { break }
        }
    }
    wl_c_signal(13, before)
}

// The clipboard's offer; null when there is none.
fn wl_clipboard_offer():ptr<wl_offer_t> {
    var id = g_wl_selection
    if g_wl_control_device != 0 { id = g_wl_control_selection }
    if id == 0 { return null }
    return wl_offer_at(id)
}

// The best type in which the offer has `what`, WL_TYPES for none.
fn wl_offer_best(ptr<wl_offer_t> offer, int what):int {
    var from = what + 2
    if what == PLATFORM_CLIPBOARD_TEXT { from = 0 }
    for var i = from; i < what + 3; i += 1 {
        if (offer.has & (1 << i)) != 0 { return i }
    }
    return WL_TYPES
}

fn wl_clipboard_has(int what):bool {
    if g_wl_source != 0 { return what == g_wl_copied_what }
    var offer = wl_clipboard_offer()
    return offer != null && wl_offer_best(offer, what) < WL_TYPES
}

// Asks for it, and gives the file it comes from; -1 when it is not there.
fn wl_clipboard_open(int what):i32 {
    var offer = wl_clipboard_offer()
    if offer == null { return -1 }
    var best = wl_offer_best(offer, what)
    if best == WL_TYPES { return -1 }
    [i32; 2] ends = []
    // O_CLOEXEC
    if wl_c_pipe2(&ends[0], 524288) != 0 { return -1 }
    wl_flush()
    var receive = 1
    if offer.control { receive = 0 }
    wl_begin(offer.id, receive, 64)
    wl_put_string(wl_clip_type(best))
    wl_end()
    wl_send(ends[1])
    libc.close(ends[1])
    return ends[0]
}

// All of it; false when it is not there or does not come whole.
fn wl_clipboard_bytes(int what):(bool, vec<u8>) {
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var fd = wl_clipboard_open(what)
    if fd < 0 { return (false, bytes) }
    [u8; 4096] part = []
    var whole = false
    for true {
        var p = wl_pollfd_t{fd: fd, events: 1}
        if wl_c_poll(&p as anyptr, 1, WL_CLIPBOARD_MS as i32) <= 0 { break }
        var got = libc.read(fd, &part[0] as anyptr, 4096) as int
        if got <= 0 {
            whole = got == 0
            break
        }
        for var i = 0; i < got; i += 1 { bytes.push(part[i]) }
    }
    libc.close(fd)
    return (whole, bytes)
}

fn wl_clipboard_read():(bool, string) {
    if g_wl_source != 0 {
        if g_wl_copied_what == PLATFORM_CLIPBOARD_TEXT { return (true, string.alloc(&ac.heap, g_wl_copied.ref(), g_wl_copied.len())) }
        if g_wl_copied_what == PLATFORM_CLIPBOARD_FILES { return (true, string.alloc(&ac.heap, g_wl_copied_text.ref(), g_wl_copied_text.len())) }
        return (false, '')
    }
    var (whole, bytes) = wl_clipboard_bytes(PLATFORM_CLIPBOARD_TEXT)
    // Lines end as here, whatever the other program ends them with (smithay-clipboard normalize_to_lf).
    var n = 0
    for var i = 0; i < bytes.len(); i += 1 {
        if bytes[i] == 10 && n > 0 && bytes[n - 1] == 13 { n -= 1 }
        bytes[n] = bytes[i]
        n += 1
    }
    var text = ''
    if whole && n > 0 { text = string.alloc(&ac.heap, &bytes[0] as anyptr, n) }
    bytes.deinit()
    return (whole, text)
}

fn wl_clipboard_image():clipboard_image_result_t {
    if g_wl_source != 0 {
        if g_wl_copied_what != PLATFORM_CLIPBOARD_PNG { return clipboard_image_result_t{image: clipboard_image_empty()} }
        var own = vec<u8>.alloc(&ac.heap, 0 as u8, g_wl_copied.len())
        libc.memcpy(&own[0] as anyptr, g_wl_copied.ref(), g_wl_copied.len() as u64)
        return clipboard_image_from_png(own)
    }
    var (whole, bytes) = wl_clipboard_bytes(PLATFORM_CLIPBOARD_PNG)
    if !whole {
        bytes.deinit()
        return clipboard_image_result_t{image: clipboard_image_empty()}
    }
    return clipboard_image_from_png(bytes)
}

// Puts a copy of `data` on the clipboard. `text`: what files are as a text.
fn wl_clipboard_write(int what, anyptr data, int size, string text):bool {
    if g_wl_data_device == 0 && g_wl_control_device == 0 { return false }
    if g_wl_source != 0 { wl_source_drop() }
    g_wl_copied_what = what
    if size > 0 { g_wl_copied = string.alloc(&ac.heap, data, size) }
    if text.len() > 0 { g_wl_copied_text = string.alloc(&ac.heap, text.ref(), text.len()) }
    g_wl_source_control = g_wl_control_device != 0
    g_wl_source = wl_new_id()
    if g_wl_source_control { wl_call1(g_wl_control, 0, g_wl_source) } else { wl_call1(g_wl_data_manager, 0, g_wl_source) }
    if what == PLATFORM_CLIPBOARD_FILES {
        wl_call_string(g_wl_source, 0, wl_clip_type(WL_TYPE_FILES))
        wl_call_string(g_wl_source, 0, WL_TYPE_GNOME_FILES)
    }
    if what == PLATFORM_CLIPBOARD_PNG { wl_call_string(g_wl_source, 0, wl_clip_type(WL_TYPE_PNG)) } else {
        for var i = 0; i < 3; i += 1 { wl_call_string(g_wl_source, 0, wl_clip_type(i)) }
    }
    if g_wl_clipboard_watched {
        var own = wl_own_type()
        wl_call_string(g_wl_source, 0, own)
        own.deinit()
    }
    if g_wl_source_control { wl_call1(g_wl_control_device, 0, g_wl_source) } else { wl_call2(g_wl_data_device, 1, g_wl_source, g_wl_input_serial) }
    wl_flush()
    return true
}
