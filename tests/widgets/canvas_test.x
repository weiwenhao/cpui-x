import allocator as ac
import libc
import cpui.src.core
import cpui.src.font.{font_ui}
import cpui.src.render

// Ports of cpui's tests/integration paths.rs, api.rs (canvas_records_draws_and_skips_unchanged_frames,
// a_faded_opaque_canvas_blends_over_the_background), custom_widgets.rs (the canvas and custom area
// parts), ime.rs (canvases and areas that take text), theme.rs (painter_reports_the_interaction_state)
// and widgets.rs (bitmaps_check_their_size..., bitmaps_drawn_smaller_average...).

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

f64 g_now = 0.0
core.offscreen_t g_screen = core.offscreen_t{}
bool g_has_screen = false
f32 g_screen_w = 0.0
f32 g_screen_h = 0.0

fn frame(ptr<core.app_runner_t> r):core.frame_output_t {
    g_now += 0.016
    return g_screen.frame(r, g_now)
}

// Harness::with: a runner in a `w` × `h` window, started and through its first frame.
fn new_runner(core.app_runner_app_t app, f32 w, f32 h):core.app_runner_t {
    if !g_has_screen || g_screen_w != w || g_screen_h != h {
        if g_has_screen { g_screen.target.pixels.deinit() }
        g_screen = core.offscreen_new(w, h, 1.0 as f32)
        g_has_screen = true
        g_screen_w = w
        g_screen_h = h
    } else {
        g_screen.invalidate()
    }
    var r = core.app_runner_new(app, w, h)
    r.start()
    return r
}

fn px(int x, int y):u32 {
    return g_screen.target.pixel_at(x, y)
}

fn move_to(ptr<core.app_runner_t> r, f32 x, f32 y):core.frame_output_t {
    r.push_pointer_move(x, y)
    return frame(r)
}

fn click_at(ptr<core.app_runner_t> r, f32 x, f32 y) {
    r.push_pointer_move(x, y)
    r.push_pointer_down(x, y)
    frame(r)
    r.push_pointer_up(x, y)
    frame(r)
}

// Harness::key: the key pressed alone, as a window delivers it (Input::push_shortcut).
fn key(ptr<core.app_runner_t> r, int k):core.frame_output_t {
    r.ui.ctx.input.push_shortcut(core.shortcut_new_key(k), true)
    return frame(r)
}

fn type_text(ptr<core.app_runner_t> r, string text):core.frame_output_t {
    r.ui.ctx.input.push_text(text)
    return frame(r)
}

fn compose(ptr<core.app_runner_t> r, string preedit):core.frame_output_t {
    r.ui.ctx.input.preedit = preedit
    return frame(r)
}

// `a` followed by `b`.
fn joined(string a, string b):string {
    var n = a.len() + b.len()
    if n == 0 { return '' }
    var bytes = vec<u8>.alloc(&ac.heap, 0, n)
    if a.len() > 0 { libc.memmove(&bytes[0] as anyptr, a.ref(), a.len() as u64) }
    if b.len() > 0 { libc.memmove((&bytes[0] as anyptr as int + a.len()) as anyptr, b.ref(), b.len() as u64) }
    var s = string.alloc(&ac.heap, &bytes[0] as anyptr, n)
    bytes.deinit()
    return s
}

// String::pop: `s` without its last character.
fn popped(string s):string {
    var at = s.len()
    if at == 0 { return '' }
    at -= 1
    for at > 0 && ((s[at] as int) & 0xc0) == 0x80 {
        at -= 1
    }
    if at == 0 { return '' }
    return string.alloc(&ac.heap, s.ref(), at)
}

// Harness::get: the node of `role` named `label`, or -1.
fn named(core.access_tree_t tree, int role, string label):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].role == role && tree.nodes[i].has_label && tree.nodes[i].label == label { return i }
        i += 1
    }
    return -1
}

fn focus_is(ptr<core.app_runner_t> r, u64 id):bool {
    return r.ui.ctx.focus.focus_set && r.ui.ctx.focus.focus == id
}

// ---------------------------------------------------------------------------
// paths.rs
// ---------------------------------------------------------------------------

type shapes_t:core.app_t = struct {
    int rule
    f32 dash_offset
    render.path_t path
}

pub fn shapes_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.canvas(core.sizing_fixed(120.0), core.sizing_fixed(60.0)).paint(fn(ptr<core.painter_t> p) {
        // A square in a square, both clockwise.
        self.path.clear()
        [f32; 2] from = [5.0, 20.0]
        [f32; 2] to = [55.0, 40.0]
        var i = 0
        for i < 2 {
            var a = from[i]
            var b = to[i]
            self.path.move_to(a, a)
            self.path.line_to(b, a)
            self.path.line_to(b, b)
            self.path.line_to(a, b)
            self.path.close()
            i += 1
        }
        p.fill_path(self.path, self.rule, render.color_hex(0x2563eb))
        self.path.clear()
        self.path.move_to(70.0, 30.0)
        self.path.line_to(118.0, 30.0)
        [f32; 2] dashes = [12.0, 12.0]
        var style = render.stroke_style_new(4.0).dash(&dashes[0], 2, self.dash_offset)
        p.stroke_path(self.path, style, render.color_hex(0xdc2626))
    })
}

