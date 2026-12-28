mod core

import libc
import allocator as ac
import reflect.{vec_t}
import cpui.src.render

// Port of crates/cpui/src/ui/tree.rs: single- and multiple-selection trees with WAI-ARIA tree view
// keyboard behavior.
//
//   ui.tree_view(&selected).children(fn(ptr<tree_ui_t> tree) {
//       tree.item(1, 'src').icon(icon_named(icons.ICON_FOLDER)).default_open(true).children(fn(ptr<tree_ui_t> tree) {
//           tree.item(2, 'main.rs').show()
//       })
//       tree.item(3, 'README.md').show()
//   })
//
// Ui::tree is ui.tree_view here: ui_core_t's `tree` is its layout tree, and nax calls a field of a
// struct before a method of the same name. Items are told apart by u64 values, where Rust takes any
// T: Hash + Ord: `selected` (Option<T>) is a tree_option_t, and the BTreeSet<T> of `selection` and
// `expanded` a tree_set_t, its values kept in order. A label written with write_* goes to
// item_written, as format_args! goes to item.

// Width of the column the arrow is in, in logical pixels; leaves keep it so labels align.
pub const TREE_ARROW = 14.0
// How far each level is indented.
pub const TREE_INDENT = 16.0
// Space between the row's fill and its content, on each side.
pub const TREE_PAD = 6.0

// A row recorded in one pass for keyboard handling in the next (TreeLine).
pub type tree_line_t = struct {
    u64 tree
    u64 item
    // Unset (has_parent false) at the top level.
    u64 parent
    bool has_parent
    bool branch
    bool open
    bool selected
}

// NAVIGATION_KEYS, and MULTI_NAVIGATION_KEYS with SelectAll.
fn tree_navigation_keys(bool multi):u64 {
    var keys = input_keyset_of(KEY_UP) | input_keyset_of(KEY_DOWN) | input_keyset_of(KEY_LEFT) | input_keyset_of(KEY_RIGHT) | input_keyset_of(KEY_HOME) | input_keyset_of(KEY_END)
    if multi { keys = keys | input_keyset_of(KEY_SELECT_ALL) }
    return keys
}

// Option<T> of the value a tree's selection is bound to.
pub type tree_option_t = struct {
    bool has
    u64 value
}

pub fn tree_some(u64 value):tree_option_t {
    return tree_option_t{has: true, value: value}
}

// The set a multiple selection, or the expanded branches, go into: BTreeSet<T> through the Selected
// trait, its values in ascending order.
pub type tree_set_t = struct {
    vec<u64> items
}

pub fn tree_set_new():tree_set_t {
    return tree_set_t{items: vec<u64>.alloc(&ac.heap, 0 as u64, 0)}
}

pub fn tree_set_t.deinit(*self):void {
    self.items.deinit()
}

// Where `value` is, or would go.
fn tree_set_t.lower(*self, u64 value):int {
    var lo = 0
    var hi = self.items.len()
    for lo < hi {
        var mid = (lo + hi) >> 1
        if self.items[mid] < value {
            lo = mid + 1
        } else {
            hi = mid
        }
    }
    return lo
}

pub fn tree_set_t.contains(*self, u64 value):bool {
    var at = self.lower(value)
    return at < self.items.len() && self.items[at] == value
}

// Adds `value` if missing; returns whether it was.
pub fn tree_set_t.insert(*self, u64 value):bool {
    var at = self.lower(value)
    var n = self.items.len()
    if at < n && self.items[at] == value { return false }
    self.items.push(value)
    if at < n {
        libc.memmove(&self.items[at + 1] as anyptr, &self.items[at] as anyptr, ((n - at) * 8) as u64)
        self.items[at] = value
    }
    return true
}

pub fn tree_set_t.remove(*self, u64 value):bool {
    var at = self.lower(value)
    var n = self.items.len()
    if at >= n || self.items[at] != value { return false }
    if at + 1 < n {
        libc.memmove(&self.items[at] as anyptr, &self.items[at + 1] as anyptr, ((n - at - 1) * 8) as u64)
    }
    frame_vec_truncate(&self.items, n - 1)
    return true
}

pub fn tree_set_t.clear(*self):void {
    frame_vec_clear(&self.items)
}

pub fn tree_set_t.len(*self):int {
    return self.items.len()
}

// Multi-selection action planned for this pass before items are declared (TreeOp).
pub const TREE_OP_NONE = 0
// Replace selection with only `target`.
pub const TREE_OP_ONLY = 1
// Toggle `target` in the selection.
pub const TREE_OP_TOGGLE = 2
// Replace selection with the rows from one end to the other, with `lead` recorded in `selected`.
pub const TREE_OP_RANGE = 3
// Select every visible (non-closing) item in the tree.
pub const TREE_OP_ALL = 4

pub type tree_op_t = struct {
    int kind
    u64 target
    u64 end_a
    u64 end_b
    u64 lead
}

// Result of keyboard navigation on a focused tree (TreeNav); -1 for an index that is None.
pub type tree_nav_t = struct {
    bool has_focus
    u64 focus
    int start
    int target
    bool range_move
    bool select_all
}

