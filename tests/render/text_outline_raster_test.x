import allocator as ac
import cpui.src.font.{
    RASTER_GRAYSCALE, RASTER_MONOCHROME, outline_close, outline_command_t, outline_cubic, outline_glyph_make,
    outline_glyph_t, outline_line, outline_move, outline_quad,
}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn near(f32 a, f32 b, f32 eps):bool { var d = a - b; if d < 0.0 { d = -d }; return d < eps }
fn near2(f32 a, f32 b):bool { return near(a, b, 0.001) }

fn sum_sprite(r.glyph_sprite_t s):int {
    var total = 0
    var i = 0
    for i < s.data.len() {
        total += s.data[i] as int
        i += 1
    }
    return total
}

fn sprite_of(r.glyph_kept_t s):r.glyph_sprite_t {
    var data = vec<u8>.alloc(&ac.heap, 0, s.size as int)
    for i in 0..data.len() { data[i] = *((s.data as int + i) as anyptr as ptr<u8>) }
    return r.glyph_sprite_t{width: s.width, height: s.height, left: s.left, top: s.top, format: s.format as int, data: data}
}

fn partial_count(r.glyph_sprite_t s):int {
    var n = 0
    var i = 0
    for i < s.data.len() {
        var v = s.data[i] as int
        if v > 0 && v < 255 { n += 1 }
        i += 1
    }
    return n
}

fn em_rect(f32 x0, f32 y0, f32 x1, f32 y1):outline_glyph_t {
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 5)
    cmds[0] = outline_move(x0, y0)
    cmds[1] = outline_line(x1, y0)
    cmds[2] = outline_line(x1, y1)
    cmds[3] = outline_line(x0, y1)
    cmds[4] = outline_close()
    return outline_glyph_make(cmds, 1.0)
}

fn em_triangle():outline_glyph_t {
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 4)
    cmds[0] = outline_move(0.0, 0.0)
    cmds[1] = outline_line(1.0, 0.0)
    cmds[2] = outline_line(0.0, -1.0)
    cmds[3] = outline_close()
    return outline_glyph_make(cmds, 1.0)
}

fn em_quad_arch():outline_glyph_t {
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 3)
    cmds[0] = outline_move(0.0, 0.0)
    cmds[1] = outline_quad(0.5, -1.0, 1.0, 0.0)
    cmds[2] = outline_close()
    return outline_glyph_make(cmds, 1.0)
}

fn em_cubic_arch():outline_glyph_t {
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 3)
    cmds[0] = outline_move(0.0, 0.0)
    cmds[1] = outline_cubic(0.0, -1.0, 1.0, -1.0, 1.0, 0.0)
    cmds[2] = outline_close()
    return outline_glyph_make(cmds, 1.0)
}

