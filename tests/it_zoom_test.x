import cpui.core as core
import cpui.render as r
import cpui.testkit as tk

// tests/integration/zoom.rs: interface zoom: the layout, the pointer and assistive technology
// follow it.

type zoomed_t:core.app_t = struct {
    // Option<f32>: the zoom the next build sets, taken by it.
    bool has_zoom
    f32 zoom
    f32 width
    f32 height
    int clicks
}

pub fn zoomed_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.has_zoom {
        self.has_zoom = false
        ui.set_zoom(self.zoom)
    }
    var size = ui.window_size()
    self.width = size[0]
    self.height = size[1]
    ui.column().p(10.0).children(fn(ptr<core.ui_core_t> ui) {
        if ui.button('Click').clicked() { self.clicks += 1 }
    })
}

fn zoom_scales_the_layout_the_pointer_and_assistive_technology() {
    var app = zoomed_t{}
    var h = tk.sized(core.app_runner_app_for(&app), 400.0, 300.0)
    app.has_zoom = true
    app.zoom = 2.0
    h.frame()
    // The window keeps its size, so the interface has half the room.
    tk.check(app.width == 200.0 && app.height == 150.0, 'zoom: half the room')
    var tree = h.ui().accessibility()
    var found = false
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].id == tree.root { found = true }
        i += 1
    }
    // The root's transform, Affine::scale: [2, 0, 0, 2, 0, 0].
    tk.check(found && tree.scale == 2.0, 'zoom: the root scales by the zoom')
    h.click(core.ACCESS_ROLE_BUTTON, 'Click')
    tk.check(app.clicks == 1, 'zoom: the pointer follows the zoom')
    // Zoom stays within the range the text size has.
    [f32; 3] asked = [10.0, 0.1, 0.0]
    asked[2] = 0.0 / 0.0
    [f32; 3] zooms = [3.0, 0.5, 1.0]
    var k = 0
    for k < 3 {
        app.has_zoom = true
        app.zoom = asked[k]
        h.frame()
        tk.check(h.ctx().zoom() == zooms[k], tk.cat('zoom: within range, case ', tk.itoa(k)))
        k += 1
    }
}

fn main() {
    zoom_scales_the_layout_the_pointer_and_assistive_technology()
    tk.report('zoom')
}
