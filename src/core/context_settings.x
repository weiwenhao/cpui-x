mod core

import cpui.src.font.{text_antialias_t}
import cpui.src.render

// Port of crates/cpui/src/context/settings.rs: the locale, kept in the context's settings
// (context_theme_state_t, which holds the rest of settings.rs).

// Context::set_locale: the text the framework shows by itself, in every window, effective
// immediately. A change asks for another pass.
pub fn context_core_t.set_locale(*self, locale_t locale):void {
    if !locale.eq(self.settings.locale) { self.focus.settle = true }
    self.settings.locale = locale
    self.settings.locale_changes += 1
}

// Context::locale: the text the framework shows by itself.
pub fn context_core_t.locale(*self):locale_t {
    return self.settings.locale
}

// Context::set_text_antialias: how text is smoothed, passed to the renderer before each frame
// is drawn (Context::sync_renderer); the renderer's own choice until it is set.
pub fn context_core_t.set_text_antialias(*self, text_antialias_t antialias):void {
    self.settings.has_text_antialias = true
    self.settings.text_antialias = antialias.kind
    self.settings.text_antialias_order = antialias.order
}

// Ui::set_text_antialias.
pub fn ui_core_t.set_text_antialias(*self, text_antialias_t antialias):void {
    self.ctx.set_text_antialias(antialias)
}

// Context::sync_renderer: the theme's background, which text is also tuned for, and the text
// antialiasing when the app set one.
pub fn context_core_t.sync_renderer(*self, ptr<render.renderer_t> renderer, render.color_t background):void {
    renderer.set_background(background)
    if self.settings.has_text_antialias {
        renderer.set_text_antialias(text_antialias_t{kind: self.settings.text_antialias, order: self.settings.text_antialias_order})
    }
}
