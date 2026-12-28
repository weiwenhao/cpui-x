mod testkit

import allocator as ac
import libc
import cpui.src.core
import cpui.src.font.{
    FONT_HAN_SIMPLIFIED, FONT_PLATFORM_WEB, font_catalog_new, font_set_default, font_set_t, font_spec_path,
    font_system_load_catalog, font_system_t, text_antialias_grayscale,
}
import cpui.src.render as r

// Port of crates/cpui-test (harness.rs, element.rs): drives an app through the same frames a
// window gives it, drawn offscreen, and finds widgets the way assistive technology does.
//
// Fonts: the harness draws with the platform's fonts, as the other nax tests do (Rust's harness
// embeds Inter and Geist Mono). The clock is the harness's own and moves only with advance and
// settle. Assertions are plain checks: `check` counts and prints a failure, as the other tests do.

pub f64 REFRESH = 1.0 / 60.0
pub f64 SETTLE_LIMIT = 10.0

pub int g_pass = 0
pub int g_fail = 0

pub fn check(bool ok, string name) {
    if ok {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', name)
    }
}

// Prints the totals in the form the test runner reads.
pub fn report(string name) {
    println(name, 'tests:', g_pass, 'passed,', g_fail, 'failed')
}

// A failed check with what it was about.
pub fn fail(string what, string name) {
    g_fail += 1
    println('FAIL:', what, name)
}

pub fn near(f32 a, f32 b):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d < (0.001 as f32)
}

pub fn within(f32 a, f32 b, f32 tolerance):bool {
    var d = a - b
    if d < 0.0 { d = -d }
    return d <= tolerance
}

// ---- Strings (x mode has no string +) ----

// `a` then `b`, in a new string.
pub fn cat(string a, string b):string {
    var n = a.len() + b.len()
    [u8; 1] zero = [0]
    var out = string.alloc(&ac.heap, &zero[0] as anyptr, n)
    if a.len() > 0 { libc.memmove(out.ref(), a.ref(), a.len() as u64) }
    if b.len() > 0 { libc.memmove((out.ref() as int + a.len()) as anyptr, b.ref(), b.len() as u64) }
    return out
}

pub fn cat3(string a, string b, string c):string {
    return cat(cat(a, b), c)
}

// `v` in decimal.
pub fn itoa(int v):string {
    [u8; 24] buf = []
    var n = v
    var neg = n < 0
    if neg { n = -n }
    var i = 24
    if n == 0 {
        i -= 1
        buf[i] = 48
    }
    for n > 0 {
        i -= 1
        buf[i] = (48 + n % 10) as u8
        n = n / 10
    }
    if neg {
        i -= 1
        buf[i] = 45
    }
    [u8; 1] zero = [0]
    var out = string.alloc(&ac.heap, &zero[0] as anyptr, 24 - i)
    libc.memmove(out.ref(), &buf[i] as anyptr, (24 - i) as u64)
    return out
}

// macOS keeps the command key as the shortcut key and its own font sizes.
pub fn is_apple():bool {
    return core.platform_native_backend_name() == 'appkit-dynamic'
}

pub fn theme_light():core.theme_t {
    return core.theme_light(is_apple())
}

pub fn theme_dark():core.theme_t {
    return core.theme_dark(is_apple())
}

// ---------------------------------------------------------------------------
// Setup
// ---------------------------------------------------------------------------

// Setup: how a harness starts. 800 × 600 at scale 1, the light theme, without motion.
pub type setup_t = struct {
    f32 width
    f32 height
    f32 at_scale
    core.theme_t with_theme
    bool with_motion
    // Setup::fonts: the fonts set by `fonts`; without, the platform's (see the note above).
    bool has_fonts
    font_set_t with_fonts
}

pub fn setup_new():setup_t {
    return setup_t{width: 800.0, height: 600.0, at_scale: 1.0, with_theme: theme_light(), with_motion: false}
}

pub fn setup_t.size(self, f32 width, f32 height):setup_t {
    var s = self
    s.width = width
    s.height = height
    return s
}