fn test_canvas_paths_fill_by_rule_and_stroke_dashed() {
    var app = shapes_t{rule: render.FILL_RULE_NON_ZERO, dash_offset: 0.0, path: render.path_new()}
    var r = new_runner(core.app_runner_app_for(&app), 120.0, 60.0)
    frame(&r)
    var blue = 0xff2563eb as u32
    var red = 0xffdc2626 as u32
    var background = px(1, 1)
    // The inner square is filled; the first dash covers x 70–82, the first gap x 82–94.
    check(px(10, 30) == blue && px(30, 30) == blue && px(76, 30) == red && px(88, 30) == background, 'paths: non-zero fills both squares, dash then gap')
    check(frame(&r).damaged == 0.0, 'paths: unchanged paths draw nothing')
    // Even-odd leaves a hole, and moved dashes trade places with their gaps.
    app.rule = render.FILL_RULE_EVEN_ODD
    app.dash_offset = 12.0
    check(frame(&r).damaged > 0.0, 'paths: a changed rule redraws')
    check(px(10, 30) == blue && px(30, 30) == background && px(76, 30) == background && px(88, 30) == red, 'paths: even-odd leaves a hole, dashes move')
}

// ---------------------------------------------------------------------------
// api.rs
// ---------------------------------------------------------------------------

type chart_t:core.app_t = struct {
    f32 value
    int sizes
    f32 first_w
    f32 first_h
    f32 last_w
    f32 last_h
}

pub fn chart_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).w_fill().children(fn(ptr<core.ui_core_t> ui) {
        ui.canvas(core.sizing_fill(), core.sizing_fixed(100.0)).paint(fn(ptr<core.painter_t> p) {
            var size = p.size()
            if self.sizes == 0 {
                self.first_w = size[0]
                self.first_h = size[1]
            }
            self.sizes += 1
            self.last_w = size[0]
            self.last_h = size[1]
            var w = size[0]
            var h = size[1]
            p.rect(render.rect_new(0.0, 0.0, w, h), render.color_hex(0x101418))
            p.rect(render.rect_new(0.0, 0.0, w * self.value, h), render.color_hex(0x00ff00))
            var label = '50%'
            if self.value > 0.6 { label = '80%' }
            p.text(font_ui(14.0), 4.0, 4.0, label, render.color_hex(0xffffff))
            p.opaque()
        })
    })
}

fn test_canvas_records_draws_and_skips_unchanged_frames() {
    var app = chart_t{value: 0.5}
    var r = new_runner(core.app_runner_app_for(&app), 600.0, 400.0)
    var out = frame(&r)
    // The first presented frame already uses real sizes.
    check(!out.repaint, 'chart: the first frame comes to rest')
    check(app.sizes == 2 && app.first_w == 0.0 && app.first_h == 0.0 && app.last_w == 560.0 && app.last_h == 100.0, 'chart: drawn at no size, then again at its laid-out size')
    check((px(150, 100) & 0x00ffffff) == 0x00ff00, 'chart: the bar')
    check((px(450, 100) & 0x00ffffff) == 0x101418, 'chart: the rest')
    check(frame(&r).damaged == 0.0, 'chart: unchanged commands draw nothing')
    app.value = 0.8
    var changed = frame(&r)
    check(changed.damaged > 0.0 && changed.damaged < 600.0 * 400.0 * 0.4, 'chart: a change redraws the canvas only')
    check((px(450, 100) & 0x00ffffff) == 0x00ff00, 'chart: the longer bar')
}

type faded_t:core.app_t = struct {
    f32 opacity
    bool is_opaque
}

pub fn faded_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().style(core.style_column().with_opacity(self.opacity)).children(fn(ptr<core.ui_core_t> ui) {
        ui.canvas(core.sizing_fixed(100.0), core.sizing_fixed(100.0)).paint(fn(ptr<core.painter_t> p) {
            p.rect(render.rect_new(0.0, 0.0, 100.0, 100.0), render.color_hex(0xff0000))
            if self.is_opaque { p.opaque() }
        })
    })
}

fn faded_pixels(f32 opacity, bool is_opaque):vec<u32> {
    var app = faded_t{opacity: opacity, is_opaque: is_opaque}
    var r = new_runner(core.app_runner_app_for(&app), 600.0, 400.0)
    frame(&r)
    frame(&r)
    var n = g_screen.target.pixels.len()
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, n)
    var i = 0
    for i < n {
        out[i] = g_screen.target.pixels[i]
        i += 1
    }
    return out
}