fn main() {
    // ---------- flattening and bounds ----------
    var sq = em_rect(0.0, -1.0, 1.0, 0.0)
    var p10 = r.outline_raster_params_default(10.0)
    check(r.outline_raster_params_default(10.0).supersample == 4 && r.OUTLINE_RASTER_OK == 1 && r.OUTLINE_RASTER_EMPTY == 0, 'raster defaults and status tags')

    // interior full coverage: 1em x 1em at 10px -> 10x10, all 255
    var rr = r.outline_rasterize(sq, p10)
    check(rr.status == r.OUTLINE_RASTER_OK && rr.sprite.width == 10 && rr.sprite.height == 10 && rr.sprite.left == 0 && rr.sprite.top == 10, 'square bounds and placement 10x10 at 10px')
    check(rr.sprite.data.len() == 100 && sum_sprite(rr.sprite) == 25500, 'square fully covered: 100 px * 255')
    check(rr.sprite.format == r.GLYPH_FORMAT_COVERAGE && rr.sprite.data[0] == 255 && rr.sprite.data[99] == 255, 'coverage format and corner pixels opaque')

    // quarter-pixel sizes
    var p2 = r.outline_raster_params_default(2.5)
    var sq25 = r.outline_rasterize(sq, p2)
    check(sq25.status == r.OUTLINE_RASTER_OK && sq25.sprite.width == 3 && sq25.sprite.height == 3 && sq25.sprite.top == 3, '2.5px square rounds bounds up to 3x3')
    check(partial_count(sq25.sprite) > 0, 'fractional pixel size produces antialiased partial coverage')

    // ---------- antialiased diagonal (non-zero winding) ----------
    var tri = em_triangle()
    var tr = r.outline_rasterize(tri, p10)
    check(tr.status == r.OUTLINE_RASTER_OK && tr.sprite.width == 10 && tr.sprite.height == 10, 'triangle bounds 10x10')
    var tsum = sum_sprite(tr.sprite)
    check(tsum > 45 * 255 && tsum < 55 * 255, 'triangle coverage integrates to ~area 50 px^2')
    check(tr.sprite.data[0] > 0 && tr.sprite.data[0] < 255, 'diagonal top-left pixel has partial coverage')
    check(tr.sprite.data[81] == 255, 'interior pixel fully covered')
    check(partial_count(tr.sprite) > 0, 'triangle has antialiased edge pixels')
    var p1 = r.outline_raster_params_default(10.0)
    p1.supersample = 1
    var tr1 = r.outline_rasterize(tri, p1)
    check(tr1.status == r.OUTLINE_RASTER_OK && partial_count(tr1.sprite) == partial_count(tr.sprite) && sum_sprite(tr1.sprite) == tsum, 'analytic fill ignores legacy supersample factor (1)')
    var p8 = r.outline_raster_params_default(10.0)
    p8.supersample = 8
    var tr8 = r.outline_rasterize(tri, p8)
    var tsum8 = sum_sprite(tr8.sprite)
    check(tr8.status == r.OUTLINE_RASTER_OK && tsum8 == tsum && partial_count(tr8.sprite) == partial_count(tr.sprite), 'analytic fill ignores legacy supersample factor (8) and integrates area 50')

    // ---------- quadratic and cubic curve flattening ----------
    var quad = em_quad_arch()
    var qr = r.outline_rasterize(quad, p10)
    check(qr.status == r.OUTLINE_RASTER_OK && qr.sprite.width == 10 && qr.sprite.height == 10 && qr.sprite.top == 10, 'quadratic arch bounds include zeno control point (10x10)')
    var qsum = sum_sprite(qr.sprite)
    check(qsum > 26 * 255 && qsum < 41 * 255, 'quadratic arch coverage integrates to ~33.33 px^2')
    check(partial_count(qr.sprite) > 0, 'quadratic curve edges are antialiased')
    var cubic = em_cubic_arch()
    var cr = r.outline_rasterize(cubic, p10)
    check(cr.status == r.OUTLINE_RASTER_OK && cr.sprite.width == 10 && cr.sprite.height == 10 && cr.sprite.top == 10, 'cubic arch bounds include zeno control points (10x10)')
    var csum = sum_sprite(cr.sprite)
    check(csum > 53 * 255 && csum < 67 * 255, 'cubic arch coverage integrates to ~60 px^2')

    // ---------- subpixel x offset ----------
    var half = em_rect(0.0, -1.0, 0.5, 0.0)
    var h0 = r.outline_rasterize(half, p10)
    check(h0.status == r.OUTLINE_RASTER_OK && h0.sprite.width == 5 && h0.sprite.height == 10 && h0.sprite.left == 0 && h0.sprite.data[0] == 255, 'half-width square aligns to 5x10 full coverage')
    var psub = r.outline_raster_params_default(10.0)
    psub.subpixel = 2
    var hs = r.outline_rasterize(half, psub)
    check(hs.status == r.OUTLINE_RASTER_OK && hs.sprite.width == 6 && hs.sprite.left == 0 && hs.sprite.height == 10, 'subpixel=2 shifts x by 0.5px, widening bounds to 6')
    // Filled y up as zeno's Origin::BottomLeft does for cpui: this contour then
    // winds counter-clockwise, whose half pixels zeno rounds to 128 (127 the
    // other way round).
    check(hs.sprite.data[0] == 128 && hs.sprite.data[9 * 6 + 5] == 128 && hs.sprite.data[2] == 255, 'subpixel shift gives analytic half coverage at both new edges and full inside')
    var hs_sum = sum_sprite(hs.sprite)
    check(hs_sum > 50 * 255 - 100 && hs_sum < 50 * 255 + 100, 'subpixel shift preserves total coverage within rounding')

    // ---------- oblique shear, squeeze and fit ----------
    var po = r.outline_raster_params_default(10.0)
    po.oblique = true
    var ho = r.outline_rasterize(half, po)
    check(ho.status == r.OUTLINE_RASTER_OK && ho.sprite.width == 7 && ho.sprite.height == 10 && ho.sprite.top == 10 && ho.sprite.left == 0, 'oblique shear widens bounds to 7 and keeps top 10')
    check(sum_sprite(ho.sprite) > 45 * 255 && sum_sprite(ho.sprite) < 55 * 255, 'oblique shear preserves area ~50')
    var psq = r.outline_raster_params_default(10.0)
    psq.squeeze = 8
    var sqz = r.outline_rasterize(sq, psq)
    check(sqz.status == r.OUTLINE_RASTER_OK && sqz.sprite.width == 5 && sqz.sprite.height == 10, 'squeeze=8 halves 10px width to 5')
    check(sum_sprite(sqz.sprite) > 45 * 255 && sum_sprite(sqz.sprite) < 55 * 255, 'squeeze halves area to ~50')
    var pfit = r.outline_raster_params_default(10.0)
    pfit.fit = 10
    pfit.advance_px = 20.0
    var fitr = r.outline_rasterize(sq, pfit)
    check(fitr.status == r.OUTLINE_RASTER_OK && fitr.sprite.width == 5 && fitr.sprite.height == 10, 'fit=10 over advance 20 scales width to 5')
    var pfit0 = r.outline_raster_params_default(10.0)
    pfit0.fit = 0
    pfit0.advance_px = 20.0
    var fit0 = r.outline_rasterize(sq, pfit0)
    check(fit0.status == r.OUTLINE_RASTER_OK && fit0.sprite.width == 10, 'fit=0 ignores advance and keeps natural width')

    // ---------- synthesized emboldening (fill + stroke max merge) ----------
    var thin = em_rect(0.0, -1.0, 0.4, 0.0)
    var tn = r.outline_rasterize(thin, p10)
    check(tn.status == r.OUTLINE_RASTER_OK && tn.sprite.width == 4 && tn.sprite.height == 10, 'thin square 4x10')
    var pw = r.outline_raster_params_default(10.0)
    pw.widen = 12
    var tw = r.outline_rasterize(thin, pw)
    check(tw.status == r.OUTLINE_RASTER_OK && tw.sprite.width > 4 && tw.sprite.height >= 10, 'widen expands mask bounds')
    check(sum_sprite(tw.sprite) > sum_sprite(tn.sprite) + sum_sprite(tn.sprite) / 10, 'widen increases covered area')
    var pw0 = r.outline_raster_params_default(10.0)
    pw0.widen = 0
    var tw0 = r.outline_rasterize(thin, pw0)
    check(sum_sprite(tw0.sprite) == sum_sprite(tn.sprite) && tw0.sprite.width == 4, 'widen=0 leaves fill unchanged')

    // ---------- edges moved outwards ----------
    var pg = r.outline_raster_params_default(10.0)
    pg.grow = 0.25
    var tg = r.outline_rasterize(thin, pg)
    // 4.5 x 10.5 pixels, each side a quarter further out than its pixels go.
    var grown = sum_sprite(tg.sprite)
    check(tg.sprite.width == 6 && tg.sprite.height == 12 && grown > 11900 && grown < 12150, 'grow moves each edge out by a part of a pixel')
    var half_thin = em_rect(0.05, -1.0, 0.45, 0.0)
    check(sum_sprite(r.outline_rasterize(half_thin, pg).sprite) > 11900 && sum_sprite(r.outline_rasterize(half_thin, pg).sprite) < 12150, 'and as far where they are in the middle of pixels')
    check(r.font_smoothing(true, 26.0) > r.font_smoothing(false, 26.0), 'light ink grows more than dark ink')

    // ---------- degenerate / empty ----------
    var no_cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    var nog = outline_glyph_make(no_cmds, 1.0)
    var er = r.outline_rasterize(nog, p10)
    check(er.status == r.OUTLINE_RASTER_EMPTY && er.sprite.width == 0 && er.sprite.height == 0 && er.sprite.data.len() == 0, 'empty outline -> EMPTY with zero sprite')
    var pzero = r.outline_raster_params_default(0.0)
    var zr = r.outline_rasterize(sq, pzero)
    check(zr.status == r.OUTLINE_RASTER_EMPTY, 'zero size -> EMPTY')
    var moveonly_cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 1)
    moveonly_cmds[0] = outline_move(0.0, 0.0)
    var moveonly = outline_glyph_make(moveonly_cmds, 1.0)
    var mr = r.outline_rasterize(moveonly, p10)
    check(mr.status == r.OUTLINE_RASTER_EMPTY, 'single MoveTo -> EMPTY')
    var line_cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 2)
    line_cmds[0] = outline_move(0.0, 0.0)
    line_cmds[1] = outline_line(1.0, 0.0)
    var lineonly = outline_glyph_make(line_cmds, 1.0)
    var lr = r.outline_rasterize(lineonly, p10)
    check(lr.status == r.OUTLINE_RASTER_EMPTY, 'zero-height closed line -> EMPTY')

    // unclosed subpaths are implicitly closed (triangle without Close)
    var open_cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 3)
    open_cmds[0] = outline_move(0.0, 0.0)
    open_cmds[1] = outline_line(1.0, 0.0)
    open_cmds[2] = outline_line(0.0, -1.0)
    var open_tri = outline_glyph_make(open_cmds, 1.0)
    var otr = r.outline_rasterize(open_tri, p10)
    check(otr.status == r.OUTLINE_RASTER_OK && sum_sprite(otr.sprite) == tsum, 'unclosed triangle auto-closes to same coverage')

    // ---------- ink extents -> blank classification -> squeeze ----------
    var ib = r.outline_ink_x_bounds(half)
    check(near2(ib[0], 0.0) && near2(ib[1], 0.5), 'outline_ink_x_bounds returns em x extents')
    // Exact curve extrema (not flattened sample bounds): quadratic control
    // x=-0.25 gives interior minimum x=-1/24; cubic controls x=-0.5 give
    // interior minimum x=-0.2990381057 at t=0.3660254.
    var qic = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 3)
    qic[0] = outline_move(0.0, 0.0)
    qic[1] = outline_quad(-0.25, -1.0, 1.0, 0.0)
    qic[2] = outline_close()
    var qig = outline_glyph_make(qic, 1.0)
    var qib = r.outline_ink_x_bounds(qig)
    check(near2(qib[0], -0.0416667) && near2(qib[1], 1.0), 'exact quadratic x minimum at derivative root')
    var cic = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 3)
    cic[0] = outline_move(0.0, 0.0)
    cic[1] = outline_cubic(-0.5, -1.0, -0.5, -1.0, 1.0, 0.0)
    cic[2] = outline_close()
    var cig = outline_glyph_make(cic, 1.0)
    var cib = r.outline_ink_x_bounds(cig)
    check(near2(cib[0], -0.2990381) && near2(cib[1], 1.0), 'exact cubic x minimum at quadratic derivative root')

    // ---------- glyph cache integration: outline -> sprite cache ----------
    var gcr = r.glyph_cache_new(false)
    var key = r.glyph_key_t{slot: 1, glyph: 65, size: 40, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_GRAYSCALE, hinted: false}
    var stored = gcr.store_outline_glyph(key, 0, tri, 10.0, 10.0, 4)
    if stored.ok {
        var gammal = r.text_gamma_table_dark(false)
        var gamma_ok = stored.value.width == 10 && stored.value.height == 10 && (stored.value.size as int) == tr.sprite.data.len()
        if gamma_ok {
            var gk = 0
            for gk < (stored.value.size as int) {
                if sprite_of(stored.value).data[gk] != gammal[tr.sprite.data[gk] as int] { gamma_ok = false }
                gk += 1
            }
        }
        check(gamma_ok, 'store_outline_glyph maps coverage through CPUI light gamma table')
        gammal.deinit()
    } else {
        check(false, 'store_outline_glyph caches visible coverage sprite')
    }
    var stored_cached = gcr.store_outline_glyph(key, 0, sq, 99.0, 99.0, 1)
    if stored_cached.ok {
        check(stored_cached.value.width == 10 && sum_sprite(sprite_of(stored_cached.value)) == sum_sprite(sprite_of(stored.value)), 'store_outline_glyph returns cached sprite without re-rasterizing')
    } else {
        check(false, 'store_outline_glyph returns cached sprite without re-rasterizing')
    }
    var keym = r.glyph_key_t{slot: 1, glyph: 66, size: 40, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_MONOCHROME, hinted: false}
    var storedm = gcr.store_outline_glyph(keym, 0, tri, 10.0, 10.0, 4)
    if storedm.ok {
        var mono_partial = partial_count(sprite_of(storedm.value))
        check(mono_partial == 0 && sum_sprite(sprite_of(storedm.value)) > 0 && sprite_of(storedm.value).data[81] == 255, 'monochrome key thresholds coverage to 0/255')
    } else {
        check(false, 'monochrome key thresholds coverage to 0/255')
    }
    var keybad = r.glyph_key_t{slot: 1, glyph: 67, size: 40, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 0, dark: false, raster: RASTER_GRAYSCALE, hinted: false}
    var storedbad = gcr.store_outline_glyph(keybad, 0, nog, 10.0, 10.0, 4)
    var cached_bad = gcr.glyph_cached(keybad, 0)
    var storedbad2 = gcr.store_outline_glyph(keybad, 0, sq, 10.0, 10.0, 4)
    if storedbad.ok || !cached_bad || storedbad2.ok {
        check(false, 'failed outline rasterization is cached as an empty sprite and not retried')
    } else {
        check(gcr.lookup_glyph(keybad, 0).ok == false, 'failed outline rasterization is cached as an empty sprite and not retried')
    }
    var keyfit = r.glyph_key_t{slot: 1, glyph: 68, size: 40, subpixel: 0, oblique: false, widen: 0, squeeze: 0, fit: 10, dark: false, raster: RASTER_GRAYSCALE, hinted: false}
    var fitstored = gcr.store_outline_glyph(keyfit, 0, sq, 10.0, 20.0, 4)
    if fitstored.ok {
        check(fitstored.value.width == 5 && fitstored.value.height == 10, 'store_outline_glyph applies key.fit width scaling')
    } else {
        check(false, 'store_outline_glyph applies key.fit width scaling')
    }

    println('text_outline_raster tests:', g_pass, 'passed,', g_fail, 'failed')
}
