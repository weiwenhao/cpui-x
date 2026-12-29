#!target linux
mod core

import allocator as ac
import libc
import cpui.src.font.{font_ui}
import cpui.src.render

// The title bar, shadow and resize edges of a window on Wayland, where the compositor draws none (GNOME). After
// sctk-adwaita 0.10, which draws them for winit: its sizes, colors, shadow and what a click does. They are nine
// subsurfaces around the window's own, which change together with it.

// theme.rs, buttons.rs, pointer.rs and shadow.rs of sctk-adwaita.
const WL_HEADER = 35
const WL_HANDLE = 12
const WL_HANDLE_CORNER = 24
const WL_CORNER = 10
const WL_SHADOW = 43
const WL_BUTTON = 24
const WL_BUTTON_MARGIN = 5
const WL_BUTTON_SPACING = 13
const WL_DOUBLE_CLICK_MS = 400

// The parts: eight around the window in rows from the top left, without the middle, then the title bar.
const WL_PARTS = 9
const WL_PART_HEADER = 8
// xdg_toplevel.resize_edge of the eight.
[u32; 8] g_wl_part_edges = [5, 1, 9, 4, 8, 6, 2, 10]

const WL_BUTTON_NONE = -1
const WL_BUTTON_CLOSE = 0
const WL_BUTTON_MAXIMIZE = 1
const WL_BUTTON_MINIMIZE = 2

type wl_frame_t = struct {
    [u32; 9] surfaces
    [u32; 9] subsurfaces
    [u32; 9] viewports
    [wl_buffer_t; 3] headers
    // The button under the pointer and the one pressed, and when the title bar was last pressed.
    int over
    int pressed
    u32 pressed_at
    // What it shows no longer fits the window.
    bool stale
}

// The shadow around a point, for windows with the keyboard and those without: the eight parts are buffers in it. The four
// sides are a pixel wide, the compositor stretches them.
type wl_shadow_t = struct {
    int scale
    [u32; 8] buffers
}

[wl_shadow_t; 2] g_wl_shadows = []
ptr<offscreen_t> g_wl_header_target = null

// The part of a frame the pointer is over, of the window g_wl_frame_over, or -1.
int g_wl_frame_over = -1
int g_wl_part = -1
i32 g_wl_part_x = 0
i32 g_wl_part_y = 0

// How much of the window's height is the title bar.
fn wl_header_height(ptr<wl_window_t> w):i32 {
    if w.own_frame == null || w.fullscreen { return 0 }
    return WL_HEADER as i32
}

// Whether the frame is ours to draw: a window that wants one, and a compositor that has said it draws none or never does.
fn wl_frame_follow(ptr<wl_window_t> w):void {
    var ours = w.decorated && (w.decoration == 0 || w.server_mode == 1)
    if ours == (w.own_frame != null) { return }
    if ours { wl_frame_open(w) } else { wl_frame_close(w) }
    wl_limits(w)
}

fn wl_frame_open(ptr<wl_window_t> w):void {
    if g_wl_subcompositor == 0 || g_wl_viewporter == 0 {
        wl_fail('the compositor draws no title bars (xdg-decoration) and lacks wl_subcompositor or wp_viewporter, which drawing them takes')
        return
    }
    var f = ac.new(wl_frame_t{over: WL_BUTTON_NONE, pressed: WL_BUTTON_NONE, stale: true})
    var part = 0
    for part < WL_PARTS {
        f.surfaces[part] = wl_new_id()
        wl_call1(g_wl_compositor, 0, f.surfaces[part])
        f.subsurfaces[part] = wl_new_id()
        wl_begin(g_wl_subcompositor, 1, 0)
        wl_put(f.subsurfaces[part])
        wl_put(f.surfaces[part])
        wl_put(w.surface)
        wl_end()
        f.viewports[part] = wl_new_id()
        wl_call2(g_wl_viewporter, 1, f.viewports[part], f.surfaces[part])
        // Of the shadow only the handle next to the window takes the pointer.
        if part < WL_PART_HEADER {
            var far = WL_SHADOW - WL_HANDLE
            var column = wl_part_column(part)
            var row = wl_part_row(part)
            var x = 0
            var y = 0
            if column == 0 { x = far }
            if row == 0 { y = far }
            var width = WL_HANDLE
            var height = WL_HANDLE
            if column == 1 { width = 65535 }
            if row == 1 { height = 65535 }
            var region = wl_new_id()
            wl_call1(g_wl_compositor, 1, region)
            wl_call4(region, 1, x as u32, y as u32, width as u32, height as u32)
            wl_call1(f.surfaces[part], 5, region)
            wl_call(region, 0)
        }
        part += 1
    }
    w.own_frame = f
}

