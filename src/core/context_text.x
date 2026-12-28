mod core

import libc
import reflect.{vec_t}
import cpui.src.font.{font_t, text_direction_is_rtl}
import cpui.src.render

// Port of the selection half of crates/cpui/src/context/text.rs: Context::text_selection and
// Context::edit_command, Context::select_text (label selection, the long press, the edit menu's
// commands and copying), and the mapping between bytes and window points of a text node
// (text_point, text_offset, TextRows, Row), and the wrapping and links of paragraphs of runs. The
// rich paragraph's mapping is Laid, in core/rich.x. The wrapping of labels is ui_core_t.wrap_texts.
//
// The Context state this needs lives in ui_core_t here (elements, strings, lines), so
// select_text is a method of the Ui; text_selection and edit_command are in context_core_t, as
// Rust keeps them in Context.

// Context::edit_command: a command of the edit menu (an EDIT_COMMAND_* of core/ui_text_menu.x) for
// the text input or selectable text `target` to run.
pub type context_edit_command_t = struct {
    bool some
    u64 target
    int command
}

// Context::text_selection: the selectable text holding the selection, and its cursor.
pub type context_text_selection_t = struct {
    bool some
    u64 id
    cursor_t cursor
}

// The node of selectable text `id` of the last build, or -1.
fn context_core_t.selectable_node(*self, u64 id):int {
    var i = 0
    for i < self.selectables.len() {
        if self.selectables[i].id == id { return self.selectables[i].node as int }
        i += 1
    }
    return -1
}

