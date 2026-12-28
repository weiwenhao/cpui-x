import cpui.core as core
import cpui.render as render
import cpui.icons as icons
import allocator as ac
import libc
import reflect.{vec_t}

// nacoo, a launcher in the style of macOS Spotlight: type to find an installed app, Up and Down to choose
// one, Return to open it, Tab to show it in Finder, Escape to clear the search or to close.
//
// The apps come from examples/nacoo/prep.sh, which this runs once into NACOO_CACHE
// (default /tmp/nacoo): their names as Finder shows them and their icons as PNGs.
//
//   nax build -o nacoo examples/nacoo/main.x && ./nacoo
//   SNAPSHOT=out.png QUERY=snipaste ./nacoo     draws one frame to a PNG instead of a window
//   BENCH=1 ./nacoo                                 types and chooses without a window and tells the times

const WIDTH = 640.0
const HEIGHT = 468.0
const HEADER = 56.0
const ROW = 56.0
// The icons' pictures leave a margin inside them, as the system draws them.
const ROW_ICON = 36.0
const HEAD_ICON = 32.0
const QUERY_PX = 26.0

type app_entry_t = struct {
    string name
    string path
    string lower // name and bundle name, lowercase ASCII, for matching
    string bundle_lower
    bool has_icon
    core.bitmap_t icon
}

type nacoo_t:core.app_t = struct {
    vec<app_entry_t> apps
    vec<int> shown // indices into apps, in the order they are listed
    string query
    string seen // the query `shown` was made for
    bool made
    int selected
    bool scroll_selected
    u64 list_id
    f32 hover_x
    f32 hover_y
    string cache
}

// ---- Text helpers ----

fn reset<T>(ptr<vec<T>> values) {
    var header = values as anyptr as ptr<vec_t>
    header.length = 0
}

fn bytes_string(ptr<vec<u8>> b):string {
    if b.len() == 0 { return '' }
    return string.alloc(&ac.heap, &(*b)[0] as anyptr, b.len())
}

fn push_str(ptr<vec<u8>> b, string s) {
    var i = 0
    for i < s.len() {
        b.push(s[i])
        i += 1
    }
}

fn lower_ascii(string s):string {
    var b = vec<u8>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < s.len() {
        var c = s[i]
        if c >= (65 as u8) && c <= (90 as u8) { c = c + (32 as u8) }
        b.push(c)
        i += 1
    }
    var out = bytes_string(&b)
    b.deinit()
    return out
}

// The bytes of `s` from `at` on.
fn slice_from(string s, int at):string {
    var b = vec<u8>.alloc(&ac.heap, 0, 0)
    var i = at
    for i < s.len() {
        b.push(s[i])
        i += 1
    }
    var out = bytes_string(&b)
    b.deinit()
    return out
}

fn starts_with(string s, string p):bool {
    if p.len() > s.len() { return false }
    var i = 0
    for i < p.len() {
        if s[i] != p[i] { return false }
        i += 1
    }
    return true
}

// Where `p` first occurs in `s`, or -1.
fn find(string s, string p):int {
    if p.len() == 0 { return 0 }
    var i = 0
    for i + p.len() <= s.len() {
        var j = 0
        for j < p.len() && s[i + j] == p[j] {
            j += 1
        }
        if j == p.len() { return i }
        i += 1
    }
    return -1
}

// A shell argument in single quotes.
fn push_quoted(ptr<vec<u8>> b, string s) {
    // ' ends the quotes, \' is a quote, ' starts them again.
    b.push(39 as u8)
    var i = 0
    for i < s.len() {
        if s[i] == (39 as u8) {
            b.push(39 as u8)
            b.push(92 as u8)
            b.push(39 as u8)
            b.push(39 as u8)
        } else {
            b.push(s[i])
        }
        i += 1
    }
    b.push(39 as u8)
}

fn run_shell(ptr<vec<u8>> cmd):int {
    cmd.push(0 as u8)
    var rc = libc.system(&(*cmd)[0] as anyptr as libc.cstr) as int
    cmd.deinit()
    return rc
}