// Over `count` tree lines from `lines`: the first that is of `tree` and whose item is `item`, or
// `count`.
asm tree_lines_find(anyptr lines, int count, u64 tree, u64 item):int {
    i64 i = 0
next_line:
    BGE i, count, done
    u64 t = LD [lines + @offsetof(tree_line_t, tree)]
    BNE t, tree, step
    u64 it = LD [lines + @offsetof(tree_line_t, item)]
    BEQ it, item, done
step:
    lines = ADD lines, @sizeof(tree_line_t)
    i = ADD i, 1
    JMP next_line
done:
    RET i
}

// One pass over `count` tree lines from `lines` for what Tree::children asks of last pass's rows:
// twice the position of the first line of `tree` whose item is `focus` when `seek` is 1 (`count`
// for none), plus 1 if a line of `tree` is selected. It stops once both are known, as `position`
// and `any` do.
asm tree_lines_scan(anyptr lines, int count, u64 tree, u64 focus, int seek):int {
    i64 i = 0
    i64 zero = 0
    i64 start = MOV count
    i64 sel = 0
next_line:
    BGE i, count, done
    u64 t = LD [lines + @offsetof(tree_line_t, tree)]
    BNE t, tree, step
    BNE sel, 0, look_focus
    u8 on = LD [lines + @offsetof(tree_line_t, selected)]
    sel = UEXT on
look_focus:
    BEQ seek, 0, settled
    u64 it = LD [lines + @offsetof(tree_line_t, item)]
    BNE it, focus, settled
    start = MOV i
    seek = MOV zero
settled:
    BNE seek, 0, step
    BNE sel, 0, done
step:
    lines = ADD lines, @sizeof(tree_line_t)
    i = ADD i, 1
    JMP next_line
done:
    i64 packed = SHL start, 1
    packed = ADD packed, sel
    RET packed
}

// The position of the line of `tree` whose item is `item` in last pass's rows, or -1.
fn ui_core_t.tree_line_pos(*self, u64 tree, u64 item):int {
    var n = self.ctx.last_tree_lines.len()
    if n == 0 { return -1 }
    var at = tree_lines_find(&self.ctx.last_tree_lines[0] as anyptr, n, tree, item)
    if at >= n { return -1 }
    return at
}

// ---------------------------------------------------------------------------
// Tree
// ---------------------------------------------------------------------------

// A tree being declared, created by Ui::tree (ui.tree_view). A tree is declared by `children`.
pub type ui_tree_t = struct {
    ptr<ui_core_t> ui
    ptr<tree_option_t> selected
    // Tree::selection and Tree::expanded; null for None.
    ptr<tree_set_t> selection_items
    ptr<tree_set_t> expanded_items
}

// Ui::tree: a hierarchical list of expandable items, with the selection bound to `selected`.
//
// Tree::children declares top-level TreeUi::items. Values identify items, preserving expansion
// across insertion, removal and reordering. Every item is declared, but only the rows near the
// visible part of the tree are built and drawn.
//
// A click selects; the arrow or a double click toggles. The tree is one Tab stop. Focused, Up and
// Down select, Right expands or enters the first child, Left collapses or goes to the parent, Home
// and End go to the ends, and Enter activates. Chain Tree::selection to allow selecting several
// items with Command/Control-click, Shift-click, Shift + arrows and Command/Control + A.
pub fn ui_core_t.tree_view(*self, ptr<tree_option_t> selected):ui_tree_t {
    return ui_tree_t{ui: self, selected: selected}
}

// Tree::selection: allows selecting several items, bound to `items`.
//
// Click selects one item, Command-click (Control outside macOS) toggles it and Shift-click selects
// the visible items from the last non-Shift anchor. Focused Up, Down, Home and End move, or with
// Shift extend, the selection; Command + A selects all visible items. `selected` holds the last
// chosen item. A secondary click inside the selection keeps it for a context menu, and one outside
// selects only that item.
pub fn ui_tree_t.selection(self, ptr<tree_set_t> items):ui_tree_t {
    var t = self
    t.selection_items = items
    return t
}

// Tree::expanded: keeps which branches are expanded in `items`, by their values: the user's clicks
// and arrows change it, and so can the app, as to show a file in a tree of folders or to collapse
// them all. TreeItem::default_open is then without effect.
pub fn ui_tree_t.expanded(self, ptr<tree_set_t> items):ui_tree_t {
    var t = self
    t.expanded_items = items
    return t
}

