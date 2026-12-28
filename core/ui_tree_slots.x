mod core

import libc
import reflect.{vec_t}
import cpui.render as render

// A build that comes out as the one painted last writes no tree. Each box, leaf and text is compared with what the
// painted tree holds in its place, as Jetpack Compose compares with its slot table, and only counted when it is the
// same: its node and content are left as chance has them. Widgets that write nodes of their own do so as ever, and
// same_inputs (ui_tree_reuse.x) compares those at the end. With the first difference write_out puts the tree so far
// in its place, and the build goes on as any other.

// layout_tree_t.how: who wrote a node and its content. All but the first write the same bytes for the same arguments
// and nothing afterwards, so that comparing the arguments is enough.
const SLOT_OTHER = 0
const SLOT_BOX = 1
const SLOT_LEAF = 2
const SLOT_TEXT = 3
// Written as any other, but the style may change until its container closes.
const SLOT_LATE = 4
// How many nodes on slot_ahead looks.
const SLOTS_AHEAD = 3

// Room for `count` elements and an eighth more in an empty vec, at once: doubling to it would leave the heap full of holes.
fn frame_vec_reserve<T>(ptr<vec<T>> values, int count):void {
    var header = values as anyptr as ptr<vec_t>
    if header.capacity >= count { return }
    var room = count + count / 8
    var data = libc.malloc((room * @sizeof(T)) as u64)
    if data == null { return }
    libc.free(header.data)
    header.data = data
    header.capacity = room
}

// The build starts, with an empty tree: whether there is a painted one to compare it with.
fn ui_core_t.start_slots(*self):void {
    var before = &self.before
    var n = before.nodes.len()
    frame_vec_clear(&self.tree.written)
    frame_vec_clear(&before.pins)
    frame_vec_clear(&before.looks)
    before.looks_moved = 0
    before.reselected = false
    self.tree.checked = 0
    self.built_rev = self.measure_rev
    frame_vec_reserve(&self.tree.nodes, n)
    frame_vec_reserve(&self.tree.how, n)
    frame_vec_reserve(&self.elements, n)
    self.tree.skipping = before.serial != 0 && !before.moved && before.measure_rev == self.measure_rev && n > 0 && before.elements.len() == n && before.how.len() == n && before.drawn.len() == n
    if self.tree.skipping {
        self.swap_strings()
        self.strings_stay = true
        var arena = &self.strings as anyptr as ptr<vec_t>
        self.strings_painted = arena.length
        arena.length = 0
    }
}

// Other strings follow: the tree painted last has its own again, and those written so far are copied.
fn ui_core_t.part_strings(*self):void {
    if !self.strings_stay { return }
    var n = self.strings.len()
    self.give_strings_back()
    var arena = &self.strings as anyptr as ptr<vec_t>
    arena.length = 0
    *(arena.data as ptr<u8>) = 0 as u8
    self.write_bytes(self.before.strings.ref(), n)
}

// The strings of this tree and of the one painted last change places, the latter as long as they were.
fn ui_core_t.give_strings_back(*self):void {
    var painted = &self.strings as anyptr as ptr<vec_t>
    painted.length = self.strings_painted
    self.strings_stay = false
    self.swap_strings()
}

fn ui_core_t.swap_strings(*self):void {
    var strings = self.strings
    self.strings = self.before.strings
    self.before.strings = strings
}

#target arm64
inst PRELOAD(reg64 at) -> {
    // prfm pldl1keep, [at]
    return [0xf9800000 | (at.id << 5)]
}

#target amd64
inst PRELOAD(reg64 at) -> {
    // prefetcht0 [at + 0]
    u8 rex = (0x40 | (at.id >> 3)) as u8
    u8 modrm = (0x48 | (at.id & 7)) as u8
    if (at.id & 7) == 4 { return [rex, 0x0f, 0x18, modrm, 0x24, 0] }
    return [rex, 0x0f, 0x18, modrm, 0]
}

