#!target darwin

import allocator as ac
import libc
import cpui.src.core
import cpui.src.icons
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/zero_alloc.rs: a settled frame allocates nothing. Rust counts with a global allocator; here
// the malloc of macOS says what it gives out, to the library and to the system alike. Context::frame on an Offscreen is the
// harness's frame; Offscreen::new(w, h, scale) with Theme::light() is a harness of that size and
// scale with motion, with `motion: 0.0` one without. Formatted text (format_args!) is written with
// text_mark and write_*, which allocate nothing, as format_args does not.

#linkid dlsym
fn dlsym(anyptr library, libc.cstr name):anyptr

const RTLD_DEFAULT = -2
const STACK_LOGGING_TYPE_ALLOC = 2

int g_allocations = 0

// What malloc calls for each block it gives out or takes back, when malloc_logger is set.
fn on_malloc(u32 kind, u64 zone, u64 size, u64 old, u64 block, u32 frames) {
    if (kind & STACK_LOGGING_TYPE_ALLOC) != 0 { g_allocations += 1 }
}

fn count_allocations() {
    var logger = dlsym(RTLD_DEFAULT as anyptr, 'malloc_logger'.to_cstr()) as ptr<anyptr>
    *logger = libc.to_cfn(on_malloc as anyptr)
}

// cpui::actions! { enum Command { Save = "save", Rescan = "rescan" } }
fn save():u64 {
    return core.action_key('save')
}

fn rescan():u64 {
    return core.action_key('rescan')
}

// The translations translated_text_does_not_allocate reads, installed once for the whole program
// and before any test draws: installed while another test counts, they would change its built-in
// text then, which allocates.
fn translations() {
    core.translations_new().add('en-US', 'title = Notes\nsave = Save\n    .tooltip = Save the note').install(vec<string>.alloc(&ac.heap, '', 0))
}

