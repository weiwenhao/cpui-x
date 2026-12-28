mod core

import cpui.src.font.{font_weight_medium}
import cpui.src.icons
import cpui.src.render

// Port of crates/cpui/src/ui/feedback.rs: badges, alerts, spinners, keys and empty states. The
// tone colors and styles are ui_tone_* / ui_badge_* / ui_alert_* / ui_spinner_* / ui_kbd_* in
// ui_widget_feedback.x.
//
//   ui.badge('Beta').success().show()
//   if ui.alert('Saved').title('Done').closable().closed() { hide() }
//   ui.spinner().show()
//   ui.kbd('⌘K').show()
//   ui.empty('No files').description('Drop files here').show()

// Spokes of the spinner, and how many times a second its head goes round.
const FEEDBACK_SPOKES = 8
const FEEDBACK_TURNS_PER_SECOND = 1.0

// ---------------------------------------------------------------------------
// Badge
// ---------------------------------------------------------------------------

// A badge, shown by `show`, `response` or `closed` (Element's drop).
pub type ui_badge_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t text
    int tone_kind
    bool has_icon
    icon_source_t icon_source
    bool is_closable
    ui_element_t el
}

// A short label in a pill, such as a status or a count.
pub fn ui_core_t.badge(*self, string text):ui_badge_t {
    return ui_badge_t{ui: self, text: self.push_text(text)}
}

pub fn ui_badge_t.tone(self, int tone):ui_badge_t {
    var b = self
    b.tone_kind = tone
    return b
}
pub fn ui_badge_t.primary(self):ui_badge_t { return self.tone(TONE_ACCENT) }
pub fn ui_badge_t.success(self):ui_badge_t { return self.tone(TONE_SUCCESS) }
pub fn ui_badge_t.warning(self):ui_badge_t { return self.tone(TONE_WARNING) }
pub fn ui_badge_t.danger(self):ui_badge_t { return self.tone(TONE_DANGER) }

// An icon before the text: icon_named(icons.ICON_*) or icon_bitmap(bitmap) (impl Into<IconSource>).
pub fn ui_badge_t.icon(self, icon_source_t icon):ui_badge_t {
    var b = self
    b.has_icon = true
    b.icon_source = icon
    return b
}

// A button at the end that closes the badge: `closed` says when it is pressed.
pub fn ui_badge_t.closable(self):ui_badge_t {
    var b = self
    b.is_closable = true
    return b
}

@ui_element_own(ui_badge_t, self)

pub fn ui_badge_t.closed(self):bool {
    return self.response().closed
}

// Badge::show.
fn ui_badge_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_BADGE)
    var response = ui.respond(id, false)
    var t = &ui.theme
    var colors = ui.tone_colors(self.tone_kind)
    var fg = colors[1]
    var node = ui.open_plain(ui_badge_box(colors[0], self.is_closable))
    ui.widget_add(id, node)
    ui.ctx.register_decoration(id, node)
    if self.has_icon { ui.icon_slot(&self.icon_source, t.font_size_sm + 1.0, fg) }
    ui.text_leaf_range(self.text, t.font_size_sm, fg, false)
    if self.is_closable {
        response.closed = feedback_badge_close(ui, ui_core_with_str(id, 'close'), self.text, fg)
    }
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_LABEL)
    access.value = self.text
    return response
}

// Ui::badge_close: the round button that closes a badge.
fn feedback_badge_close(ptr<ui_core_t> ui, u64 id, ui_core_range_t text, render.color_t color):bool {
    var response = ui.respond(id, true)
    var focus = ui.take_focus(id, keyset_activate())
    var t = ui.theme
    var disabled = ui.disabled
    var target = 0.0 as f32
    if response.hovered { target = 1.0 as f32 }
    var hover = ui.animate(id, 0, target)
    var tint = ui_badge_close_tint(response.pressed, hover)
    var size = ui.glyph_height(t.font_size_sm)
    var button = ui.open_plain(ui_badge_close_style(t, size, color, tint, disabled, focus[1]))
    ui.interactive(id, button)
    ui.icon_leaf(icons.ICON_CLOSE, t.font_size_sm - (2.0 as f32), color)
    ui.tree.close()
    // Named alike on every badge, and told apart by the text of the one it closes.
    var label = ui.push_text(ui.locale.close)
    var access = ui.describe(id, button, ACCESS_ROLE_BUTTON)
    access.label = label
    access.description = text
    access.disabled = disabled
    return response.clicked || ui.activated(focus[0])
}

// ---------------------------------------------------------------------------
// Alert
// ---------------------------------------------------------------------------

// An alert, shown by `show`, `response` or `closed` (Element's drop).
pub type ui_alert_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t text
    bool has_title
    ui_core_range_t title_text
    int tone_kind
    bool has_icon
    icon_source_t icon_source
    bool is_closable
    ui_element_t el
}

// A message in a tinted box, with the icon of its tone, that screen readers announce.
pub fn ui_core_t.alert(*self, string text):ui_alert_t {
    return ui_alert_t{ui: self, text: self.push_text(text)}
}