// Brings where a node hangs and what is compared of its content near, while the caller goes on: the painted tree is
// larger than the caches next to the core.
#target arm64, amd64
asm slot_ahead(anyptr node, anyptr content):int {
    PRELOAD content
    content = ADD content, 64
    PRELOAD content
    content = ADD content, 64
    PRELOAD content
    node = ADD node, @offsetof(node_t, parent)
    PRELOAD node
    i64 done = 0
    RET done
}

#target riscv64
fn slot_ahead(anyptr node, anyptr content):int { return 0 }

// One more node that is the same as the painted one in its place.
fn ui_core_t.skip_node(*self, u8 how):u32 {
    var nodes = &self.tree.nodes as anyptr as ptr<vec_t>
    var elements = &self.elements as anyptr as ptr<vec_t>
    var index = nodes.length
    nodes.length = index + 1
    elements.length = index + 1
    var slot = frame_vec_append_raw(&self.tree.how)
    *slot = how
    return index as u32
}

// Whether the build still comes out as the painted tree. The nodes that widgets wrote are compared once the next one
// starts: by then all but those of SLOT_LATE are done.
fn ui_core_t.comparing(*self):bool {
    if !self.tree.skipping { return false }
    var tree = &self.tree
    var n = tree.written.len()
    for tree.checked < n {
        var i = tree.written[tree.checked] as int
        if tree.how[i] == SLOT_LATE { return true }
        if !self.same_row(i) {
            self.write_out()
            return false
        }
        tree.checked += 1
    }
    return true
}

// Whether the node written at `i` is the painted one, but for its look and where it is pinned.
fn ui_core_t.same_row(*self, int i):bool {
    var before = &self.before
    if i >= before.nodes.len() { return false }
    var a = &self.tree.nodes[i]
    var b = &before.nodes[i]
    var c = &self.elements[i]
    var d = &before.elements[i]
    if c.kind == UI_CORE_CONTENT_RICH { return false }
    // Where a floating node lies follows from this and its size alone, in the same window.
    if a.has_float && !bytes_same(a as anyptr, b as anyptr, @offsetof(node_t, floating), @offsetof(node_t, floating) + @sizeof(place_t)) { return false }
    if c.kind == UI_CORE_CONTENT_IMAGE && !self.same_image(c, d) { return false }
    // Only its revision tells what a custom area draws.
    if c.kind == UI_CORE_CONTENT_CUSTOM && !c.custom_has_rev { return false }
    if c.kind == UI_CORE_CONTENT_INPUT && d.kind == UI_CORE_CONTENT_INPUT && !self.same_input(c, d) { return false }
    if !bytes_same(a as anyptr, b as anyptr, @offsetof(node_t, col_weights_start), @offsetof(node_t, row_weights_len) + @sizeof(u32)) { return false }
    // With the same parents all links are the same.
    var from = @offsetof(node_t, content_w)
    if !bytes_same(a as anyptr, b as anyptr, from, @offsetof(node_t, first)) { return false }
    if !bytes_same(a as anyptr, b as anyptr, @offsetof(node_t, both_axes), @offsetof(node_t, shrink)) { return false }
    // The layout works a wrapped text's height out from its lines, and a box's shrink from its children.
    if a.content_h != b.content_h && !(c.kind == UI_CORE_CONTENT_TEXT && c.wrap) { return false }
    if b.first == layout_none() && a.shrink != b.shrink && a.style.width.kind != SIZING_FIXED { return false }
    [u64; 2] spare = [0, 0]
    var painted = &b.style
    var row = style_t{}
    if a.pairs == PAIR_ROW as u8 {
        // The layout decides which way a pair of a description list lies.
        row = b.style
        row.direction = a.style.direction
        row.cross = a.style.cross
        painted = &row
    }
    var same = rows_alike_asm(a as anyptr, painted as anyptr, @sizeof(node_t), @sizeof(style_t), 1, &spare[0] as anyptr) == 1
    if same { same = rows_alike_asm(c as anyptr, d as anyptr, @sizeof(ui_core_content_t), @offsetof(ui_core_content_t, text_ellipsis), 1, &spare[0] as anyptr) == 1 }
    if !same && !self.only_look(i, &a.style, c) { return false }
    if a.has_pin && (a.pin.kind != b.pin.kind || a.pin.a != b.pin.a || a.pin.b != b.pin.b) {
        before.pins.push(ui_core_moved_pin_t{node: i as u32, pin: b.pin, rect: b.rect})
    }
    return true
}

