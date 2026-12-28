import cpui.core as core
import cpui.render as r
import cpui.icons as icons
import allocator as ac

// Port of crates/cpui/tests/integration/icons.rs. The button tests (an icon inside a button takes no
// pointer; an icon-only button is square and keeps its name) wait for Button::icon, which this
// port's button does not have yet.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

type page_app_t:core.app_t = struct {
    r.rect_t icon
    bool hovered
    r.rect_t text_button
}

pub fn page_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var icon = ui.icon(icons.ICON_FOLDER).text_color(r.color_hex(0xff0000)).response()
        self.icon = icon.rect()
        self.hovered = icon.hovered
        self.text_button = ui.button('文字').response().rect()
    })
}

// How many pixels of `rect` are close to `color`.
fn count(ptr<core.offscreen_t> target, r.rect_t rect, u32 color):int {
    var image = target.snapshot()
    var n = 0
    var y = rect.y as u32
    for y < (rect.y + rect.h) as u32 {
        var x = rect.x as u32
        for x < (rect.x + rect.w) as u32 {
            var p = image.pixels[(y * image.width + x) as int]
            if channel_near(p, color, 16) && channel_near(p, color, 8) && channel_near(p, color, 0) { n += 1 }
            x += 1
        }
        y += 1
    }
    return n
}

fn channel_near(u32 p, u32 color, u32 shift):bool {
    var a = ((p >> shift) & 0xff) as int
    var b = ((color >> shift) & 0xff) as int
    var d = a - b
    if d < 0 { d = -d }
    return d < 60
}

fn test_an_icon_is_sized_by_the_text_and_takes_its_color() {
    var app = page_app_t{}
    var target = core.offscreen_new(400.0, 100.0, 1.0)
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 400.0, 100.0)
    runner.start()
    target.frame(&runner, 0.0)
    target.frame(&runner, 0.016)
    // Two pixels larger than the text by default.
    var side = core.theme_light(true).font_size + 2.0
    check(app.icon.w == side && app.icon.h == side, 'an icon is 2 pixels larger than the font')
    check(count(&target, app.icon, 0xff0000) > 20, 'the icon is drawn in its color')

    // An icon reports hover, for tooltips.
    runner.push_pointer_move(app.icon.x + 8.0, app.icon.y + 8.0)
    target.frame(&runner, 0.032)
    check(app.hovered, 'an icon reports hover for tooltips')
}

type one_app_t:core.app_t = struct {
    int name
    f32 size
}

pub fn one_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(4.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.icon(self.name).size(self.size).text_color(r.color_hex(0x000000)).show()
    })
}

// Every icon, at sizes 12 and 14 at 1x and 16 and 24 at 2x, draws, and only inside its square.
fn every_icon_at(f32 size, f32 scale, ptr<int> barely, ptr<int> leaves) {
    var app = one_app_t{size: size}
    var target = core.offscreen_new(40.0, 40.0, scale)
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 40.0, 40.0)
    runner.start()
    var lo = (scale * 4.0) as u32
    var hi = ((size + 4.0) * scale) as u32
    var now = 0.0
    var name = 0
    for name < icons.icon_count() {
        app.name = name
        target.invalidate()
        target.frame(&runner, now)
        now += 0.016
        var image = target.snapshot()
        var inked = 0 as u32
        var outside = 0
        var n = image.pixels.len()
        var i = 0
        for i < n {
            var p = image.pixels[i]
            var x = (i as u32) % image.width
            var y = (i as u32) / image.width
            inked += 0xff - (p & 0xff)
            var within = x >= lo && x < hi && y >= lo && y < hi
            if !within && (p & 0xff) < 0xff { outside += 1 }
            i += 1
        }
        // The three dots of "more" have little over a pixel's worth of ink at the smallest.
        if inked <= 0xff {
            *barely = *barely + 1
            println('barely draws:', icons.icon_name(name), size)
        }
        if outside != 0 {
            *leaves = *leaves + 1
            println('leaves its square:', icons.icon_name(name), size, scale, outside)
        }
        name += 1
    }
}

fn test_every_icon_draws_within_its_square_at_every_size() {
    var barely = 0
    var leaves = 0
    every_icon_at(12.0, 1.0, &barely, &leaves)
    every_icon_at(14.0, 1.0, &barely, &leaves)
    every_icon_at(16.0, 2.0, &barely, &leaves)
    every_icon_at(24.0, 2.0, &barely, &leaves)
    check(barely == 0, 'every icon draws at every size')
    check(leaves == 0, 'every icon stays within its square at every size')
}

type dash_app_t:core.app_t = struct {
    int frames
}

pub fn dash_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.icon(icons.ICON_MINUS).size(16.0).text_color(r.color_hex(0x000000)).show()
}