fn test_a_faded_opaque_canvas_blends_over_the_background() {
    // Faded or hidden, it draws as a canvas that is not opaque.
    [f32; 2] opacities = [0.0, 0.5]
    var k = 0
    for k < 2 {
        var a = faded_pixels(opacities[k], true)
        var b = faded_pixels(opacities[k], false)
        var same = a.len() == b.len()
        var i = 0
        for same && i < a.len() {
            if a[i] != b[i] { same = false }
            i += 1
        }
        check(same, 'faded: an opaque canvas faded draws as one that is not')
        a.deinit()
        b.deinit()
        k += 1
    }
}

// ---------------------------------------------------------------------------
// custom_widgets.rs
// ---------------------------------------------------------------------------

// "{value} of {max} stars", for values below 10.
fn stars_text(u32 value, u32 max):string {
    var t = '0 of 0 stars'
    var bytes = vec<u8>.alloc(&ac.heap, 0, t.len())
    libc.memmove(&bytes[0] as anyptr, t.ref(), t.len() as u64)
    bytes[0] = (48 + (value as int)) as u8
    bytes[5] = (48 + (max as int)) as u8
    var s = string.alloc(&ac.heap, &bytes[0] as anyptr, t.len())
    bytes.deinit()
    return s
}

// Stars from 0 to `max`, set with the arrow keys: a widget made outside CPUI.
fn stars(ptr<core.ui_core_t> ui, ptr<u32> value, u32 max, string label):core.ui_core_response_t {
    var v = *value
    [int; 2] keys = [core.KEY_LEFT, core.KEY_RIGHT]
    var response = ui.canvas(core.sizing_fixed(20.0 * (max as f32)), core.sizing_fixed(20.0))
        .keys(&keys[0], 2)
        .rounded(4.0)
        .aria_role(core.ACCESS_ROLE_SLIDER)
        .aria_range(v as f64, 0.0, max as f64)
        .aria_value(stars_text(v, max))
        .aria_label(label)
        .paint(fn(ptr<core.painter_t> p) {
            var color = p.theme().accent
            p.rect(render.rect_new(0.0, 0.0, 20.0 * (v as f32), 20.0), color)
        })
    if ui.key_pressed_on(response, core.KEY_RIGHT) {
        var up = v + 1
        if up > max { up = max }
        *value = up
    }
    if ui.key_pressed_on(response, core.KEY_LEFT) && v > 0 {
        *value = v - 1
    }
    if *value != v { response.changed = true }
    return response
}

type page_t:core.app_t = struct {
    u32 quality
    u32 price
    bool window_right
    render.rect_t chart
    bool map_right
    bool chart_hovered
}

pub fn page_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).gap(12.0).children(fn(ptr<core.ui_core_t> ui) {
        stars(ui, &self.quality, 5, 'Quality')
        stars(ui, &self.price, 3, 'Price')
        var chart = ui.canvas(core.sizing_fixed(200.0), core.sizing_fixed(40.0)).aria_label('Chart').paint(fn(ptr<core.painter_t> p) {})
        self.chart = chart.rect()
        var pointer = ui.pointer()
        self.chart_hovered = pointer[0] && chart.hovered
        [int; 1] keys = [core.KEY_RIGHT]
        var map = ui.custom_area(0, core.sizing_fixed(200.0), core.sizing_fixed(40.0)).keys(&keys[0], 1).response()
        if ui.key_pressed_on(map, core.KEY_RIGHT) { self.map_right = true }
        // Any pass of the frame: keys are read in its first.
        if ui.key_pressed(core.KEY_RIGHT) { self.window_right = true }
    })
}

fn test_a_canvas_is_a_tab_stop_and_takes_its_keys() {
    var app = page_t{}
    var r = new_runner(core.app_runner_app_for(&app), 400.0, 300.0)
    frame(&r)
    key(&r, core.KEY_TAB)
    var tree = r.ui.accessibility()
    var quality = named(tree, core.ACCESS_ROLE_SLIDER, 'Quality')
    check(quality >= 0 && focus_is(&r, tree.nodes[quality].id), 'stars: Tab focuses the first canvas')
    app.window_right = false
    key(&r, core.KEY_RIGHT)
    key(&r, core.KEY_RIGHT)
    check(app.quality == 2 && app.price == 0, 'stars: only the focused one')
    check(!app.window_right, 'stars: the window does not see a key the canvas takes')
    key(&r, core.KEY_TAB)
    var i = 0
    for i < 5 {
        key(&r, core.KEY_RIGHT)
        i += 1
    }
    check(app.price == 3, 'stars: the second stops at its max')
    // Without focus there, the window has the key.
    click_at(&r, 390.0, 290.0)
    app.window_right = false
    key(&r, core.KEY_RIGHT)
    check(app.window_right, 'stars: unfocused, the window sees the key')
}

