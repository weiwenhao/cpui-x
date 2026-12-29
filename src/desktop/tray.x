mod desktop

import allocator as ac
import libc
import cpui.src.core

// Port of cpui-desktop/src/tray.rs and tray/image.rs: an icon in the system tray (the macOS menu
// bar), with a menu; clicks come back as events. The platform part is tray_platform*.x.

// Tray: the icon held; drop takes it away.
pub type tray_t = struct {
    bool live
}

// Tray::new: the error's kind is -1 on success.
pub fn tray_new(string app_id, core.bitmap_t icon):(tray_t, desktop_error_t) {
    var error = tray_backend_new(app_id, icon)
    return (tray_t{live: error.kind < 0}, error)
}

pub fn tray_t.set_icon(*self, core.bitmap_t icon):void {
    if self.live { tray_backend_set_icon(icon) }
}

pub fn tray_t.set_tooltip(*self, string tooltip):void {
    if self.live { tray_backend_set_tooltip(tooltip) }
}

// Tray::set_menu: an empty menu shows none, and a click on the icon is an event. The menu is copied: free it when it is not
// needed (tray_menu_t.deinit).
pub fn tray_t.set_menu(*self, tray_menu_t menu):void {
    if self.live { tray_backend_set_menu(menu) }
}

pub fn tray_t.wake_with(*self, core.waker_t waker):void {
    tray_backend_wake_with(waker)
}

// Tray::events: what happened since the last call, oldest first. The list and the ids in it are the caller's to free.
pub fn tray_t.events(*self):vec<tray_event_t> {
    return tray_backend_take()
}

pub fn tray_t.drop(*self):void {
    if self.live { tray_backend_drop() }
    self.live = false
}

// is_template (platform/macos.rs): an icon of only black and clear pixels, with some black, is a
// template the menu bar tints.
pub fn tray_is_template(core.bitmap_t icon):bool {
    var found = false
    var i = 0
    for i + 3 < icon.rgba.len() {
        if icon.rgba[i + 3] != (0 as u8) {
            found = true
            if icon.rgba[i] != (0 as u8) || icon.rgba[i + 1] != (0 as u8) || icon.rgba[i + 2] != (0 as u8) { return false }
        }
        i += 4
    }
    return found
}

// span: where in the source, from 0 to `source`, the pixel `index` of `count` begins and ends.
fn tray_span(u32 index, u32 count, u32 source):(f64, f64) {
    var scale = (source as f64) / (count as f64)
    return ((index as f64) * scale, ((index + 1) as f64) * scale)
}

// overlap: how much of the source pixel `at` lies inside from..to.
fn tray_overlap(f64 at, f64 from, f64 to):f64 {
    var hi = to
    if at + 1.0 < hi { hi = at + 1.0 }
    var lo = from
    if at > lo { lo = at }
    var d = hi - lo
    if d < 0.0 { return 0.0 }
    return d
}

fn tray_clamp_u8(f64 v):u8 {
    var r = libc.round(v)
    if r < 0.0 { r = 0.0 }
    if r > 255.0 { r = 255.0 }
    return r as u8
}

// image::scaled: `bitmap` fitted into a `size` × `size` square, centered, as straight RGBA. Each
// pixel averages the part of the bitmap it covers, weighted by alpha.
pub fn tray_image_scaled(core.bitmap_t bitmap, u32 size):vec<u8> {
    var n = (size * size * 4) as int
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, n)
    var width = bitmap.width
    var height = bitmap.height
    if width == 0 || height == 0 || size == 0 { return out }
    var longest = width
    if height > longest { longest = height }
    var ratio = (size as f64) / (longest as f64)
    var fit_w = libc.round((width as f64) * ratio) as u32
    var fit_h = libc.round((height as f64) * ratio) as u32
    if fit_w < 1 { fit_w = 1 }
    if fit_w > size { fit_w = size }
    if fit_h < 1 { fit_h = 1 }
    if fit_h > size { fit_h = size }
    var left = (size - fit_w) / 2
    var top = (size - fit_h) / 2
    for var y = 0 as u32; y < fit_h; y += 1 {
        var (y0, y1) = tray_span(y, fit_h, height)
        for var x = 0 as u32; x < fit_w; x += 1 {
            var (x0, x1) = tray_span(x, fit_w, width)
            [f64; 4] sum = [0.0, 0.0, 0.0, 0.0]
            var total = 0.0
            var sy = libc.floor(y0) as u32
            var sy_end = libc.ceil(y1) as u32
            if sy_end > height { sy_end = height }
            for sy < sy_end {
                var wy = tray_overlap(sy as f64, y0, y1)
                var sx = libc.floor(x0) as u32
                var sx_end = libc.ceil(x1) as u32
                if sx_end > width { sx_end = width }
                for sx < sx_end {
                    var weight = wy * tray_overlap(sx as f64, x0, x1)
                    var at = ((sy * width + sx) * 4) as int
                    var alpha = (bitmap.rgba[at + 3] as f64) / 255.0
                    for var c = 0; c < 3; c += 1 {
                        sum[c] = sum[c] + (bitmap.rgba[at + c] as f64) * alpha * weight
                    }
                    sum[3] = sum[3] + alpha * weight
                    total = total + weight
                    sx += 1
                }
                sy += 1
            }
            var to = (((top + y) * size + left + x) * 4) as int
            if sum[3] > 0.0 {
                for var c = 0; c < 3; c += 1 {
                    out[to + c] = tray_clamp_u8(sum[c] / sum[3])
                }
                out[to + 3] = tray_clamp_u8(sum[3] / total * 255.0)
            }
        }
    }
    return out
}
