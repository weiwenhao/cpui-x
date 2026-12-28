mod render

import libc
import cpui.src.font.{font_quantize, font_system_t, font_t, glyph_char_is_whitespace, text_antialias_t}

// Port of the glyph-drawing core of cpui-render/src/draw/frame.rs:
// Frame::draw_glyph_at_size (key construction, pixel snapping, baseline
// rounding, clip) and the shaped-line walk of draw_line/draw_glyphs.
// text_system_rasterize makes the sprites, which the frame finds in its glyph cache by the same keys
// (frame_text_glyph_key_at).

// East Asian wide characters snap to whole pixels, so thousands of ideographs
// are not cached once per subpixel position (frame.rs::full_width).
pub fn frame_text_full_width(int c):bool {
    if c < 0x1100 { return false }
    if c >= 0x1100 && c <= 0x115f { return true }
    if c >= 0x2e80 && c <= 0x303e { return true }
    if c >= 0x3041 && c <= 0x33ff { return true }
    if c >= 0x3400 && c <= 0x4dbf { return true }
    if c >= 0x4e00 && c <= 0x9fff { return true }
    if c >= 0xa000 && c <= 0xa4cf { return true }
    if c >= 0xac00 && c <= 0xd7a3 { return true }
    if c >= 0xf900 && c <= 0xfaff { return true }
    if c >= 0xfe30 && c <= 0xfe4f { return true }
    if c >= 0xff00 && c <= 0xff60 { return true }
    if c >= 0xffe0 && c <= 0xffe6 { return true }
    if c >= 0x20000 && c <= 0x3fffd { return true }
    return false
}

// frame.rs draw_glyph_at_size: quarter pixels, or whole ones for full-width characters, emoji and
// fitted glyphs.
pub fn frame_text_quarters_at(bool whole, f32 x, f32 scale):f32 {
    var v = 0.0 as f32
    if whole {
        v = round_half_up(x * scale) * 4.0
    } else {
        v = round_half_up(x * scale * 4.0)
    }
    return v
}

// The GlyphKey a frame asks for; at whole pixels when `whole`: full-width characters and emoji.
pub fn frame_text_glyph_key_at(bool whole, u8 slot, u16 glyph, f32 size, f32 x, f32 scale, bool opaque, bool dark, text_antialias_t antialias, bool oblique, u8 widen, ptr<glyph_cache_t> glyphs):glyph_key_t {
    var quarters = frame_text_size_quarters(size, scale)
    var qx = frame_text_quarters_at(whole, x, scale)
    var snapped = libc.floorf(qx / 4.0)
    return frame_text_positioned_key(slot, glyph, quarters, qx, snapped, opaque, dark, antialias, oblique, widen, glyphs)
}

// font_quantize twice (logical, then physical), without building its tuples.
pub fn frame_text_size_quarters(f32 size, f32 scale):u32 {
    var q = libc.roundf(size * 4.0)
    if q < 0.0 { q = 0.0 }
    var logical = ((q as u32) as f32) / 4.0
    var p = libc.roundf(logical * scale * 4.0)
    if p < 0.0 { p = 0.0 }
    return p as u32
}

pub fn frame_text_positioned_key(u8 slot, u16 glyph, u32 quarters, f32 qx, f32 snapped, bool opaque, bool dark, text_antialias_t antialias, bool oblique, u8 widen, ptr<glyph_cache_t> glyphs):glyph_key_t {
    var sub = (qx - snapped * 4.0) as i32
    var decision = glyphs.raster(slot, quarters, antialias, opaque)
    var k = glyph_key_t{}
    k.slot = slot
    k.glyph = glyph
    k.size = quarters
    k.subpixel = sub as u8
    k.oblique = oblique
    k.widen = widen
    k.squeeze = 0 as u8
    k.fit = 0 as u16
    k.dark = dark
    k.raster = decision.raster.kind as u8
    k.raster_order = decision.raster.order as u8
    k.raster_filter = decision.raster.filter as u8
    k.hinted = decision.hinted
    return k
}

