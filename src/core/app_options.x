mod core


import cpui.src.font.{font_set_default, font_set_t, font_spec_t}

// Port of app.rs Options state/builders (the waker slot is left out: nax wakes through
// Ui::wake_at). Builders return a new value, CPUI mut-self convention. Field/method name
// collisions use with_* names.
pub type options_t = struct {
    string title
    f32 width
    f32 height
    bool has_position
    f32 pos_x
    f32 pos_y
    bool centered_flag
    bool has_min_size
    f32 min_w
    f32 min_h
    bool has_max_size
    f32 max_w
    f32 max_h
    bool resizable
    bool fullscreen
    bool maximized
    bool always_on_top
    bool decorations
    bool transparent
    bool click_through
    bool focused
    bool visible
    bool skip_taskbar
    bool has_parent
    u64 parent_id
    bool integrated_title_bar
    bool has_app_id
    string app_id
    int appearance_kind
    text_scale_t scale
    theme_t theme_light
    theme_t theme_dark
    f32 zoom
    locale_t locale
    // Options::icon: the window icon (Option<Bitmap>).
    bool has_icon
    bitmap_t icon
    // Options::fonts: the interface and monospaced lists, their weights and the app's stacks.
    font_set_t fonts
    // Those fonts, loaded ahead (fonts_early.x), or null.
    ptr<fonts_early_t> early
    // Options::keymap: only the main window's is used.
    action_keymap_t keymap
}
pub fn options_default():options_t {
    // The text is a point smaller on macOS (Theme::light and Theme::dark).
    var is_macos = platform_native_backend_name() == 'appkit-dynamic'
    return options_t{title: 'CPUI', width: 800.0, height: 600.0, resizable: true, decorations: true, focused: true, visible: true, appearance_kind: APPEARANCE_SYSTEM, scale: text_scale_system(), theme_light: theme_light(is_macos), theme_dark: theme_dark(is_macos), zoom: 1.0, locale: locale_en(), fonts: font_set_default(), keymap: action_keymap_new()}
}
pub fn options_new(string title):options_t {
    var o = options_default()
    o.title = title
    return o
}
pub fn options_t.size(self, f32 width, f32 height):options_t { var o = self; o.width = width; o.height = height; return o }
pub fn options_t.position(self, f32 x, f32 y):options_t { var o = self; o.has_position = true; o.pos_x = x; o.pos_y = y; o.centered_flag = false; return o }
pub fn options_t.centered(self):options_t { var o = self; o.centered_flag = true; o.has_position = false; return o }
pub fn options_t.min_size(self, f32 width, f32 height):options_t { var o = self; o.has_min_size = true; o.min_w = width; o.min_h = height; return o }
pub fn options_t.max_size(self, f32 width, f32 height):options_t { var o = self; o.has_max_size = true; o.max_w = width; o.max_h = height; return o }
pub fn options_t.with_resizable(self, bool v):options_t { var o = self; o.resizable = v; return o }
pub fn options_t.with_fullscreen(self, bool v):options_t { var o = self; o.fullscreen = v; return o }
pub fn options_t.with_maximized(self, bool v):options_t { var o = self; o.maximized = v; return o }
pub fn options_t.with_always_on_top(self, bool v):options_t { var o = self; o.always_on_top = v; return o }
pub fn options_t.with_decorations(self, bool v):options_t { var o = self; o.decorations = v; return o }
pub fn options_t.with_transparent(self, bool v):options_t { var o = self; o.transparent = v; return o }
pub fn options_t.with_click_through(self, bool v):options_t { var o = self; o.click_through = v; return o }
pub fn options_t.with_focused(self, bool v):options_t { var o = self; o.focused = v; return o }
pub fn options_t.with_visible(self, bool v):options_t { var o = self; o.visible = v; return o }
pub fn options_t.with_skip_taskbar(self, bool v):options_t { var o = self; o.skip_taskbar = v; return o }
pub fn options_t.parent(self, u64 id):options_t { var o = self; o.has_parent = true; o.parent_id = id; return o }
pub fn options_t.with_integrated_title_bar(self, bool v):options_t { var o = self; o.integrated_title_bar = v; return o }
pub fn options_t.with_app_id(self, string id):options_t { var o = self; o.has_app_id = true; o.app_id = id; return o }
pub fn options_t.appearance(self, int appearance):options_t { var o = self; o.appearance_kind = appearance; return o }
pub fn options_t.text_scale(self, text_scale_t scale):options_t { var o = self; o.scale = scale; return o }
pub fn options_t.theme(self, theme_t t):options_t { var o = self; o.theme_light = t; o.theme_dark = t; return o }
pub fn options_t.themes(self, theme_t light, theme_t dark):options_t { var o = self; o.theme_light = light; o.theme_dark = dark; return o }
pub fn options_t.with_zoom(self, f32 zoom):options_t { var o = self; o.zoom = context_zoom_within(zoom); return o }

pub fn options_t.with_locale(self, locale_t locale):options_t { var o = self; o.locale = locale; return o }

// Options::icon: sets the window icon.
pub fn options_t.with_icon(self, bitmap_t icon):options_t { var o = self; o.has_icon = true; o.icon = icon; return o }
// Options::keymap: sets the keymap. Only the main window's is used.
pub fn options_t.with_keymap(self, action_keymap_t keymap):options_t { var o = self; o.keymap = keymap; return o }
// Options::font: appends a fallback font.
pub fn options_t.font(self, font_spec_t font):options_t { var o = self; o.fonts.ui.push(font); return o }
// Options::mono_font: appends a font for monospaced text; the first that opens is used and the
// rest cover the characters it lacks.
pub fn options_t.mono_font(self, font_spec_t font):options_t { var o = self; o.fonts.mono.push(font); return o }
// Options::fonts: sets all the fonts: the interface and monospaced lists, their weights, and the
// stacks of the app's own kinds of text.
pub fn options_t.with_fonts(self, font_set_t fonts):options_t { var o = self; o.fonts = fonts; return o }
