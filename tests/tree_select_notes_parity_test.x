import cpui.core as core
import cpui.render as r
import cpui.bench as bench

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

// The first tree row built after row 0, or -1. Row 0 is the tree's Tab stop while nothing is
// selected, and Rust's tree builds it wherever the view is.
fn first_row_past_tab_stop(ptr<core.app_runner_t> runner):int {
    var lines = runner.ui.ctx.tree_lines.len()
    var first = -1
    var a = 0
    for a < runner.ui.ctx.access.len() {
        if runner.ui.ctx.access[a].role == core.ACCESS_ROLE_TREE_ITEM {
            var id = runner.ui.ctx.access[a].id
            var row = 0
            for row < lines {
                if runner.ui.ctx.tree_lines[row].item == id { break }
                row += 1
            }
            if row > 0 && row < lines && (first < 0 || row < first) { first = row }
        }
        a += 1
    }
    return first
}

fn test_tree_culled_and_scroll_parity() {
    var state = bench.bench_tree_state_new(600.0 as f32)
    var target = core.offscreen_new(800.0 as f32, 600.0 as f32, 2.0 as f32)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    // Motion off, as cpui's test Harness has it: with motion on, the row under the pointer fades
    // in its hover fill and the scrollbar fades in, so the frame drawn again a frame later is a
    // later step of those fades, not the frame the incremental redraw drew.
    theme.motion = 0.0
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&state), 800.0 as f32, 600.0 as f32, theme)
    runner.start()

    target.frame(&runner, 0.0)
    target.frame(&runner, 0.008)
    check(runner.last_build_ok && runner.ui.layout_scale == 2.0, 'tree builds at synced 2x scale')
    var shown = bench.bench_tree_report(&runner.ui)
    check(shown.declared == 10100, 'tree declares all 100 folders + 10,000 files in ui()')
    check(shown.first_row == 0 && shown.end_row > 10 && shown.built < 60, 'tree builds only the rows near view')

    // Steady idle frame skips
    target.frame(&runner, 0.016)
    target.frame(&runner, 0.032)
    check(target.target.last_skipped, 'tree idle frame skips cleanly')

    // Wheel scroll shifts visible window and matches forced full redraw
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = 300.0 as f32
    runner.ui.ctx.input.pointer_y = 300.0 as f32
    runner.ui.ctx.input.scroll = 3000.0 as f32
    target.frame(&runner, 0.048)
    var scrolled = bench.bench_tree_report(&runner.ui)
    // Built: row 0, the Tab stop, and the rows from a viewport above the view to one below it,
    // which cover the whole view. The report's first row is where the rows in view start.
    var row_h = runner.ui.theme.row_height
    var near_first = first_row_past_tab_stop(&runner)
    var covers_view = near_first > 0 && (near_first as f32) * row_h <= scrolled.offset && (scrolled.end_row as f32) * row_h >= scrolled.offset + 600.0 as f32
    check(!target.target.last_skipped && scrolled.offset > 0.0 as f32 && scrolled.first_row == near_first && covers_view && scrolled.built < 70, 'tree wheel scroll advances offset and visible window')

    var inc_copy = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.064)
    check(buffers_equal(inc_copy.pixels, target.target.pixels), 'tree scrolled incremental pixels match forced full redraw byte-for-byte')
    inc_copy.pixels.deinit()
    target.target.pixels.deinit()
}

// The options assistive technology hears of: those built.
fn listed_options(ptr<core.app_runner_t> runner):int {
    var n = 0
    var i = 0
    for i < runner.ui.ctx.access.len() {
        if runner.ui.ctx.access[i].role == core.ACCESS_ROLE_LIST_BOX_OPTION { n += 1 }
        i += 1
    }
    return n
}

fn test_select_partial_hover_and_kept_options() {
    var state = bench.bench_select_state_new()
    var target = core.offscreen_new(800.0 as f32, 600.0 as f32, 2.0 as f32)
    var theme = core.theme_light(core.platform_native_backend_name() == 'appkit-dynamic')
    // The list fades in as Rust's does; with motion on, the forced full redraw a frame later
    // would show a later step of that fade, not the frame the partial redraw drew.
    theme.motion = 0.0
    var runner = core.app_runner_new_theme(core.app_runner_app_for(&state), 800.0 as f32, 600.0 as f32, theme)
    runner.start()

    target.frame(&runner, 0.0)
    target.frame(&runner, 0.016)
    check(state.field.w > 0.0 && !bench.bench_select_open(&runner), 'select field laid out closed')

    // Click field to open 1,000-option overlay
    var fx = state.field.x + state.field.w * (0.5 as f32)
    var fy = state.field.y + state.field.h * (0.5 as f32)
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = fx
    runner.ui.ctx.input.pointer_y = fy
    runner.ui.ctx.input.pressed = true
    target.frame(&runner, 0.032)
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = fx
    runner.ui.ctx.input.pointer_y = fy
    runner.ui.ctx.input.released = true
    target.frame(&runner, 0.048)
    check(bench.bench_select_open(&runner), 'clicking select opens 1000-option overlay')
    // The options built are those near view and the kept ones: far fewer than 1000.
    var built = listed_options(&runner)
    check(built > 10 && built < 60, 'select culls 1000 options while keeping visible + boundary items')

    // Hover option 0 then option 1 -> real partial redraw, matching forced full redraw
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = state.field.x + 40.0 as f32
    runner.ui.ctx.input.pointer_y = state.field.y + state.field.h + 20.0 as f32
    target.frame(&runner, 0.064)
    runner.ui.ctx.input.has_pointer = true
    runner.ui.ctx.input.pointer_x = state.field.x + 40.0 as f32
    runner.ui.ctx.input.pointer_y = state.field.y + state.field.h + 52.0 as f32
    target.frame(&runner, 0.080)
    check(target.target.last_partial && !target.target.last_skipped, 'select option hover uses partial redraw via Context damage')

    var partial_copy = target.target.present_copy()
    target.invalidate()
    target.frame(&runner, 0.096)
    check(buffers_equal(partial_copy.pixels, target.target.pixels), 'select partial hover pixels match forced full redraw byte-for-byte')
    partial_copy.pixels.deinit()
    bench.bench_select_state_deinit(&state)
    target.target.pixels.deinit()
}

fn test_shared_runner_tree_select_notes() {
    var tree = bench.bench_runner_measure_scene_with(6, 2, 3)
    check(tree.result.measured && tree.layout_scale == 2.0 && tree.drew_pixels && tree.scroll_offset > 0.0 as f32, 'Tree scene 6 runs on shared offscreen path at 2x')

    var sel = bench.bench_runner_measure_scene_with(7, 3, 4)
    check(sel.result.measured && sel.layout_scale == 2.0 && sel.popup_open && sel.drew_pixels && sel.partial_frames > 0, 'Select scene 7 runs on shared offscreen path with partial redraws')

    var notes = bench.bench_runner_measure_scene_with(8, 3, 4)
    check(notes.result.measured && notes.layout_scale == 2.0 && notes.input_len > 0 && notes.drew_pixels, 'Notes scene 8 runs on shared offscreen path at 2x')
}

fn main() {
    test_tree_culled_and_scroll_parity()
    test_select_partial_hover_and_kept_options()
    test_shared_runner_tree_select_notes()
    println(passed, 'passed,', failed, 'failed')
}
