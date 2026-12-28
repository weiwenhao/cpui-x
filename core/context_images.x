mod core

import allocator as ac
import cpui.render as render

// Port of crates/cpui/src/context/images.rs: images drawn smaller than their bitmaps, averaged once per
// size and kept while shown, so that a redraw copies pixels instead of averaging the source again.
//
// Context::images is ui.image_cache. shrink_images runs after the frame's damage is declared and before
// it is painted, as Context::frame runs it; paint draws an image from its copy at the drawn size
// (context_images_t.get), or from the bitmap when it is not drawn smaller.

// A bitmap averaged to the size it is drawn at, and whether a node showed it this frame.
pub type context_image_copy_t = struct {
    u64 key
    u32 w
    u32 h
    bitmap_t copy
    bool shown
    // The next copy of the same bitmap, at another size, or -1.
    int next
}

// A copy of a bitmap twice or more as large as it is drawn, halved while it stays at least as large,
// which its copies are made from: a window being resized changes the size every frame, and averaging
// the whole bitmap each time would be slow. Kept while its bitmap is shown.
pub type context_image_halved_t = struct {
    u64 key
    bitmap_t halved
    bool shown
}

// How many copies that are no longer shown are put by, and their bytes at most: what a list filters out as one types
// often comes back with the next key. Rust makes them again.
const CONTEXT_IMAGES_SPARE = 128
const CONTEXT_IMAGES_SPARE_BYTES = 1048576

// Images: bitmaps scaled down, by bitmap key (IdMap<(u64, (u32, u32)), _> and IdMap<u64, _>).
pub type context_images_t = struct {
    vec<context_image_copy_t> copies
    // A bitmap's key to its first copy; the rest follow through `next`.
    id_index_t copy_index
    vec<context_image_halved_t> halved
    id_index_t halved_index
    // The copies put by, the one put by last at the end.
    vec<context_image_copy_t> spare
    int spare_bytes
}

pub fn context_images_new():context_images_t {
    return context_images_t{
        copies: vec<context_image_copy_t>.alloc(&ac.heap, context_image_copy_t{}, 0),
        copy_index: id_index_new(),
        halved: vec<context_image_halved_t>.alloc(&ac.heap, context_image_halved_t{}, 0),
        halved_index: id_index_new(),
        spare: vec<context_image_copy_t>.alloc(&ac.heap, context_image_copy_t{}, 0),
    }
}

pub fn context_images_t.deinit(*self):void {
    var i = 0
    for i < self.copies.len() {
        self.copies[i].copy.rgba.deinit()
        i += 1
    }
    i = 0
    for i < self.halved.len() {
        self.halved[i].halved.rgba.deinit()
        i += 1
    }
    i = 0
    for i < self.spare.len() {
        self.spare[i].copy.rgba.deinit()
        i += 1
    }
    self.spare.deinit()
    self.copies.deinit()
    self.halved.deinit()
    self.copy_index.deinit()
    self.halved_index.deinit()
}

// drawn_size: the size in physical pixels of an image drawn into `rect` at `scale`, rounded as the
// renderer rounds its edges.
fn context_images_drawn_size(render.rect_t rect, f32 scale):(u32, u32) {
    var w = paint_round_half_up(rect.right() * scale) - paint_round_half_up(rect.x * scale)
    var h = paint_round_half_up(rect.bottom() * scale) - paint_round_half_up(rect.y * scale)
    if !(w > 0.0) { w = 0.0 }
    if !(h > 0.0) { h = 0.0 }
    return (w as u32, h as u32)
}

// The copy of the bitmap `key` at `w` × `h`, or -1.
fn context_images_t.copy_at(*self, u64 key, u32 w, u32 h):int {
    var at = self.copy_index.find(key)
    for at >= 0 {
        if self.copies[at].w == w && self.copies[at].h == h { return at }
        at = self.copies[at].next
    }
    return -1
}

// Images::get: the copy of `bitmap` drawn into `rect` at `scale`, if it is drawn smaller; -1 otherwise.
pub fn context_images_t.get(*self, ptr<bitmap_t> bitmap, render.rect_t rect, f32 scale):int {
    var size = context_images_drawn_size(rect, scale)
    return self.copy_at(bitmap.key, size[0], size[1])
}

