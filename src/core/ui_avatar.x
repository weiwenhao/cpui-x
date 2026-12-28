mod core

import libc
import cpui.src.font.{font_weight_medium}
import cpui.src.render

// Port of crates/cpui/src/ui/avatar.rs: a round picture of someone, or their initials, and
// overlapping groups of them.
//
//   ui.avatar('Ada Lovelace').image(&photo).show()
//   ui.avatar_group().max(3).children(fn(ptr<core.ui_core_t> ui) { ui.avatar('Grace').small().show() })

// How much of an avatar the next one in a group covers.
const AVATAR_OVERLAP = 0.25
// The ring of the background around each avatar in a group.
const AVATAR_RING = 2.0

// An avatar, declared with Ui::avatar. Shown by `show` or `response` (Element's drop).
pub type ui_avatar_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t name
    ptr<bitmap_t> source
    f32 side
    render.color_t background
    bool has_gradient
    style_gradient_t gradient
    render.color_t ink
    ui_element_t el
}

// The avatars of the group being declared (Ui::avatars): counted, shown up to `max`.
pub type ui_avatar_grouped_t = struct {
    int max
    int count
    f32 size
    bool has_first
    f32 first
}

// A round picture of someone, or their initials when there is none. Screen readers read it as
// an image named `name`.
pub fn ui_core_t.avatar(*self, string name):ui_avatar_t {
    var t = self.theme
    return ui_avatar_t{
        ui: self,
        name: self.push_text(name),
        side: t.control_height,
        background: t.muted,
        ink: t.muted_foreground,
    }
}

// The picture, cropped to its middle square and drawn round, in place of the initials.
pub fn ui_avatar_t.image(self, ptr<bitmap_t> bitmap):ui_avatar_t {
    var a = self
    a.source = bitmap
    return a
}

// The color behind the initials.
pub fn ui_avatar_t.bg(self, render.color_t color):ui_avatar_t {
    var a = self
    a.background = color
    return a
}

// A gradient behind the initials, over the color.
pub fn ui_avatar_t.bg_gradient(self, style_gradient_t gradient):ui_avatar_t {
    var a = self
    a.has_gradient = true
    a.gradient = gradient
    return a
}

// The color of the initials.
pub fn ui_avatar_t.text_color(self, render.color_t color):ui_avatar_t {
    var a = self
    a.ink = color
    return a
}

pub fn ui_avatar_t.small(self):ui_avatar_t {
    var a = self
    a.side = self.ui.theme.control_height_sm
    return a
}

pub fn ui_avatar_t.large(self):ui_avatar_t {
    var a = self
    a.side = self.ui.theme.control_height_lg
    return a
}

// The diameter, at least a pixel.
pub fn ui_avatar_t.size(self, f32 size):ui_avatar_t {
    var a = self
    a.side = size
    if a.side < (1.0 as f32) { a.side = 1.0 as f32 }
    return a
}

@ui_element_own(ui_avatar_t, self)

// Avatar::show.
fn ui_avatar_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_IMAGE)
    var response = ui.respond(id, false)
    var size = self.side
    // In a group: counted, shown only up to the group's limit, and ringed.
    var grouped = false
    if ui.has_avatars {
        var group = &ui.avatars
        group.count += 1
        group.size = size
        if !group.has_first {
            group.has_first = true
            group.first = size
        }
        if group.count > group.max { return response }
        grouped = true
    }
    var outer = avatar_disc(size)
    if grouped { outer = avatar_disc(size + (2.0 as f32) * (AVATAR_RING as f32)).bg(ui.theme.background) }
    var node = ui.open_plain(outer)
    // Ui::decoration: it only shows something, so presses go to a widget around it.
    ui.widget_add(id, node)
    ui.ctx.register_decoration(id, node)
    var round = avatar_picture(ui, id, self.source, size)
    var inner = avatar_disc(size)
    if round != null {
        ui.image_leaf(&inner, size, size, round, '')
    } else {
        var style = inner.bg(self.background)
        if self.has_gradient {
            style.has_gradient = true
            style.gradient = self.gradient
        }
        ui.open_plain(style)
        var letters = avatar_initials_in(ui, self.name)
        var mark = ui.text_mark()
        if letters[0] >= 0 { avatar_write_upper(ui, letters[0]) }
        if letters[1] >= 0 { avatar_write_upper(ui, letters[1]) }
        var text = ui.text_from(ui_core_range_t{start: mark, end: ui.text_mark()})
        text.text_px(size * (0.4 as f32)).font_weight(font_weight_medium()).text_color(self.ink).show()
        ui.tree.close()
    }
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_IMAGE)
    access.label = self.name
    return response
}

