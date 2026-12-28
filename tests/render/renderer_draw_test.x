import allocator as ac
import cpui.src.font.{font_ui}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn main() {
    var bg = r.color_hex(0x101010)
    var white = r.color_hex(0xffffff)
    var red = r.color_hex(0xff0000)
    var green = r.color_hex(0x00ff00)

    // --- Minimal Renderer::draw into a software snapshot -------------------
    var rr = r.renderer_software_new(32.0, 24.0, 1.0, bg)
    check(rr.width == 32 && rr.height == 24, 'software renderer physical size')
    check(rr.state.is_invalidated(), 'first frame is stale')
    var f = rr.begin()
    check(f.scale_factor() == 1.0 && f.bounds_rect().w == 32.0 && f.bounds_rect().h == 24.0, 'frame bounds/scale')
    check(f.has_glyphs && f.opaque, 'frame wired to glyph cache')
    f.rect(r.rect_new(2.0, 3.0, 10.0, 5.0), red)
    rr.end(true)
    check(!rr.state.is_invalidated(), 'end clears stale')
    check(rr.pixel_at(0, 0) == 0xff101010, 'background filled')
    check(rr.pixel_at(3, 4) == 0xffff0000, 'frame rect drawn over background')
    check(rr.pixel_at(14, 4) == 0xff101010, 'outside the rect stays background')
    var snap = rr.snapshot()
    check(snap.width == 32 && snap.height == 24, 'snapshot dimensions')
    check(snap.pixels[4 * 32 + 3] == 0xffff0000, 'snapshot aliases drawn pixels')
    check(snap.pixels.len() == 32 * 24, 'snapshot vector length')

    // Base declarations are painted by begin and cleared by end.
    var base_rects = vec<r.frame_base_rect_t>.alloc(&ac.heap, r.frame_base_rect_t{}, 0)
    base_rects.push(r.frame_base_rect_t{rect: r.rect_new(0.0, 0.0, 4.0, 3.0), color: green})
    rr.state.base_next_frame(&base_rects[0], 1)
    check(rr.state.base_len() == 1, 'base declaration stored on renderer state')
    f = rr.begin()
    rr.end(true)
    check(rr.pixel_at(1, 1) == 0xff00ff00, 'base rectangle painted at frame start')
    check(rr.state.base_len() == 0, 'base declaration lasts one frame')
    base_rects.deinit()

    // Scaled software canvas: logical bounds and pixels scale together.
    var rs = r.renderer_software_new(10.0, 5.0, 2.0, bg)
    check(rs.width == 20 && rs.height == 10, 'scale 2 buffer size')
    f = rs.begin()
    f.rect(r.rect_new(1.0, 1.0, 2.0, 2.0), white)
    rs.end(true)
    check(rs.pixel_at(2, 2) == 0xffffffff && rs.pixel_at(5, 5) == 0xffffffff, 'scaled rect interior')
    check(rs.pixel_at(1, 1) == 0xff101010, 'scaled rect outside')

    // Transparent canvas keeps alpha and clears to zero.
    var rt = r.renderer_software_new(8.0, 8.0, 1.0, bg)
    rt.state.set_transparent(true)
    f = rt.begin()
    f.rect(r.rect_new(0.0, 0.0, 2.0, 2.0), r.color_hex(0x0000ff).alpha(0.5))
    rt.end(true)
    check(rt.pixel_at(0, 0) >> 24 == 0x80, 'transparent canvas keeps pixel alpha')
    check(rt.pixel_at(5, 5) == 0, 'transparent canvas cleared outside')

    // --- Frame::stroke (round pen) ----------------------------------------
    var rst = r.renderer_software_new(24.0, 16.0, 1.0, bg)
    f = rst.begin()
    [r.stroke_t; 1] line = [r.stroke_line(2.0, 4.0, 20.0, 4.0)]
    f.stroke(&line[0], 1, 2.0, red, f.bounds_rect())
    rst.end(true)
    check(rst.pixel_at(10, 4) == 0xffff0000, 'stroke line interior')
    check(rst.pixel_at(10, 3) == 0xffff0000, 'stroke line upper full row')
    check(rst.pixel_at(10, 2) == 0xff101010, 'stroke line outside above')
    check(rst.pixel_at(10, 5) == 0xff101010, 'stroke line outside below')

    var rsc = r.renderer_software_new(32.0, 16.0, 1.0, bg)
    f = rsc.begin()
    [r.stroke_t; 1] circ = [r.stroke_circle(20.0, 8.0, 4.0)]
    f.stroke(&circ[0], 1, 2.0, red, f.bounds_rect())
    rsc.end(true)
    check(rsc.pixel_at(24, 8) == 0xffe60202, 'stroke circle ring right side (zeno coverage 228)')
    check(rsc.pixel_at(20, 8) == 0xff101010, 'stroke circle hole stays background')

    var rsa = r.renderer_software_new(24.0, 16.0, 1.0, bg)
    f = rsa.begin()
    // Upper half arc (angles pi..2pi in y-down coordinates), round caps.
    [r.stroke_t; 1] arc = [r.stroke_arc(12.0, 8.0, 4.0, 3.1415927, 6.2831855)]
    f.stroke(&arc[0], 1, 2.0, red, f.bounds_rect())
    rsa.end(true)
    check(rsa.pixel_at(12, 4) == 0xffff0000, 'stroke arc top of ring')
    check(rsa.pixel_at(12, 8) == 0xff101010, 'stroke arc center stays background')
    // Bottom of the ring is outside this half arc (only the start/end caps near the sides).
    check(rsa.pixel_at(12, 12) == 0xff101010, 'stroke arc leaves the other half empty')

    // --- Frame::fill_path (NonZero and EvenOdd) ---------------------------
    var rf = r.renderer_software_new(24.0, 24.0, 1.0, bg)
    f = rf.begin()
    var path = r.path_new()
    path.move_to(2.0, 2.0)
    path.line_to(12.0, 2.0)
    path.line_to(12.0, 12.0)
    path.line_to(2.0, 12.0)
    path.close()
    f.fill_path(path, r.FILL_RULE_NON_ZERO, red, f.bounds_rect())
    rf.end(true)
    check(rf.pixel_at(5, 5) == 0xffff0000, 'fill_path square interior')
    check(rf.pixel_at(1, 5) == 0xff101010, 'fill_path outside')
    check(path.verbs.len() > 0, 'path kept after fill')
    path.verbs.deinit()
    path.points.deinit()

    var rfe = r.renderer_software_new(24.0, 24.0, 1.0, bg)
    f = rfe.begin()
    var hole = r.path_new()
    hole.move_to(2.0, 2.0)
    hole.line_to(16.0, 2.0)
    hole.line_to(16.0, 16.0)
    hole.line_to(2.0, 16.0)
    hole.close()
    hole.move_to(6.0, 6.0)
    hole.line_to(12.0, 6.0)
    hole.line_to(12.0, 12.0)
    hole.line_to(6.0, 12.0)
    hole.close()
    f.fill_path(hole, r.FILL_RULE_EVEN_ODD, red, f.bounds_rect())
    rfe.end(true)
    check(rfe.pixel_at(4, 4) == 0xffff0000, 'even-odd outer ring filled')
    check(rfe.pixel_at(9, 9) == 0xff101010, 'even-odd inner square hole')

    // --- Frame::stroke_path -------------------------------------------------
    var rsp = r.renderer_software_new(24.0, 24.0, 1.0, bg)
    f = rsp.begin()
    var open = r.path_new()
    open.move_to(2.0, 12.0)
    open.line_to(20.0, 12.0)
    var style = r.stroke_style_new(2.0)
    f.stroke_path(open, style, red, f.bounds_rect())
    rsp.end(true)
    check(rsp.pixel_at(10, 12) == 0xffff0000, 'stroke_path line interior')
    check(rsp.pixel_at(10, 10) == 0xff101010, 'stroke_path outside')
    open.verbs.deinit()
    open.points.deinit()

    // Existing frame_new frame still fills rectangles (regression guard).
    [u32; 16] px = [0,0,0,0, 0,0,0,0, 0,0,0,0, 0,0,0,0]
    var plain = r.frame_new(&px[0], 16, 4, 4, 4, 1.0, r.rect_new(0.0, 0.0, 4.0, 4.0), 0xff000000)
    plain.rect(r.rect_new(0.0, 0.0, 4.0, 4.0), white)
    check(px[0] == 0xffffffff, 'frame_new still fills without a glyph cache')
    check(plain.text(font_ui(8.0), 0.0, 8.0, 'A', white, plain.bounds_rect()) == 0.0, 'frame without glyphs text is a no-op')

    println('renderer_draw tests:', g_pass, 'passed,', g_fail, 'failed')
}
