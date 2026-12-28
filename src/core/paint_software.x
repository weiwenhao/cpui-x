mod core

import allocator as ac
import libc
import reflect.{vec_t}
import cpui.src.font.{TEXT_DIRECTION_LTR, font_system_t, font_t, text_direction_is_rtl, text_metrics_t}
import cpui.src.render

// Direct tree-walk software painter (aligned with CPUI crates/cpui/src/paint.rs
// and cpui-render/src/renderer.rs):
// - Loops over each dirty rectangle from renderer_software_t.begin_planned()
//   rather than unioning disjoint dirty rects into a single bounding box.
// - Walks ui.tree.nodes and ui.elements directly by pointer.
// - Culls nodes whose visual reach does not intersect the current dirty rect
//   before doing decoration geometry or text layout.
// - Dispatches all content kinds: Box, Rule, Text, Input, Check, Switch, Image,
//   Radio, Rich, Drawing (ui.canvas), and Custom (ui.custom_area + App::paint).

pub type paint_text_source_t = struct {
    bool has_system
    ptr<font_system_t> system
    int supersample
}

pub fn paint_text_source_none():paint_text_source_t {
    return paint_text_source_t{supersample: 4}
}

pub fn paint_text_source_system(ptr<font_system_t> system, int supersample):paint_text_source_t {
    return paint_text_source_t{has_system: true, system: system, supersample: supersample}
}

// ---------------------------------------------------------------------------
// Decorations
// ---------------------------------------------------------------------------

fn paint_sw_outline_direct(ptr<render.frame_t> f, ptr<render.rect_t> rect_p, ptr<render.corners_t> radius_p, render.color_t color, ptr<render.rect_t> clip_p, f32 width, f32 scale) {
    var rect = *rect_p
    var radius = *radius_p
    var clip = *clip_p
    var limit = paint_float_min(rect.w / (2.0 as f32), rect.h / (2.0 as f32))
    if width >= limit {
        (*f).fill(rect, radius, color, true, clip, false)
        return
    }
    var rad = paint_corners_clamp(radius, 0.0 as f32, limit)
    var x0 = rect.x
    var y0 = rect.y
    var x1 = rect.right()
    var y1 = rect.bottom()
    var tl = rad.top_left
    var tr = rad.top_right
    var br = rad.bottom_right
    var bl = rad.bottom_left
    var nudge = (0.25 as f32) / scale
    var left = libc.floorf((x0 + paint_float_max(tl, width)) * scale) / scale
    var right = libc.ceilf((x1 - paint_float_max(tr, width)) * scale) / scale
    var left_b = libc.floorf((x0 + paint_float_max(bl, width)) * scale) / scale
    var right_b = libc.ceilf((x1 - paint_float_max(br, width)) * scale) / scale
    var top = libc.floorf((y0 + paint_float_max(tl, width)) * scale) / scale
    var bottom = libc.ceilf((y1 - paint_float_max(bl, width)) * scale) / scale
    var top_r = libc.floorf((y0 + paint_float_max(tr, width)) * scale) / scale
    var bottom_r = libc.ceilf((y1 - paint_float_max(br, width)) * scale) / scale
    var zero = render.corners_all(0.0 as f32)
    (*f).fill(render.rect_new(left, y0, right - left, width), zero, color, true, clip, false)
    (*f).fill(render.rect_new(left_b, y1 - width, right_b - left_b, width), zero, color, true, clip, false)
    (*f).fill(render.rect_new(x0, top, width, bottom - top), zero, color, true, clip, false)
    (*f).fill(render.rect_new(x1 - width, top_r, width, bottom_r - top_r), zero, color, true, clip, false)
    var quarter = 1.5707963267948966 as f32
    var out = width + (1.0 as f32)
    var i = 0
    for i < 4 {
        var r = 0.0 as f32
        var cx = 0.0 as f32
        var cy = 0.0 as f32
        var from = 0.0 as f32
        var a = 0.0 as f32
        var b = 0.0 as f32
        var c = 0.0 as f32
        var d = 0.0 as f32
        if i == 0 {
            r = tl; cx = x0 + tl; cy = y0 + tl; from = -2.0 as f32 * quarter
            a = x0 - out; b = y0 - out; c = left; d = top
        } else if i == 1 {
            r = tr; cx = x1 - tr; cy = y0 + tr; from = -quarter
            a = right; b = y0 - out; c = x1 + out; d = top_r
        } else if i == 2 {
            r = br; cx = x1 - br; cy = y1 - br; from = 0.0 as f32
            a = right_b; b = bottom_r; c = x1 + out; d = y1 + out
        } else {
            r = bl; cx = x0 + bl; cy = y1 - bl; from = quarter
            a = x0 - out; b = bottom; c = left_b; d = y1 + out
        }
        var square = clip.intersect(render.rect_new(a + nudge, b + nudge, c - a - (2.0 as f32) * nudge, d - b - (2.0 as f32) * nudge))
        if r >= width {
            [render.stroke_t; 1] shapes = [render.stroke_arc(cx, cy, r - width / (2.0 as f32), from, from + quarter)]
            (*f).stroke(&shapes[0], 1, width, color, square)
        } else {
            var cr = render.corners_all(0.0 as f32)
            if i == 0 { cr.top_left = r }
            if i == 1 { cr.top_right = r }
            if i == 2 { cr.bottom_right = r }
            if i == 3 { cr.bottom_left = r }
            (*f).fill(rect, cr, color, true, square, false)
        }
        i += 1
    }
}

// paint.rs decorate_outer: the shadow and, unless it goes `inside`, the ring around the box `r`.
fn paint_sw_decorate_outer(ptr<render.frame_t> f, ptr<style_t> style, render.rect_t r, render.rect_t clip, bool inside) {
    var radius = style.radius
    var opaque = style.has_background && style.background.a >= (1.0 as f32)
    // 1. Shadow
    if style.has_shadow {
        var shadow = (*style).visible_shadow()
        if shadow.ok {
            var caster = box_shadow_caster(shadow.value, r)
            if caster[0] {
                var cr = box_shadow_caster_radii(shadow.value, r, radius)
                var cov = (*f).covered(r, radius)
                (*f).shadow(caster[1], cr, shadow.value.blur, 0.0 as f32, shadow.value.color, render.covered_some(cov))
            }
        }
    }
    // 2. Outside focus ring
    if style.has_ring && !inside {
        var w = style.ring_width
        var outer = render.rect_new(r.x - w, r.y - w, r.w + (2.0 as f32) * w, r.h + (2.0 as f32) * w)
        if opaque || radius.max() <= (0.0 as f32) {
            var cov2 = (*f).covered(r, radius)
            (*f).rect_except(outer, paint_corners_add(radius, w), style.ring_color, cov2)
        } else {
            var middle = r.inset(-w / (2.0 as f32), -w / (2.0 as f32))
            var st = render.stroke_style_new(w).cap(render.LINE_CAP_BUTT)
            (*f).stroke_rounded(middle, paint_corners_add(radius, w / (2.0 as f32)), st, style.ring_color, clip)
        }
    }
}