fn wl_frame_close(ptr<wl_window_t> w):void {
    var f = w.own_frame
    if f == null { return }
    var part = 0
    for part < WL_PARTS {
        wl_call(f.viewports[part], 0)
        wl_call(f.subsurfaces[part], 0)
        wl_call(f.surfaces[part], 0)
        part += 1
    }
    var k = 0
    for k < WL_BUFFERS {
        wl_buffer_drop(&f.headers[k])
        k += 1
    }
    ac.free(f)
    w.own_frame = null
    // The pointer may be over it: what it does until the compositor has taken the surfaces away is for no window.
    if g_wl_frame_over >= 0 && g_wl_windows[g_wl_frame_over].surface == w.surface {
        g_wl_frame_over = -1
        g_wl_part = -1
    }
    wl_geometry(w)
}

// Where the window is in its surfaces: from the title bar's corner, without the shadow.
fn wl_geometry(ptr<wl_window_t> w):void {
    var header = wl_header_height(w)
    wl_call4(w.xdg_surface, 3, 0, (0 - header) as u32, w.width as u32, (w.height + header) as u32)
}

fn wl_part_column(int part):int {
    if part == 3 { return 0 }
    if part == 4 { return 2 }
    if part > 4 { return part - 5 }
    return part
}

fn wl_part_row(int part):int {
    if part < 3 { return 0 }
    if part < 5 { return 1 }
    return 2
}

// shadow.rs shadow: how dark it is `far` logical pixels from the window.
fn wl_shadow_at(f32 far, bool active):f32 {
    if active { return 0.2065055 * libc.expf(-0.10461753 * far) - 0.00054244622 }
    return 0.16829729 * libc.expf(-0.2042998 * far) + 0.0017697986
}

fn wl_shadow_alpha(f32 far, bool active):u32 {
    var alpha = wl_shadow_at(far, active)
    if alpha < 0.0 { alpha = 0.0 }
    return (alpha * 255.0 + 0.5) as u32
}