// Adds a copy, after the bitmap's other copies.
fn context_images_t.insert_copy(*self, u64 key, u32 w, u32 h, bitmap_t copy):void {
    var at = self.copies.len()
    self.copies.push(context_image_copy_t{key: key, w: w, h: h, copy: copy, shown: true, next: -1})
    var last = self.copy_index.find(key)
    if last < 0 {
        self.copy_index.insert(key, at)
        return
    }
    for self.copies[last].next >= 0 {
        last = self.copies[last].next
    }
    self.copies[last].next = at
}

// Images::show: notes that `bitmap` is drawn into `rect` at `scale`, and makes its copy if it is drawn
// smaller and `visible`.
fn context_images_t.show(*self, ptr<bitmap_t> bitmap, render.rect_t rect, f32 scale, bool visible):void {
    var width = bitmap.width
    var height = bitmap.height
    var size = context_images_drawn_size(rect, scale)
    var w = size[0]
    var h = size[1]
    if w == 0 || h == 0 || (w >= width && h >= height) { return }
    var key = bitmap.key
    var at = self.copy_at(key, w, h)
    if at >= 0 {
        self.copies[at].shown = true
    } else if visible && self.take_spare(key, w, h) {
    } else if visible {
        var source = self.source(bitmap, w, h)
        var made = source.scaled_later(0, 0, source.width, source.height, w, h)
        self.insert_copy(key, w, h, made.bitmap)
    }
    var hi = self.halved_index.find(key)
    if hi >= 0 { self.halved[hi].shown = true }
}

// Shows the copy of the bitmap `key` at `w` x `h` again that was put by, if there is one.
fn context_images_t.take_spare(*self, u64 key, u32 w, u32 h):bool {
    var i = self.spare.len() - 1
    for i >= 0 {
        var s = &self.spare[i]
        if s.key == key && s.w == w && s.h == h {
            var copy = s.copy
            self.spare_bytes -= copy.rgba.len()
            self.remove_spare(i)
            self.insert_copy(key, w, h, copy)
            return true
        }
        i -= 1
    }
    return false
}

fn context_images_t.remove_spare(*self, int at):void {
    var i = at
    for i + 1 < self.spare.len() {
        self.spare[i] = self.spare[i + 1]
        i += 1
    }
    frame_vec_truncate(&self.spare, self.spare.len() - 1)
}

// Puts by a copy that is no longer shown; those put by the longest time ago make room.
fn context_images_t.put_by(*self, context_image_copy_t copy):void {
    var bytes = copy.copy.rgba.len()
    if bytes > CONTEXT_IMAGES_SPARE_BYTES / 8 {
        copy.copy.rgba.deinit()
        return
    }
    for self.spare.len() > 0 && (self.spare.len() >= CONTEXT_IMAGES_SPARE || self.spare_bytes + bytes > CONTEXT_IMAGES_SPARE_BYTES) {
        self.spare_bytes -= self.spare[0].copy.rgba.len()
        self.spare[0].copy.rgba.deinit()
        self.remove_spare(0)
    }
    self.spare.push(copy)
    self.spare_bytes += bytes
}

// (from / to.max(1)).checked_ilog2(): -1 for None.
fn context_images_times(u32 from, u32 to):int {
    var d = to
    if d < 1 { d = 1 }
    var q = from / d
    if q == 0 { return -1 }
    var n = 0
    for q > 1 {
        q = q >> 1
        n += 1
    }
    return n
}

// Images::source: what to average into `w` × `h`: `bitmap`, or a halved copy of it that is at least as
// large as that and less than twice as large.
fn context_images_t.source(*self, ptr<bitmap_t> bitmap, u32 w, u32 h):bitmap_t {
    var width = bitmap.width
    var height = bitmap.height
    // Halvings that keep it at least as large.
    var nx = context_images_times(width, w)
    var ny = context_images_times(height, h)
    if nx < 0 || ny < 0 { return *bitmap }
    var n = nx
    if ny < n { n = ny }
    if n <= 0 { return *bitmap }
    var wanted_w = width >> (n as u32)
    var wanted_h = height >> (n as u32)
    var at = self.halved_index.find(bitmap.key)
    if at >= 0 && self.halved[at].halved.width == wanted_w && self.halved[at].halved.height == wanted_h {
        return self.halved[at].halved
    }
    // Smaller from a larger copy, larger again from the bitmap.
    var from = *bitmap
    if at >= 0 && self.halved[at].halved.width > wanted_w { from = self.halved[at].halved }
    // Made at once, with what is queued: those copies may be of the pixels that go.
    var made = from.scaled(0, 0, from.width, from.height, wanted_w, wanted_h)
    if at >= 0 {
        self.halved[at].halved.rgba.deinit()
        self.halved[at].halved = made.bitmap
        self.halved[at].shown = true
    } else {
        self.halved_index.insert(bitmap.key, self.halved.len())
        self.halved.push(context_image_halved_t{key: bitmap.key, halved: made.bitmap, shown: true})
    }
    return made.bitmap
}

