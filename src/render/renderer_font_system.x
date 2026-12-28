mod render

import allocator as ac
import cpui.src.font.{font_system_t, font_t, text_metrics_t}

// renderer.rs FontSystem: measures text, places carets and reads font metrics during layout as the
// Frame that draws it does (draw/frame.rs Frame::measure .. selection_spans, below). Both shape
// with the same fonts and cached lines, so layout and drawing agree at any scale. Byte ranges are
// start and end; the callbacks of Rust (clusters, selection_spans) return a vec here.

// GlyphCache::line: `text` laid out in the whole style of `font` (weight, slant, letter spacing
// and tabular figures), cached.
fn font_system_t.line_of(*self, font_t font, string text, int dir):text_pipeline_layout_t {
    return text_system_layout_font(self, font, text, dir)
}

// FontSystem::metrics
pub fn font_system_t.metrics(*self, font_t font):text_metrics_t {
    return self.metrics_loaded_ref(font.kind, font.custom_index, font.size)
}

// FontSystem::measure: the width of `text` on one line, in the whole font style.
pub fn font_system_t.measure(*self, font_t font, string text):f32 {
    var m = text_system_measure_font(self, font, text)
    if m.status != 1 { return 0.0 }
    return m.width
}

// FontSystem::measure_line: one line of a paragraph of direction `dir`, as Frame::text_line
// draws it.
pub fn font_system_t.measure_line(*self, font_t font, string text, int dir):f32 {
    var layout = text_system_layout_font(self, font, text, dir)
    if layout.status != 1 { return 0.0 }
    return layout.width
}

// FontSystem::measure_in: the width of byte range start..end of `text` as drawn within all of it
// (GlyphCache::measure_in, RangeLine::Cut).
pub fn font_system_t.measure_in(*self, font_t font, string text, int start, int end):f32 {
    var layout = text_system_layout_font(self, font, text, -1)
    if layout.status != 1 { return 0.0 }
    if start <= 0 && end >= text.len() { return layout.width }
    // RangeLine::Alone: a line with a right-to-left run is shaped range by range.
    if layout.line.rtl {
        var alone = text_system_layout_in(self, font, text, start, end)
        if alone.status != 1 { return 0.0 }
        return alone.width
    }
    var cut = layout.line.cut(start, end)
    return cut.end - cut.start
}

// FontSystem::clusters: the clusters of `text` shaped as one line in direction `dir`, from left
// to right.
pub fn font_system_t.clusters(*self, font_t font, string text, int dir):vec<text_cluster_t> {
    var out = vec<text_cluster_t>.alloc(&ac.heap, text_cluster_t{}, 0)
    var layout = self.line_of(font, text, dir)
    if layout.status != 1 { return out }
    var i = 0
    for i < layout.line.clusters.len() {
        var c = layout.line.clusters[i]
        out.push(text_cluster_t{start: c.start as int, end: c.end as int, x: c.x, width: c.w, rtl: c.rtl})
        i += 1
    }
    return out
}

// FontSystem::caret_x: the caret x before byte `index`.
pub fn font_system_t.caret_x(*self, font_t font, string text, int dir, int index):f32 {
    if text.len() == 0 { return 0.0 }
    var layout = self.line_of(font, text, dir)
    if layout.status != 1 { return 0.0 }
    return layout.line.caret_x(text, index)
}

// FontSystem::index_at: the byte boundary nearest x.
pub fn font_system_t.index_at(*self, font_t font, string text, int dir, f32 x):int {
    if text.len() == 0 { return 0 }
    var layout = self.line_of(font, text, dir)
    if layout.status != 1 { return 0 }
    return layout.line.index_at(text, x)
}

// FontSystem::selection_spans: the left and right edge of each stretch of the selected bytes.
pub fn font_system_t.selection_spans(*self, font_t font, string text, int dir, int start, int end):vec<text_span_t> {
    var layout = self.line_of(font, text, dir)
    if layout.status != 1 { return vec<text_span_t>.alloc(&ac.heap, text_span_t{}, 0) }
    return layout.line.spans(text, start, end)
}

// draw/frame.rs: the same, as the frame that draws the text measures it.

pub fn frame_t.metrics(*self, font_t font):text_metrics_t {
    if self.fonts == null { return text_metrics_t{} }
    return self.fonts.metrics(font)
}

pub fn frame_t.measure(*self, font_t font, string text):f32 {
    if self.fonts == null { return 0.0 }
    return self.fonts.measure(font, text)
}

pub fn frame_t.measure_in(*self, font_t font, string text, int start, int end):f32 {
    if self.fonts == null { return 0.0 }
    return self.fonts.measure_in(font, text, start, end)
}

pub fn frame_t.clusters(*self, font_t font, string text, int dir):vec<text_cluster_t> {
    if self.fonts == null { return vec<text_cluster_t>.alloc(&ac.heap, text_cluster_t{}, 0) }
    return self.fonts.clusters(font, text, dir)
}

pub fn frame_t.caret_x(*self, font_t font, string text, int dir, int index):f32 {
    if self.fonts == null { return 0.0 }
    return self.fonts.caret_x(font, text, dir, index)
}

pub fn frame_t.index_at(*self, font_t font, string text, int dir, f32 x):int {
    if self.fonts == null { return 0 }
    return self.fonts.index_at(font, text, dir, x)
}

pub fn frame_t.selection_spans(*self, font_t font, string text, int dir, int start, int end):vec<text_span_t> {
    if self.fonts == null { return vec<text_span_t>.alloc(&ac.heap, text_span_t{}, 0) }
    return self.fonts.selection_spans(font, text, dir, start, end)
}
