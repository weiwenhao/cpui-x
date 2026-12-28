// ui/avatar.rs: the name for assistive technology, sizes, and groups that overlap and count.
// Ports cpui's tests/integration/avatar.rs.
import cpui.core as core
import cpui.render as render
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

f64 g_now = 0.0

fn frame(ptr<core.app_runner_t> runner) {
    g_now += 0.016
    runner.run_frame(g_now)
}

fn find(core.access_tree_t tree, int role, string name):int {
    var i = 0
    for i < tree.nodes.len() {
        var n = tree.nodes[i]
        if n.role == role && ((n.has_label && n.label == name) || (n.has_value && n.value == name)) { return i }
        i += 1
    }
    return -1
}

fn all(core.access_tree_t tree, int role):vec<int> {
    var out = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role { out.push(i) }
        i += 1
    }
    return out
}

fn runner_of(anyptr state, core.app_runner_ui_fn_t ui_fn, f32 w, f32 h):core.app_runner_t {
    var app = core.app_runner_app_new(state, ui_fn)
    var runner = core.app_runner_new(app, w, h)
    runner.start()
    frame(&runner)
    return runner
}

fn solid(u32 w, u32 h, u8 v):core.bitmap_t {
    var px = vec<u8>.alloc(&ac.heap, v, (w * h * 4) as int)
    var b = core.bitmap_from_rgba(w, h, &px[0] as anyptr, px.len())
    px.deinit()
    return b.bitmap
}

// ---------------------------------------------------------------------------

type portraits_t = struct {
    core.bitmap_t photo
}

fn portraits_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<portraits_t>
    ui.avatar('Ada Lovelace').image(&s.photo).show()
    ui.avatar('Solo').large().show()
}

fn named_test() {
    // an_avatar_is_named_and_as_large_as_asked
    var s = portraits_t{photo: solid(8, 4, 200)}
    var runner = runner_of(&s as anyptr, portraits_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var tree = runner.ui.accessibility()
    var ada = find(tree, core.ACCESS_ROLE_IMAGE, 'Ada Lovelace')
    var solo = find(tree, core.ACCESS_ROLE_IMAGE, 'Solo')
    check(ada >= 0 && tree.nodes[ada].bounds.w == 32.0, 'an avatar with a picture is control_height wide')
    check(solo >= 0 && tree.nodes[solo].bounds.w == 40.0, 'a large avatar is control_height_lg wide')
}

// ---------------------------------------------------------------------------

u32 BASE = 0x0000ff
u32 SHADE = 0xff0000
u32 INK = 0x00ff00

type styled_t = struct {
    bool has_photo
    core.bitmap_t photo
}

fn styled_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<styled_t>
    var shade = render.color_hex(SHADE)
    var fade = core.style_gradient_linear(90.0, shade, shade.alpha(0.0)).from_at(0.25).to_at(0.75)
    var avatar = ui.avatar('Ada Lovelace').size(64.0).bg(render.color_hex(BASE)).bg_gradient(fade).text_color(render.color_hex(INK))
    if s.has_photo { avatar = avatar.image(&s.photo) }
    avatar.show()
}

fn pixel(ptr<core.app_runner_t> runner, int x, int y):u32 {
    var rr = render.renderer_software_new(80.0 as f32, 80.0 as f32, 1.0 as f32, render.color_hex(0xffffff))
    core.paint_ui_to_software(&rr, &runner.ui)
    return rr.pixel_at(x, y) & 0xffffff
}

