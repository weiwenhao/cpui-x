mod core

import cpui.render as render

// ui.rs Ui::font_system: the fonts the window draws with, to measure text,
// place carets and read font metrics during layout (render/renderer_font_system.x); the results
// equal those of the frame that draws. Null where the Ui measures without a font system.
pub fn ui_core_t.font_system(*self):ptr<render.font_system_t> {
    if !self.has_measure { return null }
    var model = &self.measure_model
    if model.status != 1 { return null }
    if model.source != null { return model.source as ptr<render.font_system_t> }
    return &model.system
}

// FontSystem::revision of the fonts text is measured with, which changes whenever they measure differently; 0 without any.
fn ui_core_t.font_revision(*self):u64 {
    var system = self.font_system()
    if system == null { return 0 as u64 }
    return system.revision
}