// The shadow at `scale` pixels per point.
fn wl_shadow_ready(bool active, int scale):ptr<wl_shadow_t> {
    var shadow = &g_wl_shadows[0]
    if active { shadow = &g_wl_shadows[1] }
    if shadow.scale == scale { return shadow }
    var part = 0
    if shadow.scale != 0 {
        for part < 8 {
            wl_call(shadow.buffers[part], 0)
            part += 1
        }
    }
    shadow.scale = scale
    var edge = WL_SHADOW * scale
    var side = edge * 2 + 1
    // A row more than it has: a buffer reaches from where it begins over all of its rows.
    var size = side * (side + 1) * 4
    var (fd, base) = wl_shared(size)
    if base == null {
        wl_fail('no shared memory for the shadow of a window')
        return shadow
    }
    var y = 0
    for y < side {
        var x = 0
        for x < side {
            // From the middle pixel, the window, to the pixel's center.
            var dx = 0.0 as f32
            var dy = 0.0 as f32
            if x < edge { dx = (edge - x) as f32 - 0.5 }
            if x > edge { dx = (x - edge) as f32 - 0.5 }
            if y < edge { dy = (edge - y) as f32 - 0.5 }
            if y > edge { dy = (y - edge) as f32 - 0.5 }
            var far = libc.sqrtf(dx * dx + dy * dy)
            *((base as int + (y * side + x) * 4) as anyptr as ptr<u32>) = wl_shadow_alpha(far / (scale as f32), active) << 24
            x += 1
        }
        y += 1
    }
    var pool = wl_pool(fd, size)
    part = 0
    for part < 8 {
        var column = wl_part_column(part)
        var row = wl_part_row(part)
        var width = edge
        var height = edge
        if column == 1 { width = 1 }
        if row == 1 { height = 1 }
        var left = 0
        var top = 0
        if column > 0 { left = edge + column - 1 }
        if row > 0 { top = edge + row - 1 }
        shadow.buffers[part] = wl_pool_buffer(pool, (top * side + left) * 4, width, height, side * 4, WL_ARGB)
        part += 1
    }
    wl_call(pool, 1)
    wl_c_munmap(base, size as u64)
    return shadow
}

// Shows `buffer` on a part, `width` × `height` logical pixels big; 0 takes the part away.
fn wl_part_show(ptr<wl_frame_t> f, int part, u32 buffer, int x, int y, int width, int height):void {
    var surface = f.surfaces[part]
    if buffer != 0 {
        wl_call2(f.subsurfaces[part], 1, x as u32, y as u32)
        wl_call2(f.viewports[part], 2, width as u32, height as u32)
    }
    wl_begin(surface, 1, 0)
    wl_put(buffer)
    wl_put(0)
    wl_put(0)
    wl_end()
    wl_call4(surface, 9, 0, 0, 0x7FFFFFFF, 0x7FFFFFFF)
    wl_call(surface, 6)
}

// Draws the frame for the window as it is; it shows with the next commit of the window's surface.
fn wl_frame_draw(ptr<wl_window_t> w):void {
    var f = w.own_frame
    if f == null || !f.stale { return }
    f.stale = false
    var width = w.width as int
    var height = w.height as int
    wl_geometry(w)
    var edges = !w.maximized && !w.fullscreen
    ptr<wl_shadow_t> shadow = null
    if edges { shadow = wl_shadow_ready(w.active, (w.scale as int + 119) / 120) }
    var part = 0
    for part < 8 {
        var column = wl_part_column(part)
        var row = wl_part_row(part)
        var x = -WL_SHADOW
        var y = -WL_SHADOW - WL_HEADER
        var part_width = WL_SHADOW
        var part_height = WL_SHADOW
        if column == 1 { x = 0; part_width = width }
        if column == 2 { x = width }
        if row == 1 { y = -WL_HEADER; part_height = height + WL_HEADER }
        if row == 2 { y = height }
        var buffer = 0 as u32
        if edges { buffer = shadow.buffers[part] }
        wl_part_show(f, part, buffer, x, y, part_width, part_height)
        part += 1
    }
    if w.fullscreen {
        wl_part_show(f, WL_PART_HEADER, 0, 0, 0, 0, 0)
        return
    }
    var buffer_width = (width * (w.scale as int) + 60) / 120
    var buffer_height = (WL_HEADER * (w.scale as int) + 60) / 120
    var at = wl_buffer_free(&f.headers, buffer_width as i32, buffer_height as i32, WL_ARGB)
    if at < 0 {
        // The compositor still has all three: it is drawn with a later frame.
        f.stale = true
        return
    }
    f.headers[at].busy = true
    wl_header_draw(w, &f.headers[at])
    wl_part_show(f, WL_PART_HEADER, f.headers[at].id, 0, -WL_HEADER, width, WL_HEADER)
}