// Tree::children: places the tree; `f` declares its top-level items.
pub fn ui_tree_t.children(self, fn(ptr<tree_ui_t>):void f):void {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_CONTAINER)
    var multi = self.selection_items != null
    // Last pass's rows, in one pass: where the focus is among the tree's (tree_navigation's start)
    // and whether one of them was selected.
    var focus_set = ui.ctx.focus.focus_set
    var seek = 0
    if focus_set { seek = 1 }
    var n = ui.ctx.last_tree_lines.len()
    var start = -1
    var has_selected = false
    if n > 0 {
        var packed = tree_lines_scan(&ui.ctx.last_tree_lines[0] as anyptr, n, id, ui.ctx.focus.focus, seek)
        has_selected = (packed & 1) != 0
        if (packed >> 1) < n { start = packed >> 1 }
    }
    var nav = ui.tree_navigation(id, multi, start)
    // The keyboard is in the tree: focus is on one of its rows. It is where it was, or navigation
    // moved it to another row of the tree, so exactly when tree_navigation started from a row.
    var focused = start >= 0
    var op = tree_op_t{}
    if multi {
        op = ui.plan_tree_selection(id, &nav, ui.ctx.focus.focus_set, ui.ctx.focus.focus)
    }
    var node = ui.open_plain(style_column().w_fill())
    ui.describe(id, node, ACCESS_ROLE_TREE)
    var window = ui.cull_window(id)
    ui.nested_enter(id)
    var tree = tree_ui_t{
        ui: ui,
        selected: self.selected,
        selection: self.selection_items,
        expanded: self.expanded_items,
        op: op,
        tree: id,
        has_focus: nav.has_focus,
        focus: nav.focus,
        has_selected: has_selected,
        focused: focused,
        first: true,
        window_top: window[0],
        window_bottom: window[1],
    }
    // A selection that changes goes through all items.
    if op.kind == TREE_OP_NONE { tree.has_known = tree.known.take(ui) }
    f(&tree)
    tree.flush()
    tree.keep_only_chosen()
    if tree.has_kept { tree.kept.deinit() }
    ui.nested_leave()
    ui.tree.close()
    ui.ctx.culled.push(context_culled_t{id: id, node: node, top: window[0], bottom: window[1]})
}

// Ui::tree_navigation: handles navigation keys using last pass's rows; `start` is the row focus is
// on, -1 if none of the tree's.
fn ui_core_t.tree_navigation(*self, u64 tree, bool multi, int start):tree_nav_t {
    var empty = tree_nav_t{start: -1, target: -1}
    if start < 0 { return empty }
    self.ctx.claim_keys(tree_navigation_keys(multi))
    var lines = self.ctx.last_tree_lines
    var n = lines.len()
    var at = start
    var has_focus = false
    var focus = 0 as u64
    var moved = -1
    var range_move = false
    var select_all = false
    var has_toggle = false
    var toggle_item = 0 as u64
    var toggle_open = false
    var keys = self.ctx.input.widget_keys()
    var k = 0
    for k < keys.len() {
        var key = keys[k]
        k += 1
        if multi && key == KEY_SELECT_ALL {
            select_all = true
            continue
        }
        var line = lines[at]
        var target = -1
        var is_range = false
        if key == KEY_DOWN {
            target = tree_next_line(lines, tree, at)
            is_range = true
        } else if key == KEY_UP {
            target = tree_prev_line(lines, tree, at)
            is_range = true
        } else if key == KEY_HOME {
            target = tree_next_line(lines, tree, -1)
            is_range = true
        } else if key == KEY_END {
            target = tree_prev_line(lines, tree, n)
            is_range = true
        } else if key == KEY_RIGHT && line.branch && !line.open {
            has_toggle = true
            toggle_item = line.item
            toggle_open = true
        } else if key == KEY_RIGHT && line.branch {
            // An open branch without children keeps the focus.
            var next = tree_next_line(lines, tree, at)
            if next >= 0 && lines[next].has_parent && lines[next].parent == line.item { target = next }
        } else if key == KEY_LEFT && line.branch && line.open {
            has_toggle = true
            toggle_item = line.item
            toggle_open = false
        } else if key == KEY_LEFT {
            if line.has_parent {
                var i = at - 1
                for i >= 0 {
                    if lines[i].tree == tree && lines[i].item == line.parent {
                        target = i
                        break
                    }
                    i -= 1
                }
            }
        }
        if target >= 0 {
            at = target
            has_focus = true
            focus = lines[target].item
            moved = target
            range_move = is_range
            select_all = false
        }
    }
    if has_focus {
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = focus
        self.ctx.focus.focus_visible = true
        self.ctx.focus.reveal_focus = true
    }
    if has_toggle {
        self.ctx.set_toggle(toggle_item, toggle_open, self.frame)
    }
    return tree_nav_t{has_focus: has_focus, focus: focus, start: start, target: moved, range_move: range_move, select_all: select_all}
}

// The next line of `tree` after `at`, or -1.
fn tree_next_line(vec<tree_line_t> lines, u64 tree, int at):int {
    var i = at + 1
    var n = lines.len()
    for i < n {
        if lines[i].tree == tree { return i }
        i += 1
    }
    return -1
}

// The line of `tree` before `at`, or -1.
fn tree_prev_line(vec<tree_line_t> lines, u64 tree, int at):int {
    var i = at - 1
    for i >= 0 {
        if lines[i].tree == tree { return i }
        i -= 1
    }
    return -1
}

// A click or Space on `item`: toggles it with Command, selects up to it from the anchor with Shift,
// else selects only it.
fn tree_choose(u64 item, bool shift, bool command, ptr<ui_core_opt_id_t> anchor):tree_op_t {
    if shift && !command {
        var from = item
        if anchor.has { from = anchor.id }
        return tree_op_t{kind: TREE_OP_RANGE, end_a: from, end_b: item, lead: item}
    }
    *anchor = ui_core_opt_id_t{has: true, id: item}
    if command { return tree_op_t{kind: TREE_OP_TOGGLE, target: item} }
    return tree_op_t{kind: TREE_OP_ONLY, target: item}
}

