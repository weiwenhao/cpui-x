import cpui.core as core
import cpui.render as render

// Ports of cpui's integration tests of menus (tests/integration/dropdown_menu.rs, submenu.rs,
// frame.rs, popups.rs), driven as cpui-test's Harness drives them: each action is one
// frame, at a clock that stands still until advanced.

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 1.0
f64 REFRESH = 1.0 / 60.0

fn boot(ptr<core.app_runner_t> r) {
    r.start()
    r.last_output = r.run_frame(g_now)
}

fn runner_for(anyptr state, core.app_runner_ui_fn_t f, f32 w, f32 h, bool motion):core.app_runner_t {
    var app = core.app_runner_app_new(state, f)
    var theme = core.theme_light(true)
    if !motion { theme.motion = 0.0 }
    return core.app_runner_new_theme(app, w, h, theme)
}

fn frame(ptr<core.app_runner_t> r) { r.last_output = r.run_frame(g_now) }

fn press_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.ui.ctx.input.has_pointer = true
    r.ui.ctx.input.pointer_x = x
    r.ui.ctx.input.pointer_y = y
    r.ui.ctx.input.pressed = true
    r.ui.ctx.input.down = true
    frame(r)
}

fn release_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.ui.ctx.input.has_pointer = true
    r.ui.ctx.input.pointer_x = x
    r.ui.ctx.input.pointer_y = y
    r.ui.ctx.input.released = true
    r.ui.ctx.input.down = false
    frame(r)
}

fn click_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    press_at(r, x, y)
    release_at(r, x, y)
}

fn move_to(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.ui.ctx.input.has_pointer = true
    r.ui.ctx.input.pointer_x = x
    r.ui.ctx.input.pointer_y = y
    frame(r)
}

fn press(ptr<core.app_runner_t> r) {
    r.ui.ctx.input.pressed = true
    r.ui.ctx.input.down = true
    frame(r)
}

fn leave(ptr<core.app_runner_t> r) {
    r.ui.ctx.input.has_pointer = false
    frame(r)
}

fn key(ptr<core.app_runner_t> r, int k) {
    r.ui.ctx.input.push_key(k)
    frame(r)
}

fn advance(ptr<core.app_runner_t> r, f64 time) {
    var end = g_now + time
    for true {
        var refresh = g_now + REFRESH
        var next = refresh
        var out = r.last_output
        if out.repaint {
            next = refresh
        } else if out.has_wake {
            if out.wake > refresh { next = out.wake }
        } else {
            break
        }
        if next + REFRESH > end { break }
        g_now = next
        frame(r)
    }
    g_now = end
    frame(r)
}

fn settle(ptr<core.app_runner_t> r) {
    frame(r)
    var n = 0
    for r.last_output.repaint && n < 1000 {
        g_now += REFRESH
        frame(r)
        n += 1
    }
}

// An element of the access tree, as cpui-test's Element: its id and bounds.
type found_t = struct {
    u64 id
    render.rect_t rect
    bool ok
    bool has_label
    string label
    bool modal
}

fn named(ptr<core.access_tree_node_t> n, int role, string name):bool {
    if n.role != role { return false }
    if n.has_label { return n.label == name }
    return role == core.ACCESS_ROLE_LABEL && n.has_value && n.value == name
}

fn get(ptr<core.app_runner_t> r, int role, string name):found_t {
    var tree = r.ui.accessibility()
    var out = found_t{}
    var i = 0
    for i < tree.nodes.len() {
        var n = &tree.nodes[i]
        if named(n, role, name) {
            out = found_t{id: n.id, rect: n.bounds, ok: true, has_label: n.has_label, label: n.label, modal: n.modal}
        }
        i += 1
    }
    return out
}

fn count(ptr<core.app_runner_t> r, int role):int {
    var tree = r.ui.accessibility()
    var c = 0
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { c += 1 }
        i += 1
    }
    return c
}

// The only element of `role` (the first, when the count is checked apart).
fn only(ptr<core.app_runner_t> r, int role):found_t {
    var tree = r.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var n = &tree.nodes[i]
        if n.role == role { return found_t{id: n.id, rect: n.bounds, ok: true, has_label: n.has_label, label: n.label, modal: n.modal} }
        i += 1
    }
    return found_t{}
}

// The focused element's id, 0 when nothing is (the window).
fn focused(ptr<core.app_runner_t> r):u64 {
    var tree = r.ui.accessibility()
    if tree.focus == tree.root { return 0 }
    return tree.focus
}

fn is_focused(ptr<core.app_runner_t> r, int role, string name):bool {
    var f = get(r, role, name)
    return f.ok && focused(r) == f.id
}

fn click(ptr<core.app_runner_t> r, int role, string name) {
    var f = get(r, role, name)
    if !f.ok { println('no element named', name) }
    click_at(r, f.rect.x + f.rect.w / 2.0, f.rect.y + f.rect.h / 2.0)
}

