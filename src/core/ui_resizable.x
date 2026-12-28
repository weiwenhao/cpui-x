mod core

// Port of crates/cpui/src/ui/resizable.rs: split panes with a draggable divider.
//
// `first` and `second` take the panes' closures as Rust's do. Nax has no Drop: a split whose
// second pane is not declared is closed with ui_resizable_second_t.close().

// A 1 px line with 2 px of grab area on each side.
pub const UI_RESIZABLE_HANDLE = 5.0
// Distance per arrow key press, also for table column handles.
pub const UI_RESIZABLE_STEP = 16.0

fn ui_resizable_infinity():f32 {
    return (1.0 as f32) / (0.0 as f32)
}

fn ui_resizable_is_finite(f32 v):bool {
    return v == v && v <= (3.4028235e38 as f32) && v >= -(3.4028235e38 as f32)
}

fn ui_resizable_clamp(f32 v, f32 lo, f32 hi):f32 {
    var out = v
    if out < lo { out = lo }
    if out > hi { out = hi }
    return out
}

// Two panes with a draggable divider, created by Ui::resizable.
pub type ui_resizable_t = struct {
    ptr<ui_core_t> ui
    ptr<f32> size
    bool is_vertical
    f32 min_px
    f32 max_px
    bool has_min_rest
    f32 min_rest_px
    bool sized_second
}

// A split whose first pane is declared.
pub type ui_resizable_second_t = struct {
    ptr<ui_core_t> ui
    u64 id
    style_t pane
    bool done
}

// Ui::resizable: two panes side by side with a draggable divider. `size` is the first pane's
// width in logical pixels, written back while dragging.
pub fn ui_core_t.resizable(*self, ptr<f32> size):ui_resizable_t {
    return ui_resizable_t{ui: self, size: size, max_px: ui_resizable_infinity()}
}

// Stacks the panes, first on top. `size` is then a height.
pub fn ui_resizable_t.vertical(self):ui_resizable_t {
    var r = self
    r.is_vertical = true
    return r
}

// Makes `size` the second pane's, with the first taking the rest.
pub fn ui_resizable_t.size_second(self):ui_resizable_t {
    var r = self
    r.sized_second = true
    return r
}

// The smallest size of the pane `size` is of. The other keeps at least the same, unless min_rest
// says otherwise.
pub fn ui_resizable_t.min(self, f32 size):ui_resizable_t {
    var r = self
    r.min_px = size
    return r
}

// The largest size of the pane `size` is of.
pub fn ui_resizable_t.max(self, f32 size):ui_resizable_t {
    var r = self
    r.max_px = size
    return r
}

// The smallest size of the pane that takes the rest, where it differs from min.
pub fn ui_resizable_t.min_rest(self, f32 size):ui_resizable_t {
    var r = self
    r.has_min_rest = true
    r.min_rest_px = size
    return r
}

// A pane `size` long along the split, or else taking the rest of it.
fn ui_resizable_pane(bool vertical, bool has_size, f32 size):style_t {
    var pane = style_column().overflow_hidden()
    if !has_size { return pane.fill() }
    if vertical { return pane.w_fill().h_px(size) }
    return pane.h_fill().w_px(size)
}

