#!target darwin

import allocator as ac
import libc
import cpui.examples.gallery
import cpui.src.core
import cpui.src.icons
import cpui.src.render

// The memory of a program that runs for days: each block does one thing over and over and says how much is in use
// after 100, 1000 and 5000 rounds of it. A buffer or a cache levels off; what is lost grows with the rounds.
//
//   ONLY=3 runs block 3 alone; ROUNDS=20000 changes the last count. In use is what malloc has given out, which only macOS
//   says.

type block_t = struct {
    string name
    fn(ptr<soak_t>, ptr<core.ui_core_t>):void ui
}

type soak_t:core.app_t = struct {
    int block
    int round
    u32 seed
    gallery.gallery_t page
    vec<block_t> blocks
    vec<core.select_option_t> options
    vec<core.table_column_t> columns
    core.bitmap_t bitmap
    string line
    string area
    int choice
    int number
    f64 value
    f64 high
    f32 split
    bool on
    core.date_t day
    core.calendar_span_t span
    core.time_t time
    render.color_t color
    core.tree_option_t folder
    core.layout_point_t at
    vec<int> picks
    render.rect_t target
}

pub fn soak_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.blocks[self.block].ui(self, ui)
}

fn px(f32 v):core.sizing_t { return core.sizing_fixed(v) }

// A text no frame has shown before.
fn fresh(ptr<core.ui_core_t> ui, int round, int i) {
    var m = ui.text_mark()
    ui.write_str('窗口 row ')
    ui.write_int(round * 40 + i)
    ui.text_written(m).show()
}

fn texts(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.column().fill().children(fn(ptr<core.ui_core_t> ui) {
        for i in 0..20 { fresh(ui, s.round, i) }
        var m = ui.text_mark()
        for i in 0..40 { ui.write_int(s.round * 7 + i); ui.write_str(' words that wrap ') }
        ui.text_written(m).wrap(true).show()
        m = ui.text_mark()
        ui.write_int(s.round)
        ui.text_written(m).text_px(12.0 + (s.round % 97) as f32 * 0.37).mono().show()
    })
}

// Other characters each round, as in a long text that is read: more of them than are kept.
fn many_glyphs(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.column().fill().children(fn(ptr<core.ui_core_t> ui) {
        for line in 0..20 {
            var m = ui.text_mark()
            for i in 0..40 {
                var c = 0x4e00 + (s.round * 800 + line * 40 + i) % 20000
                [u8; 3] bytes = [(0xe0 | (c >> 12)) as u8, (0x80 | ((c >> 6) & 0x3f)) as u8, (0x80 | (c & 0x3f)) as u8]
                ui.write_bytes(&bytes[0] as anyptr, 3)
            }
            ui.text_written(m).text_px(14.0 + (s.round % 3) as f32).show()
        }
    })
}

fn every_widget(ptr<soak_t> s, ptr<core.ui_core_t> ui) { s.page.ui(ui) }

fn new_ids(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.key(s.round as u64 + 1000, fn(ptr<core.ui_core_t> ui) { controls(s, ui) })
    })
}

fn controls(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.text_input(&s.line).show()
    ui.textarea(&s.area).show()
    ui.combobox(&s.choice, s.options).show()
    ui.select_box(&s.choice, s.options).show()
    ui.multi_combobox(&s.picks, s.options).show()
    ui.number_input(&s.value, 0.0, 100.0, true).show()
    ui.slider_mut(&s.value, 0.0, 100.0, true).show()
    ui.range_slider(&s.value, &s.high, 0.0, 100.0, true).show()
    ui.switch_mut(&s.on, 'Switch').show()
    ui.checkbox_mut(&s.on, 'Check').show()
    ui.calendar(&s.day).show()
    ui.date_picker(&s.day).show()
    ui.time_input(&s.time).show()
    ui.color_picker(&s.color).show()
    ui.accordion().default_open(0).children(fn(ptr<core.ui_accordion_ui_t> a) {
        a.item('First').children(fn(ptr<core.ui_core_t> ui) { ui.text('Answer').show() })
        a.item('Second').children(fn(ptr<core.ui_core_t> ui) { ui.text('Answer').show() })
    })
    ui.collapsible('More').children(fn(ptr<core.ui_core_t> ui) { ui.text('Inside').show() })
    ui.tree_view(&s.folder).children(fn(ptr<core.tree_ui_t> tree) {
        tree.item(1, 'src').default_open(true).children(fn(ptr<core.tree_ui_t> tree) { tree.item(2, 'main.x').show() })
    })
    ui.table(s.columns, 40).h_px(100.0).show(fn(ptr<core.ui_table_row_t> row, int i) { row.text('cell').show(); row.text('cell').show() })
    ui.list(500).row_height(20.0).h_px(100.0).show(fn(ptr<core.ui_core_t> ui, int i) { ui.text('row').show() })
    ui.list(500).estimated_row_height(20.0).h_px(100.0).show(fn(ptr<core.ui_core_t> ui, int i) { ui.text('row').show() })
    ui.resizable(&s.split).min(50.0).max(300.0).first(fn(ptr<core.ui_core_t> ui) { ui.text('left').show() }).second(fn(ptr<core.ui_core_t> ui) { ui.text('right').show() })
    ui.pagination(&s.number, 20).show()
    ui.spinner().show()
    ui.progress_unknown().show()
    ui.reveal('more', s.round % 2 == 0).children(fn(ptr<core.ui_core_t> ui, f32 shown) { ui.text('revealed').show() })
}