// The bytes from..to of two structs.
fn bytes_same(anyptr a, anyptr b, int from, int to):bool {
    return libc.memcmp((a as int + from) as anyptr, (b as int + from) as anyptr, (to - from) as u64) == 0
}

// How many nodes of a tree that is taken over may look different.
const LOOKS_MAX = 256

// A node of the painted tree in other colors: those of the new build, and once its layout is taken over those it was
// painted in.
pub type ui_core_look_t = struct {
    u32 node
    style_t style
    ui_core_content_t content
    // It lies somewhere else as well, in another size maybe (only_moved): where it was painted.
    bool moved
    render.rect_t rect
}

// Whether node i differs from the painted one only in what neither the layout nor how far it reaches depends on: colors,
// the background, the corners, how far a check or switch is on, what is drawn on a canvas of the same size. Then its look
// is kept, to be put in its place.
fn ui_core_t.only_look(*self, int i, ptr<style_t> style, ptr<ui_core_content_t> content):bool {
    var looks = &self.before.looks
    if looks.len() == LOOKS_MAX { return false }
    var old = &self.before.nodes[i].style
    // What scrolls and what others are clipped to is compared by its look elsewhere.
    if style.clip { return false }
    if !bytes_same(style as anyptr, old as anyptr, @offsetof(style_t, shadow), @offsetof(style_t, has_background)) { return false }
    if !bytes_same(style as anyptr, old as anyptr, @offsetof(style_t, has_border), @sizeof(style_t)) { return self.only_moved(i, style, content) }
    var kind = content.kind
    var drawing = kind == UI_CORE_CONTENT_DRAWING
    // What an input shows is compared by same_input.
    if !drawing && kind != UI_CORE_CONTENT_BOX && kind != UI_CORE_CONTENT_RULE && kind != UI_CORE_CONTENT_TEXT && kind != UI_CORE_CONTENT_CHECK && kind != UI_CORE_CONTENT_SWITCH && kind != UI_CORE_CONTENT_RADIO && kind != UI_CORE_CONTENT_INPUT { return false }
    var was = &self.before.elements[i] as anyptr
    var now = content as anyptr
    if !bytes_same(now, was, 0, @offsetof(ui_core_content_t, color)) { return false }
    if !bytes_same(now, was, @offsetof(ui_core_content_t, wrap), @offsetof(ui_core_content_t, check_checked)) { return false }
    // The commands of a drawing are those of this build, wherever they are among them.
    if !bytes_same(now, was, @offsetof(ui_core_content_t, draw_w), @offsetof(ui_core_content_t, text_ellipsis)) { return false }
    if !drawing && !bytes_same(now, was, @offsetof(ui_core_content_t, payload), @offsetof(ui_core_content_t, draw_w)) { return false }
    (*looks).push(ui_core_look_t{node: i as u32, style: *style, content: *content})
    return true
}

// Whether node i is a box with nothing in it that lies out of the flow, differing from the painted one in where it is
// put and its size alone, which the layout takes from its style: the bar behind the chosen row on its way to the next.
fn ui_core_t.only_moved(*self, int i, ptr<style_t> style, ptr<ui_core_content_t> content):bool {
    var node = &self.before.nodes[i]
    var old = &node.style
    if !style.absolute || content.kind != UI_CORE_CONTENT_BOX || self.before.elements[i].kind != UI_CORE_CONTENT_BOX { return false }
    if node.first != layout_none() || node.has_float || node.has_pin { return false }
    if style.width.kind != SIZING_FIXED || style.height.kind != SIZING_FIXED || old.width.kind != SIZING_FIXED || old.height.kind != SIZING_FIXED { return false }
    // Anything that holds the size back would show in the painted one.
    if node.rect.w != old.width.value || node.rect.h != old.height.value { return false }
    if style.min_width > 0.0 || style.min_height > 0.0 || style.max_width < style.width.value || style.max_height < style.height.value { return false }
    var there = *style
    there.width = old.width
    there.height = old.height
    there.inset = old.inset
    if !bytes_same(&there as anyptr, old as anyptr, 0, @sizeof(style_t)) { return false }
    self.before.looks.push(ui_core_look_t{node: i as u32, style: *style, content: *content, moved: true, rect: node.rect})
    self.before.looks_moved += 1
    return true
}