// Ui::plan_tree_selection: plans this pass's multi-selection change and updates the range anchor,
// kept in Ui::local((tree, "anchor")).
fn ui_core_t.plan_tree_selection(*self, u64 tree, ptr<tree_nav_t> nav, bool has_focus_now, u64 focus_now):tree_op_t {
    if self.disabled { return tree_op_t{} }
    var kept = self.local_mut_pair(tree, 'anchor', ui_core_opt_id_t{})
    var anchor = *kept
    if anchor.has && self.tree_line_pos(tree, anchor.id) < 0 {
        anchor = ui_core_opt_id_t{}
    }
    var command = self.ctx.input.command
    var shift = self.ctx.input.shift
    var op = tree_op_t{}
    var clicked = self.interaction.clicked
    var secondary = self.interaction.secondary
    var secondary_at = -1
    if secondary.has { secondary_at = self.tree_line_pos(tree, secondary.id) }
    if clicked.has && self.tree_line_pos(tree, clicked.id) >= 0 {
        op = tree_choose(clicked.id, shift, command, &anchor)
    } else if secondary_at >= 0 {
        // A secondary click inside the selection keeps it for a context menu.
        if !self.ctx.last_tree_lines[secondary_at].selected {
            anchor = ui_core_opt_id_t{has: true, id: secondary.id}
            op = tree_op_t{kind: TREE_OP_ONLY, target: secondary.id}
        }
    } else if nav.select_all {
        op = tree_op_t{kind: TREE_OP_ALL}
    } else if nav.target >= 0 {
        var lead = self.ctx.last_tree_lines[nav.target].item
        if shift && nav.range_move {
            var from = anchor
            if !from.has && nav.start >= 0 {
                from = ui_core_opt_id_t{has: true, id: self.ctx.last_tree_lines[nav.start].item}
            }
            anchor = from
            var end = lead
            if from.has { end = from.id }
            op = tree_op_t{kind: TREE_OP_RANGE, end_a: end, end_b: lead, lead: lead}
        } else {
            anchor = ui_core_opt_id_t{has: true, id: lead}
            op = tree_op_t{kind: TREE_OP_ONLY, target: lead}
        }
    } else if tree_keys_have(self.ctx.input.widget_keys(), KEY_SPACE) && has_focus_now && self.tree_line_pos(tree, focus_now) >= 0 {
        op = tree_choose(focus_now, shift, command, &anchor)
    }
    *kept = anchor
    return op
}

fn tree_keys_have(vec<int> keys, int key):bool {
    var i = 0
    var n = keys.len()
    for i < n {
        if keys[i] == key { return true }
        i += 1
    }
    return false
}

// ---------------------------------------------------------------------------
// TreeUi
// ---------------------------------------------------------------------------

// With 1024 bits a fifth of 10,000 rows far from view got past the filter.
const TREE_KNOWN_BITS = 8192

// The ids something is known of in this pass, as a Bloom filter of one hash: one that is not among them answers as a
// widget nobody touched and nothing was laid out for. Rust looks each item up in every table.
type tree_known_t = struct {
    [u64; TREE_KNOWN_BITS / 64] bits
    // The focus and the requests for it as of then: they may change while items are declared.
    bool focus_set
    u64 focus
    int requests
}

fn tree_known_bit(u64 id):int { return ((id * 0x9e3779b97f4a7c15) >> 51) as int }

fn tree_known_t.add(*self, u64 id) {
    var bit = tree_known_bit(id)
    self.bits[bit >> 6] = self.bits[bit >> 6] | ((1 as u64) << ((bit & 63) as u64))
}

fn tree_known_t.add_some(*self, ui_core_opt_id_t id) {
    if id.has { self.add(id.id) }
}

// More entries than this, and the filter would let too many through to be worth it.
const TREE_KNOWN_MOST = 512

// Takes in all that place() and what it calls look an item's id up in. False when that is too much.
fn tree_known_t.take(*self, ptr<ui_core_t> ui):bool {
    var ctx = &ui.ctx
    if ctx.rects.len() + ui.anims.len() + ui.focus_held.len() > TREE_KNOWN_MOST { return false }
    var it = &ui.interaction
    self.add_some(it.hovered)
    self.add_some(it.hovered_decoration)
    self.add_some(it.active)
    self.add_some(it.touched)
    self.add_some(it.clicked)
    self.add_some(it.press_started)
    self.add_some(it.released)
    self.add_some(it.secondary)
    self.add_some(it.middle_clicked)
    if ctx.has_hot { self.add(ctx.hot) }
    if ctx.focus.focus_set { self.add(ctx.focus.focus) }
    var i = 0
    for i < ctx.focus.focus_requests.len() {
        self.add(ctx.focus.focus_requests[i].id)
        i += 1
    }
    i = 0
    for i < ui.focus_held.len() {
        self.add(ui.focus_held[i])
        i += 1
    }
    i = 0
    for i < ctx.rects.len() {
        self.add(ctx.rects[i].id)
        i += 1
    }
    i = 0
    for i < ui.anims.len() {
        self.add(ui.anims[i].id)
        i += 1
    }
    self.focus_set = ctx.focus.focus_set
    self.focus = ctx.focus.focus
    self.requests = ctx.focus.focus_requests.len()
    return true
}