pub fn ui_alert_t.tone(self, int tone):ui_alert_t {
    var a = self
    a.tone_kind = tone
    return a
}
pub fn ui_alert_t.primary(self):ui_alert_t { return self.tone(TONE_ACCENT) }
pub fn ui_alert_t.success(self):ui_alert_t { return self.tone(TONE_SUCCESS) }
pub fn ui_alert_t.warning(self):ui_alert_t { return self.tone(TONE_WARNING) }
pub fn ui_alert_t.danger(self):ui_alert_t { return self.tone(TONE_DANGER) }

// The icon in place of the tone's: icon_named(icons.ICON_*) or icon_bitmap(bitmap).
pub fn ui_alert_t.icon(self, icon_source_t icon):ui_alert_t {
    var a = self
    a.has_icon = true
    a.icon_source = icon
    return a
}

// A bold first line above the text.
pub fn ui_alert_t.title(self, string title):ui_alert_t {
    var a = self
    a.has_title = true
    a.title_text = self.ui.push_text(title)
    return a
}

pub fn ui_alert_t.closable(self):ui_alert_t {
    var a = self
    a.is_closable = true
    return a
}

pub fn ui_alert_t.closed(self):bool {
    return self.response().closed
}

@ui_element_own(ui_alert_t, self)

// Alert::show.
fn ui_alert_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_BADGE)
    var response = ui.respond(id, false)
    var t = &ui.theme
    var colors = ui.tone_colors(self.tone_kind)
    var fg = colors[1]
    var node = ui.open_plain(ui_alert_box(colors[0], t.radius))
    ui.widget_add(id, node)
    var icon = icon_named(ui_tone_icon(self.tone_kind))
    if self.has_icon { icon = self.icon_source }
    // Beside the first line of the text, in the middle of that line.
    var line = ui.glyph_height(t.font_size)
    ui.open_plain(style_row().h_px(line).items_center())
    ui.icon_slot(&icon, t.font_size + (2.0 as f32), fg)
    ui.tree.close()
    // The column may be narrower than a word too long for the line, as in a path, and text that
    // fills it then breaks that word instead of pushing past the alert.
    var column = ui.tree.nodes.len()
    ui.nested_enter(id)
    ui.tree.late = true
    ui.container_begin(ui.column().w_fill().gap(2.0).text_color(fg))
    if self.has_title { ui.text_from(self.title_text).font_bold().width(sizing_fill()).show() }
    ui.text_from(self.text).width(sizing_fill()).show()
    ui.container_end()
    ui.nested_leave()
    ui.tree.nodes[column].yields = true
    if self.is_closable {
        // On the first line, taking no more height than it, with its icon against the padding.
        ui.open_plain(ui_alert_close_style(*t, line))
        ui.nested_enter(ui_core_with_str(id, 'close'))
        var close = ui.locale.close
        response.closed = ui.button(close).icon(icon_named(icons.ICON_CLOSE)).icon_only().ghost().small().tooltip(close).clicked()
        ui.nested_leave()
        ui.tree.close()
    }
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_ALERT)
    access.value = self.text
    if self.has_title { access.label = self.title_text }
    return response
}

// ---------------------------------------------------------------------------
// Spinner
// ---------------------------------------------------------------------------

// A spinner, shown by `show` or `response` (Element's drop).
pub type ui_spinner_t = struct {
    ptr<ui_core_t> ui
    f32 side
    ui_element_t el
}

// Spokes going round while something is under way.
pub fn ui_core_t.spinner(*self):ui_spinner_t {
    return ui_spinner_t{ui: self, side: self.theme.font_size + (2.0 as f32)}
}

pub fn ui_spinner_t.size(self, f32 size):ui_spinner_t {
    var s = self
    s.side = size
    return s
}

@ui_element_own(ui_spinner_t, self)

// Spinner::show.
fn ui_spinner_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var id = ui.peek_id(UI_KIND_CANVAS)
    var color = ui.theme.muted_foreground
    if ui.has_text_color { color = ui.text_color }
    var response = ui.respond(id, false)
    ui.spinner_leaf(self.side, color)
    if ui.widgets.len() > 0 {
        ui.describe(id, ui.widgets[ui.widgets.len() - 1].node, ACCESS_ROLE_PROGRESS_INDICATOR)
    }
    return response
}

// Ui::spinner_leaf: the spokes, fading behind the head, drawn on a canvas that only shows
// something; it asks for the next frame.
pub fn ui_core_t.spinner_leaf(*self, f32 size, render.color_t color) {
    var elapsed = self.ctx.last_time - self.ctx.epoch
    if elapsed < 0.0 { elapsed = 0.0 }
    var head = ui_spinner_head(elapsed * FEEDBACK_TURNS_PER_SECOND)
    var response = self.canvas(sizing_fixed(size), sizing_fixed(size)).paint(fn(ptr<painter_t> p) {
        var i = 0
        for i < FEEDBACK_SPOKES {
            var spoke = ui_spinner_segment(size, i)
            p.line(spoke.x0, spoke.y0, spoke.x1, spoke.y1, spoke.width, color.alpha(ui_spinner_alpha(head, i)))
            i += 1
        }
    })
    // Canvas::decoration
    if self.widgets.len() > 0 { self.ctx.register_decoration(response.id, self.widgets[self.widgets.len() - 1].node) }
    self.ctx.repaint = true
}

