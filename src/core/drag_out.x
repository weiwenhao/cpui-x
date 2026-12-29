mod core

import allocator as ac
import libc
import cpui.src.font.{font_set_t}
import cpui.src.render

// Port of cpui/src/drag_out.rs value/DragOut labels (DragEnd tags).
pub const DRAG_END_DROPPED = 0
pub const DRAG_END_CANCELLED = 1

// Later: files whose paths are made when a program takes them, not before. `prepare` runs once,
// on the first call of paths; the paths it made are kept for the calls after (Prepared::Ready).
pub type drag_out_later_t = struct {
    int count
    fn():vec<string> prepare
    bool ready
    vec<string> made
}

// Later::paths: the paths, made by the first call and kept for the ones after.
pub fn drag_out_later_t.paths(*self):vec<string> {
    if !self.ready {
        self.ready = true
        var prepare = self.prepare
        self.made = prepare()
    }
    return self.made
}

pub type drag_out_t = struct {
    bool has_text
    string text
    vec<string> files
    // DragOut::later: Some(Later) when has_later. Kept behind a pointer, as Rust shares it in an
    // Arc, so that copies of the drag make the paths once.
    bool has_later
    ptr<drag_out_later_t> later
}
pub fn drag_out_new():drag_out_t { return drag_out_t{files: vec<string>.alloc(&ac.heap, '', 0)} }
// No drag out (Option::None, beside a has_drag_out flag): nothing to allocate or add files to.
pub fn drag_out_none():drag_out_t { return drag_out_t{} }
pub fn drag_out_text(string text):drag_out_t { return drag_out_t{has_text: true, text: text, files: vec<string>.alloc(&ac.heap, '', 0)} }
// DragOut::files: a drag of the files at `paths`.
pub fn drag_out_files(vec<string> paths):drag_out_t {
    var d = drag_out_new()
    for var i = 0; i < paths.len(); i += 1 {
        d.files.push(paths[i])
    }
    return d
}
// DragOut::files_later: a drag of `count` files whose paths `prepare` makes only when a program
// takes them, such as files that first have to be extracted from an archive: the drag starts at
// once, and releasing the button early does not lose it.
pub fn drag_out_files_later(int count, fn():vec<string> prepare):drag_out_t {
    var later = libc.malloc(@sizeof(drag_out_later_t) as u64) as ptr<drag_out_later_t>
    *later = drag_out_later_t{count: count, prepare: prepare}
    return drag_out_t{files: vec<string>.alloc(&ac.heap, '', 0), has_later: true, later: later}
}
// Frees the list of files, and the paths made later. The text and the paths it was given stay the application's.
pub fn drag_out_t.deinit(*self):void {
    self.files.deinit()
    if !self.has_later { return }
    for i in 0..self.later.made.len() { self.later.made[i].deinit() }
    self.later.made.deinit()
    libc.free(self.later as anyptr)
}
pub fn drag_out_t.add_file(*self, string path):void { self.files.push(path) }
pub fn drag_out_t.as_text(self):string { if self.has_text { return self.text }; return '' }
// DragOut::as_files: the files dragged, by their paths. Empty for the files of files_later.
pub fn drag_out_t.as_files(self):vec<string> { return self.files }
pub fn drag_out_t.file_count(self):int { return self.files.len() }
pub fn drag_out_t.is_empty(self):bool {
    if self.files.len() != 0 { return false }
    if self.has_later && self.later.count != 0 { return false }
    return !self.has_text || self.text.len() == 0
}

fn drag_trim(string s, int a_in, int b_in):(int, int) {
    var a = a_in
    var b = b_in
    for a < b {
        var c = s[a]
        if c != 32 && c != 9 && c != 10 && c != 13 { break }
        a += 1
    }
    for b > a {
        var c = s[b - 1]
        if c != 32 && c != 9 && c != 10 && c != 13 { break }
        b -= 1
    }
    return (a, b)
}
fn drag_slice(string s, int a, int b):string {
    if b <= a {
        [u8; 1] z = [0]
        return string.alloc(&ac.heap, &z[0] as anyptr, 0)
    }
    return string.alloc(&ac.heap, (s.ref() as int + a) as anyptr, b - a)
}
fn drag_int_text(int n):string {
    [u8; 20] buf = [32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32,32]
    var at = 20
    var v = n
    if v == 0 { at = 19; buf[19] = 48 as u8 }
    for v > 0 {
        at -= 1
        buf[at] = (48 + (v % 10)) as u8
        v = v / 10
    }
    return string.alloc(&ac.heap, &buf[at] as anyptr, 20 - at)
}

// Path::file_name: the last component of `path` when it is a name: separators repeat and "."
// parts drop out, as Path::components has them; none for a root, ".", ".." or nothing.
fn drag_file_name(string path):(bool, int, int) {
    var end = path.len()
    for end > 0 {
        // Separators after the component.
        for end > 0 && (path[end - 1] == 47 || path[end - 1] == 92) {
            end -= 1
        }
        if end == 0 { return (false, 0, 0) }
        var start = end
        for start > 0 && path[start - 1] != 47 && path[start - 1] != 92 {
            start -= 1
        }
        var len = end - start
        if len == 1 && path[start] == 46 {
            // A "." past the start drops out; a leading one is the current directory.
            if start == 0 { return (false, 0, 0) }
            end = start
            continue
        }
        if len == 2 && path[start] == 46 && path[start + 1] == 46 { return (false, 0, 0) }
        return (true, start, end)
    }
    return (false, 0, 0)
}