fn center(r.rect_t rect):(f32, f32) {
    return (rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
}

fn point_at(ptr<tk.harness_t> h, (f32, f32) at) {
    var input = h.input()
    input.has_pointer = true
    input.pointer_x = at[0]
    input.pointer_y = at[1]
}

// A harness of `width` × `height` at `scale`, in the light theme, with motion or without.
fn harness(core.app_runner_app_t app, f32 width, f32 height, f32 scale, bool motion):tk.harness_t {
    return tk.harness_with(tk.setup_new().size(width, height).scale(scale).motion(motion), app)
}

type task_t = struct {
    string name
    u64 key
}

type everything_t:core.app_paint_t = struct {
    vec<task_t> tasks
    int count
    bool agree
    int mode
    int page
    string name
    r.rect_t input
    u64 frames
    // Not displayed: changed text would need shaping again.
    int saved
    core.tree_option_t selected
    core.tree_set_t picked
    core.sort_t sort
    int city
    r.capture_t card
    r.path_t path
    core.time_t time
    f64 amount
    // Longer than most: its dots are kept from frame to frame.
    string secret
    // CITIES, as options and as tabs, the disabled one and the table's columns, made once.
    vec<core.select_option_t> cities
    vec<core.ui_tab_t> city_tabs
    vec<int> disabled
    vec<core.table_column_t> columns
}

// const CITIES: [(usize, &str); 4] = [(0, "北京"), (1, "Berlin"), (2, "Lisbon"), (3, "Oslo")];
fn cities():vec<core.select_option_t> {
    var all = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    all.push(core.select_option(0, '北京'))
    all.push(core.select_option(1, 'Berlin'))
    all.push(core.select_option(2, 'Lisbon'))
    all.push(core.select_option(3, 'Oslo'))
    return all
}

fn city_tabs():vec<core.ui_tab_t> {
    var all = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    all.push(core.ui_tab(0, '北京'))
    all.push(core.ui_tab(1, 'Berlin'))
    all.push(core.ui_tab(2, 'Lisbon'))
    all.push(core.ui_tab(3, 'Oslo'))
    return all
}

fn everything_new():everything_t {
    var picked = core.tree_set_new()
    picked.insert(2 as u64)
    picked.insert(3 as u64)
    var disabled = vec<int>.alloc(&ac.heap, 0, 0)
    disabled.push(1)
    var columns = vec<core.table_column_t>.alloc(&ac.heap, core.table_column_t{}, 0)
    columns.push(core.table_column_new('名称').sortable())
    columns.push(core.table_column_new('大小').w_px(600.0).sortable().resizable())
    var secret = vec<u8>.alloc(&ac.heap, 120 as u8, 80)
    return everything_t{
        tasks: vec<task_t>.alloc(&ac.heap, task_t{name: ''}, 0),
        name: '已有内容 שלום',
        selected: core.tree_option_t{has: true, value: 2 as u64},
        picked: picked,
        sort: core.sort_descending(1),
        card: r.capture_new(),
        path: r.path_new(),
        secret: string.alloc(&ac.heap, &secret[0] as anyptr, 80),
        cities: cities(),
        city_tabs: city_tabs(),
        disabled: disabled,
        columns: columns,
    }
}

pub fn everything_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.frames += 1
    if self.frames == 1 {
        ui.toast('已保存').description('所有更改都已写入磁盘。').persistent().show()
        self.tasks.push(task_t{name: '写', key: 1})
        self.tasks.push(task_t{name: '审', key: 2})
        self.tasks.push(task_t{name: '发', key: 3})
    }
    ui.reorderable().row().show(&self.tasks, fn(ptr<task_t> task):u64 {
        return task.key
    }, fn(ptr<core.ui_core_t> ui, ptr<task_t> task, ptr<core.ui_core_response_t> response) {
        ui.text(task.name).show()
    })
    ui.set_action_enabled(rescan(), self.saved > 0)
    // Set again each frame, unchanged.
    var title = ui.text_mark()
    ui.write_str('点了 ')
    ui.write_int(self.count)
    ui.write_str(' 次')
    ui.set_title_written(title)
    var badge = ui.text_mark()
    ui.write_int(self.count)
    ui.set_badge_written(badge)
    if ui.action(save()) {
        self.saved += 1
    }
    var muted = ui.theme.muted_foreground
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        ui.menu('文件').children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('保存').action(save()).show()
        })
        ui.menu('帮助').children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('关于').show()
        })
    })
    ui.row().w_fill().h_px(100.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.column().w_px(200.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.tree_view(&self.selected).selection(&self.picked).children(fn(ptr<core.tree_ui_t> tree) {
                tree.item(1 as u64, 'src').default_open(true).children(fn(ptr<core.tree_ui_t> tree) {
                    tree.item(2 as u64, 'main.rs').show()
                    tree.item(3 as u64, 'lib.rs').show()
                })
                tree.item(4 as u64, 'README.md').show()
            })
        })
        var table = ui.table(self.columns, 50).h_px(100.0).sort(&self.sort)
        table.show(fn(ptr<core.ui_table_row_t> row, int i) {
            var name = row.ui.text_mark()
            row.ui.write_str('文件 ')
            row.ui.write_int(i)
            row.text_written(name).show()
            var size = row.ui.text_mark()
            row.ui.write_int(i * 3)
            row.text_written(size).show()
        })
    })
    ui.container(core.style_column().p(16.0).with_gap(10.0).w_fill()).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('你好，CPUI').letter_spacing(0.5).show()
        // Punctuation fonts decided from the text around them.
        ui.text('他说“你好”。').show()
        ui.text('中文——English “引用”').show()
        var clicks = ui.text_mark()
        ui.write_str('点了 ')
        ui.write_int(self.count)
        ui.write_str(' 次')
        ui.text_written(clicks).text_color(muted).show()
        ui.row().gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            var label = ui.text_mark()
            ui.write_str('点击 ')
            ui.write_int(self.count)
            if ui.button_written(label).clicked() {
                self.count += 1
            }
            ui.checkbox_mut(&self.agree, '同意').show()
            ui.segmented(&self.mode).small().children(fn(ptr<core.ui_segmented_ui_t> group) {
                group.item(0, '关闭').show()
                group.item(1, '原生').show()
            })
            ui.icon(icons.ICON_FOLDER).show()
            // Dashes that move each frame: the paths are copied and drawn again.
            var path = &self.path
            var offset = self.frames as f32
            ui.canvas(core.sizing_fixed(40.0), core.sizing_fixed(16.0)).paint(fn(ptr<core.painter_t> p) {
                path.clear()
                path.move_to(2.0, 2.0)
                path.line_to(14.0, 14.0)
                path.line_to(2.0, 14.0)
                path.close()
                p.fill_path(*path, r.FILL_RULE_EVEN_ODD, muted)
                path.clear()
                path.move_to(18.0, 8.0)
                path.line_to(38.0, 8.0)
                [f32; 2] dashes = [4.0, 2.0]
                p.stroke_path(*path, r.stroke_style_new(2.0).dash(&dashes[0], 2, offset), muted)
            })
            ui.button('刷新').icon(core.icon_named(icons.ICON_REFRESH)).icon_only().tooltip('刷新').show()
            ui.button('保存').action(save()).show()
            ui.button('重新扫描').action(rescan()).show()
            ui.pagination(&self.page, 10).show()
            ui.breadcrumb().children(fn(ptr<core.ui_breadcrumb_ui_t> path) {
                path.item('主页').show()
                path.current('设置').show()
            })
            ui.steps(1).children(fn(ptr<core.ui_steps_ui_t> steps) {
                steps.item('账户').show()
                steps.item('资料').description('姓名和头像').show()
            })
            ui.description_list().children(fn(ptr<core.ui_description_list_ui_t> list) {
                list.item('状态').text('已发货')
                var count = ui.text_mark()
                ui.write_int(self.count)
                list.item('次数').text_written(count)
            })
            ui.spacer()
        })
        var t = ui.theme
        var opened = ui.local(1 as u64, 0 as u32)
        var kept = ui.local_mut(1 as u64, 0 as u32)
        *kept = opened
        var card = ui.row().p(8.0).rounded_md().bordered().box_shadow(core.box_shadow_new(6.0, t.shadow).with_offset(3.0, 1.0).with_spread(-1.0)).overflow_hidden().hover(fn(core.style_t s):core.style_t {
            return s.bg(t.muted)
        })
        card.focus_within(fn(core.style_t s):core.style_t {
            return s.ring(3.0, t.ring)
        }).children(fn(ptr<core.ui_core_t> ui) {
            ui.row().px(4.0).rounded_sm().bg(t.muted).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
                ui.text('悬停时变色').show()
            })
        })
        ui.text('مرحبا بالعالم 2026، English').w_fill().selectable().show()
        var link = ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
            t.text('指派给 ')
            t.tag('@alice', '1')
            t.text('，见')
            t.link('计划', '2')
            t.text('，运行 ')
            t.code('cargo test')
            t.bold(' now').italic()
            t.text(' مرحبا ')
            t.link('بالعالم', '3')
        }).selectable().clicked_key()
        if link.some { self.saved += 1 }
        self.input = ui.text_input(&self.name).placeholder('输入文字').response().rect()
        ui.combobox(&self.city, self.cities).placeholder('城市').disabled_options(self.disabled).show()
        var closed = core.ui_tabs_closed_t{}
        ui.tabs(&self.city, self.city_tabs).closable(&closed).show()
        ui.badge('Design').success().closable().closed()
        ui.time_input(&self.time).show()
        ui.number_input(&self.amount, 0.0, 100.0, true).show()
        ui.text_input(&self.secret).password().show()
    })
    ui.custom_area(7 as u32, core.sizing_fixed(200.0), core.sizing_fixed(80.0)).opaque().show()
    ui.scroll().style(core.style_column().w_fill().h_px(120.0)).children(fn(ptr<core.ui_core_t> ui) {
        var i = 0
        for i < 20 {
            var line = ui.text_mark()
            ui.write_str('滚动区域第 ')
            ui.write_int(i)
            ui.write_str(' 行')
            ui.text_written(line).show()
            i += 1
        }
    })
    ui.list(1000).estimated_row_height(16.0).h_px(32.0).row_key(fn(int i):u64 {
        return i as u64
    }).show(fn(ptr<core.ui_core_t> ui, int i) {
        var n = ui.text_mark()
        ui.write_int(i)
        ui.text_written(n).show()
    })
    ui.list(1000).row_height(24.0).style(core.style_column().fill()).show(fn(ptr<core.ui_core_t> ui, int i) {
        var label = ui.text_mark()
        ui.write_str('第 ')
        ui.write_int(i)
        ui.write_str(' 行')
        ui.button_written(label).show()
    })
}

