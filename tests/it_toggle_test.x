import cpui.core as core
import cpui.testkit as tk
import allocator as ac

// tests/integration/toggle.rs: toggles, buttons that stay pressed.

type page_t:core.app_t = struct {
    bool bold
    bool off
    int changes
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if ui.toggle_mut(&self.bold, 'Bold').changed() { self.changes += 1 }
    ui.toggle_mut(&self.off, 'Locked').disabled(true).show()
}

fn toggled(ptr<tk.harness_t> h, string name):int {
    var node = h.get(core.ACCESS_ROLE_BUTTON, name).node
    if !node.has_toggled { return -1 }
    if node.toggled { return 1 }
    return 0
}

fn a_click_or_a_key_flips_it_and_it_says_so() {
    var app = page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    tk.check(toggled(&h, 'Bold') == 0, 'toggle: reports off')
    h.click(core.ACCESS_ROLE_BUTTON, 'Bold')
    tk.check(app.bold, 'toggle: a click presses it')
    tk.check(toggled(&h, 'Bold') == 1, 'toggle: reports on')
    // It took focus with the click, so Space and Enter flip it too.
    h.key(core.KEY_SPACE)
    tk.check(!app.bold, 'toggle: space flips it')
    h.key(core.KEY_ENTER)
    tk.check(app.bold, 'toggle: enter flips it')
    tk.check(app.changes == 3, 'toggle: three changes')
}

fn a_disabled_one_stays_as_it_is() {
    var app = page_t{}
    var h = tk.window(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'Locked')
    tk.check(!app.off, 'toggle: a disabled one stays off')
    tk.check(h.get(core.ACCESS_ROLE_BUTTON, 'Locked').node.disabled, 'toggle: reported disabled')
}

int BOLD = 0
int ITALIC = 1

type groups_t:core.app_t = struct {
    core.toggle_choice_t align
    vec<int> styles
    int changes
}

pub fn groups_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var changed = ui.toggle_group(&self.align).aria_label('Alignment').children(fn(ptr<core.ui_toggle_group_ui_t> group) {
        group.item(0, 'Left').show()
        group.item(1, 'Center').show()
        group.item(2, 'Right').disabled(true).show()
    })
    if changed { self.changes += 1 }
    ui.multi_toggle_group(&self.styles).outline().children(fn(ptr<core.ui_toggle_group_ui_t> group) {
        group.item(BOLD, 'Bold').show()
        group.item(ITALIC, 'Italic').show()
    })
}

fn groups_new():groups_t {
    return groups_t{styles: vec<int>.alloc(&ac.heap, 0, 0)}
}

fn pressed(ptr<tk.harness_t> h, string name):bool {
    return toggled(h, name) == 1
}

fn a_group_keeps_one_pressed_or_none() {
    var app = groups_new()
    var h = tk.window(core.app_runner_app_for(&app))
    // Named by its label.
    h.get(core.ACCESS_ROLE_GROUP, 'Alignment')
    h.click(core.ACCESS_ROLE_BUTTON, 'Left')
    tk.check(app.align.has && app.align.value == 0, 'group: left pressed')
    h.click(core.ACCESS_ROLE_BUTTON, 'Center')
    tk.check(app.align.has && app.align.value == 1, 'group: center pressed')
    tk.check(pressed(&h, 'Center') && !pressed(&h, 'Left'), 'group: one pressed at a time')
    // Pressing it again releases it.
    h.click(core.ACCESS_ROLE_BUTTON, 'Center')
    tk.check(!app.align.has && app.changes == 3, 'group: pressing again releases it')
    h.click(core.ACCESS_ROLE_BUTTON, 'Right')
    tk.check(!app.align.has, 'group: a disabled one cannot be pressed')
}

fn a_multiple_group_keeps_any_number_pressed() {
    var app = groups_new()
    var h = tk.window(core.app_runner_app_for(&app))
    h.click(core.ACCESS_ROLE_BUTTON, 'Italic')
    h.click(core.ACCESS_ROLE_BUTTON, 'Bold')
    tk.check(app.styles.len() == 2 && app.styles[0] == ITALIC && app.styles[1] == BOLD, 'multi: in the order pressed')
    tk.check(pressed(&h, 'Italic') && pressed(&h, 'Bold'), 'multi: both pressed')
    h.click(core.ACCESS_ROLE_BUTTON, 'Italic')
    tk.check(app.styles.len() == 1 && app.styles[0] == BOLD, 'multi: italic released')
}

fn main() {
    a_click_or_a_key_flips_it_and_it_says_so()
    a_disabled_one_stays_as_it_is()
    a_group_keeps_one_pressed_or_none()
    a_multiple_group_keeps_any_number_pressed()
    tk.report('toggle')
}