// DragOut::label: a line that says what is dragged, shown beside the pointer: the name of the
// file, how many files, or the first line of the text.
pub fn drag_out_t.label(self):string {
    if self.files.len() == 0 && self.has_later {
        if self.later.count == 1 { return drag_slice('1 file', 0, 6) }
        return drag_count_files(self.later.count)
    }
    if self.files.len() == 1 {
        var path = self.files[0]
        var name = drag_file_name(path)
        if name[0] { return drag_slice(path, name[1], name[2]) }
        return drag_slice(path, 0, path.len())
    }
    if self.files.len() == 0 && self.has_text {
        var start = 0
        for start < self.text.len() {
            var end = start
            for end < self.text.len() {
                if self.text[end] == 10 { break }
                end += 1
            }
            var tr = drag_trim(self.text, start, end)
            if tr[0] < tr[1] { return drag_slice(self.text, tr[0], tr[1]) }
            start = end + 1
        }
        return drag_slice(self.text, 0, 0)
    }
    return drag_count_files(self.files.len())
}

// format!("{count} files")
fn drag_count_files(int count):string {
    var num = drag_int_text(count)
    var tail = ' files'
    var n = num.len()
    var total = n + tail.len()
    var full = vec<u8>.alloc(&ac.heap, 0, total)
    for var i = 0; i < n; i += 1 {
        full[i] = num[i]
    }
    for var i = 0; i < tail.len(); i += 1 {
        full[n + i] = tail[i]
    }
    var res = string.alloc(&ac.heap, &full[0] as anyptr, total)
    full.deinit()
    num.deinit()
    return res
}

// ---- The picture shown beside the pointer while dragging out (drag_out.rs DragImage) ----

// DragImage: a picture of the dragged label, `width` × `height` physical pixels for a window of
// `scale`, row by row, premultiplied by alpha, as 0xAARRGGBB.
pub type drag_out_image_t = struct {
    u32 width
    u32 height
    f32 scale
    vec<u32> pixels
}

// IMAGE_MAX_WIDTH: the widest the picture is, in logical pixels.
pub const DRAG_OUT_IMAGE_MAX_WIDTH = 260.0

// DragImage::logical_size: the size in logical pixels of the window it was drawn for.
pub fn drag_out_image_t.logical_size(self):(f64, f64) {
    var scale = self.scale as f64
    return ((self.width as f64) / scale, (self.height as f64) / scale)
}

// Chip: what draws the picture, a panel, as a popover is, holding the label.
type drag_out_chip_t:app_t = struct {
    string label
    render.rect_t rect
}

pub fn drag_out_chip_t.ui(*self, ptr<ui_core_t> ui):void {
    var theme = ui.theme
    var style = style_row().px(theme.spacing * 1.5).py(theme.spacing).max_w(DRAG_OUT_IMAGE_MAX_WIDTH).bg(theme.surface).border(1.0, theme.border).rounded(theme.radius_lg)
    var chip = ui.container(style).children_with_response(fn(ptr<ui_core_t> ui) {
        ui.text(self.label).truncate().show()
    })
    self.rect = chip.rect()
}

// drag_image: draws `label` as a picture to show beside the pointer, with the app's theme and
// fonts, at the window's `scale` and the app's `zoom`. (false, _) if nothing could be drawn: the
// drag goes on without it.
pub fn drag_out_image(string label, theme_t theme, font_set_t fonts, f32 scale, f32 zoom):(bool, drag_out_image_t) {
    var drawn_at = scale * zoom
    var target = offscreen_with_fonts(DRAG_OUT_IMAGE_MAX_WIDTH + 8.0, 64.0, drawn_at, fonts).transparent(true)
    var chip = drag_out_chip_t{label: label}
    var ctx = app_runner_new_theme(app_runner_app_for(&chip), DRAG_OUT_IMAGE_MAX_WIDTH + 8.0, 64.0, theme)
    defer {
        ctx.deinit()
        target.deinit()
    }
    ctx.start()
    // The first frame places the panel, the second draws it where it is.
    target.frame(&ctx, 0.0)
    target.frame(&ctx, 0.0)
    var snapshot = target.snapshot()
    var right = libc.ceilf((chip.rect.x + chip.rect.w) * drawn_at)
    var bottom = libc.ceilf((chip.rect.y + chip.rect.h) * drawn_at)
    if right < 0.0 { right = 0.0 }
    if bottom < 0.0 { bottom = 0.0 }
    var width = right as u32
    var height = bottom as u32
    if width > snapshot.width { width = snapshot.width }
    if height > snapshot.height { height = snapshot.height }
    if width == 0 || height == 0 { return (false, drag_out_image_t{}) }
    var pixels = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    for u32 y = 0; y < height; y += 1 {
        var row = (y * snapshot.width) as int
        for var x = 0; x < width as int; x += 1 {
            pixels.push(snapshot.pixels[row + x])
        }
    }
    return (true, drag_out_image_t{width: width, height: height, scale: scale, pixels: pixels})
}