// Resizable::first: declares the first pane, a clipping column, followed by the divider.
pub fn ui_resizable_t.first(self, fn(ptr<ui_core_t>):void f):ui_resizable_second_t {
    var ui = self.ui
    var vertical = self.is_vertical
    var min = self.min_px
    var max = self.max_px
    var sized_second = self.sized_second
    var id = ui.next_id(UI_KIND_CONTAINER)
    var handle = ui_core_with_str(id, 'handle')
    var disabled = ui.disabled
    var handle_len = UI_RESIZABLE_HANDLE as f32
    var whole = ui.ctx.local_rect_of(id)
    // The maximum also leaves the other pane its minimum.
    var extent = whole[1].w
    if vertical { extent = whole[1].h }
    var room = ui_resizable_infinity()
    if whole[0] {
        var rest = min
        if self.has_min_rest { rest = self.min_rest_px }
        room = extent - handle_len - rest
    }
    var limit = max
    if room < limit { limit = room }
    if limit < min { limit = min }
    var response = ui.respond(handle, !ui.disabled)
    var keys = input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT) | input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN) | input_keyset_of(KEY_HOME) | input_keyset_of(KEY_END)
    var tf = ui.take_focus(handle, keys)
    var focused = tf[0]
    var ring = tf[1]
    var value = *self.size
    // Arrows move the divider, which away from the sized pane grows it.
    var step = UI_RESIZABLE_STEP as f32
    if sized_second { step = -step }
    if focused {
        var wk = ui.ctx.input.widget_keys()
        var k = 0
        for k < wk.len() {
            var key = wk[k]
            k += 1
            // Steps from where the divider is shown, not from a size beyond the limits.
            if key == KEY_LEFT || key == KEY_UP {
                value = ui_resizable_clamp(value, min, limit) - step
            } else if key == KEY_RIGHT || key == KEY_DOWN {
                value = ui_resizable_clamp(value, min, limit) + step
            } else if key == KEY_HOME {
                value = min
            } else if key == KEY_END && ui_resizable_is_finite(limit) {
                value = limit
            }
        }
    }
    var pointer = ui.ctx.local_pointer_for(id)
    if pointer[0] && whole[0] {
        var x = pointer[1]
        var y = pointer[2]
        var r = whole[1]
        var along = x - r.x
        if vertical { along = y - r.y }
        // Where on the divider it was grabbed, so that it does not jump to the pointer.
        if ui.ctx.input.pressed && ui.ctx.has_hot && ui.ctx.hot == handle {
            var at = response.last_rect
            var hr = ui.ctx.local_rect_of(handle)
            if hr[0] { at = hr[1] }
            var grab = x - at.x
            if vertical { grab = y - at.y }
            var kept = ui.local_mut_pair(id, 'grab', grab)
            *kept = grab
        }
        if response.pressed {
            var grabbed = ui.local_mut_pair(id, 'grab', handle_len / (2.0 as f32))
            var divider = along - *grabbed
            if sized_second {
                value = extent - handle_len - divider
            } else {
                value = divider
            }
        }
    }
    if !disabled {
        ui.ctx.grabbers.push(handle)
        if response.hovered || response.pressed {
            ui.ctx.cursor = CURSOR_RESIZE_HORIZONTAL
            if vertical { ui.ctx.cursor = CURSOR_RESIZE_VERTICAL }
        }
    }
    // Write only user moves; fitting a smaller window affects display, not the caller's value.
    if value != *self.size { *self.size = ui_resizable_clamp(value, min, limit) }
    var shown = ui_resizable_clamp(*self.size, min, limit)

    var outer = style_row()
    if vertical { outer = style_column() }
    var node = ui.open_plain(outer.fill())
    ui.widget_add(id, node)
    ui.open_plain(ui_resizable_pane(vertical, !sized_second, shown))
    ui.nested_enter(ui_core_with_str(id, 'first'))
    f(ui)
    ui.nested_leave()
    ui.tree.close()

    var theme = &ui.theme
    var active = response.hovered || response.pressed || ring > (0.0 as f32)
    var target = 0.0 as f32
    if active { target = 1.0 as f32 }
    var glow = ui.animate(handle, 0, target)
    var bar = style_row().h_fill().w_px(handle_len).px(2.0)
    if vertical { bar = style_column().w_fill().h_px(handle_len).py(2.0) }
    var bar_node = ui.open_plain(bar)
    ui.interactive(handle, bar_node)
    var line = style_default().fill().rounded(theme.radius_sm).bg(theme.border.mix(theme.accent, glow)).focus_ring(*theme, ring)
    ui.open_plain(line)
    ui.tree.close()
    ui.tree.close()
    var access = ui.describe(handle, bar_node, ACCESS_ROLE_SPLITTER)
    var top = shown
    if ui_resizable_is_finite(limit) { top = limit }
    access.set_numeric_step(shown as f64, min as f64, top as f64, UI_RESIZABLE_STEP as f64)
    access.disabled = disabled
    return ui_resizable_second_t{ui: ui, id: id, pane: ui_resizable_pane(vertical, sized_second, shown)}
}

// ResizableSecond::second: declares the second pane, a clipping column taking the remaining
// space, or as large as `size` after size_second.
pub fn ui_resizable_second_t.second(*self, fn(ptr<ui_core_t>):void f):void {
    var ui = self.ui
    ui.open_plain(self.pane)
    ui.nested_enter(ui_core_with_str(self.id, 'second'))
    f(ui)
    ui.nested_leave()
    ui.tree.close()
    self.close()
}

// Closes the split without a second pane too (Rust's Drop), or later widgets would land inside it.
pub fn ui_resizable_second_t.close(*self):void {
    if !self.done {
        self.done = true
        self.ui.tree.close()
    }
}