// Where button `which` begins, from the right: close, maximize, minimize.
fn wl_button_x(ptr<wl_window_t> w, int which):int {
    return w.width as int - WL_BUTTON_MARGIN - WL_BUTTON - which * (WL_BUTTON + WL_BUTTON_SPACING)
}

fn wl_header_draw(ptr<wl_window_t> w, ptr<wl_buffer_t> to):void {
    // ColorTheme::light and dark, active and inactive: bar, button, button under the pointer, icon, line, title.
    [u32; 24] colors = [
        0xEBEBEB, 0xD8D8D8, 0xCFCFCF, 0x2A2A2A, 0xDCDCDC, 0x2F2F2F,
        0xFAFAFA, 0xF0F0F0, 0xD8D8D8, 0x949494, 0xDCDCDC, 0x969696,
        0x303030, 0x454545, 0x4F4F4F, 0xFFFFFF, 0x3A3A3A, 0xFFFFFF,
        0x242424, 0x2F2F2F, 0x393939, 0x909090, 0x3A3A3A, 0x909090,
    ]
    var look = 0
    if !w.active { look = 6 }
    if w.appearance == APPEARANCE_DARK || (w.appearance == APPEARANCE_SYSTEM && platform_native_system_dark(platform_native_handle_none())) { look += 12 }
    var scale = (w.scale as f32) / 120.0
    if g_wl_header_target == null {
        g_wl_header_target = ac.new(offscreen_new_transparent(1.0, 1.0, scale))
    }
    var target = g_wl_header_target
    target.target.resize_surface(to.width, to.height, scale)
    target.invalidate()
    var frame = target.begin()
    var width = w.width as f32
    var all = render.rect_new(0.0, 0.0, width, WL_HEADER as f32)
    var round = WL_CORNER as f32
    if w.maximized { round = 0.0 }
    frame.rounded_corners(all, render.corners_from(round, round, 0.0, 0.0), render.color_hex(colors[look]))
    frame.rect(render.rect_new(0.0, WL_HEADER as f32 - 1.0, width, 1.0), render.color_hex(colors[look + 4]))
    var ink = render.color_hex(colors[look + 3])
    var which = 0
    for which < 3 {
        var x = wl_button_x(w, which) as f32
        var y = WL_BUTTON_MARGIN as f32
        var fill = colors[look + 1]
        if w.own_frame.over == which && (which != WL_BUTTON_MAXIMIZE || w.resizable) { fill = colors[look + 2] }
        frame.rounded(render.rect_new(x, y, WL_BUTTON as f32, WL_BUTTON as f32), WL_BUTTON as f32 / 2.0, render.color_hex(fill))
        x += WL_BUTTON as f32 / 2.0
        y += WL_BUTTON as f32 / 2.0
        if which == WL_BUTTON_CLOSE {
            [render.stroke_t; 2] lines = [render.stroke_line(x - 3.5, y - 3.5, x + 3.5, y + 3.5), render.stroke_line(x - 3.5, y + 3.5, x + 3.5, y - 3.5)]
            frame.stroke(&lines[0], 2, 1.1, ink, all)
        } else if which == WL_BUTTON_MINIMIZE {
            frame.rect(render.rect_new(x - 4.0, y + 4.0, 8.0, 1.0), ink)
        } else {
            var from = 0.0 as f32
            if w.maximized { from = 2.0 }
            var side = 8.0 - from
            [render.stroke_t; 6] lines = [
                render.stroke_line(x - 4.0, y - 4.0 + from, x - 4.0 + side, y - 4.0 + from),
                render.stroke_line(x - 4.0 + side, y - 4.0 + from, x - 4.0 + side, y + 4.0),
                render.stroke_line(x - 4.0 + side, y + 4.0, x - 4.0, y + 4.0),
                render.stroke_line(x - 4.0, y + 4.0, x - 4.0, y - 4.0 + from),
                render.stroke_line(x - 4.0 + from, y - 4.0, x + 4.0, y - 4.0),
                render.stroke_line(x + 4.0, y - 4.0, x + 4.0, y + 4.0 - from),
            ]
            var count = 4
            if w.maximized { count = 6 }
            frame.stroke(&lines[0], count, 1.0, ink, all)
        }
        which += 1
    }
    // The title in the middle, or from the left where the buttons leave no room for that.
    if w.title.len() > 0 {
        var font = font_ui(14.0).bold()
        var room = wl_button_x(w, WL_BUTTON_MINIMIZE) as f32 - 10.0
        var wide = frame.measure(font, w.title)
        var x = (width - wide) / 2.0
        if x + wide > room { x = 10.0 }
        var baseline = (WL_HEADER as f32 + frame.metrics(font).cap_height) / 2.0
        frame.text(font, x, baseline, w.title, render.color_hex(colors[look + 5]), render.rect_new(0.0, 0.0, room, WL_HEADER as f32))
    }
    target.end()
    var row_bytes = (to.width as int) * 4
    var pixels = &target.target.pixels[0] as anyptr as int
    libc.memcpy(to.base, pixels as anyptr, (row_bytes * (to.height as int)) as u64)
    if round > 0.0 { wl_header_shadow(w, to, scale) }
}

