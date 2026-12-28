import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// tests/integration/theme.rs: choice by appearance, changes during a build, scoped themes,
// transitions with their own motion, springs and the text scale.

const GREEN = 0x16a34a

// Runs `app` in a 300 × 200 window with `theme` as it is, its transitions kept.
fn themed(core.theme_t theme, core.app_runner_app_t app):tk.harness_t {
    return tk.harness_with(tk.setup_new().size(300.0, 200.0).theme(theme).motion(true), app)
}

// Runs `app` in a 300 × 200 window with the light theme.
fn light(core.app_runner_app_t app):tk.harness_t {
    return themed(tk.theme_light(), app)
}

// The two themes without motion: a change shows at once.
fn still():(core.theme_t, core.theme_t) {
    var l = tk.theme_light()
    l.motion = 0.0
    var d = tk.theme_dark()
    d.motion = 0.0
    return (l, d)
}

fn hex(r.color_t c):u32 {
    return c.argb() & (0x00ffffff as u32)
}

fn same_color(r.color_t a, r.color_t b):bool {
    return a.r == b.r && a.g == b.g && a.b == b.b && a.a == b.a
}

// The bottom left pixel.
fn corner(ptr<tk.harness_t> h):u32 {
    return h.pixel(0.0, h.height - 1.0)
}

fn appearance_selects_between_the_two_themes() {
    var ui = core.ui_core_new(tk.theme_light())
    var ctx = &ui.ctx
    ctx.set_themes(tk.theme_light(), tk.theme_dark())
    tk.check(!ctx.theme().is_dark(), 'light by default')

    ctx.set_system_dark(true)
    tk.check(ctx.theme().is_dark(), 'follows the system')
    ctx.set_appearance(core.APPEARANCE_LIGHT)
    tk.check(!ctx.theme().is_dark(), 'a fixed light appearance')
    ctx.set_appearance(core.APPEARANCE_DARK)
    ctx.set_system_dark(false)
    tk.check(ctx.theme().is_dark(), 'a fixed dark appearance')

    // A single theme ignores the appearance.
    var green = tk.theme_light().with_accent(r.color_hex(GREEN))
    ctx.set_theme(green)
    tk.check(ctx.theme().eq(green), 'the single theme')
    ctx.set_appearance(core.APPEARANCE_LIGHT)
    tk.check(ctx.theme().eq(green), 'the single theme, whatever the appearance')
}

// ---- Toggle: switches to dark by a click or, without input, on the next build ----

type toggle_t:core.app_t = struct {
    bool switching
    bool dark_at_top
    r.rect_t button
}

pub fn toggle_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.dark_at_top = ui.theme.is_dark()
    var button = ui.button('深色').response()
    self.button = button.rect()
    if button.clicked || self.switching {
        ui.set_appearance(core.APPEARANCE_DARK)
    }
}

fn appearance_set_by_a_click_applies_to_the_same_frame() {
    var app = toggle_t{}
    var h = light(core.app_runner_app_for(&app))
    var st = still()
    h.ctx().set_themes(st[0], st[1])
    h.frame()
    tk.check(corner(&h) == hex(st[0].background), 'light before')

    h.click_at(app.button.x + 4.0, app.button.y + 4.0)
    tk.check(app.dark_at_top, 'content before the button is still built with the old theme')
    tk.check(corner(&h) == hex(st[1].background), 'dark in the frame of the click')
}

fn theme_set_without_input_rebuilds_within_the_frame() {
    var app = toggle_t{}
    var h = light(core.app_runner_app_for(&app))
    var st = still()
    h.ctx().set_themes(st[0], st[1])
    h.frame()
    app.switching = true
    h.frame()
    tk.check(app.dark_at_top, 'built again with the new theme')
    tk.check(corner(&h) == hex(st[1].background), 'dark in the same frame')
}

// ---- Text: a text and a primary button ----

type text_app_t:core.app_t = struct {
    r.rect_t button
}

pub fn text_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.text('文字').show()
    self.button = ui.button('确定').primary().response().rect()
}