// Context::select_text: updates label selection and handles copy (named apart from Ui::select_text,
// which both live on ui_core_t here).
pub fn ui_core_t.context_select_text(*self):void {
    var ctx = &self.ctx
    var hit = false
    var hit_id = 0 as u64
    var hit_node = 0 as u32
    if ctx.has_hot && ctx.input.has_pointer {
        var found = ctx.selectable_node(ctx.hot)
        if found >= 0 {
            hit = true
            hit_id = ctx.hot
            hit_node = found as u32
        }
    }
    var at_x = ctx.input.pointer_x
    var at_y = ctx.input.pointer_y
    // Keep the selection when pressing a handle or an edit menu.
    var text_menu = self.popup.has_text_menu && self.ui_context_menu_find(self.popup.text_menu.target) >= 0
    var on_menu = text_menu || (ctx.has_hot && ctx.touch.contains(ctx.hot))
    if ctx.input.pressed && !on_menu {
        if hit {
            var pos = self.text_offset(hit_node, at_x, at_y)
            var sh = vec_t{}
            var s = self.text_of_node(&sh, hit_node)
            var cursor = cursor_at(pos)
            if ctx.clicks == 2 {
                var word = edit_word_at(s, pos)
                cursor = cursor_span(word[0], word[1])
            } else if ctx.clicks >= 3 {
                cursor = cursor_all(s)
            } else {
                var same = ctx.text_selection.some && ctx.text_selection.id == hit_id
                if same { cursor = ctx.text_selection.cursor }
                cursor.move_to(pos, ctx.input.shift && same)
            }
            ctx.text_selection = context_text_selection_t{some: true, id: hit_id, cursor: cursor}
        } else {
            ctx.text_selection = context_text_selection_t{}
        }
    }
    // Long press selects the word.
    if hit && ctx.touch.has_long_press && ctx.touch.long_press == hit_id {
        var pos2 = self.text_offset(hit_node, at_x, at_y)
        var sh2 = vec_t{}
        var word2 = edit_word_at(self.text_of_node(&sh2, hit_node), pos2)
        ctx.text_selection = context_text_selection_t{some: true, id: hit_id, cursor: cursor_span(word2[0], word2[1])}
        ctx.touch.has_owner = true
        ctx.touch.owner = hit_id
    }
    // A right click outside the selection selects the word there on Apple platforms, as their
    // text does, for the edit menu it opens.
    if hit && ctx.has_secondary && ctx.secondary == hit_id && self.is_apple {
        var pos3 = self.text_offset(hit_node, at_x, at_y)
        var held = ctx.text_selection
        var range = held.cursor.selection()
        var selected = held.some && held.id == hit_id && held.cursor.has_selection() && pos3 >= range[0] && pos3 <= range[1]
        if !selected {
            var sh3 = vec_t{}
            var word3 = edit_word_at(self.text_of_node(&sh3, hit_node), pos3)
            ctx.text_selection = context_text_selection_t{some: true, id: hit_id, cursor: cursor_span(word3[0], word3[1])}
        }
    }
    if ctx.edit_command.some && ctx.edit_command.command == EDIT_COMMAND_SELECT_ALL {
        var all_node = ctx.selectable_node(ctx.edit_command.target)
        if all_node >= 0 {
            var sh4 = vec_t{}
            ctx.text_selection = context_text_selection_t{some: true, id: ctx.edit_command.target, cursor: cursor_all(self.text_of_node(&sh4, all_node as u32))}
            ctx.edit_command = context_edit_command_t{}
        }
    }
    if !ctx.text_selection.some { return }
    var id = ctx.text_selection.id
    var cursor2 = ctx.text_selection.cursor
    var found2 = ctx.selectable_node(id)
    if found2 < 0 || (ctx.layers[found2] as u16) < ctx.modal_floor() {
        ctx.text_selection = context_text_selection_t{}
        return
    }
    var node = found2 as u32
    if ctx.has_active && ctx.active == id && ctx.input.has_pointer && ctx.dragged() {
        cursor2.move_to(self.text_offset(node, ctx.input.pointer_x, ctx.input.pointer_y), true)
    }
    var th = vec_t{}
    var text = self.text_of_node(&th, node)
    cursor2 = cursor2.clamp(text)
    if ctx.touch.has_owner && ctx.touch.owner == id && ctx.touch.has_drag {
        cursor2 = touch_move_end(cursor2, ctx.touch.drag_end, self.text_offset(node, ctx.touch.drag_x, ctx.touch.drag_y))
    }
    if ctx.edit_command.some && ctx.edit_command.target == id && ctx.edit_command.command == EDIT_COMMAND_COPY {
        ctx.edit_command = context_edit_command_t{}
        if cursor2.has_selection() {
            var part = cursor2.selection()
            var text = self.text_of_node_part(node, part[0], part[1])
            ctx.copy_text(text)
            text.deinit()
            ctx.touch.has_owner = false
        }
    }
    if ui_menu_has_key(ctx.input.keys, KEY_ESCAPE) { cursor2 = cursor_at(cursor2.caret) }
    var sel = cursor2.selection()
    var selected2 = sel[0] < sel[1]
    if selected2 { ctx.claim_keys(input_keyset_of(KEY_ESCAPE) | input_keyset_of(KEY_COPY)) }
    if ui_menu_has_key(ctx.input.keys, KEY_COPY) && !ctx.focus.focus_set && selected2 {
        var text = self.text_of_node_part(node, sel[0], sel[1])
        ctx.copy_text(text)
        text.deinit()
    }
    if ctx.touch.has_owner && ctx.touch.owner == id && selected2 {
        var front = self.text_point(node, sel[0], false)
        var back = self.text_point(node, sel[1], true)
        // Context::theme_of(node): the handles take the theme the selected text was built under.
        ctx.touch.write(self.theme_of(node as int), false, front, back, false)
    }
    ctx.text_selection = context_text_selection_t{some: true, id: id, cursor: cursor2}
}

// The end of Context::select_text: the selected element holds the selection, for its paint. A tree taken over from the
// painted one (ui_tree_reuse.x) comes with the selection it was painted with.
fn ui_core_t.show_selection(*self):void {
    var held = self.ctx.text_selection
    var selected = 0 as u32
    var range = ui_core_range_t{}
    if held.some && held.cursor.has_selection() {
        var node = self.ctx.selectable_node(held.id)
        if node >= 0 && (self.elements[node].kind == UI_CORE_CONTENT_TEXT || self.elements[node].kind == UI_CORE_CONTENT_RICH) {
            var sel = held.cursor.selection()
            range = ui_core_range_t{start: sel[0] as u32, end: sel[1] as u32}
            selected = node as u32 + 1
        }
    }
    if selected == self.selected {
        if selected == 0 { return }
        var shown = self.elements[selected as int - 1].selection
        if shown.start == range.start && shown.end == range.end { return }
    }
    if self.tree_reused { self.keep_selection() }
    if self.selected != 0 { self.elements[self.selected as int - 1].selection = ui_core_range_t{} }
    if selected != 0 { self.elements[selected as int - 1].selection = range }
    self.selected = selected
}

// Context::text_of_node: the text of a text or rich node; "" for any other.
fn ui_core_t.text_of_node(*self, ptr<vec_t> header, u32 node):string {
    var el = &self.elements[node as int]
    if el.kind == UI_CORE_CONTENT_TEXT || el.kind == UI_CORE_CONTENT_RICH { return self.text_view(header, el.text) }
    return self.text_view(header, ui_core_range_t{})
}