fn test_a_canvas_describes_itself() {
    var app = page_t{}
    var r = new_runner(core.app_runner_app_for(&app), 400.0, 300.0)
    frame(&r)
    var tree = r.ui.accessibility()
    var quality = named(tree, core.ACCESS_ROLE_SLIDER, 'Quality')
    check(quality >= 0 && tree.nodes[quality].has_numeric && tree.nodes[quality].numeric_value == 0.0 && tree.nodes[quality].numeric_max == 5.0, 'describe: a slider with its range')
    check(quality >= 0 && tree.nodes[quality].has_value && tree.nodes[quality].value == '0 of 5 stars', 'describe: its value as text')
    var price = named(tree, core.ACCESS_ROLE_SLIDER, 'Price')
    check(price >= 0 && tree.nodes[price].numeric_max == 3.0, 'describe: the setting chained on it')
    // A name alone makes it an image.
    check(named(tree, core.ACCESS_ROLE_IMAGE, 'Chart') >= 0, 'describe: a name alone makes an image')
}

fn test_a_custom_area_takes_focus_and_keys() {
    var app = page_t{}
    var r = new_runner(core.app_runner_app_for(&app), 400.0, 300.0)
    frame(&r)
    var i = 0
    for i < 3 {
        key(&r, core.KEY_TAB)
        i += 1
    }
    app.window_right = false
    key(&r, core.KEY_RIGHT)
    check(app.map_right && !app.window_right, 'custom area: focused by Tab, it takes its keys')
}

// ---------------------------------------------------------------------------
// ime.rs
// ---------------------------------------------------------------------------

u32 DOC = 7

type notes_t:core.app_paint_t = struct {
    string note
    string doc
    string field
    bool caret
    string drawn
    string composed
    bool painted
    int backspaces
    render.rect_t editor
    render.rect_t area
    render.rect_t input
}

pub fn notes_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).gap(10.0).w_px(320.0).children(fn(ptr<core.ui_core_t> ui) {
        var editor = ui.canvas(core.sizing_fixed(280.0), core.sizing_fixed(24.0)).ime().aria_label('Note').paint(fn(ptr<core.painter_t> p) {
            var ime = p.ime()
            self.drawn = ''
            if ime[0] { self.drawn = ime[1].preedit() }
            if self.caret { p.ime_caret(render.rect_new(40.0, 2.0, 1.0, 20.0)) }
        })
        self.editor = editor.rect()
        var on = ui.ime_on(editor)
        if on[0] { self.note = joined(self.note, on[1].text()) }
        if ui.key_pressed_on(editor, core.KEY_BACKSPACE) { self.note = popped(self.note) }
        var doc = ui.custom_area(DOC, core.sizing_fixed(280.0), core.sizing_fixed(24.0)).ime().response()
        self.area = doc.rect()
        self.composed = ''
        var doc_on = ui.ime_on(doc)
        if doc_on[0] {
            self.doc = joined(self.doc, doc_on[1].text())
            self.composed = doc_on[1].preedit()
            if self.caret { ui.set_ime_caret(doc, render.rect_new(40.0, 2.0, 1.0, 20.0)) }
        }
        if ui.key_pressed_on(doc, core.KEY_BACKSPACE) { self.doc = popped(self.doc) }
        self.input = ui.text_input(&self.field).response().rect()
        if ui.key_pressed(core.KEY_BACKSPACE) { self.backspaces += 1 }
    })
}

pub fn notes_t.paint(*self, u32 tag, ptr<render.frame_t> frame, render.rect_t rect):void {
    if tag == DOC { self.painted = true }
}

fn notes_runner(ptr<notes_t> app):core.app_runner_t {
    var r = new_runner(core.app_runner_app_with_paint(app), 400.0, 300.0)
    frame(&r)
    frame(&r)
    var e = app.editor
    click_at(&r, e.x + e.w / 2.0, e.y + e.h / 2.0)
    return r
}