fn rect_eq(render.rect_t a, render.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

fn center_x(render.rect_t r):f32 { return r.x + r.w / 2.0 }
fn center_y(render.rect_t r):f32 { return r.y + r.h / 2.0 }

fn hover(ptr<core.app_runner_t> r, int role, string name) {
    var f = get(r, role, name)
    move_to(r, center_x(f.rect), center_y(f.rect))
}

fn contains_rect(render.rect_t outer, render.rect_t inner):bool {
    return rect_eq(outer.intersect(inner), inner)
}

fn secondary_click_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.ui.ctx.input.has_pointer = true
    r.ui.ctx.input.pointer_x = x
    r.ui.ctx.input.pointer_y = y
    r.ui.ctx.input.secondary = true
    frame(r)
}

fn is_open(ptr<core.app_runner_t> r):bool { return count(r, core.ACCESS_ROLE_MENU) > 0 }

// The label of the menu item `at` in access order, '' past the last.
fn item_at(ptr<core.app_runner_t> r, int at):string {
    var tree = r.ui.accessibility()
    var seen = 0
    var i = 0
    for i < tree.nodes.len() {
        var n = &tree.nodes[i]
        if n.role == core.ACCESS_ROLE_MENU_ITEM {
            if seen == at {
                return n.label
            }
            seen += 1
        }
        i += 1
    }
    return ''
}

// ---------------------------------------------------------------------------
// dropdown_menu.rs
// ---------------------------------------------------------------------------

type page_t = struct {
    u32 renamed
    u32 deleted
    bool bold
}

fn page_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<page_t>
    var c = ui.column().p(20.0)
    ui.container_begin_at(&c)
    var more = ui.button('More').response()
    ui.dropdown_menu(more).children(fn(ptr<core.ui_core_t> ui) {
        if ui.menu_item('Rename').clicked() {
            s.renamed += 1
        }
        if ui.menu_item('Delete').danger().clicked() {
            s.deleted += 1
        }
        var bold = ui.menu_item('Bold').description('Heavier text').checked(s.bold)
        if bold.clicked() {
            s.bold = !s.bold
        }
        ui.menu_item('Paste').disabled(true).show()
    })
    ui.container_end()
}

fn page_runner(ptr<page_t> s):core.app_runner_t {
    return runner_for(s as anyptr, page_ui as core.app_runner_ui_fn_t, 400.0, 300.0, false)
}

fn test_a_click_opens_it_and_a_choice_closes_it() {
    var s = page_t{}
    var r = page_runner(&s)
    boot(&r)
    check(!is_open(&r), 'dropdown: closed at first')
    click(&r, core.ACCESS_ROLE_BUTTON, 'More')
    frame(&r)
    check(is_open(&r), 'dropdown: a click opens it')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Rename')
    frame(&r)
    check(s.renamed == 1 && s.deleted == 0, 'dropdown: the choice is made')
    check(!is_open(&r), 'dropdown: a choice closes it')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'More'), 'dropdown: focus is back on the trigger')
}

fn test_a_second_click_or_escape_closes_it() {
    var s = page_t{}
    var r = page_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'More')
    frame(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'More')
    frame(&r)
    check(!is_open(&r), 'dropdown: a second click closes it')
    click(&r, core.ACCESS_ROLE_BUTTON, 'More')
    frame(&r)
    key(&r, core.KEY_ESCAPE)
    frame(&r)
    check(!is_open(&r), 'dropdown: Escape closes it')
    check(is_focused(&r, core.ACCESS_ROLE_BUTTON, 'More'), 'dropdown: Escape returns focus to the trigger')
}

fn test_arrows_move_between_items_and_enter_chooses() {
    var s = page_t{}
    var r = page_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'More')
    frame(&r)
    key(&r, core.KEY_DOWN)
    key(&r, core.KEY_DOWN)
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'Delete'), 'dropdown: Down twice focuses Delete')
    key(&r, core.KEY_UP)
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'Rename'), 'dropdown: Up focuses Rename')
    key(&r, core.KEY_ENTER)
    frame(&r)
    check(s.renamed == 1 && s.deleted == 0, 'dropdown: Enter chooses')
    check(!is_open(&r), 'dropdown: Enter closes it')
}

fn test_a_checked_item_switches_and_leaves_the_menu_open() {
    var s = page_t{}
    var r = page_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'More')
    frame(&r)
    var tree = r.ui.accessibility()
    var at = tree.find(get(&r, core.ACCESS_ROLE_MENU_ITEM_CHECK_BOX, 'Bold').id)
    check(at >= 0, 'checked item: a menu item check box')
    if at < 0 { return }
    var bold = &tree.nodes[at]
    check(bold.has_toggled && !bold.toggled, 'checked item: off at first')
    check(bold.has_description && bold.description == 'Heavier text', 'checked item: its description')
    click(&r, core.ACCESS_ROLE_MENU_ITEM_CHECK_BOX, 'Bold')
    frame(&r)
    check(s.bold && is_open(&r), 'checked item: switches and leaves the menu open')
    tree = r.ui.accessibility()
    at = tree.find(get(&r, core.ACCESS_ROLE_MENU_ITEM_CHECK_BOX, 'Bold').id)
    check(at >= 0, 'checked item: still there')
    if at < 0 { return }
    bold = &tree.nodes[at]
    check(bold.has_toggled && bold.toggled, 'checked item: on')
    // A screen reader reads its text once, and switches and focuses it as a button.
    check(bold.children.len() == 0 && (bold.action_mask & core.ACCESS_ACTION_FOCUS) != 0, 'checked item: one node that takes focus')
    check(r.ui.ctx.accessibility_action(bold.id, core.ACCESS_ACTION_CLICK, 0, '', 0.0), 'checked item: takes a click action')
    frame(&r)
    frame(&r)
    check(!s.bold && is_open(&r), 'checked item: the action switches it back and leaves it open')
}