// What the avatar shows of `source` at `size`: its round copy, made once for this picture at
// this size and kept in the local (id, "avatar"), or null without a picture.
type ui_avatar_kept_t = struct {
    bool has
    u64 of
    u32 at
    bitmap_t round
}

// Drop for the kept picture: its pixels.
fn avatar_kept_drop(anyptr p):void {
    var kept = p as ptr<ui_avatar_kept_t>
    if kept.has { kept.round.rgba.deinit() }
}

fn avatar_picture(ptr<ui_core_t> ui, u64 id, ptr<bitmap_t> source, f32 size):ptr<bitmap_t> {
    if source == null { return source }
    var side_f = libc.roundf(size * ui.table_scale())
    if side_f < (1.0 as f32) { side_f = 1.0 as f32 }
    var side = side_f as u32
    var kept = ui.local_mut_pair_drop<ui_avatar_kept_t>(id, 'avatar', ui_avatar_kept_t{}, avatar_kept_drop)
    if !kept.has || kept.of != source.key || kept.at != side {
        if kept.has { kept.round.rgba.deinit() }
        kept.has = avatar_circle(source, side, &kept.round)
        kept.of = source.key
        kept.at = side
    }
    if !kept.has { return 0 as anyptr as ptr<bitmap_t> }
    return &kept.round
}

// circle: the middle square of `source`, scaled to `side` and cut round with a smooth edge.
// False when the picture is empty.
fn avatar_circle(ptr<bitmap_t> source, u32 side, ptr<bitmap_t> out):bool {
    var width = source.width
    var height = source.height
    var crop = width
    if height < crop { crop = height }
    if crop == 0 { return false }
    var left = (width - crop) / 2
    var top = (height - crop) / 2
    var rgba = render.scale_rgba(&source.rgba[0] as anyptr, width, left as int, top as int, crop as int, crop as int, side as int, side as int)
    avatar_round_alpha(&rgba[0] as anyptr, side as int)
    bitmap_next_key += 1
    *out = bitmap_t{width: side, height: side, rgba: rgba, key: bitmap_next_key}
    return true
}

// Scales the alpha of each pixel of a side x side RGBA square by how much of it lies inside the
// circle the square holds: 1 within, 0 beyond, and the distance to the edge between.
fn avatar_round_alpha(anyptr rgba, int side) {
    var radius = (side as f32) / (2.0 as f32)
    var p = rgba as ptr<u8>
    var y = 0
    for y < side {
        var dy = (y as f32) + (0.5 as f32) - radius
        var dy2 = dy * dy
        var x = 0
        for x < side {
            var dx = (x as f32) + (0.5 as f32) - radius
            var inside = radius - libc.sqrtf(dx * dx + dy2) + (0.5 as f32)
            if inside < (1.0 as f32) {
                if inside < (0.0 as f32) { inside = 0.0 as f32 }
                var alpha = ((rgba as int) + (y * side + x) * 4 + 3) as anyptr as ptr<u8>
                *alpha = (((*alpha) as f32) * inside) as u8
            }
            x += 1
        }
        y += 1
    }
}

fn avatar_disc(f32 size):style_t {
    return style_row().w_px(size).h_px(size).center().rounded(9999.0 as f32)
}