// The nodes of `looks` change looks with those in the list.
fn ui_core_t.swap_looks(*self):void {
    var looks = &self.before.looks
    var i = 0
    for i < looks.len() {
        var look = &(*looks)[i]
        var node = &self.tree.nodes[look.node as int]
        var content = &self.elements[look.node as int]
        var style = node.style
        node.style = look.style
        look.style = style
        if look.moved {
            node.rect.w = node.style.width.value
            node.rect.h = node.style.height.value
        }
        var color = content.color
        content.color = look.content.color
        look.content.color = color
        var from = @offsetof(ui_core_content_t, check_checked)
        var size = (@offsetof(ui_core_content_t, payload) - from) as u64
        [u64; 16] kept = [0]
        var a = (content as anyptr as int + from) as anyptr
        var b = (&look.content as anyptr as int + from) as anyptr
        libc.memmove(&kept[0] as anyptr, a, size)
        libc.memmove(a, b, size)
        libc.memmove(b, &kept[0] as anyptr, size)
        var drawing = &look.content
        var start = content.draw_start
        var end = content.draw_end
        var hash = content.draw_hash
        content.draw_start = drawing.draw_start
        content.draw_end = drawing.draw_end
        content.draw_hash = drawing.draw_hash
        drawing.draw_start = start
        drawing.draw_end = end
        drawing.draw_hash = hash
        i += 1
    }
}

// Whether the next node is a painted one written by `how` with this style, but for its look, and the same parent.
fn ui_core_t.same_style(*self, ptr<style_t> style, u8 how):bool {
    var before = &self.before
    var i = self.tree.nodes.len()
    if i >= before.nodes.len() || before.how[i] != how { return false }
    var node = &before.nodes[i]
    if node.parent != self.tree.current() { return false }
    [u64; 2] spare = [0, 0]
    if rows_alike_asm(style as anyptr, node as anyptr, @sizeof(style_t), @sizeof(style_t), 1, &spare[0] as anyptr) == 1 { return true }
    return self.only_look(i, style, &before.elements[i])
}

fn ui_core_t.same_leaf(*self, ptr<style_t> style, f32 content_w, f32 content_h, ptr<ui_core_content_t> content):bool {
    var i = self.tree.nodes.len()
    if i >= self.before.nodes.len() { return false }
    var node = &self.before.nodes[i]
    if node.content_w != content_w || node.content_h != content_h { return false }
    if content.kind == UI_CORE_CONTENT_IMAGE && !self.same_image(content, &self.before.elements[i]) { return false }
    [u64; 2] spare = [0, 0]
    if rows_alike_asm(content as anyptr, &self.before.elements[i] as anyptr, @sizeof(ui_core_content_t), @offsetof(ui_core_content_t, text_ellipsis), 1, &spare[0] as anyptr) != 1 {
        return self.before.how[i] == SLOT_LEAF && node.parent == self.tree.current() && self.only_look(i, style, content)
    }
    return self.same_style(style, SLOT_LEAF)
}

// Whether image node `a` of this build shows the bitmap that `b` of the painted tree does.
fn ui_core_t.same_image(*self, ptr<ui_core_content_t> a, ptr<ui_core_content_t> b):bool {
    if b.kind != UI_CORE_CONTENT_IMAGE || b.payload as int >= self.before.images.len() { return false }
    var now = &self.images[a.payload as int].bitmap
    var then = &self.before.images[b.payload as int].bitmap
    return now.key == then.key && now.width == then.width && now.height == then.height
}

