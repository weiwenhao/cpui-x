import cpui.src.font.{TEXT_DIRECTION_LTR, TEXT_DIRECTION_RTL, font_style_t}
import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(r.text_tab_stop(0.0, 10.0) == 40.0, 'tab stop from 0 to first stop')
    check(r.text_tab_stop(39.0, 10.0) == 80.0, 'tab past half digit snaps to following stop')
    check(r.text_tab_stop(40.0, 10.0) == 80.0, 'tab at stop goes to next')
    check(r.text_tab_stop(41.0, 10.0) == 80.0, 'tab after stop')
    check(r.text_tab_stop(25.0, 10.0) == 40.0, 'tab past half digit picks next stop')
    check(r.text_tab_stop(24.0, 10.0) == 40.0, 'tab at half digit threshold')
    check(r.text_tab_stop(7.0, 0.0) == 7.0, 'zero digit leaves x')
    var c = r.text_cluster_t{start: 0, end: 1, x: 1.0, width: 2.0, rtl: false}
    var g = r.line_glyph_t{slot: 1, id: 2, x: 3.0, y: 4.0, base: 65}
    var cut = r.line_cut_t{cluster_start: 0, cluster_end: 1, glyph_start: 0, glyph_end: 1, start: 0.0, end: 2.0}
    check(c.width == 2.0 && g.id == 2 && g.base == 65 && cut.end == 2.0, 'line cluster/glyph/cut structs')
    var style = font_style_t{}
    check(r.text_is_complex('abc') && r.text_is_complex('é'), 'is_complex ASCII/Latin + combining')
    check(!r.text_is_complex('你好') && !r.text_is_complex('123'), 'is_complex CJK/digits false')
    check(r.text_is_complex('é'), 'is_complex plain string with combining mark')
    check(r.text_needs_shaping('abc', style), 'needs_shaping ASCII letters')
    check(!r.text_needs_shaping('你好', style), 'needs_shaping CJK false')
    var tabular = font_style_t{tabular: true}
    check(r.text_needs_shaping('123', tabular) && !r.text_needs_shaping('123', style), 'needs_shaping tabular digits')
    check(r.text_needs_shaping('a	b', style), 'needs_shaping tab')
    check(r.text_needs_line('', style, TEXT_DIRECTION_LTR) == false, 'needs_line empty false')
    check(r.text_needs_line('abc', style, TEXT_DIRECTION_RTL), 'needs_line rtl true')
    var spaced = font_style_t{spacing: 1.0}
    check(r.text_needs_line('abc', spaced, TEXT_DIRECTION_LTR), 'needs_line spacing')
    var sl = r.shaped_line_new(TEXT_DIRECTION_LTR)
    sl.width = 30.0
    sl.clusters.push(r.line_cluster_t{start: 0, end: 2, x: 0.0, w: 10.0, rtl: false, pen: 0.0, glyph: 0})
    sl.clusters.push(r.line_cluster_t{start: 2, end: 4, x: 10.0, w: 20.0, rtl: false, pen: 10.0, glyph: 1})
    sl.glyphs.push(r.line_glyph_t{slot: 0, id: 1, x: 0.0, y: 0.0, base: 65})
    sl.glyphs.push(r.line_glyph_t{slot: 0, id: 2, x: 10.0, y: 0.0, base: 66})
    var cut0 = sl.cut(0, 4)
    check(cut0.cluster_start == 0 && cut0.cluster_end == 2 && cut0.start == 0.0 && cut0.end == 30.0, 'ShapedLine cut whole line')
    var cut1 = sl.cut(1, 3)
    check(cut1.cluster_start == 1 && cut1.cluster_end == 2 && cut1.glyph_start == 1 && cut1.glyph_end == 2 && cut1.start == 10.0, 'ShapedLine cut partition starts at cluster containing range start after it')
    sl.clusters.deinit(); sl.glyphs.deinit()
    var ls = r.shaped_line_new(TEXT_DIRECTION_LTR); ls.width = 30.0
    ls.clusters.push(r.line_cluster_t{start: 0, end: 2, x: 0.0, w: 10.0, rtl: false, pen: 0.0, glyph: 0})
    ls.clusters.push(r.line_cluster_t{start: 2, end: 4, x: 10.0, w: 20.0, rtl: false, pen: 10.0, glyph: 1})
    check(r.shaped_line_edge('abcd', ls.clusters[0], 1) == 5.0, 'edge midpoint')
    var rc = r.line_cluster_t{start: 2, end: 4, x: 10.0, w: 20.0, rtl: true, pen: 10.0, glyph: 1}
    check(r.shaped_line_edge('abcd', ls.clusters[1], 2) == 10.0 && r.shaped_line_edge('abcd', ls.clusters[1], 4) == 30.0, 'edges of a whole cluster')
    check(r.shaped_line_edge('abcd', ls.clusters[1], 0) == 10.0 && r.shaped_line_edge('abcd', ls.clusters[1], 9) == 30.0, 'edges past a cluster stay at it')
    check(r.shaped_line_edge('abcd', rc, 2) == 30.0 && r.shaped_line_edge('abcd', rc, 3) == 20.0 && r.shaped_line_edge('abcd', rc, 4) == 10.0, 'edges of a right-to-left cluster')
    check(ls.caret_x('abcd', 1) == 5.0 && ls.caret_x('abcd', 0) == 0.0, 'caret_x cluster midpoint/start')
    check(ls.index_at('abcd', 5.0) == 1 && ls.index_at('abcd', 20.0) == 3 && ls.index_at('abcd', 25.0) == 4, 'index_at nearest unit rounds half up')
    check(ls.index_at('abcd', 50.0) == 4, 'index_at after end clamps to end')
    var sp = ls.spans('abcd', 1, 3)
    check(sp.len() == 1 && sp[0].x0 == 5.0 && sp[0].x1 == 20.0, 'ShapedLine spans merges adjacent clusters')
    sp.deinit(); ls.clusters.deinit()
    var sp2 = r.shaped_line_new(TEXT_DIRECTION_LTR); sp2.width = 20.0
    sp2.clusters.push(r.line_cluster_t{start: 0, end: 1, x: 0.0, w: 10.0, rtl: false, pen: 0.0, glyph: 0})
    sp2.clusters.push(r.line_cluster_t{start: 1, end: 2, x: 10.0, w: 10.0, rtl: false, pen: 10.0, glyph: 1})
    sp2.glyphs.push(r.line_glyph_t{slot: 0, id: 1, x: 0.0, y: 0.0, base: 97})
    sp2.glyphs.push(r.line_glyph_t{slot: 0, id: 2, x: 10.0, y: 0.0, base: 98})
    sp2.apply_spacing('ab', 2.0, 10.0)
    check(sp2.clusters[0].w == 12.0 && sp2.clusters[1].x == 12.0 && sp2.glyphs[1].x == 12.0 && sp2.width == 22.0, 'apply_spacing adds tracking between ASCII')
    sp2.clusters.deinit(); sp2.glyphs.deinit()
    var sp3 = r.shaped_line_new(TEXT_DIRECTION_LTR); sp3.width = 30.0
    sp3.clusters.push(r.line_cluster_t{start: 0, end: 1, x: 0.0, w: 10.0, rtl: false, pen: 0.0, glyph: 0})
    sp3.clusters.push(r.line_cluster_t{start: 1, end: 2, x: 10.0, w: 10.0, rtl: false, pen: 10.0, glyph: 1})
    sp3.clusters.push(r.line_cluster_t{start: 2, end: 3, x: 20.0, w: 10.0, rtl: false, pen: 20.0, glyph: 2})
    sp3.glyphs.push(r.line_glyph_t{slot: 0, id: 1, x: 0.0, y: 0.0, base: 97})
    sp3.glyphs.push(r.line_glyph_t{slot: 0, id: 2, x: 10.0, y: 0.0, base: 9})
    sp3.glyphs.push(r.line_glyph_t{slot: 0, id: 3, x: 20.0, y: 0.0, base: 98})
    sp3.apply_spacing('a	b', 0.0, 10.0)
    check(sp3.clusters[1].w == 30.0 && sp3.clusters[2].x == 40.0 && sp3.width == 50.0, 'apply_spacing tab_stop to next 4-digit stop')
    sp3.clusters.deinit(); sp3.glyphs.deinit()
    println('text_line tests:', g_pass, 'passed,', g_fail, 'failed')
}