pub fn everything_t.paint(*self, u32 key, ptr<r.frame_t> frame, r.rect_t rect):void {
    frame.rect(rect, r.color_hex(0x202020))
    var card = r.rect_new(rect.x + 10.0, rect.y + 10.0, 50.0, 30.0)
    frame.rounded(card, 4.0, r.color_hex(0x3080ff))
    // Faded, then zoomed, as a dialog is when it opens.
    frame.capture_into(card, &self.card)
    frame.blend(&self.card, 4.0, 0.5, 1.0)
    frame.blend(&self.card, 4.0, 0.5, 0.96)
}

fn steady_frames_do_not_allocate() {
    var app = everything_new()
    var h = harness(core.app_runner_app_with_paint(&app), 800.0, 600.0, 2.0, true)
    var apple = tk.is_apple()
    var keymap = core.action_keymap_new()
    keymap.bind('mod-s', 'save', apple)
    keymap.bind('f5', 'rescan', apple)
    h.ui().set_keymap(keymap)

    h.frame()
    h.frame()
    point_at(&h, center(app.input))
    h.input().pressed = true
    h.frame()
    h.input().released = true
    h.frame()
    point_at(&h, (400.0 as f32, 500.0 as f32))
    h.input().scroll = 2400.0
    h.input().shortcuts.push(tk.command(115))
    var k = 0
    for k < 5 {
        h.frame()
        k += 1
    }

    // Check that the counter counts.
    var before = g_allocations
    ac.new(1 as u64)
    tk.check(g_allocations - before == 1, 'zero alloc: the counter counts')

    [(f32, f32); 4] points = [center(app.input), (400.0 as f32, 500.0 as f32), (60.0 as f32, 90.0 as f32), (10.0 as f32, 10.0 as f32)]
    var outputs = vec<core.frame_output_t>.alloc(&ac.heap, core.frame_output_t{}, 16)
    var start = g_allocations
    var i = 0
    for i < 16 {
        point_at(&h, points[i % 4])
        if i % 4 == 0 {
            h.input().shortcuts.push(tk.command(115))
        }
        outputs[i] = h.frame()
        i += 1
    }
    var allocations = g_allocations - start

    var drawn = true
    var ime = true
    i = 0
    for i < 16 {
        if !outputs[i].drawn { drawn = false }
        if !outputs[i].ime { ime = false }
        i += 1
    }
    tk.check(drawn, 'zero alloc: offscreen drawing always completes')
    tk.check(ime, 'zero alloc: the input should keep focus')
    tk.check(app.saved == 5, tk.cat('zero alloc: each ⌘S saves once, saved ', tk.itoa(app.saved)))
    tk.check(allocations == 0, tk.cat3('steady frames do not allocate: ', tk.itoa(allocations), ' allocations in 16 frames after settling'))
}