// Whether nothing is known of `id`.
fn tree_known_t.misses(*self, ptr<ui_core_t> ui, u64 id):bool {
    var focus = &ui.ctx.focus
    if focus.focus_set != self.focus_set || focus.focus != self.focus || focus.focus_requests.len() != self.requests { return false }
    var bit = tree_known_bit(id)
    return ((self.bits[bit >> 6] >> ((bit & 63) as u64)) & 1) == 0
}

// Declares items, passed to Tree::children and TreeItem::children. `ui` is TreeUi::ui, for item
// popups such as context menus: do not declare other widgets between items with it.
pub type tree_ui_t = struct {
    ptr<ui_core_t> ui
    ptr<tree_option_t> selected
    // null for None.
    ptr<tree_set_t> selection
    ptr<tree_set_t> expanded
    tree_op_t op
    // The rows declared so far reached one end of a range and not the other.
    bool between
    u64 tree
    bool has_parent
    u64 parent
    int depth
    // The item reached by keyboard, selected when declared.
    bool has_focus
    u64 focus
    // An item was selected last pass.
    bool has_selected
    // Focus is on one of the tree's items.
    bool focused
    // Whether this pass already gave one item the tree's Tab stop.
    bool tab_stop_placed
    // A row this pass is selected: rows far from view after it need no look at the selection.
    bool found_selected
    // Rows a click or range selects this pass, and their items but the one chosen last.
    int chosen
    vec<u64> kept
    bool has_kept
    // The next item is the tree's first.
    bool first
    // The items are inside a branch that is closing: shown, but out of keyboard reach.
    bool closing
    // Top of the next row in the tree's height.
    f32 y
    // Rows outside this range of the tree's height are not built but leave their space.
    f32 window_top
    f32 window_bottom
    // Height of the rows not built since the last one built.
    f32 skipped
    // The icon of the item being declared (TreeItem::icon): one item is declared at a time.
    icon_source_t icon
    // ui.parent.with("tree-item") for the parent ids are made under, to which an item's value is
    // added: the part of `ui.parent.with(("tree-item", &value))` that is the same for every item.
    u64 item_parent
    u64 item_base
    // With `has_known`, items far from view are only counted when their id is not in it.
    tree_known_t known
    bool has_known
}

// TreeUi::keep_only_chosen: after a click or a range replaced the selection, drops what no row of
// this pass held, such as items in closed branches.
fn tree_ui_t.keep_only_chosen(*self):void {
    if self.selection == null { return }
    var sel = self.selection
    var kind = self.op.kind
    if !(kind == TREE_OP_ONLY || kind == TREE_OP_RANGE) || sel.len() == self.chosen { return }
    var kept = 0
    if self.has_kept { kept = self.kept.len() }
    var last = self.chosen > kept
    sel.clear()
    var i = 0
    for i < kept {
        sel.insert(self.kept[i])
        i += 1
    }
    if self.has_kept { frame_vec_clear(&self.kept) }
    if last && self.selected.has { sel.insert(self.selected.value) }
}

// TreeUi::flush: places the space of the rows not built.
fn tree_ui_t.flush(*self):void {
    var h = self.skipped
    self.skipped = 0.0
    if h > 0.0 {
        self.ui.leaf_plain(style_default().w_fill().h_px(h))
    }
}

// TreeUi::item: an item with `value`, unique within the tree, shown as `label`. It is selected
// when `selected` holds its value.
pub fn tree_ui_t.item(*self, u64 value, string label):tree_item_t {
    return tree_item_t{tree: self, value: value, label: self.ui.push_text(label), wrote: true}
}

// TreeUi::item with a label in the frame's strings, as `ui.text_from` takes one.
pub fn tree_ui_t.item_from(*self, u64 value, ui_core_range_t label):tree_item_t {
    return tree_item_t{tree: self, value: value, label: label}
}

// TreeUi::item with the label write_* put in the frame's strings since `start` (text_mark), as
// `tree.item(value, format_args!(...))` writes it there.
pub fn tree_ui_t.item_written(*self, u64 value, u32 start):tree_item_t {
    return tree_item_t{tree: self, value: value, label: ui_core_range_t{start: start, end: self.ui.text_mark()}, wrote: true}
}

// ---------------------------------------------------------------------------
// TreeItem
// ---------------------------------------------------------------------------

// A tree item being declared, created by TreeUi::item. Place it with `show`, or `children` if it
// has any. Its icon waits in the TreeUi.
pub type tree_item_t = struct {
    ptr<tree_ui_t> tree
    u64 value
    ui_core_range_t label
    bool has_icon
    bool default_open_value
    // The label was written for this item alone.
    bool wrote
}

// TreeItem::icon: an icon before the label.
pub fn tree_item_t.icon(self, icon_source_t icon):tree_item_t {
    var item = self
    item.has_icon = true
    item.tree.icon = icon
    return item
}

// TreeItem::default_open: starts expanded when first shown.
pub fn tree_item_t.default_open(self, bool open):tree_item_t {
    var item = self
    item.default_open_value = open
    return item
}

