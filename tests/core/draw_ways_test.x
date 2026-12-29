import libc
import cpui.src.core
import cpui.src.render as r

// The same random interface in windows that draw it in different ways: glyph by glyph, with the pixels of lines kept,
// and with threads that draw while the frame still queues. All give the same pixels.

int g_pass = 0
int g_fail = 0
u64 g_seed = 88172645463325252

fn random(int n):int {
    g_seed = g_seed ^ (g_seed << 13)
    g_seed = g_seed ^ (g_seed >> 7)
    g_seed = g_seed ^ (g_seed << 17)
    return ((g_seed >> 11) % (n as u64)) as int
}

fn check(bool cond, string label):void {
    if cond {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', label)
    }
}

const LINES = 8
const ROWS = 12
const SHAPES = 14

fn line(int i):string {
    [string; 8] all = [
        'Wave AV fi', '你好，界面。', 'שלום abc', 'مرحبا بالعالم', 'g', '🙂 ok 🙂', 'The quick brown fox jumps over it', 'į̣é',
    ]
    return all[i]
}

fn tone(int i):r.color_t {
    [u32; 6] all = [0xffffff, 0xf1f5f9, 0x1e293b, 0x3574f0, 0xffcc00, 0x101010]
    return r.color_hex(all[i % 6])
}

type row_t = struct {
    int text
    int ink
    int fill
    int round
    int border
    int height
    bool lifted
    bool moved
    u32 seed
    u64 revision
}

type mixed_t:core.app_paint_t = struct {
    [row_t; 12] rows
    int top
    int over
}

fn change(ptr<row_t> row):void {
    row.text = random(LINES)
    row.ink = random(6)
    row.fill = random(9)
    row.round = random(4) * 5
    row.border = random(3)
    row.height = 14 + random(26)
    row.lifted = random(4) == 0
    row.moved = random(3) == 0
    row.seed = (1 + random(1000000)) as u32
    row.revision += 1
}

pub fn mixed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().h_fill().pt(self.top as f32 / 2.0).px(9.0 as f32).gap(3.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var i = 0
        for i < ROWS {
            var row = &self.rows[i]
            i += 1
            var box = ui.row().w_fill().h_px(row.height as f32).px(7.0 as f32).gap(6.0 as f32).items_center().rounded(row.round as f32)
            if row.fill < 6 { box = box.bg(tone(row.fill)) }
            if row.fill == 6 { box = box.bg(r.color_hex(0x3574f0).alpha(0.3 as f32)) }
            if row.border > 0 { box = box.border(row.border as f32, r.color_hex(0x94a3b8)) }
            if row.lifted { box = box.shadow(6.0 as f32, 2.0 as f32, r.color_hex(0x000000).alpha(0.3 as f32)) }
            box.children(fn(ptr<core.ui_core_t> ui) {
                ui.text(line(row.text)).text_color(tone(row.ink)).no_wrap().show()
                if row.moved { ui.spacer() }
                ui.text(line((row.text + 3) % LINES)).muted().show()
                ui.custom_area(row.seed, core.sizing_fixed(70.0 as f32), core.sizing_fixed(12.0 as f32)).revision(row.revision).show()
            })
        }
    })
}

// Shapes over each other, of all kinds.
pub fn mixed_t.paint(*self, u32 tag, ptr<r.frame_t> frame, r.rect_t rect):void {
    var seed = tag as u64
    var i = 0
    for i < 6 {
        seed = seed * 6364136223846793005 + 1442695040888963407
        var a = ((seed >> 20) % 60) as f32
        var b = ((seed >> 28) % 10) as f32
        var w = (4 + (seed >> 36) % 40) as f32
        var h = (2 + (seed >> 44) % 12) as f32
        var box = r.rect_new(rect.x + a, rect.y + b, w, h)
        var color = tone(((seed >> 50) % 6) as int)
        if (seed >> 53) % 3 == 0 { color = color.alpha(0.5 as f32) }
        var kind = (seed >> 56) % 5
        if kind == 0 {
            frame.rect(box, color)
        } else if kind == 1 {
            frame.rounded(box, 4.0 as f32, color)
        } else if kind == 2 {
            var hole = frame.covered(r.rect_new(box.x + 1.0, box.y + 1.0, w - 2.0, h - 2.0), r.corners_all(2.0 as f32))
            frame.rect_except(box, r.corners_all(3.0 as f32), color, hole)
        } else if kind == 3 {
            frame.dissolve(box, 0.2 as f32, 1.1 as f32, color, rect)
        } else {
            frame.shadow(box, r.corners_all(3.0 as f32), 5.0 as f32, 1.0 as f32, r.color_hex(0x000000).alpha(0.4 as f32), r.covered_none())
        }
        i += 1
    }
}

