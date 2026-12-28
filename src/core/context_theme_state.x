mod core

// Port of context/settings.rs Context theme/appearance/text-scale/zoom state.
// Fade animation, theme scopes, text antialias inheritance and locale/keymap fields
// are separate; this state covers set_theme(s), appearance system/light/dark,
// text scale/system scale, set_system_dark, zoom and resolve selection.

pub type context_theme_state_t = struct {
    theme_t theme
    theme_t light
    theme_t dark
    int appearance
    bool system_dark
    text_scale_t text_scale
    f32 system_text_scale
    f32 zoom
    bool has_text_antialias
    int text_antialias
    // The subpixel order of a Subpixel text_antialias.
    int text_antialias_order
    // Context::theme_fade: from, to and how far along, while a new theme's colors fade in.
    bool has_fade
    theme_t fade_from
    theme_t fade_to
    f32 fade_done
    // Counts the changes of the app's theme, so a scope knows one was set within it.
    u32 changes
    // The text the framework shows by itself (settings.rs `locale`).
    locale_t locale
    // Counts set_locale calls, so a Ui copies the locale only after one.
    u32 locale_changes
}

pub fn context_theme_state_new(theme_t theme_in):context_theme_state_t {
    var t = theme_in.with_text_scale(1.0)
    return context_theme_state_t{theme: t, light: t, dark: t, appearance: APPEARANCE_SYSTEM, text_scale: text_scale_system(), system_text_scale: 1.0, zoom: 1.0, locale: locale_en()}
}

pub fn context_theme_state_t.themes(self):(theme_t, theme_t) { return (self.light, self.dark) }

fn context_theme_state_t.text_scale_now(self):f32 {
    if self.text_scale.kind == TEXT_SCALE_FIXED { return self.text_scale.value }
    return self.system_text_scale
}

pub fn context_theme_state_t.resolve_theme(*self):void {
    var dark = false
    if self.appearance == APPEARANCE_DARK { dark = true } else if self.appearance == APPEARANCE_SYSTEM { dark = self.system_dark }
    var chosen = self.light
    if dark { chosen = self.dark }
    self.theme = chosen.with_text_scale(self.text_scale_now())
}

pub fn context_theme_state_t.set_theme(*self, theme_t theme):void {
    self.light = theme.with_text_scale(1.0)
    self.dark = self.light
    self.resolve_theme()
}
pub fn context_theme_state_t.set_themes(*self, theme_t light, theme_t dark):void {
    self.light = light.with_text_scale(1.0)
    self.dark = dark.with_text_scale(1.0)
    self.resolve_theme()
}
pub fn context_theme_state_t.set_appearance(*self, int appearance):void { self.appearance = appearance; self.resolve_theme() }
pub fn context_theme_state_t.set_text_scale(*self, text_scale_t scale):void { self.text_scale = scale; self.resolve_theme() }
pub fn context_theme_state_t.set_system_text_scale(*self, f32 scale):void { self.system_text_scale = scale; self.resolve_theme() }
pub fn context_theme_state_t.set_system_dark(*self, bool dark):void { self.system_dark = dark; self.resolve_theme() }
pub fn context_theme_state_t.set_zoom(*self, f32 zoom):void { self.zoom = context_zoom_within(zoom) }
pub fn context_theme_state_t.set_text_antialias(*self, int kind):void { self.has_text_antialias = true; self.text_antialias = kind }

// ---------------------------------------------------------------------------
// Context theme settings (context/settings.rs): the app's theme, chosen by appearance from the
// light and dark themes at the window's text scale, its colors fading in once something is shown.
// ---------------------------------------------------------------------------

// Context::theme: the app's theme. Within Ui::with_theme the Ui's theme is the scoped one.
pub fn context_core_t.theme(*self):theme_t { return self.settings.theme }

// Context::set_theme: the theme for both light and dark appearance.
pub fn context_core_t.set_theme(*self, theme_t theme):void { self.set_themes(theme, theme) }

// Context::set_themes: the light and dark themes, kept at a text scale of 1; the appearance picks
// one of them.
pub fn context_core_t.set_themes(*self, theme_t light, theme_t dark):void {
    self.settings.light = light.with_text_scale(1.0)
    self.settings.dark = dark.with_text_scale(1.0)
    self.resolve_theme()
}

pub fn context_core_t.appearance(*self):int { return self.settings.appearance }

// Context::set_appearance: always light, always dark, or following the system.
pub fn context_core_t.set_appearance(*self, int appearance):void {
    self.settings.appearance = appearance
    self.resolve_theme()
}

pub fn context_core_t.text_scale(*self):text_scale_t { return self.settings.text_scale }

// Context::set_text_scale: the system's text size, as by default, or a fixed scale.
pub fn context_core_t.set_text_scale(*self, text_scale_t scale):void {
    self.settings.text_scale = scale
    self.resolve_theme()
}

// Context::set_system_text_scale: the system's text size, applied while the text size follows it.
pub fn context_core_t.set_system_text_scale(*self, f32 scale):void {
    self.settings.system_text_scale = scale
    self.resolve_theme()
}

// Context::set_system_dark: whether the system uses a dark appearance.
pub fn context_core_t.set_system_dark(*self, bool dark):void {
    self.settings.system_dark = dark
    self.resolve_theme()
}

// Context::text_scale_now: the text scale the themes are shown at.
pub fn context_core_t.text_scale_now(*self):f32 { return self.settings.text_scale_now() }

// Context::resolve_theme: a change during a build triggers another pass. Once something is on
// screen, colors fade from what it shows; sizes change at once.
fn context_core_t.resolve_theme(*self):void {
    var st = &self.settings
    var dark = false
    if st.appearance == APPEARANCE_DARK { dark = true } else if st.appearance == APPEARANCE_SYSTEM { dark = st.system_dark }
    var chosen = st.light
    if dark { chosen = st.dark }
    var theme = chosen.with_text_scale(st.text_scale_now())
    var shown = st.theme
    // Already there, or on the way.
    var heading = shown
    if st.has_fade { heading = st.fade_to }
    if theme.eq(heading) { return }
    self.focus.settle = true
    st.changes += 1
    var recolored = !theme.blend(shown, 0.0).eq(shown)
    var fades = theme.motion_enabled(MOTION_EFFECT_FEEDBACK) && self.damage.has_painted && recolored
    st.has_fade = fades
    if fades {
        st.fade_from = shown
        st.fade_to = theme
        st.fade_done = 0.0
        st.theme = shown.blend(theme, 0.0)
    } else {
        st.theme = theme
    }
}

// Context::fade_theme: moves a theme fade on by the frame's time, over twice the theme's motion.
fn context_core_t.fade_theme(*self):void {
    var st = &self.settings
    if !st.has_fade { return }
    st.fade_done += self.dt / (2.0 * st.fade_to.motion)
    if st.fade_done >= 1.0 || !st.fade_to.motion_enabled(MOTION_EFFECT_FEEDBACK) {
        st.theme = st.fade_to
        st.has_fade = false
    } else {
        // Fast at first, settling at the end, as other transitions.
        var left = 1.0 - st.fade_done
        st.theme = st.fade_from.blend(st.fade_to, 1.0 - left * left)
    }
}
