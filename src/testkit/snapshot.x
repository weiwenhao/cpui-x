mod testkit

import allocator as ac
import libc
import cpui.src.core
import cpui.src.font.{font_path_load}
import cpui.src.image.{png_decode, png_encode}
import cpui.src.render as r

// Port of crates/cpui-test/src/snapshot.rs: reference images, what a frame drew compared with a
// PNG file kept beside the tests.

#linkid mkdir
fn snapshot_c_mkdir(libc.cstr path, i32 mode):i32

// snapshot.rs UPDATE: the variable that records what was drawn as the reference.
pub const SNAPSHOT_UPDATE = 'CPUI_UPDATE_SNAPSHOTS'

// snapshot.rs reference: the reference image `name` of the package under test, among those of
// this system. Cargo runs tests in the package's directory; the nax tests run from it too.
pub fn snapshot_reference(string name):string {
    var system = 'macos'
    if core.platform_native_backend_name() != 'appkit-dynamic' { system = 'windows' }
    return cat(cat3('tests/snapshots/', system, '/'), cat(name, '.png'))
}

// snapshot.rs records: whether what is drawn is to be recorded, not compared.
pub fn snapshot_records():bool {
    var raw = libc.getenv(SNAPSHOT_UPDATE.to_cstr())
    if (raw as anyptr) == (0 as anyptr) { return false }
    var value = string.from_cstr(&ac.heap, raw)
    var records = value.len() > 0 && value != '0'
    value.deinit()
    return records
}

// snapshot.rs rgba: the pixels of `image` as opaque RGBA, the form they are kept in.
pub fn snapshot_rgba(r.snapshot_t image):vec<u8> {
    var n = image.pixels.len()
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, n * 4)
    var i = 0
    for i < n {
        var p = image.pixels[i]
        out[i * 4] = ((p >> 16) & 0xff) as u8
        out[i * 4 + 1] = ((p >> 8) & 0xff) as u8
        out[i * 4 + 2] = (p & 0xff) as u8
        out[i * 4 + 3] = 255 as u8
        i += 1
    }
    return out
}

// The first `n` bytes of `s`, in a new string.
fn snapshot_prefix(string s, int n):string {
    [u8; 1] zero = [0]
    var out = string.alloc(&ac.heap, &zero[0] as anyptr, n)
    if n > 0 { libc.memmove(out.ref(), s.ref(), n as u64) }
    return out
}

// Path::with_extension(ext) for a path ending in `.png`.
fn snapshot_with_extension(string path, string ext):string {
    var n = path.len()
    if n >= 4 && path[n - 4] == 46 as u8 && path[n - 3] == 112 as u8 && path[n - 2] == 110 as u8 && path[n - 1] == 103 as u8 {
        n -= 4
    }
    return cat3(snapshot_prefix(path, n), '.', ext)
}

// snapshot.rs write: creates the folders of `path`, then writes `png` there.
fn snapshot_write(string path, vec<u8> png):(bool, string) {
    // create_dir_all of the parent.
    var i = 1
    for i < path.len() {
        if path[i] == 47 as u8 {
            var dir = snapshot_prefix(path, i)
            snapshot_c_mkdir(dir.to_cstr(), 493 as i32)
        }
        i += 1
    }
    var f = libc.fopen(path.to_cstr(), 'wb'.to_cstr())
    if (f as anyptr) == (0 as anyptr) { return (false, cat(path, ' cannot be written')) }
    var want = png.len() as u64
    var written = 0 as u64
    if want > 0 { written = libc.fwrite(&png[0] as anyptr, 1 as u64, want, f) }
    libc.fclose(f)
    if written != want { return (false, cat(path, ' cannot be written')) }
    return (true, '')
}

// snapshot.rs clear: removes what an earlier failure left.
fn snapshot_clear(string path) {
    libc.remove(path.to_cstr())
}

fn snapshot_encode(u32 width, u32 height, vec<u8> rgba):vec<u8> {
    if rgba.len() == 0 { return png_encode(width, height, 0 as anyptr, 0) }
    return png_encode(width, height, &rgba[0] as anyptr, rgba.len())
}

// snapshot.rs mark: the `new` pixels faded, with those that differ from `old` in red; how many
// differ, and the index of the first.
fn snapshot_mark(vec<u8> old, vec<u8> drawn):(vec<u8>, int, int) {
    var marked = vec<u8>.alloc(&ac.heap, 0 as u8, drawn.len())
    var count = 0
    var first = 0
    var i = 0
    var n = drawn.len() / 4
    for i < n {
        var o = i * 4
        var same = old[o] == drawn[o] && old[o + 1] == drawn[o + 1] && old[o + 2] == drawn[o + 2] && old[o + 3] == drawn[o + 3]
        if same {
            var c = 0
            for c < 3 {
                var v = drawn[o + c] as int
                marked[o + c] = (v + (255 - v) / 4 * 3) as u8
                c += 1
            }
            marked[o + 3] = 255 as u8
        } else {
            marked[o] = 255 as u8
            marked[o + 1] = 0 as u8
            marked[o + 2] = 0 as u8
            marked[o + 3] = 255 as u8
            if count == 0 { first = i }
            count += 1
        }
        i += 1
    }
    return (marked, count, first)
}