fn paint_sw_decorate_direct(ptr<render.frame_t> f, ptr<style_t> style, render.rect_t rect, f32 scale, ptr<render.rect_t> clip_p, bool inside) {
    if !style.has_background && !style.has_border && !style.has_gradient && !style.has_shadow && !style.has_ring {
        return
    }
    var clip = *clip_p
    var r = rect
    if style.has_background || style.has_border || style.has_gradient {
        r = paint_boxed(*style, rect, scale)
    }
    var radius = style.radius
    var opaque = style.has_background && style.background.a >= (1.0 as f32)
    paint_sw_decorate_outer(f, style, r, clip, inside)
    // 3. Background & solid border
    var bw = 0.0 as f32
    if style.has_border { bw = paint_line_width(style.border_width, scale) }
    var solid = style.has_border && style.border_style == BORDER_SOLID
    if solid {
        if style.has_background && opaque && (*f).opacity >= (1.0 as f32) && style.border_color.a >= (1.0 as f32) {
            // The border only where the background does not cover it, so what lies inside is written once.
            var inside_box = r.inset(bw, bw)
            var inside_radius = paint_corners_sub(radius, bw)
            (*f).rect_except(r, radius, style.border_color, (*f).covered(inside_box, inside_radius))
            (*f).fill(inside_box, inside_radius, style.background, true, clip, false)
        } else if style.has_background && opaque {
            (*f).fill(r, radius, style.border_color, true, clip, false)
            (*f).fill(r.inset(bw, bw), paint_corners_sub(radius, bw), style.background, true, clip, false)
        } else {
            if style.has_background {
                (*f).fill(r, radius, style.background, true, clip, false)
            }
            if radius.max() > (0.0 as f32) {
                paint_sw_outline_direct(f, &r, &radius, style.border_color, &clip, bw, scale)
            } else {
                var zero = render.corners_all(0.0 as f32)
                var cov3 = (*f).covered(r.inset(bw, bw), zero)
                (*f).rect_except(r, zero, style.border_color, cov3)
            }
        }
    } else if style.has_background {
        (*f).fill(r, radius, style.background, true, clip, false)
    }
    // 4. Gradient
    if style.has_gradient {
        var sw = 0.0 as f32
        if solid { sw = bw }
        var count = style.gradient.stop_count()
        [render.color_stop_t; 3] stops = [render.color_stop_t{}, render.color_stop_t{}, render.color_stop_t{}]
        var j = 0
        for j < count {
            if j < 3 { stops[j] = style.gradient.stop(j) }
            j += 1
        }
        (*f).fill_gradient(r.inset(sw, sw), paint_corners_sub(radius, sw), style.gradient.shape, &stops[0], count, clip)
    }
    // 5. Broken border (dashed / dotted)
    if style.has_border && !solid {
        var plan = paint_broken_border_plan(r, radius, bw, style.border_style as int)
        if plan.valid {
            var st2 = render.stroke_style_new(bw).cap(plan.cap)
            (*f).stroke_rounded(plan.middle, plan.radius, st2, style.border_color, clip)
        }
    }
}

fn paint_sw_ring_inner_direct(ptr<render.frame_t> f, ptr<style_t> style, render.rect_t rect, f32 scale, ptr<render.rect_t> clip_p) {
    if !style.has_ring { return }
    var clip = *clip_p
    var w = style.ring_width
    var r = rect
    if style.has_background || style.has_border || style.has_gradient {
        r = paint_boxed(*style, rect, scale)
    }
    var st = render.stroke_style_new(w).cap(render.LINE_CAP_BUTT)
    (*f).stroke_rounded(r.inset(w / (2.0 as f32), w / (2.0 as f32)), paint_corners_sub(style.radius, w / (2.0 as f32)), st, style.ring_color, clip)
}

// ---------------------------------------------------------------------------
// Direct content painters (by pointer to ui_core_content_t, zero op copies)
// ---------------------------------------------------------------------------

fn paint_sw_check_direct(ptr<render.frame_t> f, paint_ink_t ink, render.rect_t rect, render.rect_t clip, ptr<ui_core_content_t> el) {
    var checked = el.check_checked
    var mixed = el.check_mixed
    var hover = el.check_hover
    var r = ink.radius_sm
    (*f).rect_clipped(rect, render.corners_all(r), paint_choice_edge(ink, checked, hover), clip)
    var fill = paint_choice_fill(ink, checked, hover)
    (*f).rect_clipped(rect.inset(1.0 as f32, 1.0 as f32), render.corners_all(r - (1.0 as f32)), fill, clip)
    if checked > (0.0 as f32) {
        var x = rect.x
        var y = rect.y
        var w = rect.w
        var h = rect.h
        var ink_color = ink.accent_foreground
        if mixed < (1.0 as f32) {
            [render.stroke_t; 2] mark = [
                render.stroke_line(x + (0.27 as f32) * w, y + (0.52 as f32) * h, x + (0.44 as f32) * w, y + (0.69 as f32) * h),
                render.stroke_line(x + (0.44 as f32) * w, y + (0.69 as f32) * h, x + (0.74 as f32) * w, y + (0.33 as f32) * h),
            ]
            var a = checked * ((1.0 as f32) - mixed)
            (*f).stroke(&mark[0], 2, 1.8 as f32, ink_color.alpha(a), clip)
        }
        if mixed > (0.0 as f32) {
            [render.stroke_t; 1] dash = [
                render.stroke_line(x + (0.28 as f32) * w, y + (0.5 as f32) * h, x + (0.72 as f32) * w, y + (0.5 as f32) * h),
            ]
            var a2 = checked * mixed
            (*f).stroke(&dash[0], 1, 1.8 as f32, ink_color.alpha(a2), clip)
        }
    }
}

fn paint_sw_switch_direct(ptr<render.frame_t> f, paint_ink_t ink, render.rect_t rect, render.rect_t clip, ptr<ui_core_content_t> el) {
    var on = el.switch_on
    var hover = el.switch_hover
    var press = el.switch_press
    var thumb = el.thumb
    var track = paint_switch_track(ink, on, hover)
    (*f).rect_clipped(rect, render.corners_all(rect.h / (2.0 as f32)), track, clip)
    var knob = paint_switch_knob(rect, on, press)
    var rad = paint_switch_knob_radius(rect)
    // paint.rs switch: the knob casts a soft shadow, drawn within the clip.
    var outer = (*f).within_begin(clip)
    (*f).shadow(knob, render.corners_all(rad), 2.0 as f32, 1.0 as f32, render.color_hex(0 as u32).alpha(0.18 as f32), render.covered_none())
    (*f).limit = outer
    (*f).rect_clipped(knob, render.corners_all(rad), thumb, clip)
}

fn paint_sw_radio_direct(ptr<render.frame_t> f, ptr<theme_t> theme, render.rect_t rect, render.rect_t clip, ptr<ui_core_content_t> el) {
    if rect.w <= (0.0 as f32) || rect.h <= (0.0 as f32) { return }
    var on = el.radio_on
    if on < (0.0 as f32) { on = 0.0 as f32 }
    if on > (1.0 as f32) { on = 1.0 as f32 }
    var hover = el.radio_hover
    if hover < (0.0 as f32) { hover = 0.0 as f32 }
    if hover > (1.0 as f32) { hover = 1.0 as f32 }
    var radius = rect.h / (2.0 as f32)
    var off = theme.border_strong.mix(theme.muted_foreground, (0.5 as f32) * hover)
    var on_fill = theme.accent.mix(theme.accent_hover, hover)
    var edge = off.mix(on_fill, on)
    (*f).rect_clipped(rect, render.corners_all(radius), edge, clip)
    var fill = theme.surface.mix(on_fill, on)
    (*f).rect_clipped(rect.inset(1.0 as f32, 1.0 as f32), render.corners_all(radius - (1.0 as f32)), fill, clip)
    if on > (0.0 as f32) {
        var d = rect.h * (0.38 as f32) * on
        var dot = render.rect_t{x: rect.x + (rect.w - d) / (2.0 as f32), y: rect.y + (rect.h - d) / (2.0 as f32), w: d, h: d}
        (*f).rect_clipped(dot, render.corners_all(d / (2.0 as f32)), theme.accent_foreground, clip)
    }
}

fn paint_sw_image_direct(ptr<ui_core_t> ui, ptr<render.frame_t> f, render.rect_t rect, render.rect_t clip, ptr<ui_core_image_content_t> el) {
    // Drawn smaller, the copy averaged to the size.
    var bitmap = &el.bitmap
    var copy = ui.image_cache.get(bitmap, rect, f.scale)
    if copy >= 0 { bitmap = &ui.image_cache.copies[copy].copy }
    if bitmap.width == 0 || bitmap.height == 0 { return }
    var need = (bitmap.width as int) * (bitmap.height as int) * 4
    if bitmap.rgba.len() < need || bitmap.rgba.len() == 0 { return }
    if rect.w <= (0.0 as f32) || rect.h <= (0.0 as f32) { return }
    (*f).pixels_kept(rect, bitmap.width as int, bitmap.height as int, &bitmap.rgba[0] as anyptr, bitmap.rgba.len(), clip)
}

// paint.rs Content::Text: the selected bytes of one line, lo..hi of it, and the line's band.
type paint_sw_label_sel_t = struct {
    int lo
    int hi
    f32 top
    f32 line
    render.color_t color
}

// The selected part of the line `a..b` of `el` (in Context::strings), for a band from `top`; lo
// is not below hi when none of it is.
fn paint_sw_label_sel(ptr<ui_core_t> ui, ptr<ui_core_content_t> el, ui_core_range_t line, f32 top, f32 line_h):paint_sw_label_sel_t {
    var lo = el.text.start + el.selection.start
    var hi = el.text.start + el.selection.end
    if line.start > lo { lo = line.start }
    if line.end < hi { hi = line.end }
    if lo >= hi { return paint_sw_label_sel_t{} }
    return paint_sw_label_sel_t{lo: (lo - line.start) as int, hi: (hi - line.start) as int, top: top, line: line_h, color: ui.theme.selection}
}