fn frame_t.draw_positioned_glyph(*self, int c, u8 slot, u16 glyph, u32 quarters, i16 optical, f32 x, f32 baseline, bool oblique, u8 widen, u32 argb, f32 alpha, irect_t clip) {
    if c < 32 || c == 127 || glyph_char_is_whitespace(c) { return }
    var whole = frame_text_full_width(c) || (self.fonts != null && self.fonts.is_emoji_slot(slot))
    var qx = frame_text_quarters_at(whole, x, self.scale)
    var snapped = libc.floorf(qx / 4.0)
    var key = frame_text_positioned_key(slot, glyph, quarters, qx, snapped, self.opaque, self.dark, self.antialias, oblique, widen, self.glyphs)
    var sprite = self.glyphs.glyphs.lookup_sprite(key, optical)
    if sprite == null || sprite.width == 0 || sprite.height == 0 || sprite.data.len() == 0 { return }
    var baseline_px = pixel_round(baseline * self.scale)
    var area = irect_new(pixel(snapped) + (sprite.left as i32) + self.shift_x, baseline_px - (sprite.top as i32) + self.shift_y, sprite.width as i32, sprite.height as i32)
    if area.x1 <= clip.x0 || area.x0 >= clip.x1 || area.y1 <= clip.y0 || area.y0 >= clip.y1 { return }
    self.draw_sprite(sprite, area, argb, alpha, clip)
}

// What canvas_t.glyph takes as the color of a sprite: the opacity of one that has its own.
fn sprite_color(ptr<glyph_sprite_t> sprite, u32 argb, f32 alpha):u32 {
    if sprite.format != GLYPH_FORMAT_COLOR { return argb }
    var a = alpha
    if a < 0.0 { a = 0.0 }
    if a > 1.0 { a = 1.0 }
    return (a * 255.0) as u32
}

pub fn frame_t.draw_sprite(*self, ptr<glyph_sprite_t> sprite, irect_t area, u32 argb, f32 alpha, irect_t clip) {
    var col = sprite_color(sprite, argb, alpha)
    if sprite.format == GLYPH_FORMAT_COVERAGE {
        self.mask(area, &sprite.data[0] as anyptr, col, clip)
        return
    }
    if self.pending != null {
        self.pending.push(&self.canvas, sprite.format, area, &sprite.data[0] as anyptr, col, clip)
        return
    }
    self.canvas.glyph(sprite.format, area, &sprite.data[0] as anyptr, col, clip)
}

// The rows of pixels that a line drawn at `baseline` reaches, from its glyphs; the second is not below the first when it
// draws none. Glyphs that are not kept yet are made here, as drawing the line would.
pub fn frame_text_line_rows(ptr<frame_t> frame, ptr<font_system_t> system, ptr<text_pipeline_layout_t> layout, f32 x, f32 baseline, color_t color, int supersample):(i32, i32) {
    var top = 2147483647 as i32
    var bottom = 0 - top
    if !frame.has_glyphs || layout.status != 1 { return (top, bottom) }
    frame.ink(color)
    text_system_rasterize(frame, system, *layout, x, supersample)
    var i = 0
    for i < layout.line.glyphs.len() {
        var g = &layout.line.glyphs[i]
        i += 1
        if g.base < 32 || g.base == 127 || glyph_char_is_whitespace(g.base) { continue }
        var whole = frame_text_full_width(g.base) || system.is_emoji_slot(g.slot)
        var key = frame_text_glyph_key_at(whole, g.slot, g.id, layout.size, x + g.x, frame.scale, frame.opaque, frame.dark, frame.antialias, g.oblique, g.widen, frame.glyphs)
        var sprite = frame.glyphs.glyphs.lookup_sprite(key, frame.glyphs.optical(system, g.slot, layout.size))
        if sprite == null || sprite.width == 0 || sprite.height == 0 { continue }
        var from = pixel_round((baseline - g.y) * frame.scale) - (sprite.top as i32)
        if from < top { top = from }
        if from + (sprite.height as i32) > bottom { bottom = from + (sprite.height as i32) }
    }
    return (top, bottom)
}

