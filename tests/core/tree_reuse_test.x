import libc
import cpui.src.core
import cpui.src.render as r

// Frames that only scroll take over the layout and the paints of the frame before: the pixels, the places of the nodes
// and the hit rectangles are those of a window that works every frame out anew.

int g_pass = 0
int g_fail = 0
int g_holds = 0
int g_clicks = 0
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

type page_t:core.app_paint_t = struct {
    int count
    int marked
    bool nested
    bool plain_rows
    bool banner
    bool see_through
    // Rows of a virtual list on flat grounds in turn, each with a custom area, in place of the side rows.
    bool listed
    bool unrevised
    int shade
    // Widgets that look different as they are pointed at or switched, in the first cards.
    bool widgets
    bool agreed
    bool turned
    int inked
    // A bar that lies out of the flow, in the window and in the third card: where, and how wide.
    f32 bar_at
    f32 bar_wide
    // What the one in the window answers, and how often it was pointed at, held and clicked.
    core.ui_core_response_t bar
    int bar_hovers
    int bar_holds
    int bar_clicks
}

fn page_t.bar_style(*self, int kind):core.style_t {
    var style = core.style_default().set_absolute().left(self.bar_at).top(self.bar_at / 2.0 as f32).w_px(self.bar_wide).h_px(9.0 as f32).bg(r.color_hex(0xc7d2fe))
    if kind == 1 { style = style.rounded(4.0 as f32) }
    if kind == 2 { style = style.bg(r.color_hex(0x6366f1).alpha(0.3 as f32)).rounded(3.0 as f32) }
    return style
}

// The one in the window, which has an id: it is another color while it is pointed at, at once or, in the other shade, as
// its hover look comes and goes.
fn page_t.pointed_bar(*self, ptr<core.ui_core_t> ui):void {
    var c = ui.container(self.bar_style(self.shade * 2))
    if self.shade == 1 {
        c = c.hover(fn(core.style_t s):core.style_t { return s.bg(r.color_hex(0xf97316)) })
    } else if self.bar.hovered {
        c = c.bg(r.color_hex(0xf97316))
    }
    self.bar = c.children_with_response(fn(ptr<core.ui_core_t> ui) {})
    if self.bar.hovered { self.bar_hovers += 1 }
    if self.bar.pressed { self.bar_holds += 1 }
    if self.bar.clicked { self.bar_clicks += 1 }
}

// The bar, as wide as `self` says, on a flat ground, rounded or seen through.
fn page_t.plain_bar(*self, ptr<core.ui_core_t> ui, int kind):void {
    ui.open(self.bar_style(kind), core.ui_core_content_t{})
    ui.tree.close()
}