fn font_size_changes_the_layout() {
    var app = text_app_t{}
    var h = light(core.app_runner_app_for(&app))
    h.frame()
    var before = app.button.y
    h.ctx().set_theme(tk.theme_light().with_font_size(28.0))
    h.frame()
    h.frame()
    tk.check(app.button.y > before, tk.cat3(tk.itoa(before as int), ' → ', tk.itoa(app.button.y as int)))
}

fn accent_reaches_the_painted_button() {
    var app = text_app_t{}
    var h = themed(tk.theme_light().with_accent(r.color_hex(GREEN)), core.app_runner_app_for(&app))
    var x = app.button.x + 4.0
    var y = app.button.y + app.button.h / 2.0
    tk.check(h.pixel(x, y) == GREEN as u32, 'the button is painted with the accent')
}

fn derived_tokens_follow_the_accent() {
    var yellow = tk.theme_light().with_accent(r.color_hex(0xfacc15))
    tk.check(hex(yellow.accent_foreground) == 0x000000 as u32, 'dark text on yellow')
    tk.check(same_color(yellow.ring, r.color_hex(0xfacc15).alpha(tk.theme_light().ring.a)), 'the ring follows the accent')
    tk.check(!same_color(yellow.accent_hover, yellow.accent), 'a hover of its own')
    var blue = tk.theme_dark().with_accent(r.color_hex(0x2563eb))
    tk.check(hex(blue.accent_foreground) == 0xffffff as u32, 'light text on blue')

    var large = tk.theme_light().with_font_size(21.0)
    tk.check(large.font_size_sm == 18.0 && large.font_size_heading == 27.0 && large.font_size_title == 36.0, 'the sizes follow the body')
    tk.check(tk.theme_light().with_radius(12.0).radius == 12.0, 'the radius')
}

// ---- Sizes: the height of each control ----

type sizes_t:core.app_t = struct {
    string text
    f64 number
    int choice
    vec<core.select_option_t> options
    vec<core.ui_tab_t> tab_list
    vec<f32> heights
}

pub fn sizes_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.heights = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    ui.column().w_px(400.0).gap(4.0).children(fn(ptr<core.ui_core_t> ui) {
        self.heights.push(ui.button('小').small().response().rect().h)
        self.heights.push(ui.button('中').response().rect().h)
        self.heights.push(ui.button('大').large().response().rect().h)
        self.heights.push(ui.text_input(&self.text).response().rect().h)
        self.heights.push(ui.text_input(&self.text).small().response().rect().h)
        self.heights.push(ui.select_box(&self.choice, self.options).response().rect().h)
        self.heights.push(ui.number_input(&self.number, 0.0, 9.0, false).response().rect().h)
        self.heights.push(ui.tabs(&self.choice, self.tab_list).response().rect().h)
    })
}

fn heights_of(core.theme_t theme):vec<f32> {
    var options = vec<core.select_option_t>.alloc(&ac.heap, core.select_option_t{}, 0)
    options.push(core.select_option(0, '甲'))
    options.push(core.select_option(1, '乙'))
    var tab_list = vec<core.ui_tab_t>.alloc(&ac.heap, core.ui_tab_t{}, 0)
    tab_list.push(core.ui_tab(0, '甲'))
    tab_list.push(core.ui_tab(1, '乙'))
    var app = sizes_t{text: '', options: options, tab_list: tab_list, heights: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)}
    var h = themed(theme, core.app_runner_app_for(&app))
    return app.heights
}

fn heights_are(vec<f32> got, f32 sm, f32 md, f32 lg):bool {
    if got.len() != 8 { return false }
    [f32; 8] want = [sm, md, lg, md, sm, md, md, md]
    var i = 0
    for i < 8 {
        if got[i] != want[i] {
            println('  control', i, 'is', got[i], 'tall, not', want[i])
            return false
        }
        i += 1
    }
    return true
}

fn controls_take_their_height_from_the_theme() {
    var t = tk.theme_light()
    tk.check(heights_are(heights_of(t), t.control_height_sm, t.control_height, t.control_height_lg), 'the theme heights')

    var dense = tk.theme_light().compact()
    tk.check(dense.control_height < t.control_height, 'compact is lower')
    tk.check(heights_are(heights_of(dense), dense.control_height_sm, dense.control_height, dense.control_height_lg), 'the compact heights')
    // Rows shrink with the controls.
    tk.check(dense.row_height == 24.0, 'compact rows')
    tk.check(dense.row_height < t.row_height && dense.row_height <= dense.control_height, 'rows no taller than controls')
}

