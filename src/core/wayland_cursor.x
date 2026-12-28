#!target linux
mod core

import libc

// The pointer's shape. A compositor with cursor-shape-v1 draws it; for the others (GNOME before 48) it comes from the
// user's Xcursor theme, found as the xcursor crate 0.3 does for winit.

// The CURSOR_* there are.
const WL_CURSORS = 25
// winit's default size, in logical pixels.
const WL_CURSOR_SIZE = 24
const WL_THEME_DEPTH = 5

type wl_cursor_t = struct {
    // The pixels per point it was made for, 0 for none yet.
    int scale
    u32 buffer
    int width
    int height
    int x
    int y
}

u32 g_wl_cursors = 0
u32 g_wl_cursor = 0
u32 g_wl_cursor_surface = 0
u32 g_wl_cursor_viewport = 0
[wl_cursor_t; 25] g_wl_cursor_images = []

// The shape in cursor-shape-v1, and what a theme calls it: the name in CSS, then the older ones (cursor-icon's alt_names).
fn wl_cursor_names(int cursor):(int, string) {
    if cursor == CURSOR_POINTER { return (4, 'pointer hand2 hand1 hand pointing_hand') }
    if cursor == CURSOR_TEXT { return (9, 'text xterm ibeam') }
    if cursor == CURSOR_VERTICAL_TEXT { return (10, 'vertical-text') }
    if cursor == CURSOR_GRAB { return (16, 'grab openhand fleur') }
    if cursor == CURSOR_GRABBING { return (17, 'grabbing closedhand') }
    if cursor == CURSOR_RESIZE_HORIZONTAL { return (26, 'ew-resize h_double_arrow size_hor') }
    if cursor == CURSOR_RESIZE_VERTICAL { return (27, 'ns-resize v_double_arrow size_ver') }
    if cursor == CURSOR_RESIZE_NESW { return (28, 'nesw-resize fd_double_arrow size_bdiag') }
    if cursor == CURSOR_RESIZE_NWSE { return (29, 'nwse-resize bd_double_arrow size_fdiag') }
    if cursor == CURSOR_RESIZE_COLUMN { return (30, 'col-resize split_h h_double_arrow sb_h_double_arrow') }
    if cursor == CURSOR_RESIZE_ROW { return (31, 'row-resize split_v v_double_arrow sb_v_double_arrow') }
    if cursor == CURSOR_MOVE { return (13, 'move') }
    if cursor == CURSOR_ALL_SCROLL { return (32, 'all-scroll size_all') }
    if cursor == CURSOR_CROSSHAIR { return (8, 'crosshair cross') }
    if cursor == CURSOR_CELL { return (7, 'cell plus') }
    if cursor == CURSOR_PROGRESS { return (5, 'progress left_ptr_watch half-busy') }
    if cursor == CURSOR_WAIT { return (6, 'wait watch') }
    if cursor == CURSOR_COPY { return (12, 'copy') }
    if cursor == CURSOR_ALIAS { return (11, 'alias link') }
    if cursor == CURSOR_NOT_ALLOWED { return (15, 'not-allowed crossed_circle forbidden') }
    if cursor == CURSOR_HELP { return (3, 'help question_arrow whats_this') }
    if cursor == CURSOR_CONTEXT_MENU { return (2, 'context-menu') }
    if cursor == CURSOR_ZOOM_IN { return (33, 'zoom-in') }
    if cursor == CURSOR_ZOOM_OUT { return (34, 'zoom-out') }
    return (1, 'default left_ptr arrow top_left_arrow left_arrow')
}

