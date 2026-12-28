mod render

// Port of cpui-render/src/draw/canvas/wide.rs.
// CPUI's AVX2 copies are a target-specific optimization of the same scalar
// loop; this port keeps only that scalar behaviour. Slices become a pointer
// plus a length; callers pass equal-length source slices, as the Rust zip did.

// [`mix_pixel`]es `color` at alpha `sa` into every pixel of `row`.
pub fn wide_mix_span(ptr<u32> row, int len, u32 color, u32 sa) {
    mix_span(row as anyptr, len, color, sa, 0)
}

// [`mix_pixel_alpha`]s `color` at alpha `sa` into every pixel of `row`.
pub fn wide_mix_span_alpha(ptr<u32> row, int len, u32 color, u32 sa) {
    mix_span(row as anyptr, len, color, sa, 1)
}

// [`mix_pixel`]es `color` into `row`, whose first pixel is column `x`, as
// strong as `falloff` there. No branch on the opacity, to allow vectorizing:
// alpha 0 changes nothing.
pub fn wide_mix_falloff(ptr<u32> row, int len, i32 x, falloff_t falloff, u32 color) {
    var i = falloff_mix_quads(row, len, x, &falloff, color, 0)
    for i < len {
        var p = canvas_px_ptr(row, i)
        *p = mix_pixel(*p, color, falloff.at(x + i as i32))
        i += 1
    }
}

// [`mix_pixel_alpha`]s `color` into `row` as [`wide_mix_falloff`] mixes it.
pub fn wide_mix_falloff_alpha(ptr<u32> row, int len, i32 x, falloff_t falloff, u32 color) {
    var i = falloff_mix_quads(row, len, x, &falloff, color, 1)
    for i < len {
        var p = canvas_px_ptr(row, i)
        *p = mix_pixel_alpha(*p, color, falloff.at(x + i as i32))
        i += 1
    }
}

// The pixels of the row falloff_mix4 blends on amd64 and arm64, all of them when there are four: the constants of
// the row, as falloff_t.at and rounded_distance compute them. On riscv64 none, the loop of the caller blends them.
#target amd64, arm64
fn falloff_mix_quads(ptr<u32> row, int len, i32 x, ptr<falloff_t> f, u32 color, int keep_alpha):int {
    if len < 4 { return 0 }
    var a = f.area
    var half_w = ((a.x1 - a.x0) as f32) / 2.0
    var half_h = ((a.y1 - a.y0) as f32) / 2.0
    var dy = fabs_f32(f.y - ((a.y0 as f32) + half_h))
    var sum_x = (a.x0 + a.x1) as f32
    var cx = (a.x0 as f32) + half_w
    var qy0 = dy - (half_h - f.r0)
    var qy1 = dy - (half_h - f.r1)
    [f32; 10] k = [sum_x, cx, half_w - f.r0, half_w - f.r1, qy0, qy1, f.r0, f.r1, f.blur, f.strength]
    return falloff_mix4(row as anyptr, len, x, &k[0] as anyptr, color, keep_alpha)
}

#target riscv64
fn falloff_mix_quads(ptr<u32> row, int len, i32 x, ptr<falloff_t> f, u32 color, int keep_alpha):int {
    return 0
}

// Sets each pixel of `out` to the matching pixel of `src` moved toward `color`
// by weight `a`; see [`lerp_pixel`].
pub fn wide_lerp_to_color(ptr<u32> out, int len, ptr<u32> src, u32 color, u32 a) {
    var i = 0
    for i < len {
        var p = canvas_px_ptr(out, i)
        *p = lerp_pixel(*canvas_px_ptr(src, i), color, a)
        i += 1
    }
}

// Sets each pixel of `out` to `first` moved toward `second` by weight `a`.
pub fn wide_lerp_rows(ptr<u32> out, int len, ptr<u32> first, ptr<u32> second, u32 a) {
    var i = 0
    for i < len {
        var p = canvas_px_ptr(out, i)
        *p = lerp_pixel(*canvas_px_ptr(first, i), *canvas_px_ptr(second, i), a)
        i += 1
    }
}

// Moves each pixel of `row` toward the matching pixel of `top` by weight `a`.
pub fn wide_lerp_onto(ptr<u32> row, int len, ptr<u32> top, u32 a) {
    var i = 0
    for i < len {
        var p = canvas_px_ptr(row, i)
        *p = lerp_pixel(*p, *canvas_px_ptr(top, i), a)
        i += 1
    }
}

// Mixes `first` and `second` by their `weights`, then moves `row` toward the
// result by `a`.
pub fn wide_lerp_pairs_onto(ptr<u32> row, int len, ptr<u32> first, ptr<u32> second, ptr<u32> weights, u32 a) {
    var i = 0
    for i < len {
        var p = canvas_px_ptr(row, i)
        var f = *canvas_px_ptr(first, i)
        var s = *canvas_px_ptr(second, i)
        var w = *canvas_px_ptr(weights, i)
        *p = lerp_pixel(*p, lerp_pixel(f, s, w), a)
        i += 1
    }
}

// As [`wide_lerp_to_color`], with the alpha channel: `color` becomes opaque.
pub fn wide_lerp_to_color_alpha(ptr<u32> out, int len, ptr<u32> src, u32 color, u32 a) {
    var c = color | 0xff000000
    var i = 0
    for i < len {
        var p = canvas_px_ptr(out, i)
        *p = lerp_alpha(*canvas_px_ptr(src, i), c, a)
        i += 1
    }
}

// As [`wide_lerp_rows`], with the alpha channel.
pub fn wide_lerp_rows_alpha(ptr<u32> out, int len, ptr<u32> first, ptr<u32> second, u32 a) {
    var i = 0
    for i < len {
        var p = canvas_px_ptr(out, i)
        *p = lerp_alpha(*canvas_px_ptr(first, i), *canvas_px_ptr(second, i), a)
        i += 1
    }
}

// As [`wide_lerp_onto`], with the alpha channel.
pub fn wide_lerp_onto_alpha(ptr<u32> row, int len, ptr<u32> top, u32 a) {
    var i = 0
    for i < len {
        var p = canvas_px_ptr(row, i)
        *p = lerp_alpha(*p, *canvas_px_ptr(top, i), a)
        i += 1
    }
}

// As [`wide_lerp_pairs_onto`], with the alpha channel.
pub fn wide_lerp_pairs_onto_alpha(ptr<u32> row, int len, ptr<u32> first, ptr<u32> second, ptr<u32> weights, u32 a) {
    var i = 0
    for i < len {
        var p = canvas_px_ptr(row, i)
        var f = *canvas_px_ptr(first, i)
        var s = *canvas_px_ptr(second, i)
        var w = *canvas_px_ptr(weights, i)
        *p = lerp_alpha(*p, lerp_alpha(f, s, w), a)
        i += 1
    }
}