// A row of a paragraph, drawn in the order the rest of the paragraph gives its letters
// (paint.rs `row`): the paragraph and the row's bytes in it; `a` below 0 for none.
type paint_sw_row_t = struct {
    string para
    int a
    int b
}

// paint.rs: the row as part of its paragraph, when it lies in one and that is short enough.
fn paint_sw_row_of(ptr<ui_core_t> ui, ptr<text_wrap_paragraphs_t> paragraphs, ptr<ui_core_content_t> el, ui_core_range_t line, ptr<vec_t> header):paint_sw_row_t {
    var (ps, pe) = paragraphs.range((line.start - el.text.start) as int)
    var pa = el.text.start as int + ps
    var pb = el.text.start as int + pe
    var a = line.start as int
    var b = line.end as int
    if pa > a || b > pb || pe - ps > TEXT_WRAP_PARAGRAPH_LIMIT { return paint_sw_row_t{a: -1} }
    var para = (*ui).text_view(header, ui_core_range_t{start: pa as u32, end: pb as u32})
    return paint_sw_row_t{para: para, a: a - pa, b: b - pa}
}

fn paint_sw_text_line(ptr<render.frame_t> f, ptr<ui_core_content_t> el, ptr<paint_text_source_t> src, bool use_system, ptr<render.rect_t> inner_p, ptr<render.rect_t> clip_p, string text, int dir, f32 baseline, bool ends, ptr<paint_sw_label_sel_t> sel, ptr<paint_sw_row_t> row) {
    var inner = *inner_p
    var clip = *clip_p
    var rtl = text_direction_is_rtl(dir)
    var layout = render.text_pipeline_layout_t{}
    var line_w = 0.0 as f32
    if use_system {
        // Frame::text_row: Glyphs::line_row where the paragraph orders the row, else text_line.
        var in_row = false
        if row.a >= 0 {
            var (ok, shaped) = render.text_system_layout_row(src.system, el.font, row.para, row.a, row.b, dir)
            if ok {
                layout = shaped
                in_row = true
            }
        }
        if !in_row { layout = render.text_system_layout_font(src.system, el.font, text, dir) }
        if layout.status == 1 { line_w = layout.width }
    }
    var ell = ''
    var ell_w = 0.0 as f32
    var ell_layout = render.text_pipeline_layout_t{}
    if ends {
        ell = ui_core_ellipsis()
        if use_system {
            ell_layout = render.text_system_layout_font(src.system, el.font, ell, TEXT_DIRECTION_LTR)
            if ell_layout.status == 1 { ell_w = ell_layout.width }
        }
    }
    var free = inner.w - (line_w + ell_w)
    var left = wrap_align_offset(el.align, free, rtl)
    var text_x = inner.x + left
    if ends && rtl {
        if use_system {
            render.frame_text_draw_system_layout(f, src.system, ell_layout, inner.x + left, baseline, el.color, clip, src.supersample)
        } else {
            (*f).text(el.font, inner.x + left, baseline, ell, el.color, clip)
        }
        text_x = inner.x + left + ell_w
    }
    // The selection's background, under the text.
    if sel.lo < sel.hi {
        paint_sw_input_bands(f, &layout, text, sel.lo, sel.hi, text_x, sel.top, sel.line, false, sel.color, clip)
    }
    if use_system {
        render.frame_text_draw_system_layout(f, src.system, layout, text_x, baseline, el.color, clip, src.supersample)
    } else {
        (*f).text(el.font, text_x, baseline, text, el.color, clip)
    }
    if ends && !rtl {
        var ex = text_x + line_w
        if use_system {
            render.frame_text_draw_system_layout(f, src.system, ell_layout, ex, baseline, el.color, clip, src.supersample)
        } else {
            (*f).text(el.font, ex, baseline, ell, el.color, clip)
        }
    }
}

fn paint_sw_text_direct(ptr<ui_core_t> ui, ptr<render.frame_t> f, ptr<node_t> node, render.rect_t inner, ptr<render.rect_t> clip_p, ptr<ui_core_content_t> el, ptr<paint_text_source_t> src) {
    var node_baseline = node.baseline
    var use_system = false
    if src.has_system {
        var sys = src.system
        var sid = sys.primary_slot(el.font.kind, el.font.custom_index)
        if sys.ok && sid >= 0 && sid < sys.slots.len() {
            if sys.slots[sid].has_loaded && sys.slots[sid].sfnt.ok { use_system = true }
        }
    }
    var whole_header = vec_t{}
    var whole = (*ui).text_view(&whole_header, el.text)
    var paragraphs = text_wrap_paragraphs_new(whole)
    var lstart = el.text_lines_start as int
    var lend = el.text_lines_end as int
    var lcount = lend - lstart
    // node.baseline is baseline_in of the text's metrics and line box; paint.rs puts a baseline on
    // a physical pixel (baseline_of), so that an offset glyph such as a mark rounds as Rust's does.
    var into = el.font.size
    if node_baseline >= (0.0 as f32) { into = node_baseline }
    var scale = (*f).scale
    if lcount <= 1 {
        var range = el.text
        if lcount == 1 && lstart >= 0 && lstart < (*ui).text_lines.len() {
            range = (*ui).text_lines[lstart]
        }
        var line_h = el.text_line_box.line
        var top = inner.y + (inner.h - line_h) / (2.0 as f32)
        var baseline = paint_round_half_up((top + into) * scale) / scale
        var dir = paragraphs.dir((range.start - el.text.start) as int)
        var sel = paint_sw_label_sel(ui, el, range, inner.y + (inner.h - line_h) / (2.0 as f32), line_h)
        var para_header = vec_t{}
        var row = paint_sw_row_of(ui, &paragraphs, el, range, &para_header)
        if range.start == el.text.start && range.end == el.text.end {
            paint_sw_text_line(f, el, src, use_system, &inner, clip_p, whole, dir, baseline, el.text_ellipsis, &sel, &row)
        } else {
            var line_header = vec_t{}
            var ls = (*ui).text_view(&line_header, range)
            paint_sw_text_line(f, el, src, use_system, &inner, clip_p, ls, dir, baseline, el.text_ellipsis, &sel, &row)
        }
    } else {
        var advance = el.text_line_box.advance
        if advance <= (0.0 as f32) { advance = el.font.size * (1.5 as f32) }
        var line = el.text_line_box.line
        if line <= (0.0 as f32) { line = advance }
        var clip = *clip_p
        // paint.rs: a line outside what is redrawn goes without shaping.
        var pad = 2.0 as f32
        if (*f).scale > (0.0 as f32) {
            var wide = (2.0 as f32) * (*ui).layout_scale / (*f).scale
            if wide > pad { pad = wide }
        }
        // The first line's baseline on a physical pixel, each next one an advance below it.
        var baseline = paint_round_half_up((inner.y + into) * scale) / scale
        var li = 0
        for li < lcount {
            var idx = lstart + li
            var row = render.rect_new(clip.x, inner.y + (li as f32) * advance, clip.w, line).inset(-pad, -pad)
            if idx >= 0 && idx < (*ui).text_lines.len() && !(*f).clip(row).is_empty() {
                var range2 = (*ui).text_lines[idx]
                var line_header2 = vec_t{}
                var ls2 = (*ui).text_view(&line_header2, range2)
                var dir2 = paragraphs.dir((range2.start - el.text.start) as int)
                var ends = el.text_ellipsis && (li + 1 == lcount)
                var sel2 = paint_sw_label_sel(ui, el, range2, inner.y + (li as f32) * advance, el.text_line_box.line)
                var para_header2 = vec_t{}
                var row2 = paint_sw_row_of(ui, &paragraphs, el, range2, &para_header2)
                paint_sw_text_line(f, el, src, use_system, &inner, clip_p, ls2, dir2, baseline, ends, &sel2, &row2)
            }
            baseline += advance
            li += 1
        }
    }
}

