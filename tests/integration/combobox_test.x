import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/combobox.rs: comboboxes: typing in the field filters the options, for one
// value or several. The other tests of combobox.rs are in widgets/combobox_test.x.
//
// Rust's tests count how often an option's label is formatted (labels are Display values there);
// nax options are (value, string) pairs with nothing to format, so the counts are left out and the
// rest of each test is kept.

fn fruits():vec<core.select_option_t> {
    var all = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    all.push(core.select_option(1, 'Apple'))
    all.push(core.select_option(2, 'Apricot'))
    all.push(core.select_option(3, 'Banana'))
    all.push(core.select_option(4, 'Cherry'))
    all.push(core.select_option(5, 'Grape'))
    return all
}

// common.rs highlight: the vertical span of the active-row highlight drawn at `x` between `top`
// and `bottom`.
fn highlight(ptr<tk.harness_t> h, f32 x, f32 top, f32 bottom):(bool, f32, f32) {
    var image = h.snapshot()
    var width = image.width as int
    var y = top as int
    if (y as f32) < top { y += 1 }
    var end = bottom as int
    var first = -1
    var last = -1
    for y < end {
        if (image.pixels[y * width + (x as int)] & (0x00ffffff as u32)) == (0x00f4f4f5 as u32) {
            if first < 0 { first = y }
            last = y
        }
        y += 1
    }
    if first < 0 { return (false, 0.0, 0.0) }
    return (true, first as f32, (last + 1) as f32)
}

// common.rs row_span: whether `span` is the vertical span of `row`.
fn is_row_span((bool, f32, f32) span, r.rect_t row):bool {
    return span[0] && span[1] == row.y && span[2] == row.y + row.h
}

// ---- A closed, unfocused combobox ----

type picker_t:core.app_t = struct {
    vec<int> selected
    bool multiple
    bool has_width
    core.sizing_t width
    string apple
    string pear
    vec<core.select_option_t> options
}

pub fn picker_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    self.options.push(core.select_option(1, self.apple))
    self.options.push(core.select_option(2, self.pear))
    ui.column().w_px(260.0).children(fn(ptr<core.ui_core_t> ui) {
        var field = core.ui_combobox_t{}
        if self.multiple {
            field = ui.multi_combobox(&self.selected, self.options)
        } else {
            field = ui.combobox(&self.selected[0], self.options)
        }
        field.when_some(self.has_width, self.width, fn(core.ui_combobox_t field, core.sizing_t width):core.ui_combobox_t {
            return field.w(width)
        }).show()
    })
}

fn a_closed_unfocused_combobox_skips_match_formatting() {
    [bool; 5] has_width = [true, true, true, false, false]
    [core.sizing_t; 5] widths = [core.sizing_fixed(200.0), core.sizing_fill(), core.sizing_percent(0.75), core.sizing_t{}, core.sizing_t{}]
    [bool; 5] multiple = [false, false, false, true, false]
    var k = 0
    for k < 5 {
        var selected = vec<int>.alloc(&ac.heap, 0, 0)
        selected.push(1)
        var app = picker_t{selected: selected, multiple: multiple[k], has_width: has_width[k], width: widths[k], apple: 'Apple', pear: 'Pear'}
        var h = tk.window(core.app_runner_app_for(&app))
        h.frame()
        var field = h.only(core.ACCESS_ROLE_COMBO_BOX)
        tk.check(field.node.has_expanded && !field.node.expanded, tk.cat('closed: collapsed, case ', tk.itoa(k)))
        // Rust: the unselected label is formatted 0 times, 1 with the automatic width (see above).

        app.pear = 'Green pear'
        var at = field.center()
        h.click_at(at[0], at[1])
        h.frame()
        h.click(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Green pear')
        var ok = false
        if multiple[k] {
            ok = app.selected.len() == 2 && app.selected[0] == 1 && app.selected[1] == 2
        } else {
            ok = app.selected.len() == 1 && app.selected[0] == 2
        }
        tk.check(ok, tk.cat('closed: the renamed option is chosen, case ', tk.itoa(k)))
        k += 1
    }
}

// ---- A thousand options ----

type thousand_t:core.app_t = struct {
    int value
    vec<core.select_option_t> options
}

pub fn thousand_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Other').show()
    ui.combobox(&self.value, self.options).w(core.sizing_fixed(200.0)).show()
}