fn same_rect(bool has, render.rect_t a, render.rect_t b):bool {
    return has && a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

fn test_a_focused_canvas_composes_at_its_caret_and_commits_once() {
    var app = notes_t{note: '', doc: '', field: '', caret: true, drawn: '', composed: ''}
    var r = notes_runner(&app)
    var out = compose(&r, 'ni hao')
    var c = app.editor
    check(out.ime, 'ime: a focused canvas that takes text enables the IME')
    check(same_rect(out.has_ime_area, out.ime_area, render.rect_new(c.x + 40.0, c.y + 2.0, 1.0, 20.0)), 'ime: candidates open at its caret')
    check(app.drawn == 'ni hao', 'ime: the canvas draws the composition')
    check(app.note == '', 'ime: the composition is not text yet')
    r.ui.ctx.input.preedit = ''
    type_text(&r, '你好')
    frame(&r)
    check(app.note == '你好' && app.drawn == '', 'ime: committed once')
    check(app.field == '', 'ime: only the focused widget takes the text')
}

fn test_an_area_drawn_in_paint_takes_text_like_a_canvas() {
    var app = notes_t{note: '', doc: '', field: '', caret: true, drawn: '', composed: ''}
    var r = notes_runner(&app)
    var a = app.area
    click_at(&r, a.x + a.w / 2.0, a.y + a.h / 2.0)
    check(app.painted, 'area: App::paint draws it')
    var out = compose(&r, 'zhong')
    a = app.area
    check(same_rect(out.has_ime_area, out.ime_area, render.rect_new(a.x + 40.0, a.y + 2.0, 1.0, 20.0)), 'area: candidates open at its caret')
    check(app.composed == 'zhong' && app.drawn == '', 'area: the area gets the composition')
    r.ui.ctx.input.preedit = ''
    type_text(&r, '中文')
    key(&r, core.KEY_BACKSPACE)
    check(app.doc == '中' && app.note == '', 'area: text and Backspace reach it')
    check(app.backspaces == 0, 'area: the area claims the editing keys')
    app.caret = false
    var plain = frame(&r)
    check(same_rect(plain.has_ime_area, plain.ime_area, a), 'area: without a caret, at the area')
}

fn test_candidates_open_at_the_canvas_without_a_caret() {
    var app = notes_t{note: '', doc: '', field: '', caret: false, drawn: '', composed: ''}
    var r = notes_runner(&app)
    var out = frame(&r)
    check(same_rect(out.has_ime_area, out.ime_area, app.editor), 'ime: without a caret, candidates open at the canvas')
}

fn test_text_and_editing_keys_reach_only_the_focused_widget() {
    var app = notes_t{note: '', doc: '', field: '', caret: true, drawn: '', composed: ''}
    var r = notes_runner(&app)
    type_text(&r, 'ab')
    key(&r, core.KEY_BACKSPACE)
    check(app.note == 'a', 'keys: Backspace reaches the canvas')
    check(app.backspaces == 0, 'keys: the canvas claims the editing keys')
    var i = app.input
    click_at(&r, i.x + i.w / 2.0, i.y + i.h / 2.0)
    var out = compose(&r, 'x')
    check(app.drawn == '', 'keys: an unfocused canvas gets no composition')
    check(out.has_ime_area && app.input.contains(out.ime_area.x, out.ime_area.y), 'keys: candidates open at the input')
    r.ui.ctx.input.preedit = ''
    type_text(&r, 'c')
    check(app.note == 'a' && app.field == 'c', 'keys: text reaches the focused input only')
}

fn test_a_canvas_sees_keys_and_text_in_the_order_they_arrived() {
    var app = notes_t{note: '', doc: '', field: '', caret: true, drawn: '', composed: ''}
    var r = notes_runner(&app)
    r.ui.ctx.input.push_text('ab')
    r.ui.ctx.input.push_key(core.KEY_BACKSPACE)
    type_text(&r, 'c')
    check(app.note == 'ac', 'order: the canvas takes ab, Backspace, then c')
}

// ---------------------------------------------------------------------------
// interaction.rs: a page that scrolls, with a canvas taking pinches at its top left.
// ---------------------------------------------------------------------------

type zoomable_t:core.app_t = struct {
    core.ui_core_response_t canvas
    bool has_pinch
    core.pinch_t pinch
    f32 page
}

pub fn zoomable_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var page = ui.scroll().w_fill().h_px(200.0).children_with_response(fn(ptr<core.ui_core_t> ui) {
        self.canvas = ui.canvas(core.sizing_fixed(100.0), core.sizing_fixed(100.0)).paint(fn(ptr<core.painter_t> p) {
        })
        var i = 0
        for i < 30 {
            ui.text('Line').show()
            i += 1
        }
    })
    var pinch = ui.pinch_on(self.canvas)
    self.has_pinch = pinch[0]
    self.pinch = pinch[1]
    self.page = ui.scroll_offset(page.id)
}

fn wheel(ptr<core.app_runner_t> r, f32 x, f32 y, f32 scroll) {
    r.ui.ctx.input.has_pointer = true
    r.ui.ctx.input.pointer_x = x
    r.ui.ctx.input.pointer_y = y
    r.ui.ctx.input.command = true
    r.ui.ctx.input.scroll = scroll
    frame(r)
}

fn test_command_with_the_wheel_pinches_a_widget_taking_pinches_and_scrolls_elsewhere() {
    var app = zoomable_t{}
    var r = new_runner(core.app_runner_app_for(&app), 600.0, 400.0)
    r.ui.ctx.settings.theme.motion = 0.0
    frame(&r)
    frame(&r)
    // Down over the canvas zooms out about the pointer, from the canvas's top left, and does not
    // scroll.
    wheel(&r, 50.0, 40.0, 40.0)
    var want = libc.expf(-0.2 as f32)
    var d = app.pinch.factor - want
    if d < 0.0 { d = -d }
    check(app.has_pinch && d < 1e-5, 'pinch: Command with the wheel over the canvas pinches it')
    check(app.pinch.center_x == 50.0 && app.pinch.center_y == 40.0 && app.page == 0.0, 'pinch: about the pointer, and the page does not scroll')
    // Away from it, the page scrolls.
    wheel(&r, 300.0, 40.0, 40.0)
    check(!app.has_pinch && app.page == 40.0, 'pinch: away from the canvas the page scrolls')
}