fn paint_sw_rich_text(ptr<render.frame_t> f, font_t font, f32 x, f32 baseline, string text, render.color_t color, render.rect_t clip, anyptr ctx) {
    var src = ctx as ptr<paint_text_source_t>
    if (*src).has_system {
        // Frame::text in the whole FontStyle: weight, slant and letter spacing.
        var layout = render.text_system_layout_font((*src).system, font, text, -1)
        render.frame_text_draw_system_layout(f, (*src).system, layout, x, baseline, color, clip, (*src).supersample)
    } else {
        (*f).text(font, x, baseline, text, color, clip)
    }
}

// The shaped line `s` of an input, in its direction.
fn paint_sw_input_layout(ptr<paint_text_source_t> source, font_t font, string s, int dir):render.text_pipeline_layout_t {
    if source.has_system {
        return render.text_system_layout_font(source.system, font, s, dir)
    }
    return render.text_pipeline_layout_t{}
}

// paint.rs spans: the x spans of bytes [lo, hi) of line `s`, at most SPANS (16), each drawn as a
// band `h` tall at `top`; an underline is a rule on physical pixels.
fn paint_sw_input_bands(ptr<render.frame_t> frame, ptr<render.text_pipeline_layout_t> layout, string s, int lo, int hi, f32 x0, f32 top, f32 h, bool rule, render.color_t color, render.rect_t area) {
    if layout.status != 1 { return }
    var spans = layout.line.spans(s, lo, hi)
    var n = spans.len()
    if n > 16 { n = 16 }
    var i = 0
    for i < n {
        var band = render.rect_new(x0 + spans[i].x0, top, spans[i].x1 - spans[i].x0, h)
        if rule { band = paint_rule(band, frame.scale) }
        frame.rect_clipped(band, render.corners_all(0.0 as f32), color, area)
        i += 1
    }
    spans.deinit()
}

// What every line of an input is drawn with; the loop over lines in paint_sw_input_direct keeps
// only its own counters, and a line in view is drawn by paint_sw_input_line.
type paint_sw_input_t = struct {
    ptr<ui_core_t> ui
    ptr<render.frame_t> frame
    ptr<paint_text_source_t> source
    ptr<ui_text_input_content_t> c
    ptr<ui_text_inputs_t> st
    ptr<text_wrap_paragraphs_t> paragraphs
    render.rect_t inner
    render.rect_t area
    font_t font
    text_metrics_t m
    f32 line
    render.color_t color
    ui_core_range_t t
    u32 sel_start
    u32 sel_end
}

// paint.rs Content::Input: each line in view with its highlights, the selection (past the line
// end when it takes the newline), its text and the composition's underlines; then the caret.
fn paint_sw_input_direct(ptr<ui_core_t> ui, ptr<render.frame_t> frame, render.rect_t inner, render.rect_t node_clip, ptr<ui_core_content_t> el, ptr<paint_text_source_t> source) {
    var c = ui.input_of(el)
    var area = node_clip.intersect(inner)
    var font = el.font
    var m = text_metrics_t{}
    if source.has_system {
        m = source.system.metrics_loaded_ref(font.kind, font.custom_index, font.size)
    }
    var line = libc.ceilf(m.ascent + m.descent)
    var color = ui.theme.foreground
    if c.placeholder { color = ui.theme.muted_foreground }
    var t = c.text
    var value_header = vec_t{}
    var value = (*ui).text_view(&value_header, t)
    var paragraphs = text_wrap_paragraphs_new(value)
    var p = paint_sw_input_t{
        ui: ui,
        frame: frame,
        source: source,
        c: c,
        st: &ui.ctx.text_inputs,
        paragraphs: &paragraphs,
        inner: inner,
        area: area,
        font: font,
        m: m,
        line: line,
        color: color,
        t: t,
        sel_start: t.start + c.selection.start,
        sel_end: t.start + c.selection.end,
    }
    var bottom = area.y + area.h
    var first = c.lines.start as int
    var last = c.lines.end as int
    var advance = c.advance
    var y0 = inner.y
    // The number of the first line there is.
    var row = c.first_row as int
    var scroll = c.scroll_y
    var area_y = area.y
    // No glyph reaches over eight ems (frame_t.try_cached_line): lines further from what is redrawn are left out.
    var limit = frame.limit_rect()
    var reach = font.size * (8.0 as f32)
    if limit.y - reach > area_y { area_y = limit.y - reach }
    if limit.y + limit.h + reach < bottom { bottom = limit.y + limit.h + reach }
    var li = first
    if advance > (0.0 as f32) && last - first > 1 {
        // The lines above go without a look: one before the first in view, for rounding.
        var skipped = ((area_y - line - y0 + scroll) / advance) as int - 1 - row
        if skipped > last - first { skipped = last - first }
        if skipped > 0 { li += skipped }
    }
    for li < last {
        var top = y0 + ((row + li - first) as f32) * advance - scroll
        if top > bottom { break }
        if top + line >= area_y { paint_sw_input_line(&p, li, top) }
        li += 1
    }
    if c.caret {
        var y = inner.y + c.caret_y
        var bar = render.rect_new(inner.x + c.caret_x, y + (line - m.ascent - m.descent) / (2.0 as f32), 1.5 as f32, line)
        frame.rect_clipped(paint_rule(bar, frame.scale), render.corners_all(0.0 as f32), ui.theme.accent, area)
    }
}

// Line `li` of an input, its top at `top`.
fn paint_sw_input_line(ptr<paint_sw_input_t> p, int li, f32 top) {
    var ui = p.ui
    var frame = p.frame
    var source = p.source
    var c = p.c
    var st = p.st
    var inner = p.inner
    var area = p.area
    var line = p.line
    var t = p.t
    var sel_start = p.sel_start
    var sel_end = p.sel_end
    var a = st.lines[li].start
    var b = st.lines[li].end
    var baseline = paint_baseline_of(top, p.m, line, frame.scale)
    var line_header = vec_t{}
    var s = (*ui).text_view(&line_header, st.lines[li])
    var dir = p.paragraphs.dir((a - t.start) as int)
    var rtl = text_direction_is_rtl(dir)
    var layout = paint_sw_input_layout(source, p.font, s, dir)
    // A line starts where its direction puts it: flush left running left to right, and
    // inset from the left when right to left, as plain text is.
    var left = 0.0 as f32
    if rtl {
        var used = 0.0 as f32
        if layout.status == 1 { used = layout.width }
        var free = inner.w - used
        if free < (0.0 as f32) { free = 0.0 as f32 }
        left = wrap_align_offset(ALIGN_START, free, true)
    }
    var x0 = inner.x + left - c.scroll_x
    var hi = c.highlights.start as int
    for hi < c.highlights.end as int {
        var mark = st.highlights[hi]
        var lo = t.start + mark.start
        if lo < a { lo = a }
        var up = t.start + mark.end
        if up > b { up = b }
        if lo < up { paint_sw_input_bands(frame, &layout, s, (lo - a) as int, (up - a) as int, x0, top, line, false, mark.color, area) }
        hi += 1
    }
    // A selection crossing the line end extends, to include the newline.
    var lo = sel_start
    if lo < a { lo = a }
    var up = sel_end
    if up > b { up = b }
    if c.focused && sel_start < sel_end && (lo < up || (sel_start <= b && sel_end > b)) {
        var r0 = lo
        if r0 > b { r0 = b }
        var r1 = up
        if r1 < lo { r1 = lo }
        paint_sw_input_bands(frame, &layout, s, (r0 - a) as int, (r1 - a) as int, x0, top, line, false, ui.theme.selection, area)
        if sel_end > b {
            var tail = c.size * (0.3 as f32)
            var end = x0
            if layout.status == 1 { end = x0 + layout.line.caret_x(s, s.len()) }
            // The newline follows the line's last character: to its right running left to
            // right, and to its left running right to left, inside the text area.
            var x = end
            if rtl {
                x = end - tail
                if x < inner.x { x = inner.x }
            }
            frame.rect_clipped(render.rect_new(x, top, tail, line), render.corners_all(0.0 as f32), ui.theme.selection, area)
        }
    }
    if source.has_system {
        render.frame_text_draw_system_layout(frame, source.system, layout, x0, baseline, p.color, area, source.supersample)
    } else {
        paint_sw_rich_text(frame, p.font, x0, baseline, s, p.color, area, source as anyptr)
    }
    // A composition is underlined, the segment being converted more heavily.
    var part = 0
    for part < 2 {
        var range = c.preedit
        var thickness = 1.0 as f32
        if part == 1 {
            range = c.converting
            thickness = 2.0 as f32
        }
        var plo = t.start + range.start
        if plo < a { plo = a }
        var pup = t.start + range.end
        if pup > b { pup = b }
        if plo < pup { paint_sw_input_bands(frame, &layout, s, (plo - a) as int, (pup - a) as int, x0, baseline + (2.0 as f32), thickness, true, ui.theme.foreground, area) }
        part += 1
    }
}