pub fn page_t.paint(*self, u32 tag, ptr<r.frame_t> frame, r.rect_t rect):void {
    var color = r.color_hex(0x3574f0)
    if self.shade == 1 { color = r.color_hex(0xf07435) }
    frame.rounded(rect, 3.0 as f32, color)
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var theme = ui.theme
    if self.banner {
        ui.row().w_fill().h_px(22.0 as f32).px(8.0 as f32).items_center().bg(theme.surface).children(fn(ptr<core.ui_core_t> ui) {
            var mark = ui.text_mark()
            ui.write_str('第 ')
            ui.write_int(self.marked)
            ui.write_str(' 条')
            ui.text_written(mark).muted().show()
        })
    }
    self.pointed_bar(ui)
    ui.row().w_fill().h_fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.container_begin(ui.scroll().fill())
        ui.column().w_fill().p(10.0 as f32).gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            var i = 0
            for i < self.count {
                var fill = theme.surface
                if i == self.marked { fill = r.color_hex(0xfde68a) }
                if self.see_through && i % 3 == 0 { fill = fill.alpha(0.5 as f32) }
                var card = ui.column().w_fill().p(8.0 as f32).gap(4.0 as f32).bg(fill)
                if !self.plain_rows { card = card.rounded(6.0 as f32).shadow(9.0 as f32, 2.0 as f32, theme.shadow) }
                card.children(fn(ptr<core.ui_core_t> ui) {
                    if i == 2 { self.plain_bar(ui, 1) }
                    var title = ui.text_mark()
                    ui.write_str('Card ')
                    ui.write_int(i)
                    ui.text_written(title).show()
                    if i % 4 == 1 {
                        ui.text('A longer text that wraps over a few lines of the card, 需要换行的一段文字。').muted().show()
                    }
                    if i % 5 == 2 { ui.button('Press').show() }
                    if i == self.inked {
                        ui.text('Text in another color').text_color(r.color_hex(0x3574f0)).show()
                    } else {
                        ui.text('Text in another color').show()
                    }
                    if self.widgets && i < 6 {
                        ui.row().gap(6.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
                            ui.checkbox_mut(&self.agreed, 'Agree').show()
                            ui.switch_mut(&self.turned, 'On').show()
                            ui.button('Ghost').ghost().show()
                            ui.row().p(3.0 as f32).bg(theme.surface).hover(fn(core.style_t style):core.style_t {
                                return style.bg(r.color_hex(0xbfdbfe)).rounded(4.0 as f32)
                            }).children(fn(ptr<core.ui_core_t> ui) {
                                ui.text('Hover').show()
                            })
                        })
                    }
                    if self.nested && i % 6 == 3 {
                        ui.container_begin(ui.scroll().w_fill().h_px(46.0 as f32))
                        var k = 0
                        for k < 8 {
                            var line = ui.text_mark()
                            ui.write_str('inner ')
                            ui.write_int(k)
                            ui.text_written(line).show()
                            k += 1
                        }
                        ui.container_end()
                    }
                })
                i += 1
            }
        })
        ui.container_end()
        if self.listed {
            ui.column().w_px(110.0 as f32).h_fill().children(fn(ptr<core.ui_core_t> ui) {
                ui.list(300).row_height(21.0 as f32).fill().show(fn(ptr<core.ui_core_t> ui, int i) {
                    var ground = theme.background
                    if i % 2 == 1 { ground = r.color_hex(0xf6f8fa) }
                    ui.row().fill().px(6.0 as f32).gap(4.0 as f32).bg(ground).children(fn(ptr<core.ui_core_t> ui) {
                        var number = ui.text_mark()
                        ui.write_int(i)
                        ui.text_written(number).show()
                        ui.spacer()
                        var area = ui.custom_area(0 as u32, core.sizing_fixed(30.0 as f32), core.sizing_fixed(9.0 as f32))
                        if !self.unrevised { area = area.revision((i * 2 + self.shade) as u64) }
                        area.show()
                    })
                })
            })
            return
        }
        ui.container_begin(ui.scroll().w_px(110.0 as f32).h_fill())
        var j = 0
        for j < 40 {
            ui.row().w_fill().h_px(20.0 as f32).px(6.0 as f32).items_center().children(fn(ptr<core.ui_core_t> ui) {
                ui.text('side').show()
            })
            j += 1
        }
        ui.container_end()
    })
}

const WIDTH = 420
const HEIGHT = 300

fn feed(ptr<core.app_runner_t> runner, f32 x, f32 y, f32 wheel):void {
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = x
    runner.ui.ctx.input.pointer_y = y
    runner.ui.ctx.input.scroll = wheel
}

// The button goes down, or up when it was held.
fn hold(ptr<core.app_runner_t> runner, bool press, bool held):void {
    runner.ui.ctx.input.pressed = press && !held
    runner.ui.ctx.input.released = held
    runner.ui.ctx.input.down = press && !held
}

// Two steps in each channel. The mask of a stroke is kept and drawn again wherever the same stroke is, so that it goes
// by the place where it was drawn first.
fn nearly(u32 a, u32 b):bool {
    var shift = 0 as u32
    for shift < 32 {
        var d = (((a >> shift) & 255) as int) - (((b >> shift) & 255) as int)
        if d > 2 || d < -2 { return false }
        shift += 8
    }
    return true
}

fn first_difference(vec<u32> a, vec<u32> b):int {
    if a.len() != b.len() { return 0 }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] && !nearly(a[i], b[i]) { return i }
        i += 1
    }
    return -1
}