fn read_file(string path, ptr<vec<u8>> out):bool {
    var f = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    if f == (0 as libc.fileptr) { return false }
    libc.fseek(f, 0 as i64, libc.SEEK_END)
    var len = libc.ftell(f)
    libc.fseek(f, 0 as i64, libc.SEEK_SET)
    if len <= 0 {
        libc.fclose(f)
        return false
    }
    var data = vec<u8>.alloc(&ac.heap, 0 as u8, len as int)
    var got = libc.fread(&data[0] as anyptr, 1 as u64, len as u64, f)
    libc.fclose(f)
    if got != (len as u64) {
        data.deinit()
        return false
    }
    *out = data
    return true
}

fn env_or(string name, string fallback):string {
    var raw = libc.getenv(name.to_cstr())
    if (raw as anyptr) == (0 as anyptr) { return fallback }
    var p = raw as anyptr as ptr<u8>
    var b = vec<u8>.alloc(&ac.heap, 0, 0)
    var i = 0
    for true {
        var c = *((p as anyptr as int + i) as anyptr as ptr<u8>)
        if c == (0 as u8) { break }
        b.push(c)
        i += 1
    }
    var out = bytes_string(&b)
    b.deinit()
    if out.len() == 0 { return fallback }
    return out
}

// ---- The apps ----

fn bundle_base(string path):string {
    var start = 0
    var i = 0
    for i < path.len() {
        if path[i] == (47 as u8) { start = i + 1 }
        i += 1
    }
    var end = path.len()
    if end - start > 4 && path[end - 4] == (46 as u8) { end = end - 4 }
    var b = vec<u8>.alloc(&ac.heap, 0, 0)
    i = start
    for i < end {
        b.push(path[i])
        i += 1
    }
    var out = bytes_string(&b)
    b.deinit()
    return out
}

fn load_apps(string cache):vec<app_entry_t> {
    var apps = vec<app_entry_t>.alloc(&ac.heap, app_entry_t{}, 0)
    var list = cache
    list = cat(list, '/apps.tsv')
    var data = vec<u8>.alloc(&ac.heap, 0, 0)
    if !read_file(list, &data) {
        var cmd = vec<u8>.alloc(&ac.heap, 0, 0)
        push_str(&cmd, 'zsh ')
        push_quoted(&cmd, env_or('NACOO_PREP', 'examples/nacoo/prep.sh'))
        push_str(&cmd, ' ')
        push_quoted(&cmd, cache)
        println('listing the installed apps once, into', cache)
        run_shell(&cmd)
        if !read_file(list, &data) { return apps }
    }
    // name \t path \t icon \n
    var fields = vec<string>.alloc(&ac.heap, '', 0)
    var cur = vec<u8>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i <= data.len() {
        var c = 10 as u8
        if i < data.len() { c = data[i] }
        if c == (9 as u8) || c == (10 as u8) {
            fields.push(bytes_string(&cur))
            reset(&cur)
            if c == (10 as u8) {
                if fields.len() >= 2 && fields[0].len() > 0 {
                    var e = app_entry_t{name: fields[0], path: fields[1], lower: lower_ascii(fields[0]), bundle_lower: lower_ascii(bundle_base(fields[1]))}
                    if fields.len() >= 3 && fields[2].len() > 0 {
                        var png = vec<u8>.alloc(&ac.heap, 0, 0)
                        if read_file(fields[2], &png) {
                            var r = core.bitmap_from_png(&png[0] as anyptr, png.len())
                            if r.ok {
                                e.has_icon = true
                                e.icon = r.bitmap
                            }
                            png.deinit()
                        }
                    }
                    apps.push(e)
                }
                reset(&fields)
            }
        } else {
            cur.push(c)
        }
        i += 1
    }
    data.deinit()
    return apps
}

fn cat(string a, string b):string {
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    push_str(&buf, a)
    push_str(&buf, b)
    var out = bytes_string(&buf)
    buf.deinit()
    return out
}

// How well `app` matches the lowercase query `q`: 0 the name starts with it, 1 the bundle name
// does, 2 a word of the name does, 3 it is somewhere in either; -1 not at all.
fn rank(ptr<app_entry_t> app, string q):int {
    if starts_with(app.lower, q) { return 0 }
    if starts_with(app.bundle_lower, q) { return 1 }
    var at = find(app.lower, q)
    if at > 0 && (app.lower[at - 1] == (32 as u8) || app.lower[at - 1] == (45 as u8)) { return 2 }
    if at >= 0 || find(app.bundle_lower, q) >= 0 { return 3 }
    return -1
}