// Another whole screen every 5 rounds.
fn screens(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    var at = s.round / 5 % 4
    if at == 0 { s.page.ui(ui) }
    if at == 1 { ui.scroll().fill().children(fn(ptr<core.ui_core_t> ui) { controls(s, ui) }) }
    if at == 2 { texts(s, ui) }
}

// Each is open for 6 rounds, with a title of its own.
fn dialogs(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    [string; 4] keys = ['dialog', 'ask', 'sheet', 'drawer']
    var key = keys[s.round / 12 % 4]
    if s.round % 12 == 0 { ui.open_dialog(key) }
    if s.round % 12 == 6 { ui.close_dialog(key) }
    ui.text('under').show()
    ui.dialog('dialog').title('Dialog').children(fn(ptr<core.ui_core_t> ui) { fresh(ui, s.round, 0); ui.text_input(&s.line).show() })
    ui.alert_dialog('ask', 'Delete?').description('It is gone then.').danger().show()
    ui.sheet('sheet').title('Sheet').children(fn(ptr<core.ui_core_t> ui) { fresh(ui, s.round, 1) })
    ui.drawer('drawer').title('Drawer').children(fn(ptr<core.ui_core_t> ui) { fresh(ui, s.round, 2) })
}

fn popups(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    var kind = s.round / 12 % 5
    ui.column().p(20.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        var a = ui.button('Popover').tooltip('Tip').response()
        ui.popover(a).children(fn(ptr<core.ui_core_t> ui) { fresh(ui, s.round, 0) })
        var b = ui.button('Menu').response()
        ui.dropdown_menu(b).children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('Copy').icon(core.icon_named(icons.ICON_COPY)).show()
            ui.submenu('Recent').children(fn(ptr<core.ui_core_t> ui) { ui.menu_item('main.x').show() })
        })
        var c = ui.button('Card').response()
        ui.hover_card(c).children(fn(ptr<core.ui_core_t> ui) { fresh(ui, s.round, 1) })
        var d = ui.button('Context').response()
        ui.context_menu(d).children(fn(ptr<core.ui_core_t> ui) { ui.menu_item('Rename').show() })
        var e = ui.select_box(&s.choice, s.options).response()
        if kind == 0 { s.target = a.rect() }
        if kind == 1 { s.target = b.rect() }
        if kind == 2 { s.target = c.rect() }
        if kind == 3 { s.target = d.rect() }
        if kind == 4 { s.target = e.rect() }
    })
}

fn combobox(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.column().p(20.0).children(fn(ptr<core.ui_core_t> ui) { s.target = ui.combobox(&s.choice, s.options).response().rect() })
}

fn toasts(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    if s.round % 10 == 0 { ui.toast('Saved').description('All of it.').success().show() }
    ui.text('under').show()
}

fn theme(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    if s.round % 20 == 0 { ui.set_appearance(core.APPEARANCE_LIGHT) }
    if s.round % 20 == 10 { ui.set_appearance(core.APPEARANCE_DARK) }
    s.page.ui(ui)
}

fn zoom(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.set_zoom(0.8 + (s.round % 211) as f32 * 0.005)
    s.page.ui(ui)
}

fn language(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    [string; 4] tags = ['en', 'zh-CN', 'ja', 'ko']
    ui.set_language(tags[s.round / 3 % 4])
    s.page.ui(ui)
}