fn bytes_differ(anyptr a, anyptr b, int count):bool {
    return libc.memcmp(a, b, count as u64) != 0
}

// The first node that was built or linked otherwise.
fn builds_differ(ptr<core.ui_core_t> a, ptr<core.ui_core_t> b):int {
    if a.tree.nodes.len() != b.tree.nodes.len() || a.elements.len() != b.elements.len() { return 0 }
    var i = 0
    for i < a.tree.nodes.len() {
        var p = &a.tree.nodes[i]
        var q = &b.tree.nodes[i]
        if bytes_differ(&p.style as anyptr, &q.style as anyptr, @sizeof(core.style_t)) { return i }
        if p.parent != q.parent || p.first != q.first || p.last != q.last || p.next != q.next || p.end != q.end { return i }
        if p.content_w != q.content_w || p.content_h != q.content_h || p.min_content != q.min_content || p.baseline != q.baseline || p.shrink != q.shrink { return i }
        var c = &a.elements[i]
        var d = &b.elements[i]
        if bytes_differ(c as anyptr, d as anyptr, @offsetof(core.ui_core_content_t, text_ellipsis)) { return i }
        if c.text_ellipsis != d.text_ellipsis || c.text_lines_end - c.text_lines_start != d.text_lines_end - d.text_lines_start { return i }
        i += 1
    }
    return -1
}

fn places_differ(ptr<core.ui_core_t> a, ptr<core.ui_core_t> b):int {
    if a.tree.nodes.len() != b.tree.nodes.len() { return 0 }
    var i = 0
    for i < a.tree.nodes.len() {
        var p = a.tree.nodes[i].rect
        var q = b.tree.nodes[i].rect
        if p.x != q.x || p.y != q.y || p.w != q.w || p.h != q.h { return i }
        var c = a.layout_clips[i]
        var d = b.layout_clips[i]
        if c.x != d.x || c.y != d.y || c.w != d.w || c.h != d.h { return i }
        i += 1
    }
    return -1
}

// Whether the bar of the window answers the same in both, and is found where it lies.
fn bars_differ(ptr<core.app_runner_t> a, ptr<core.app_runner_t> b, ptr<page_t> p, ptr<page_t> q):bool {
    if p.bar.hovered != q.bar.hovered || p.bar.pressed != q.bar.pressed { return true }
    if p.bar_hovers != q.bar_hovers || p.bar_holds != q.bar_holds || p.bar_clicks != q.bar_clicks { return true }
    var (known, full) = a.ui.ctx.full_rect_of(p.bar.id)
    var (known_b, full_b) = b.ui.ctx.full_rect_of(q.bar.id)
    if !known || !known_b || full.x != p.bar_at || full.y != p.bar_at / 2.0 as f32 || full.w != p.bar_wide { return true }
    var x = full.x + full.w / 2.0 as f32
    var y = full.y + full.h / 2.0 as f32
    var hit = a.ui.ctx.pointer_hit(x, y)
    var hit_b = b.ui.ctx.pointer_hit(x, y)
    return bytes_differ(&full as anyptr, &full_b as anyptr, @sizeof(r.rect_t)) || hit.has_widget != hit_b.has_widget || hit.widget != hit_b.widget
}

// What is published of the layout, for the focus and for painting.
fn published_differs(ptr<core.ui_core_t> a, ptr<core.ui_core_t> b):int {
    var n = a.tree.nodes.len()
    if a.ctx.layers.len() != n || b.ctx.layers.len() != n || a.ctx.opacities.len() != n || b.ctx.opacities.len() != n { return 0 }
    a.ctx.take_layout()
    b.ctx.take_layout()
    if a.ctx.layout_nodes.len() != n || b.ctx.layout_nodes.len() != n || a.layout_clips_px.len() != n || b.layout_clips_px.len() != n { return 0 }
    var i = 0
    for i < n {
        if a.ctx.layers[i] != b.ctx.layers[i] || a.ctx.opacities[i] != b.ctx.opacities[i] { return i }
        if bytes_differ(&a.layout_clips_px[i] as anyptr, &b.layout_clips_px[i] as anyptr, @sizeof(r.irect_t)) { return i }
        var p = &a.ctx.layout_nodes[i]
        var q = &b.ctx.layout_nodes[i]
        if p.parent != q.parent || p.scroll_x != q.scroll_x || p.scroll_y != q.scroll_y || p.has_pin != q.has_pin || p.pans != q.pans { return i }
        if p.rect.x != q.rect.x || p.rect.y != q.rect.y || p.rect.w != q.rect.w || p.rect.h != q.rect.h { return i }
        if p.clip.x != q.clip.x || p.clip.y != q.clip.y || p.clip.w != q.clip.w || p.clip.h != q.clip.h { return i }
        i += 1
    }
    return -1
}