fn sum(r.color_t c):f32 {
    return c.r + c.g + c.b
}

fn pressed_danger_differs_from_hovered_as_accent_does() {
    [core.theme_t; 2] themes = [tk.theme_light(), tk.theme_dark()]
    var k = 0
    for k < 2 {
        var t = themes[k]
        tk.check(!same_color(t.danger_active, t.danger_hover), 'pressed is not hovered')
        tk.check(!same_color(t.danger_active, t.danger), 'pressed is not at rest')
        // Pressed sits on the same side of the base color as the accent's.
        var accent = sum(t.accent_active) < sum(t.accent)
        tk.check((sum(t.danger_active) < sum(t.danger)) == accent, 'the same side as the accent')
        k += 1
    }
    var l = tk.theme_light()
    tk.check(sum(l.danger_active) < sum(l.danger_hover), 'pressed darker than hovered')
}

fn a_new_theme_fades_in_once_something_is_shown() {
    var app = toggle_t{}
    var h = light(core.app_runner_app_for(&app))
    h.ctx().set_themes(tk.theme_light(), tk.theme_dark())
    h.frame()
    app.switching = true
    var frame = 0.016
    tk.check(h.advance(frame).repaint, 'asks for the next frames of the fade')
    var seen = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    for h.advance(frame).repaint {
        seen.push(corner(&h))
        if seen.len() >= 60 {
            tk.check(false, 'the fade ends')
            break
        }
    }
    var light_bg = hex(tk.theme_light().background)
    var dark_bg = hex(tk.theme_dark().background)
    var between = false
    var i = 0
    for i < seen.len() {
        if seen[i] != light_bg && seen[i] != dark_bg { between = true }
        i += 1
    }
    tk.check(between, 'in between on the way')
    tk.check(corner(&h) == dark_bg, 'dark at the end')
    tk.check(h.ctx().theme().eq(tk.theme_dark()), 'the dark theme at the end')
}

// ---- Every: sets the same theme each build ----

type every_t:core.app_t = struct {
    bool on
}

pub fn every_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.on { ui.set_theme(tk.theme_dark()) }
    ui.text('x').show()
}

fn a_theme_set_every_frame_still_arrives() {
    // Setting the same theme again must not start its fade over.
    var app = every_t{}
    var h = light(core.app_runner_app_for(&app))
    app.on = true
    h.frame()
    h.advance(1.0)
    tk.check(h.ctx().theme().eq(tk.theme_dark()), 'arrives')
}

fn a_set_font_size_is_the_same_on_every_platform() {
    var standard = tk.theme_light().with_font_size(14.0)
    tk.check(standard.font_size == 14.0 && standard.font_size_sm == 12.0 && standard.font_size_heading == 18.0 && standard.font_size_title == 24.0, 'standard text')
    tk.check(standard.control_height_sm == 24.0 && standard.control_height == 32.0 && standard.control_height_lg == 40.0 && standard.row_height == 28.0, 'standard heights')
    var mac = tk.theme_dark().with_font_size(13.0)
    tk.check(mac.font_size == 13.0 && mac.font_size_sm == 11.0 && mac.font_size_heading == 17.0 && mac.font_size_title == 22.0, 'smaller text')
    tk.check(mac.control_height_sm == 24.0 && mac.control_height == 32.0 && mac.control_height_lg == 40.0 && mac.row_height == 28.0, 'smaller text keeps the controls')
    var d = tk.theme_light()
    var same_standard = d.font_size == 14.0 && d.font_size_sm == 12.0 && d.font_size_heading == 18.0 && d.font_size_title == 24.0
    var same_mac = d.font_size == 13.0 && d.font_size_sm == 11.0 && d.font_size_heading == 17.0 && d.font_size_title == 22.0
    tk.check(same_standard || same_mac, 'the default is one of the two')
}

// ---- Eased: each pass's value of a transition to `target` ----