pub fn setup_t.scale(self, f32 scale):setup_t {
    var s = self
    s.at_scale = scale
    return s
}

pub fn setup_t.theme(self, core.theme_t theme):setup_t {
    var s = self
    s.with_theme = theme
    return s
}

// With motion, the theme's transitions run as set; without, every one ends at once.
pub fn setup_t.motion(self, bool motion):setup_t {
    var s = self
    s.with_motion = motion
    return s
}

// Setup::fonts: draws with `fonts`, such as those of `fonts()`, which are the same on every
// machine.
pub fn setup_t.fonts(self, font_set_t fonts):setup_t {
    var s = self
    s.has_fonts = true
    s.with_fonts = fonts
    return s
}

// lib.rs fonts: Inter for the interface and Geist Mono for monospaced text, kept in
// assets/fonts (Rust builds them into the test program; here they are read from the package
// directory the tests run in).
pub fn fonts():font_set_t {
    var fs = font_set_default()
    fs.ui.push(font_spec_path('assets/fonts/Inter-Regular.ttf'))
    fs.ui.push(font_spec_path('assets/fonts/Inter-SemiBold.ttf'))
    fs.mono.push(font_spec_path('assets/fonts/GeistMono-Regular.ttf'))
    return fs
}

// A font system whose interface font is the `len` bytes at `data`, and nothing else.
pub fn font_system_of(anyptr data, int len):font_system_t {
    var catalog = font_catalog_new()
    catalog.add_face('/fonts/test.ttf', data, len, 0 as u32)
    var fonts = font_set_default()
    fonts.ui.push(font_spec_path('/fonts/test.ttf'))
    return font_system_load_catalog(fonts, catalog, FONT_PLATFORM_WEB, FONT_HAN_SIMPLIFIED, 'en', false, '')
}

// ---------------------------------------------------------------------------
// Element
// ---------------------------------------------------------------------------

// Element: a widget as assistive technology sees it.
pub type element_t = struct {
    u64 id
    core.access_tree_node_t node
}

// Element::name: the label, or the words of a label.
pub fn element_t.name(self):string {
    if self.node.has_label { return self.node.label }
    if self.node.role == core.ACCESS_ROLE_LABEL && self.node.has_value { return self.node.value }
    return ''
}

pub fn element_t.has_name(self):bool {
    if self.node.has_label { return true }
    return self.node.role == core.ACCESS_ROLE_LABEL && self.node.has_value
}

pub fn element_t.rect(self):r.rect_t {
    return self.node.bounds
}

pub fn element_t.center(self):(f32, f32) {
    var b = self.node.bounds
    return (b.x + b.w / 2.0, b.y + b.h / 2.0)
}

pub fn element_t.exists(self):bool {
    return self.id != 0
}

pub fn rect_center(r.rect_t rect):(f32, f32) {
    return (rect.x + rect.w / 2.0, rect.y + rect.h / 2.0)
}

// Prints the names of `elements`, one a line, after a failed lookup.
fn print_names(vec<element_t> elements) {
    var i = 0
    for i < elements.len() {
        if elements[i].has_name() {
            println('  shown:', elements[i].name())
        } else {
            println('  shown: (unnamed)')
        }
        i += 1
    }
}

// ---------------------------------------------------------------------------
// Harness
// ---------------------------------------------------------------------------

pub type harness_t = struct {
    core.app_runner_t runner
    core.offscreen_t target
    core.frame_output_t output
    f64 now
    f32 width
    f32 height
    f32 scale
    bool has_fonts
    font_set_t fonts
}

// harness.rs target: a target of `width` × `height` logical pixels at `scale`, drawing with
// `fonts` when it has them.
fn harness_target(f32 width, f32 height, f32 scale, bool has_fonts, font_set_t fonts):core.offscreen_t {
    if has_fonts { return core.offscreen_with_fonts(width, height, scale, fonts) }
    return core.offscreen_new(width, height, scale)
}

