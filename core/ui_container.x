mod core

// The constructors of crates/cpui/src/ui/container.rs that ui_core.x does not have: Ui::container,
// Ui::card, Ui::skeleton, Ui::overlay and Ui::overlay_for, with Container's Mode::Overlay and its Drop (`show`).
// The card and skeleton styles are ui_card_style and ui_skeleton_style of ui_widget_controls.x.

// Ui::container: a container of `style`.
pub fn ui_core_t.container(*self, style_t style):ui_core_container_t {
    return ui_core_container_t{ui: self, style_value: style}
}

// Ui::card: a raised surface for a group of content.
pub fn ui_core_t.card(*self):ui_core_container_t {
    return ui_core_container_t{ui: self, style_value: ui_card_style(self.theme)}
}

// Ui::skeleton: a placeholder one line of body text high until sized, pulsing between full and
// half strength every two seconds while the theme has motion.
pub fn ui_core_t.skeleton(*self):ui_core_container_t {
    var strength = 1.0 as f32
    if self.theme.motion_enabled(MOTION_EFFECT_FEEDBACK) {
        var elapsed = (self.ctx.last_time - self.ctx.epoch) as f32
        if elapsed < 0.0 { elapsed = 0.0 }
        self.ctx.repaint = true
        strength = ui_skeleton_strength(self.theme, elapsed)
    }
    var line = self.glyph_height(self.theme.font_size)
    return ui_core_container_t{ui: self, style_value: ui_skeleton_style(self.theme, strength, line)}
}

// Ui::overlay: a floating container at `place`, shown while it is declared.
pub fn ui_core_t.overlay(*self, place_t place):ui_core_container_t {
    var c = ui_core_container_t{ui: self, style_value: style_column()}
    c.overlay_mode = true
    c.overlay_place = ui_overlay_place(place)
    return c
}

// Ui::overlay_for: a floating container that follows `anchor`; `place` still sets its geometry.
pub fn ui_core_t.overlay_for(*self, ptr<ui_core_response_t> anchor, place_t place):ui_core_container_t {
    var c = ui_core_container_t{ui: self, style_value: style_column()}
    c.overlay_mode = true
    c.overlay_place = place.following(anchor.id)
    return c
}

// Drop for Container: a container declared without children is placed empty.
pub fn ui_core_container_t.show(*self):void {
    var ui = self.ui
    if self.overlay_mode {
        var o = ui.container_overlay_begin(self)
        ui.container_overlay_finish(o)
        return
    }
    ui.container_begin_at(self)
    ui.container_close(null)
}

// Container::place, Mode::Overlay, up to `f`: the container's disabled state carries into the
// layer; its text settings do not, as a floating layer inherits none. Returns the outer disabled
// state for container_overlay_finish. Both are apart from container_children, of which a program has
// one for each closure given to it.
#inline never
fn ui_core_t.container_overlay_begin(*self, ptr<ui_core_container_t> c):ui_container_overlay_t {
    var outer = self.disabled
    if c.is_disabled { self.disabled = true }
    var layer = self.float_layer_begin(c.overlay_place, c.style_value, true)
    return ui_container_overlay_t{id: layer.id, disabled: outer}
}

type ui_container_overlay_t = struct {
    u64 id
    bool disabled
}

// Container::place, Mode::Overlay, after `f`: the layer's response.
#inline never
fn ui_core_t.container_overlay_finish(*self, ui_container_overlay_t o):ui_core_response_t {
    self.float_layer_end()
    var response = self.respond(o.id, !self.disabled)
    self.disabled = o.disabled
    return response
}

// Container::children / children_with_response for Mode::Overlay.
fn ui_core_t.container_overlay(*self, ptr<ui_core_container_t> c, fn(ptr<ui_core_t>):void body):ui_core_response_t {
    var o = self.container_overlay_begin(c)
    body(self)
    return self.container_overlay_finish(o)
}