fn test_a_disabled_item_cannot_be_chosen() {
    var s = page_t{}
    var r = page_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'More')
    frame(&r)
    var tree = r.ui.accessibility()
    var at = tree.find(get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Paste').id)
    check(at >= 0 && tree.nodes[at].disabled, 'disabled item: read as disabled')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Paste')
    frame(&r)
    check(is_open(&r), 'disabled item: the click chose nothing')
}

fn test_letting_go_on_an_item_after_pressing_the_trigger_chooses_it() {
    var s = page_t{}
    var r = page_runner(&s)
    boot(&r)
    var more = get(&r, core.ACCESS_ROLE_BUTTON, 'More').rect
    press_at(&r, center_x(more), center_y(more))
    check(is_open(&r), 'press-drag: open while the button is held')
    var item = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Rename').rect
    move_to(&r, center_x(item), center_y(item))
    release_at(&r, center_x(item), center_y(item))
    check(s.renamed == 1, 'press-drag: letting go on an item chooses it')
    check(!is_open(&r), 'press-drag: and closes the menu')
}

// ---------------------------------------------------------------------------
// frame.rs: context menus
// ---------------------------------------------------------------------------

type counter_t = struct {
    u32 count
    u32 copied
    u32 deleted
}

fn counter_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<counter_t>
    var c = ui.column().p(20.0).gap(10.0)
    ui.container_begin_at(&c)
    ui.heading('计数').show()
    var button = ui.button('加一').response()
    if button.clicked {
        s.count += 1
    }
    ui.context_menu(button).children(fn(ptr<core.ui_core_t> ui) {
        if ui.menu_item('复制').clicked() {
            s.copied += 1
        }
        if ui.menu_item('删除').clicked() {
            s.deleted += 1
        }
    })
    ui.container_end()
}

fn test_secondary_click_opens_a_menu_that_closes_on_choice() {
    var s = counter_t{}
    var r = runner_for(&s as anyptr, counter_ui as core.app_runner_ui_fn_t, 400.0, 400.0, false)
    boot(&r)
    var button = get(&r, core.ACCESS_ROLE_BUTTON, '加一').rect
    var x = center_x(button)
    var y = center_y(button)
    secondary_click_at(&r, x, y)
    var menu = only(&r, core.ACCESS_ROLE_MENU)
    check(menu.ok, 'context menu: a secondary click opens it')
    check(menu.rect.x == x && menu.rect.y == y, 'context menu: at the pointer')
    click_at(&r, menu.rect.x + 20.0, menu.rect.y + menu.rect.h - 12.0)
    check(s.deleted == 1 && s.copied == 0, 'context menu: the item under the click is chosen')
    check(!is_open(&r), 'context menu: a choice closes it')
    check(s.count == 0, 'context menu: clicking an item does not click the button below')
}

fn test_arrow_keys_and_enter_choose_a_menu_item() {
    var s = counter_t{}
    var r = runner_for(&s as anyptr, counter_ui as core.app_runner_ui_fn_t, 400.0, 400.0, false)
    boot(&r)
    var button = get(&r, core.ACCESS_ROLE_BUTTON, '加一').rect
    secondary_click_at(&r, center_x(button), center_y(button))
    key(&r, core.KEY_DOWN)
    key(&r, core.KEY_DOWN)
    key(&r, core.KEY_ENTER)
    check(s.deleted == 1 && s.copied == 0, 'context menu: arrows and Enter choose')
    check(!is_open(&r), 'context menu: closed after Enter')
    check(s.count == 0, 'context menu: Enter does not click the button')
}

fn test_a_context_menu_closes_on_escape_and_outside() {
    var s = counter_t{}
    var r = runner_for(&s as anyptr, counter_ui as core.app_runner_ui_fn_t, 400.0, 400.0, false)
    boot(&r)
    var button = get(&r, core.ACCESS_ROLE_BUTTON, '加一').rect
    secondary_click_at(&r, center_x(button), center_y(button))
    check(is_open(&r), 'context menu: open')
    key(&r, core.KEY_ESCAPE)
    check(!is_open(&r), 'context menu: Escape closes it')
    secondary_click_at(&r, center_x(button), center_y(button))
    check(is_open(&r), 'context menu: opens again')
    click_at(&r, 390.0, 390.0)
    check(!is_open(&r), 'context menu: a press outside closes it')
    check(s.deleted == 0 && s.copied == 0, 'context menu: nothing chosen')
}

// ---------------------------------------------------------------------------
// popups.rs: the edit menu of text. The text inputs that open it are not ported here: buttons
// stand for them, doing what text_input.rs does with the menu. The label is selectable text.
// ---------------------------------------------------------------------------

type notes_t = struct {
    int body_command
    int title_command
    u32 renamed
}