// Shows `cursor` over a window with `scale` 120ths of a pixel per point.
fn wl_cursor_show(int cursor, u32 scale):void {
    var (shape, names) = wl_cursor_names(cursor)
    if g_wl_cursor != 0 {
        wl_call2(g_wl_cursor, 1, g_wl_enter_serial, shape as u32)
        return
    }
    if g_wl_pointer == 0 { return }
    var pixels = (scale as int + 119) / 120
    if g_wl_viewporter == 0 { pixels = 1 }
    if cursor < 0 || cursor >= WL_CURSORS { cursor = CURSOR_DEFAULT }
    var image = &g_wl_cursor_images[cursor]
    if image.scale != pixels {
        if image.buffer != 0 { wl_call(image.buffer, 0) }
        *image = wl_cursor_t{scale: pixels}
        wl_cursor_load(image, names)
        if image.buffer == 0 && cursor != CURSOR_DEFAULT {
            var (_, usual) = wl_cursor_names(CURSOR_DEFAULT)
            wl_cursor_load(image, usual)
        }
    }
    if image.buffer == 0 { return }
    if g_wl_cursor_surface == 0 {
        g_wl_cursor_surface = wl_new_id()
        wl_call1(g_wl_compositor, 0, g_wl_cursor_surface)
        if g_wl_viewporter != 0 {
            g_wl_cursor_viewport = wl_new_id()
            wl_call2(g_wl_viewporter, 1, g_wl_cursor_viewport, g_wl_cursor_surface)
        }
    }
    wl_begin(g_wl_cursor_surface, 1, 0)
    wl_put(image.buffer)
    wl_put(0)
    wl_put(0)
    wl_end()
    if g_wl_cursor_viewport != 0 { wl_call2(g_wl_cursor_viewport, 2, (image.width / pixels) as u32, (image.height / pixels) as u32) }
    wl_call4(g_wl_cursor_surface, 9, 0, 0, 0x7FFFFFFF, 0x7FFFFFFF)
    wl_call(g_wl_cursor_surface, 6)
    wl_call4(g_wl_pointer, 0, g_wl_enter_serial, g_wl_cursor_surface, (image.x / pixels) as u32, (image.y / pixels) as u32)
}

// The first of `names` that the user's theme has.
fn wl_cursor_load(ptr<wl_cursor_t> image, string names):void {
    var theme = wl_path_t{}
    if !theme.add_variable('XCURSOR_THEME') { theme.add('default'.ref(), 7) }
    var from = 0
    for from < names.len() {
        var to = from
        for to < names.len() && names[to] != 32 { to += 1 }
        var name = wl_path_t{}
        name.add('/cursors/'.ref(), 9)
        name.add((names.ref() as int + from) as anyptr, to - from)
        var file = wl_theme_file(&theme, &name, 0)
        if file.len > 0 {
            wl_cursor_read(image, &file)
            wl_c_munmap(file.base as anyptr, file.len as u64)
            if image.buffer != 0 { return }
        }
        from = to + 1
    }
}

fn wl_theme_file(ptr<wl_path_t> theme, ptr<wl_path_t> name, int depth):wl_text_t {
    var path = wl_path_t{}
    var at = 0
    for wl_icon_folder(at, &path) {
        path.add('/'.ref(), 1)
        path.add(&theme.bytes[0] as anyptr, theme.len)
        path.add(&name.bytes[0] as anyptr, name.len)
        var file = wl_file_text(&path)
        if file.len > 0 { return file }
        at += 1
    }
    if depth == WL_THEME_DEPTH { return wl_text_t{} }
    // Then in the theme it inherits from, "default" where it names none.
    var other = wl_path_t{}
    at = 0
    for other.len == 0 && wl_icon_folder(at, &path) {
        path.add('/'.ref(), 1)
        path.add(&theme.bytes[0] as anyptr, theme.len)
        path.add('/index.theme'.ref(), 12)
        var index = wl_file_text(&path)
        if index.len > 0 {
            if index.past('Inherits', index.len) {
                for index.byte(index.at) == 32 || index.byte(index.at) == 61 { index.at += 1 }
                var from = index.at
                for index.byte(index.at) > 32 && index.byte(index.at) != 44 && index.byte(index.at) != 59 { index.at += 1 }
                other.add((index.base + from) as anyptr, index.at - from)
            }
            wl_c_munmap(index.base as anyptr, index.len as u64)
        }
        at += 1
    }
    if other.len == 0 {
        if theme.len == 7 && libc.memcmp(&theme.bytes[0] as anyptr, 'default'.ref(), 7) == 0 { return wl_text_t{} }
        other.add('default'.ref(), 7)
    }
    return wl_theme_file(&other, name, depth + 1)
}