// initials: of a Han or Hangul name, the given name (its last two characters, the family name
// coming first); of other names, the first letters of the first two words. -1 for none.
pub fn avatar_initials(string name):(int, int) {
    return avatar_initials_of(name.ref(), name.len())
}

fn avatar_initials_in(ptr<ui_core_t> ui, ui_core_range_t name):(int, int) {
    var data = (ui.strings.ref() as int + name.start as int) as anyptr
    return avatar_initials_of(data, (name.end - name.start) as int)
}

fn avatar_initials_of(anyptr data, int len):(int, int) {
    // name.trim()
    var start = 0
    var end = len
    for start < end {
        var c = avatar_decode(data, start, end)
        if !text_edit_is_whitespace_exact(c[0]) { break }
        start += c[1]
    }
    for end > start {
        var back = avatar_back(data, start, end)
        var c = avatar_decode(data, back, end)
        if !text_edit_is_whitespace_exact(c[0]) { break }
        end = back
    }
    if start == end { return (-1, -1) }
    // Family name first, and people go by the given name, often two characters.
    var all = true
    var at = start
    for at < end {
        var c = avatar_decode(data, at, end)
        if !avatar_han_or_hangul(c[0]) {
            all = false
            break
        }
        at += c[1]
    }
    if all {
        var last_at = avatar_back(data, start, end)
        var last = avatar_decode(data, last_at, end)
        if last_at == start { return (last[0], -1) }
        var before = avatar_decode(data, avatar_back(data, start, last_at), end)
        return (before[0], last[0])
    }
    // The first letters of the first two words (split_whitespace).
    var first = -1
    var second = -1
    var in_word = false
    at = start
    for at < end {
        var c = avatar_decode(data, at, end)
        if text_edit_is_whitespace_exact(c[0]) {
            in_word = false
        } else if !in_word {
            in_word = true
            if first < 0 {
                first = c[0]
            } else {
                second = c[0]
                break
            }
        }
        at += c[1]
    }
    return (first, second)
}

fn avatar_han_or_hangul(int c):bool {
    return (c >= 0x3400 && c <= 0x4dbf) || (c >= 0x4e00 && c <= 0x9fff) || (c >= 0xf900 && c <= 0xfaff) || (c >= 0x20000 && c <= 0x3134f) || (c >= 0xac00 && c <= 0xd7a3)
}

// The character at `at` of valid UTF-8 and its length.
fn avatar_decode(anyptr data, int at, int end):(int, int) {
    var p = ((data as int) + at) as anyptr as ptr<u8>
    var b = (*p) as int
    if b < 0x80 { return (b, 1) }
    var n = 2
    var c = b & 0x1f
    if b >= 0xf0 {
        n = 4
        c = b & 0x07
    } else if b >= 0xe0 {
        n = 3
        c = b & 0x0f
    }
    if at + n > end { return (0xfffd, 1) }
    var i = 1
    for i < n {
        var q = ((data as int) + at + i) as anyptr as ptr<u8>
        c = (c << 6) | ((*q) as int & 0x3f)
        i += 1
    }
    return (c, n)
}

// Where the character before `end` starts.
fn avatar_back(anyptr data, int start, int end):int {
    var at = end - 1
    for at > start {
        var p = ((data as int) + at) as anyptr as ptr<u8>
        if ((*p) as int & 0xc0) != 0x80 { break }
        at -= 1
    }
    return at
}

// `letter.to_uppercase()` written to Context::strings: one character or more (ß is SS).
fn avatar_write_upper(ptr<ui_core_t> ui, int c) {
    var (first, second, third) = text_edit_upper_cps(c)
    if first == 0 {
        avatar_write_char(ui, c)
        return
    }
    avatar_write_char(ui, first)
    if second != 0 { avatar_write_char(ui, second) }
    if third != 0 { avatar_write_char(ui, third) }
}