fn notes_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<notes_t>
    var c = ui.column().p(20.0).gap(10.0)
    ui.container_begin_at(&c)
    var body = ui.button('hello world').response()
    // TextInput's share: the edit menu while right-clicked or open, kept up to date.
    if (ui.ctx.has_secondary && ui.ctx.secondary == body.id) || (ui.popup.has_text_menu && ui.popup.text_menu.target == body.id) {
        ui.popup.has_text_menu = true
        ui.popup.text_menu = core.text_menu_input(body.id, core.ui_text_input_edit_commands_t{cut: true, copy: true, select_all: true}, ui.theme)
    }
    var command = ui.take_edit_command(body.id)
    if command >= 0 {
        s.body_command = command
    }
    var title = ui.button('Draft').response()
    if (ui.ctx.has_secondary && ui.ctx.secondary == title.id) || (ui.popup.has_text_menu && ui.popup.text_menu.target == title.id) {
        ui.popup.has_text_menu = true
        ui.popup.text_menu = core.text_menu_input(title.id, core.ui_text_input_edit_commands_t{cut: true, copy: true, paste: true, select_all: true}, ui.theme)
    }
    command = ui.take_edit_command(title.id)
    if command >= 0 {
        s.title_command = command
    }
    ui.context_menu(title).children(fn(ptr<core.ui_core_t> ui) {
        if ui.menu_item('Rename').clicked() {
            s.renamed += 1
        }
    })
    // These frames measure no text: the label is given a width to be pressed in.
    ui.text('From a label').selectable().width(core.sizing_fixed(120.0)).show()
    ui.container_end()
}

fn test_a_right_click_on_text_opens_its_edit_menu_unless_the_app_gives_one() {
    var s = notes_t{body_command: -1, title_command: -1}
    var r = runner_for(&s as anyptr, notes_ui as core.app_runner_ui_fn_t, 400.0, 300.0, false)
    boot(&r)
    var body = get(&r, core.ACCESS_ROLE_BUTTON, 'hello world')
    secondary_click_at(&r, center_x(body.rect), center_y(body.rect))
    check(count(&r, core.ACCESS_ROLE_MENU_ITEM) == 4 && item_at(&r, 0) == 'Cut' && item_at(&r, 1) == 'Copy' && item_at(&r, 2) == 'Paste' && item_at(&r, 3) == 'Select All', 'edit menu: the commands of an input')
    var tree = r.ui.accessibility()
    var paste = tree.find(get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Paste').id)
    check(paste >= 0 && tree.nodes[paste].disabled, 'edit menu: a command that does not apply is disabled')
    var cut = tree.find(get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Cut').id)
    check(cut >= 0 && tree.nodes[cut].has_keyboard_shortcut, 'edit menu: items show their shortcut')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Cut')
    frame(&r)
    check(s.body_command == core.EDIT_COMMAND_CUT, 'edit menu: the input runs the chosen command')
    check(!is_open(&r), 'edit menu: a choice closes it')
    check(focused(&r) == body.id, 'edit menu: the input keeps the keyboard')
    secondary_click_at(&r, center_x(body.rect), center_y(body.rect))
    check(is_open(&r), 'edit menu: opens again')
    key(&r, core.KEY_ESCAPE)
    check(!is_open(&r), 'edit menu: Escape closes it')
    check(focused(&r) == body.id, 'edit menu: after Escape the input has the keyboard')

    var title = get(&r, core.ACCESS_ROLE_BUTTON, 'Draft')
    secondary_click_at(&r, center_x(title.rect), center_y(title.rect))
    check(count(&r, core.ACCESS_ROLE_MENU_ITEM) == 1 && item_at(&r, 0) == 'Rename', 'edit menu: the context menu of the app takes its place')
    key(&r, core.KEY_ESCAPE)
    check(!is_open(&r), 'edit menu: that of the app closes on Escape')
    check(s.title_command == -1, 'edit menu: no command for the title')

    var label = get(&r, core.ACCESS_ROLE_LABEL, 'From a label')
    secondary_click_at(&r, center_x(label.rect), center_y(label.rect))
    check(count(&r, core.ACCESS_ROLE_MENU_ITEM) == 2 && item_at(&r, 0) == 'Copy' && item_at(&r, 1) == 'Select All', 'edit menu: copy and select all for a label')
    tree = r.ui.accessibility()
    var copy = tree.find(get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Copy').id)
    // On Apple platforms the right click selected the word under it.
    check(copy >= 0 && tree.nodes[copy].disabled != r.ui.is_apple, 'edit menu: copy waits for a selection')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Select All')
    frame(&r)
    check(!is_open(&r), 'edit menu: choosing closes that of a label')
    var selection = r.ui.ctx.text_selection
    var range = selection.cursor.selection()
    check(selection.some && selection.id == label.id && range[0] == 0 && range[1] == 12, 'edit menu: select all selects the label')
    secondary_click_at(&r, center_x(label.rect), center_y(label.rect))
    tree = r.ui.accessibility()
    copy = tree.find(get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Copy').id)
    check(copy >= 0 && !tree.nodes[copy].disabled, 'edit menu: copy with a selection')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Copy')
    check(r.last_output.has_clipboard && r.last_output.clipboard == 'From a label', 'edit menu: copy puts the label on the clipboard')
}

// ---------------------------------------------------------------------------
// submenu.rs
// ---------------------------------------------------------------------------

fn left_opening_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var c = ui.row().w_fill().p(8.0)
    ui.container_begin_at(&c)
    ui.spacer()
    var open = ui.button('Open').response()
    ui.dropdown_menu(open).children(fn(ptr<core.ui_core_t> ui) {
        ui.submenu('Recent').children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('File 0').show()
            ui.menu_item('File 1').show()
            ui.menu_item('File 2').show()
            ui.menu_item('File 3').show()
            ui.menu_item('File 4').show()
            ui.menu_item('File 5').show()
        })
        ui.submenu('Export').children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('PDF').show()
        })
    })
    ui.container_end()
}