// More lines of text than the renderer keeps shaped at once.
type lines_t:core.app_t = struct {
    u32 n
}

pub fn lines_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.n += 1
    // A background that changes makes every frame draw all of the text.
    var bg = r.color_hex(0xfefefe)
    if self.n % 2 == 0 { bg = r.color_hex(0xffffff) }
    ui.row().flex_wrap().w_fill().bg(bg).children(fn(ptr<core.ui_core_t> ui) {
        var i = 0
        for i < 700 {
            var line = ui.text_mark()
            ui.write_str('n')
            ui.write_int(i)
            ui.text_written(line).show()
            i += 1
        }
    })
}

fn drawing_more_lines_than_are_kept_shaped_does_not_allocate() {
    var app = lines_t{}
    var h = harness(core.app_runner_app_for(&app), 1600.0, 1200.0, 1.0, true)
    var k = 1
    for k < 8 {
        h.frame()
        k += 1
    }
    var start = g_allocations
    k = 0
    for k < 8 {
        h.frame()
        k += 1
    }
    var allocations = g_allocations - start
    tk.check(allocations == 0, tk.cat3('drawing more lines than are kept shaped does not allocate: ', tk.itoa(allocations), ' allocations in 8 frames'))
}

// A combobox with its list open on a typed query.
type searching_t:core.app_t = struct {
    int city
    r.rect_t field
    vec<core.select_option_t> cities
}

