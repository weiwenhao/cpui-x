import allocator as ac
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui-render/src/wallpaper/tests.rs: background images, where they show and how they fit
// (render/wallpaper.x, render/wall.x, renderer_t.set_wallpaper and the software renderer's fill).

fn renderer(f32 side, f32 scale, r.color_t background):r.renderer_software_t {
    return r.renderer_software_new(side, side, scale, background)
}

fn pixels_copy(ptr<r.renderer_software_t> rr):vec<u32> {
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, rr.pixels.len())
    var i = 0
    for i < rr.pixels.len() {
        out[i] = rr.pixels[i]
        i += 1
    }
    return out
}

fn same(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

// A 2 × 2 image: red, green, blue and white quarters.
fn quarters():vec<u8> {
    [int; 16] v = [255, 0, 0, 255, 0, 255, 0, 255, 0, 0, 255, 255, 255, 255, 255, 255]
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 16)
    var i = 0
    for i < 16 {
        out[i] = v[i] as u8
        i += 1
    }
    return out
}

fn draw_surfaces(bool declare):vec<u32> {
    var bg = r.color_hex(0x202020)
    var card = r.color_hex(0x404040)
    var other = r.color_hex(0x808080)
    var rgba = quarters()
    var rr = renderer(8.0, 1.0, bg)
    var image = r.wallpaper_new(2, 2, &rgba[0] as anyptr, rgba.len(), 0.5, r.WALLPAPER_FIT_FILL)
    rr.state.set_wallpaper(&image.value)
    var size = rr.state.wallpaper_of().size()
    tk.check(size[0] == 2 && size[1] == 2, 'surfaces: the renderer keeps the image')
    [r.frame_base_rect_t; 1] rects = [r.frame_base_rect_t{rect: r.rect_new(0.0, 0.0, 4.0, 8.0), color: card}]
    if declare { rr.state.base_next_frame(&rects[0], 1) }
    var frame = rr.begin()
    frame.base(&rects[0], 1)
    frame.rect(r.rect_new(6.0, 0.0, 2.0, 2.0), other)
    // A surface in the background color again shows the image.
    frame.surface(r.rect_new(4.0, 6.0, 2.0, 2.0), bg)
    // So do corners trimmed as one.
    frame.round_surface_corners(r.rect_new(0.0, 0.0, 4.0, 8.0), r.corners_all(2.0), bg)
    // A plain fill hides it, whatever its color.
    frame.rect(r.rect_new(6.0, 2.0, 2.0, 2.0), bg)
    rr.end(true)
    return pixels_copy(&rr)
}

// Surfaces show `image × opacity + surface × (1 − opacity)`; other fills draw as usual, in a
// surface's color too, with or without a base declaration.
fn the_wallpaper_shows_under_surfaces_only() {
    var bg = r.color_hex(0x202020)
    var image = draw_surfaces(true)
    tk.check(same(image, draw_surfaces(false)), 'surfaces: the same declared or not')
    // On the card: half red or blue, half the card color.
    tk.check((image[2 * 8 + 2] & 0xffffff) == 0x9f2020 && (image[6 * 8 + 2] & 0xffffff) == 0x20209f, 'surfaces: on the card')
    // On the background, the refilled block included: half green or white.
    tk.check((image[2 * 8 + 5] & 0xffffff) == 0x108f10 && (image[7 * 8 + 7] & 0xffffff) == 0x8f8f8f && (image[7 * 8 + 5] & 0xffffff) == 0x8f8f8f, 'surfaces: on the background')
    tk.check((image[0 * 8 + 6] & 0xffffff) == 0x808080 && (image[3 * 8 + 7] & 0xffffff) == 0x202020, 'surfaces: plain fills hide it')
    // The trimmed corner moves toward the image beneath the background.
    var corner = image[0] & 0xffffff
    tk.check(corner >= 0x8f1010 && corner < 0x9f2020, 'surfaces: the trimmed corner')

    // Opacity 1 leaves the image, 0 the surface; no channel overflows.
    [f32; 2] opacities = [1.0, 0.0]
    [u32; 2] expected = [0xff0000, 0x202020]
    var k = 0
    for k < 2 {
        var rgba = quarters()
        var rr = renderer(8.0, 1.0, bg)
        var wp = r.wallpaper_new(2, 2, &rgba[0] as anyptr, rgba.len(), opacities[k], r.WALLPAPER_FIT_FILL)
        rr.state.set_wallpaper(&wp.value)
        rr.begin()
        rr.end(true)
        tk.check((rr.pixels[0] & 0xffffff) == expected[k], tk.cat('surfaces: opacity case ', tk.itoa(k)))
        k += 1
    }

    // Removing it restores the plain color.
    var rgba = quarters()
    var rr = renderer(8.0, 1.0, bg)
    var wp = r.wallpaper_new(2, 2, &rgba[0] as anyptr, rgba.len(), 0.5, r.WALLPAPER_FIT_FILL)
    rr.state.set_wallpaper(&wp.value)
    rr.state.set_wallpaper(null)
    rr.begin()
    rr.end(true)
    var plain = true
    var i = 0
    for i < rr.pixels.len() {
        if (rr.pixels[i] & 0xffffff) != 0x202020 { plain = false }
        i += 1
    }
    tk.check(plain, 'surfaces: removing it restores the plain color')
}

const FIT_CASE_FIT = 0
const FIT_CASE_PLAIN = 1
const FIT_CASE_FILL = 2

