import allocator as ac
import libc
import cpui.src.font.{FONT_KIND_UI, font_system_t}
import cpui.src.render as r
import cpui.src.testkit as tk

// Fonts with changed bytes, loaded, shaped and drawn; scripts/fuzz.py runs it and lists the seeds that crash. The end
// of the data is the end of a page with none behind it. FUZZ_FONT is the file, FUZZ_FROM and FUZZ_TO the seeds,
// FUZZ_TEXT what is drawn.

#linkid mprotect
fn c_mprotect(anyptr at, u64 len, i32 prot):i32

const PAGE = 16384

u64 g_state = 0 as u64

fn next(int below):int {
    g_state = g_state ^ (g_state << 13)
    g_state = g_state ^ (g_state >> 7)
    g_state = g_state ^ (g_state << 17)
    return ((g_state >> 11) % (below as u64)) as int
}

fn seed(int n) {
    g_state = (n as u64 + 1) * 0x9e3779b97f4a7c15
    var i = 0
    for i < 4 { next(2); i += 1 }
}

fn number(string name, int none):int {
    var value = libc.getenv(name.to_cstr())
    if value as anyptr == null { return none }
    return libc.atoi(value) as int
}

fn be(ptr<u8> at, int n):int {
    var v = 0
    var i = 0
    for i < n { v = v * 256 + *((at as anyptr as int + i) as anyptr as ptr<u8>) as int; i += 1 }
    return v
}

fn put(int at, int value) { *(at as anyptr as ptr<u8>) = value as u8 }

fn draw(ptr<font_system_t> system, string text, f32 size, f32 scale) {
    var target = r.renderer_software_new(260.0, 60.0, scale, r.color_hex(0x262a30))
    var frame = target.begin()
    var clip = frame.bounds_rect()
    var pen = r.frame_text_draw_system_layout(&frame, system, r.text_system_layout_ref(system, FONT_KIND_UI, 0, size, text), 1.0, 34.25, r.color_hex(0xaebdef), clip, 4)
    if pen != pen { println('the pen is not a number') }
    target.end(true)
}

fn main() {
    var path = libc.getenv('FUZZ_FONT'.to_cstr())
    var text = string.from_cstr(&ac.heap, libc.getenv('FUZZ_TEXT'.to_cstr()))
    var from = number('FUZZ_FROM', 0)
    var to = number('FUZZ_TO', 100)
    var limit = number('FUZZ_CHANGES', 0)
    var file = libc.fopen(path, 'rb'.to_cstr())
    libc.fseek(file, 0, 2)
    var size = libc.ftell(file) as int
    libc.fseek(file, 0, 0)
    var good = libc.malloc(size as u64) as int
    libc.fread(good as anyptr, 1, size as u64, file)
    libc.fclose(file)
    var room = (size + PAGE - 1) / PAGE * PAGE
    // one page more than is readable
    var region = (libc.malloc((room + PAGE * 2) as u64) as int + PAGE - 1) / PAGE * PAGE
    c_mprotect((region + room) as anyptr, PAGE as u64, 0)
    var n = from
    for n < to {
        seed(n)
        var len = size
        if n > 0 && next(12) == 0 { len = size - next(size) }
        // most are at the end of the page, for the font whose length is not a multiple of four
        var data = region + room - len
        libc.memcpy(data as anyptr, good as anyptr, len as u64)
        var changes = 0
        if n > 0 && len == size { changes = 1 + next(6) }
        if limit > 0 && changes > limit { changes = limit }
        var tables = be((data + 4) as anyptr as ptr<u8>, 2)
        var k = 0
        for k < changes {
            var at = next(12 + tables * 16)
            if next(20) != 0 {
                var entry = data + 12 + next(tables) * 16
                var offset = be((good + entry - data + 8) as anyptr as ptr<u8>, 4)
                var length = be((good + entry - data + 12) as anyptr as ptr<u8>, 4)
                var reach = length
                var near = next(4)
                if near == 0 && reach > 64 { reach = 64 }
                if near == 1 && reach > 1024 { reach = 1024 }
                if reach > 0 { at = offset + next(reach) }
            }
            if at < len {
                var kind = next(6)
                if kind == 0 { put(data + at, next(256)) }
                if kind == 1 { put(data + at, 255) }
                if kind == 2 { put(data + at, 0) }
                if kind == 3 && at + 1 < len { put(data + at, 255); put(data + at + 1, 255 - next(4)) }
                if kind == 4 { put(data + at, be((data + at) as anyptr as ptr<u8>, 1) ^ (1 << next(8))) }
                if kind == 5 && at + 3 < len { put(data + at, 127 + next(2)); put(data + at + 1, 255); put(data + at + 2, 255); put(data + at + 3, 255) }
            }
            k += 1
        }
        println(n)
        libc.alarm(5)
        var system = tk.font_system_of(data as anyptr, len)
        if system.ok {
            draw(&system, text, 14.0, 1.0)
            draw(&system, text, 31.0, 2.0)
        }
        n += 1
    }
}