pub fn searching_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(16.0)).children(fn(ptr<core.ui_core_t> ui) {
        self.field = ui.combobox(&self.city, self.cities).w(core.sizing_fixed(200.0)).response().rect()
    })
}

// The labels of the options shown.
fn options(ptr<tk.harness_t> h):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var all = h.all(core.ACCESS_ROLE_LIST_BOX_OPTION)
    var i = 0
    for i < all.len() {
        if all[i].node.has_label { out.push(all[i].node.label) }
        i += 1
    }
    return out
}

fn an_open_combobox_filtering_by_a_query_does_not_allocate() {
    var app = searching_t{cities: cities()}
    var h = harness(core.app_runner_app_for(&app), 400.0, 300.0, 2.0, true)
    var at = center(app.field)
    h.press_at(at[0], at[1])
    h.release_at(at[0], at[1])
    h.input().push_text('li')
    // Rust's five frames pass in real time, which opens the list; the harness's clock moves
    // only when asked, so the list's opening runs to its end here.
    h.settle()
    var shown = options(&h)
    tk.check(shown.len() == 2 && shown[0] == 'Berlin' && shown[1] == 'Lisbon', 'open combobox: open and filtered')

    // Over the options, and off the list.
    var below = app.field.y + app.field.h
    [(f32, f32); 3] points = [(60.0 as f32, below + 20.0), (60.0 as f32, below + 50.0), (380.0 as f32, 280.0 as f32)]
    var start = g_allocations
    var i = 0
    for i < 12 {
        point_at(&h, points[i % 3])
        h.frame()
        i += 1
    }
    var allocations = g_allocations - start
    tk.check(options(&h).len() == 2, 'open combobox: still open')
    tk.check(allocations == 0, tk.cat3('an open combobox filtering by a query does not allocate: ', tk.itoa(allocations), ' allocations in 12 frames after settling'))
}

// Translated text in every frame.
type translated_t:core.app_t = struct {
    int unused
}

pub fn translated_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.container(core.style_column().p(16.0).with_gap(8.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading(core.i18n_t('title')).show()
        ui.button(core.i18n_t('save')).tooltip(core.i18n_t('save.tooltip')).show()
    })
}

fn translated_text_does_not_allocate() {
    var app = translated_t{}
    var h = harness(core.app_runner_app_for(&app), 400.0, 300.0, 2.0, true)
    [(f32, f32); 3] points = [(30.0 as f32, 30.0 as f32), (200.0 as f32, 200.0 as f32), (40.0 as f32, 70.0 as f32)]
    var k = 0
    for k < 3 {
        point_at(&h, points[k])
        h.frame()
        k += 1
    }
    var start = g_allocations
    var i = 0
    for i < 12 {
        point_at(&h, points[i % 3])
        h.frame()
        i += 1
    }
    var allocations = g_allocations - start
    tk.check(allocations == 0, tk.cat3('translated text does not allocate: ', tk.itoa(allocations), ' allocations in 12 frames'))
}

type open_submenu_t:core.app_t = struct {
    int unused
}

pub fn open_submenu_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        ui.menu('File').children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('New').show()
            ui.submenu('Recent').children(fn(ptr<core.ui_core_t> ui) {
                ui.menu_item('main.rs').show()
                ui.menu_item('lib.rs').show()
            })
        })
    })
}

fn find(ptr<tk.harness_t> h, string label):(f32, f32) {
    return h.get(core.ACCESS_ROLE_MENU_ITEM, label).center()
}

fn an_open_submenu_does_not_allocate() {
    var app = open_submenu_t{}
    var h = harness(core.app_runner_app_for(&app), 600.0, 300.0, 2.0, false)
    point_at(&h, find(&h, 'File'))
    h.input().pressed = true
    h.input().down = true
    h.frame()
    h.input().released = true
    h.input().down = false
    h.frame()
    point_at(&h, find(&h, 'Recent'))
    var k = 0
    for k < 4 {
        h.frame()
        k += 1
    }
    var item_a = find(&h, 'main.rs')
    var item_b = find(&h, 'lib.rs')
    k = 0
    for k < 4 {
        if k % 2 == 0 { point_at(&h, item_a) } else { point_at(&h, item_b) }
        h.frame()
        k += 1
    }
    var start = g_allocations
    var i = 0
    for i < 12 {
        if i % 2 == 0 { point_at(&h, item_a) } else { point_at(&h, item_b) }
        h.frame()
        i += 1
    }
    var allocations = g_allocations - start
    tk.check(allocations == 0, tk.cat3('an open submenu does not allocate: ', tk.itoa(allocations), ' allocations in 12 frames with open submenu'))
}

