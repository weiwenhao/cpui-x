mod core

// ui/text.rs: the Element<Text> methods that ui_core.x does not define (the text builder,
// ui_core_text_t, and its show are there; its Element methods come from ui_element.x).

// Element<Text>::letter_spacing: extra space after each character, scaled with the text.
pub fn ui_core_text_t.letter_spacing(self, f32 spacing):ui_core_text_t {
    var t = self
    t.spec.font = t.spec.font.with_letter_spacing(spacing * t.ui.theme.text_scale)
    return t
}

// Element<Text>::font_thin ... font_black: FontWeight::THIN ... BLACK.
pub fn ui_core_text_t.font_thin(self):ui_core_text_t { return self.font_weight(100) }
pub fn ui_core_text_t.font_extralight(self):ui_core_text_t { return self.font_weight(200) }
pub fn ui_core_text_t.font_light(self):ui_core_text_t { return self.font_weight(300) }
pub fn ui_core_text_t.font_normal(self):ui_core_text_t { return self.font_weight(400) }
pub fn ui_core_text_t.font_medium(self):ui_core_text_t { return self.font_weight(500) }
pub fn ui_core_text_t.font_semibold(self):ui_core_text_t { return self.font_weight(600) }
pub fn ui_core_text_t.font_extrabold(self):ui_core_text_t { return self.font_weight(800) }
pub fn ui_core_text_t.font_black(self):ui_core_text_t { return self.font_weight(900) }

// Element<Text>::italic / not_italic
pub fn ui_core_text_t.italic(self):ui_core_text_t { return self.font_italic(true) }
pub fn ui_core_text_t.not_italic(self):ui_core_text_t { return self.font_italic(false) }

// Element<Text>::font: a render.FONT_KIND_*.
pub fn ui_core_text_t.font(self, int kind):ui_core_text_t { return self.font_kind(kind) }

// Element<Text>::tabular_nums
pub fn ui_core_text_t.tabular_nums(self, bool tabular):ui_core_text_t {
    var t = self
    t.spec.font.tabular_nums = tabular
    return t
}

// Element<Text>::text_align: an ALIGN_*.
pub fn ui_core_text_t.text_align(self, int align):ui_core_text_t { return self.align(align) }

// Element<Text>::w / w_fill
pub fn ui_core_text_t.w(self, sizing_t width):ui_core_text_t { return self.width(width) }
pub fn ui_core_text_t.w_fill(self):ui_core_text_t { return self.width(sizing_fill()) }