type eased_t:core.app_t = struct {
    core.motion_t motion
    f32 target
    vec<f32> shown
}

pub fn eased_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var t = ui.animate_key_with('value', self.target, self.motion)
    self.shown.push(t)
}

// The values shown from 0 toward 1 in frames 20 ms apart, with `theme`.
fn eased(core.theme_t theme, core.motion_t motion, int frames):(vec<f32>, bool) {
    var app = eased_t{motion: motion, shown: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)}
    var h = themed(theme, core.app_runner_app_for(&app))
    app.target = 1.0
    var repaint = false
    var i = 0
    for i < frames {
        app.shown = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
        repaint = h.advance(0.02).repaint
        i += 1
    }
    return (app.shown, repaint)
}

fn a_transition_takes_its_own_duration() {
    // The first frame after a still one advances by a 60 Hz frame, the rest by 20 ms each.
    var motion = core.motion_new(0.2).linear()
    var before_end = eased(tk.theme_light(), motion, 10)
    tk.check(before_end[0].len() > 0 && before_end[0][0] < 1.0 && before_end[1], 'still on the way')
    var at_end = eased(tk.theme_light(), motion, 11)
    tk.check(at_end[0].len() == 1 && at_end[0][0] == 1.0, 'there after its duration')
    tk.check(!at_end[1], 'no redraws once it arrives')
}

fn first(core.motion_t motion):f32 {
    var e = eased(tk.theme_light(), motion, 1)
    return e[0][0]
}

fn a_transition_follows_its_curve() {
    var linear = first(core.motion_new(0.2).linear())
    tk.check(first(core.motion_new(0.2).ease_in()) < linear, 'ease in starts slower')
    tk.check(first(core.motion_new(0.2).ease_out()) > linear, 'ease out starts faster')
    tk.check(first(core.motion_new(0.2).cubic_bezier(0.9, 0.0, 1.0, 0.1)) < linear, 'a slow curve')
}

fn motion_effects_turn_off_by_effect_and_survive_the_master_switch() {
    var theme = tk.theme_light().with_motion_effect(core.MOTION_EFFECT_SCROLL, false)
    tk.check(!theme.motion_enabled(core.MOTION_EFFECT_SCROLL), 'scroll off')
    tk.check(theme.motion_enabled(core.MOTION_EFFECT_REORDER), 'reorder on')
    tk.check(theme.motion_enabled(core.MOTION_EFFECT_FEEDBACK), 'feedback on')

    var effects = core.motion_effects_all()
    effects.reorder = false
    var chosen = tk.theme_light().with_motion_effects(effects)
    tk.check(!chosen.motion_enabled(core.MOTION_EFFECT_REORDER), 'reorder off')
    tk.check(chosen.motion_enabled(core.MOTION_EFFECT_SCROLL), 'scroll on')

    // The master switch turns everything off; bringing it back restores the choices.
    var off = chosen
    off.motion = 0.0
    tk.check(!off.motion_enabled(core.MOTION_EFFECT_SCROLL), 'all off: scroll')
    tk.check(!off.motion_enabled(core.MOTION_EFFECT_FEEDBACK), 'all off: feedback')
    var back = off
    back.motion = tk.theme_light().motion
    tk.check(back.eq(chosen), 'the choices restored')
    tk.check(!back.motion_enabled(core.MOTION_EFFECT_REORDER), 'reorder still off')
}

fn a_theme_without_motion_turns_transitions_off() {
    var st = still()
    var e = eased(st[0], core.motion_new(0.5).ease_in_out(), 1)
    tk.check(e[0].len() == 1 && e[0][0] == 1.0, 'there at once')
    tk.check(!e[1], 'no redraws')
}

// ---- Sprung: a spring toward `target`, snapped to `snap` once when asked ----

type sprung_t:core.app_t = struct {
    f32 target
    f32 shown
    bool has_snap
    f32 snap
}

pub fn sprung_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if self.has_snap {
        self.has_snap = false
        self.shown = ui.snap_spring('x', self.snap)
    } else {
        self.shown = ui.spring('x', self.target)
    }
}

fn sprung(ptr<sprung_t> app):tk.harness_t {
    return tk.harness_with(tk.setup_new().motion(true), core.app_runner_app_for(app))
}