fn has_item(ptr<core.app_runner_t> r, string name):bool { return get(r, core.ACCESS_ROLE_MENU_ITEM, name).ok }

fn test_a_left_opening_submenu_keeps_open_along_its_triangle() {
    var dummy = 0
    var r = runner_for(&dummy as anyptr, left_opening_ui as core.app_runner_ui_fn_t, 600.0, 300.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Open')
    frame(&r)
    var recent = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Recent').rect
    var export = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Export').rect
    var sx = recent.x + recent.w - 12.0
    var sy = recent.y + recent.h / 2.0
    move_to(&r, sx, sy)
    frame(&r)
    var child = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'File 5').rect
    check(child.x + child.w <= recent.x, 'left submenu: the child panel opens to the left')
    // A slow diagonal left toward the child panel crosses Export without taking over.
    var step = 0
    for step <= 4 {
        if step > 0 {
            advance(&r, 0.080)
        }
        var ax = recent.x + recent.w * (0.57 - 0.11 * (step as f32))
        var ay = export.y + 4.0 + (step as f32) * 4.0
        check(ax >= export.x && ax < export.x + export.w && ay >= export.y && ay < export.y + export.h, 'left submenu: the path crosses Export')
        move_to(&r, ax, ay)
        check(has_item(&r, 'File 5'), 'left submenu: Recent stays open along the diagonal')
        step += 1
    }
    // A move straight down switches at once.
    move_to(&r, sx, sy)
    move_to(&r, sx, export.y + export.h / 2.0)
    check(has_item(&r, 'PDF'), 'left submenu: a move straight down switches at once')
}

type popover_submenu_t = struct {
    bool chose_svg
}

fn popover_submenu_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<popover_submenu_t>
    var c = ui.column().p(20.0)
    ui.container_begin_at(&c)
    var trigger = ui.button('Actions').response()
    ui.popover(trigger).children(fn(ptr<core.ui_core_t> ui) {
        ui.submenu('Export').children(fn(ptr<core.ui_core_t> ui) {
            if ui.menu_item('SVG').clicked() {
                s.chose_svg = true
            }
        })
    })
    ui.container_end()
}

fn test_submenu_works_inside_popover() {
    var s = popover_submenu_t{}
    var r = runner_for(&s as anyptr, popover_submenu_ui as core.app_runner_ui_fn_t, 600.0, 300.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_BUTTON, 'Actions')
    frame(&r)
    hover(&r, core.ACCESS_ROLE_MENU_ITEM, 'Export')
    frame(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'SVG')
    frame(&r)
    check(s.chose_svg, 'popover submenu: the choice is made')
    check(count(&r, core.ACCESS_ROLE_MENU) == 0, 'popover submenu: popover and submenu closed after choosing')
}

// ---------------------------------------------------------------------------
// menu_bar.rs
// ---------------------------------------------------------------------------

// Which menus are open, as bits: what Rust keeps as a list of names.
type editor_t = struct {
    int open
    string chosen
}

fn editor_menu(ptr<core.ui_core_t> ui, ptr<editor_t> s, string menu, string a, string b, int bit) {
    var shown = ui.menu(menu).children(fn(ptr<core.ui_core_t> ui) {
        if ui.menu_item(a).clicked() {
            s.chosen = a
        }
        if ui.menu_item(b).clicked() {
            s.chosen = b
        }
    })
    if shown {
        s.open = s.open | bit
    }
}

fn editor_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<editor_t>
    s.open = 0
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        editor_menu(ui, s, 'File', 'New', 'Open', 1)
        editor_menu(ui, s, 'Edit', 'Undo', 'Redo', 2)
        editor_menu(ui, s, 'Help', 'About', 'Docs', 4)
    })
    var c = ui.column().p(20.0)
    ui.container_begin_at(&c)
    ui.text('Document').show()
    ui.container_end()
}

fn editor_runner(ptr<editor_t> s):core.app_runner_t {
    return runner_for(s as anyptr, editor_ui as core.app_runner_ui_fn_t, 500.0, 300.0, false)
}

fn test_clicking_a_title_opens_its_menu_and_choosing_closes_it() {
    var s = editor_t{chosen: ''}
    var r = editor_runner(&s)
    boot(&r)
    check(s.open == 0, 'menu bar: closed at first')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    check(s.open == 1, 'menu bar: clicking a title opens its menu')
    var tree = r.ui.accessibility()
    var at = tree.find(get(&r, core.ACCESS_ROLE_MENU_ITEM, 'File').id)
    check(at >= 0 && tree.nodes[at].has_expanded && tree.nodes[at].expanded, 'menu bar: the title reads as expanded')
    check(count(&r, core.ACCESS_ROLE_MENU_BAR) > 0, 'menu bar: a menu bar node')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Open')
    check(s.chosen == 'Open', 'menu bar: the item is chosen')
    frame(&r)
    check(s.open == 0, 'menu bar: closes after an item is chosen')
}