// The shadow goes on behind the round corners of the title bar, as dark as next to the window.
fn wl_header_shadow(ptr<wl_window_t> w, ptr<wl_buffer_t> to, f32 scale):void {
    var width = to.width as int
    var corner = libc.ceilf(WL_CORNER as f32 * scale) as int
    if corner * 2 > width || corner > to.height as int { return }
    var shade = wl_shadow_alpha(0.0, w.active)
    var y = 0
    for y < corner {
        var x = 0
        for x < corner {
            wl_under(to, y * width + x, shade)
            wl_under(to, y * width + width - 1 - x, shade)
            x += 1
        }
        y += 1
    }
}

// Black of alpha `shade` under a premultiplied pixel.
fn wl_under(ptr<wl_buffer_t> to, int at, u32 shade):void {
    var pixel = (to.base as int + at * 4) as anyptr as ptr<u32>
    var alpha = *pixel >> 24
    *pixel = (*pixel & 0xFFFFFF) | ((alpha + shade * (255 - alpha) / 255) << 24)
}

// Something about the frame changed: shown at once, if the window is on the screen.
fn wl_frame_changed(ptr<wl_window_t> w):void {
    if w.own_frame == null { return }
    w.own_frame.stale = true
    if !w.mapped { return }
    wl_frame_draw(w)
    wl_call(w.surface, 6)
}

// The window whose frame has `surface`, and which part it is.
fn wl_part_of(u32 surface):(int, int) {
    var i = 0
    for i < WL_WINDOWS {
        var f = g_wl_windows[i].own_frame
        var part = 0
        for f != null && part < WL_PARTS {
            if f.surfaces[part] == surface { return (i, part) }
            part += 1
        }
        i += 1
    }
    return (-1, -1)
}

// The button at a place of the title bar.
fn wl_button_at(ptr<wl_window_t> w, i32 x, i32 y):int {
    if y < WL_BUTTON_MARGIN as i32 || y >= (WL_BUTTON_MARGIN + WL_BUTTON) as i32 { return WL_BUTTON_NONE }
    var which = 0
    for which < 3 {
        var from = wl_button_x(w, which) as i32
        if x >= from && x < from + WL_BUTTON as i32 { return which }
        which += 1
    }
    return WL_BUTTON_NONE
}

// precise_location: the edges the pointer resizes; a side's ends are its corners.
fn wl_edges_at(ptr<wl_window_t> w):u32 {
    var edges = g_wl_part_edges[g_wl_part]
    if edges == 1 || edges == 2 {
        if g_wl_part_x < WL_HANDLE_CORNER as i32 { edges += 4 } else if g_wl_part_x >= w.width - WL_HANDLE_CORNER as i32 { edges += 8 }
    } else if edges == 4 || edges == 8 {
        var height = w.height + WL_HEADER as i32
        if g_wl_part_y < WL_HANDLE_CORNER as i32 { edges += 1 } else if g_wl_part_y >= height - WL_HANDLE_CORNER as i32 { edges += 2 }
    }
    return edges
}