// theme_search_paths: the folder number `at` to look for themes in; false after the last.
fn wl_icon_folder(int at, ptr<wl_path_t> path):bool {
    *path = wl_path_t{}
    if path.add_variable('XCURSOR_PATH') { return wl_path_part(path, at) }
    if at == 0 {
        if path.add_variable('XDG_DATA_HOME') { return true }
        if path.add_variable('HOME') { path.add('/.local/share/icons'.ref(), 19) }
        return true
    }
    if at == 1 {
        if path.add_variable('HOME') { path.add('/.icons'.ref(), 7) }
        return true
    }
    if !path.add_variable('XDG_DATA_DIRS') { path.add('/usr/local/share:/usr/share'.ref(), 27) }
    if !wl_path_part(path, at - 2) { return false }
    path.add('/icons'.ref(), 6)
    return true
}

// Keeps the entry number `at` of a list with colons.
fn wl_path_part(ptr<wl_path_t> path, int at):bool {
    var from = 0
    for at > 0 && from < path.len {
        if path.bytes[from] == 58 { at -= 1 }
        from += 1
    }
    if from >= path.len { return false }
    var to = from
    for to < path.len && path.bytes[to] != 58 { to += 1 }
    var part = wl_path_t{}
    part.add(&path.bytes[from] as anyptr, to - from)
    *path = part
    return true
}

fn wl_text_t.word(*self, int at):int {
    return (self.byte(at) as int) | ((self.byte(at + 1) as int) << 8) | ((self.byte(at + 2) as int) << 16) | ((self.byte(at + 3) as int) << 24)
}

// The first picture of an Xcursor file whose size is nearest to the one wanted (libXcursor's _XcursorFindBestSize).
fn wl_cursor_read(ptr<wl_cursor_t> image, ptr<wl_text_t> file):void {
    if !file.has(0, 'Xcur') { return }
    var wanted = wl_path_t{}
    var size = 0
    if wanted.add_variable('XCURSOR_SIZE') {
        var i = 0
        for i < wanted.len && wanted.bytes[i] >= 48 && wanted.bytes[i] <= 57 {
            size = size * 10 + wanted.bytes[i] as int - 48
            i += 1
        }
    }
    if size == 0 { size = WL_CURSOR_SIZE }
    size = size * image.scale
    var entry = file.word(4)
    var count = file.word(12)
    var best = -1
    var best_off = 0
    var i = 0
    for i < count && entry + 12 <= file.len {
        // XCURSOR_IMAGE_TYPE
        if file.word(entry) == 0xFFFD0002 {
            var off = file.word(entry + 4) - size
            if off < 0 { off = -off }
            if best < 0 || off < best_off {
                best = file.word(entry + 8)
                best_off = off
            }
        }
        entry += 12
        i += 1
    }
    if best < 0 || best + 36 > file.len { return }
    var width = file.word(best + 16)
    var height = file.word(best + 20)
    if width <= 0 || height <= 0 || width > 0x7FFF || height > 0x7FFF || best + 36 + width * height * 4 > file.len { return }
    // libwayland takes no pool that is smaller than its buffers.
    var bytes = width * height * 4
    var (fd, base) = wl_shared(bytes)
    if base == null { return }
    libc.memcpy(base, (file.base + best + 36) as anyptr, bytes as u64)
    var pool = wl_pool(fd, bytes)
    image.buffer = wl_pool_buffer(pool, 0, width, height, width * 4, WL_ARGB)
    wl_call(pool, 1)
    wl_c_munmap(base, bytes as u64)
    image.width = width
    image.height = height
    image.x = file.word(best + 24)
    image.y = file.word(best + 28)
}