fn test_moving_focus_away_turns_the_input_method_off() {
    var app = notes_t{note: '', doc: '', field: '', caret: true, drawn: '', composed: ''}
    var r = notes_runner(&app)
    check(frame(&r).ime, 'ime off: on while focused')
    click_at(&r, 390.0, 290.0)
    var out = frame(&r)
    check(!out.ime && !out.has_ime_area, 'ime off: off once focus leaves')
    type_text(&r, 'a')
    check(app.note == '', 'ime off: no text without focus')
}

// ---------------------------------------------------------------------------
// theme.rs painter_reports_the_interaction_state; custom_widgets.rs track_pointer
// ---------------------------------------------------------------------------

type drawn_t:core.app_t = struct {
    bool hovered
}

pub fn drawn_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.canvas(core.sizing_fixed(100.0), core.sizing_fixed(40.0)).paint(fn(ptr<core.painter_t> p) {
        self.hovered = p.response().hovered
    })
}

fn test_painter_reports_the_interaction_state() {
    var app = drawn_t{}
    var r = new_runner(core.app_runner_app_for(&app), 400.0, 300.0)
    frame(&r)
    frame(&r)
    check(!app.hovered, 'painter: not hovered')
    move_to(&r, 10.0, 10.0)
    check(app.hovered, 'painter: hovered')
}

type tracker_t:core.app_paint_t = struct {
    bool tracked
    render.rect_t rect
}

pub fn tracker_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var area = ui.custom_area(0, core.sizing_fixed(200.0), core.sizing_fixed(100.0))
    if self.tracked { area = area.track_pointer() }
    self.rect = area.response().rect()
}

pub fn tracker_t.paint(*self, u32 tag, ptr<render.frame_t> frame, render.rect_t rect):void {}

fn test_an_area_that_tracks_the_pointer_asks_for_a_frame_on_every_move() {
    var app = tracker_t{tracked: true}
    var r = new_runner(core.app_runner_app_with_paint(&app), 400.0, 300.0)
    frame(&r)
    frame(&r)
    var cx = app.rect.x + app.rect.w / 2.0
    var cy = app.rect.y + app.rect.h / 2.0
    move_to(&r, cx, cy)
    check(r.ui.ctx.pointer_moved(), 'track: the area follows the pointer')
    move_to(&r, cx + 8.0, cy + 4.0)
    check(r.ui.ctx.pointer_moved(), 'track: a move inside it too')
    // Without it a move inside one widget asks for nothing.
    app.tracked = false
    frame(&r)
    move_to(&r, cx + 16.0, cy)
    check(!r.ui.ctx.pointer_moved(), 'track: untracked, a move inside asks for nothing')
}

// ---------------------------------------------------------------------------
// widgets.rs: bitmaps
// ---------------------------------------------------------------------------

type controls_t:core.app_t = struct {
    core.bitmap_t bitmap
}

pub fn controls_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(20.0).gap(16.0).w_px(300.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.image(self.bitmap).size(core.sizing_fixed(4.0), core.sizing_fixed(2.0)).show()
    })
}

fn test_bitmaps_check_their_size_and_draw_without_redrawing_when_unchanged() {
    [u8; 8] red_green = [255, 0, 0, 255, 0, 255, 0, 255]
    var made = core.bitmap_from_rgba(2, 1, &red_green[0] as anyptr, 8)
    var size = made.bitmap.size()
    check(made.ok && size[0] == 2 && size[1] == 1, 'bitmap: its size')
    var app = controls_t{bitmap: made.bitmap}
    var r = new_runner(core.app_runner_app_for(&app), 400.0, 300.0)
    frame(&r)
    frame(&r)
    var out = frame(&r)
    check(out.damaged == 0.0, 'bitmap: the same bitmap is not redrawn')
    // Scaled to 4×2: left red, right green.
    var reds = 0
    var greens = 0
    var i = 0
    for i < g_screen.target.pixels.len() {
        var p = g_screen.target.pixels[i] & 0xffffff
        if p == 0xff0000 { reds += 1 }
        if p == 0x00ff00 { greens += 1 }
        i += 1
    }
    check(reds == 4 && greens == 4, 'bitmap: scaled up, half red and half green')
}

type images_t:core.app_t = struct {
    // How many of the bitmaps show.
    int count
    vec<core.bitmap_t> bitmaps
    vec<render.rect_t> sizes
    vec<render.rect_t> rects
}

pub fn images_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var i = 0
    for i < self.count {
        var s = self.sizes[i]
        var rect = ui.image(self.bitmaps[i]).size(core.sizing_fixed(s.w), core.sizing_fixed(s.h)).response().rect()
        self.rects[i] = rect
        i += 1
    }
}