// The pixels of a row of columns, kept between frames.
type paint_columns_t = struct {
    bool ready
    vec<u32> row
}

paint_columns_t g_paint_columns = paint_columns_t{}

// Fewer columns than this are drawn one by one, and so wide a row at most is made of them, in physical pixels.
const PAINT_COLUMNS_FEWEST = 8
const PAINT_COLUMNS_WIDEST = 4096

// Opaque rectangles side by side, equally high and of one color each, as gradients are drawn with: from command `from`
// on, how many of them were drawn as one, 0 for none. Rust fills them one after the other, a few pixels a row.
fn paint_sw_columns(ptr<ui_core_t> ui, ptr<render.frame_t> f, int from, int end, f32 ox, f32 oy, render.rect_t clip):int {
    if from + PAINT_COLUMNS_FEWEST > end { return 0 }
    var first = &ui.draw_cmds[from]
    var next = &ui.draw_cmds[from + 1]
    if next.kind != UI_DRAW_RECT || next.rect.y != first.rect.y || next.rect.h != first.rect.h || next.rect.x <= first.rect.x { return 0 }
    var all = render.irect_t{}
    if !g_paint_columns.ready {
        g_paint_columns.row = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
        g_paint_columns.ready = true
    }
    var row = &g_paint_columns.row
    frame_vec_clear(row)
    var n = 0
    for from + n < end {
        var cmd = &ui.draw_cmds[from + n]
        if cmd.kind != UI_DRAW_RECT || cmd.rect.y != first.rect.y || cmd.rect.h != first.rect.h { break }
        var argb = (*f).faded(cmd.color).argb()
        if (argb >> 24) != 255 || cmd.rect.w <= 0.0 as f32 || cmd.rect.h <= 0.0 as f32 { break }
        var area = (*f).area(render.rect_new(ox + cmd.rect.x, oy + cmd.rect.y, cmd.rect.w, cmd.rect.h))
        if n == 0 { all = render.irect_t{x0: area.x0, y0: area.y0, x1: area.x0, y1: area.y1} }
        // Without a gap to the ones before.
        if area.x0 < all.x0 || area.x0 > all.x1 || (area.x1 - all.x0) as int > PAINT_COLUMNS_WIDEST { break }
        var x = area.x0
        for x < area.x1 {
            var at = (x - all.x0) as int
            if at < row.len() { (*row)[at] = argb } else { row.push(argb) }
            x += 1
        }
        if area.x1 > all.x1 { all.x1 = area.x1 }
        n += 1
    }
    if n < PAINT_COLUMNS_FEWEST || row.len() == 0 { return 0 }
    if !(*f).spread(all, &(*row)[0], clip) { return 0 }
    return n
}

fn paint_sw_drawing_direct(ptr<ui_core_t> ui, ptr<render.frame_t> f, render.rect_t inner, render.rect_t node_clip, ptr<ui_core_content_t> el, ptr<paint_text_source_t> src) {
    var clip = node_clip.intersect(inner)
    if clip.w <= (0.0 as f32) || clip.h <= (0.0 as f32) { return }
    var ox = inner.x
    var oy = inner.y
    var ci = el.draw_start as int
    var end = el.draw_end as int
    if end > ui.draw_cmds.len() { end = ui.draw_cmds.len() }
    for ci < end {
        var cmd = &ui.draw_cmds[ci]
        if cmd.kind == UI_DRAW_RECT {
            var together = paint_sw_columns(ui, f, ci, end, ox, oy, clip)
            if together > 0 {
                ci += together
                continue
            }
            var r = render.rect_new(ox + cmd.rect.x, oy + cmd.rect.y, cmd.rect.w, cmd.rect.h)
            (*f).rect_clipped(r, render.corners_all(0.0 as f32), cmd.color, clip)
        } else if cmd.kind == UI_DRAW_ROUNDED {
            var r2 = render.rect_new(ox + cmd.rect.x, oy + cmd.rect.y, cmd.rect.w, cmd.rect.h)
            (*f).rect_clipped(r2, cmd.radius, cmd.color, clip)
        } else if cmd.kind == UI_DRAW_LINE {
            [render.stroke_t; 1] shapes = [render.stroke_line(ox + cmd.x0, oy + cmd.y0, ox + cmd.x1, oy + cmd.y1)]
            (*f).stroke(&shapes[0], 1, cmd.stroke_width, cmd.color, clip)
        } else if cmd.kind == UI_DRAW_CIRCLE {
            [render.stroke_t; 1] cshapes = [render.stroke_circle(ox + cmd.x0, oy + cmd.y0, cmd.x1)]
            (*f).stroke(&cshapes[0], 1, cmd.stroke_width, cmd.color, clip)
        } else if cmd.kind == UI_DRAW_TEXT {
            // paint.rs: the baseline from the font's metrics, snapped to physical pixels.
            var m = text_metrics_t{}
            if src.has_system {
                m = src.system.metrics_loaded_ref(cmd.font.kind, cmd.font.custom_index, cmd.font.size)
            }
            var text = (*ui).text_slice(cmd.text)
            var baseline = paint_baseline_of(cmd.y0 + oy, m, m.ascent + m.descent, f.scale)
            paint_sw_rich_text(f, cmd.font, cmd.x0 + ox, baseline, text, cmd.color, clip, src as anyptr)
            text.deinit()
        } else if cmd.kind == UI_DRAW_PATH {
            ui.draw_paths.draw(cmd.path, f, ox, oy, clip)
        } else if cmd.kind == UI_DRAW_ICON {
            ui_icon_paint(f, cmd, ox, oy, clip)
        } else if cmd.kind == UI_DRAW_DISSOLVE {
            var faded = render.rect_new(ox + cmd.rect.x, oy + cmd.rect.y, cmd.rect.w, cmd.rect.h)
            (*f).dissolve(faded, cmd.x0, cmd.x1, clip)
        }
        ci += 1
    }
}

// ---------------------------------------------------------------------------
// Direct tree-walk painter (replaces paint_ops_cache flattening)
// ---------------------------------------------------------------------------

// The 600-byte text source is passed by pointer: it is the same for every rect of a frame.
// paint_ui_software_direct's state for one frame rect: what paint.rs paint_range, in_place and
// paint_node read from Context, and the walk over the nodes of the layer being painted.
type paint_sw_t = struct {
    ptr<ui_core_t> ui
    ptr<render.frame_t> f
    ptr<paint_text_source_t> src
    bool use_based
    ptr<app_runner_app_t> app
    ptr<vec<render.rect_t>> clips
    ptr<vec<u32>> layers
    ptr<vec<f32>> opac
    render.rect_t window
    int max_layer
    bool has_ink
    paint_ink_t ink
    bool scoped_paint
    theme_t app_theme
    int based_len
    bool has_transforms
    paint_scan_t scan
    // The ways of paint_spans.x to pass over what the frame's rectangle does not reach.
    bool by_ink
    bool by_span
    paint_window_t around
    f32 inv_scale
}

// What paint_sw_enter changes and paint_sw_leave puts back.
type paint_sw_place_t = struct {
    render.irect_t limit
    f32 opacity
    bool transformed
    paint_transform_saved_t outer
    // Frame::shifted: the frame's shift before.
    bool shifted
    i32 shift_x
    i32 shift_y
}

