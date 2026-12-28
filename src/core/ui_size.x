mod core

// Port of ui.rs widget Size helpers (Small/Medium/Large control heights,
// font sizes and horizontal padding from the theme).
pub const UI_SIZE_SMALL = 0
pub const UI_SIZE_MEDIUM = 1
pub const UI_SIZE_LARGE = 2

pub fn ui_size_height(int size, theme_t t):f32 { return ui_size_height_ref(size, &t) }
pub fn ui_size_font(int size, theme_t t):f32 { return ui_size_font_ref(size, &t) }
pub fn ui_size_padding(int size, theme_t t):f32 { return ui_size_padding_ref(size, &t) }

// The same of the theme behind `t`, which is not copied.
pub fn ui_size_height_ref(int size, ptr<theme_t> t):f32 {
    if size == UI_SIZE_SMALL { return t.control_height_sm }
    if size == UI_SIZE_MEDIUM { return t.control_height }
    return t.control_height_lg
}
pub fn ui_size_font_ref(int size, ptr<theme_t> t):f32 {
    if size == UI_SIZE_SMALL { return t.font_size_sm }
    if size == UI_SIZE_MEDIUM { return t.font_size }
    return t.font_size + (1.0 as f32)
}
pub fn ui_size_padding_ref(int size, ptr<theme_t> t):f32 {
    if size == UI_SIZE_SMALL { return t.spacing * (1.25 as f32) }
    if size == UI_SIZE_MEDIUM { return t.spacing * (1.75 as f32) }
    return t.spacing * (2.25 as f32)
}

// ui.rs Kind enum tag order (part of derived widget ids) and KINDS count.
pub const UI_KIND_CONTAINER = 0
pub const UI_KIND_TEXT = 1
pub const UI_KIND_BUTTON = 2
pub const UI_KIND_CHECK = 3
pub const UI_KIND_INPUT = 4
pub const UI_KIND_CANVAS = 5
pub const UI_KIND_CUSTOM = 6
pub const UI_KIND_SCROLL = 7
pub const UI_KIND_LIST = 8
pub const UI_KIND_SPACER = 9
pub const UI_KIND_SWITCH = 10
pub const UI_KIND_SEPARATOR = 11
pub const UI_KIND_OVERLAY = 12
pub const UI_KIND_SELECT = 13
pub const UI_KIND_TABS = 14
pub const UI_KIND_IMAGE = 15
pub const UI_KIND_RADIO = 16
pub const UI_KIND_COLLAPSE = 17
pub const UI_KIND_NUMBER = 18
pub const UI_KIND_TABLE = 19
pub const UI_KIND_ROW = 20
pub const UI_KIND_ICON = 21
pub const UI_KIND_BADGE = 22
pub const UI_KIND_FIELD = 23
pub const UI_KIND_WIDGET = 24
pub const UI_KIND_ACCORDION = 25
pub const UI_KIND_PAGINATION = 26
pub fn ui_kinds():int { return 27 }