fn images(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.image(s.bitmap).size(px(37.0), px(37.0)).show()
    ui.image(s.bitmap).size(px(80.0), px(60.0)).show()
}

fn long_lists(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.list(1000000).row_height(24.0).fill().show(fn(ptr<core.ui_core_t> ui, int i) { fresh(ui, 0, i) })
}

fn uneven_lists(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.list(20000).estimated_row_height(24.0).fill().show(fn(ptr<core.ui_core_t> ui, int i) { fresh(ui, 0, i) })
}

fn typing(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    ui.column().p(20.0).children(fn(ptr<core.ui_core_t> ui) { s.target = ui.textarea(&s.area).h_px(200.0).response().rect() })
}

fn drawing(ptr<soak_t> s, ptr<core.ui_core_t> ui) {
    var t = (s.round % 1009) as f32
    ui.row().p(20.0).gap(20.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(80.0 + t * 0.13).h_px(60.0 + t * 0.21).rounded(4.0 + t * 0.03).shadow_lg().bg(ui.theme.muted).border(1.0 + t * 0.003, ui.theme.border).show()
        ui.icon(icons.ICON_SEARCH).size(12.0 + t * 0.05).show()
        ui.icon(icons.ICON_COPY).text_color(render.color_hex(s.round as u32 * 7919 & 0xffffff)).show()
        ui.spinner().show()
    })
    ui.canvas(px(400.0), px(200.0)).paint(fn(ptr<core.painter_t> p) {
        p.rect(render.rect_new(t * 0.2, 3.0, 50.0, 20.0), p.theme().foreground)
    })
}

fn random(ptr<soak_t> s, int n):int {
    s.seed = s.seed * 1103515245 + 12345
    return ((s.seed >> 8) as int) % n
}

fn point(ptr<core.input_frame_t> input, f32 x, f32 y) {
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
}

fn click(ptr<soak_t> s, ptr<core.input_frame_t> input, int step) {
    if step == 1 {
        point(input, s.target.x + s.target.w / 2.0, s.target.y + s.target.h / 2.0)
    } else if step == 2 {
        input.pressed = true
        input.down = true
    } else if step == 3 {
        input.released = true
        input.down = false
    }
}

// The input of a round.
fn drive(ptr<soak_t> s, ptr<core.input_frame_t> input) {
    var name = s.blocks[s.block].name
    var r = s.round
    if name == 'every widget' || name == 'any input' {
        // Presses anywhere, types, scrolls, and leaves what opened with Esc.
        if r % 4 == 0 { point(input, random(s, 1040) as f32, random(s, 760) as f32) }
        if name == 'any input' {
            if r % 4 == 1 && r % 28 == 1 { input.secondary = true } else if r % 4 == 1 { input.pressed = true; input.down = true }
            if r % 4 == 2 { input.released = true; input.down = false }
            if r % 4 == 3 { input.push_text('a') }
            if r % 20 == 19 { input.keys.push(core.KEY_ESCAPE) }
        }
        if r % 37 < 5 { input.scroll = (random(s, 200) - 100) as f32 }
    } else if name == 'popups' {
        var step = r % 12
        if r / 12 % 5 == 3 && step == 2 { input.secondary = true } else { click(s, input, step) }
        if step == 9 { input.keys.push(core.KEY_ESCAPE) }
        if step == 10 { point(input, 700.0, 700.0) }
    } else if name == 'combobox' {
        var step = r % 16
        click(s, input, step)
        if step > 4 && step < 8 { input.push_text('o') }
        if step == 10 { input.keys.push(core.KEY_DOWN) }
        if step == 12 { input.keys.push(core.KEY_ENTER) }
        if step == 14 { input.keys.push(core.KEY_ESCAPE) }
    } else if name == 'long lists' || name == 'uneven lists' {
        point(input, 200.0, 300.0)
        input.scroll = 61.0
    } else if name == 'typing' {
        if r < 4 { click(s, input, r) }
        if r > 4 {
            var step = r % 40
            if step < 25 { input.push_text('字w ') }
            if step >= 25 && step < 30 { input.push_shortcut(core.shortcut_command(core.keycode_char(122), true), true) }
            if step == 32 { input.push_shortcut(core.shortcut_command(core.keycode_char(97), true), true) }
            if step == 33 { input.keys.push(core.KEY_BACKSPACE) }
        }
    }
}

type malloc_statistics_t = struct {
    u32 blocks
    u64 in_use
    u64 max_in_use
    u64 allocated
}

