import cpui.benchmark.bench
import cpui.src.core
import cpui.src.font.{FONT_KIND_UI, TEXT_DIRECTION_LTR, TEXT_DIRECTION_RTL}
import cpui.src.render as r

int passed = 0
int failed = 0

fn check(bool cond, string label) {
    if cond {
        passed = passed + 1
    } else {
        println('FAIL:', label)
        failed = failed + 1
    }
}

fn buffers_equal(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn count_non_white(ptr<r.renderer_software_t> rr, int x0, int y0, int x1, int y1):int {
    var count = 0
    var y = y0
    if y < 0 { y = 0 }
    var max_y = (*rr).height as int
    if y1 < max_y { max_y = y1 }
    var max_x = (*rr).width as int
    if x1 < max_x { max_x = x1 }
    for y < max_y {
        var x = x0
        if x < 0 { x = 0 }
        for x < max_x {
            if (*rr).pixel_at(x, y) != 0xffffffff {
                count += 1
            }
            x += 1
        }
        y += 1
    }
    return count
}

fn test_arabic_scene_multiline_wrap_and_rtl() {
    var state = bench.bench_arabic_state_new()
    var target = core.offscreen_new(800.0 as f32, 600.0 as f32, 2.0 as f32)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&state), 800.0 as f32, 600.0 as f32, theme)
    runner.start()

    target.frame(&runner, 0.0)
    check(runner.last_build_ok && runner.ui.layout_scale == 2.0, 'arabic builds cleanly at 2x scale')

    // Column is node 1; children are heading (2), para0 (3), heb0 (4), para1 (5), heb1 (6), para2 (7), heb2 (8).
    var wrapped_paragraphs = 0
    var max_text_w = 0.0 as f32
    var first_para_node = -1
    var i = 0
    for i < runner.ui.elements.len() {
        var el = &runner.ui.elements[i]
        if el.kind == core.UI_CORE_CONTENT_TEXT {
            var nr = runner.ui.tree.nodes[i].rect
            if nr.w > max_text_w { max_text_w = nr.w }
            var lcount = (el.text_lines_end - el.text_lines_start) as int
            if lcount >= 2 {
                wrapped_paragraphs += 1
                if first_para_node < 0 { first_para_node = i }
            }
        }
        i += 1
    }
    check(max_text_w <= 752.5 as f32, 'all arabic/hebrew text nodes shrink within 800-48=752 column width')
    check(wrapped_paragraphs == 3, 'all 3 arabic paragraphs wrap into multiple lines')
    check(first_para_node >= 0, 'located first wrapped arabic paragraph node')

    if first_para_node >= 0 {
        var pnode = &runner.ui.tree.nodes[first_para_node]
        var pel = &runner.ui.elements[first_para_node]
        var lcount = (pel.text_lines_end - pel.text_lines_start) as int
        var expected_h = pel.text_line_box.height(lcount)
        check(pnode.rect.h >= expected_h - (1.0 as f32) && pnode.rect.h > pel.text_line_box.line * (1.5 as f32), 'wrapped arabic paragraph height matches multi-line LineBox')

        // Verify painted ink on line 0 and on the last wrapped line (scaled 2x).
        var sc = 2.0 as f32
        var adv = pel.text_line_box.advance
        var lh = pel.text_line_box.line
        var line0_y0 = (pnode.rect.y * sc) as int
        var line0_y1 = ((pnode.rect.y + lh) * sc) as int
        var last_y0 = ((pnode.rect.y + ((lcount - 1) as f32) * adv) * sc) as int
        var last_y1 = ((pnode.rect.y + ((lcount - 1) as f32) * adv + lh) * sc) as int
        var x0 = (pnode.rect.x * sc) as int
        var x1 = (pnode.rect.right() * sc) as int
        var mid_x = (x0 + x1) / 2
        var ink_line0 = count_non_white(&target.target, x0, line0_y0, x1, line0_y1)
        var ink_last_right = count_non_white(&target.target, mid_x, last_y0, x1, last_y1)
        check(ink_line0 > 50, 'arabic paragraph line 0 painted glyphs')
        check(ink_last_right > 20, 'arabic paragraph last line painted glyphs right-aligned in RTL box')
    }

    // Second frame reuses Labels cache cleanly and skips idle redraw.
    var cache_before = runner.ui.labels.entries.len()
    target.frame(&runner, 0.016)
    check(runner.ui.labels.entries.len() == cache_before && cache_before >= 3, 'Labels cache retains wrapped entries across frames without growth')
    check(target.target.last_skipped, 'arabic idle frame skips after steady wrap')

    target.target.pixels.deinit()
}

type wrap_clamp_app_t:core.app_t = struct {
    string body
    int body_node
    int clamp_node
    int trunc_node
    int rtl_trunc_node
}