// `declared`: the damage of this very tree was declared for the frame (context_damage_state_t.declare_frame).
fn paint_ui_software_direct(ptr<ui_core_t> ui, ptr<render.frame_t> f, ptr<paint_text_source_t> src, bool use_based, ptr<app_runner_app_t> app, bool declared) {
    if (*f).limit.is_empty() { return }
    var n = (*ui).tree.nodes.len()
    if n <= 0 || n != (*ui).elements.len() { return }
    var published = (*ui).layout_published && (*ui).layout_clips.len() == n && (*ui).ctx.layers.len() == n && (*ui).ctx.opacities.len() == n
    var clips = (*ui).layout_clips
    var layers = (*ui).ctx.layers
    var opac = (*ui).ctx.opacities
    if !published {
        clips = (*ui).node_clips()
        layers = (*ui).node_layers()
        opac = vec<f32>.alloc(&ac.heap, 1.0 as f32, 0)
        (*ui).compute_opacities(&opac)
    }
    var p = paint_sw_t{
        ui: ui,
        f: f,
        src: src,
        use_based: use_based,
        app: app,
        clips: &clips,
        layers: &layers,
        opac: &opac,
        window: (*ui).tree.nodes[0].rect,
        max_layer: paint_top_layer(&layers[0] as anyptr, n) as int,
        // Context::ink(i): a node built under Ui::with_theme paints with its scope's theme.
        scoped_paint: (*ui).node_scopes.len() == n,
        app_theme: (*ui).theme,
        based_len: (*ui).ctx.damage.based.len(),
        // Under Container::scale / translate each node's reach is mapped to the window.
        has_transforms: (*ui).tree.transforms.len() == n,
    }
    // paint_range's walk: paint_scan_next passes over the nodes of other layers, the transparent ones and the ones
    // that paint nothing within their clip, a node being seen where it paints, its shadow and ring included.
    var scale_reach = (*ui).layout_scale
    if scale_reach <= 0.0 as f32 { scale_reach = 1.0 as f32 }
    p.scan = paint_scan_t{
        nodes: &(*ui).tree.nodes[0] as anyptr,
        elements: &(*ui).elements[0] as anyptr,
        clips: &clips[0] as anyptr,
        layers: &layers[0] as anyptr,
        opacities: &opac[0] as anyptr,
        count: n,
        drawn_len: (*ui).tree.drawn.len(),
        scale: scale_reach,
    }
    if p.scan.drawn_len > 0 { p.scan.drawn = &(*ui).tree.drawn[0] as anyptr }
    if p.max_layer == 0 { p.scan.skip_subtree = 1 }
    if declared && !p.has_transforms {
        p.by_ink = !(*ui).ctx.damage.behind && (*ui).ctx.damage.paints.len() == n
        p.by_span = !p.by_ink && p.max_layer == 0 && (*ui).tree_reused && (*ui).ready_spans()
        // Inks are where they show, spans where that was before the rounding to whole pixels.
        var room = 0.01 as f32
        if p.by_span { room = 4.0 as f32 }
        p.around = paint_window_of(f, room)
        p.inv_scale = 1.0 as f32 / (*ui).layout_scale
    }
    var ly = 0
    for ly <= p.max_layer {
        p.scan.layer = ly as u32
        paint_sw_range(&p, 0, n)
        ly += 1
    }
    if !published {
        layers.deinit()
        clips.deinit()
        opac.deinit()
    }
}

// paint.rs paint_range: paints the nodes from `start` to `end` on the layer of the walk; a clipping
// container with rounded corners paints its subtree within them.
fn paint_sw_range(ptr<paint_sw_t> p, int start, int end) {
    var ui = p.ui
    var f = p.f
    var scan = &p.scan
    var count = scan.count
    scan.count = end
    var i = start
    for i < end {
        // An ink has 2 to spare on every side: a wider one is not of an empty box, nor of one clipped away.
        var known = false
        if p.by_ink {
            i = paint_next_ink(&(*ui).ctx.damage.paints[0] as anyptr, i, end, &p.around)
            if i >= end { break }
            var ink = &(*ui).ctx.damage.paints[i].ink
            known = ink.w > 4.0 as f32 && ink.h > 4.0 as f32
            if known && ((*p.layers)[i] != scan.layer || (*p.opac)[i] <= 0.0 as f32) {
                i += 1
                continue
            }
        } else if p.by_span {
            i = ui.next_span(i, &p.around, p.inv_scale)
            if i >= end { break }
        }
        if !known {
            if p.has_transforms {
                i = paint_scan_next_transformed(ui, scan, p.layers, p.opac, i)
            } else {
                i = paint_scan_next(scan as anyptr, i)
            }
            if i >= end { break }
        }
        var node = &(*ui).tree.nodes[i]
        var clip = (*p.clips)[i]
        var seen = scan.seen
        if !known && scan.slow != 0 {
            seen = context_damage_reach_slow(ui, i, 0.0 as f32, clip)
            if seen.w <= (0.0 as f32) || seen.h <= (0.0 as f32) {
                if p.max_layer == 0 && node.style.clip { i = node.end as int } else { i += 1 }
                continue
            }
        }
        if (*f).clip(clip).is_empty() {
            if p.max_layer == 0 && node.style.clip { i = node.end as int } else { i += 1 }
            continue
        }
        var has_inner = i + 1 < node.end as int || (*ui).elements[i].kind != UI_CORE_CONTENT_BOX
        if has_inner && node.style.clip && node.style.radius.max() > (0.0 as f32) {
            // Its children are drawn inside its corners, so they are not visited on their own.
            paint_sw_rounded_clip(p, i)
            i = node.end as int
            continue
        }
        // paint.rs paint_range: a partial redraw skips what it cannot reach (frame.damaged).
        if !known && (*f).clip(seen.inset(-2.0 as f32, -2.0 as f32)).is_empty() {
            i += 1
            continue
        }
        var rect = node.rect
        var place = paint_sw_enter(p, i, &rect, &clip)
        paint_sw_node(p, i, rect, clip, true)
        paint_sw_leave(p, place)
        i += 1
    }
    scan.count = count
}

// paint.rs in_place: node `i` draws at its opacity within its clip; under a transform in its local
// space, `rect` and `clip` becoming the local ones.
fn paint_sw_enter(ptr<paint_sw_t> p, int i, ptr<render.rect_t> rect, ptr<render.rect_t> clip):paint_sw_place_t {
    var f = p.f
    var saved = paint_sw_place_t{limit: (*f).limit, opacity: (*f).opacity}
    (*f).limit = (*f).clip(*clip)
    (*f).opacity = (*p.opac)[i]
    if p.has_transforms && !(*p.ui).tree.transforms[i].is_identity() {
        saved.transformed = true
        saved.outer = paint_transform_enter(p.ui, f, i, rect, clip)
        (*f).limit = (*f).clip(*clip)
        return saved
    }
    // paint.rs in_place: a node its scroll areas move is painted where it would be unscrolled, the
    // frame moved by the whole physical pixels of the scroll, so it covers the same pixels, moved.
    var ui = p.ui
    if i >= (*ui).tree.drawn.len() { return saved }
    var d = (*ui).tree.drawn[i]
    if d.shift_x == 0 && d.shift_y == 0 { return saved }
    var px = (*ui).layout_clips_px[i]
    saved.shifted = true
    saved.shift_x = (*f).shift_x
    saved.shift_y = (*f).shift_y
    // Frame::shifted: limited to the node's clip in physical pixels.
    (*f).limit = saved.limit.intersect(px)
    // A custom area draws where the app knows it is, so its pixels are not copied.
    if (*ui).elements[i].kind == UI_CORE_CONTENT_CUSTOM { return saved }
    var s = (*f).scale
    (*f).shift_x = saved.shift_x + d.shift_x
    (*f).shift_y = saved.shift_y + d.shift_y
    *rect = render.rect_new(d.x, d.y, (*rect).w, (*rect).h)
    *clip = render.rect_new(((px.x0 - d.shift_x) as f32) / s, ((px.y0 - d.shift_y) as f32) / s, ((px.x1 - px.x0) as f32) / s, ((px.y1 - px.y0) as f32) / s)
    return saved
}

fn paint_sw_leave(ptr<paint_sw_t> p, paint_sw_place_t saved) {
    if saved.transformed { paint_transform_leave(p.f, saved.outer) }
    if saved.shifted {
        p.f.shift_x = saved.shift_x
        p.f.shift_y = saved.shift_y
    }
    p.f.limit = saved.limit
    p.f.opacity = saved.opacity
}

// paint.rs ring_inside: whether node `i` draws its ring inside.
fn paint_sw_ring_inside(ptr<paint_sw_t> p, int i):bool {
    var ui = p.ui
    var node = &(*ui).tree.nodes[i]
    if !node.style.has_ring { return false }
    var has_parent = node.parent != layout_none()
    var parent_clip = p.window
    if has_parent { parent_clip = (*p.clips)[node.parent as int] }
    if p.has_transforms && !(*ui).tree.transforms[i].is_identity() {
        return paint_transform_ring_inside(ui, i, p.window, has_parent, parent_clip)
    }
    return paint_ring_inside(node.style, node.rect, p.window, has_parent, parent_clip, node.has_float)
}

