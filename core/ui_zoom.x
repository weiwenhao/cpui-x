mod core

import cpui.render as render

// Port of the interface zoom: ui.rs Ui::zoom, Ui::set_zoom and Ui::window_size, context/settings.rs
// Context::zoom and Context::set_zoom, and context.rs Context::sync_zoom (app_runner_t.sync_zoom,
// which Context::draw and Context::run_passes call before and between the passes).

// Context::zoom: the interface zoom factor (1.0 for none).
pub fn context_core_t.zoom(*self):f32 {
    return self.settings.zoom
}

// Context::set_zoom: the interface zoom factor, scaling everything drawn: from 0.5 to 3, as the text
// size is, and 1 when not finite. A change builds again within the frame. Positions in the input,
// such as the pointer, are in the zoomed interface's logical pixels.
pub fn context_core_t.set_zoom(*self, f32 zoom):void {
    var z = context_zoom_within(zoom)
    if z != self.settings.zoom {
        self.settings.zoom = z
        self.focus.settle = true
    }
}

// Ui::zoom: the interface zoom factor (1.0 for none).
pub fn ui_core_t.zoom(*self):f32 {
    return self.ctx.settings.zoom
}

// Ui::set_zoom: sets the interface zoom factor in every window, effective immediately.
pub fn ui_core_t.set_zoom(*self, f32 zoom):void {
    self.ctx.set_zoom(zoom)
}

// Context::sync_zoom: gives the renderer the zoom asked for and takes its scale, and with it the
// window's logical size; whether the zoom changed.
pub fn app_runner_t.sync_zoom(*self, ptr<render.renderer_software_t> target):bool {
    if target == null { return false }
    var zoom = self.ui.ctx.settings.zoom
    var changed = target.state.zoom_factor() != zoom
    target.state.set_zoom(zoom)
    var size = target.state.logical_size()
    self.width = size[0]
    self.height = size[1]
    self.scale = target.state.scale
    return changed
}