pub fn wrap_clamp_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().w_px(180.0 as f32).p(8.0 as f32).gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        self.body_node = ui.tree.nodes.len()
        ui.text(self.body).show()
        self.clamp_node = ui.tree.nodes.len()
        ui.text(self.body).line_clamp(2 as u32).show()
        self.trunc_node = ui.tree.nodes.len()
        ui.text(self.body).truncate().show()
        self.rtl_trunc_node = ui.tree.nodes.len()
        var ar = bench.bench_arabic_paragraph()
        ui.text(ar).truncate().show()
        ar.deinit()
    })
}

fn test_wrap_clamp_truncate_and_partial_parity() {
    var app = wrap_clamp_app_t{
        body: 'The build finished in 4 minutes. Two tests were skipped, and the full report is ready to download from the artifacts page.',
    }
    var target = core.offscreen_new(320.0 as f32, 420.0 as f32, 2.0 as f32)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&app), 320.0 as f32, 420.0 as f32, theme)
    runner.start()

    target.frame(&runner, 0.0)
    check(runner.last_build_ok, 'wrap/clamp/truncate test builds cleanly')

    var body_el = &runner.ui.elements[app.body_node]
    var body_lines = (body_el.text_lines_end - body_el.text_lines_start) as int
    check(body_lines >= 3 && !body_el.text_ellipsis, 'unclamped long LTR text wraps to >= 3 lines without ellipsis')

    var clamp_el = &runner.ui.elements[app.clamp_node]
    var clamp_lines = (clamp_el.text_lines_end - clamp_el.text_lines_start) as int
    var clamp_rect = runner.ui.tree.nodes[app.clamp_node].rect
    check(clamp_lines == 2 && clamp_el.text_ellipsis, 'line_clamp(2) caps at 2 lines with ellipsis')
    check(clamp_rect.h < runner.ui.tree.nodes[app.body_node].rect.h, 'line_clamp(2) box is shorter than full wrapped text')

    var trunc_el = &runner.ui.elements[app.trunc_node]
    var trunc_lines = (trunc_el.text_lines_end - trunc_el.text_lines_start) as int
    check(trunc_lines == 1 && trunc_el.text_ellipsis && runner.ui.tree.nodes[app.trunc_node].rect.w <= 164.5 as f32, 'truncate() cuts LTR overflow to 1 line with ellipsis inside 164px inner width')

    var rtl_el = &runner.ui.elements[app.rtl_trunc_node]
    var rtl_lines = (rtl_el.text_lines_end - rtl_el.text_lines_start) as int
    check(rtl_lines == 1 && rtl_el.text_ellipsis && runner.ui.tree.nodes[app.rtl_trunc_node].rect.w <= 164.5 as f32, 'truncate() cuts RTL overflow to 1 line with leading ellipsis')

    // Mutate text -> partial redraw must match forced full redraw byte-for-byte.
    app.body = 'Short updated line that still wraps cleanly inside the narrow one hundred eighty pixel container.'
    target.frame(&runner, 0.016)
    check(!target.target.last_skipped, 'mutated wrapped text triggers redraw')
    var inc = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.032)
    check(buffers_equal(inc.pixels, target.target.pixels), 'wrapped text update partial redraw matches forced full redraw byte-for-byte')
    inc.pixels.deinit()
    target.target.pixels.deinit()
}

fn test_bidi_paragraph_dir_inheritance() {
    // Explicit RTL paragraph direction overrides a continuation line starting with Latin/digits.
    var target = core.offscreen_new(400.0 as f32, 200.0 as f32, 2.0 as f32)
    var sys = &target.font_system
    check(sys.ok, 'font system loaded for bidi direction test')
    var mixed = '2026 CPUI مرحبا'
    var auto_l = r.text_system_layout_ref_dir(sys, FONT_KIND_UI, 0, 14.0 as f32, mixed, -1)
    var rtl_l = r.text_system_layout_ref_dir(sys, FONT_KIND_UI, 0, 14.0 as f32, mixed, TEXT_DIRECTION_RTL)
    check(auto_l.status == 1 && rtl_l.status == 1, 'both auto and explicit RTL layouts succeed')
    check(auto_l.line.dir == TEXT_DIRECTION_LTR && rtl_l.line.dir == TEXT_DIRECTION_RTL, 'explicit RTL paragraph dir overrides first-strong LTR on continuation line')
    check(rtl_l.line.clusters.len() == auto_l.line.clusters.len() && rtl_l.line.clusters.len() > 0, 'cluster count preserved across paragraph directions')
    // Under RTL base direction, the Arabic run moves to the visual right of "2026 CPUI" -> first visual cluster starts with Arabic!
    check(rtl_l.line.clusters[0].start != auto_l.line.clusters[0].start, 'visual cluster order reflects inherited RTL paragraph direction')
    target.target.pixels.deinit()
}

fn main() {
    test_arabic_scene_multiline_wrap_and_rtl()
    test_wrap_clamp_truncate_and_partial_parity()
    test_bidi_paragraph_dir_inheritance()
    println(passed, 'passed,', failed, 'failed')
}