type drag_demo_t:core.app_t = struct {
    r.rect_t source
    r.rect_t target
}

pub fn drag_demo_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.row().p(16.0).gap(16.0).children(fn(ptr<core.ui_core_t> ui) {
        var src = ui.button('Tab A').response()
        self.source = src.rect()
        ui.drag_source(&src, fn():u32 {
            return 42 as u32
        })
        var dst = ui.button('Tab B').response()
        self.target = dst.rect()
        var target = ui.drop_target<u32>(&dst)
        target.hovered()
    })
    if ui.drag_payload<u32>() != null {
        ui.drag_preview(fn(ptr<core.ui_core_t> ui) {
            ui.text('Tab A').show()
        })
    }
}

fn active_drag_motion_does_not_allocate() {
    var app = drag_demo_t{}
    var h = harness(core.app_runner_app_for(&app), 400.0, 200.0, 2.0, false)
    var src = center(app.source)
    var dst = center(app.target)
    point_at(&h, src)
    h.input().pressed = true
    h.input().down = true
    h.frame()
    // Cross the drag threshold and warm up the preview overlay.
    [(f32, f32); 3] path = [dst, (dst[0] + 4.0, dst[1] + 4.0), dst]
    var k = 0
    for k < 3 {
        point_at(&h, path[k])
        h.frame()
        k += 1
    }
    var start = g_allocations
    var i = 0
    for i < 12 {
        point_at(&h, (dst[0] + ((i % 3) as f32) * 4.0, dst[1]))
        h.frame()
        i += 1
    }
    var allocations = g_allocations - start
    tk.check(allocations == 0, tk.cat3('active drag motion does not allocate: ', tk.itoa(allocations), ' allocations in 12 frames while dragging'))
}

type scaled_canvas_t:core.app_t = struct {
    f32 zoom
    f32 pan_x
    f32 pan_y
    f64 gain
    r.rect_t button
}

pub fn scaled_canvas_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.stack().fill().overflow_hidden().scale(self.zoom).translate(self.pan_x, self.pan_y).children(fn(ptr<core.ui_core_t> ui) {
        ui.card().absolute().left(20.0).top(20.0).w_px(200.0).gap(8.0).children(fn(ptr<core.ui_core_t> ui) {
            ui.heading('Node').show()
            ui.slider_mut(&self.gain, 0.0, 1.0, false).show()
            self.button = ui.button('Run').response().rect()
        })
    })
}

fn a_transformed_subtree_does_not_allocate() {
    var app = scaled_canvas_t{zoom: 0.5, pan_x: 40.0, pan_y: 20.0, gain: 0.5}
    var h = harness(core.app_runner_app_for(&app), 400.0, 300.0, 2.0, false)
    h.frame()
    h.frame()
    var hit = center(app.button)
    [(f32, f32); 2] points = [hit, (10.0 as f32, 10.0 as f32)]
    var k = 0
    for k < 2 {
        point_at(&h, points[k])
        h.frame()
        k += 1
    }
    var start = g_allocations
    var i = 0
    for i < 12 {
        point_at(&h, points[i % 2])
        h.frame()
        i += 1
    }
    var allocations = g_allocations - start
    tk.check(allocations == 0, tk.cat3('a transformed subtree does not allocate: ', tk.itoa(allocations), ' allocations in 12 frames with transformed subtree'))
}

fn main() {
    count_allocations()
    translations()
    steady_frames_do_not_allocate()
    drawing_more_lines_than_are_kept_shaped_does_not_allocate()
    an_open_combobox_filtering_by_a_query_does_not_allocate()
    translated_text_does_not_allocate()
    an_open_submenu_does_not_allocate()
    active_drag_motion_does_not_allocate()
    a_transformed_subtree_does_not_allocate()
    tk.report('zero_alloc')
}