// Harness::with: runs `app` as `setup` says, its first frame drawn.
pub fn harness_with(setup_t setup, core.app_runner_app_t app):harness_t {
    var theme = setup.with_theme
    if !setup.with_motion { theme.motion = 0.0 }
    var h = harness_t{
        runner: core.app_runner_new_theme(app, setup.width, setup.height, theme),
        target: harness_target(setup.width, setup.height, setup.at_scale, setup.has_fonts, setup.with_fonts),
        now: 1.0,
        width: setup.width,
        height: setup.height,
        scale: setup.at_scale,
        has_fonts: setup.has_fonts,
        fonts: setup.with_fonts,
    }
    // harness.rs with: the system's setting differs from one machine to another.
    h.runner.ui.ctx.set_text_antialias(text_antialias_grayscale())
    h.runner.start()
    h.frame()
    return h
}

// Harness::new: an 800 × 600 window.
pub fn harness_new(core.app_runner_app_t app):harness_t {
    return harness_with(setup_new(), app)
}

// common.rs sized: a window of `width` × `height` logical pixels.
pub fn sized(core.app_runner_app_t app, f32 width, f32 height):harness_t {
    return harness_with(setup_new().size(width, height), app)
}

// common.rs window: a 400 × 300 window, the size most of the tests are written for.
pub fn window(core.app_runner_app_t app):harness_t {
    return sized(app, 400.0, 300.0)
}

pub fn harness_t.ui(*self):ptr<core.ui_core_t> {
    return &self.runner.ui
}

pub fn harness_t.ctx(*self):ptr<core.context_core_t> {
    return &self.runner.ui.ctx
}

pub fn harness_t.input(*self):ptr<core.input_frame_t> {
    return &self.runner.ui.ctx.input
}

// Harness::frame: draws a frame at the harness's time, with the input set since the last one.
pub fn harness_t.frame(*self):core.frame_output_t {
    self.output = self.target.frame(&self.runner, self.now)
    return self.output
}

// Harness::resize: the window becomes `width` × `height`; the interface keeps its state.
pub fn harness_t.resize(*self, f32 width, f32 height):core.frame_output_t {
    self.width = width
    self.height = height
    self.target.target.pixels.deinit()
    self.target = harness_target(width, height, self.scale, self.has_fonts, self.fonts)
    return self.frame()
}

// Harness::advance: frames as a 60 Hz display shows them while the interface asks, or when it
// wakes, then the frame at the end.
pub fn harness_t.advance(*self, f64 seconds):core.frame_output_t {
    var end = self.now + seconds
    for true {
        var next = self.now + REFRESH
        if !self.output.repaint {
            if !self.output.has_wake { break }
            if self.output.wake > next { next = self.output.wake }
        }
        if next + REFRESH > end { break }
        self.now = next
        self.frame()
    }
    self.now = end
    return self.frame()
}

// Harness::settle: a frame, then one each refresh while the interface asks for the next.
pub fn harness_t.settle(*self):core.frame_output_t {
    var end = self.now + SETTLE_LIMIT
    var output = self.frame()
    for output.repaint {
        if self.now >= end {
            check(false, 'the interface still asks for the next frame after 10 s')
            return output
        }
        self.now += REFRESH
        output = self.frame()
    }
    return output
}

pub fn harness_t.snapshot(*self):r.snapshot_t {
    return self.target.snapshot()
}

// The colour at (x, y) of the last frame, as 0xRRGGBB.
pub fn harness_t.pixel(*self, f32 x, f32 y):u32 {
    var image = self.target.snapshot()
    return image.pixels[((y as u32) * image.width + (x as u32)) as int] & (0x00ffffff as u32)
}

// ---- Finding widgets ----

// Harness::all: every widget with `role`, in the order of the tree.
pub fn harness_t.all(*self, int role):vec<element_t> {
    var out = vec<element_t>.alloc(&ac.heap, element_t{}, 0)
    var tree = self.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.role == role { out.push(element_t{id: node.id, node: node}) }
        i += 1
    }
    return out
}