fn less_name(ptr<app_entry_t> a, ptr<app_entry_t> b):bool {
    var n = a.lower.len()
    if b.lower.len() < n { n = b.lower.len() }
    var i = 0
    for i < n {
        if a.lower[i] != b.lower[i] { return a.lower[i] < b.lower[i] }
        i += 1
    }
    return a.lower.len() < b.lower.len()
}

// The apps the query finds, best first; all of them by name for an empty query.
pub fn nacoo_t.refresh(*self) {
    reset(&self.shown)
    var q = lower_ascii(self.query)
    var ranks = vec<int>.alloc(&ac.heap, 0, 0)
    var i = 0
    for i < self.apps.len() {
        var r = 0
        if q.len() > 0 { r = rank(&self.apps[i], q) }
        if r >= 0 {
            // Insertion by (rank, shorter name, name): a hundred apps.
            var at = self.shown.len()
            self.shown.push(i)
            ranks.push(r)
            for at > 0 {
                var prev = self.shown[at - 1]
                var pr = ranks[at - 1]
                var before = r < pr
                if r == pr {
                    if q.len() > 0 && self.apps[i].lower.len() != self.apps[prev].lower.len() {
                        before = self.apps[i].lower.len() < self.apps[prev].lower.len()
                    } else {
                        before = less_name(&self.apps[i], &self.apps[prev])
                    }
                }
                if !before { break }
                self.shown[at] = prev
                ranks[at] = pr
                self.shown[at - 1] = i
                ranks[at - 1] = r
                at -= 1
            }
        }
        i += 1
    }
    ranks.deinit()
    self.seen = self.query
    self.made = true
    self.selected = 0
    self.scroll_selected = true
}

pub fn nacoo_t.open_selected(*self, bool reveal):bool {
    if self.selected < 0 || self.selected >= self.shown.len() { return false }
    var app = &self.apps[self.shown[self.selected]]
    var cmd = vec<u8>.alloc(&ac.heap, 0, 0)
    push_str(&cmd, 'open ')
    if reveal { push_str(&cmd, '-R ') }
    push_quoted(&cmd, app.path)
    return run_shell(&cmd) == 0
}

// ---- The interface ----

fn gray(int v):render.color_t {
    return render.color_hex((v * 0x10101) as u32)
}

fn nacoo_keycap(ptr<core.ui_core_t> ui, string label) {
    ui.row().px(7.0).h_px(22.0).items_center().bg(gray(0xff)).rounded(6.0).children(fn(ptr<core.ui_core_t> ui) {
        ui.text(label).text_px(13.0).text_color(gray(0x6e)).show()
    })
}

fn nacoo_icon(ptr<core.ui_core_t> ui, ptr<app_entry_t> app, f32 side) {
    if app.has_icon {
        ui.image(app.icon).size(core.sizing_fixed(side), core.sizing_fixed(side)).show()
        return
    }
    ui.row().w_px(side).h_px(side).rounded(side * 0.22).bg(gray(0xc8)).center().children(fn(ptr<core.ui_core_t> ui) {
        ui.icon(icons.ICON_CUBE).size(side * 0.6).text_color(gray(0xff)).show()
    })
}

pub fn nacoo_t.row(*self, ptr<core.ui_core_t> ui, int i) {
    var app = &self.apps[self.shown[i]]
    var selected = i == self.selected
    var bg = gray(0xff).alpha(0.0)
    if selected { bg = gray(0xdf) }
    var r = ui.row().w_fill().h_fill().mx(10.0).px(11.0).gap(14.0).items_center().rounded(24.0).bg(bg).children_with_response(fn(ptr<core.ui_core_t> ui) {
        nacoo_icon(ui, app, ROW_ICON)
        ui.text(app.name).text_px(17.0).text_color(gray(0x26)).no_wrap().truncate().show()
        ui.spacer()
        if selected {
            ui.text('在访达中显示').text_px(13.0).text_color(gray(0x8a)).no_wrap().show()
            nacoo_keycap(ui, 'tab')
        }
    })
    // The pointer chooses the row it moves onto, as Spotlight's does; a click opens it.
    var input = &ui.ctx.input
    var moved = input.pointer_x != self.hover_x || input.pointer_y != self.hover_y
    if r.hovered && moved && !selected { self.selected = i }
    if r.clicked {
        self.selected = i
        if self.open_selected(false) { ui.quit() }
    }
}