fn built(ptr<tk.harness_t> h):int {
    return h.all(core.ACCESS_ROLE_LIST_BOX_OPTION).len()
}

fn set_size(ptr<tk.harness_t> h):int {
    var list = h.only(core.ACCESS_ROLE_LIST_BOX).node
    if !list.has_size_of_set { return -1 }
    return list.size_of_set
}

fn a_long_list_builds_and_formats_the_options_near_view_and_follows_the_keyboard() {
    var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    var i = 0
    for i < 1000 {
        options.push(core.select_option(i, tk.cat('Option ', tk.itoa(i))))
        i += 1
    }
    var app = thousand_t{value: 0, options: options}
    var h = tk.window(core.app_runner_app_for(&app))
    var at = h.only(core.ACCESS_ROLE_COMBO_BOX).center()
    h.click_at(at[0], at[1])
    h.frame()
    tk.check(set_size(&h) == 1000, 'thousand: all options are in the set')
    h.frame()
    // Rust: fewer than 60 labels formatted (see above).
    tk.check(built(&h) < 60, tk.cat('thousand: built options ', tk.itoa(built(&h))))
    i = 0
    for i < 100 {
        h.key(core.KEY_DOWN)
        i += 1
    }
    tk.check(built(&h) < 60, 'thousand: still few options built after the keyboard moved')
    var hundred = h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 100').node
    tk.check(hundred.has_position_in_set && hundred.position_in_set == 100, 'thousand: Option 100 at its place in the set')
    h.key(core.KEY_ENTER)
    tk.check(app.value == 100, 'thousand: Enter chooses it')

    // Opening with a selection further down and then clearing a query both restore all rows.
    h.key(core.KEY_DOWN)
    hundred = h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 100').node
    tk.check(hundred.has_selected && hundred.selected, 'thousand: the chosen option is selected')
    h.type_text('999')
    h.frame()
    tk.check(set_size(&h) == 1, 'thousand: one match')
    i = 0
    for i < 3 {
        h.key(core.KEY_BACKSPACE)
        i += 1
    }
    tk.check(set_size(&h) == 1000, 'thousand: all rows again')
    app.options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    h.frame()
    tk.check(set_size(&h) == 0, 'thousand: no options')
    h.key(core.KEY_ENTER)
    tk.check(app.value == 100, 'thousand: Enter on no options keeps the value')
}

// ---- The highlight as the list scrolls ----

type long_t:core.app_t = struct {
    int value
    vec<core.select_option_t> options
}

pub fn long_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.button('Other').show()
    ui.combobox(&self.value, self.options).w(core.sizing_fixed(200.0)).show()
}

fn two_digits(int i):string {
    if i < 10 { return tk.cat('0', tk.itoa(i)) }
    return tk.itoa(i)
}