// Harness::find: the widget with `role` named `name`, if one is shown.
pub fn harness_t.find(*self, int role, string name):(bool, element_t) {
    var all = self.all(role)
    var found = element_t{}
    var count = 0
    var i = 0
    for i < all.len() {
        if all[i].has_name() && all[i].name() == name {
            found = all[i]
            count += 1
        }
        i += 1
    }
    if count > 1 { fail('more than one widget with the role is named', name) }
    return (count > 0, found)
}

// Harness::get: the widget with `role` named `name`; a failed check when none is shown.
pub fn harness_t.get(*self, int role, string name):element_t {
    var found = self.find(role, name)
    if found[0] { return found[1] }
    var there = self.all(role)
    if there.len() == 0 {
        fail('no widget with the role is shown, looking for', name)
    } else {
        fail('no widget with the role is named', name)
        print_names(there)
    }
    return found[1]
}

// Harness::only: the one widget with `role`.
pub fn harness_t.only(*self, int role):element_t {
    var all = self.all(role)
    if all.len() == 1 { return all[0] }
    if all.len() == 0 {
        check(false, 'no widget with the role is shown')
        return element_t{}
    }
    check(false, 'several widgets with the role are shown')
    print_names(all)
    return all[0]
}

// Harness::focused: the widget with keyboard focus, if any.
pub fn harness_t.focused(*self):(bool, element_t) {
    var tree = self.runner.ui.accessibility()
    var i = 0
    for i < tree.nodes.len() {
        var node = tree.nodes[i]
        if node.id == tree.focus {
            // Nothing focused is reported as the window.
            if node.role == core.ACCESS_ROLE_WINDOW { return (false, element_t{}) }
            return (true, element_t{id: node.id, node: node})
        }
        i += 1
    }
    return (false, element_t{})
}

// The name of the focused widget, or '' with none.
pub fn harness_t.focused_name(*self):string {
    var focused = self.focused()
    if !focused[0] { return '' }
    return focused[1].name()
}

fn harness_t.point(*self, int role, string name):(f32, f32) {
    var at = self.get(role, name).center()
    if at[0] < 0.0 || at[1] < 0.0 || at[0] >= self.width || at[1] >= self.height {
        fail('outside the window, scroll it into view first:', name)
    }
    return at
}

// ---- The pointer ----

pub fn harness_t.click(*self, int role, string name):core.frame_output_t {
    var at = self.point(role, name)
    return self.click_at(at[0], at[1])
}

pub fn harness_t.double_click(*self, int role, string name):core.frame_output_t {
    var at = self.point(role, name)
    self.click_at(at[0], at[1])
    return self.click_at(at[0], at[1])
}

pub fn harness_t.secondary_click(*self, int role, string name):core.frame_output_t {
    var at = self.point(role, name)
    return self.secondary_click_at(at[0], at[1])
}

pub fn harness_t.hover(*self, int role, string name):core.frame_output_t {
    var at = self.point(role, name)
    return self.move_to(at[0], at[1])
}

fn harness_t.at(*self, f32 x, f32 y) {
    var input = &self.runner.ui.ctx.input
    input.has_pointer = true
    input.pointer_x = x
    input.pointer_y = y
}

pub fn harness_t.click_at(*self, f32 x, f32 y):core.frame_output_t {
    self.press_at(x, y)
    return self.release_at(x, y)
}

pub fn harness_t.secondary_click_at(*self, f32 x, f32 y):core.frame_output_t {
    self.at(x, y)
    self.runner.ui.ctx.input.secondary = true
    return self.frame()
}

pub fn harness_t.press_at(*self, f32 x, f32 y):core.frame_output_t {
    self.at(x, y)
    var input = &self.runner.ui.ctx.input
    input.pressed = true
    input.down = true
    return self.frame()
}

pub fn harness_t.move_to(*self, f32 x, f32 y):core.frame_output_t {
    self.at(x, y)
    return self.frame()
}