pub fn nacoo_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if !self.made || self.query != self.seen { self.refresh() }
    var n = self.shown.len()
    // Keys the list takes before the search field sees them.
    if ui.take_key(core.KEY_DOWN) && self.selected + 1 < n {
        self.selected += 1
        self.scroll_selected = true
    }
    if ui.take_key(core.KEY_UP) && self.selected > 0 {
        self.selected -= 1
        self.scroll_selected = true
    }
    if ui.take_key(core.KEY_ENTER) {
        if self.open_selected(false) { ui.quit() }
    }
    if ui.take_key(core.KEY_TAB) { self.open_selected(true) }
    if ui.take_key(core.KEY_ESCAPE) {
        if self.query.len() > 0 {
            self.query = ''
        } else {
            ui.quit()
        }
    }
    var has_top = n > 0 && self.query.len() > 0
    var top = 0
    if n > 0 && self.selected < n { top = self.shown[self.selected] }
    // Spotlight completes the query with the rest of the chosen name, highlighted, then says what
    // Return does; a name that does not start with the query follows it instead.
    var completion = ''
    var then = ''
    if has_top {
        var name = self.apps[top].name
        if starts_with(self.apps[top].lower, lower_ascii(self.query)) {
            completion = slice_from(name, self.query.len())
            then = ' — 打开'
        } else {
            then = cat(' — ', name)
        }
    }

    // The panel: the window is clear around its round corners.
    ui.column().fill().bg(gray(0xf6)).rounded(26.0).border(1.0, render.color_hex(0).alpha(0.12)).overflow_hidden().children(fn(ptr<core.ui_core_t> ui) {
        ui.row().w_fill().h_px(HEADER).pl(20.0).pr(20.0).gap(12.0).items_center().drag_window().children(fn(ptr<core.ui_core_t> ui) {
            ui.icon(icons.ICON_SEARCH).size(26.0).text_color(gray(0x70)).show()
            var big = ui.theme
            big.font_size = QUERY_PX
            big.foreground = gray(0x3c)
            big.muted_foreground = gray(0xb4)
            var scope = ui.with_theme_begin(big)
            // The query and its completion touch.
            ui.row().items_center().children(fn(ptr<core.ui_core_t> ui) {
                // As wide as what it shows, so that the completion follows the query.
                var shown = self.query
                if shown.len() == 0 { shown = '聚焦搜索' }
                var wide = ui.measure(ui.push_text(shown), QUERY_PX) + 1.0
                if wide > 440.0 { wide = 440.0 }
                var field = ui.text_input(&self.query).bare().placeholder('聚焦搜索').autofocus().w_px(wide).response()
                // As Spotlight's, the field keeps the keyboard: a click elsewhere does not take it.
                if !field.focused { ui.focus(field) }
                if has_top {
                    ui.row().h_px(32.0).pr(4.0).items_center().bg(gray(0xff)).rounded(8.0).children(fn(ptr<core.ui_core_t> ui) {
                        if completion.len() > 0 { ui.text(completion).text_px(QUERY_PX).text_color(gray(0x3c)).no_wrap().show() }
                        ui.text(then).text_px(17.0).text_color(gray(0xad)).no_wrap().show()
                    })
                }
            })
            ui.with_theme_end(scope)
            ui.spacer()
            if has_top { nacoo_icon(ui, &self.apps[top], HEAD_ICON) }
        })
        ui.row().w_fill().h_px(1.0).mx(20.0).bg(gray(0xdc)).show()
        if n == 0 {
            ui.column().fill().center().children(fn(ptr<core.ui_core_t> ui) {
                ui.text('没有结果').text_px(15.0).text_color(gray(0x9a)).show()
            })
            return
        }
        ui.column().fill().pt(10.0).children(fn(ptr<core.ui_core_t> ui) {
            var out = ui.list(n).row_height(ROW).fill().show(fn(ptr<core.ui_core_t> ui, int i) {
                self.row(ui, i)
            })
            self.list_id = out.id
        })
    })
    if self.scroll_selected && self.list_id != 0 {
        ui.scroll_to_row(self.list_id, self.selected)
        self.scroll_selected = false
    }
    self.hover_x = ui.ctx.input.pointer_x
    self.hover_y = ui.ctx.input.pointer_y
}