// Frame::slanted: whether glyphs of `slot` are slanted, italic being asked for and the font
// upright, so that fallback fonts lean with the rest of the line. Without fonts no slot
// holds an italic of its own.
pub fn frame_t.slanted(*self, bool italic, u8 slot):bool {
    if !italic { return false }
    if self.fonts == null { return true }
    return !self.fonts.is_italic_slot(slot)
}

// Frame::draw_line: draws the glyphs of a shaped line whose start is at `x` on the baseline, and returns its right end.
// `size` is the logical font size.
pub fn frame_t.draw_shaped_line(*self, shaped_line_t line, f32 size, f32 x, f32 baseline, color_t color, rect_t clip):f32 {
    if !self.has_glyphs { return x + line.width }
    var faded = self.faded(color)
    if faded.a <= 0.0 { return x + line.width }
    self.dark = text_is_light_ink(faded)
    var argb = faded.argb()
    var pixels = self.clip(clip)
    var quarters = frame_text_size_quarters(size, self.scale)
    var optical_any = self.glyphs.opticals.len() > 0
    var logical = font_quantize(size)[0]
    var i = 0
    for i < line.glyphs.len() {
        var g = &line.glyphs[i]
        var optical = 0 as i16
        if optical_any { optical = self.glyphs.optical_of(g.slot, logical) }
        self.draw_positioned_glyph(g.base, g.slot, g.id, quarters, optical, x + g.x, baseline - g.y, g.oblique, g.widen, argb, faded.a, pixels)
        i += 1
    }
    return x + line.width
}

// Frame::text: `text` on one baseline, shaped as FontSystem measures it; returns the pen after it.
pub fn frame_t.text(*self, font_t font, f32 x, f32 baseline, string text, color_t color, rect_t clip):f32 {
    return self.text_in(font, x, baseline, text, 0, text.len(), color, clip)
}

// Longer lines draw glyph by glyph.
const FRAME_TEXT_VISIBLE = 512

// The sprite is kept as its address: the cache entries own it, and this
// scratch is only read before the frame's next cache change, so storing it
// needs no GC write barrier.
type visible_glyph_t = struct {
    int sprite
    irect_t area
}

// round_half_up of a place on the canvas, as a number.
fn frame_text_round(f32 v):int {
    var i = v as int
    var floor = i as f32
    if floor > v {
        i -= 1
        floor -= 1.0
    }
    // Not asked for in a branch: half of the glyphs of a line go up.
    return i + ((v - floor) * 2.0) as int
}

