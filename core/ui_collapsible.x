mod core

// Port of crates/cpui/src/ui/collapsible.rs: a section under a title that opens and closes it,
// with the reveal shared by accordions (Ui::revealed, begin_reveal, end_reveal) and the
// disclosure arrow. REVEAL, ARROW and ARROW_GAP are ui_collapsible_reveal/arrow/arrow_gap of
// ui_widget_data_core.x, and the title, body and clip styles its ui_collapsible_*_style.

// Collapsible: a section being set up, declared by `children`.
pub type ui_collapsible_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t title
    bool default_is_open
    // The open state the app keeps (Collapsible::open), or null for the one the context keeps.
    ptr<bool> bound
}

// Ui::collapsible: a section titled `title`, closed at first.
pub fn ui_core_t.collapsible(*self, string title):ui_collapsible_t {
    var text = self.push_text(title)
    return ui_collapsible_t{ui: self, title: text, bound: null}
}

// Collapsible::open: the app keeps whether it is open, and a click changes it.
pub fn ui_collapsible_t.open(self, ptr<bool> open):ui_collapsible_t {
    var c = self
    c.bound = open
    return c
}

// Collapsible::default_open: whether it starts open, where the context keeps the state.
pub fn ui_collapsible_t.default_open(self, bool open):ui_collapsible_t {
    var c = self
    c.default_is_open = open
    return c
}

// Collapsible::children: declares the title, and the content with `f` while open or closing.
// Returns whether `f` ran (Rust's Option<R>).
pub fn ui_collapsible_t.children(self, fn(ptr<ui_core_t>):void f):bool {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_COLLAPSE)
    var frame = ui.frame
    var open = false
    if self.bound != null {
        open = *self.bound
    } else {
        var entry = ui.ctx.toggle_entry(id, self.default_is_open, frame)
        entry.seen = frame
        open = entry.open
    }
    var response = ui.respond(id, !ui.disabled)
    var fr = ui.take_focus(id, keyset_activate())
    if response.clicked || ui.activated(fr[0]) {
        open = !open
        if self.bound == null { ui.ctx.set_toggle(id, open, frame) }
    }
    if self.bound != null { *self.bound = open }
    var target = 0.0 as f32
    if open { target = 1.0 as f32 }
    var turn = ui.animate_slower(id, 0, target, ui_collapsible_reveal())
    var lit = 0.0 as f32
    if response.hovered { lit = 1.0 as f32 }
    var hover = ui.animate(id, 1, lit)
    var disabled = ui.disabled
    var style = ui_collapsible_header_style(ui.theme, hover, fr[1], disabled)
    // While moving, title and content share a container whose gap eases between zero and the
    // parent's, so nothing jumps at the end.
    var moving = (open || turn > 0.0) && turn < 1.0
    if moving {
        var parent = ui.tree.current()
        var gap = ui.built_node(parent).style.main_gap()
        ui.open_plain(style_column().w_fill().with_gap(gap * turn))
    }
    var node = ui.open_plain(style)
    ui.interactive(id, node)
    ui.nested_enter(id)
    ui.disclosure_arrow(ui_collapsible_arrow(), turn)
    ui.part_of_parent()
    ui.text_leaf_range(self.title, ui.theme.font_size, ui.theme.foreground, false)
    ui.nested_leave()
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_BUTTON)
    access.label = self.title
    access.set_expanded(open)
    // Under the title, past the arrow.
    var body = ui_collapsible_body_style(ui.theme)
    var shown = ui.revealed(ui_core_with_str(id, 'body'), open, turn, body, f)
    if moving { ui.tree.close() }
    return shown
}

// Ui::revealed: the content of an open or closing section, in `body`, clipped to its share
// `turn` of its full height while it moves. Returns whether `f` ran.
pub fn ui_core_t.revealed(*self, u64 id, bool open, f32 turn, style_t body, fn(ptr<ui_core_t>):void f):bool {
    if !open && turn <= 0.0 { return false }
    var moving = self.begin_reveal(id, turn, body)
    self.nested_enter(id)
    f(self)
    self.nested_leave()
    self.end_reveal(moving)
    return true
}

// Ui::begin_reveal: opens the `body` of Ui::revealed for content declared by the caller until
// Ui::end_reveal, which takes the returned value: the clip of a moving section, and the body, a
// widget for its height. Shared by collapsibles, accordions and trees.
pub fn ui_core_t.begin_reveal(*self, u64 id, f32 turn, style_t body):bool {
    var moving = turn < 1.0
    if moving {
        var at = self.ctx.rect_at(id)
        var full = 0.0 as f32
        if at >= 0 { full = self.ctx.local_rect_or(id, self.ctx.rects[at].full).h }
        self.open_plain(ui_collapsible_clip_style(full, turn))
    }
    var node = self.open_plain(body)
    self.widget_add(id, node)
    return moving
}

// Ui::end_reveal.
pub fn ui_core_t.end_reveal(*self, bool moving):void {
    self.tree.close()
    if moving { self.tree.close() }
}

// Ui::disclosure_arrow: points right while closed and down once `turn` reaches 1.
pub fn ui_core_t.disclosure_arrow(*self, f32 size, f32 turn):ui_core_response_t {
    return self.chevron(size, ui_collapsible_arrow_angle(turn))
}