fn test_hovering_another_title_switches_only_while_a_menu_is_open() {
    var s = editor_t{chosen: ''}
    var r = editor_runner(&s)
    boot(&r)
    hover(&r, core.ACCESS_ROLE_MENU_ITEM, 'Edit')
    frame(&r)
    check(s.open == 0, 'menu bar: hover opens nothing while no menu is open')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    hover(&r, core.ACCESS_ROLE_MENU_ITEM, 'Edit')
    frame(&r)
    check(s.open == 2, 'menu bar: hovering another title switches to it')
    hover(&r, core.ACCESS_ROLE_MENU_ITEM, 'Help')
    frame(&r)
    check(s.open == 4, 'menu bar: and on to the next')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Help')
    check(s.open == 0, 'menu bar: clicking the open title closes it')
}

fn test_clicking_another_title_directly_opens_it() {
    var s = editor_t{chosen: ''}
    var r = editor_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    // A click without prior hover (touch, fast click) switches menus.
    var help = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Help').rect
    click_at(&r, center_x(help), center_y(help))
    check(s.open == 4, 'menu bar: a click on another title opens it')
}

fn test_left_and_right_move_between_menus_and_wrap() {
    var s = editor_t{chosen: ''}
    var r = editor_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    key(&r, core.KEY_RIGHT)
    check(s.open == 2, 'menu bar: Right moves to the next menu')
    key(&r, core.KEY_LEFT)
    key(&r, core.KEY_LEFT)
    check(s.open == 4, 'menu bar: Left from the first wraps to the last')
}

fn test_escape_or_a_press_outside_closes_the_menu() {
    var s = editor_t{chosen: ''}
    var r = editor_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Edit')
    key(&r, core.KEY_ESCAPE)
    check(s.open == 0, 'menu bar: Escape closes the menu')
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'Edit'), 'menu bar: Escape returns focus to the title')
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'Edit')
    click_at(&r, 250.0, 250.0)
    check(s.open == 0, 'menu bar: a press outside closes the menu')
}

fn test_the_keyboard_opens_a_menu_and_chooses_an_item() {
    var s = editor_t{chosen: ''}
    var r = editor_runner(&s)
    boot(&r)
    key(&r, core.KEY_TAB)
    key(&r, core.KEY_DOWN)
    check(s.open == 1, 'menu bar: Down opens the focused title')
    key(&r, core.KEY_DOWN)
    key(&r, core.KEY_ENTER)
    check(s.chosen == 'Open', 'menu bar: Down and Enter choose an item')
}

// Menus whose bits are in `off` are disabled.
type partly_t = struct {
    int off
    int open
}

fn partly_menu(ptr<core.ui_core_t> ui, ptr<partly_t> s, string menu, int bit) {
    ui.row().disabled((s.off & bit) != 0).children(fn(ptr<core.ui_core_t> ui) {
        var shown = ui.menu(menu).children(fn(ptr<core.ui_core_t> ui) {
            ui.menu_item('Item').show()
        })
        if shown {
            s.open = s.open | bit
        }
    })
}

fn partly_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<partly_t>
    s.open = 0
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        partly_menu(ui, s, 'File', 1)
        partly_menu(ui, s, 'Edit', 2)
        partly_menu(ui, s, 'View', 4)
        partly_menu(ui, s, 'Help', 8)
    })
}

fn test_left_and_right_skip_disabled_menus() {
    var s = partly_t{off: 2 | 4}
    var r = runner_for(&s as anyptr, partly_ui as core.app_runner_ui_fn_t, 500.0, 300.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    check(s.open == 1, 'menu bar: File opens among disabled menus')
    key(&r, core.KEY_RIGHT)
    check(s.open == 8, 'menu bar: Right skips disabled menus')
    key(&r, core.KEY_LEFT)
    check(s.open == 1, 'menu bar: Left skips them back')
    key(&r, core.KEY_LEFT)
    check(s.open == 8, 'menu bar: wrapping skips them too')
    s.off = 2 | 4 | 8
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    key(&r, core.KEY_RIGHT)
    check(s.open == 1, 'menu bar: with no other enabled menu it stays')
    key(&r, core.KEY_LEFT)
    check(s.open == 1, 'menu bar: Left too')
}

// ---------------------------------------------------------------------------
// submenu.rs: in a menu bar
// ---------------------------------------------------------------------------

// Open menus as bits: File 1, Open Recent 2, Older 4, Export 8, Locked 16, Edit 32.
type menu_app_t = struct {
    int open
    string chosen
    bool wrap
}

fn menu_app_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<menu_app_t>
    s.open = 0
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        var file = ui.menu('File').children(fn(ptr<core.ui_core_t> ui) {
            if ui.menu_item('New').clicked() {
                s.chosen = 'New'
            }
            var recent = ui.submenu('Open Recent').children(fn(ptr<core.ui_core_t> ui) {
                if ui.menu_item('main.rs').clicked() {
                    s.chosen = 'main.rs'
                }
                var older = ui.submenu('Older').children(fn(ptr<core.ui_core_t> ui) {
                    if ui.menu_item('archive.rs').clicked() {
                        s.chosen = 'archive.rs'
                    }
                    if ui.menu_item('Wrap').checked(s.wrap).clicked() {
                        s.wrap = !s.wrap
                    }
                })
                if older {
                    s.open = s.open | 4
                }
            })
            if recent {
                s.open = s.open | 2
            }
            var export = ui.submenu('Export').children(fn(ptr<core.ui_core_t> ui) {
                if ui.menu_item('PDF').clicked() {
                    s.chosen = 'PDF'
                }
            })
            if export {
                s.open = s.open | 8
            }
            var locked = ui.submenu('Locked').disabled(true).children(fn(ptr<core.ui_core_t> ui) {
                ui.menu_item('Hidden').show()
            })
            if locked {
                s.open = s.open | 16
            }
        })
        if file {
            s.open = s.open | 1
        }
        var edit = ui.menu('Edit').children(fn(ptr<core.ui_core_t> ui) {
            if ui.menu_item('Undo').clicked() {
                s.chosen = 'Undo'
            }
        })
        if edit {
            s.open = s.open | 32
        }
    })
    var c = ui.column().p(20.0)
    ui.container_begin_at(&c)
    ui.text('Document').show()
    ui.container_end()
}