// paint.rs paint_node: paints node `i` in `rect` within `clip`, with its background, border and
// shadow when `decorated`.
fn paint_sw_node(ptr<paint_sw_t> p, int i, render.rect_t rect, render.rect_t clip, bool decorated_in) {
    var ui = p.ui
    var f = p.f
    var node = &(*ui).tree.nodes[i]
    var el = &(*ui).elements[i]
    var kind = el.kind
    var node_scale = (*f).scale
    var decorated = decorated_in
    if p.use_based && i < p.based_len {
        if (*ui).ctx.damage.based[i] { decorated = false }
    }
    var inside_ring = decorated && paint_sw_ring_inside(p, i)
    if decorated {
        var drawn = rect
        if kind == UI_CORE_CONTENT_RULE { drawn = paint_rule(drawn, node_scale) }
        paint_sw_decorate_direct(f, &node.style, drawn, node_scale, &clip, inside_ring)
    }
    if kind != UI_CORE_CONTENT_BOX && kind != UI_CORE_CONTENT_RULE {
        var content_rect = (*node).content_in(rect)
        var scope_k = 0 as u32
        if p.scoped_paint { scope_k = (*ui).node_scopes[i] }
        if scope_k > 0 { (*ui).theme = (*ui).theme_scopes[(scope_k - 1) as int].theme }
        if kind == UI_CORE_CONTENT_TEXT {
            paint_sw_text_direct(ui, f, node, content_rect, &clip, el, p.src)
        } else if kind == UI_CORE_CONTENT_INPUT {
            paint_sw_input_direct(ui, f, content_rect, clip, el, p.src)
        } else if kind == UI_CORE_CONTENT_CHECK {
            if scope_k > 0 {
                paint_sw_check_direct(f, (*ui).theme_scopes[(scope_k - 1) as int].ink, content_rect, clip, el)
            } else {
                if !p.has_ink {
                    p.ink = paint_ink_of(p.app_theme)
                    p.has_ink = true
                }
                paint_sw_check_direct(f, p.ink, content_rect, clip, el)
            }
        } else if kind == UI_CORE_CONTENT_SWITCH {
            if scope_k > 0 {
                paint_sw_switch_direct(f, (*ui).theme_scopes[(scope_k - 1) as int].ink, content_rect, clip, el)
            } else {
                if !p.has_ink {
                    p.ink = paint_ink_of(p.app_theme)
                    p.has_ink = true
                }
                paint_sw_switch_direct(f, p.ink, content_rect, clip, el)
            }
        } else if kind == UI_CORE_CONTENT_IMAGE {
            paint_sw_image_direct(ui, f, content_rect, clip, (*ui).image_of(el))
        } else if kind == UI_CORE_CONTENT_RADIO {
            paint_sw_radio_direct(f, &(*ui).theme, content_rect, clip, el)
        } else if kind == UI_CORE_CONTENT_RICH {
            (*ui).rich_paint(f, p.src, el, content_rect, clip)
        } else if kind == UI_CORE_CONTENT_DRAWING {
            paint_sw_drawing_direct(ui, f, content_rect, clip, el, p.src)
        } else if kind == UI_CORE_CONTENT_CUSTOM {
            var app = p.app
            if app != null && app.has_paint {
                var cclip = (*f).clip(clip.intersect(content_rect))
                if !cclip.is_empty() {
                    var limit = (*f).limit
                    (*f).limit = cclip
                    // Frame::measure and the rest shape with the fonts the Ui measured with.
                    if p.src.has_system { (*f).fonts = p.src.system }
                    app.paint_fn(app.state, el.custom_tag, f, content_rect)
                    (*f).limit = limit
                }
            }
        }
        if scope_k > 0 { (*ui).theme = p.app_theme }
    }
    // Over what the node draws, such as a canvas's own hover fill.
    if inside_ring {
        paint_sw_ring_inner_direct(f, &node.style, rect, node_scale, &clip)
    }
}

// paint.rs paint_rounded_clip: paints a clipping container with rounded corners and its subtree on
// the layer of the walk: its shadow and ring around it, then its background square and its
// children clipped to the corners, then its border over them.
fn paint_sw_rounded_clip(ptr<paint_sw_t> p, int i) {
    var ui = p.ui
    var f = p.f
    var node = &(*ui).tree.nodes[i]
    var style = &node.style
    var scale = (*f).scale
    var inside = paint_sw_ring_inside(p, i)
    if style.has_outset() {
        var rect = node.rect
        var clip = (*p.clips)[i]
        var place = paint_sw_enter(p, i, &rect, &clip)
        var boxed = paint_boxed(*style, rect, (*f).scale)
        paint_sw_decorate_outer(f, style, boxed, clip, inside)
        paint_sw_leave(p, place)
    }
    var has_border = style.has_border && style.border_width > (0.0 as f32) && style.border_color.a > (0.0 as f32)
    var outer = paint_boxed(*style, node.rect, scale)
    var radius = style.radius
    var shift_x = 0 as i32
    var shift_y = 0 as i32
    if p.has_transforms && !(*ui).tree.transforms[i].is_identity() {
        var t = (*ui).tree.transforms[i]
        outer = paint_boxed(*style, t.rect(node.rect), scale)
        radius = render.corners_from(radius.top_left * t.scale, radius.top_right * t.scale, radius.bottom_right * t.scale, radius.bottom_left * t.scale)
    } else if i < (*ui).tree.drawn.len() {
        // Unscrolled, moved by the scroll's whole pixels.
        var d = (*ui).tree.drawn[i]
        outer = paint_boxed(*style, render.rect_new(d.x, d.y, node.rect.w, node.rect.h), scale)
        shift_x = d.shift_x
        shift_y = d.shift_y
    }
    var rounded = (*f).within_rounded_begin(outer, radius, shift_x, shift_y, (*ui).layout_clips_px[i])
    var filled = style.has_background || style.has_gradient
    if filled || (*ui).elements[i].kind != UI_CORE_CONTENT_BOX {
        var rect = node.rect
        var clip = (*p.clips)[i]
        var place = paint_sw_enter(p, i, &rect, &clip)
        var zero = render.corners_all(0.0 as f32)
        if style.has_background { (*f).rect_clipped(rect, zero, style.background, clip) }
        if style.has_gradient {
            var w = paint_solid_width(*style, (*f).scale)
            var count = style.gradient.stop_count()
            [render.color_stop_t; 3] stops = [render.color_stop_t{}, render.color_stop_t{}, render.color_stop_t{}]
            var j = 0
            for j < count {
                if j < 3 { stops[j] = style.gradient.stop(j) }
                j += 1
            }
            (*f).fill_gradient(rect.inset(w, w), zero, style.gradient.shape, &stops[0], count, clip)
        }
        paint_sw_node(p, i, rect, clip, false)
        paint_sw_leave(p, place)
    }
    paint_sw_range(p, i + 1, node.end as int)
    if has_border || inside {
        var rect = node.rect
        var clip = (*p.clips)[i]
        var place = paint_sw_enter(p, i, &rect, &clip)
        // Under a subtree scale the frame's scale is the display scale times it.
        var s = (*f).scale
        if has_border {
            var w = paint_line_width(style.border_width, s)
            var r = paint_boxed(*style, rect, s)
            if style.border_style == BORDER_SOLID {
                paint_sw_clipped_border(f, r, style.radius, w, style.border_color, clip)
            } else {
                var plan = paint_broken_border_plan(r, style.radius, w, style.border_style as int)
                if plan.valid {
                    var st = render.stroke_style_new(w).cap(plan.cap)
                    (*f).stroke_rounded(plan.middle, plan.radius, st, style.border_color, clip)
                }
            }
        }
        if inside { paint_sw_ring_inner_direct(f, style, rect, s, &clip) }
        paint_sw_leave(p, place)
    }
    (*f).within_rounded_end(&rounded)
}

// paint.rs paint_clipped_border: a border inside `rect` within an active outer rounded clip,
// leaving the inner rounded area untouched so its inner edge antialiases directly onto the
// clipped children.
fn paint_sw_clipped_border(ptr<render.frame_t> f, render.rect_t rect, render.corners_t radius, f32 width, render.color_t color, render.rect_t clip) {
    var zero = render.corners_all(0.0 as f32)
    var inner = rect.inset(width, width)
    if inner.w <= (0.0 as f32) || inner.h <= (0.0 as f32) {
        (*f).rect_clipped(rect, zero, color, clip)
        return
    }
    var covered = (*f).covered(inner, zero)
    // Frame::within(clip)
    var limit = (*f).limit
    (*f).limit = (*f).clip(clip)
    (*f).rect_except(rect, zero, color, covered)
    (*f).round_corners(inner, paint_corners_sub(radius, width), color)
    (*f).limit = limit
}