// An owned copy of bytes `part` of the text of `node`.
fn ui_core_t.text_of_node_part(*self, u32 node, int from, int to):string {
    var start = self.elements[node as int].text.start
    return self.text_slice(ui_core_range_t{start: start + (from as u32), end: start + (to as u32)})
}

// Context::text_point: window x, line top and bottom of a byte position. At a line break, `end`
// picks the earlier line.
fn ui_core_t.text_point(*self, u32 node, int pos, bool end):touch_end_t {
    var t = self.tree.transform_of(node as int)
    var p = self.text_point_local(node, pos, end)
    return touch_end(t.x + p.x * t.scale, t.y + p.top * t.scale, t.y + p.bottom * t.scale)
}

// text_point before the node's transform: in its layout coordinates.
fn ui_core_t.text_point_local(*self, u32 node, int pos, bool end):touch_end_t {
    var el = &self.elements[node as int]
    if el.kind == UI_CORE_CONTENT_RICH {
        var laid = self.rich_laid(node)
        return laid.point(self, pos, end)
    }
    if el.kind != UI_CORE_CONTENT_TEXT { return touch_end(0.0 as f32, 0.0 as f32, 0.0 as f32) }
    var rows = self.text_rows(node)
    var n = rows.line_count()
    var at = rows.start + pos
    var index = n - 1
    var i = 0
    for i < n {
        var b = self.text_rows_line(&rows, i).end as int
        if (end && at <= b) || (!end && at < b) {
            index = i
            break
        }
        i += 1
    }
    var x = self.text_row(&rows, index).caret_x(self, at)
    var y = rows.top + (index as f32) * rows.advance
    return touch_end(x, y, y + rows.line_h)
}

// Context::text_offset: the nearest byte position to a window point.
fn ui_core_t.text_offset(*self, u32 node, f32 wx, f32 wy):int {
    var local = self.tree.transform_of(node as int).inverse_point(wx, wy)
    var x = local[0]
    var y = local[1]
    var el = &self.elements[node as int]
    if el.kind == UI_CORE_CONTENT_RICH {
        var laid = self.rich_laid(node)
        return laid.offset(self, x, y)
    }
    if el.kind != UI_CORE_CONTENT_TEXT { return 0 }
    var rows = self.text_rows(node)
    // Negative becomes 0: above the top is the first line.
    var last = rows.line_count() - 1
    var index = 0
    var f = libc.floorf((y - rows.top) / rows.advance)
    if f > (0.0 as f32) { index = f as int }
    if index > last { index = last }
    return self.text_row(&rows, index).offset(self, x) - rows.start
}

// TextRows: the laid-out lines of a text node, for mapping bytes and coordinates.
type context_text_rows_t = struct {
    // Start of the text in strings.
    int start
    // Range of the whole text: the only line when unwrapped.
    ui_core_range_t whole
    // The node's lines in ui.text_lines, none when unwrapped.
    int lines_start
    int lines_end
    font_t face
    int align
    bool ellipsis
    // Content top left and width, in window coordinates.
    f32 left
    f32 top
    f32 inner
    // Line height and gap.
    f32 line_h
    f32 advance
}

fn ui_core_t.text_rows(*self, u32 node):context_text_rows_t {
    var el = &self.elements[node as int]
    var n = &self.tree.nodes[node as int]
    return context_text_rows_t{
        start: el.text.start as int,
        whole: el.text,
        lines_start: el.text_lines_start as int,
        lines_end: el.text_lines_end as int,
        face: el.font,
        align: el.align,
        ellipsis: el.text_ellipsis,
        left: n.rect.x + n.style.padding.left,
        top: n.rect.y + n.style.padding.top,
        inner: n.rect.w - n.style.padding.left - n.style.padding.right,
        line_h: el.text_line_box.line,
        advance: el.text_line_box.advance,
    }
}

// TextRows::lines: the whole text is the one line of an unwrapped text.
fn context_text_rows_t.line_count(*self):int {
    if self.lines_end <= self.lines_start { return 1 }
    return self.lines_end - self.lines_start
}

fn ui_core_t.text_rows_line(*self, ptr<context_text_rows_t> rows, int i):ui_core_range_t {
    if rows.lines_end <= rows.lines_start { return rows.whole }
    return self.text_lines[rows.lines_start + i]
}

