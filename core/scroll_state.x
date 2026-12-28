mod core

import cpui.render as render

// Port of crates/cpui/src/context.rs::ScrollState and ui/scroll.rs::ScrollMetrics
// value logic (fields, metrics, at_end, overflows, shift, room, viewport_for).
// Instant is f64 seconds with has_* flags, like the inertia port.

pub type scroll_metrics_t = struct {
    f32 offset
    f32 viewport
    f32 extent
}
pub fn scroll_metrics_t.max_offset(self):f32 {
    var m = self.extent - self.viewport
    if m < 0.0 { m = 0.0 }
    return m
}
pub fn scroll_metrics_t.progress(self):f32 {
    var m = self.max_offset()
    if m > 0.0 {
        var p = self.offset / m
        if p < 0.0 { p = 0.0 }
        if p > 1.0 { p = 1.0 }
        return p
    }
    return 0.0
}

pub type scroll_state_t = struct {
    f32 offset
    f32 viewport
    f32 extent
    render.rect_t frame
    // Local-to-window transform of the scroll area's node; zero (from a literal) is identity.
    layout_transform_t transform
    render.rect_t clip
    bool has_viewport_reader
    u64 viewport_reader
    bool has_viewport_query
    u64 viewport_query
    f32 grab
    bool horizontal
    f32 row
    bool has_parent
    u64 parent
    f32 laid
    bool detached
    u64 seen
    bool has_moved_at
    f64 moved_at
    bool has_wanted_at
    f64 wanted_at
    bool has_settled_at
    f64 settled_at
}

pub fn scroll_state_new():scroll_state_t { return scroll_state_t{} }
pub fn scroll_state_t.laid_out(self):bool { return self.seen > 0 }

pub fn scroll_state_t.viewport_for(self, u64 area, u64 owner):(bool, render.rect_t) {
    var own = self.has_viewport_reader && self.viewport_reader == owner
    if self.laid_out() && (area == owner || own) { return (true, self.clip) }
    return (false, render.rect_t{})
}

pub fn scroll_state_t.metrics(self):scroll_metrics_t {
    var max = self.extent - self.viewport
    if max < 0.0 { max = 0.0 }
    var off = self.offset
    if off < 0.0 { off = 0.0 }
    if off > max { off = max }
    return scroll_metrics_t{offset: off, viewport: self.viewport, extent: self.extent}
}

pub fn scroll_state_t.at_end(self):bool {
    var m = self.metrics()
    var max = m.max_offset()
    var backed_up = self.seen != 0 && self.offset < self.laid && m.offset < max
    return !self.detached && !backed_up && m.offset >= max - (1.0 as f32)
}
pub fn scroll_state_t.overflows(self):bool { return self.viewport > (0.0 as f32) && self.extent > self.viewport }
pub fn scroll_state_t.shift(*self, f32 by):void {
    self.offset += by
    self.laid += by
    self.extent += by
}
pub fn scroll_state_t.room(self, f32 delta):f32 {
    var max = self.metrics().max_offset()
    if delta > (0.0 as f32) {
        var v = max - self.offset
        if v < 0.0 { v = 0.0 }
        return v
    }
    if delta < (0.0 as f32) {
        var v2 = self.offset
        if v2 < 0.0 { v2 = 0.0 }
        return v2
    }
    return 0.0 as f32
}

pub const SCROLLBAR_HOVER = 0
pub const SCROLLBAR_SCROLL = 1
pub const SCROLLBAR_AUTO = 2
pub const SCROLLBAR_NEVER = 3
pub fn scroll_bar():f32 { return 6.0 as f32 }
pub fn scroll_bar_wide():f32 { return 10.0 as f32 }
pub fn scroll_bar_inset():f32 { return 2.0 as f32 }
pub fn scroll_bar_min():f32 { return 24.0 as f32 }
pub fn scroll_gutter():f32 { return 14.0 as f32 }
pub const SCROLL_HIDE_DELAY_MS = 600

pub type scroll_setup_t = struct {
    int show
    bool gutter
    bool has_snap
    int snap
    bool smooth
}
pub fn scroll_setup_t.make_room(self, style_t style_in, bool down, bool across):style_t {
    var s = style_in
    if self.gutter && self.show != SCROLLBAR_NEVER {
        if down { s.padding.right += scroll_gutter() }
        if across { s.padding.bottom += scroll_gutter() }
    }
    return s
}
pub fn scroll_setup_t.has_gutter(self):bool { return self.gutter && self.show != SCROLLBAR_NEVER }

// ui/scroll.rs::thumb_of — thumb offset/length and track length; None when content fits.
pub fn scroll_thumb_of(scroll_state_t state, bool corner):(bool, f32, f32, f32) {
    var side = state.frame.h
    if state.horizontal { side = state.frame.w }
    var track = side - (2.0 as f32) * scroll_bar_inset()
    if corner { track -= scroll_bar_wide() + scroll_bar_inset() }
    var view = state.viewport
    var extent = state.extent
    if extent <= view || view <= (0.0 as f32) || track <= (0.0 as f32) { return (false, 0.0, 0.0, 0.0) }
    var len = track * view / extent
    if len < scroll_bar_min() { len = scroll_bar_min() }
    if len > track { len = track }
    var f = state.offset / (extent - view)
    if f < (0.0 as f32) { f = 0.0 }
    if f > (1.0 as f32) { f = 1.0 }
    var top = (track - len) * f
    return (true, top, len, track)
}