fn avatar_write_char(ptr<ui_core_t> ui, int c) {
    [u8; 4] bytes = [0, 0, 0, 0]
    var n = 1
    if c < 0x80 {
        bytes[0] = c as u8
    } else if c < 0x800 {
        bytes[0] = (0xc0 | (c >> 6)) as u8
        bytes[1] = (0x80 | (c & 0x3f)) as u8
        n = 2
    } else if c < 0x10000 {
        bytes[0] = (0xe0 | (c >> 12)) as u8
        bytes[1] = (0x80 | ((c >> 6) & 0x3f)) as u8
        bytes[2] = (0x80 | (c & 0x3f)) as u8
        n = 3
    } else {
        bytes[0] = (0xf0 | (c >> 18)) as u8
        bytes[1] = (0x80 | ((c >> 12) & 0x3f)) as u8
        bytes[2] = (0x80 | ((c >> 6) & 0x3f)) as u8
        bytes[3] = (0x80 | (c & 0x3f)) as u8
        n = 4
    }
    ui.write_bytes(&bytes[0] as anyptr, n)
}

// ---------------------------------------------------------------------------
// AvatarGroup
// ---------------------------------------------------------------------------

// Avatars that overlap in a row, declared with Ui::avatar_group.
pub type ui_avatar_group_t = struct {
    ptr<ui_core_t> ui
    int most
}

// The group while its avatars are declared, between children_begin and children_end.
pub type ui_avatar_group_open_t = struct {
    ptr<ui_core_t> ui
    u32 row
    ui_avatar_grouped_t group
    bool had_outer
    ui_avatar_grouped_t outer
}

// Avatars that overlap, such as the people in a conversation.
pub fn ui_core_t.avatar_group(*self):ui_avatar_group_t {
    return ui_avatar_group_t{ui: self, most: 0x7fffffff}
}

// Shows at most `max` avatars, then a count of the others.
pub fn ui_avatar_group_t.max(self, int max):ui_avatar_group_t {
    var g = self
    g.most = max
    return g
}

// Declares the avatars with `f`.
pub fn ui_avatar_group_t.children(self, fn(ptr<ui_core_t>):void f) {
    var open = self.children_begin()
    f(self.ui)
    open.children_end()
}

pub fn ui_avatar_group_t.children_begin(self):ui_avatar_group_open_t {
    var ui = self.ui
    // children_end sets its gap.
    ui.tree.late = true
    var row = ui.open_plain(style_row())
    var group = ui_avatar_grouped_t{max: self.most, count: 0, size: ui.theme.control_height}
    var open = ui_avatar_group_open_t{ui: ui, row: row, group: group, had_outer: ui.has_avatars, outer: ui.avatars}
    ui.has_avatars = true
    ui.avatars = group
    return open
}

pub fn ui_avatar_group_open_t.children_end(self) {
    var ui = self.ui
    var t = ui.theme
    var group = self.group
    if ui.has_avatars { group = ui.avatars }
    ui.has_avatars = self.had_outer
    ui.avatars = self.outer
    // Known only once the avatars are declared; sizes in one group are meant to be equal.
    var first = group.size
    if group.has_first { first = group.first }
    ui.tree.nodes[self.row].style.gap = -(first * (AVATAR_OVERLAP as f32))
    var rest = group.count - group.max
    if rest > 0 {
        var size = group.size
        ui.open_plain(avatar_disc(size + (2.0 as f32) * (AVATAR_RING as f32)).bg(t.background))
        ui.open_plain(avatar_disc(size).bg(t.muted))
        var mark = ui.text_mark()
        ui.write_str('+')
        ui.write_int(rest)
        var text = ui.text_from(ui_core_range_t{start: mark, end: ui.text_mark()})
        text.text_px(size * (0.36 as f32)).font_weight(font_weight_medium()).text_color(t.muted_foreground).show()
        ui.tree.close()
        ui.tree.close()
    }
    ui.tree.close()
}