fn the_highlight_stays_with_its_row_as_the_list_scrolls_and_clips() {
    var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    var i = 0
    for i < 16 {
        options.push(core.select_option(i, tk.cat('Option ', two_digits(i))))
        i += 1
    }
    var app = long_t{value: 0, options: options}
    var h = tk.harness_with(tk.setup_new().size(400.0, 300.0).motion(true), core.app_runner_app_for(&app))
    var field = h.only(core.ACCESS_ROLE_COMBO_BOX).center()
    h.click_at(field[0], field[1])
    h.settle()
    var panel = h.only(core.ACCESS_ROLE_LIST_BOX).rect()
    var at = tk.rect_center(panel)
    // The pointer rests in the list: it takes over the highlight only when it moves, so the
    // keyboard and the scrolls below leave the active option alone.
    h.move_to(at[0], at[1])
    h.settle()
    var rows = h.all(core.ACCESS_ROLE_LIST_BOX_OPTION)
    var on = -1
    i = 0
    for i < rows.len() {
        var row = rows[i].rect()
        if on < 0 && row.y <= at[1] && at[1] < row.y + row.h && rows[i].node.has_position_in_set {
            on = rows[i].node.position_in_set
        }
        i += 1
    }
    tk.check(on >= 0, 'scrolls: the pointer is over an option')
    i = on
    for i < 8 {
        h.key(core.KEY_DOWN)
        i += 1
    }
    h.settle()
    var active = h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 08').rect()
    var x = active.x + 5.0
    tk.check(is_row_span(highlight(&h, x, panel.y, panel.y + panel.h), active), 'scrolls: on the active option')

    // Scrolling the list moves the highlight with its row at once.
    h.scroll_at(at[0], at[1], 0.0, 28.0)
    active = h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 08').rect()
    tk.check(is_row_span(highlight(&h, x, panel.y, panel.y + panel.h), active), 'scrolls: down with its row')
    h.scroll_at(at[0], at[1], 0.0, -28.0)
    active = h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 08').rect()
    tk.check(is_row_span(highlight(&h, x, panel.y, panel.y + panel.h), active), 'scrolls: up with its row')

    // A scroll while the highlight is moving carries it along with its rows.
    h.key(core.KEY_DOWN)
    h.advance(0.05)
    var moving = highlight(&h, x, panel.y, panel.y + panel.h)
    tk.check(moving[0], 'scrolls: the highlight is moving')
    var next = h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 09').rect().y
    h.scroll_at(at[0], at[1], 0.0, 28.0)
    var moved = highlight(&h, x, panel.y, panel.y + panel.h)
    tk.check(moved[0], 'scrolls: the highlight is still shown')
    next = next - h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 09').rect().y
    tk.check(next != 0.0, 'scrolls: the list scrolled')
    tk.check(moved[1] == moving[1] - next, 'scrolls: the moving highlight went with its rows')
    h.advance(0.4)
    active = h.get(core.ACCESS_ROLE_LIST_BOX_OPTION, 'Option 09').rect()
    tk.check(is_row_span(highlight(&h, x, panel.y, panel.y + panel.h), active), 'scrolls: settled on the next option')

    // Scrolled out of view, the highlight is clipped away with its row.
    h.scroll_at(at[0], at[1], 0.0, -400.0)
    h.settle()
    panel = h.only(core.ACCESS_ROLE_LIST_BOX).rect()
    tk.check(!highlight(&h, x, panel.y, panel.y + panel.h)[0], 'scrolls: clipped away with its row')
}

// ---- A field over a combobox scrolled out of view ----

type scrolled_t:core.app_t = struct {
    string name
    int fruit
    vec<core.select_option_t> fruits
}

pub fn scrolled_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.text_input(&self.name).w(core.sizing_fixed(200.0)).show()
    ui.scroll().h_px(80.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.combobox(&self.fruit, self.fruits).w(core.sizing_fixed(200.0)).show()
        ui.column().h_px(200.0).children(fn(ptr<core.ui_core_t> ui) {
        })
    })
}

fn a_field_over_a_combobox_scrolled_out_of_view_takes_the_press() {
    var app = scrolled_t{name: '', fruits: fruits()}
    var h = tk.window(core.app_runner_app_for(&app))
    // The combobox scrolls up under the field.
    h.scroll_at(50.0, 60.0, 0.0, 40.0)
    var at = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    h.click_at(at[0], at[1])
    h.type_text('Kiwi')
    tk.check(app.name == 'Kiwi', 'scrolled out: the field takes the press')
}

fn main() {
    a_closed_unfocused_combobox_skips_match_formatting()
    a_long_list_builds_and_formats_the_options_near_view_and_follows_the_keyboard()
    the_highlight_stays_with_its_row_as_the_list_scrolls_and_clips()
    a_field_over_a_combobox_scrolled_out_of_view_takes_the_press()
    tk.report('it_combobox')
}