fn frame_t.try_cached_line(*self, shaped_line_t line, f32 size, f32 origin, f32 baseline, color_t color, rect_t clip_rect):bool {
    var clip = self.clip(clip_rect)
    var scale = self.scale
    var quarters = frame_text_size_quarters(size, scale)
    var cache = self.glyphs
    var gens = &cache.glyphs
    var n = line.glyphs.len()
    // Room for every glyph: a line is drawn whole or not at all, and a long one is no reason to look it up again.
    if cache.visible.len() < n { cache.visible_room(n) }
    var visible = cache.visible
    var shift_x = self.shift_x
    var shift_y = self.shift_y
    var base_row = pixel_round(baseline * scale) + shift_y
    // glyphs.rs get: masks are kept per optical-size coordinate (none for most faces).
    var optical_any = cache.opticals.len() > 0
    var logical = font_quantize(size)[0]
    var faded = self.faded(color)
    if faded.a <= 0.0 { return true }
    var argb = faded.argb()
    if self.draw_mask(line.id, origin, baseline, base_row, argb, clip) { return true }
    var kept = self.draw_strip(line.id, origin, baseline, base_row, argb, clip)
    if kept.drawn { return true }
    if kept.y > clip.y0 { clip.y0 = kept.y }
    // Whether all of the line is drawn, and whether its glyphs stand on one row.
    var whole = true
    var lifted = false
    // The key of the glyph before, whose slot, widening and slant most glyphs share.
    var words = glyph_words_t{}
    var slot = -1
    var widen = 0 as u8
    var oblique = false
    var previous_mark = false
    // Emoji snap to whole pixels as full-width characters do (draw_glyph_at_size).
    var emoji_a = -1
    var emoji_b = -1
    if self.fonts != null {
        emoji_a = self.fonts.emoji as int
        if self.fonts.has_configured_emoji { emoji_b = self.fonts.configured_emoji as int }
    }
    var count = 0
    var ink = irect_t{}
    var reach = size * scale * 8.0
    var first = ((clip.x0 - shift_x) as f32) - reach
    var last = ((clip.x1 - shift_x) as f32) + reach
    var index = 0
    for index < n {
        var glyph = &line.glyphs[index]
        index += 1
        var base = glyph.base
        // Printable ASCII and CJK ideographs, most of what is drawn, are
        // neither squeezed punctuation nor whitespace; ideographs are full width.
        var full = false
        if base >= 0x4e00 && base <= 0x9fff {
            full = true
            previous_mark = false
        } else if base > 32 && base < 0x85 {
            previous_mark = false
        } else {
            var mark = base >= 0x2018 && squeeze_candidate(base)
            if previous_mark && mark { return false }
            previous_mark = mark
            if base <= 32 || glyph_char_is_whitespace(base) { continue }
            full = base >= 0x1100 && frame_text_full_width(base)
        }
        if !full && (glyph.slot as int == emoji_a || glyph.slot as int == emoji_b) { full = true }
        // Full-width characters snap to whole pixels.
        var at = (origin + glyph.x) * scale
        // Far from what is drawn: no glyph reaches over eight ems.
        if at < first || at > last {
            whole = false
            continue
        }
        // In quarters of a pixel.
        var place = 0
        if full { place = frame_text_round(at) * 4 } else { place = frame_text_round(at * 4.0) }
        var snapped = place >> 2
        if glyph.slot as int != slot || glyph.widen != widen || glyph.oblique != oblique {
            slot = glyph.slot as int
            widen = glyph.widen
            oblique = glyph.oblique
            var key = frame_text_positioned_key(glyph.slot, glyph.id, quarters, 0.0, 0.0, self.opaque, self.dark, self.antialias, oblique, widen, cache)
            var optical = 0 as i16
            if optical_any { optical = cache.optical_of(glyph.slot, logical) }
            words = glyph_words_of(&key, optical)
        }
        // The new generation only: these pointers are held until the line is drawn, and a sprite found in the
        // old one would move. The slow path moves it back, and the next frame finds it here.
        var sprite = gens.lookup_new(words.other(glyph.id, place & 3))
        if sprite == null { return false }
        if base == 127 || sprite.width == 0 || sprite.height == 0 { continue }
        var row = base_row
        if glyph.y != 0.0 {
            row = pixel_round((baseline - glyph.y) * scale) + shift_y
            lifted = true
        }
        var top = row - (sprite.top as i32)
        if top >= clip.y1 || top + (sprite.height as i32) <= clip.y0 {
            whole = false
            continue
        }
        var left = (snapped as i32) + (sprite.left as i32) + shift_x
        if left >= clip.x1 || left + (sprite.width as i32) <= clip.x0 || sprite.data.len() == 0 {
            whole = false
            continue
        }
        var v = &visible[count]
        v.sprite = sprite as anyptr as int
        v.area = irect_new(left, top, sprite.width as i32, sprite.height as i32)
        if count == 0 { ink = v.area } else { ink = ink.union_rect(v.area) }
        count += 1
    }
    if count == 0 { return true }
    if whole {
        var all = self.canvas.seen(ink, clip)
        whole = all.x0 == ink.x0 && all.y0 == ink.y0 && all.x1 == ink.x1 && all.y1 == ink.y1
        if whole {
            if !self.keep_mask(line.id, origin, baseline, base_row, lifted, ink, count) {
                self.keep_strip(line.id, origin, baseline, base_row, lifted, argb, faded.a, ink, count)
            }
        }
    }
    // Told of the line at once, the surface has nothing to do per glyph.
    var under = 0 as u32
    var flat = false
    if self.canvas.surface != null {
        var over = ink.intersect(clip).intersect(self.canvas.region)
        flat = self.canvas.over_one(over, argb, &under)
        if self.pending != null { self.pending.ground(&self.canvas, over) } else { self.canvas.surface.touch(over) }
    }
    // All of it can be written where it is.
    var direct = 0
    if flat && whole && self.pending == null { direct = self.canvas.span(ink.y0, ink.x0, ink.x1) as anyptr as int }
    var stride = self.canvas.stride
    var keep_alpha = 0
    if self.canvas.alpha { keep_alpha = 1 }
    var past = ink.x0
    index = 0
    for index < count {
        var v2 = &visible[index]
        index += 1
        var area = &v2.area
        var drawn = v2.sprite as anyptr as ptr<glyph_sprite_t>
        // One that lies over the glyph before it has that under it.
        if !flat || drawn.format != GLYPH_FORMAT_COVERAGE || area.x0 < past {
            self.draw_sprite(drawn, *area, argb, faded.a, clip)
        } else if direct != 0 {
            var to = (direct + (((area.y0 - ink.y0) as int) * stride + ((area.x0 - ink.x0) as int)) * 4) as anyptr
            var cols = drawn.width as int
            if cols >= 8 {
                mix_over_flat(to, &drawn.data[0] as anyptr, cols, drawn.height as int, stride * 4, cols, argb, under)
            } else {
                mix_coverage_rows(to, &drawn.data[0] as anyptr, cols, argb, keep_alpha, drawn.height as int, stride, cols)
            }
        } else if self.pending != null {
            self.pending.push_glyph(&self.canvas, GLYPH_FORMAT_FLAT, *area, &drawn.data[0] as anyptr, argb, under, clip)
        } else {
            self.canvas.glyph_flat(*area, &drawn.data[0] as anyptr, argb, under, clip)
        }
        if area.x1 > past { past = area.x1 }
    }
    return true
}