fn fallback_colors_test() {
    // fallback_colors_paint_inside_the_circle_and_do_not_tint_the_photo (the initials' color is
    // not checked: the software snapshot of this harness paints no text)
    var s = styled_t{}
    var runner = runner_of(&s as anyptr, styled_ui as core.app_runner_ui_fn_t, 80.0, 80.0)
    var window_color = pixel(&runner, 79, 79)
    check(pixel(&runner, 0, 0) == window_color, 'outside the disc')
    check(pixel(&runner, 8, 32) == SHADE, 'opaque end of the gradient')
    check(pixel(&runner, 55, 32) == BASE, 'transparent gradient')

    // The outer columns are cropped; the middle is half clear and half yellow.
    [u8; 16] row = [255, 0, 255, 255, 0, 0, 0, 0, 255, 255, 0, 255, 255, 0, 255, 255]
    var photo = vec<u8>.alloc(&ac.heap, 0, 0)
    var k = 0
    for k < 32 {
        photo.push(row[k % 16])
        k += 1
    }
    s.photo = core.bitmap_from_rgba(4, 2, &photo[0] as anyptr, photo.len()).bitmap
    s.has_photo = true
    frame(&runner)
    check(pixel(&runner, 8, 32) == window_color, 'clear photo')
    check(pixel(&runner, 55, 32) == 0xffff00, 'opaque photo')
    check(pixel(&runner, 0, 0) == window_color, 'the photo is cut round')
}

// ---------------------------------------------------------------------------

type team_t = struct {
    bool limited
}

fn team_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    var s = state as ptr<team_t>
    var group = ui.avatar_group()
    if s.limited { group = group.max(3) }
    group.children(fn(ptr<core.ui_core_t> ui) {
        [string; 5] names = ['One A', 'Two B', 'Three C', 'Four D', 'Five E']
        var i = 0
        for i < 5 {
            ui.avatar(names[i]).size(16.0).show()
            i += 1
        }
    })
}

fn group_test() {
    // a_group_overlaps_and_counts_what_it_does_not_show
    var s = team_t{}
    var runner = runner_of(&s as anyptr, team_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var tree = runner.ui.accessibility()
    var images = all(tree, core.ACCESS_ROLE_IMAGE)
    check(images.len() == 5, 'a group shows all its avatars')
    if images.len() >= 2 {
        var first = tree.nodes[images[0]].bounds
        var second = tree.nodes[images[1]].bounds
        // Each 16-pixel disc has a 2-pixel ring and overlaps by a quarter of 16.
        check(first.w == 20.0, 'a grouped avatar is ringed')
        check(second.x - first.x == 16.0, 'grouped avatars overlap by a quarter')
    }

    s.limited = true
    frame(&runner)
    tree = runner.ui.accessibility()
    images = all(tree, core.ACCESS_ROLE_IMAGE)
    check(images.len() == 3, 'a group shows only its max')
    if images.len() == 3 {
        check(tree.nodes[images[0]].label == 'One A' && tree.nodes[images[1]].label == 'Two B' && tree.nodes[images[2]].label == 'Three C', 'the first avatars are shown')
    }
    check(find(tree, core.ACCESS_ROLE_LABEL, '+2') >= 0, 'the others are counted')
}

// ---------------------------------------------------------------------------

fn names_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests) {
    [string; 8] NAMES = ['张伟', '王小明', '欧阳娜娜', '伟', '김민수', 'grace hopper', 'Ada', '山田 太郎']
    var i = 0
    for i < 8 {
        ui.avatar(NAMES[i]).size(48.0).show()
        i += 1
    }
}

fn initials_test() {
    // names_show_initials_or_the_given_name
    int none = 0
    var runner = runner_of(&none as anyptr, names_ui as core.app_runner_ui_fn_t, 400.0, 300.0)
    var tree = runner.ui.accessibility()
    [string; 8] INITIALS = ['张伟', '小明', '娜娜', '伟', '민수', 'GH', 'A', '山太']
    var labels = all(tree, core.ACCESS_ROLE_LABEL)
    check(labels.len() == 8, 'each avatar shows its initials')
    var i = 0
    for i < labels.len() && i < 8 {
        check(tree.nodes[labels[i]].value == INITIALS[i], INITIALS[i])
        i += 1
    }
    var blank = core.avatar_initials('   ')
    check(blank[0] == -1 && blank[1] == -1, 'a blank name has no initials')
    var trimmed = core.avatar_initials('  Ada  ')
    check(trimmed[0] == 65 && trimmed[1] == -1, 'a name is trimmed')
}

fn main() {
    named_test()
    fallback_colors_test()
    group_test()
    initials_test()
    println(g_pass, 'passed,', g_fail, 'failed')
}