fn draw_fit(int fit, f32 scale, int paint):vec<u32> {
    var bg = r.color_hex(0x202020)
    var card = r.color_hex(0x404040)
    // 2 × 1, opaque: red, then blue.
    [int; 8] v = [255, 0, 0, 255, 0, 0, 255, 255]
    var rgba = vec<u8>.alloc(&ac.heap, 0 as u8, 8)
    var i = 0
    for i < 8 {
        rgba[i] = v[i] as u8
        i += 1
    }
    var rr = renderer(8.0 / scale, scale, bg)
    var image = r.wallpaper_new(2, 1, &rgba[0] as anyptr, rgba.len(), 1.0, fit)
    rr.state.set_wallpaper(&image.value)
    var frame = rr.begin()
    if paint == FIT_CASE_FIT {
        [r.frame_base_rect_t; 1] rects = [r.frame_base_rect_t{rect: r.rect_new(0.0, 0.0, 4.0, 8.0), color: card}]
        frame.base(&rects[0], 1)
        frame.surface(r.rect_new(6.0, 0.0, 2.0, 4.0), bg)
    } else if paint == FIT_CASE_FILL {
        frame.surface(r.rect_new(0.0, 0.0, 2.0, 2.0), bg)
        frame.rect(r.rect_new(2.0, 0.0, 2.0, 2.0), bg)
    }
    rr.end(true)
    tk.check(rr.width == 8 && rr.height == 8, 'fit: an 8 × 8 image')
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, rr.pixels.len())
    i = 0
    for i < rr.pixels.len() {
        out[i] = rr.pixels[i] & 0xffffff
        i += 1
    }
    return out
}

fn the_wallpaper_is_placed_by_its_fit() {
    u32 red = 0xff0000
    u32 blue = 0x0000ff
    // Fit: scaled to 8 × 4, leaving two rows of surface above and below.
    var image = draw_fit(r.WALLPAPER_FIT_FIT, 1.0, FIT_CASE_FIT)
    tk.check(image[1 * 8 + 0] == 0x404040 && image[1 * 8 + 5] == 0x202020 && image[1 * 8 + 7] == 0x202020, 'fit: the band above')
    tk.check(image[2 * 8 + 0] == red && image[5 * 8 + 3] == red && image[2 * 8 + 4] == blue && image[3 * 8 + 7] == blue, 'fit: the image between')
    tk.check(image[6 * 8 + 0] == 0x404040 && image[7 * 8 + 7] == 0x202020, 'fit: the band below')

    // Stretch: fills the canvas, ignoring the aspect ratio.
    image = draw_fit(r.WALLPAPER_FIT_STRETCH, 1.0, FIT_CASE_PLAIN)
    tk.check(image[0] == red && image[3] == red && image[4] == blue && image[63] == blue, 'stretch')

    // Tile: one image pixel per logical pixel, 2 × 2 physical pixels at scale 2.
    image = draw_fit(r.WALLPAPER_FIT_TILE, 2.0, FIT_CASE_PLAIN)
    [u32; 8] row = [red, red, blue, blue, red, red, blue, blue]
    var tiled = true
    var i = 0
    for i < 8 {
        if image[i] != row[i] || image[56 + i] != image[i] { tiled = false }
        i += 1
    }
    tk.check(tiled, 'tile')

    // Fill crops the center of a wider image; floating panels never show it.
    image = draw_fit(r.WALLPAPER_FIT_FILL, 1.0, FIT_CASE_FILL)
    tk.check(image[0] == red && image[2] == 0x202020 && image[4] == blue, 'fill')
}

fn gradient():vec<u8> {
    var rgba = vec<u8>.alloc(&ac.heap, 0 as u8, 16 * 16 * 4)
    var i = 0
    for i < 16 * 16 {
        rgba[i * 4] = i as u8
        rgba[i * 4 + 1] = 90
        rgba[i * 4 + 2] = 200
        rgba[i * 4 + 3] = 255
        i += 1
    }
    return rgba
}

fn paint_white(ptr<r.renderer_software_t> rr, f32 x) {
    var frame = rr.begin()
    frame.rect(r.rect_new(x, 4.0, 3.0, 3.0), r.color_hex(0xffffff))
    rr.end(true)
}

fn damaged_frames_show_the_wallpaper_like_full_ones() {
    var bg = r.color_hex(0x202020)
    var rgba = gradient()
    var rr = renderer(16.0, 1.0, bg)
    var image = r.wallpaper_new(16, 16, &rgba[0] as anyptr, rgba.len(), 0.4, r.WALLPAPER_FIT_FILL)
    rr.state.set_wallpaper(&image.value)
    paint_white(&rr, 2.0)
    rr.state.damage_next_frame(r.rect_new(0.0, 0.0, 8.0, 8.0))
    paint_white(&rr, 4.0)
    var partial = pixels_copy(&rr)

    var full = renderer(16.0, 1.0, bg)
    var image2 = r.wallpaper_new(16, 16, &rgba[0] as anyptr, rgba.len(), 0.4, r.WALLPAPER_FIT_FILL)
    full.state.set_wallpaper(&image2.value)
    paint_white(&full, 4.0)
    tk.check(same(partial, full.pixels), 'damaged: like a full frame')
}

fn main() {
    the_wallpaper_shows_under_surfaces_only()
    the_wallpaper_is_placed_by_its_fit()
    damaged_frames_show_the_wallpaper_like_full_ones()
    tk.report('u_wallpaper')
}