// GlyphCache::optical for the faces of `layout` with an optical-size axis, so that the cached
// line looks up the masks of its own coordinate. Most faces have none.
fn frame_text_note_opticals(ptr<frame_t> frame, ptr<font_system_t> system, text_pipeline_layout_t layout) {
    var axes = false
    var s = 0
    for s < system.slots.len() {
        if system.slots[s].has_loaded && system.slots[s].optical_axis >= 0 {
            axes = true
            break
        }
        s += 1
    }
    if !axes { return }
    var last = -1
    var i = 0
    for i < layout.line.glyphs.len() {
        var slot = layout.line.glyphs[i].slot
        if slot as int != last {
            last = slot as int
            frame.glyphs.optical(system, slot, layout.size)
        }
        i += 1
    }
}

pub fn frame_text_draw_system_layout(ptr<frame_t> frame, ptr<font_system_t> system, text_pipeline_layout_t layout, f32 x, f32 baseline, color_t color, rect_t clip, int supersample):f32 {
    if !frame.has_glyphs || layout.status != 1 { return x }
    frame.ink(color)
    frame_text_note_opticals(frame, system, layout)
    // Drawn with the fonts it was laid out with, which tell its emoji slots.
    var had = frame.fonts
    if had == null { frame.fonts = system }
    if frame.try_cached_line(layout.line, layout.size, x, baseline, color, clip) {
        frame.fonts = had
        return x + layout.line.width
    }
    // The layout was squeezed as it was laid out (text_system_squeeze).
    text_system_rasterize(frame, system, layout, x, supersample)
    var end = (*frame).draw_shaped_line(layout.line, layout.size, x, baseline, color, clip)
    frame.fonts = had
    return end
}
