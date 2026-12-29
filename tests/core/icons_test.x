import allocator as ac
import libc
import cpui.src.icons

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 as f32 { d = -d }
    return d < 0.001 as f32
}

fn count_occ(string hay, string needle):int {
    var n = 0
    if needle.len() == 0 { return 0 }
    var i = 0
    for i + needle.len() <= hay.len() {
        var j = 0
        var same = true
        for j < needle.len() {
            if hay[i + j] != needle[j] { same = false; break }
            j += 1
        }
        if same { n += 1; i += needle.len() - 1 }
        i += 1
    }
    return n
}

fn has_sub(string hay, string needle):bool { return count_occ(hay, needle) > 0 }

fn starts_with_s(string hay, string prefix):bool {
    if prefix.len() > hay.len() { return false }
    var i = 0
    for i < prefix.len() {
        if hay[i] != prefix[i] { return false }
        i += 1
    }
    return true
}

fn ends_with_s(string hay, string suffix):bool {
    if suffix.len() > hay.len() { return false }
    var off = hay.len() - suffix.len()
    var i = 0
    for i < suffix.len() {
        if hay[off + i] != suffix[i] { return false }
        i += 1
    }
    return true
}

fn main() {
    check(icons.icon_count() == 297, '297 icon names')
    check(icons.icon_category_count() == 17, '17 categories')
    check(icons.icon_name(0) == 'AlarmClock' && icons.icon_name(296) == 'ZoomOut', 'alphabetical first/last')
    check(icons.icon_by_name('Folder') == icons.ICON_FOLDER, 'by_name Folder')
    check(icons.icon_by_name('Nope') == -1, 'by_name unknown -1')
    var found = 0
    for var id = 0; id < icons.icon_count(); id += 1 {
        if icons.icon_by_name(icons.icon_name(id)) == id { found += 1 }
    }
    check(found == icons.icon_count() && icons.icon_by_name('') == -1 && icons.icon_by_name('Zz') == -1, 'by_name finds all')
    check(icons.icon_category(icons.ICON_FOLDER) == icons.CATEGORY_FILES, 'Folder category Files')
    check(icons.icon_category_name(icons.CATEGORY_FILES) == 'Files and folders', 'category display name')
    check(icons.icon_category_name(icons.CATEGORY_ACCOUNT) == 'Account and security', 'account category name')
    check(icons.icon_category_size(icons.CATEGORY_FILES) > 0, 'category has icons')
    check(icons.icon_doc(icons.ICON_FOLDER) == 'A folder.', 'doc text')
    var kws = vec<string>.alloc(&ac.heap, '', 0)
    var n = icons.icon_keywords_into(icons.ICON_TRASH, &kws)
    check(n > 0 && kws.len() == n, 'Trash keywords count')
    var hit = false
    var i = 0
    for i < kws.len() {
        if kws[i] == 'delete' { hit = true }
        i += 1
    }
    check(hit, 'Trash has delete keyword')
    check(icons.icon_matches(icons.ICON_TRASH, 'DELETE'), 'icon search keyword case-insensitive')
    check(icons.icon_matches(icons.ICON_FOLDER, 'fold'), 'icon search name substring')
    check(!icons.icon_matches(icons.ICON_FOLDER, 'zzz'), 'icon search miss')

    var shapes = icons.icon_shapes(icons.ICON_CLOSE)
    check(shapes.len() == 2, 'Close has 2 shapes')
    check(shapes[0].kind == icons.ICON_SHAPE_LINE && shapes[0].ax == 6.0 && shapes[0].ay == 6.0 && shapes[0].bx == 18.0 && shapes[0].by == 18.0, 'Close line 1')
    check(shapes[1].ax == 18.0 && shapes[1].ay == 6.0 && shapes[1].bx == 6.0 && shapes[1].by == 18.0, 'Close line 2')
    var folder = icons.icon_shapes(icons.ICON_FOLDER)
    check(folder.len() > 2, 'Folder has shapes')
    var missing = icons.icon_shapes(-1)
    check(missing.len() == 0, 'unknown icon no shapes')
    var total = 0
    var empty = 0
    var arcs_bad = 0
    var id = 0
    for id < icons.icon_count() {
        var sh = icons.icon_shapes(id)
        if sh.len() == 0 { empty += 1 }
        total += sh.len()
        var k = 0
        for k < sh.len() {
            if sh[k].kind == icons.ICON_SHAPE_ARC && sh[k].end <= sh[k].start { arcs_bad += 1 }
            k += 1
        }
        id += 1
    }
    check(empty == 0, 'every icon has shapes')
    check(total == 2359, 'total shape count 2359')
    check(arcs_bad == 0, 'all arcs run clockwise')

    // Shapes stay inside the 24x24 grid (arcs sampled at quarters like the
    // reference tests).
    var bad_grid = 0
    var gi = 0
    for gi < icons.icon_count() {
        var gsh = icons.icon_shapes(gi)
        var k = 0
        for k < gsh.len() {
            var sh = gsh[k]
            if sh.kind == icons.ICON_SHAPE_LINE {
                if sh.ax < 0.0 || sh.ax > 24.0 || sh.ay < 0.0 || sh.ay > 24.0 || sh.bx < 0.0 || sh.bx > 24.0 || sh.by < 0.0 || sh.by > 24.0 { bad_grid += 1 }
            } else {
                if sh.kind == icons.ICON_SHAPE_CIRCLE {
                    if sh.ax - sh.radius < 0.0 || sh.ay - sh.radius < 0.0 || sh.ax + sh.radius > 24.0 || sh.ay + sh.radius > 24.0 { bad_grid += 1 }
                } else {
                    var t = 0
                    for t < 5 {
                        var deg = sh.start + (sh.end - sh.start) * (t as f32) / 4.0
                        var ang = deg * (3.141592653589793 as f32 / 180.0 as f32)
                        var px = sh.ax + sh.radius * libc.cosf(ang)
                        var py = sh.ay + sh.radius * libc.sinf(ang)
                        if px < -0.001 || px > 24.001 || py < -0.001 || py > 24.001 { bad_grid += 1 }
                        t += 1
                    }
                }
            }
            k += 1
        }
        gi += 1
    }
    check(bad_grid == 0, 'all shapes inside grid')

    // Rounding helpers match floor/ceil/round (halves away from zero).
    var round_bad = 0
    var ri = -400
    for ri <= 400 {
        var rv = (ri as f32) / 8.0
        if icons.icon_floor_px(rv) != libc.floorf(rv) { round_bad += 1 }
        if icons.icon_ceil_px(rv) != libc.ceilf(rv) { round_bad += 1 }
        if icons.icon_round_px(rv) != libc.roundf(rv) { round_bad += 1 }
        ri += 1
    }
    check(round_bad == 0, 'Pixels floor/ceil/round parity')

    // IconName::placement: Minus's horizontal line keeps an edge on a pixel.
    var place_bad = 0
    var side = 12
    for side <= 32 {
        var sf = side as f32
        var widths = vec<f32>.alloc(&ac.heap, 0.0, 2)
        widths[0] = icons.ICON_STROKE_WIDTH * sf / icons.ICON_GRID
        widths[1] = 1.25
        var wi = 0
        for wi < 2 {
            var pl = icons.icon_placement_t{}
            if !icons.icon_placement(icons.ICON_MINUS, sf, widths[wi], &pl) { place_bad += 1 }
            var y = pl.offset_y + 12.0 * pl.side / icons.ICON_GRID
            var e0 = y - widths[wi] / 2.0
            var e1 = y + widths[wi] / 2.0
            var w0 = e0 - libc.roundf(e0)
            if w0 < 0.0 { w0 = -w0 }
            var w1 = e1 - libc.roundf(e1)
            if w1 < 0.0 { w1 = -w1 }
            if w0 >= 0.001 && w1 >= 0.001 { place_bad += 1 }
            wi += 1
        }
        widths.deinit()
        side += 1
    }
    check(place_bad == 0, 'Minus placement keeps line edge whole-pixel')
    var all_valid = true
    var pi = 0
    for pi < icons.icon_count() {
        var p24 = icons.icon_placement_t{}
        if !icons.icon_placement(pi, 24.0, 2.0, &p24) { all_valid = false }
        if !(p24.side >= 23.0 && p24.side <= 25.0) { all_valid = false }
        pi += 1
    }
    check(all_valid, 'all icons have valid placement near requested side')
    var badpl = icons.icon_placement_t{}
    check(!icons.icon_placement(-1, 24.0, 2.0, &badpl), 'unknown icon placement false')

    // SVG output: element per shape, exact header/footer, number formatting.
    var close_svg = icons.icon_svg(icons.ICON_CLOSE)
    check(starts_with_s(close_svg, '<svg xmlns="http://www.w3.org/2000/svg"'), 'svg starts with header')
    check(ends_with_s(close_svg, '</svg>'), 'svg ends with footer')
    check(has_sub(close_svg, 'viewBox="0 0 24 24"'), 'svg viewBox')
    check(has_sub(close_svg, '<line x1="6" y1="6" x2="18" y2="18"/>'), 'svg number formatting and line')
    check(count_occ(close_svg, '<line') == 2, 'Close svg 2 lines')
    var clock_svg = icons.icon_svg(icons.ICON_CLOCK)
    check(has_sub(clock_svg, '<circle cx="12" cy="12" r="9"/>'), 'Clock circle svg')
    check(has_sub(clock_svg, '<line x1="12" y1="7" x2="12" y2="12"/>'), 'Clock polyline stroke svg')
    var svg_bad = 0
    var si = 0
    for si < icons.icon_count() {
        var svg = icons.icon_svg(si)
        var shapes_i = icons.icon_shapes(si)
        var elements = count_occ(svg, '<line') + count_occ(svg, '<circle') + count_occ(svg, '<path')
        if elements != shapes_i.len() { svg_bad += 1 }
        if !ends_with_s(svg, '</svg>') { svg_bad += 1 }
        si += 1
    }
    check(svg_bad == 0, 'every svg has one element per shape')
    println('icons tests:', g_pass, 'passed,', g_fail, 'failed')
}