fn paint_ui_software_impl(ptr<ui_core_t> ui, ptr<render.frame_t> f, paint_text_source_t src) {
    paint_ui_software_direct(ui, f, &src, false, null, false)
}

pub fn paint_ui_software(ptr<ui_core_t> ui, ptr<render.frame_t> f) {
    var src = paint_text_source_none()
    paint_ui_software_impl(ui, f, src)
}

pub fn paint_ui_software_system(ptr<ui_core_t> ui, ptr<render.frame_t> f, ptr<font_system_t> system, int supersample) {
    var src = paint_text_source_system(system, supersample)
    paint_ui_software_impl(ui, f, src)
}

pub fn paint_ui_to_software(ptr<render.renderer_software_t> rr, ptr<ui_core_t> ui):render.snapshot_t {
    var f = (*rr).begin()
    paint_ui_software(ui, &f)
    (*rr).end(true)
    return (*rr).snapshot()
}

pub fn paint_ui_to_software_system(ptr<render.renderer_software_t> rr, ptr<ui_core_t> ui, ptr<font_system_t> system, int supersample):render.snapshot_t {
    var f = (*rr).begin()
    paint_ui_software_system(ui, &f, system, supersample)
    (*rr).end(true)
    return (*rr).snapshot()
}

// ---------------------------------------------------------------------------
// Real Ui frame damage/scroll helper
// ---------------------------------------------------------------------------

pub type ui_scroll_frame_t = struct {
    context_damage_state_t damage
    bool pending_keep
}

pub fn ui_scroll_frame_new():ui_scroll_frame_t {
    var t = ui_scroll_frame_t{}
    t.damage = context_damage_state_new()
    t.damage.force_move = true
    t.pending_keep = false
    return t
}

pub fn ui_scroll_frame_t.declare(*self, ptr<render.renderer_software_t> rr, ptr<ui_core_t> ui, bool allow_scroll) {
    self.declare_incremental(rr, ui, allow_scroll, false)
}

pub fn ui_scroll_frame_t.declare_incremental(*self, ptr<render.renderer_software_t> rr, ptr<ui_core_t> ui, bool allow_scroll, bool allow_skip) {
    if !allow_scroll { rr.state.invalidate() }
    self.damage.force_move = true
    self.damage.declare_frame(ui, rr)
    (*ui).shrink_images(rr.state.scale)
    self.pending_keep = true
}

pub fn ui_scroll_frame_t.finish(*self, ptr<ui_core_t> ui) {
    if self.pending_keep {
        var w = 0.0 as f32
        var h = 0.0 as f32
        if (*ui).tree.nodes.len() > 0 {
            w = (*ui).tree.nodes[0].rect.w
            h = (*ui).tree.nodes[0].rect.h
        }
        self.damage.keep_paints(ui, w, h, (*ui).layout_scale)
        self.pending_keep = false
    }
}

pub fn paint_runner_to_software_source(ptr<render.renderer_software_t> rr, ptr<app_runner_t> runner, paint_text_source_t src):render.snapshot_t {
    paint_runner_frame(rr, runner, &src, false, platform_native_handle_none())
    (*runner).ui.ctx.keep_paints(&(*runner).ui, (*runner).width, (*runner).height, (*runner).scale)
    return (*rr).snapshot()
}

// With `lent` the frame is drawn into the window's next surface and shown. False when there is none for it now.
fn paint_runner_frame(ptr<render.renderer_software_t> rr, ptr<app_runner_t> runner, ptr<paint_text_source_t> src, bool lent, platform_native_handle_t handle):(bool, f32) {
    var from = 0 as u64
    if runner.profiling { from = context_profile_now_ns() }
    var fonts = null as anyptr
    if src.has_system { fonts = src.system as anyptr }
    (*runner).ui.ctx.damage.text_system = fonts
    (*runner).ui.ctx.damage.text_detail = src.supersample
    var damaged = (*runner).ui.ctx.damage.declare_frame(&(*runner).ui, rr)
    if runner.profiling { runner.prof_damage_ns += context_profile_now_ns() - from }
    (*runner).ui.shrink_images(rr.state.scale)
    if (*runner).ui.ctx.inspection.timing { (*runner).ui.ctx.inspection.declared = context_profile_now_ns() }
    var to = platform_native_canvas_t{}
    if lent && !rr.state.keeps_frame() {
        to = platform_native_present_begin(handle, rr.width, rr.height)
        if !to.ok {
            (*rr).miss_frame()
            return (false, damaged)
        }
        (*rr).draw_into(to.index, to.base, to.stride, to.kept)
    }
    var count = (*rr).begin_planned()
    var use_based = !rr.state.transparent
    // What a scroll moved has changed too, though it is not drawn again.
    if PLATFORM_NATIVE_DAMAGE && to.ok && (*rr).last_had_move {
        var part = (*rr).last_move.rect
        platform_native_present_damage(handle, part.x0, part.y0, part.x1 - part.x0, part.y1 - part.y0)
    }
    var ri = 0
    for ri < count {
        var f = (*rr).frame_for_rect(ri)
        if PLATFORM_NATIVE_DAMAGE && to.ok {
            var part = (*rr).last_dirty_rects[ri]
            platform_native_present_damage(handle, part.x0, part.y0, part.x1 - part.x0, part.y1 - part.y0)
        }
        paint_ui_software_direct(&(*runner).ui, &f, src, use_based, &(*runner).app, true)
        if (*runner).ui.ctx.inspection.inspect {
            paint_inspect(&(*runner).ui, &f, src)
        }
        ri += 1
    }
    (*rr).end(true)
    if to.ok { return (platform_native_present_end(handle, to.index), damaged) }
    return (true, damaged)
}

pub fn paint_runner_to_software(ptr<render.renderer_software_t> rr, ptr<app_runner_t> runner):render.snapshot_t {
    var src = paint_text_source_none()
    return paint_runner_to_software_source(rr, runner, src)
}

pub fn paint_runner_to_software_system(ptr<render.renderer_software_t> rr, ptr<app_runner_t> runner, ptr<font_system_t> system, int supersample):render.snapshot_t {
    var src = paint_text_source_system(system, supersample)
    return paint_runner_to_software_source(rr, runner, src)
}

pub fn paint_ui_to_software_source_incremental(ptr<render.renderer_software_t> rr, ptr<ui_core_t> ui, paint_text_source_t src, ptr<ui_scroll_frame_t> tracker, bool allow_scroll, bool allow_skip):render.snapshot_t {
    (*tracker).declare_incremental(rr, ui, allow_scroll, allow_skip)
    var count = (*rr).begin_planned()
    var ri = 0
    for ri < count {
        var f = (*rr).frame_for_rect(ri)
        paint_ui_software_direct(ui, &f, &src, true, null, false)
        ri += 1
    }
    (*rr).end(true)
    (*tracker).finish(ui)
    return (*rr).snapshot()
}

pub fn paint_ui_to_software_source_scroll(ptr<render.renderer_software_t> rr, ptr<ui_core_t> ui, paint_text_source_t src, ptr<ui_scroll_frame_t> tracker, bool allow_scroll):render.snapshot_t {
    return paint_ui_to_software_source_incremental(rr, ui, src, tracker, allow_scroll, false)
}

pub fn paint_ui_to_software_incremental(ptr<render.renderer_software_t> rr, ptr<ui_core_t> ui, ptr<ui_scroll_frame_t> tracker, bool allow_scroll, bool allow_skip):render.snapshot_t {
    var src = paint_text_source_none()
    return paint_ui_to_software_source_incremental(rr, ui, src, tracker, allow_scroll, allow_skip)
}

pub fn paint_ui_to_software_scroll(ptr<render.renderer_software_t> rr, ptr<ui_core_t> ui, ptr<ui_scroll_frame_t> tracker, bool allow_scroll):render.snapshot_t {
    var src = paint_text_source_none()
    return paint_ui_to_software_source_scroll(rr, ui, src, tracker, allow_scroll)
}