fn run(int steps, f32 scale):void {
    var app_a = page_t{count: 30, marked: 2, nested: true, banner: true, widgets: true}
    var app_b = page_t{count: 30, marked: 2, nested: true, banner: true, widgets: true}
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var target_a = core.offscreen_new(WIDTH as f32, HEIGHT as f32, scale)
    var target_b = core.offscreen_new(WIDTH as f32, HEIGHT as f32, scale)
    var runner_a = core.app_runner_new_theme(core.app_runner_app_with_paint(&app_a), WIDTH as f32, HEIGHT as f32, theme)
    var runner_b = core.app_runner_new_theme(core.app_runner_app_with_paint(&app_b), WIDTH as f32, HEIGHT as f32, theme)
    runner_a.start()
    runner_b.start()
    var now = 0.0
    var reused = 0
    var bad = 0
    var moved = 0
    var recolored = 0
    var slid = 0
    var held = false
    var x = 100.0 as f32
    var y = 150.0 as f32
    var step = 0
    for step < steps {
        var what = random(24)
        if what == 0 { app_a.marked = random(app_a.count) }
        if what == 1 { app_a.count = 12 + random(30) }
        if what == 2 { app_a.nested = !app_a.nested }
        if what == 3 { app_a.plain_rows = !app_a.plain_rows }
        if what == 4 { app_a.banner = !app_a.banner }
        if what == 5 { app_a.see_through = !app_a.see_through }
        if what == 6 { app_a.listed = !app_a.listed }
        if what == 7 { app_a.shade = 1 - app_a.shade }
        if what == 8 { app_a.unrevised = !app_a.unrevised }
        if what == 9 { app_a.widgets = !app_a.widgets }
        if what == 10 { app_a.agreed = !app_a.agreed }
        if what == 11 { app_a.turned = !app_a.turned }
        if what == 12 || what == 13 { app_a.inked = random(5) }
        app_b.widgets = app_a.widgets
        app_b.agreed = app_a.agreed
        app_b.turned = app_a.turned
        app_b.inked = app_a.inked
        app_b.listed = app_a.listed
        app_b.shade = app_a.shade
        app_b.unrevised = app_a.unrevised
        app_b.marked = app_a.marked
        app_b.count = app_a.count
        app_b.nested = app_a.nested
        app_b.plain_rows = app_a.plain_rows
        app_b.banner = app_a.banner
        app_b.see_through = app_a.see_through
        if what > 13 && what < 18 {
            app_a.bar_at = random(180) as f32 / 4.0 as f32
            if what == 14 { app_a.bar_wide = 10.0 as f32 + random(90) as f32 / 3.0 as f32 }
        }
        app_b.bar_at = app_a.bar_at
        app_b.bar_wide = app_a.bar_wide
        if random(4) == 0 {
            x = random(WIDTH) as f32
            y = random(HEIGHT) as f32
        }
        // On the bar, or where it may come by.
        if random(16) == 0 {
            x = 20.0 as f32 + random(40) as f32 / 2.0 as f32
            y = x / 2.0 as f32 + 4.0 as f32
        }
        var press = y < 40.0 as f32 && random(3) == 0
        var wheel = 0.0 as f32
        if random(3) > 0 { wheel = (random(61) - 24) as f32 }
        feed(&runner_a, x, y, wheel)
        feed(&runner_b, x, y, wheel)
        hold(&runner_a, press, held)
        hold(&runner_b, press, held)
        held = press && !held
        if random(40) == 0 {
            target_a.invalidate()
            target_b.invalidate()
        }
        now += 0.016
        target_a.frame(&runner_a, now)
        if runner_a.ui.tree_reused {
            reused += 1
            if runner_a.ui.before.looks.len() > 0 { recolored += 1 }
            if runner_a.ui.before.looks_moved > 0 { slid += 1 }
        }
        if target_a.target.last_had_move { moved += 1 }
        target_b.frame(&runner_b, now)
        runner_b.ui.tree_painted = false
        runner_b.ui.before.serial = 0
        var at = first_difference(target_a.target.pixels, target_b.target.pixels)
        var node = places_differ(&runner_a.ui, &runner_b.ui)
        if node < 0 { node = builds_differ(&runner_a.ui, &runner_b.ui) }
        if node < 0 { node = published_differs(&runner_a.ui, &runner_b.ui) }
        if node < 0 && bars_differ(&runner_a, &runner_b, &app_a, &app_b) { node = 1 }
        if at >= 0 || node >= 0 {
            bad += 1
            if bad < 6 {
                var w = target_a.target.width as int
                println('step', step, 'what', what, 'wheel', wheel, 'reused', runner_a.ui.tree_reused, 'pixel', at % w, at / w, 'node', node)
            }
        }
        step += 1
    }
    check(bad == 0, 'a window that takes layouts over draws what one that does not draws')
    check(reused > steps / 8, 'many frames take the layout over')
    // The sides of the scrolled area lie between pixels at 1.25.
    if scale != 1.25 as f32 { check(moved > steps / 20, 'scrolled pixels move') }
    check(recolored > steps / 40, 'nodes in other colors leave the layout as it is')
    check(slid > steps / 80, 'a bar that moves leaves the layout as it is')
    g_holds += app_a.bar_holds
    g_clicks += app_a.bar_clicks
    println('scale', scale, 'reused', reused, 'moved', moved, 'recolored', recolored, 'slid', slid, 'clicked', app_a.bar_clicks, 'of', steps)
}