// A row of a text node, and the paragraph it is drawn in.
type context_text_row_t = struct {
    // The row's byte range in the strings.
    int a
    int b
    int dir
    // Window x of the row's left edge.
    f32 x
    font_t face
    // The range of the paragraph the row belongs to, in the strings.
    int start
    int end
    // Whether the paragraph is shaped as one line for its rows.
    bool shaped
}

// The shaped line a row is drawn with: its share of the paragraph's (Rust's Glyphs::line_row) when the paragraph orders it, else the row as a line of its own.
fn ui_core_t.text_row_layout(*self, ptr<context_text_row_t> row):render.text_pipeline_layout_t {
    var system = self.font_system()
    if row.shaped && system != null {
        var ph = vec_t{}
        var para = self.text_view(&ph, ui_core_range_t{start: row.start as u32, end: row.end as u32})
        var (ok, line) = render.text_system_layout_row(system, row.face, para, row.a - row.start, row.b - row.start, row.dir)
        if ok { return line }
    }
    var lh = vec_t{}
    var text = self.text_view(&lh, ui_core_range_t{start: row.a as u32, end: row.b as u32})
    return self.ui_text_input_shape(row.face, text, row.dir)
}

// TextRows::row: a row's range, direction and starting x.
fn ui_core_t.text_row(*self, ptr<context_text_rows_t> rows, int row):context_text_row_t {
    var range = self.text_rows_line(rows, row)
    var a = range.start as int
    var b = range.end as int
    var wh = vec_t{}
    var whole = self.text_view(&wh, rows.whole)
    var paragraphs = text_wrap_paragraphs_new(whole)
    var (ps, pe) = paragraphs.range(a - rows.start)
    var dir = paragraphs.dir(a - rows.start)
    var rtl = text_direction_is_rtl(dir)
    var start = rows.start + ps
    var end = rows.start + pe
    var shaped = a >= start && b <= end && pe - ps <= TEXT_WRAP_PARAGRAPH_LIMIT
    var out = context_text_row_t{a: a, b: b, dir: dir, x: rows.left, face: rows.face, start: start, end: end, shaped: shaped}
    var marker = 0.0 as f32
    if rows.ellipsis && row + 1 == rows.line_count() { marker = self.measure_ellipsis_width(rows.face) }
    // wrap::label_offsets: the text's left, after an ellipsis on the left of right-to-left text.
    var offset = 0.0 as f32
    if rows.align != ALIGN_START || rtl {
        var used = 0.0 as f32
        if shaped {
            var layout = self.text_row_layout(&out)
            if layout.status == 1 { used = layout.width }
        } else {
            var lh = vec_t{}
            var mr = self.measure_text(rows.face, self.text_view(&lh, ui_core_range_t{start: a as u32, end: b as u32}))
            if mr.status == 1 { used = mr.width }
        }
        var free = rows.inner - (used + marker)
        if free < (0.0 as f32) { free = 0.0 as f32 }
        offset = wrap_align_offset(rows.align, free, rtl)
        if rtl { offset += marker }
    }
    out.x = rows.left + offset
    return out
}

// Row::caret_x: the window x of byte `at`, cut to the row.
fn context_text_row_t.caret_x(*self, ptr<ui_core_t> ui, int at_in):f32 {
    var at = at_in
    if at < self.a { at = self.a }
    if at > self.b { at = self.b }
    var lh = vec_t{}
    var line = ui.text_view(&lh, ui_core_range_t{start: self.a as u32, end: self.b as u32})
    var layout = ui.text_row_layout(self)
    if layout.status != 1 { return self.x }
    return self.x + layout.line.caret_x(line, at - self.a)
}

// Row::offset: the byte nearest to window x, in the row's part of the strings.
fn context_text_row_t.offset(*self, ptr<ui_core_t> ui, f32 x):int {
    var lh = vec_t{}
    var line = ui.text_view(&lh, ui_core_range_t{start: self.a as u32, end: self.b as u32})
    var layout = ui.text_row_layout(self)
    if layout.status != 1 { return self.a }
    return self.a + layout.line.index_at(line, x - self.x)
}

// ---------------------------------------------------------------------------
// Paragraphs of runs (context/text.rs wrap_rich, link_hits, link_rects, drop_focus_from_cut_links,
// link_layout and link_piece)
// ---------------------------------------------------------------------------