// TreeItem::show: places an item without children. `changed` reports selection, `submitted` double
// click or Enter, `secondary_clicked` a context menu.
pub fn tree_item_t.show(self):ui_core_response_t {
    var placed = tree_placed_t{}
    return self.tree.place(&self, false, &placed)
}

// TreeItem::children: places an item whose children `f` declares while expanded. Responds as show.
pub fn tree_item_t.children(self, fn(ptr<tree_ui_t>):void f):ui_core_response_t {
    var placed = tree_placed_t{}
    var tree = self.tree
    var response = tree.place(&self, true, &placed)
    // The children are declared while open, and until they have closed. On the way they are
    // clipped to last frame's height times the progress, so the rows below slide.
    if placed.open || placed.turn > 0.0 {
        tree.place_children(placed, f)
    }
    return response
}

// What TreeItem::place hands on to the children of a branch.
type tree_placed_t = struct {
    u64 id
    bool open
    f32 turn
}

// Counts an item without children that is far from view and of which nothing is known, as place() does with one, and
// is done with it. False when place() has to look at it.
fn tree_ui_t.counts(*self, ptr<tree_item_t> item, u64 id):bool {
    var tree = self
    var ui = tree.ui
    var row_height = ui.theme.row_height
    if tree.y + row_height > tree.window_top && tree.y < tree.window_bottom { return false }
    if tree.selection != null {
        // Up to the first selected row, for the Tab stop.
        if !tree.found_selected { return false }
    } else if tree.selected.has && tree.selected.value == item.value { return false }
    if (tree.has_focus && tree.focus == id) || !tree.known.misses(ui, id) { return false }
    tree.y += row_height
    tree.skipped += row_height
    tree.drop_label(item)
    if !tree.closing {
        tree.add_line(id, false, false, false)
    }
    return true
}

// Written where it stays: a line made elsewhere is read back in whole words right after its flags were stored one by
// one, which the processor waits for.
fn tree_ui_t.add_line(*self, u64 id, bool branch, bool open, bool selected) {
    var line = frame_vec_append_raw(&self.ui.ctx.tree_lines)
    line.tree = self.tree
    line.item = id
    line.parent = self.parent
    line.has_parent = self.has_parent
    line.branch = branch
    line.open = open
    line.selected = selected
}

// The label of an item that is not built goes, when the item wrote it and nothing was written since: the strings of a
// frame hold what it shows.
fn tree_ui_t.drop_label(*self, ptr<tree_item_t> item) {
    var arena = &self.ui.strings as anyptr as ptr<vec_t>
    if !item.wrote || arena.length != item.label.end as int { return }
    arena.length = item.label.start as int
    if !self.ui.strings_stay && arena.capacity > arena.length { *((arena.data as int + arena.length) as anyptr as ptr<u8>) = 0 as u8 }
}

