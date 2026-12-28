import cpui.src.core
import cpui.src.render as r

// Random edits of labels and of a text input: drawn from the first glyph that differs on, the pixels are those of the
// whole text drawn again.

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

const PIECES = 30

fn piece(int i):string {
    [string; 30] all = [
        'a', 'W', 'fi', ' ', '你', '好', '，', '。', '「', '」',
        '“', '”', 'é', '̣', 'ا', 'ل', 'م', 'שלום', '🙂', '(',
        'f', 'i', 'A', 'V', 'To', 'j', '、', '！', 'AV', '界',
    ]
    return all[i]
}

type pieces_t = struct {
    [int; 16] items
    int count
}

type labels_t:core.app_t = struct {
    // The pieces each label is made of.
    pieces_t plain
    pieces_t boxed
    pieces_t middle
    string value
    r.rect_t field
    bool dark_box
}

fn write_pieces(ptr<core.ui_core_t> ui, ptr<pieces_t> pieces):void {
    var i = 0
    for i < pieces.count {
        ui.write_str(piece(pieces.items[i]))
        i += 1
    }
}

pub fn labels_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_fill().h_fill().p(12.0 as f32).gap(6.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var mark = ui.text_mark()
        ui.write_str('输入：')
        write_pieces(ui, &self.plain)
        ui.text_written(mark).show()
        var fill = r.color_hex(0xf1f5f9)
        if self.dark_box { fill = r.color_hex(0x1e293b) }
        // Right-to-left text with full width marks is drawn up to 11 px left of its box, further than its damage reaches:
        // the padding keeps that inside the row, whatever is drawn again.
        ui.row().w_fill().h_px(34.0 as f32).px(24.0 as f32).items_center().bg(fill).rounded(9.0 as f32).border(1.0 as f32, r.color_hex(0x94a3b8)).children(fn(ptr<core.ui_core_t> ui) {
            var inner = ui.text_mark()
            write_pieces(ui, &self.boxed)
            ui.text_written(inner).muted().show()
        })
        self.field = ui.text_input(&self.value).response().last_rect
        ui.row().w_fill().h_px(30.0 as f32).items_center().justify_center().children(fn(ptr<core.ui_core_t> ui) {
            var centred = ui.text_mark()
            write_pieces(ui, &self.middle)
            ui.text_written(centred).show()
        })
    })
}

fn edit(ptr<pieces_t> p, int from):void {
    var n = p.count
    var what = random(3)
    if n == 0 || (what > 0 && n < 14) {
        var at = n
        if random(3) == 0 { at = random(n + 1) }
        var i = n
        for i > at {
            p.items[i] = p.items[i - 1]
            i -= 1
        }
        p.items[at] = from + random(PIECES - from)
        p.count = n + 1
    } else {
        var gone = random(n)
        for gone + 1 < n {
            p.items[gone] = p.items[gone + 1]
            gone += 1
        }
        p.count = n - 1
    }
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

fn show(string name, ptr<pieces_t> p):void {
    print('   ', name, '[')
    var i = 0
    for i < p.count {
        print(piece(p.items[i]))
        i += 1
    }
    println(']')
}

const WIDTH = 360
const HEIGHT = 190

fn focus(ptr<labels_t> app, ptr<core.app_runner_t> runner, ptr<core.offscreen_t> target):void {
    target.frame(runner, 0.0)
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = app.field.x + app.field.w / 2.0
    runner.ui.ctx.input.pointer_y = app.field.y + app.field.h / 2.0
    runner.ui.ctx.input.pressed = true
    target.frame(runner, 0.1)
    runner.ui.ctx.input.released = true
    target.frame(runner, 0.2)
}

// The same edits in two windows, one of which forgets the tree it painted last, so that it draws every changed text
// again whole.
fn run(int steps):void {
    var app_a = labels_t{value: core.text_edit_clone('')}
    var app_b = labels_t{value: core.text_edit_clone('')}
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var target_a = core.offscreen_new(WIDTH as f32, HEIGHT as f32, 2.0 as f32)
    var target_b = core.offscreen_new(WIDTH as f32, HEIGHT as f32, 2.0 as f32)
    var runner_a = core.app_runner_new_theme(core.app_runner_app_for(&app_a), WIDTH as f32, HEIGHT as f32, theme)
    var runner_b = core.app_runner_new_theme(core.app_runner_app_for(&app_b), WIDTH as f32, HEIGHT as f32, theme)
    runner_a.start()
    runner_b.start()
    focus(&app_a, &runner_a, &target_a)
    focus(&app_b, &runner_b, &target_b)

    var now = 1.0
    var partial = 0
    var small = 0
    var bad = 0
    var step = 0
    for step < steps {
        var was_plain = app_a.plain
        var was_boxed = app_a.boxed
        var was_middle = app_a.middle
        var what = random(8)
        if what < 2 {
            edit(&app_a.plain, 0)
        } else if what == 2 {
            edit(&app_a.boxed, 0)
        } else if what == 3 {
            edit(&app_a.middle, 0)
        } else if what == 4 {
            app_a.dark_box = random(8) == 0
        }
        app_b.plain = app_a.plain
        app_b.boxed = app_a.boxed
        app_b.middle = app_a.middle
        app_b.dark_box = app_a.dark_box
        if what > 3 || random(3) == 0 {
            var k = random(9)
            if k < 5 {
                var typed = piece(random(PIECES))
                runner_a.ui.ctx.input.push_text(typed)
                runner_b.ui.ctx.input.push_text(typed)
            } else {
                var key = core.KEY_BACKSPACE
                if k == 6 { key = core.KEY_LEFT }
                if k == 7 { key = core.KEY_HOME }
                if k == 8 { key = core.KEY_END }
                runner_a.ui.ctx.input.keys.push(key)
                runner_b.ui.ctx.input.keys.push(key)
            }
        } else if app_a.value.len() > 160 {
            var back = 0
            for back < 80 {
                runner_a.ui.ctx.input.keys.push(core.KEY_BACKSPACE)
                runner_b.ui.ctx.input.keys.push(core.KEY_BACKSPACE)
                back += 1
            }
        }
        now += 0.016
        var frame = target_a.frame(&runner_a, now)
        var whole = target_b.frame(&runner_b, now)
        runner_b.ui.tree_painted = false
        if target_a.target.last_partial {
            partial += 1
            if frame.damaged < whole.damaged * 0.5 { small += 1 }
        }
        var at = first_difference(target_a.target.pixels, target_b.target.pixels)
        if at >= 0 {
            bad += 1
            if bad < 5 {
                println('step', step, 'differs at', at % (WIDTH * 2), at / (WIDTH * 2), 'got', target_a.target.pixels[at], 'want', target_b.target.pixels[at], 'last edit', what)
                show('plain', &was_plain)
                show('now', &app_a.plain)
                show('boxed', &was_boxed)
                show('now', &app_a.boxed)
                show('middle', &was_middle)
                show('now', &app_a.middle)
            }
        }
        step += 1
    }
    check(bad == 0, 'edits damage all that they change')
    check(partial > steps / 2, 'most edits are drawn in part')
    check(small > steps / 100, 'the edits of one text damage only a part of it')
    println('partial', partial, 'small', small, 'of', steps)
}

fn main() {
    run(4000)
    println('text_diff_damage tests:', g_pass, 'passed,', g_fail, 'failed')
    assert(g_fail == 0)
}