fn menu_app_runner(ptr<menu_app_t> s):core.app_runner_t {
    return runner_for(s as anyptr, menu_app_ui as core.app_runner_ui_fn_t, 700.0, 400.0, false)
}

fn test_hovering_opens_a_submenu_and_moving_to_another_row_switches() {
    var s = menu_app_t{chosen: ''}
    var r = menu_app_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    hover(&r, core.ACCESS_ROLE_MENU_ITEM, 'Locked')
    frame(&r)
    check(s.open == 1, 'submenu: a disabled submenu does not open')
    // The arrow is at the end of the row.
    var row = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Open Recent').rect
    var ax = row.x + row.w - 13.0
    var ay = row.y + row.h / 2.0
    move_to(&r, ax, ay)
    frame(&r)
    check(s.open == (1 | 2), 'submenu: hovering opens it')
    // A move straight down to another row takes over at once.
    move_to(&r, ax, row.y + row.h + 20.0)
    frame(&r)
    check(s.open == (1 | 8), 'submenu: a move straight down switches')
    // So does a move away from the open panel onto a leaf row, closing the submenu.
    move_to(&r, ax, ay)
    frame(&r)
    check(s.open == (1 | 2), 'submenu: back to Open Recent')
    hover(&r, core.ACCESS_ROLE_MENU_ITEM, 'New')
    frame(&r)
    check(s.open == 1, 'submenu: a leaf row closes it')
}

fn test_choosing_in_deep_submenu_closes_whole_chain_while_checked_keeps_it_open() {
    var s = menu_app_t{chosen: ''}
    var r = menu_app_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    hover(&r, core.ACCESS_ROLE_MENU_ITEM, 'Open Recent')
    frame(&r)
    hover(&r, core.ACCESS_ROLE_MENU_ITEM, 'Older')
    frame(&r)
    check(s.open == (1 | 2 | 4), 'deep submenu: three levels open')
    // Clicking a checked item inside a nested submenu keeps the whole chain open.
    click(&r, core.ACCESS_ROLE_MENU_ITEM_CHECK_BOX, 'Wrap')
    frame(&r)
    check(s.wrap, 'deep submenu: the checked item switches')
    check(s.open == (1 | 2 | 4), 'deep submenu: and keeps the chain open')
    // Clicking a leaf item closes all three levels.
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'archive.rs')
    frame(&r)
    check(s.chosen == 'archive.rs', 'deep submenu: a leaf is chosen')
    check(s.open == 0, 'deep submenu: and closes all three levels')
}

fn test_right_opens_submenu_and_left_or_escape_closes_one_level_at_a_time() {
    var s = menu_app_t{chosen: ''}
    var r = menu_app_runner(&s)
    boot(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    key(&r, core.KEY_DOWN)
    key(&r, core.KEY_DOWN)
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'Open Recent'), 'submenu keys: Down twice reaches Open Recent')
    // Right opens the submenu instead of switching to Edit, and focuses its first item.
    key(&r, core.KEY_RIGHT)
    check(s.open == (1 | 2), 'submenu keys: Right opens the submenu')
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'main.rs'), 'submenu keys: its first item takes focus')
    key(&r, core.KEY_DOWN)
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'Older'), 'submenu keys: Down to Older')
    key(&r, core.KEY_RIGHT)
    check(s.open == (1 | 2 | 4), 'submenu keys: Right opens Older')
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'archive.rs'), 'submenu keys: archive.rs takes focus')
    // Left closes only Older and returns focus to its trigger.
    key(&r, core.KEY_LEFT)
    check(s.open == (1 | 2), 'submenu keys: Left closes only Older')
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'Older'), 'submenu keys: focus back on Older')
    // Escape closes only Open Recent and returns focus to its trigger.
    key(&r, core.KEY_ESCAPE)
    check(s.open == 1, 'submenu keys: Escape closes only Open Recent')
    check(is_focused(&r, core.ACCESS_ROLE_MENU_ITEM, 'Open Recent'), 'submenu keys: focus back on Open Recent')
    // With no submenu open, Left now cycles to Edit in the menu bar.
    key(&r, core.KEY_LEFT)
    check(s.open == 32, 'submenu keys: Left then cycles the menu bar')
}