// Whether some copy of the bitmap `key` is shown.
fn context_images_t.shows(*self, u64 key):bool {
    var at = self.copy_index.find(key)
    for at >= 0 {
        if self.copies[at].shown { return true }
        at = self.copies[at].next
    }
    return false
}

// copies.retain(shown) and halved.retain(shown): drops what this frame did not show.
fn context_images_t.retain_shown(*self):void {
    // A copy of a bitmap that shows at another size now is not put by: a width of 0 tells the loop below, which moves the
    // copies the index points to.
    var i = 0
    for i < self.copies.len() {
        if !self.copies[i].shown && self.shows(self.copies[i].key) { self.copies[i].w = 0 }
        i += 1
    }
    var kept = 0
    i = 0
    var dropped = false
    for i < self.copies.len() {
        if self.copies[i].shown {
            if kept != i { self.copies[kept] = self.copies[i] }
            kept += 1
        } else {
            if self.copies[i].w == 0 as u32 { self.copies[i].copy.rgba.deinit() } else { self.put_by(self.copies[i]) }
            dropped = true
        }
        i += 1
    }
    if dropped {
        frame_vec_truncate(&self.copies, kept)
        self.copy_index.clear()
        i = 0
        for i < self.copies.len() {
            self.copies[i].next = -1
            var last = self.copy_index.find(self.copies[i].key)
            if last < 0 {
                self.copy_index.insert(self.copies[i].key, i)
            } else {
                for self.copies[last].next >= 0 {
                    last = self.copies[last].next
                }
                self.copies[last].next = i
            }
            i += 1
        }
    }
    kept = 0
    i = 0
    dropped = false
    for i < self.halved.len() {
        if self.halved[i].shown {
            if kept != i { self.halved[kept] = self.halved[i] }
            kept += 1
        } else {
            self.halved[i].halved.rgba.deinit()
            dropped = true
        }
        i += 1
    }
    if dropped {
        frame_vec_truncate(&self.halved, kept)
        self.halved_index.clear()
        i = 0
        for i < self.halved.len() {
            self.halved_index.insert(self.halved[i].key, i)
            i += 1
        }
    }
}

// Context::shrink_images: makes the copies of the bitmaps this frame shows smaller than they are, and
// drops those it no longer shows.
pub fn ui_core_t.shrink_images(*self, f32 scale):void {
    var images = &self.image_cache
    var i = 0
    for i < images.copies.len() {
        images.copies[i].shown = false
        i += 1
    }
    i = 0
    for i < images.halved.len() {
        images.halved[i].shown = false
        i += 1
    }
    i = 0
    for i < self.images.len() {
        var at = self.images[i].node as int
        var shown = at < self.elements.len() && at < self.tree.nodes.len()
        if shown && self.elements[at].kind == UI_CORE_CONTENT_IMAGE && self.elements[at].payload as int == i {
            var node = &self.tree.nodes[at]
            // Sized where paint draws it: in a scroll area, where it lays out unscrolled.
            var x = 0.0 as f32
            var y = 0.0 as f32
            if at < self.tree.drawn.len() {
                x = self.tree.drawn[at].x
                y = self.tree.drawn[at].y
            }
            var drawn = node.content_in(render.rect_new(x, y, node.rect.w, node.rect.h))
            var seen = false
            if at < self.layout_clips.len() {
                var visible = self.layout_clips[at].intersect(node.content_in(node.rect))
                seen = visible.w > 0.0 && visible.h > 0.0
            }
            images.show(&self.images[i].bitmap, drawn, scale, seen)
        }
        i += 1
    }
    render.scale_finish()
    images.retain_shown()
}