fn gray_bitmap(ptr<u8> values, int count, u32 w, u32 h):core.bitmap_t {
    var bytes = vec<u8>.alloc(&ac.heap, 0, count * 4)
    var i = 0
    for i < count {
        var v = *((values as anyptr as int + i) as anyptr as ptr<u8>)
        bytes[i * 4] = v
        bytes[i * 4 + 1] = v
        bytes[i * 4 + 2] = v
        bytes[i * 4 + 3] = 255
        i += 1
    }
    var made = core.bitmap_from_rgba(w, h, &bytes[0] as anyptr, count * 4)
    bytes.deinit()
    return made.bitmap
}

fn at(render.rect_t rect, f32 x, f32 y):u32 {
    return px((rect.x + x) as int, (rect.y + y) as int) & 0xffffff
}

fn test_bitmaps_drawn_smaller_average_the_pixels_they_cover() {
    // Black, white and black two pixels wide: each covers one and a half.
    [u8; 3] thirds = [0, 255, 0]
    // A 4 × 4 checkerboard 2 × 2: each covers two white pixels of four.
    [u8; 16] board = [0; 16]
    var i = 0
    for i < 16 {
        if (i + i / 4) % 2 == 0 { board[i] = 255 }
        i += 1
    }
    // Red beside clear, one pixel wide: half covered, and still red.
    [u8; 8] edge = [255, 0, 0, 255, 0, 0, 0, 0]
    var app = images_t{
        bitmaps: vec<core.bitmap_t>.alloc(&ac.heap, core.bitmap_t{}, 0),
        sizes: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0),
        rects: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 3),
    }
    app.bitmaps.push(gray_bitmap(&thirds[0], 3, 3, 1))
    app.sizes.push(render.rect_new(0.0, 0.0, 2.0, 1.0))
    app.bitmaps.push(gray_bitmap(&board[0], 16, 4, 4))
    app.sizes.push(render.rect_new(0.0, 0.0, 2.0, 2.0))
    app.bitmaps.push(core.bitmap_from_rgba(2, 1, &edge[0] as anyptr, 8).bitmap)
    app.sizes.push(render.rect_new(0.0, 0.0, 1.0, 1.0))
    app.count = 3
    var r = new_runner(core.app_runner_app_for(&app), 400.0, 300.0)
    frame(&r)
    frame(&r)
    var t = app.rects[0]
    var b = app.rects[1]
    var e = app.rects[2]
    check(at(t, 0.0, 0.0) == 0x555555 && at(t, 1.0, 0.0) == 0x555555, 'smaller: thirds average to a third')
    check(at(b, 0.0, 0.0) == 0x808080 && at(b, 1.0, 0.0) == 0x808080 && at(b, 0.0, 1.0) == 0x808080 && at(b, 1.0, 1.0) == 0x808080, 'smaller: a checkerboard averages to gray')
    check(at(e, 0.0, 0.0) == 0xff7f7f, 'smaller: half red over the white background')
    check(r.ui.image_cache.copies.len() == 3, 'smaller: one copy per image drawn smaller')
    // Not shown, the copies go.
    app.count = 0
    frame(&r)
    check(r.ui.image_cache.copies.len() == 0, 'smaller: copies of bitmaps no longer shown are dropped')
}

// context/images.rs: a bitmap twice or more as large as it is drawn is halved first, and kept.
fn test_large_bitmaps_are_halved_and_kept() {
    var n = 64 * 64
    var bytes = vec<u8>.alloc(&ac.heap, 0, n)
    var i = 0
    for i < n {
        if ((i % 64) + (i / 64)) % 2 == 0 { bytes[i] = 255 }
        i += 1
    }
    var app = images_t{
        bitmaps: vec<core.bitmap_t>.alloc(&ac.heap, core.bitmap_t{}, 0),
        sizes: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0),
        rects: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 1),
    }
    app.bitmaps.push(gray_bitmap(&bytes[0], n, 64, 64))
    app.sizes.push(render.rect_new(0.0, 0.0, 10.0, 10.0))
    app.count = 1
    var r = new_runner(core.app_runner_app_for(&app), 400.0, 300.0)
    frame(&r)
    frame(&r)
    // 64 / 10 = 6: halved twice to 16 × 16, at least as large and less than twice.
    check(r.ui.image_cache.halved.len() == 1 && r.ui.image_cache.halved[0].halved.width == 16, 'halved: 64 drawn at 10 halves to 16')
    check(r.ui.image_cache.copies.len() == 1 && r.ui.image_cache.copies[0].copy.width == 10, 'halved: the copy at the drawn size')
    check(at(app.rects[0], 4.0, 4.0) == 0x808080, 'halved: a checkerboard averages to gray')
    // Drawn at 20, made from the bitmap again: 64 / 20 = 3, halved once to 32.
    app.sizes[0] = render.rect_new(0.0, 0.0, 20.0, 20.0)
    frame(&r)
    frame(&r)
    check(r.ui.image_cache.halved.len() == 1 && r.ui.image_cache.halved[0].halved.width == 32, 'halved: larger again from the bitmap')
    check(r.ui.image_cache.copies.len() == 1 && r.ui.image_cache.copies[0].copy.width == 20, 'halved: the old size is dropped')
    bytes.deinit()
}