const WIDTH = 330
const HEIGHT = 420
const WAYS = 4

type window_t = struct {
    ptr<mixed_t> app
    core.offscreen_t target
    core.app_runner_t runner
}

fn first_difference(vec<u32> a, vec<u32> b):int {
    if a.len() != b.len() { return 0 }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return i }
        i += 1
    }
    return -1
}

fn run(int steps):void {
    var app = mixed_t{}
    var i = 0
    for i < ROWS {
        change(&app.rows[i])
        i += 1
    }
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    // Glyph by glyph; with kept lines; three and four threads.
    [int; 4] threads = [1, 1, 3, 4]
    [string; 4] names = ['glyphs', 'kept lines', 'three threads', 'four threads']
    [anyptr; 4] windows = [null, null, null, null]
    i = 0
    for i < WAYS {
        var held = libc.malloc(@sizeof(mixed_t) as u64) as ptr<mixed_t>
        *held = app
        var target = core.offscreen_new(WIDTH as f32, HEIGHT as f32, 2.0 as f32)
        var w = libc.malloc(@sizeof(window_t) as u64) as ptr<window_t>
        *w = window_t{
            app: held,
            target: target.with_threads(threads[i]),
            runner: core.app_runner_new_theme(core.app_runner_app_with_paint(held), WIDTH as f32, HEIGHT as f32, theme),
        }
        w.runner.start()
        windows[i] = w as anyptr
        i += 1
    }
    var plain = windows[0] as ptr<window_t>
    var keeps = windows[1] as ptr<window_t>
    var threaded = windows[3] as ptr<window_t>
    var now = 0.0
    var bad = 0
    var kept = 0
    var launched = 0
    var shadows = 0
    var step = 0
    for step < steps {
        if step > 0 {
            var what = random(6)
            if what == 0 { app.top = random(40) }
            if what > 1 { change(&app.rows[random(ROWS)]) }
        }
        var whole = random(3) == 0
        now += 0.016
        i = 0
        for i < WAYS {
            var w = windows[i] as ptr<window_t>
            *w.app = app
            if whole { w.target.invalidate() }
            w.target.frame(&w.runner, now)
            if i == 0 {
                w.target.target.glyphs.strips.set_off(true)
                w.target.target.rings.set_off(true)
            }
            if i > 0 {
                var at = first_difference(plain.target.target.pixels, w.target.target.pixels)
                if at >= 0 {
                    bad += 1
                    if bad < 6 { println('step', step, names[i], 'differs at', at % (WIDTH * 2), at / (WIDTH * 2)) }
                }
            }
            i += 1
        }
        if keeps.target.target.glyphs.strips.kept() > kept { kept = keeps.target.target.glyphs.strips.kept() }
        if keeps.target.target.rings.kept() > shadows { shadows = keeps.target.target.rings.kept() }
        var queue = threaded.target.target.glyph_queue
        if queue != null && queue.launched { launched += 1 }
        step += 1
    }
    check(bad == 0, 'every way of drawing gives the same pixels')
    check(kept > 10, 'lines are kept')
    check(launched > steps / 10, 'threads draw while the frame queues')
    check(shadows > 3, 'shadows are kept')
    println('kept', kept, 'lines,', shadows, 'shadows, frames with threads ahead:', launched, 'of', steps)
}

fn main() {
    run(1500)
    println('draw_ways tests:', g_pass, 'passed,', g_fail, 'failed')
    assert(g_fail == 0)
}