// Context::wrap_rich: breaks the paragraph of runs at node `i` into lines, or truncates it, and
// lays out the pieces of each line.
fn ui_core_t.wrap_rich(*self, int i):void {
    var el = &self.elements[i]
    var range = el.text
    var face = el.font
    var wrap = el.wrap
    var has_clamp = el.has_line_clamp
    var clamp = el.line_clamp
    var metrics = el.text_line_box
    var align = el.align
    var runs = self.rich_of(el).runs
    var node = &self.tree.nodes[i]
    var width = node.rect.w - node.style.padding.left - node.style.padding.right
    var content_w = node.content_w
    var header = vec_t{}
    var s = self.text_view(&header, range)
    var widths = rich_run_widths_t{ui: self, first: runs.start as int, end: runs.end as int, base: range.start, font: face}
    var first_line = self.text_lines.len()
    // Room for the ellipsis that ends the last line, if it has one.
    var ellipsis = false
    var room = 0.0 as f32
    if !wrap && content_w <= width + 0.5 {
        self.text_lines.push(range)
    } else if !wrap {
        room = self.measure_ellipsis_width(face)
        var end = text_wrap_truncate(s, 0, s.len(), width + 0.5 - room, widths.measure())
        self.text_lines.push(ui_core_range_t{start: range.start, end: range.start + end as u32})
        ellipsis = true
    } else if has_clamp {
        room = self.measure_ellipsis_width(face)
        var lines = text_wrap_units_take()
        ellipsis = text_wrap_clamp_lines_into(&lines, s, width + 0.5, clamp as int, room, widths.measure())
        var k = 0
        for k < lines.len() {
            self.text_lines.push(ui_core_range_t{start: range.start + lines[k].start as u32, end: range.start + lines[k].end as u32})
            k += 1
        }
        text_wrap_units_give(lines)
    } else {
        var lines = text_wrap_units_take()
        text_wrap_break_lines_into(&lines, s, width + 0.5, widths.measure())
        var k2 = 0
        for k2 < lines.len() {
            self.text_lines.push(ui_core_range_t{start: range.start + lines[k2].start as u32, end: range.start + lines[k2].end as u32})
            k2 += 1
        }
        text_wrap_units_give(lines)
    }
    var first_piece = self.pieces.len()
    var paragraphs = text_wrap_paragraphs_new(s)
    var has_at = false
    var ellipsis_at = 0.0 as f32
    var row = first_line
    for row < self.text_lines.len() {
        var line = self.text_lines[row]
        var dir = paragraphs.dir((line.start - range.start) as int)
        var rtl = text_direction_is_rtl(dir)
        var from = self.pieces.len()
        var w = self.rich_lay_out(runs.start as int, runs.end as int, face, line.start, line.end, dir, (row - first_line) as u32)
        var has_end = false
        var end_x = 0.0 as f32
        if ellipsis && row + 1 == self.text_lines.len() {
            // The ellipsis ends the text: on the left of a right-to-left line.
            if rtl {
                var k3 = from
                for k3 < self.pieces.len() {
                    self.pieces[k3].x += room
                    k3 += 1
                }
            } else {
                end_x = w
            }
            has_end = true
            w += room
        }
        var free = width - w
        if free < 0.0 { free = 0.0 }
        var shift = wrap_align_offset(align, free, rtl)
        var k4 = from
        for k4 < self.pieces.len() {
            self.pieces[k4].x += shift
            k4 += 1
        }
        if has_end {
            has_at = true
            ellipsis_at = end_x + shift
        }
        row += 1
    }
    var count = self.text_lines.len() - first_line
    if wrap { self.tree.nodes[i].content_h = metrics.height(count) }
    var done = &self.elements[i]
    done.text_lines_start = first_line as u32
    done.text_lines_end = self.text_lines.len() as u32
    var rich = self.rich_of(done)
    rich.pieces = ui_core_range_t{start: first_piece as u32, end: self.pieces.len() as u32}
    rich.has_ellipsis = has_at
    rich.ellipsis = ellipsis_at
}

// Context::link_piece: the link or tag that piece `k` of the paragraph at `node` belongs to, and
// its rect with its padding; none for a piece of another run.
pub type context_link_piece_t = struct {
    bool found
    u64 id
    render.rect_t rect
}