// TreeItem::place up to the children.
fn tree_ui_t.place(*self, ptr<tree_item_t> item, bool branch, ptr<tree_placed_t> placed):ui_core_response_t {
    var tree = self
    var first = tree.first
    tree.first = false
    var ui = tree.ui
    var t = &ui.theme
    var value = item.value
    // ui.parent.with(("tree-item", &value))
    if ui.parent != tree.item_parent || tree.item_base == 0 {
        tree.item_parent = ui.parent
        tree.item_base = ui_core_with_str(ui.parent, 'tree-item')
    }
    var id = id_add(tree.item_base, value)
    ui.check_key(id)
    if !branch && !first && tree.has_known && tree.counts(item, id) {
        placed.id = id
        return ui_core_response_t{id: id}
    }
    var frame = ui.frame
    var open = false
    if branch {
        if tree.expanded != null {
            // A click or an arrow since the last pass.
            var asked = ui.ctx.remove_toggle(id)
            if asked[0] {
                if asked[1] {
                    tree.expanded.insert(value)
                } else {
                    tree.expanded.remove(value)
                }
            }
            open = tree.expanded.contains(value)
        } else {
            var at = ui.ctx.toggle_at(id)
            if at >= 0 {
                var entry = &ui.ctx.toggles[at]
                entry.seen = frame
                open = entry.open
            } else {
                ui.ctx.set_toggle(id, item.default_open_value, frame)
                if tree.has_parent { ui.ctx.set_inside(id, tree.parent) }
                open = item.default_open_value
            }
        }
    }
    var disabled = ui.disabled
    var response = ui.respond(id, !disabled)
    var fr = ui.take_focus(id, keyset_activate())
    var focused = fr[0]
    var ring = fr[1]
    var space = false
    var enter = false
    if focused {
        var keys = ui.ctx.input.widget_keys()
        space = tree_keys_have(keys, KEY_SPACE)
        enter = tree_keys_have(keys, KEY_ENTER)
    }
    var mods = ui.ctx.input.command || ui.ctx.input.shift
    var multi = tree.selection != null
    var row_height = t.row_height
    // Rows far from view are only counted, except the ones focus is on or moves to.
    var near = tree.y + row_height > tree.window_top && tree.y < tree.window_bottom
    var reached = tree.has_focus && tree.focus == id
    var selected = false
    if multi {
        var sel = tree.selection
        var kind = tree.op.kind
        if kind == TREE_OP_NONE {
            // Far from view, only until the first selected row, for the Tab stop.
            var look = near || !tree.found_selected || focused || reached
            var on = look && sel.contains(value)
            tree.found_selected = tree.found_selected || on
            selected = on
        } else if kind == TREE_OP_ONLY {
            var prev = sel.contains(value)
            var on = !disabled && !tree.closing && id == tree.op.target
            if on {
                sel.insert(value)
                tree.chosen += 1
                *tree.selected = tree_some(value)
            } else if prev {
                sel.remove(value)
            }
            response.changed = on != prev
            selected = on
        } else if kind == TREE_OP_TOGGLE {
            if !disabled && !tree.closing && id == tree.op.target {
                var on = false
                if !sel.remove(value) {
                    sel.insert(value)
                    on = true
                }
                *tree.selected = tree_some(value)
                response.changed = true
                selected = on
            } else {
                selected = sel.contains(value)
            }
        } else if kind == TREE_OP_RANGE {
            var prev = sel.contains(value)
            // Rows come in display order: the range runs from the end met first to the other.
            var end = !tree.closing && (id == tree.op.end_a || id == tree.op.end_b)
            var in_range = !disabled && !tree.closing && (tree.between || end)
            if end { tree.between = !tree.between && tree.op.end_a != tree.op.end_b }
            if in_range {
                sel.insert(value)
                tree.chosen += 1
                if id == tree.op.lead {
                    *tree.selected = tree_some(value)
                } else {
                    if !tree.has_kept {
                        tree.kept = vec<u64>.alloc(&ac.heap, 0 as u64, 0)
                        tree.has_kept = true
                    }
                    tree.kept.push(value)
                }
            } else if prev {
                sel.remove(value)
            }
            response.changed = in_range != prev
            selected = in_range
        } else {
            if !disabled && !tree.closing {
                response.changed = sel.insert(value)
                selected = true
            } else {
                selected = sel.contains(value)
            }
        }
    } else {
        var on = tree.selected.has && tree.selected.value == value
        var chosen = response.clicked || space || (reached && !disabled)
        if chosen && !on {
            *tree.selected = tree_some(value)
            on = true
            response.changed = true
        }
        selected = on
    }
    var activated = (response.double_clicked() && !(multi && mods)) || enter
    response.submitted = activated
    var toggle = branch && activated
    var turn = 0.0 as f32
    if branch {
        var shut = 0.0 as f32
        if open { shut = 1.0 }
        turn = ui.animate_slower(id, 1, shut, ui_collapsible_reveal())
    }
    // The tree's one Tab stop is the focused item, the first selected item, or the first item
    // without a selection.
    var tab_stop = false
    if tree.closing {
        tab_stop = false
    } else if focused {
        tree.tab_stop_placed = true
        tab_stop = true
    } else if multi {
        var pick = !tree.focused && !tree.tab_stop_placed && (selected || (first && !tree.has_selected))
        if pick { tree.tab_stop_placed = true }
        tab_stop = pick
    } else {
        tab_stop = selected || (first && !tree.has_selected)
    }
    tree.y += row_height
    if !(near || tab_stop || reached || tree_wants_focus(&ui.ctx, id)) {
        tree.skipped += row_height
        tree.drop_label(item)
    } else {
        tree.flush()
        toggle = tree.build_row(item, id, branch, selected, tab_stop, disabled, ring, turn, response.hovered) || toggle
    }
    if toggle {
        open = !open
        ui.ctx.set_toggle(id, open, frame)
        // Taken into the app's set by the next pass.
        ui.ctx.relayout = ui.ctx.relayout || tree.expanded != null
    }
    var described = ui.ctx.access.len()
    if branch && described > 0 && ui.ctx.access[described - 1].id == id {
        var access = &ui.ctx.access[described - 1]
        access.set_expanded(open)
    }
    if !tree.closing {
        tree.add_line(id, branch, open, selected)
    }
    placed.id = id
    placed.open = open
    placed.turn = turn
    return response
}