fn a_spring_reversal_keeps_its_velocity() {
    var app = sprung_t{}
    var h = sprung(&app)
    app.target = 1.0
    h.frame()
    var k = 0
    for k < 4 {
        h.advance(0.016)
        k += 1
    }
    var a = app.shown
    h.advance(0.016)
    var b = app.shown
    app.target = 0.0
    h.advance(0.016)
    var c = app.shown
    tk.check(a < b, 'moves toward 1')
    tk.check(c > b, 'keeps moving briefly')
    h.settle()
    tk.check(app.shown == 0.0, 'comes to rest at the new target')
}

fn sample(f64 dt, int steps):f32 {
    var app = sprung_t{}
    var h = sprung(&app)
    app.target = 1.0
    h.frame()
    var i = 0
    for i < steps {
        h.advance(dt)
        i += 1
    }
    return app.shown
}

// ---- Recorded: every layout pass of a frame ----

type recorded_t:core.app_t = struct {
    f32 target
    vec<f32> shown
}

pub fn recorded_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.shown.push(ui.spring('x', self.target))
}

fn a_spring_reads_the_same_at_60_and_120_hz_and_advances_once_per_frame() {
    var slow = sample(0.016, 8)
    var fast = sample(0.008, 16)
    var gap = slow - fast
    if gap < 0.0 { gap = -gap }
    tk.check(gap < 0.0001, 'the same at 60 and 120 Hz')

    var app = recorded_t{shown: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)}
    var h = tk.harness_with(tk.setup_new().motion(true), core.app_runner_app_for(&app))
    h.frame()
    app.shown = vec<f32>.alloc(&ac.heap, 0.0 as f32, 0)
    app.target = 1.0
    h.input().pressed = true
    h.input().down = true
    var out = h.advance(0.016)
    tk.check(app.shown.len() > 1, 'more than one layout pass')
    var same = true
    var i = 1
    for i < app.shown.len() {
        if app.shown[i] != app.shown[0] { same = false }
        i += 1
    }
    tk.check(same, 'each pass sees the same value')
    tk.check(app.shown.len() > 0 && app.shown[0] > 0.0 && out.repaint, 'moved and moving')
}

fn spring_motion_off_snaps_and_clears_velocity_and_snap_resets_at_rest() {
    var app = sprung_t{}
    var h = sprung(&app)
    app.target = 1.0
    h.frame()
    h.advance(0.016)
    tk.check(app.shown > 0.0 && app.shown < 1.0, 'on the way')

    // Turning motion off snaps to the target and stops asking for frames.
    var st = still()
    h.ctx().set_theme(st[0])
    var out = h.advance(0.016)
    tk.check(app.shown == 1.0, 'snapped')
    tk.check(!out.repaint, 'settled')

    // Turning it back on starts from rest, with no velocity from before.
    h.ctx().set_theme(tk.theme_light())
    app.target = 0.0
    h.frame()
    tk.check(app.shown == 1.0, 'no time has passed')
    h.advance(0.016)
    tk.check(app.shown < 1.0, 'starts from rest')

    // Snapping places it at a value at rest, too.
    app.target = 1.0
    h.advance(0.016)
    tk.check(app.shown < 1.0, 'turning around')
    app.has_snap = true
    app.snap = 5.0
    h.frame()
    tk.check(app.shown == 5.0, 'snapped to 5')
    app.target = 0.0
    h.frame()
    tk.check(app.shown == 5.0, 'still at 5')
    h.advance(0.016)
    tk.check(app.shown < 5.0, 'snap cleared velocity')
}

// ---- Scoped: a checked box under the app's theme and one under a scoped accent ----

type scoped_t:core.app_t = struct {
    r.color_t accent
    bool dark
    core.theme_t dark_theme
    int builds
    [r.rect_t; 2] boxes
}

pub fn scoped_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.builds += 1
    var on = true
    self.boxes[0] = ui.checkbox_mut(&on, '应用').response().rect()
    var scoped = ui.theme.with_accent(self.accent)
    ui.with_theme(scoped, fn(ptr<core.ui_core_t> ui) {
        var also = true
        self.boxes[1] = ui.checkbox_mut(&also, '局部').response().rect()
        if self.dark { ui.set_theme(self.dark_theme) }
    })
}