#linkid malloc_zone_statistics
fn zone_statistics(anyptr zone, ptr<malloc_statistics_t> out)

// The bytes and the blocks that malloc has given out.
fn in_use():(int, int) {
    var s = malloc_statistics_t{}
    zone_statistics(0 as anyptr, &s)
    return (s.in_use as int, s.blocks as int)
}

fn env_int(string name, int fallback):int {
    var raw = libc.getenv(name.to_cstr())
    if raw as anyptr == null { return fallback }
    return libc.atoi(raw) as int
}

fn blocks():vec<block_t> {
    var all = vec<block_t>.alloc(&ac.heap, block_t{name: '', ui: texts}, 0)
    all.push(block_t{name: 'new texts', ui: texts})
    all.push(block_t{name: 'new ids', ui: new_ids})
    all.push(block_t{name: 'screens', ui: screens})
    all.push(block_t{name: 'every widget', ui: every_widget})
    all.push(block_t{name: 'any input', ui: every_widget})
    all.push(block_t{name: 'dialogs', ui: dialogs})
    all.push(block_t{name: 'popups', ui: popups})
    all.push(block_t{name: 'combobox', ui: combobox})
    all.push(block_t{name: 'toasts', ui: toasts})
    all.push(block_t{name: 'theme', ui: theme})
    all.push(block_t{name: 'zoom', ui: zoom})
    all.push(block_t{name: 'language', ui: language})
    all.push(block_t{name: 'images', ui: images})
    all.push(block_t{name: 'long lists', ui: long_lists})
    all.push(block_t{name: 'uneven lists', ui: uneven_lists})
    all.push(block_t{name: 'typing', ui: typing})
    all.push(block_t{name: 'drawing', ui: drawing})
    all.push(block_t{name: 'window size', ui: every_widget})
    all.push(block_t{name: 'many glyphs', ui: many_glyphs})
    return all
}

fn picture(int round):core.bitmap_t {
    var rgba = vec<u8>.alloc(&ac.heap, (round % 251) as u8, 160 * 120 * 4)
    var made = core.bitmap_from_rgba(160, 120, &rgba[0] as anyptr, rgba.len())
    rgba.deinit()
    return made.bitmap
}

fn run(int block, int rounds) {
    var s = soak_t{block: block, blocks: blocks(), line: '', area: '', high: 80.0, split: 100.0, seed: 7}
    s.page = gallery.gallery_new()
    s.options = s.page.zones
    s.columns = s.page.file_columns
    s.day = core.date_new(2026, 12, 28)
    s.color = render.color_hex(0x2563eb)
    s.picks = vec<int>.alloc(&ac.heap, 0, 0)
    s.bitmap = picture(0)
    var name = s.blocks[block].name
    var target = core.offscreen_new(1040.0, 760.0, 1.0)
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&s), 1040.0, 760.0, core.theme_light(true))
    runner.start()
    [int; 3] at = [100, 1000, rounds]
    [int; 3] bytes = []
    [int; 3] count = []
    var next = 0
    for s.round < rounds {
        drive(&s, &runner.ui.ctx.input)
        var old = s.bitmap
        if name == 'images' { s.bitmap = picture(s.round) }
        if name == 'window size' {
            var w = 300 + s.round * 37 % 1400
            var h = 200 + s.round * 53 % 900
            runner.width = w as f32
            runner.height = h as f32
            target.target.resize_surface(w as i32, h as i32, 1.0)
        }
        target.frame(&runner, s.round as f64 / 60.0)
        if name == 'images' { old.rgba.deinit() }
        s.round += 1
        if s.round == at[next] {
            var (b, n) = in_use()
            bytes[next] = b
            count[next] = n
            next += 1
        }
    }
    var per = (rounds - 1000) as f64 / 1000.0
    println('SOAK|', name, '| kB', bytes[0] / 1024, bytes[1] / 1024, bytes[2] / 1024, '| blocks', count[0], count[1], count[2], '| per 1000: kB', (bytes[2] - bytes[1]) as f64 / 1024.0 / per, 'blocks', (count[2] - count[1]) as f64 / per)
    if libc.getenv('WAIT'.to_cstr()) as anyptr != null { libc.pause() }
}

fn main() {
    var only = env_int('ONLY', -1)
    var rounds = env_int('ROUNDS', 5000)
    for id in 0..19 {
        if only < 0 || only == id { run(id, rounds) }
    }
}