// The row of an item near view, or one the keyboard is on or goes to: its fill, guides, arrow, icon
// and label. Returns whether its arrow was clicked.
fn tree_ui_t.build_row(*self, ptr<tree_item_t> item, u64 id, bool branch, bool selected, bool tab_stop, bool disabled, f32 ring, f32 turn, bool hovered):bool {
    var tree = self
    var ui = tree.ui
    var t = &ui.theme
    var row_height = t.row_height
    var hover_on = 0.0 as f32
    if hovered { hover_on = 1.0 }
    var hover = ui.animate(id, 0, hover_on)
    // The selected row is tinted with the accent while the tree has the keyboard, and half as much
    // while it does not; the pointer shows the plain fill of a row.
    var selected_on = 0.0 as f32
    if selected { selected_on = 1.0 }
    var on = ui.animate(id, 2, selected_on)
    var focused_on = 0.0 as f32
    if tree.focused { focused_on = 1.0 }
    var held = ui.animate(id, 3, focused_on)
    var tint = t.accent.alpha(held * 0.08 + 0.08)
    var fill = t.muted.alpha(hover).mix(tint, on)
    // The fill stops a pixel short above and below, so that rows read apart; the guides run the
    // whole height, and join from row to row.
    var style = style_stack().w_fill().h_px(row_height).dimmed(*t, disabled)
    var node = ui.open_plain(style)
    if !disabled {
        ui.widget_add(id, node)
        ui.tree_focus_item(id, node, tab_stop)
    }
    var pill = style_default().w_fill().h_px(row_height - 2.0).offset(0.0, 1.0).rounded(t.radius_sm).bg(fill).focus_ring(*t, ring)
    ui.leaf_plain(pill)
    ui.open_plain(style_row().w_fill().h_fill().pl(TREE_PAD as f32).pr(TREE_PAD as f32))
    ui.nested_enter(id)
    var toggle = false
    // A line down from each open ancestor's arrow.
    var d = 0
    for d < tree.depth {
        var guide = style_row().w_px(TREE_INDENT as f32).self_stretch().items_stretch().pl((TREE_ARROW as f32) / 2.0)
        ui.open_plain(guide)
        ui.leaf(style_default().w_px(1.0).bg(t.border), 0.0, 0.0, ui_core_content_rule())
        ui.tree.close()
        d += 1
    }
    if branch {
        toggle = ui.tree_arrow(turn).clicked
    } else {
        ui.leaf_plain(style_default().w_px(TREE_ARROW as f32))
    }
    if item.has_icon {
        ui.icon_slot(&tree.icon, t.font_size + 2.0, t.muted_foreground)
        ui.leaf_plain(style_default().w_px(6.0))
    }
    ui.text_from(item.label).truncate().show()
    ui.nested_leave()
    ui.tree.close()
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_TREE_ITEM)
    access.label = item.label
    access.set_selected(selected)
    access.set_level(tree.depth)
    access.disabled = disabled
    return toggle
}

// The children of a branch, declared while it is open and until it has closed.
fn tree_ui_t.place_children(*self, tree_placed_t placed, fn(ptr<tree_ui_t>):void f):void {
    var tree = self
    var ui = tree.ui
    var id = placed.id
    tree.flush()
    var body = style_column().w_fill()
    var body_id = ui_core_with_str(id, 'children')
    // A moving body shows its last height times the progress, as begin_reveal clips.
    var last = ui.ctx.local_rect_of(body_id)
    var shown = 0.0 as f32
    if last[0] { shown = last[1].h * placed.turn }
    var moving = ui.begin_reveal(body_id, placed.turn, body)
    var start = tree.y
    var outer_has_parent = tree.has_parent
    var outer_parent = tree.parent
    var outer_depth = tree.depth
    var outer_closing = tree.closing
    var outer_top = tree.window_top
    var outer_bottom = tree.window_bottom
    tree.has_parent = true
    tree.parent = id
    tree.depth += 1
    tree.closing = tree.closing || !placed.open
    if moving && start + shown < tree.window_bottom {
        tree.window_bottom = start + shown
    }
    // (ui.parent, ui.counts) = (id, [0; KINDS]), restored after.
    ui.nested_enter(id)
    f(tree)
    tree.flush()
    ui.nested_leave()
    tree.has_parent = outer_has_parent
    tree.parent = outer_parent
    tree.depth = outer_depth
    tree.closing = outer_closing
    tree.window_top = outer_top
    tree.window_bottom = outer_bottom
    if moving { tree.y = start + shown }
    ui.end_reveal(moving)
}

// Ui::tree_arrow: the arrow of a folder: a small one, pointing right at `turn` 0 and down at 1.
fn ui_core_t.tree_arrow(*self, f32 turn):ui_core_response_t {
    return self.canvas(sizing_fixed(TREE_ARROW as f32), sizing_fixed(TREE_ARROW as f32)).paint(fn(ptr<painter_t> p) {
        var angle = turn * (1.5707963267948966 as f32)
        var sc = render.sin_cos(angle)
        var sin = sc[0]
        var cos = sc[1]
        f32 c = 7.0
        var color = p.theme().muted_foreground.alpha(0.7)
        // at(x, y) = (c + x * cos - y * sin, c + x * sin + y * cos), at (-1.5, -3), (1.5, 0) and
        // (-1.5, 3).
        var ax = c - cos * 1.5 + sin * 3.0
        var ay = c - sin * 1.5 - cos * 3.0
        var bx = c + cos * 1.5
        var by = c + sin * 1.5
        var cx = c - cos * 1.5 - sin * 3.0
        var cy = c - sin * 1.5 + cos * 3.0
        p.line(ax, ay, bx, by, 1.25, color)
        p.line(bx, by, cx, cy, 1.25, color)
    })
}

// Ui::focus_item: as focus_order, for an item of a group that Tab enters once: where not its
// `stop`, Tab passes over it, though the app, a click and the arrows focus it.
fn ui_core_t.tree_focus_item(*self, u64 id, u32 node, bool stop):void {
    if !self.disabled {
        self.focusables.push(ui_core_widget_t{id: id, node: node})
        self.ctx.add_focusable(id, node, stop)
    }
}

// Context::wants_focus, read in place: whether `id` has the focus or is about to.
fn tree_wants_focus(ptr<context_core_t> ctx, u64 id):bool {
    if ctx.focus.focus_set && ctx.focus.focus == id { return true }
    var n = ctx.focus.focus_requests.len()
    var i = 0
    for i < n {
        if ctx.focus.focus_requests[i].id == id { return true }
        i += 1
    }
    return false
}