// Above the check mark.
fn fill(ptr<tk.harness_t> h, r.rect_t b):u32 {
    return h.pixel(b.x + 8.0, b.y + 2.0)
}

fn a_scoped_theme_paints_its_part_without_another_pass() {
    var st = still()
    var app = scoped_t{accent: r.color_hex(GREEN), dark_theme: st[1]}
    var h = themed(st[0], core.app_runner_app_for(&app))
    tk.check(fill(&h, app.boxes[0]) == hex(st[0].accent), 'the app box has the app accent')
    tk.check(fill(&h, app.boxes[1]) == GREEN as u32, 'the scoped box has its accent')

    // Only the scoped part changes, in a single pass.
    app.accent = r.color_hex(0x2563eb)
    app.builds = 0
    h.frame()
    tk.check(app.builds == 1, 'a single pass')
    tk.check(fill(&h, app.boxes[0]) == hex(st[0].accent), 'the app box keeps its accent')
    tk.check(fill(&h, app.boxes[1]) == 0x2563eb as u32, 'the scoped box takes the new one')

    // Setting the app's theme within the scope applies to the app.
    app.dark = true
    h.frame()
    tk.check(corner(&h) == hex(st[1].background), 'the window turns dark')
    tk.check(fill(&h, app.boxes[0]) == hex(st[1].accent), 'the app box has the dark accent')
    // The part of the Rust test that panics within the scope has no counterpart: a nax build
    // does not unwind. A build always starts with the app's theme (ui_core_t.begin_build).
}

// ---- Switch: a switch under a scoped theme whose off thumb may differ ----

type switch_app_t:core.app_t = struct {
    bool has_thumb
    r.color_t thumb
    bool on
}

pub fn switch_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var theme = ui.theme
    if self.has_thumb { theme.switch_thumb_off = self.thumb }
    ui.with_theme(theme, fn(ptr<core.ui_core_t> ui) {
        ui.switch_mut(&self.on, 'Sync').show()
    })
}

fn thumb_at(ptr<tk.harness_t> h, r.rect_t rect, f32 x):u32 {
    return h.pixel(rect.x + x, rect.y + 10.0)
}

fn switch_thumb_color_follows_theme_only_while_off() {
    var base = tk.theme_dark()
    var app = switch_app_t{}
    var h = themed(base, core.app_runner_app_for(&app))
    var rect = h.only(core.ACCESS_ROLE_SWITCH).rect()
    // At rest these sample the off and on thumb centers, respectively.
    var white = 0xffffff as u32
    var pale = 0xd8dfeb as u32
    tk.check(thumb_at(&h, rect, 10.0) == white, 'a white thumb')

    app.has_thumb = true
    app.thumb = r.color_hex(pale)
    h.frame()
    tk.check(thumb_at(&h, rect, 10.0) == pale, 'the scoped thumb')
    tk.check(thumb_at(&h, rect, 26.0) == hex(base.border_strong), 'the track')

    app.on = true
    h.settle()
    app.has_thumb = false
    tk.check(h.frame().damaged == 0.0, 'nothing to redraw while on')
    tk.check(thumb_at(&h, rect, 26.0) == hex(base.accent_foreground), 'the on thumb')

    app.on = false
    h.settle()
    var pale_theme = base
    pale_theme.switch_thumb_off = r.color_hex(pale)
    h.ctx().set_theme(pale_theme)
    h.advance(0.032)
    var mid = thumb_at(&h, rect, 10.0)
    tk.check(mid != white && mid != pale, 'fading')
    h.settle()
    tk.check(thumb_at(&h, rect, 10.0) == pale, 'the new thumb')
}

