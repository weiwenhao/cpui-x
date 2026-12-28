import cpui.core as core
import cpui.render as render

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 as f32 { d = -d }
    return d < 0.001 as f32
}

fn main() {
    var theme = core.theme_light(true)
    var ink = core.paint_ink_of(theme)
    var black = render.color_hex(0)
    var blue = render.color_hex(0x0000ff)

    // solid_width: only a solid border stays inside the gradient.
    var bs = core.style_column().border(1.0 as f32, black)
    check(core.paint_solid_width(bs, 2.0 as f32) == 1.0 as f32, 'solid width scale 2')
    check(core.paint_solid_width(bs, 1.25 as f32) == 0.8 as f32, 'solid width line_width rounds to physical pixel')
    check(core.paint_solid_width(bs.border_dashed(), 2.0 as f32) == 0.0 as f32, 'dashed width 0')
    check(core.paint_solid_width(core.style_column(), 2.0 as f32) == 0.0 as f32, 'no border width 0')

    // ring_inside: cut by the window/parent clip and enough room.
    var ring = core.style_column().ring(3.0 as f32, blue)
    var win = render.rect_new(0.0 as f32, 0.0 as f32, 100.0 as f32, 80.0 as f32)
    var edge = render.rect_new(0.0 as f32, 0.0 as f32, 20.0 as f32, 20.0 as f32)
    var inside = render.rect_new(30.0 as f32, 30.0 as f32, 20.0 as f32, 20.0 as f32)
    var thin = render.rect_new(0.0 as f32, 0.0 as f32, 8.0 as f32, 20.0 as f32)
    var parent_clip = render.rect_new(5.0 as f32, 5.0 as f32, 90.0 as f32, 70.0 as f32)
    check(core.paint_ring_inside(ring, edge, win, false, parent_clip, false), 'ring inside cut by window corner')
    check(core.paint_ring_inside(ring, edge, win, true, parent_clip, false), 'ring inside cut by parent clip')
    check(!core.paint_ring_inside(ring, inside, win, false, parent_clip, false), 'interior ring outside')
    check(!core.paint_ring_inside(ring, thin, win, false, parent_clip, false), 'too thin for ring')
    check(!core.paint_ring_inside(core.style_column(), edge, win, false, parent_clip, false), 'no ring false')
    // Floating node escapes the parent clip and uses the window.
    var escapes = render.rect_new(20.0 as f32, 20.0 as f32, 12.0 as f32, 12.0 as f32)
    var cut_clip = render.rect_new(24.0 as f32, 24.0 as f32, 20.0 as f32, 20.0 as f32)
    check(core.paint_ring_inside(ring, escapes, win, true, cut_clip, false), 'parent clip cuts ring')
    check(!core.paint_ring_inside(ring, escapes, win, true, cut_clip, true), 'float uses window instead of parent clip')

    // Choice edge / fill colours.
    var edge0 = core.paint_choice_edge(ink, 0.0 as f32, 0.0 as f32)
    var e0 = ink.border_strong.mix(ink.muted_foreground, 0.0 as f32)
    check(edge0.argb() == e0.argb(), 'choice edge off')
    var edge1 = core.paint_choice_edge(ink, 1.0 as f32, 0.0 as f32)
    check(edge1.argb() == ink.accent.argb(), 'choice edge on accent')
    var edgeh = core.paint_choice_edge(ink, 0.0 as f32, 1.0 as f32)
    var eh = ink.border_strong.mix(ink.muted_foreground, 0.5 as f32)
    check(edgeh.argb() == eh.argb(), 'choice edge hover mix')
    var fill0 = core.paint_choice_fill(ink, 0.0 as f32, 0.0 as f32)
    check(fill0.argb() == ink.surface.argb(), 'choice fill off surface')
    var fill1 = core.paint_choice_fill(ink, 1.0 as f32, 0.0 as f32)
    check(fill1.argb() == ink.accent.argb(), 'choice fill on accent')

    // Switch knob stretches with press and moves with on.
    var sr = render.rect_new(0.0 as f32, 0.0 as f32, 40.0 as f32, 24.0 as f32)
    var knob = core.paint_switch_knob(sr, 1.0 as f32, 0.5 as f32)
    check(near(knob.w, 22.0 as f32) && near(knob.h, 20.0 as f32), 'switch knob stretched size')
    check(near(knob.x, 16.0 as f32) && near(knob.y, 2.0 as f32), 'switch knob position')
    check(near(core.paint_switch_knob_radius(sr), 10.0 as f32), 'switch knob radius')
    var knob_off = core.paint_switch_knob(sr, 0.0 as f32, 0.0 as f32)
    check(near(knob_off.x, 2.0 as f32) && near(knob_off.w, 20.0 as f32), 'switch knob off position')
    check(core.paint_switch_track(ink, 0.0 as f32, 0.0 as f32).argb() == ink.border_strong.argb(), 'switch track off')
    check(core.paint_switch_track(ink, 1.0 as f32, 0.0 as f32).argb() == ink.accent.argb(), 'switch track on')

    // Broken border plan: whole number of periods around the rounded outline.
    var br = render.rect_new(0.0 as f32, 0.0 as f32, 100.0 as f32, 60.0 as f32)
    var rad10 = render.corners_all(10.0 as f32)
    var bp = core.paint_broken_border_plan(br, rad10, 2.0 as f32, core.BORDER_DASHED)
    check(bp.valid && near(bp.middle.x, 1.0 as f32) && near(bp.middle.w, 98.0 as f32) && near(bp.middle.h, 58.0 as f32), 'broken middle inset by width/2')
    check(near(bp.radius.top_left, 9.0 as f32) && near(bp.radius.bottom_right, 9.0 as f32), 'broken radius minus width/2')
    var expected_len = 2.0 as f32 * (98.0 as f32 + 58.0 as f32) - (2.0 as f32 - 1.5707963267948966 as f32) * (36.0 as f32)
    check(near(bp.length, expected_len), 'broken outline length')
    check(near(bp.period, expected_len / 25.0 as f32), 'dashed whole periods')
    check(near(bp.dash0, bp.period / 2.0 as f32) && near(bp.dash1, bp.period / 2.0 as f32), 'dashed halves')
    check(bp.cap == render.LINE_CAP_BUTT, 'dashed butt cap')
    var bd = core.paint_broken_border_plan(br, rad10, 2.0 as f32, core.BORDER_DOTTED)
    check(bd.valid && bd.cap == render.LINE_CAP_ROUND, 'dotted round cap')
    check(near(bd.period, expected_len / 74.0 as f32) && bd.dash0 == 0.0 as f32 && near(bd.dash1, bd.period), 'dotted zero/period dashes')
    check(!core.paint_broken_border_plan(br, rad10, 0.0 as f32, core.BORDER_DASHED).valid, 'zero width invalid')
    check(!core.paint_broken_border_plan(render.rect_new(0.0 as f32, 0.0 as f32, 2.0 as f32, 2.0 as f32), rad10, 2.0 as f32, core.BORDER_DASHED).valid, 'collapsed middle invalid')
    var clamped = core.paint_broken_border_plan(render.rect_new(0.0 as f32, 0.0 as f32, 20.0 as f32, 20.0 as f32), render.corners_all(100.0 as f32), 2.0 as f32, core.BORDER_DASHED)
    check(near(clamped.radius.top_left, 9.0 as f32), 'huge radius clamps to half middle side')

    println('paint_node tests:', g_pass, 'passed,', g_fail, 'failed')
}
