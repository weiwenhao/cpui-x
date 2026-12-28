import cpui.src.render as r

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < 0.001
}

fn main() {
    var style = r.stroke_style_new(2.5)
    check(style.width() == 2.5, 'StrokeStyle new width')
    check(style.cap_kind == r.LINE_CAP_BUTT && style.join_kind == r.LINE_JOIN_MITER, 'StrokeStyle new cap/join defaults')
    check(style.miter == 4.0 && style.dash_count == 0 && style.dash_offset == 0.0, 'StrokeStyle new miter/dash defaults')
    var default_style = r.stroke_style_default()
    check(default_style.width() == 1.0, 'StrokeStyle default is width 1')

    [f32; 2] dashes = [8.0, 4.0]
    var dashed = style.cap(r.LINE_CAP_ROUND).join(r.LINE_JOIN_ROUND).miter_limit(6.0).dash(&dashes[0], 2, 1.5)
    check(dashed.width() == 2.5 && dashed.cap_kind == r.LINE_CAP_ROUND && dashed.join_kind == r.LINE_JOIN_ROUND, 'StrokeStyle builder cap/join')
    check(dashed.miter == 6.0 && dashed.dash_count == 2 && dashed.dash_offset == 1.5 && dashed.dashes != null, 'StrokeStyle builder miter/dash')

    // StrokeStyle::to_zeno dash decision (dashes scaled by scale; too many => no dashes).
    var dash_path = r.path_new()
    dash_path.move_to(0.0, 0.0)
    dash_path.line_to(100.0, 0.0)
    var scratch = r.vector_scratch_new()
    var dash_active = dashed.dash_plan(2.0, &dash_path.points[0], dash_path.points.len(), &scratch.dashes)
    check(dash_active, 'dash_plan active for normal length')
    check(scratch.dashes.len() == 2 && scratch.dashes[0] == 16.0 && scratch.dashes[1] == 8.0, 'dash_plan scales dashes')
    var solid_active = style.dash_plan(1.0, &dash_path.points[0], dash_path.points.len(), &scratch.dashes)
    check(!solid_active, 'dash_plan inactive without dashes')
    [f32; 2] tiny_dashes = [0.000001, 0.0]
    var tiny_style = r.stroke_style_new(1.0).dash(&tiny_dashes[0], 2, 0.0)
    var tiny_active = tiny_style.dash_plan(1.0, &dash_path.points[0], dash_path.points.len(), &scratch.dashes)
    check(!tiny_active, 'dash_plan rejects path over MAX_DASHES')

    // Path building: move/line/quad/cubic/close/clear.
    var p = r.path_new()
    check(p.is_empty(), 'Path new is empty')
    p.move_to(10.0, 20.0)
    check(!p.is_empty() && p.open && p.verbs.len() == 1 && p.verbs[0] == r.PATH_VERB_MOVE_TO, 'move_to verb/open')
    check(p.points.len() == 1 && p.points[0].x == 10.0 && p.points[0].y == 20.0, 'move_to point')
    p.line_to(40.0, 20.0)
    check(p.verbs.len() == 2 && p.verbs[1] == r.PATH_VERB_LINE_TO && p.points.len() == 2, 'line_to appends')
    var p2 = r.path_new()
    p2.line_to(5.0, 6.0)
    check(p2.verbs.len() == 1 && p2.verbs[0] == r.PATH_VERB_MOVE_TO && p2.points.len() == 1, 'line_to without open starts subpath')

    var pq = r.path_new()
    pq.quad_to(2.0, 3.0, 4.0, 5.0)
    check(pq.verbs.len() == 2 && pq.verbs[0] == r.PATH_VERB_MOVE_TO && pq.verbs[1] == r.PATH_VERB_QUAD_TO, 'quad_to starts at control point')
    check(pq.points.len() == 3 && pq.points[1].x == 2.0 && pq.points[1].y == 3.0 && pq.points[2].x == 4.0 && pq.points[2].y == 5.0, 'quad_to control/end')

    var pc = r.path_new()
    pc.cubic_to(1.0, 2.0, 3.0, 4.0, 5.0, 6.0)
    check(pc.verbs.len() == 2 && pc.verbs[0] == r.PATH_VERB_MOVE_TO && pc.verbs[1] == r.PATH_VERB_CURVE_TO, 'cubic_to starts at first control')
    check(pc.points.len() == 4 && pc.points[0].x == 1.0 && pc.points[1].x == 1.0 && pc.points[2].x == 3.0 && pc.points[3].x == 5.0, 'cubic_to control/end points')
    pc.close()
    check(pc.verbs.len() == 3 && pc.verbs[2] == r.PATH_VERB_CLOSE && !pc.open, 'close appends Close')
    var closed_len = pc.verbs.len()
    pc.close()
    check(pc.verbs.len() == closed_len, 'close is no-op when closed')

    var cleared = r.path_new()
    cleared.move_to(0.0, 0.0)
    cleared.line_to(1.0, 1.0)
    cleared.clear()
    check(cleared.is_empty() && cleared.verbs.len() == 0 && cleared.points.len() == 0 && !cleared.open, 'Path clear empties buffers')
    cleared.move_to(7.0, 8.0)
    check(cleared.points.len() == 1 && cleared.points[0].x == 7.0, 'Path reusable after clear')

    // Circular arcs: full turn uses 4 cubics and closes back exactly to start.
    var arc = r.path_new()
    arc.arc(50.0, 50.0, 10.0, 0.0, 6.2831855)
    check(arc.verbs.len() == 5 && arc.verbs[0] == r.PATH_VERB_MOVE_TO && arc.verbs[4] == r.PATH_VERB_CURVE_TO, 'full arc verbs')
    check(arc.points.len() == 13 && near(arc.points[0].x, 60.0) && near(arc.points[0].y, 50.0), 'full arc starts at (cx+r, cy)')
    check(near(arc.points[12].x, 60.0) && near(arc.points[12].y, 50.0), 'full arc ends at start')
    var arc2 = r.path_new()
    arc2.move_to(0.0, 0.0)
    arc2.arc(10.0, 10.0, 5.0, 0.0, 1.5707964)
    check(arc2.verbs.len() == 3 && arc2.verbs[1] == r.PATH_VERB_LINE_TO && arc2.verbs[2] == r.PATH_VERB_CURVE_TO, 'arc connects with line then cubic')
    check(arc2.points.len() == 5 && near(arc2.points[1].x, 15.0) && near(arc2.points[1].y, 10.0), 'arc connect start point')
    var arc0 = r.path_new()
    arc0.arc(0.0, 0.0, 5.0, 1.0, 1.0)
    check(arc0.verbs.len() == 2 && arc0.verbs[0] == r.PATH_VERB_MOVE_TO && arc0.verbs[1] == r.PATH_VERB_LINE_TO, 'zero-span arc move+line')
    var arcz = r.path_new()
    arcz.arc(3.0, 4.0, 0.0, 0.0, 1.0)
    check(arcz.verbs.len() == 2 && arcz.points.len() == 2 && arcz.points[0].x == 3.0 && arcz.points[0].y == 4.0, 'zero-radius arc center dot')
    var bad_arc = r.path_new()
    bad_arc.arc(0.0, 0.0, -1.0, 0.0, 1.0)
    check(bad_arc.is_empty(), 'negative radius arc ignored')

    // Rounded rectangle outline and radius clamping.
    var tab = r.path_new()
    tab.rounded_rect(r.rect_new(0.0, 0.0, 80.0, 30.0), r.corners_from(6.0, 6.0, 0.0, 0.0))
    check(tab.verbs.len() == 10 && tab.verbs[0] == r.PATH_VERB_MOVE_TO && tab.verbs[9] == r.PATH_VERB_CLOSE && !tab.open, 'rounded_rect verb outline')
    check(tab.points.len() == 13 && near(tab.points[0].x, 6.0) && near(tab.points[0].y, 0.0), 'rounded_rect starts at top-left corner end')
    var big_round = r.path_new()
    big_round.rounded_rect(r.rect_new(10.0, 10.0, 10.0, 10.0), r.corners_all(100.0))
    check(near(big_round.points[0].x, 15.0) && near(big_round.points[0].y, 10.0), 'rounded_rect corner radius clamped')

    // with_dots: tiny subpaths become MoveTo+Close dots; others are copied.
    var dot_path = r.path_new()
    dot_path.move_to(10.0, 10.0)
    dot_path.line_to(10.01, 10.01)
    var dot_out = r.vector_scratch_new()
    var dot_changed = r.vector_with_dots(&dot_path.points[0], dot_path.points.len(), &dot_path.verbs[0], dot_path.verbs.len(), 1.0, &dot_out.verbs, &dot_out.points)
    check(dot_changed && dot_out.verbs.len() == 2 && dot_out.verbs[0] == r.PATH_VERB_MOVE_TO && dot_out.verbs[1] == r.PATH_VERB_CLOSE, 'with_dots replaces tiny subpath')
    check(dot_out.points.len() == 1 && near(dot_out.points[0].x, 10.0) && near(dot_out.points[0].y, 10.0), 'with_dots keeps dot start point')
    var long_path = r.path_new()
    long_path.move_to(0.0, 0.0)
    long_path.line_to(50.0, 0.0)
    var long_out = r.vector_scratch_new()
    var long_changed = r.vector_with_dots(&long_path.points[0], long_path.points.len(), &long_path.verbs[0], long_path.verbs.len(), 1.0, &long_out.verbs, &long_out.points)
    check(!long_changed && long_out.verbs.len() == 0 && long_out.points.len() == 0, 'with_dots leaves normal path alone')
    var mixed = r.path_new()
    mixed.move_to(0.0, 0.0)
    mixed.line_to(0.01, 0.01)
    mixed.move_to(100.0, 0.0)
    mixed.line_to(200.0, 0.0)
    var mixed_out = r.vector_scratch_new()
    var mixed_changed = r.vector_with_dots(&mixed.points[0], mixed.points.len(), &mixed.verbs[0], mixed.verbs.len(), 1.0, &mixed_out.verbs, &mixed_out.points)
    check(mixed_changed && mixed_out.verbs.len() == 4 && mixed_out.points.len() == 3, 'with_dots keeps mixed subpaths')
    check(mixed_out.verbs[2] == r.PATH_VERB_MOVE_TO && mixed_out.points[1].x == 100.0, 'with_dots preserves normal subpath order')
    var scaled_out = r.vector_scratch_new()
    var scaled_changed = r.vector_with_dots(&dot_path.points[0], dot_path.points.len(), &dot_path.verbs[0], dot_path.verbs.len(), 10.0, &scaled_out.verbs, &scaled_out.points)
    check(!scaled_changed, 'with_dots reach shrinks with scale')

    var box = r.path_new()
    box.move_to(0.0, 0.0)
    box.line_to(10.0, 0.0)
    box.line_to(10.0, 10.0)
    box.line_to(0.0, 10.0)
    box.close()
    var curve = r.path_new()
    curve.move_to(0.0, 0.0)
    curve.cubic_to(100.0, -50.0, 20.0, 80.0, 10.0, 10.0)
    var huge = r.path_new()
    huge.move_to(9000000.0, 0.0)

    // PathList bookkeeping, geometry copy, hashing and clear.
    var blue = r.color_hex(0x2563eb)
    var list = r.path_list_new()
    var (fill_idx, fill_hash) = list.fill(box, r.FILL_RULE_NON_ZERO, blue)
    check(fill_idx == 0 && fill_hash != 0, 'PathList fill returns index/hash')
    check(list.ops.len() == 1 && list.verbs.len() == 5 && list.points.len() == 4, 'PathList copies geometry')
    check(list.ops[0].verb_end == 5 && list.ops[0].point_end == 4 && list.ops[0].dash_end == 0, 'PathList op ends')
    var (fill_idx2, fill_hash2) = list.fill(box, r.FILL_RULE_NON_ZERO, blue)
    check(fill_idx2 == 1 && fill_hash2 == fill_hash, 'PathList repeated fill hashes identically')
    var (fill_idx3, fill_hash3) = list.fill(box, r.FILL_RULE_EVEN_ODD, blue)
    check(fill_idx3 == 2 && fill_hash3 != fill_hash, 'PathList fill rule changes hash')
    check(list.ops[2].verb_end == 15 && list.ops[2].point_end == 12, 'PathList ends accumulate')
    list.clear()
    check(list.ops.len() == 0 && list.verbs.len() == 0 && list.points.len() == 0 && list.dashes.len() == 0 && list.stops.len() == 0, 'PathList clear empties everything')
    var (fill_idx4, fill_hash4) = list.fill(box, r.FILL_RULE_NON_ZERO, blue)
    check(fill_idx4 == 0 && fill_hash4 == fill_hash, 'PathList hashes same after clear')

    // fill_rounded geometry/hash agrees with an equivalent rounded-rect path.
    var radius = r.corners_all(4.0)
    var rounded_path = r.path_new()
    rounded_path.rounded_rect(r.rect_new(0.0, 0.0, 40.0, 20.0), radius)
    var list_a = r.path_list_new()
    var (ra_idx, ra_hash) = list_a.fill(rounded_path, r.FILL_RULE_NON_ZERO, blue)
    var list_b = r.path_list_new()
    var (rb_idx, rb_hash) = list_b.fill_rounded(r.rect_new(0.0, 0.0, 40.0, 20.0), radius, blue)
    check(ra_idx == 0 && rb_idx == 0 && ra_hash == rb_hash, 'fill_rounded hashes like equivalent path')
    check(list_a.verbs.len() == list_b.verbs.len() && list_a.points.len() == list_b.points.len(), 'fill_rounded geometry counts match')

    // Stroke records dashes separately and hashes style/dash inputs.
    var stroke_list = r.path_list_new()
    var (stroke_idx, stroke_hash) = stroke_list.stroke(box, dashed, blue)
    check(stroke_idx == 0 && stroke_hash != 0 && stroke_list.ops.len() == 1, 'PathList stroke records op')
    check(stroke_list.dashes.len() == 2 && stroke_list.dashes[0] == 8.0 && stroke_list.dashes[1] == 4.0 && stroke_list.ops[0].dash_end == 2, 'PathList stroke copies dashes')
    check(stroke_list.ops[0].paint.kind == r.PAINT_STROKE && stroke_list.ops[0].paint.stroke.dash_count == 0, 'PathList stroke paint excludes dashes')
    check(stroke_list.ops[0].paint.stroke.width() == 2.5 && stroke_list.ops[0].paint.stroke.cap_kind == r.LINE_CAP_ROUND, 'PathList stroke paint fields')
    var stroke_list2 = r.path_list_new()
    var (stroke_idx2, stroke_hash2) = stroke_list2.stroke(box, style, blue)
    check(stroke_idx2 == 0 && stroke_hash2 != stroke_hash, 'PathList dash/style changes stroke hash')

    // Gradient fills record their stops and tone range.
    [r.color_stop_t; 2] stops = [r.color_stop_new(r.color_hex(0x000000), 0.0), r.color_stop_new(r.color_hex(0xffffff), 1.0)]
    var grad_list = r.path_list_new()
    var (grad_idx, grad_hash) = grad_list.fill_gradient(box, r.FILL_RULE_NON_ZERO, r.gradient_linear(90.0), &stops[0], 2, r.rect_new(0.0, 0.0, 40.0, 20.0))
    check(grad_idx == 0 && grad_hash != 0 && grad_list.stops.len() == 2 && grad_list.ops[0].tone.kind == r.TONE_GRADIENT, 'PathList fill_gradient records stops/tone')
    var grad_list2 = r.path_list_new()
    var (rgrad_idx, rgrad_hash) = grad_list2.fill_rounded_gradient(r.rect_new(0.0, 0.0, 40.0, 20.0), radius, r.gradient_radial(), &stops[0], 2)
    check(rgrad_idx == 0 && rgrad_hash != 0 && grad_list2.stops.len() == 2 && grad_list2.ops[0].tone.shape.kind == r.GRADIENT_RADIAL, 'fill_rounded_gradient records tone')

    println('vector tests:', g_pass, 'passed,', g_fail, 'failed')
}