fn text_scales_replace_each_other_exactly() {
    [f32; 5] scales = [0.85, 1.0, 1.25, 1.5, 2.25]
    // Both platform sizes, and a denser theme.
    [core.theme_t; 3] bases = [tk.theme_light().with_font_size(14.0), tk.theme_light().with_font_size(13.0), tk.theme_dark().compact()]
    var b = 0
    for b < 3 {
        var base = bases[b]
        var i = 0
        for i < 5 {
            var from = scales[i]
            var scaled = base.with_text_scale(from)
            tk.check(scaled.with_text_scale(1.0).eq(base), 'back to 1')
            var j = 0
            for j < 5 {
                var to = scales[j]
                tk.check(scaled.with_text_scale(to).eq(base.with_text_scale(to)), 'from one scale to another')
                j += 1
            }
            // Sizes set on a scaled theme are at 1, and keep its scale.
            tk.check(scaled.with_font_size(16.0).eq(base.with_font_size(16.0).with_text_scale(from)), 'a font size on a scaled theme')
            tk.check(scaled.compact().eq(base.compact().with_text_scale(from)), 'compact on a scaled theme')
            i += 1
        }
        b += 1
    }
}

// ---- Scaled: the theme a window shows, a scoped theme, and text sized by the app ----

type scaled_t:core.app_t = struct {
    f32 label
    core.theme_t compact
    core.theme_t shown
    core.theme_t scoped
    f32 height
}

pub fn scaled_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var shown = ui.theme
    self.shown = shown
    ui.with_theme(self.compact, fn(ptr<core.ui_core_t> ui) {
        self.scoped = ui.theme
    })
    var label = self.label
    var column = ui.column().children_with_response(fn(ptr<core.ui_core_t> ui) {
        ui.text('Label').text_size(label).show()
    })
    self.height = column.rect().h
    // Passed back, the theme shown does not compound the scale.
    ui.set_theme(shown.with_accent(r.color_hex(GREEN)))
}

fn run_scaled(ptr<scaled_t> app, f32 scale):tk.harness_t {
    var base = tk.theme_light().with_font_size(14.0)
    var h = themed(base, core.app_runner_app_for(app))
    h.ctx().set_system_text_scale(scale)
    var i = 0
    for i < 3 {
        h.frame()
        i += 1
    }
    return h
}

fn the_text_size_scales_each_theme_once() {
    var compact = tk.theme_light().with_font_size(14.0).compact()
    var app = scaled_t{label: 20.0, compact: compact}
    var h = run_scaled(&app, 1.5)
    tk.check(app.shown.font_size == 21.0 && app.shown.control_height == 40.0, 'the window shows the theme at 1.5')
    // A scoped theme is shown at the same scale.
    tk.check(app.scoped.font_size == 21.0 && app.scoped.control_height == 36.0, 'the scoped theme at 1.5')
    // 20 px of the app's grows as the theme's sizes do, to 27 px.
    var plain = scaled_t{label: 27.0, compact: compact}
    var other = run_scaled(&plain, 1.0)
    tk.check(app.height == plain.height, 'the app text grows as the theme does')
    // A fixed scale of 1 ignores the system's.
    h.ctx().set_text_scale(core.text_scale_fixed(1.0))
    tk.check(h.ctx().theme().font_size == 14.0, 'a fixed scale')
}

fn main() {
    appearance_selects_between_the_two_themes()
    appearance_set_by_a_click_applies_to_the_same_frame()
    theme_set_without_input_rebuilds_within_the_frame()
    font_size_changes_the_layout()
    accent_reaches_the_painted_button()
    derived_tokens_follow_the_accent()
    controls_take_their_height_from_the_theme()
    pressed_danger_differs_from_hovered_as_accent_does()
    a_new_theme_fades_in_once_something_is_shown()
    a_theme_set_every_frame_still_arrives()
    a_set_font_size_is_the_same_on_every_platform()
    a_transition_takes_its_own_duration()
    a_transition_follows_its_curve()
    motion_effects_turn_off_by_effect_and_survive_the_master_switch()
    a_theme_without_motion_turns_transitions_off()
    a_spring_reversal_keeps_its_velocity()
    a_spring_reads_the_same_at_60_and_120_hz_and_advances_once_per_frame()
    spring_motion_off_snaps_and_clears_velocity_and_snap_resets_at_rest()
    a_scoped_theme_paints_its_part_without_another_pass()
    switch_thumb_color_follows_theme_only_while_off()
    text_scales_replace_each_other_exactly()
    the_text_size_scales_each_theme_once()
    tk.report('theme')
}