fn travel_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    ui.menu_bar().children(fn(ptr<core.ui_core_t> ui) {
        ui.menu('File').children(fn(ptr<core.ui_core_t> ui) {
            ui.submenu('Recent').children(fn(ptr<core.ui_core_t> ui) {
                ui.menu_item('File 0').show()
                ui.menu_item('File 1').show()
                ui.menu_item('File 2').show()
                ui.menu_item('File 3').show()
                ui.menu_item('File 4').show()
                ui.menu_item('File 5').show()
            })
            ui.submenu('Export').children(fn(ptr<core.ui_core_t> ui) {
                ui.menu_item('PDF').show()
            })
        })
    })
}

fn test_a_diagonal_to_a_submenu_panel_keeps_it_open_while_a_vertical_move_switches() {
    var dummy = 0
    var r = runner_for(&dummy as anyptr, travel_ui as core.app_runner_ui_fn_t, 700.0, 400.0, false)
    boot(&r)
    click(&r, core.ACCESS_ROLE_MENU_ITEM, 'File')
    var recent = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Recent').rect
    var sx = recent.x + 12.0
    var sy = recent.y + recent.h / 2.0
    move_to(&r, sx, sy)
    frame(&r)
    var child = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'File 5').rect
    var cx = center_x(child)
    var cy = center_y(child)
    var export = get(&r, core.ACCESS_ROLE_MENU_ITEM, 'Export').rect
    // A slow diagonal toward the child panel crosses Export without taking over.
    var step = 0
    for step <= 4 {
        if step > 0 {
            advance(&r, 0.080)
        }
        var ax = recent.x + recent.w * (0.43 + 0.11 * (step as f32))
        var ay = export.y + 4.0 + (step as f32) * 4.0
        check(ax >= export.x && ax < export.x + export.w && ay >= export.y && ay < export.y + export.h, 'travel: the path crosses Export')
        move_to(&r, ax, ay)
        check(has_item(&r, 'File 5'), 'travel: Recent stays open along the diagonal')
        step += 1
    }
    // Reaching the child panel keeps it open.
    move_to(&r, cx, cy)
    check(has_item(&r, 'File 5'), 'travel: reaching the child panel keeps it open')
    // A move straight down from Recent takes over at once.
    move_to(&r, sx, sy)
    move_to(&r, sx, export.y + export.h / 2.0)
    check(has_item(&r, 'PDF') && !has_item(&r, 'File 5'), 'travel: a move straight down switches at once')
    // Entering the triangle and resting there takes over after the delay.
    move_to(&r, sx, sy)
    check(has_item(&r, 'File 5'), 'travel: back on Recent')
    var ix = sx + 60.0
    var iy = export.y + 6.0
    move_to(&r, ix, iy)
    check(has_item(&r, 'File 5'), 'travel: inside the triangle Recent stays')
    advance(&r, 0.300)
    check(has_item(&r, 'PDF'), 'travel: resting takes over after the delay')
    // A click takes over at once, even mid-travel.
    move_to(&r, sx, sy)
    move_to(&r, ix, iy)
    check(has_item(&r, 'File 5'), 'travel: mid-travel Recent stays')
    click_at(&r, ix, iy)
    check(has_item(&r, 'PDF'), 'travel: a click takes over at once')
    // Travelling past the limit inside the triangle takes over too.
    move_to(&r, sx, sy)
    var fx = ix
    var n = 0
    for n < 10 {
        advance(&r, 0.080)
        fx += 4.0
        move_to(&r, fx, iy)
        n += 1
    }
    check(has_item(&r, 'PDF'), 'travel: past the limit it takes over')
}

fn main() {
    test_a_click_opens_it_and_a_choice_closes_it()
    test_a_second_click_or_escape_closes_it()
    test_arrows_move_between_items_and_enter_chooses()
    test_a_checked_item_switches_and_leaves_the_menu_open()
    test_a_disabled_item_cannot_be_chosen()
    test_letting_go_on_an_item_after_pressing_the_trigger_chooses_it()
    test_secondary_click_opens_a_menu_that_closes_on_choice()
    test_arrow_keys_and_enter_choose_a_menu_item()
    test_a_context_menu_closes_on_escape_and_outside()
    test_a_right_click_on_text_opens_its_edit_menu_unless_the_app_gives_one()
    test_a_left_opening_submenu_keeps_open_along_its_triangle()
    test_submenu_works_inside_popover()
    test_clicking_a_title_opens_its_menu_and_choosing_closes_it()
    test_hovering_another_title_switches_only_while_a_menu_is_open()
    test_clicking_another_title_directly_opens_it()
    test_left_and_right_move_between_menus_and_wrap()
    test_escape_or_a_press_outside_closes_the_menu()
    test_the_keyboard_opens_a_menu_and_chooses_an_item()
    test_left_and_right_skip_disabled_menus()
    test_hovering_opens_a_submenu_and_moving_to_another_row_switches()
    test_choosing_in_deep_submenu_closes_whole_chain_while_checked_keeps_it_open()
    test_right_opens_submenu_and_left_or_escape_closes_one_level_at_a_time()
    test_a_diagonal_to_a_submenu_panel_keeps_it_open_while_a_vertical_move_switches()
    println(g_pass, 'passed,', g_fail, 'failed')
}
