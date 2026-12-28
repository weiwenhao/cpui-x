mod core

import cpui.render as render

// Port of crates/cpui/src/ui/touch_select.rs: handles and the edit menu for touch text selection.
// The state is Context::touch (core/context_touch.x).

// Logical pixels, as are the three below.
const UI_TOUCH_KNOB = 12.0

// Grab width of a handle.
const UI_TOUCH_HANDLE_WIDTH = 28.0

const UI_TOUCH_MENU_GAP = 8.0

const UI_TOUCH_MENU_PAD = 4.0

fn ui_touch_nothing(ptr<ui_core_t> ui):void {}

// Ui::touch_selection, run after the app's build.
pub fn ui_core_t.touch_selection(*self):void {
    // A press on last pass's handles or menu keeps the input focused.
    if self.ctx.input.pressed && self.ctx.has_hot && self.ctx.touch.contains(self.ctx.hot) {
        self.ctx.focus_claimed = true
    }
    var ctx = &self.ctx
    // A finger down elsewhere hides the menu.
    var on_menu = false
    if ctx.has_active {
        on_menu = ui_touch_in(&ctx.touch.menu, ctx.active)
    } else if ctx.has_hot {
        on_menu = ui_touch_in(&ctx.touch.menu, ctx.hot)
    }
    var showing_menu = !ctx.touch.has_drag && (!ctx.input.down || on_menu)
    var touch = &ctx.touch
    touch.has_handle[0] = false
    touch.has_handle[1] = false
    frame_vec_clear(&touch.menu)
    if !touch.has_owner { return }
    var front = touch.ends[0]
    var back = touch.ends[1]
    var editable = touch.editable
    var collapsed = touch.collapsed
    var theme = self.theme
    if touch.has_theme { theme = touch.theme }
    // The handles and the menu belong to the selected text, and take its theme.
    var scope = self.with_theme_begin(theme)
    self.key_enter_str('cpui-touch-selection')
    var accent = self.theme.accent
    var end = 0
    for end < 2 && !collapsed {
        var point = front
        if end == 1 { point = back }
        if !point.some {
            end += 1
            continue
        }
        var line = point.bottom - point.top
        if line < (1.0 as f32) { line = 1.0 as f32 }
        var y = point.top
        if end == 0 { y = point.top - (UI_TOUCH_KNOB as f32) }
        var style = style_column().w_px(UI_TOUCH_HANDLE_WIDTH as f32).items_center()
        var place = ui_overlay_place(place_at(point.x - (UI_TOUCH_HANDLE_WIDTH as f32) / (2.0 as f32), y))
        var layer = self.float_layer_begin(place, style, true)
        var knob = style_default().size(sizing_fixed(UI_TOUCH_KNOB as f32), sizing_fixed(UI_TOUCH_KNOB as f32)).rounded((UI_TOUCH_KNOB as f32) / (2.0 as f32)).bg(accent)
        var stem = style_default().size(sizing_fixed(2.0 as f32), sizing_fixed(line)).bg(accent)
        if end == 0 {
            self.container(knob).children(ui_touch_nothing)
            self.container(stem).children(ui_touch_nothing)
        } else {
            self.container(stem).children(ui_touch_nothing)
            self.container(knob).children(ui_touch_nothing)
        }
        self.float_layer_end()
        self.ctx.grabbers.push(layer.id)
        self.ctx.touch.has_handle[end] = true
        self.ctx.touch.handles[end] = layer.id
        end += 1
    }
    if showing_menu { self.touch_edit_menu(front, back, editable, collapsed) }
    self.key_leave()
    self.with_theme_end(scope)
}

fn ui_touch_in(ptr<vec<u64>> ids, u64 id):bool {
    var i = 0
    for i < ids.len() {
        if (*ids)[i] == id { return true }
        i += 1
    }
    return false
}

// Ui::edit_menu: the edit menu above or below the selection; sends the command to the selection's
// owner.
fn ui_core_t.touch_edit_menu(*self, touch_end_t front, touch_end_t back, bool editable, bool collapsed):void {
    var first = front
    var last = back
    if front.some && !back.some {
        last = front
    } else if !front.some && back.some {
        first = back
    } else if !front.some && !back.some {
        return
    }
    var x0 = first.x
    var top = first.top
    var x1 = last.x
    var last_top = last.top
    var bottom = last.bottom
    // The commands, in the menu's order: paste and select all for a caret, all four in an input,
    // copy and select all on text.
    [int; 4] commands = [EDIT_COMMAND_CUT, EDIT_COMMAND_COPY, EDIT_COMMAND_PASTE, EDIT_COMMAND_SELECT_ALL]
    var count = 4
    if collapsed {
        commands[0] = EDIT_COMMAND_PASTE
        commands[1] = EDIT_COMMAND_SELECT_ALL
        count = 2
    } else if !editable {
        commands[0] = EDIT_COMMAND_COPY
        commands[1] = EDIT_COMMAND_SELECT_ALL
        count = 2
    }
    var t = self.theme
    var font = ui_size_font(UI_SIZE_SMALL, t)
    var pad = ui_size_padding(UI_SIZE_SMALL, t)
    var width = 0.0 as f32
    var i = 0
    for i < count {
        var mr = self.measure_text(render.font_ui(font), text_menu_text(&self.locale, commands[i]))
        var w = 0.0 as f32
        if mr.status == 1 { w = mr.width }
        width += w + (2.0 as f32) * pad
        i += 1
    }
    width += (2.0 as f32) * (UI_TOUCH_MENU_PAD as f32)
    var height = ui_size_height(UI_SIZE_SMALL, t) + (2.0 as f32) * (UI_TOUCH_MENU_PAD as f32)
    // Center on a one-line selection, otherwise align to the start.
    var middle = x0
    var d = top - last_top
    if d < (0.0 as f32) { d = -d }
    if d < (1.0 as f32) { middle = (x0 + x1) / (2.0 as f32) }
    var above = top - (UI_TOUCH_KNOB as f32) - (UI_TOUCH_MENU_GAP as f32) - height
    var y = bottom + (UI_TOUCH_KNOB as f32) + (UI_TOUCH_MENU_GAP as f32)
    if above >= (UI_TOUCH_MENU_GAP as f32) { y = above }
    var style = style_row().p(UI_TOUCH_MENU_PAD as f32).bg(t.surface).border(1.0, t.border).rounded(t.radius).with_shadow(16.0, 4.0, t.shadow)
    var widgets = self.widgets.len()
    var focus_set = self.ctx.focus.focus_set
    var focus = self.ctx.focus.focus
    var chosen = -1
    self.float_layer_begin(ui_overlay_place(place_at(middle - width / (2.0 as f32), y)), style, true)
    i = 0
    for i < count {
        if self.button(text_menu_text(&self.locale, commands[i])).ghost().small().clicked() { chosen = commands[i] }
        i += 1
    }
    self.float_layer_end()
    var touch = &self.ctx.touch
    i = widgets
    for i < self.widgets.len() {
        touch.menu.push(self.widgets[i].id)
        i += 1
    }
    if self.ctx.focus.focus_set && ui_touch_in(&touch.menu, self.ctx.focus.focus) {
        self.ctx.focus.focus_set = focus_set
        self.ctx.focus.focus = focus
    }
    if touch.has_owner && chosen >= 0 {
        self.ctx.edit_command = context_edit_command_t{some: true, target: touch.owner, command: chosen}
    }
}