pub fn harness_t.release_at(*self, f32 x, f32 y):core.frame_output_t {
    self.at(x, y)
    var input = &self.runner.ui.ctx.input
    input.released = true
    input.down = false
    return self.frame()
}

pub fn harness_t.press(*self):core.frame_output_t {
    var input = &self.runner.ui.ctx.input
    input.pressed = true
    input.down = true
    return self.frame()
}

pub fn harness_t.release(*self):core.frame_output_t {
    var input = &self.runner.ui.ctx.input
    input.released = true
    input.down = false
    return self.frame()
}

pub fn harness_t.drag_at(*self, f32 x0, f32 y0, f32 x1, f32 y1):core.frame_output_t {
    self.press_at(x0, y0)
    self.move_to(x1, y1)
    return self.release_at(x1, y1)
}

pub fn harness_t.middle_click_at(*self, f32 x, f32 y):core.frame_output_t {
    self.at(x, y)
    var input = &self.runner.ui.ctx.input
    input.middle_pressed = true
    input.middle_down = true
    self.frame()
    input = &self.runner.ui.ctx.input
    input.middle_released = true
    input.middle_down = false
    return self.frame()
}

// Harness::leave: the pointer leaves the window.
pub fn harness_t.leave(*self):core.frame_output_t {
    self.runner.ui.ctx.input.has_pointer = false
    return self.frame()
}

pub fn harness_t.scroll_at(*self, f32 x, f32 y, f32 dx, f32 dy):core.frame_output_t {
    self.at(x, y)
    var input = &self.runner.ui.ctx.input
    input.scroll_x = dx
    input.scroll = dy
    return self.frame()
}

// ---- The keyboard ----

// Harness::key: presses a named key (core.KEY_*) without modifiers.
pub fn harness_t.key(*self, int key):core.frame_output_t {
    return self.shortcut(core.shortcut_new_key(key))
}

// Harness::shortcut: presses a key with modifiers, as a window delivers it. A character without
// modifiers also types itself.
pub fn harness_t.shortcut(*self, core.shortcut_t shortcut):core.frame_output_t {
    var apple = is_apple()
    var input = &self.runner.ui.ctx.input
    var held_shift = input.shift
    var held_command = input.command
    var mods = shortcut.mods
    // The command key is the one a shortcut made for it holds.
    var command = core.shortcut_command(shortcut.key, apple).mods
    input.shift = input.shift || mods.shift
    input.command = input.command || (command.cmd && mods.cmd) || (command.ctrl && mods.ctrl)
    input.push_shortcut(shortcut, apple)
    var plain = !mods.cmd && !mods.ctrl && !mods.alt && !mods.shift
    if shortcut.key.kind == 0 && plain {
        [u8; 1] ch = [shortcut.key.ch as u8]
        input.push_text(string.alloc(&ac.heap, &ch[0] as anyptr, 1))
    }
    var output = self.frame()
    input = &self.runner.ui.ctx.input
    input.shift = held_shift
    input.command = held_command
    return output
}

// The platform's command shortcut for the character `ch`: Cmd on Apple, Ctrl elsewhere.
pub fn command(int ch):core.shortcut_t {
    return core.shortcut_command(core.keycode_char(ch), is_apple())
}

pub fn harness_t.hold_shift(*self, bool held) {
    self.runner.ui.ctx.input.shift = held
}

pub fn harness_t.hold_command(*self, bool held) {
    self.runner.ui.ctx.input.command = held
}

// Harness::compose: an input method shows `preedit`, not yet committed.
pub fn harness_t.compose(*self, string preedit):core.frame_output_t {
    var input = &self.runner.ui.ctx.input
    input.preedit = preedit
    input.has_preedit_cursor = false
    return self.frame()
}

// Harness::type_text: types `text`, ending any composition.
pub fn harness_t.type_text(*self, string text):core.frame_output_t {
    var input = &self.runner.ui.ctx.input
    input.preedit = ''
    input.has_preedit_cursor = false
    input.push_text(text)
    return self.frame()
}
