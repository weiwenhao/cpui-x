#!target darwin

import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// What a program does over and over keeps no more memory the longer it runs: malloc says how many blocks it has given
// out. Each thing is done until the caches have what they keep, then 200 times more. benchmark/soak.x is the same for
// every widget and thousands of rounds, and says how much.

const SETTLED = 100
const ROUNDS = 200

type malloc_statistics_t = struct {
    u32 blocks
    u64 in_use
    u64 max_in_use
    u64 allocated
}

#linkid malloc_zone_statistics
fn zone_statistics(anyptr zone, ptr<malloc_statistics_t> out)

fn blocks_in_use():int {
    var s = malloc_statistics_t{}
    zone_statistics(0 as anyptr, &s)
    return s.blocks as int
}

const NEW_IDS = 0
const TITLE = 1
const COPY = 2
const COPY_SELECTION = 3
const DIALOGS = 4
const WALLPAPER = 5
const KINDS = 6

type app_t:core.app_t = struct {
    int kind
    int round
    vec<core.select_option_t> options
    int choice
    vec<int> picks
    string text
    core.date_t day
    f64 value
    core.tree_option_t folder
    r.rect_t field
}

pub fn app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.kind == NEW_IDS { ui.key(self.round as u64, fn(ptr<core.ui_core_t> ui) { self.widgets(ui) }) }
    if self.kind == TITLE {
        var m = ui.text_mark()
        ui.write_str('Document ')
        ui.write_int(self.round)
        ui.set_title_written(m)
        ui.text('body').show()
    }
    if self.kind == COPY { ui.copy_text('copied') }
    if self.kind == COPY_SELECTION { self.field = ui.text_input(&self.text).response().rect() }
    if self.kind == DIALOGS {
        if self.round % 4 == 0 { ui.open_dialog('ask') }
        if self.round % 4 == 2 { ui.close_dialog('ask') }
        ui.dialog('ask').title('Dialog').children(fn(ptr<core.ui_core_t> ui) { self.widgets(ui) })
    }
    if self.kind == WALLPAPER { ui.text('over the image').show() }
}

fn app_t.widgets(*self, ptr<core.ui_core_t> ui):void {
    ui.text_input(&self.text).show()
    ui.combobox(&self.choice, self.options).show()
    ui.multi_combobox(&self.picks, self.options).show()
    ui.select_box(&self.choice, self.options).show()
    ui.number_input(&self.value, 0.0, 100.0, true).show()
    ui.slider_mut(&self.value, 0.0, 100.0, true).show()
    ui.date_picker(&self.day).show()
    ui.avatar('Ada Lovelace').show()
    ui.tree_view(&self.folder).children(fn(ptr<core.tree_ui_t> tree) { tree.item(1, 'src').show() })
}

fn app_t.round_of(*self, ptr<tk.harness_t> h):void {
    var input = h.input()
    if self.kind == COPY_SELECTION {
        if self.round == 1 {
            input.has_pointer = true
            input.pointer_x = self.field.x + 10.0
            input.pointer_y = self.field.y + 10.0
            input.pressed = true
            input.down = true
        }
        if self.round == 2 { input.released = true; input.down = false }
        if self.round == 3 { input.push_shortcut(core.shortcut_command(core.keycode_char(97), true), true) }
        if self.round > 3 { input.push_shortcut(core.shortcut_command(core.keycode_char(99), true), true) }
    }
    if self.kind == WALLPAPER {
        var side = 300 + self.round % 7
        h.runner.width = side as f32
        h.target.target.resize_surface(side as i32, 300, 1.0)
    }
    h.now += 0.016
    h.frame()
    self.round += 1
}

fn main() {
    [string; 6] names = ['widgets with new ids', 'a title that changes', 'text copied by the app', 'a selection copied', 'a dialog that opens and closes', 'an image behind a window that changes its size']
    var rgba = vec<u8>.alloc(&ac.heap, 128 as u8, 8 * 8 * 4)
    var wallpaper = r.wallpaper_new(8, 8, &rgba[0] as anyptr, rgba.len(), 0.5, r.WALLPAPER_FIT_FILL)
    for kind in 0..KINDS {
        var app = app_t{kind: kind, text: 'some text', choice: 1, day: core.date_new(2026, 12, 28)}
        app.options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
        app.options.push(core.select_option(0, 'Berlin'))
        app.options.push(core.select_option(1, 'Lisbon'))
        app.picks = vec<int>.alloc(&ac.heap, 0, 0)
        var h = tk.window(core.app_runner_app_for(&app))
        if kind == WALLPAPER { h.target.target.state.set_wallpaper(&wallpaper.value) }
        for i in 0..SETTLED { app.round_of(&h) }
        var before = blocks_in_use()
        for i in 0..ROUNDS { app.round_of(&h) }
        var grown = blocks_in_use() - before
        tk.check(grown < ROUNDS / 4, tk.cat3(names[kind], ' keep blocks: ', tk.itoa(grown)))
        if kind == COPY_SELECTION { tk.check(h.output.has_clipboard && h.output.clipboard == 'some text', 'the selection is copied') }
    }
    tk.report('memory')
}