// Down the middle, across the one line of Minus: a full pixel and at most one in part, rather than
// two grey ones.
fn dash_on_whole_pixels(f32 scale):bool {
    var app = dash_app_t{}
    var target = core.offscreen_new(24.0, 24.0, scale)
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 24.0, 24.0)
    runner.start()
    target.frame(&runner, 0.0)
    var image = target.snapshot()
    var x = (scale * 8.0) as u32
    var full = false
    var ink = 0
    var y = 0 as u32
    for y < image.height {
        var v = image.pixels[(y * image.width + x) as int] & 0xff
        if v < 0xf0 {
            ink += 1
            if v == 0 { full = true }
        }
        y += 1
    }
    if !(full && ink <= 2) { println('minus at', scale, ': full', full, 'ink', ink) }
    return full && ink <= 2
}

fn test_a_straight_line_of_an_icon_falls_on_whole_pixels() {
    check(dash_on_whole_pixels(1.0), 'Minus falls on whole pixels at 1x')
    check(dash_on_whole_pixels(1.25), 'Minus falls on whole pixels at 1.25x')
}

// icon_slot: a built-in icon in the color asked for, or a bitmap fitted inside the square, keeping
// its aspect ratio, centered by margins.
type slot_app_t:core.app_t = struct {
    core.icon_source_t named
    core.icon_source_t wide
    core.icon_source_t tall
    core.icon_source_t empty
    u32 named_node
    u32 wide_node
    u32 tall_node
    u32 empty_node
    u32 row_node
}

pub fn slot_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.row_node = ui.open(core.style_row(), core.ui_core_content_box())
    self.named_node = ui.icon_slot(&self.named, 20.0, r.color_hex(0x0000ff))
    self.wide_node = ui.icon_slot(&self.wide, 20.0, r.color_hex(0x0000ff))
    self.tall_node = ui.icon_slot(&self.tall, 20.0, r.color_hex(0x0000ff))
    self.empty_node = ui.icon_slot(&self.empty, 20.0, r.color_hex(0x0000ff))
    ui.tree.close()
}

fn bitmap_of(u32 w, u32 h):core.bitmap_t {
    var pixels = vec<u8>.alloc(&ac.heap, 0xff as u8, (w * h * 4) as int)
    var made = core.bitmap_from_rgba(w, h, &pixels[0] as anyptr, pixels.len())
    pixels.deinit()
    return made.bitmap
}

fn rect_is(r.rect_t a, f32 x, f32 y, f32 w, f32 h):bool {
    return a.x == x && a.y == y && a.w == w && a.h == h
}

fn test_icon_slot() {
    var app = slot_app_t{
        named: core.icon_named(icons.ICON_PLUS),
        wide: core.icon_bitmap(bitmap_of(40, 20)),
        tall: core.icon_bitmap(bitmap_of(20, 40)),
        empty: core.icon_bitmap(core.bitmap_t{}),
    }
    var target = core.offscreen_new(200.0, 60.0, 1.0)
    var runner = core.app_runner_new(core.app_runner_app_for(&app), 200.0, 60.0)
    runner.start()
    target.frame(&runner, 0.0)
    var row = runner.ui.tree.nodes[app.row_node].rect
    var named = runner.ui.tree.nodes[app.named_node].rect
    var empty = runner.ui.tree.nodes[app.empty_node].rect
    check(rect_is(named, row.x, row.y, 20.0, 20.0), 'a named icon slot is its size, square')
    check(rect_is(runner.ui.tree.nodes[app.wide_node].rect, row.x + 20.0, row.y + 5.0, 20.0, 10.0), 'a wide bitmap fits the width, centered down')
    check(rect_is(runner.ui.tree.nodes[app.tall_node].rect, row.x + 45.0, row.y, 10.0, 20.0), 'a tall bitmap fits the height, centered across')
    check(empty.w == 0.0 && empty.h == 0.0, 'an empty bitmap takes no room')
    check(count(&target, named, 0x0000ff) > 10, 'a named icon slot draws in its color')
    check(app.named.eq(core.icon_named(icons.ICON_PLUS)) && !app.named.eq(core.icon_named(icons.ICON_MINUS)) && !app.named.eq(app.wide), 'icon sources compare by name')
    check(app.wide.eq(app.wide) && !app.wide.eq(app.tall), 'bitmap icon sources compare by bitmap')
}

fn main() {
    test_an_icon_is_sized_by_the_text_and_takes_its_color()
    test_every_icon_draws_within_its_square_at_every_size()
    test_a_straight_line_of_an_icon_falls_on_whole_pixels()
    test_icon_slot()
    println('ui_icon tests:', g_pass, 'passed,', g_fail, 'failed')
}