// The result of a comparison: differing pixels (-1 when the sizes differ or there is no
// reference), so a caller can report numbers as well as the problem.
pub type snapshot_check_t = struct {
    bool ok
    string problem
    int differ
    int first_x
    int first_y
}

// snapshot.rs check: compares the `width` × `height` pixels in `rgba` with the image at
// `reference`, or with `record` writes them there. When they differ, or there is no reference,
// what was drawn is left beside it as `.new.png`, with the differing pixels marked in `.diff.png`.
pub fn snapshot_check(string reference, u32 width, u32 height, vec<u8> rgba, bool record):snapshot_check_t {
    var drawn = snapshot_with_extension(reference, 'new.png')
    var diff = snapshot_with_extension(reference, 'diff.png')
    if record {
        var (ok, problem) = snapshot_write(reference, snapshot_encode(width, height, rgba))
        if !ok { return snapshot_check_t{problem: problem, differ: -1} }
        snapshot_clear(drawn)
        snapshot_clear(diff)
        return snapshot_check_t{ok: true}
    }
    var file = font_path_load(reference)
    if file.len() == 0 {
        var (ok, problem) = snapshot_write(drawn, snapshot_encode(width, height, rgba))
        if !ok { return snapshot_check_t{problem: problem, differ: -1} }
        snapshot_clear(diff)
        var text = cat3('there is no reference image ', reference, '. What was drawn is in ')
        return snapshot_check_t{problem: cat3(text, drawn, ': if it is right, run the test with CPUI_UPDATE_SNAPSHOTS=1 to record it'), differ: -1}
    }
    var decoded = png_decode(&file[0] as anyptr, file.len(), 1 << 40)
    if !decoded.ok {
        return snapshot_check_t{problem: cat3('the reference image ', reference, cat(' cannot be read: ', decoded.error)), differ: -1}
    }
    var same_size = decoded.width == width && decoded.height == height
    if same_size && decoded.rgba.len() == rgba.len() && libc.memcmp(&decoded.rgba[0] as anyptr, &rgba[0] as anyptr, rgba.len() as u64) == 0 {
        snapshot_clear(drawn)
        snapshot_clear(diff)
        return snapshot_check_t{ok: true}
    }
    var (ok, problem) = snapshot_write(drawn, snapshot_encode(width, height, rgba))
    if !ok { return snapshot_check_t{problem: problem, differ: -1} }
    var what = ''
    var differ = -1
    var fx = 0
    var fy = 0
    if same_size {
        var (marked, count, first) = snapshot_mark(decoded.rgba, rgba)
        var (wok, wproblem) = snapshot_write(diff, snapshot_encode(width, height, marked))
        if !wok { return snapshot_check_t{problem: wproblem, differ: -1} }
        differ = count
        fx = first % (width as int)
        fy = first / (width as int)
        var total = (width as int) * (height as int)
        var at = cat3(cat3('(', itoa(fx), ', '), itoa(fy), ')')
        what = cat3(cat3(itoa(count), ' of ', itoa(total)), ' pixels differ, the first at ', at)
        what = cat3(what, ', and are marked in ', diff)
    } else {
        snapshot_clear(diff)
        var mine = cat3(itoa(width as int), ' × ', itoa(height as int))
        var theirs = cat3(itoa(decoded.width as int), ' × ', itoa(decoded.height as int))
        what = cat3(cat3('it is ', mine, ' pixels and the reference '), theirs, '')
    }
    var head = cat3('what was drawn differs from the reference image ', reference, ': ')
    var tail = cat3('. What was drawn is in ', drawn, ': if the change is meant, run the test with CPUI_UPDATE_SNAPSHOTS=1 to record it')
    return snapshot_check_t{problem: cat3(head, what, tail), differ: differ, first_x: fx, first_y: fy}
}

// Harness::assert_snapshot: compares the last frame with the reference image `name` of the
// package under test at tests/snapshots/<system>/<name>.png, or with CPUI_UPDATE_SNAPSHOTS=1
// records it. A difference is a failed check that says what differs.
pub fn harness_t.assert_snapshot(*self, string name):snapshot_check_t {
    var image = self.snapshot()
    var pixels = snapshot_rgba(image)
    var checked = snapshot_check(snapshot_reference(name), image.width, image.height, pixels, snapshot_records())
    pixels.deinit()
    if !checked.ok {
        fail(cat3('snapshot "', name, cat('": ', checked.problem)), name)
    } else {
        check(true, name)
    }
    return checked
}

// Whether `needle` occurs in `hay` (str::contains).
pub fn contains(string hay, string needle):bool {
    var n = needle.len()
    if n == 0 { return true }
    var i = 0
    for i + n <= hay.len() {
        if libc.memcmp((hay.ref() as int + i) as anyptr, needle.ref(), n as u64) == 0 { return true }
        i += 1
    }
    return false
}