// ---- Running ----

fn nacoo_theme():core.theme_t {
    var t = core.theme_light(is_macos())
    // Clear outside the panel's corners.
    t.background = gray(0xff).alpha(0.0)
    t.selection = render.color_hex(0xb3d7ff)
    return t
}

fn now_s():f64 {
    return (core.monotonic_now_ns() as f64) / 1000000000.0
}

fn write_png(string path, render.snapshot_t snap):bool {
    var n = (snap.width as int) * (snap.height as int)
    var rgba = vec<u8>.alloc(&ac.heap, 0, n * 4)
    var i = 0
    for i < n {
        var p = snap.pixels[i]
        var a = (p >> 24) & 255
        var r = (p >> 16) & 255
        var g = (p >> 8) & 255
        var b = p & 255
        // Over a desktop gray, as the window shows over the desktop.
        var bg = 0x9a as u32
        rgba[i * 4] = ((r + bg * (255 - a) / 255) & 255) as u8
        rgba[i * 4 + 1] = ((g + bg * (255 - a) / 255) & 255) as u8
        rgba[i * 4 + 2] = ((b + bg * (255 - a) / 255) & 255) as u8
        rgba[i * 4 + 3] = 255 as u8
        i += 1
    }
    var png = render.png_encode(snap.width, snap.height, &rgba[0] as anyptr, rgba.len())
    var f = libc.fopen(path.to_cstr(), 'wb'.to_cstr())
    if f == (0 as libc.fileptr) { return false }
    libc.fwrite(&png[0] as anyptr, 1 as u64, png.len() as u64, f)
    libc.fclose(f)
    return true
}

fn is_macos():bool {
    return core.platform_native_backend_name() == 'appkit-dynamic'
}

// ---- Measuring ----

const BENCH_WARMUP = 4
const BENCH_STEPS = 40
const BENCH_ROUNDS = 25

// The input of step `at` of a round, and what it is: 0 typing, 1 choosing with the keys, 2 with the pointer, 3 nothing.
fn bench_input(ptr<core.input_frame_t> input, int at):int {
    if at < 6 {
        var c = 'a'
        if at == 0 { c = 's' }
        if at == 2 { c = 'f' }
        if at == 4 { c = 'r' }
        if at == 5 { c = 'i' }
        input.push_text(c)
        return 0
    }
    if at < 11 {
        input.keys.push(core.KEY_BACKSPACE)
        return 0
    }
    if at < 23 {
        if at < 18 { input.keys.push(core.KEY_DOWN) } else { input.keys.push(core.KEY_UP) }
        return 1
    }
    if at < 35 {
        input.has_pointer = true
        input.pointer_x = 300.0
        input.pointer_y = 80.0 + ((at * 5 % 12) as f32) * 30.0
        return 2
    }
    if at == 35 {
        input.keys.push(core.KEY_ESCAPE)
        return 0
    }
    return 3
}

fn sorted(ptr<vec<f64>> v) {
    var i = 1
    for i < v.len() {
        var x = (*v)[i]
        var k = i
        for k > 0 && (*v)[k - 1] > x {
            (*v)[k] = (*v)[k - 1]
            k -= 1
        }
        (*v)[k] = x
        i += 1
    }
}

fn pixel_hash(render.snapshot_t snap):u64 {
    var h = 0xcbf29ce484222325 as u64
    var i = 0
    var n = (snap.width as int) * (snap.height as int)
    for i < n {
        h = (h ^ ((snap.pixels[i] & 0xffffff) as u64)) * (0x100000001b3 as u64)
        i += 1
    }
    return h
}