fn ui_core_t.same_text(*self, ptr<ui_core_text_t> t):bool {
    var before = &self.before
    var i = self.tree.nodes.len()
    if i >= before.nodes.len() || before.how[i] != SLOT_TEXT { return false }
    if before.nodes[i].parent != self.tree.current() { return false }
    var c = &before.elements[i]
    var s = &t.spec
    if i + SLOTS_AHEAD < before.nodes.len() { slot_ahead(&before.nodes[i + SLOTS_AHEAD] as anyptr, &before.elements[i + SLOTS_AHEAD] as anyptr) }
    if c.text.start != s.text.start || c.text.end != s.text.end || !label_font_eq(&c.font, &s.font) { return false }
    if c.wrap != s.wrap || c.shrink != s.shrink || c.align != s.align || c.heading != t.is_heading || c.is_selectable != t.is_selectable { return false }
    if c.has_line_clamp != s.has_line_clamp || c.line_clamp != s.line_clamp || c.has_line_height != s.has_line_height || c.line_height != s.line_height { return false }
    if c.width.kind != s.width.kind || c.width.value != s.width.value { return false }
    var start = s.text.start as int
    if !self.strings_stay && s.text.end > s.text.start && !bytes_same(self.strings.ref(), before.strings.ref(), start, s.text.end as int) { return false }
    if color_same_bits(&c.color, &s.color) { return true }
    var content = *c
    content.color = s.color
    return self.only_look(i, &before.nodes[i].style, &content)
}

fn color_same_bits(ptr<render.color_t> a, ptr<render.color_t> b):bool {
    var x = a as anyptr as int
    var y = b as anyptr as int
    var differ = *(x as anyptr as ptr<u64>) ^ *(y as anyptr as ptr<u64>)
    differ = differ | (*((x + 8) as anyptr as ptr<u64>) ^ *((y + 8) as anyptr as ptr<u64>))
    return differ == 0
}

// Something differs from the painted tree, or can not be compared: the nodes skipped so far are written as their
// widgets would have written them, and all are linked.
fn ui_core_t.write_out(*self):void {
    if !self.tree.skipping { return }
    self.tree.skipping = false
    var before = &self.before
    var n = self.tree.nodes.len()
    var i = 0
    for i < n {
        var how = self.tree.how[i]
        if how != SLOT_OTHER && how != SLOT_LATE {
            var node = &self.tree.nodes[i]
            var from = &before.nodes[i]
            var content = &self.elements[i]
            var built = @offsetof(node_t, shrink)
            libc.memmove(node as anyptr, from as anyptr, built as u64)
            libc.memset((node as anyptr as int + built) as anyptr, 0, (@sizeof(node_t) - built) as u64)
            built = @offsetof(ui_core_content_t, text_ellipsis)
            libc.memmove(content as anyptr, &before.elements[i] as anyptr, built as u64)
            libc.memset((content as anyptr as int + built) as anyptr, 0, (@sizeof(ui_core_content_t) - built) as u64)
            if how == SLOT_LEAF { node.content_h = from.content_h }
            if how == SLOT_TEXT {
                node.content_h = content.text_line_box.line
                node.shrink = content.wrap || content.shrink
            }
        }
        i += 1
    }
    i = 0
    for i < before.looks.len() {
        var look = &before.looks[i]
        self.tree.nodes[look.node as int].style = look.style
        libc.memmove(&self.elements[look.node as int] as anyptr, &look.content as anyptr, @offsetof(ui_core_content_t, text_ellipsis) as u64)
        i += 1
    }
    frame_vec_clear(&before.looks)
    before.looks_moved = 0
    // The selection comes after the layout (show_selection).
    var selected = before.selected as int - 1
    if selected >= 0 && selected < n && self.tree.how[selected] == SLOT_TEXT { self.elements[selected].selection = ui_core_range_t{} }
    self.tree.link_all()
    self.labels.touch_placed()
}