fn ui_core_t.link_piece(*self, u32 node, int k):context_link_piece_t {
    var el = &self.elements[node as int]
    var rich = self.rich_of(el)
    var piece = self.pieces[k]
    var found = -1
    var li = rich.links.start as int
    for li < rich.links.end as int {
        if self.links[li].run == piece.run {
            found = li
            break
        }
        li += 1
    }
    if found < 0 { return context_link_piece_t{} }
    // Context::link_layout: the content left and the top of the first line.
    var n = &self.tree.nodes[node as int]
    var inner = n.content_in(n.rect)
    var m = el.text_line_box
    var top = rich_first_top(inner, (el.text_lines_end - el.text_lines_start) as int, m.line)
    var span = piece.span()
    var y = top + (piece.row as f32) * m.advance + m.glyph_top()
    return context_link_piece_t{found: true, id: self.links[found].id, rect: render.rect_new(inner.x + span[0], y, span[1] - span[0], m.glyphs)}
}

// Whether `node` is a paragraph of runs with links or tags (Context::link_layout is some).
fn ui_core_t.has_links(*self, u32 node):bool {
    var el = &self.elements[node as int]
    if el.kind != UI_CORE_CONTENT_RICH { return false }
    var rich = self.rich_of(el)
    return rich.links.start < rich.links.end
}

// Context::link_hits: records where the links and tags of the paragraph at `node` can be pointed
// at, when `id`, the widget at `at`, is the first of them. Returns how many widgets they are, all
// in a row; 0 when `id` is none of them.
fn ui_core_t.link_hits(*self, int at, u64 id, u32 node):int {
    if !self.has_links(node) { return 0 }
    var rich = self.rich_of(&self.elements[node as int])
    var named = false
    var li = rich.links.start as int
    for li < rich.links.end as int {
        if self.links[li].id == id {
            named = true
            break
        }
        li += 1
    }
    if !named { return 0 }
    var clip = self.layout_clips[node as int]
    var layer = self.ctx.layers[node as int] as u16
    var t = layout_transform_identity()
    if self.tree.transforms.len() == self.tree.nodes.len() { t = self.tree.transforms[node as int] }
    var k = rich.pieces.start as int
    for k < rich.pieces.end as int {
        var lp = self.link_piece(node, k)
        if lp.found { self.ctx.add_hit(lp.id, clip.intersect(t.rect(lp.rect)), layer) }
        k += 1
    }
    // The paragraph's links are its last widgets.
    var rest = 0
    var j = at + 1
    for j < self.widgets.len() && self.widgets[j].node == node {
        rest += 1
        j += 1
    }
    return 1 + rest
}

// Context::link_rects: records the visible and full rects of every link and tag shown,
// interactive or not. One with no piece, such as one cut off by an ellipsis, gets none.
fn ui_core_t.link_rects(*self):void {
    var node = 0
    for node < self.elements.len() {
        if !self.has_links(node as u32) {
            node += 1
            continue
        }
        var clip = self.layout_clips[node]
        var t = layout_transform_identity()
        if self.tree.transforms.len() == self.tree.nodes.len() { t = self.tree.transforms[node] }
        var pieces = self.rich_of(&self.elements[node]).pieces
        var k = pieces.start as int
        for k < pieces.end as int {
            var lp = self.link_piece(node as u32, k)
            if lp.found {
                var full = t.rect(lp.rect)
                var seen = clip.intersect(full)
                var shown = seen.w > 0.0 && seen.h > 0.0
                var at = self.ctx.rect_at(lp.id)
                if at < 0 {
                    var visible = render.rect_new(0.0, 0.0, 0.0, 0.0)
                    if shown { visible = seen }
                    self.ctx.set_widget_rect(lp.id, visible, full)
                } else {
                    var both = &self.ctx.rects[at]
                    both.full = context_rect_union(both.full, full)
                    if shown {
                        if both.visible.w <= 0.0 || both.visible.h <= 0.0 {
                            both.visible = seen
                        } else {
                            both.visible = context_rect_union(both.visible, seen)
                        }
                    }
                }
            }
            k += 1
        }
        node += 1
    }
}

// Context::drop_focus_from_cut_links: drops focus from a link or tag that has no piece left, such
// as one an ellipsis now cuts off: nothing shows it, so nothing should act on it.
fn ui_core_t.drop_focus_from_cut_links(*self):void {
    if !self.ctx.focus.focus_set { return }
    var focus = self.ctx.focus.focus
    var on_link = false
    var i = 0
    for i < self.focusables.len() {
        if self.focusables[i].id == focus {
            on_link = self.elements[self.focusables[i].node as int].kind == UI_CORE_CONTENT_RICH
            break
        }
        i += 1
    }
    if on_link && !self.ctx.has_rect(focus) { self.ctx.focus.focus_set = false }
}