// A list under a canvas that dissolves its top: a bar of 4 rows of one color fades by rows, on a clear window, also when
// only part of it is drawn again.
pub type dissolving_t:core.app_t = struct {
    int color
    render.color_t into
}

pub fn dissolving_t.ui(*self, ptr<core.ui_core_t> ui) {
    var c = render.color_hex(0xffffff)
    if self.color == 1 { c = render.color_hex(0xff0000) }
    ui.stack().size(core.sizing_fixed(9.0), core.sizing_fixed(8.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.canvas(core.sizing_fixed(9.0), core.sizing_fixed(8.0)).paint(fn(ptr<core.painter_t> p) {
            p.rect(render.rect_new(0.0, 0.0, 9.0, 8.0), render.color_hex(0xffffff))
            p.rect(render.rect_new(2.0, 1.0, 3.0, 6.0), c)
        })
        ui.canvas(core.sizing_fixed(9.0), core.sizing_fixed(8.0)).paint(fn(ptr<core.painter_t> p) {
            p.dissolve(render.rect_new(0.0, 0.0, 9.0, 4.0), 0.0, 1.0, self.into)
        })
    })
}

fn test_a_canvas_dissolves_what_is_under_it() {
    var app = dissolving_t{color: 0, into: render.color_hex(0).alpha(0.0)}
    var r = core.app_runner_new_theme(core.app_runner_app_for(&app), 9.0, 8.0, core.theme_light(false))
    var screen = core.offscreen_new_transparent(9.0, 8.0, 1.0)
    r.start()
    screen.frame(&r, 0.0)
    screen.frame(&r, 0.1)
    var s = screen.snapshot()
    // At the middle of the rows: 1/8, 3/8, 5/8 and 7/8.
    check(s.pixels[0] == 0x20202020 && s.pixels[8] == 0x20202020, 'dissolve: the first row, its odd last pixel too')
    check(s.pixels[9] == 0x60606060 && s.pixels[18] == 0x9f9f9f9f && s.pixels[27] == 0xdfdfdfdf, 'dissolve: rows between')
    check(s.pixels[36] == 0xffffffff && s.pixels[71] == 0xffffffff, 'dissolve: nothing below')
    app.color = 1
    screen.frame(&r, 0.2)
    screen.frame(&r, 0.3)
    s = screen.snapshot()
    check(s.pixels[9 + 2] == 0x60600000 && s.pixels[9 + 1] == 0x60606060 && s.pixels[9 + 5] == 0x60606060, 'dissolve: a part drawn again fades once')
    check(s.pixels[2] == 0x20202020 && s.pixels[36 + 2] == 0xffff0000, 'dissolve: and the rest is left')
    // Into half of black: what is of that color stays as it is.
    app.into = render.color_hex(0).alpha(0.5)
    screen.frame(&r, 0.4)
    screen.frame(&r, 0.5)
    s = screen.snapshot()
    check(s.pixels[0] == 0x90202020 && s.pixels[9] == 0xb0606060 && s.pixels[36] == 0xffffffff, 'dissolve: into a color')
}

fn main() {
    test_a_canvas_dissolves_what_is_under_it()
    test_canvas_paths_fill_by_rule_and_stroke_dashed()
    test_canvas_records_draws_and_skips_unchanged_frames()
    test_a_faded_opaque_canvas_blends_over_the_background()
    test_a_canvas_is_a_tab_stop_and_takes_its_keys()
    test_a_canvas_describes_itself()
    test_a_custom_area_takes_focus_and_keys()
    test_a_focused_canvas_composes_at_its_caret_and_commits_once()
    test_an_area_drawn_in_paint_takes_text_like_a_canvas()
    test_candidates_open_at_the_canvas_without_a_caret()
    test_text_and_editing_keys_reach_only_the_focused_widget()
    test_a_canvas_sees_keys_and_text_in_the_order_they_arrived()
    test_command_with_the_wheel_pinches_a_widget_taking_pinches_and_scrolls_elsewhere()
    test_moving_focus_away_turns_the_input_method_off()
    test_painter_reports_the_interaction_state()
    test_an_area_that_tracks_the_pointer_asks_for_a_frame_on_every_move()
    test_bitmaps_check_their_size_and_draw_without_redrawing_when_unchanged()
    test_bitmaps_drawn_smaller_average_the_pixels_they_cover()
    test_large_bitmaps_are_halved_and_kept()
    println('ui_canvas tests:', g_pass, 'passed,', g_fail, 'failed')
}
