#!target darwin

import allocator as ac
import cpui.src.core
import cpui.src.desktop
import cpui.src.font.{font_data_t, font_load, font_set_default, font_set_t, font_spec_bytes}
import cpui.src.render as r
import cpui.src.testkit as tk

// What a program makes again and again, and frees, leaves nothing behind.

type malloc_statistics_t = struct {
    u32 blocks_in_use
    u64 size_in_use
    u64 max_size_in_use
    u64 size_allocated
}

#linkid malloc_zone_statistics
fn zone_statistics(anyptr zone, ptr<malloc_statistics_t> out)
#linkid getpid
fn process_id():i32

fn in_use():malloc_statistics_t {
    var s = malloc_statistics_t{}
    zone_statistics(0 as anyptr, &s)
    return s
}

const TIMES = 20

// `blocks` and `bytes` are what each time may leave. The least of three rounds
// counts: a cache that grows once, or the system's, shows in one of them only.
fn leaves(string name, int blocks, int bytes, fn():void make) {
    for i in 0..5 { make() }
    var more = 0
    var grown = 0
    for round in 0..3 {
        var before = in_use()
        for i in 0..TIMES { make() }
        var after = in_use()
        var b = after.blocks_in_use as int - before.blocks_in_use as int
        var g = after.size_in_use as int - before.size_in_use as int
        if round == 0 || b < more { more = b }
        if round == 0 || g < grown { grown = g }
    }
    println(name, more, 'blocks', grown, 'bytes')
    tk.check(more <= blocks * TIMES, tk.cat(name, ': blocks'))
    tk.check(grown <= bytes * TIMES, tk.cat(name, ': bytes'))
}

fn strings(string a, string b):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    out.push(a)
    out.push(b)
    return out
}

fn menus() {
    var start = desktop.tray_menu_new().with_item(desktop.tray_item_new('open', 'Open'))
    var more = desktop.tray_menu_new().with_item(desktop.tray_item_new('a', 'A')).with_separator()
    start.with_submenu('More', more).with_separator()
    start.with_item(desktop.tray_item_new('quit', 'Quit'))
    more.deinit()
    start.deinit()
}

fn texts(string id):bool {
    var text = core.i18n_t_args(id, vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0))
    defer text.deinit()
    var message = core.message_new(id).arg_number('count', 3)
    defer message.deinit()
    var shown = message.to_string()
    defer shown.deinit()
    var plain = core.message_new(id).to_string()
    defer plain.deinit()
    return text.len() > 0 && shown.len() > 0 && plain == text && core.i18n_t(id) == text
}

fn translations() {
    var t = core.translations_new()
    t = t.add('en-US', 'save = Save\n    .tooltip = Save it\nfiles = { $count } files').add('en-US', 'save = Keep\nsave = Twice').add('zh-CN', 'save = 保存\nmore = { $a } { $b }\n = broken')
    var problems = t.check()
    for i in 0..problems.len() { problems[i].deinit() }
    problems.deinit()
    var none = vec<string>.alloc(&ac.heap, '', 0)
    t.install(none)
    tk.check(texts('save') && texts('files') && texts('nowhere'), 'translations: texts')
    // It keeps its catalog while others are installed.
    var ui = core.i18n_ui_new(t, none, 7 as u64)
    t.install(none)
    var kept = ui.text('save')
    tk.check(kept == 'Twice', 'translations: a catalog that is held')
    kept.deinit()
    ui.deinit()
    t.deinit()
}

fn dialogs() {
    var extensions = strings('png', 'jpg')
    var dialog = core.file_dialog_open_files().with_filter('Images', extensions).with_filter('All', extensions)
    extensions.deinit()
    tk.check(dialog.filters[1].extensions[0] == 'png', 'dialogs: the extensions are copied')
    dialog.deinit()
}

fn instances() {
    var number = tk.itoa(process_id() as int)
    var id = tk.cat('cpui.test.release.', number)
    var none = vec<string>.alloc(&ac.heap, '', 0)
    var args = strings('a.txt', 'b.txt')
    var got = desktop.single_instance_acquire_with(id, none)
    tk.check(got.kind == desktop.SI_HELD, 'instances: held')
    desktop.single_instance_acquire_with(id, args)
    var handed = got.instance.activations()
    tk.check(handed.len() == 1, 'instances: one launch')
    for i in 0..handed.len() { handed[i].deinit() }
    handed.deinit()
    got.instance.drop()
    args.deinit()
    id.deinit()
    number.deinit()
}

fn woken() {}

fn shortcuts() {
    var (shortcuts, error) = desktop.global_shortcuts_new('cpui.test')
    shortcuts.wake_with(core.waker_new(woken))
    shortcuts.drop()
}

ptr<font_data_t> g_font = null

type label_t:core.app_t = struct {
    string text
}

pub fn label_t.ui(*self, ptr<core.ui_core_t> ui):void { ui.heading(self.text).show() }

var g_label = label_t{}

fn drawn(ptr<core.offscreen_t> target) {
    var runner = core.app_runner_new(core.app_runner_app_for(&g_label), 80.0, 40.0)
    runner.start()
    target.frame(&runner, 0.0)
    runner.deinit()
}

fn renderers() {
    var target = core.offscreen_new(80.0, 40.0, 1.0)
    drawn(&target)
    target = target.with_hinting(!target.hinting).with_buffers(3)
    drawn(&target)
    target.deinit()
}

fn built_in():font_set_t {
    var fonts = font_set_default()
    fonts.ui.push(font_spec_bytes(g_font.bytes, g_font.len))
    return fonts
}

fn fonts_replaced() {
    var fonts = built_in()
    var target = core.offscreen_with_fonts(80.0, 40.0, 1.0, fonts)
    drawn(&target)
    var second = core.offscreen_new(80.0, 40.0, 1.0)
    second.set_font_system(target.fonts())
    target.set_fonts(fonts)
    drawn(&target)
    drawn(&second)
    second.deinit()
    target.deinit()
    var loaded = core.font_preload_new(fonts)
    var third = core.offscreen_with_preload(80.0, 40.0, 1.0, r.color_hex(0xffffff), loaded)
    loaded.deinit()
    drawn(&third)
    third.deinit()
    fonts.ui.deinit()
}

fn drag_pictures() {
    var (ok, image) = core.drag_out_image('a.txt', tk.theme_light(), font_set_default(), 1.0, 1.0)
    tk.check(ok, 'drag pictures: drawn')
    image.pixels.deinit()
}

fn main() {
    g_label.text = 'Some text, 中文'
    leaves('menus', 0, 0, menus)
    leaves('translations', 0, 0, translations)
    leaves('dialogs', 0, 0, dialogs)
    leaves('instances', 0, 0, instances)
    leaves('shortcuts', 0, 0, shortcuts)
    leaves('renderers', 0, 0, renderers)
    g_font = font_load('/System/Library/Fonts/Supplemental/Arial.ttf')
    // The paths of three italics are kept, and the lines of the text caches, up to their limit.
    leaves('fonts replaced', 16, 8192, fonts_replaced)
    leaves('drag pictures', 0, 0, drag_pictures)
    tk.report('release_memory')
}
