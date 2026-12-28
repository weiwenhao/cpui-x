import cpui.src.render as r

// Dialogs that fade in and out over a page, drawn through the queue and by one thread, with what is kept of shadows,
// against one thread that goes over every pixel and works every shadow out anew.

int g_pass = 0
int g_fail = 0
u64 g_seed = 88172645463325252

fn random(int n):int {
    g_seed = g_seed ^ (g_seed << 13)
    g_seed = g_seed ^ (g_seed >> 7)
    g_seed = g_seed ^ (g_seed << 17)
    return ((g_seed >> 11) % (n as u64)) as int
}

const WIDTH = 460.0
const HEIGHT = 340.0

type page_t = struct {
    int seed
    // How far the dialog is in, of 12, and its place.
    int shown
    r.rect_t dialog
    f32 radius
    f32 blur
    // Where the veil starts: a title bar may stay clear.
    f32 top
    bool twice
    // One behind others grows or shrinks by so much each frame, all the time.
    f32 grows
}

fn page_t.paint(*self, ptr<r.frame_t> f):void {
    f.rect(r.rect_new(0.0, 0.0, WIDTH, 50.0), r.color_hex(0xf1f5f9))
    f.rect(r.rect_new(0.0, 50.0, WIDTH, 120.5), r.color_hex(0xffffff))
    var i = 0
    for i < 14 {
        var k = self.seed * 31 + i * 57
        var box = r.rect_new((k * 7 % 400) as f32, (k * 13 % 300) as f32 + 0.5, (10 + k % 90) as f32, (6 + k % 50) as f32)
        f.rounded(box, (k % 9) as f32, r.color_hex((k * 0x3377 % 0xffffff) as u32))
        i += 1
    }
    if self.shown == 0 { return }
    var opacity = self.shown as f32 / 12.0
    var n = 0
    for n < 2 {
        f.rect(r.rect_new(0.0, self.top, WIDTH, HEIGHT - self.top), r.color_hex(0x0f172a).alpha(opacity * 0.5))
        f.shadow(self.dialog, r.corners_all(self.radius), self.blur, 6.0, r.color_hex(0x000000).alpha(opacity * 0.35), r.covered_none())
        f.rounded(self.dialog, self.radius, r.color_hex(0xffffff).alpha(opacity))
        if !self.twice { return }
        n += 1
    }
}

fn draw(ptr<r.renderer_software_t> to, ptr<page_t> page, r.rect_t part, bool whole):void {
    if whole { to.state.invalidate() } else { to.state.damage_next_frame(part) }
    var count = to.begin_planned()
    var i = 0
    for i < count {
        var f = to.frame_for_rect(i)
        page.paint(&f)
        i += 1
    }
    to.end(true)
}

fn main() {
    // One thread that keeps nothing, one that does, and the queue.
    [r.renderer_software_t; 3] all = [
        r.renderer_software_new(WIDTH, HEIGHT, 2.0, r.color_hex(0xe2e8f0)),
        r.renderer_software_new(WIDTH, HEIGHT, 2.0, r.color_hex(0xe2e8f0)),
        r.renderer_software_new(WIDTH, HEIGHT, 2.0, r.color_hex(0xe2e8f0)),
    ]
    all[0].state.threads = 1
    all[1].state.threads = 1
    all[2].state.threads = 3
    var page = page_t{dialog: r.rect_new(90.0, 80.0, 280.0, 180.0), radius: 12.0, blur: 24.0}
    var step = 0
    var by = 1
    var slopes = 0
    var grown = 0
    var ended = 0
    for step < 600 {
        page.shown += by
        if page.shown == 12 { by = 0; if random(4) == 0 { by = -1 } }
        if page.shown == 0 {
            by = 1
            page.seed = random(1000)
            page.top = (random(3) * 20) as f32
            page.twice = random(3) == 0
            page.radius = random(20) as f32 / 1.5
            page.blur = 2.0 + random(30) as f32
            page.grows = (random(5) - 2) as f32 / 2.0
            if page.grows != 0.0 { page.radius = random(20) as f32 }
            page.dialog = r.rect_new(random(120) as f32, random(80) as f32, (60 + random(280)) as f32, (60 + random(200)) as f32)
            ended += 1
        }
        // A dialog may grow while it fades, and its corners.
        if random(9) == 0 { page.dialog.h += 3.0 }
        if page.grows == 0.0 && random(9) == 0 { page.radius += 0.7 }
        if page.dialog.w > 40.0 { page.dialog.w += page.grows }
        // While it stays, what moves on the page under it.
        var part = r.rect_new(random(300) as f32, random(200) as f32, 120.0, 60.0)
        var whole = step == 0 || by != 0 || random(3) > 0
        var way = 0
        for way < 3 {
            draw(&all[way], &page, part, whole)
            if way == 0 { all[0].rings.set_off(true) }
            var differ = 0
            var i = 0
            for i < all[0].pixels.len() {
                if all[0].pixels[i] != all[way].pixels[i] { differ += 1 }
                i += 1
            }
            if differ == 0 { g_pass += 1 } else { g_fail += 1; println('step', step, 'way', way, 'shown', page.shown, 'differs in', differ) }
            way += 1
        }
        var kept = &all[2].rings.slope
        if kept.deep > 0 { slopes += 1 }
        // In its full opacity, only its size is another.
        if by == 0 && page.grows != 0.0 && whole && kept.deep > 0 && kept.used == all[2].rings.frame { grown += 1 }
        step += 1
    }
    if grown > 15 { g_pass += 1 } else { g_fail += 1; println('a slope served', grown, 'frames of one that grows') }
    if slopes > 150 { g_pass += 1 } else { g_fail += 1; println('a slope was kept in', slopes, 'frames only') }
    if ended > 10 { g_pass += 1 } else { g_fail += 1; println('only', ended, 'dialogs') }
    println('fade in tests:', g_pass, 'passed,', g_fail, 'failed')
    assert(g_fail == 0)
}