// ---------------------------------------------------------------------------
// Kbd
// ---------------------------------------------------------------------------

// A key of the keyboard, shown by `show` or `response` (Element's drop).
pub type ui_kbd_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t text
    ui_element_t el
}

// A key or a shortcut on a soft key cap.
pub fn ui_core_t.kbd(*self, string key):ui_kbd_t {
    return ui_kbd_t{ui: self, text: self.push_text(key)}
}

@ui_element_own(ui_kbd_t, self)

// Kbd::show.
fn ui_kbd_t.widget_show(*self):ui_core_response_t {
    var ui = self.ui
    var id = ui.next_id(UI_KIND_BADGE)
    var response = ui.respond(id, false)
    var t = ui.theme
    // A soft cap as tall as a line of small text, and at least as wide: one key is square.
    var node = ui.open_plain(ui_kbd_style(t))
    ui.widget_add(id, node)
    ui.ctx.register_decoration(id, node)
    ui.nested_enter(id)
    // The interface's face: its key symbols sit on the line with the letters.
    ui.text_from(self.text).text_sm().font_weight(font_weight_medium()).text_color(t.muted_foreground).show()
    ui.nested_leave()
    ui.tree.close()
    var access = ui.describe(id, node, ACCESS_ROLE_LABEL)
    access.value = self.text
    return response
}

// ---------------------------------------------------------------------------
// Empty
// ---------------------------------------------------------------------------

// An empty state, shown by `show` (Empty's drop) or with actions by `children`.
pub type ui_empty_t = struct {
    ptr<ui_core_t> ui
    ui_core_range_t title
    bool has_description
    ui_core_range_t text
    bool has_icon
    icon_source_t icon_source
}

// What stands in for content that is not there yet, such as an empty folder.
pub fn ui_core_t.empty(*self, string title):ui_empty_t {
    return ui_empty_t{ui: self, title: self.push_text(title)}
}

// An icon in a tile above the title: icon_named(icons.ICON_*) or icon_bitmap(bitmap).
pub fn ui_empty_t.icon(self, icon_source_t icon):ui_empty_t {
    var e = self
    e.has_icon = true
    e.icon_source = icon
    return e
}

pub fn ui_empty_t.description(self, string text):ui_empty_t {
    var e = self
    e.has_description = true
    e.text = self.ui.push_text(text)
    return e
}

// The empty state without actions.
pub fn ui_empty_t.show(self) {
    self.build_begin(false)
    self.build_end(false)
}

// The empty state with the actions declared by `f` in a row under it.
pub fn ui_empty_t.children(self, fn(ptr<ui_core_t>):void f) {
    self.build_begin(true)
    f(self.ui)
    self.build_end(true)
}

pub fn ui_empty_t.children_begin(self) {
    self.build_begin(true)
}

pub fn ui_empty_t.children_end(self) {
    self.build_end(true)
}

// Empty::build up to `f`.
fn ui_empty_t.build_begin(self, bool actions) {
    var ui = self.ui
    var t = ui.theme
    ui.container_begin(ui_core_container_new(style_column().fill().center().p(t.spacing * (3.0 as f32))))
    ui.container_begin(ui_core_container_new(style_column().max_w(t.wider(400.0)).items_center()))
    // The icon sits in a tile, as a picture of what is missing.
    if self.has_icon {
        ui.container_begin(ui_core_container_new(style_row().w_px(40.0).h_px(40.0).center().rounded(t.radius_lg).bg(t.muted)))
        ui.icon_slot(&self.icon_source, 22.0, t.foreground)
        ui.container_end()
        feedback_space(ui, t.spacing * (2.0 as f32))
    }
    ui.text_from(self.title).text_px(t.font_size_heading).font_weight(font_weight_medium()).align(ALIGN_CENTER).show()
    if self.has_description {
        feedback_space(ui, t.spacing * (0.75 as f32))
        ui.text_from(self.text).text_sm().text_color(t.muted_foreground).align(ALIGN_CENTER).show()
    }
    if actions {
        feedback_space(ui, t.spacing * (3.0 as f32))
        ui.container_begin(ui.row().gap(t.spacing))
    }
}

// Empty::build after `f`.
fn ui_empty_t.build_end(self, bool actions) {
    var ui = self.ui
    if actions { ui.container_end() }
    ui.container_end()
    ui.container_end()
}

// An empty container `height` tall that keeps its neighbours apart.
fn feedback_space(ptr<ui_core_t> ui, f32 height) {
    ui.container_begin(ui_core_container_new(style_default().h_px(height)))
    ui.container_end()
}
