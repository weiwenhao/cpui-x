mod render

import allocator as ac
import libc

// Port of cpui-render/src/wallpaper.rs: WallpaperFit, Wallpaper::new/size/keep/map.
pub const WALLPAPER_FIT_FILL = 0
pub const WALLPAPER_FIT_FIT = 1
pub const WALLPAPER_FIT_STRETCH = 2
pub const WALLPAPER_FIT_TILE = 3

pub type wallpaper_t = struct {
    vec<u32> px
    int width
    int height
    f32 opacity
    int fit
}
pub type wallpaper_option_t = struct {
    bool ok
    wallpaper_t value
}

pub fn wallpaper_new(u32 width, u32 height, anyptr rgba, int rgba_len, f32 opacity_in, int fit):wallpaper_option_t {
    var none = wallpaper_option_t{value: wallpaper_t{px: vec<u32>.alloc(&ac.heap, 0, 0)}}
    var w = width as int
    var h = height as int
    if w == 0 || h == 0 || rgba_len < w * h * 4 { return none }
    var opacity = opacity_in
    if opacity < 0.0 { opacity = 0.0 }
    if opacity > 1.0 { opacity = 1.0 }
    var weight = (opacity * 256.0) as int
    var px = vec<u32>.alloc(&ac.heap, 0, w * h)
    var i = 0
    for i < w * h {
        var off = i * 4
        var r = *( (rgba as int + off) as anyptr as ptr<u8> ) as int
        var g = *( (rgba as int + off + 1) as anyptr as ptr<u8> ) as int
        var b = *( (rgba as int + off + 2) as anyptr as ptr<u8> ) as int
        var a = *( (rgba as int + off + 3) as anyptr as ptr<u8> ) as int
        var aweight = weight * a / 255
        var pr = (r * aweight) >> 8
        var pg = (g * aweight) >> 8
        var pb = (b * aweight) >> 8
        px[i] = ((pr as u32) << 16) | ((pg as u32) << 8) | (pb as u32)
        i += 1
    }
    return wallpaper_option_t{ok: true, value: wallpaper_t{px: px, width: w, height: h, opacity: opacity, fit: fit}}
}
pub fn wallpaper_t.size(self):(u32, u32) { return (self.width as u32, self.height as u32) }
pub fn wallpaper_t.keep(self):f32 { return 1.0 - self.opacity }

pub type wallpaper_map_t = struct {
    vec<u32> xs
    vec<u32> ys
    i32 x0
    i32 y0
    i32 x1
    i32 y1
}

fn wallpaper_rem_euclid(f64 v, f64 size):f64 {
    return v - libc.floor(v / size) * size
}

fn wallpaper_axis(int n, f64 size, f64 step, bool tile):(vec<u32>, i32, i32) {
    var out = vec<u32>.alloc(&ac.heap, 0, 0)
    var first = 0.0
    if !tile { first = (size - (n as f64) * step) / 2.0 }
    var i = 0
    for i < n {
        var at = libc.floor(first + ((i as f64) + 0.5) * step)
        if tile { at = wallpaper_rem_euclid(at, size) }
        var maxv = size - 1.0
        if at < 0.0 { at = 0.0 }
        if at > maxv { at = maxv }
        out.push(at as u32)
        i += 1
    }
    if tile { return (out, 0, n as i32) }
    var e0 = (first - first) / step - 0.5
    e0 = libc.ceil((0.0 - first) / step - 0.5)
    var e1 = libc.ceil((size - first) / step - 0.5)
    if e0 < 0.0 { e0 = 0.0 }
    if e0 > (n as f64) { e0 = n as f64 }
    if e1 < 0.0 { e1 = 0.0 }
    if e1 > (n as f64) { e1 = n as f64 }
    return (out, e0 as i32, e1 as i32)
}

pub fn wallpaper_t.map(self, int columns, int rows, f32 scale):wallpaper_map_t {
    var w = self.width as f64
    var h = self.height as f64
    var cols = columns
    if cols < 1 { cols = 1 }
    var rws = rows
    if rws < 1 { rws = 1 }
    var fx = w / (cols as f64)
    var fy = h / (rws as f64)
    var sx = fx
    var sy = fy
    if self.fit == WALLPAPER_FIT_FILL {
        var m = fx
        if fy < m { m = fy }
        sx = m; sy = m
    } else if self.fit == WALLPAPER_FIT_FIT {
        var m2 = fx
        if fy > m2 { m2 = fy }
        sx = m2; sy = m2
    } else if self.fit == WALLPAPER_FIT_TILE {
        var sc = scale
        if sc < 0.1 { sc = 0.1 }
        sx = 1.0 / (sc as f64); sy = sx
    }
    var tile = self.fit == WALLPAPER_FIT_TILE
    var ax = wallpaper_axis(columns, w, sx, tile)
    var ay = wallpaper_axis(rows, h, sy, tile)
    return wallpaper_map_t{xs: ax[0], ys: ay[0], x0: ax[1], y0: ay[1], x1: ax[2], y1: ay[2]}
}