fn wl_frame_enter(int window, int part):void {
    g_wl_frame_over = window
    g_wl_part = part
}

fn wl_frame_leave():void {
    if g_wl_frame_over < 0 { return }
    var w = &g_wl_windows[g_wl_frame_over]
    g_wl_frame_over = -1
    g_wl_part = -1
    if w.own_frame != null {
        w.own_frame.pressed = WL_BUTTON_NONE
        if w.own_frame.over != WL_BUTTON_NONE {
            w.own_frame.over = WL_BUTTON_NONE
            wl_frame_changed(w)
        }
    }
}

fn wl_frame_move(i32 x, i32 y):void {
    g_wl_part_x = x
    g_wl_part_y = y
    var w = &g_wl_windows[g_wl_frame_over]
    var over = WL_BUTTON_NONE
    var cursor = CURSOR_DEFAULT
    if g_wl_part == WL_PART_HEADER {
        over = wl_button_at(w, x, y)
    } else if w.resizable {
        var edges = wl_edges_at(w)
        cursor = CURSOR_RESIZE_HORIZONTAL
        if edges == 1 || edges == 2 { cursor = CURSOR_RESIZE_VERTICAL }
        if edges == 5 || edges == 10 { cursor = CURSOR_RESIZE_NWSE }
        if edges == 6 || edges == 9 { cursor = CURSOR_RESIZE_NESW }
    }
    wl_cursor_show(cursor, w.scale)
    if over != w.own_frame.over {
        w.own_frame.over = over
        wl_frame_changed(w)
    }
}

// MouseState::click and alternate_click.
fn wl_frame_button(u32 button, bool down, u32 serial, u32 time):void {
    var w = &g_wl_windows[g_wl_frame_over]
    var f = w.own_frame
    if button == WL_BUTTON_RIGHT {
        f.pressed_at = 0
        // Its place is told from the window's own corner, which is below the title bar.
        if down && g_wl_part == WL_PART_HEADER { wl_call4(w.toplevel, 4, g_wl_seat, serial, g_wl_part_x as u32, (g_wl_part_y - WL_HEADER as i32) as u32) }
        return
    }
    if button != WL_BUTTON_LEFT { return }
    if g_wl_part != WL_PART_HEADER {
        if down && w.resizable {
            wl_begin(w.toplevel, 6, 0)
            wl_put(g_wl_seat)
            wl_put(serial)
            wl_put(wl_edges_at(w))
            wl_end()
        }
        return
    }
    if down {
        f.pressed = f.over
        if f.over != WL_BUTTON_NONE { return }
        var twice = f.pressed_at != 0 && time - f.pressed_at < WL_DOUBLE_CLICK_MS as u32
        f.pressed_at = time
        if twice && w.resizable { wl_maximize(w) } else { wl_call2(w.toplevel, 5, g_wl_seat, serial) }
        return
    }
    var pressed = f.pressed
    f.pressed = WL_BUTTON_NONE
    if pressed == WL_BUTTON_NONE || pressed != f.over { return }
    if pressed == WL_BUTTON_CLOSE { wl_push(g_wl_frame_over, PLATFORM_NATIVE_EVENT_CLOSE, 0, 0, 0) }
    if pressed == WL_BUTTON_MAXIMIZE && w.resizable { wl_maximize(w) }
    if pressed == WL_BUTTON_MINIMIZE { wl_call(w.toplevel, 13) }
}

fn wl_maximize(ptr<wl_window_t> w):void {
    if w.maximized { wl_call(w.toplevel, 10) } else { wl_call(w.toplevel, 9) }
}