// A bar that comes under the pointer, or leaves it, is hovered, or not, in the frame it moves in.
fn moved_under_the_pointer() {
    var app = page_t{count: 12, marked: 2, bar_wide: 30.0 as f32}
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var target = core.offscreen_new(WIDTH as f32, HEIGHT as f32, 2.0 as f32)
    var runner = core.app_runner_new_theme(core.app_runner_app_with_paint(&app), WIDTH as f32, HEIGHT as f32, theme)
    runner.start()
    var now = 0.0
    var i = 0
    for i < 80 {
        // At 40 it covers the pointer, elsewhere it does not.
        var on = i % 8 > 3
        if on { app.bar_at = 40.0 as f32 } else { app.bar_at = (i % 8) as f32 }
        feed(&runner, 50.0 as f32, 24.0 as f32, 0.0 as f32)
        hold(&runner, i % 8 == 5, i % 8 == 6)
        var clicks = app.bar_clicks
        now += 0.016
        target.frame(&runner, now)
        var (known, full) = runner.ui.ctx.full_rect_of(app.bar.id)
        check(known && full.x == app.bar_at && full.w == 30.0 as f32, 'a bar that moved is published where it lies')
        check(app.bar.hovered == on, 'a bar that moved under the pointer is hovered in that frame')
        check((app.bar_clicks > clicks) == (i % 8 == 6), 'a bar that moved under the pointer is clicked')
        // The other one lies in a card.
        if i % 8 == 2 || i % 8 == 3 { check(runner.ui.tree_reused && runner.ui.before.looks_moved == 2, 'a bar with an id moves without a layout') }
        i += 1
    }
}

fn main() {
    moved_under_the_pointer()
    run(900, 2.0 as f32)
    run(500, 1.5 as f32)
    run(500, 1.0 as f32)
    run(300, 1.25 as f32)
    run(300, 3.0 as f32)
    check(g_holds > 20 && g_clicks > 10, 'the bar is held and clicked')
    println('tree_reuse tests:', g_pass, 'passed,', g_fail, 'failed')
    assert(g_fail == 0)
}