// Rounds of the same input with a frame for each, timed one by one, but for the first; the Rust twin does the same. CHECK=1 tells a
// hash of the pixels of every frame.
fn bench(core.app_runner_app_t app, core.theme_t theme, u64 began) {
    var check = env_or('CHECK', '').len() > 0
    var runner = core.app_runner_new_theme(app, WIDTH as f32, HEIGHT as f32, theme)
    var target = core.offscreen_new_transparent(WIDTH as f32, HEIGHT as f32, 2.0)
    runner.start()
    var typing = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var keys = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var pointer = vec<f64>.alloc(&ac.heap, 0.0, 0)
    var first = 0.0
    var i = 0
    for i < BENCH_WARMUP + BENCH_STEPS * BENCH_ROUNDS {
        var kind = 3
        if i >= BENCH_WARMUP { kind = bench_input(&runner.ui.ctx.input, (i - BENCH_WARMUP) % BENCH_STEPS) }
        var start = core.monotonic_now_ns()
        target.frame(&runner, ((i * 16667) as f64) / 1000000.0)
        var end = core.monotonic_now_ns()
        var us = ((end - start) as f64) / 1000.0
        if i == 0 { first = ((end - began) as f64) / 1000000.0 }
        if i >= BENCH_WARMUP + BENCH_STEPS {
            if kind == 0 { typing.push(us) }
            if kind == 1 { keys.push(us) }
            if kind == 2 { pointer.push(us) }
        }
        if check { println('FRAME|', i, '|', pixel_hash(target.snapshot())) }
        i += 1
    }
    sorted(&typing)
    sorted(&keys)
    sorted(&pointer)
    println('NACOO|', typing[typing.len() / 2], '|', keys[keys.len() / 2], '|', pointer[pointer.len() / 2], '|', first)
}

fn main() {
    var began = core.monotonic_now_ns()
    var s = nacoo_t{query: '', seen: '', cache: env_or('NACOO_CACHE', '/tmp/nacoo')}
    s.apps = load_apps(s.cache)
    s.shown = vec<int>.alloc(&ac.heap, 0, 0)
    if s.apps.len() == 0 {
        println('no apps found; examples/nacoo/prep.sh lists them')
        return
    }
    var app = core.app_runner_app_for(&s)
    var theme = nacoo_theme()

    var snapshot = env_or('SNAPSHOT', '')
    if snapshot.len() > 0 {
        s.query = env_or('QUERY', '')
        var runner = core.app_runner_new_theme(app, WIDTH as f32, HEIGHT as f32, theme)
        var target = core.offscreen_new_transparent(WIDTH as f32, HEIGHT as f32, 2.0)
        runner.start()
        var t = 1.0
        var k = 0
        for k < 30 {
            target.frame(&runner, t)
            t += 0.016
            k += 1
        }
        if write_png(snapshot, target.snapshot()) { println('wrote', snapshot) }
        return
    }

    if env_or('BENCH', '').len() > 0 {
        bench(app, theme, began)
        return
    }

    var plain = env_or('NACOO_PLAIN', '').len() > 0
    var options = core.options_new('nacoo').size(WIDTH as f32, HEIGHT as f32).with_decorations(plain).with_transparent(!plain).with_resizable(false).with_always_on_top(true).centered().theme(theme)
    var nat = core.app_runner_native_new_options(app, options, true)
    if !nat.has_window {
        println('no window: there is none for this system yet; SNAPSHOT and BENCH work')
        return
    }
    nat.runner.start()
    var debug = env_or('NACOO_DEBUG', '').len() > 0
    var frames = 0
    var shadowed = plain
    for nat.runner.running && nat.runner.window_open {
        var now = now_s()
        var out = nat.step_integrated(now)
        frames += 1
        // The runner keeps a clear window without the system's shadow; Spotlight's panel has one,
        // which the system takes from the panel's pixels once they are on the screen.
        if !shadowed && out.drawn && nat.window_visible {
            core.platform_native_window_set_has_shadow(nat.handle, true)
            shadowed = true
        }
        if debug && (frames < 5 || frames % 200 == 0) {
            var o = core.platform_native_window_outer_rect(nat.handle)
            println('frame', frames, 'shown', nat.shown, 'visible', nat.window_visible, 'os visible', o.visible, o.x, o.y, o.width, o.height, 'repaint', out.repaint, 'wake', out.has_wake, out.wake - now, 'drawn', out.drawn)
        }
        var wait = 500
        if out.repaint {
            wait = 0
        } else if out.has_wake {
            var ms = ((out.wake - now) * 1000.0) as int
            if ms < wait { wait = ms }
            if wait < 0 { wait = 0 }
        }
        // The spare picture of the window is given back once it rests, as app_run does.
        var at = nat.poll(now)
        if at[0] {
            var ms = ((at[1] - now) * 1000.0) as int
            if ms < 0 { ms = 0 }
            if ms < wait { wait = ms }
        }
        nat.wait_native_events(wait as i32)
    }
}
