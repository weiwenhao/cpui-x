mod core

import allocator as ac
import allocator.types.{allocatable, vec_header_t}
import reflect.{vec_t}
import libc
import cpui.src.font.{
    FONT_KIND_MONO, FONT_KIND_UI, font_system_t, font_t, font_weight_bold, font_weight_normal, text_metrics_t,
    text_view,
}
import cpui.src.render

// Port of the core of crates/cpui/src/ui.rs and ui/widget.rs:
//   Ui state, parent/counts kind-derived widget ids, nested/key/local scopes,
//   the node/element declaration stack, basic container and text declarations,
//   and Response.
//
// Nax has no Drop, so leaf widget builders finish with `.show()`, `.response()`,
// `.clicked()`, or `.changed()`, while containers, overlays and keyed scopes
// accept `.children(fn(ptr<ui_core_t> ui) { ... })` closures (with explicit
// begin/end and *_place pairs retained for low-level callers). `Response`
// fields keep the Rust names; methods whose names collide with a field are
// only available as fields.

pub const UI_CORE_SCOPE_NESTED = 0
pub const UI_CORE_SCOPE_KEY = 1
pub const UI_CORE_SCOPE_CONTAINER = 2

pub const UI_CORE_CONTENT_BOX = 0
pub const UI_CORE_CONTENT_RULE = 1
pub const UI_CORE_CONTENT_TEXT = 2
pub const UI_CORE_CONTENT_CHECK = 3
pub const UI_CORE_CONTENT_SWITCH = 4
pub const UI_CORE_CONTENT_IMAGE = 5
pub const UI_CORE_CONTENT_RADIO = 6
pub const UI_CORE_CONTENT_RICH = 7
pub const UI_CORE_CONTENT_INPUT = 8
pub const UI_CORE_CONTENT_DRAWING = 9
pub const UI_CORE_CONTENT_CUSTOM = 10

pub const UI_CORE_LOCAL_TAG_I64 = 0
pub const UI_CORE_LOCAL_TAG_F32 = 1

// ---------------------------------------------------------------------------
// Id derivation
// ---------------------------------------------------------------------------

// FxHasher::write for a str writes its bytes in 8-byte LE chunks then
// remaining bytes; Rust's Hash for str follows that with write_u8(0xff).
pub fn ui_core_with_str(u64 id, string key):u64 {
    return id_add(id_with_bytes(id, key.ref(), key.len()), 255 as u64)
}

// Ui::peek_id: parent.with((kind as u8, counts[kind] as u32)).
pub fn ui_core_with_kind_count(u64 parent, int kind, u32 count):u64 {
    return id_add(id_add(parent, kind as u64), count as u64)
}

// Ui::key id: parent.with(("key", key)) for a 64-bit key.
pub fn ui_core_key_id_u64(u64 parent, u64 key):u64 {
    return id_add(ui_core_with_str(parent, 'key'), key)
}
pub fn ui_core_key_id_str(u64 parent, string key):u64 {
    return ui_core_with_str(ui_core_with_str(parent, 'key'), key)
}

// Ui::local id: parent.with(("local", key)).
pub fn ui_core_local_id_u64(u64 parent, u64 key):u64 {
    return id_add(ui_core_with_str(parent, 'local'), key)
}
pub fn ui_core_local_id_str(u64 parent, string key):u64 {
    return ui_core_with_str(ui_core_with_str(parent, 'local'), key)
}

// ---------------------------------------------------------------------------
// Value types
// ---------------------------------------------------------------------------

pub type ui_core_range_t = struct {
    u32 start
    u32 end
}

pub type ui_core_opt_id_t = struct {
    bool has
    u64 id
}

pub type ui_core_widget_t = struct {
    u64 id
    u32 node
}

pub type ui_core_scroll_area_t = struct {
    u64 id
    u32 node
    bool horizontal
    int show_bar
}

// Minimal port of element.rs Content. Box/Rule/Text are enough for the first
// Ui layer; Rich/Input/Check/Radio/Switch/Drawing/Image/Custom are pending.
pub type ui_core_content_t = struct {
    int kind
    f32 text_overflow
    ui_core_range_t text
    font_t font
    render.color_t color
    bool wrap
    bool has_line_clamp
    u32 line_clamp
    bool shrink
    bool has_line_height
    f32 line_height
    int align
    sizing_t width
    bool heading
    bool is_selectable
    // element.rs Content::Text / Content::Rich selection: selected bytes of `text`; empty without
    // a selection (Context::select_text).
    ui_core_range_t selection
    // element.rs Content::Check / Content::Switch progress values.
    f32 check_checked
    f32 check_mixed
    f32 check_hover
    f32 switch_on
    f32 switch_hover
    f32 switch_press
    render.color_t thumb
    f32 radio_on
    f32 radio_hover
    // An input's data is its index in ctx.text_inputs.contents (Content::Input's fields).
    // An image's or a rich paragraph's data: its index in ui_core_t.images or .riches, as element.rs
    // keeps a rich paragraph's runs and pieces in Context and only ranges of them in Content. Every
    // element is made and copied each frame; the data only these two kinds have stays out of it.
    u32 payload
    u32 draw_start
    u32 draw_end
    u64 draw_hash
    // Content::Drawing's size: the canvas size it was drawn at, from the previous frame's layout.
    f32 draw_w
    f32 draw_h
    u32 custom_tag
    u64 custom_rev
    bool custom_has_rev
    // The drawing follows that size: laid out in another, it is built again. An icon does not.
    bool draw_sized
    line_box_t text_line_box
    // What wrapping writes; all before it is what the build decided (same_inputs in ui_tree_reuse.x).
    bool text_ellipsis
    u32 text_lines_start
    u32 text_lines_end
}

pub type ui_core_image_content_t = struct {
    bitmap_t bitmap
    string alt_text
    u32 node
}

// element.rs Content::Rich's ranges of Context::runs, links and pieces, and where the ellipsis
// ending its last line starts, from the content left. Its text, font, color, wrap, line clamp,
// lines, metrics, align and selection are the element's own fields.
pub type ui_core_rich_content_t = struct {
    ui_core_range_t runs
    ui_core_range_t links
    ui_core_range_t pieces
    bool has_ellipsis
    f32 ellipsis
}

pub fn ui_core_content_box():ui_core_content_t {
    var c = ui_core_content_t{}
    c.kind = UI_CORE_CONTENT_BOX
    return c
}
pub fn ui_core_content_rule():ui_core_content_t {
    var c = ui_core_content_t{}
    c.kind = UI_CORE_CONTENT_RULE
    return c
}

// ui/text.rs TextSpec. Option<u32> line_clamp and Option<f32> line_height are
// has_* flags, as elsewhere in this port.
pub type ui_core_text_spec_t = struct {
    ui_core_range_t text
    font_t font
    render.color_t color
    bool wrap
    bool has_line_clamp
    u32 line_clamp
    bool shrink
    bool has_line_height
    f32 line_height
    int align
    sizing_t width
}

// ui/text.rs Text: a declared text element waiting for placement.
pub type ui_core_text_t = struct {
    ptr<ui_core_t> ui
    u64 id
    ui_core_text_spec_t spec
    bool is_heading
    bool is_selectable
    ui_element_t el
}

// ui/container.rs Container. Style forwards to the existing style_t builders;
// inherited text state is applied on begin and restored by container_end
// through the scope stack. Call `.children(fn(ptr<ui_core_t> ui) { ... })` or
// explicit `container_begin` / `container_end`.
pub type ui_core_container_t = struct {
    ptr<ui_core_t> ui
    style_t style_value
    bool is_disabled
    bool has_text_color
    render.color_t text_color_value
    bool has_text_size
    f32 text_size_value
    bool has_line_height
    f32 line_height_value
    bool has_tabular_nums
    bool tabular_nums_value
    bool has_font_weight
    u16 font_weight_value
    bool has_font_italic
    bool font_italic_value
    bool has_font_kind
    int font_kind_value
    bool wants_response
    bool scroll_mode
    int scrollbar_show
    // Container::stick_to_end, both_axes, the rest of its ScrollSetup (scrollbar_gutter, snap_*)
    // and drag_window.
    bool stick_to_end_value
    bool both_axes_value
    bool gutter_value
    bool has_snap_value
    int snap_value
    bool drag_window_value
    // How it looks under the pointer, pressed and with the focus inside, and whether it has any of the three.
    bool has_looks
    look_t hover_look
    look_t active_look
    look_t focus_look
    // Mode::Overlay (Ui::overlay_for, ui_container.x): a floating layer at `overlay_place`.
    bool overlay_mode
    ui_overlay_place_t overlay_place
    // col_weights / row_weights (ui_container_styled.x): ranges of tree.grid_weights.
    u32 col_weights_start
    u32 col_weights_len
    u32 row_weights_start
    u32 row_weights_len
    // Container::scale / Container::translate (ui_transform.x): child_scale and child_translate,
    // set when either was called.
    bool has_child_transform
    f32 child_scale
    f32 child_translate_x
    f32 child_translate_y
}

// ui/widget.rs Response, field-for-field. Methods colliding with a field name
// (id/hovered/clicked/...) stay field reads: e.g. r.clicked, r.hovered.
pub type ui_core_response_t = struct {
    u64 id
    render.rect_t last_rect
    bool hovered
    bool pressed
    bool clicked
    bool press_started
    u32 clicks
    bool secondary_clicked
    bool middle_clicked
    bool focused
    bool lost_focus
    bool released
    f32 ring
    bool changed
    bool submitted
    bool pasted
    bool closed
}

// What a Ui measures text with: a font system. `status` is 1 when there is one (an int keeps the returned struct free
// of bool setcc fields on Windows).
pub type ui_core_measure_model_t = struct {
    int status
    font_system_t system
    // The system that draws, when known: text is measured with it, since
    // other weights are derived into it on demand (Fonts::weighted).
    anyptr source
}

pub type ui_core_measure_result_t = struct {
    int status
    f32 width
    text_metrics_t metrics
}

// Measures a text run with the fonts of the model; status 0 when it has none or they reject it.
pub fn ui_core_measure_text(ui_core_measure_model_t model, font_t font, string text):ui_core_measure_result_t {
    return ui_core_measure_ref(&model, font, text)
}

fn ui_core_measure_ref(ptr<ui_core_measure_model_t> model, font_t font, string text):ui_core_measure_result_t {
    var out = ui_core_measure_result_t{}
    if model.status != 1 { return out }
    var system = &model.system
    if model.source != null { system = model.source as ptr<font_system_t> }
    var measured = render.text_system_measure_font(system, font, text)
    if measured.status != 1 { return out }
    out.status = 1
    out.width = measured.width
    out.metrics = measured.metrics
    return out
}

pub fn ui_core_response_new(u64 id):ui_core_response_t {
    return ui_core_response_t{id: id}
}
pub fn ui_core_response_t.widget_id(self):u64 { return self.id }
pub fn ui_core_response_t.rect(self):render.rect_t { return self.last_rect }
pub fn ui_core_response_t.focus_ring(self):f32 { return self.ring }
pub fn ui_core_response_t.double_clicked(self):bool { return self.clicks == 2 }
pub fn ui_core_response_t.is_secondary_clicked(self):bool { return self.secondary_clicked }
pub fn ui_core_response_t.is_middle_clicked(self):bool { return self.middle_clicked }
pub fn ui_core_response_t.mark_changed(*self):void { self.changed = true }

// Response::activate: an activation counts as a single click unless the
// pointer already clicked.
pub fn ui_core_response_t.activate(*self):void {
    self.clicked = true
    if self.clicks < 1 { self.clicks = 1 }
}

// Response::merge_clicks
pub fn ui_core_response_t.merge_clicks(*self, ui_core_response_t other):void {
    if other.clicked { self.clicked = true }
    if other.clicks > self.clicks { self.clicks = other.clicks }
}

// Drop for a boxed local's value: frees what it owns (Box<dyn Any>'s drop of T).
pub type ui_core_local_drop_t = fn(anyptr):void

// Context::locals entry: a type-tagged value last seen in frame `seen`. An i64 or f32 is
// held in place; any other type is boxed (Ui::local / local_mut, tag @reflect_hash(T)), and a
// boxed value that owns memory has a drop, run before the box is freed.
pub type ui_core_local_t = struct {
    u64 id
    int tag
    i64 ivalue
    f32 fvalue
    u64 seen
    anyptr boxed
    ui_core_local_drop_t drop
}

// The drop of a boxed value that owns nothing.
fn ui_core_local_no_drop(anyptr value):void {
}

// Frees a boxed local: its drop first, then the box.
fn ui_core_local_t.free_box(*self):void {
    if self.boxed == null { return }
    var drop = self.drop
    drop(self.boxed)
    libc.free(self.boxed)
    self.boxed = null
    self.drop = ui_core_local_no_drop
}

// Context::edits entry: the text a widget edits, kept while it is declared each build.
pub type ui_core_edit_t = struct {
    u64 id
    string text
    u64 seen
}

// Context::anims entry: a per-widget/slot Transition last seen in frame `seen`.
pub type ui_core_anim_t = struct {
    u64 id
    int slot
    context_transition_t tr
    u64 seen
}

// A pushed build scope: saves exactly the Ui state that Ui::nested (parent,
// counts) and Container::place (inherited text state, disabled) save/restore.
pub type ui_core_scope_t = struct {
    int kind
    u64 id
    // What the scope was opened in: its id, counts_used and inherited state.
    u64 parent
    u32 outer_counts_used
    [u64; 8] inherited
    // How many widgets of each kind were declared in this one, as ui_core_t.counts.
    [u32; 27] counts
    u32 node
    int widgets_start
    bool wants_response
    bool container_disabled
    bool scroll_mode
    int scrollbar_show
    bool wants_states
    int focusables_start
    // Ui::scroll_area of a scroll container: whether it scrolls both ways, whether its bars meet
    // in a corner, its state and its state across as scroll_state read them, and its response.
    bool scroll_both_axes
    bool scroll_corner
    scroll_state_t scroll_state
    scroll_state_t scroll_x_state
    ui_core_response_t scroll_response
    // Container::drag_window.
    bool drag_window
    // The looks of the container: 1 + the place in ui_core_t.looks, or 0.
    u32 hover_look
    u32 active_look
    u32 focus_look
}

// Interaction snapshot of the pass (the fields Ui::respond reads from Context).
pub type ui_core_interaction_t = struct {
    ui_core_opt_id_t hovered
    ui_core_opt_id_t hovered_decoration
    ui_core_opt_id_t active
    ui_core_opt_id_t touched
    ui_core_opt_id_t clicked
    ui_core_opt_id_t press_started
    ui_core_opt_id_t released
    ui_core_opt_id_t secondary
    ui_core_opt_id_t middle_clicked
    ui_core_opt_id_t focus
    u32 clicks
}

// Whether any of these is, or was, `id`.
fn ui_core_interaction_t.names(*self, u64 id):bool {
    if self.hovered.id == id || self.hovered_decoration.id == id || self.active.id == id || self.touched.id == id { return true }
    if self.clicked.id == id || self.press_started.id == id || self.released.id == id { return true }
    return self.secondary.id == id || self.middle_clicked.id == id
}

// The widgets a layout was published for (publish_widgets).
pub type ui_core_published_t = struct {
    vec<ui_core_widget_t> widgets
    vec<int> passive
    vec<ui_core_widget_t> focusables
    vec<ui_core_widget_t> selectables
    vec<context_tooltip_label_t> tooltip_labels
    vec<context_decoration_t> decorations
    // No canvas was drawn for another size.
    bool settled
}

fn ui_core_published_new():ui_core_published_t {
    return ui_core_published_t{
        widgets: vec<ui_core_widget_t>.alloc(&ac.heap, ui_core_widget_t{}, 0),
        passive: vec<int>.alloc(&ac.heap, 0, 0),
        focusables: vec<ui_core_widget_t>.alloc(&ac.heap, ui_core_widget_t{}, 0),
        selectables: vec<ui_core_widget_t>.alloc(&ac.heap, ui_core_widget_t{}, 0),
        tooltip_labels: vec<context_tooltip_label_t>.alloc(&ac.heap, context_tooltip_label_t{}, 0),
        decorations: vec<context_decoration_t>.alloc(&ac.heap, context_decoration_t{}, 0),
    }
}

fn ui_core_published_t.deinit(*self):void {
    self.widgets.deinit()
    self.passive.deinit()
    self.focusables.deinit()
    self.selectables.deinit()
    self.tooltip_labels.deinit()
    self.decorations.deinit()
}

// Whether two lists of an id and a node, as widgets and focusables are, are the same.
fn id_nodes_same<T>(vec<T> a, vec<T> b):bool {
    var n = a.len()
    if b.len() != n { return false }
    var i = 0
    for i < n {
        if a[i].id != b[i].id || a[i].node != b[i].node { return false }
        i += 1
    }
    return true
}

fn ui_core_published_t.is_for(*self, ptr<ui_core_t> ui):bool {
    if !self.settled || self.passive.len() != ui.passive.len() { return false }
    var i = 0
    for i < self.passive.len() {
        if self.passive[i] != ui.passive[i] { return false }
        i += 1
    }
    return id_nodes_same(self.widgets, ui.widgets) && id_nodes_same(self.focusables, ui.focusables) && id_nodes_same(self.selectables, ui.ctx.selectables) && id_nodes_same(self.tooltip_labels, ui.ctx.tooltip_labels)
}

fn ui_core_published_t.keep(*self, ptr<ui_core_t> ui):void {
    frame_vec_copy(&self.widgets, ui.widgets)
    frame_vec_copy(&self.passive, ui.passive)
    frame_vec_copy(&self.focusables, ui.focusables)
    frame_vec_copy(&self.selectables, ui.ctx.selectables)
    frame_vec_copy(&self.tooltip_labels, ui.ctx.tooltip_labels)
    frame_vec_copy(&self.decorations, ui.ctx.decorations)
}

// Minimal Ui + Context storage needed to build a tree. A fuller Context will
// replace this owner later; all names here are ui_core_* to stay disjoint.
pub type ui_core_t = struct {
    layout_tree_t tree
    theme_t theme
    context_core_t ctx
    bool has_measure
    ui_core_measure_model_t measure_model
    // The ellipsis width in ell_font, kept for the frame: glyphs.rs measures it from the
    // cached advance of its one character.
    bool ell_ok
    font_t ell_font
    f32 ell_width
    vec<ui_core_content_t> elements
    // The data of the image and rich elements of this frame (ui_core_content_t.payload).
    vec<ui_core_image_content_t> images
    vec<ui_core_rich_content_t> riches
    vec<ui_draw_cmd_t> draw_cmds
    // Context::paths: the paths of UI_DRAW_PATH commands.
    render.path_list_t draw_paths
    // Context::images: the bitmaps this frame draws smaller, averaged to their sizes (core/context_images.x).
    context_images_t image_cache
    string strings
    // The strings lie where those of the tree painted last do, which is strings_painted long, as long as each written
    // is what is there already (ui_tree_slots.x).
    bool strings_stay
    int strings_painted
    u64 parent
    // How many widgets of each kind were declared outside of any scope; a scope has its own. Only those whose bit is
    // set in counts_used mean something, for the scope of the moment.
    [u32; 27] counts
    u32 counts_used
    u64 frame
    // Ui::subtree_scale: the scale that each transformed container of this build set, by child transform slot.
    vec<f32> subtree_totals
    // What the widgets inside inherit, and a scope puts back when it closes (inherited): the fields up to
    // subtree_factor, 64 bytes from an address that is a multiple of 8.
    bool disabled
    bool disabled_by_parent
    bool invalid
    bool has_text_color
    render.color_t text_color
    bool has_text_size
    f32 text_size
    bool has_line_height
    f32 line_height
    bool tabular_nums
    bool has_font_weight
    u16 font_weight
    bool has_font_italic
    bool font_italic
    bool has_font_kind
    int font_kind
    bool single_line
    // Ui::subtree_scale: the accumulated scale of enclosing transformed containers, 1 outside any.
    f32 subtree_factor
    // Context::measured and Context::widths of Ui::available_width (core/ui_available.x).
    ui_available_t available
    // Ui::form: inside a form, its label column width from the last build and the widest label
    // so far (core/ui_form.x).
    bool has_form
    f32 form_width
    f32 form_widest
    // Ui::inert: inside a panel that is closing: nothing takes input or focus (inert_unless).
    bool inert
    // declarations of this build
    vec<ui_core_widget_t> widgets
    // Context::passive: indices into widgets the pointer passes through
    vec<int> passive
    vec<ui_core_widget_t> focusables
    vec<u64> tab_skipped
    vec<u64> keys
    vec<u64> warned
    vec<ui_core_local_t> locals
    id_index_t local_index
    vec<ui_core_scope_t> scopes
    int scope_len
    vec<ui_core_scroll_area_t> scroll_areas
    // Context::followers: a header (node) that scrolls across with the rows of area id (table.rs).
    vec<ui_core_widget_t> followers
    // Ui::avatars: the avatar group being declared (avatar.rs).
    bool has_avatars
    ui_avatar_grouped_t avatars
    f32 layout_scale
    // Ui::scale_factor: the scale of the target this frame draws into (ui_font_system.x).
    f32 window_scale
    ui_core_interaction_t interaction
    vec<u64> focus_held
    vec<ui_core_anim_t> anims
    // Context::anims is a map by (id, slot): where the first anims_indexed entries are, by key.
    id_index_t anim_index
    int anims_indexed
    // A bit for each slot (its last six bits) that some animation is in, and where the next one asked for likely is.
    u64 anims_slots
    int anims_next
    // What tone_colors found last, by TONE_*.
    [ui_tone_seen_t; 5] tones
    vec<render.rect_t> layout_clips
    vec<render.irect_t> layout_clips_px
    bool layout_published
    // layout_clips and the layers and opacities in ctx are those of the tree, or of the one before; that one as it was
    // painted.
    bool clips_of_tree
    bool clips_of_before
    bool clips_as_painted
    // Whether all that clips stays in place however the tree scrolls: 0 not known, 1 yes, 2 no.
    int clips_stay
    // Every node is where the layout published before had it.
    bool same_places
    // What that layout was published for.
    ui_core_published_t published
    bool is_apple
    ptr<app_runner_requests_t> frame_requests
    vec<ui_core_range_t> text_lines
    // Context::runs: runs of paragraphs of styled text, in declaration order (core/rich.x).
    vec<rich_run_t> runs
    // Context::links: links and tags in such paragraphs, their id and index in runs.
    vec<rich_link_t> links
    // Context::pieces: what the lines of such paragraphs draw, line by line.
    vec<rich_piece_t> pieces
    // Context::line_order: scratch, the parts of a line in one direction, in visual order.
    vec<rich_order_t> line_order
    // The tree painted last (context_damage_text.x), how many trees were painted, and whether this one was.
    ui_core_before_t before
    // While a pass is compared with the one before it in the frame: the tree painted last. Else only its room is kept.
    ui_core_before_t aside
    // With tree_reused: the scroll offsets the tree was painted with, of the scroll areas and followers of `before`.
    vec<i32> painted_offsets
    bool painted_aside
    // The frame painted before the last one that took another pass, and whether that one was not alone (passes_pay).
    u64 pass_serial
    bool passes_again
    u64 painted_serial
    bool tree_painted
    // The layout of the tree painted last was taken over for this one (ui_tree_reuse.x).
    bool tree_reused
    // before_nodes_move was called for this tree.
    bool nodes_moved
    // 1 + the node that holds a selection (show_selection), 0 for none.
    u32 selected
    // paint_spans.x: how far each subtree reaches, while the tree stays the same.
    vec<paint_span_t> spans
    bool spans_ready
    // The fonts texts are measured with: another number after each change of them, never one of another ui.
    u64 measure_rev
    // What measure_rev was when the build began.
    u64 built_rev
    label_cache_t labels
    // Where the texts of one line that do not fit are cut (wrap_texts): only the lines of its entries mean something.
    label_cache_t cuts
    locale_t locale
    // The settings' locale_changes when `locale` was copied from them.
    u32 locale_seen
    vec<ui_core_edit_t> edits
    // Popups, floating layers, menus and tooltips (ui_popup.x): Context::popups and the overlay
    // anchors, and the Ui's menu scope.
    ui_popup_state_t popup
    // The settings of the elements being declared (ui_element.x).
    vec<ui_element_set_t> element_sets
    // The looks that containers of this build take on (ui_core_scope_t.hover_look).
    vec<look_t> looks
    // Context::theme_scopes: the parts of the tree built under Ui::with_theme, and per node the
    // innermost scope + 1 (0 for none) once the build ends; how deep the scopes are now.
    vec<context_theme_scope_t> theme_scopes
    vec<u32> node_scopes
    int theme_depth
    // Context::springs: keyed values moving toward their targets (ui_theme.x).
    vec<ui_spring_value_t> springs
}

fn ui_core_empty_text():string {
    [u8; 1] zero = [0]
    return string.alloc(&ac.heap, &zero[0] as anyptr, 0)
}

pub fn ui_core_new(theme_t theme_in):ui_core_t {
    // One literal: the defaults of the fields it gives are not written first.
    var u = ui_core_t{
        tree: layout_tree_new(),
        theme: theme_in,
        ctx: context_core_new(),
        elements: vec<ui_core_content_t>.alloc(&ac.heap, ui_core_content_t{}, 0),
        images: vec<ui_core_image_content_t>.alloc(&ac.heap, ui_core_image_content_t{}, 0),
        riches: vec<ui_core_rich_content_t>.alloc(&ac.heap, ui_core_rich_content_t{}, 0),
        draw_cmds: vec<ui_draw_cmd_t>.alloc(&ac.heap, ui_draw_cmd_t{}, 0),
        draw_paths: render.path_list_new(),
        image_cache: context_images_new(),
        strings: ui_core_empty_text(),
        parent: id_root(),
        widgets: vec<ui_core_widget_t>.alloc(&ac.heap, ui_core_widget_t{}, 0),
        subtree_totals: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        passive: vec<int>.alloc(&ac.heap, 0, 0),
        focusables: vec<ui_core_widget_t>.alloc(&ac.heap, ui_core_widget_t{}, 0),
        tab_skipped: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        keys: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        warned: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        locals: vec<ui_core_local_t>.alloc(&ac.heap, ui_core_local_t{drop: ui_core_local_no_drop}, 0),
        local_index: id_index_new(),
        scopes: vec<ui_core_scope_t>.alloc(&ac.heap, ui_core_scope_t{}, 0),
        published: ui_core_published_new(),
        scroll_areas: vec<ui_core_scroll_area_t>.alloc(&ac.heap, ui_core_scroll_area_t{}, 0),
        followers: vec<ui_core_widget_t>.alloc(&ac.heap, ui_core_widget_t{}, 0),
        layout_clips: vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0),
        layout_clips_px: vec<render.irect_t>.alloc(&ac.heap, render.irect_t{}, 0),
        layout_scale: 1.0 as f32,
        focus_held: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        anims: vec<ui_core_anim_t>.alloc(&ac.heap, ui_core_anim_t{}, 0),
        anim_index: id_index_new(),
        text_lines: vec<ui_core_range_t>.alloc(&ac.heap, ui_core_range_t{}, 0),
        runs: vec<rich_run_t>.alloc(&ac.heap, rich_run_t{}, 0),
        links: vec<rich_link_t>.alloc(&ac.heap, rich_link_t{}, 0),
        pieces: vec<rich_piece_t>.alloc(&ac.heap, rich_piece_t{}, 0),
        line_order: vec<rich_order_t>.alloc(&ac.heap, rich_order_t{}, 0),
        before: ui_core_before_new(),
        aside: ui_core_before_new(),
        painted_offsets: vec<i32>.alloc(&ac.heap, 0 as i32, 0),
        spans: vec<paint_span_t>.alloc(&ac.heap, paint_span_t{}, 0),
        labels: label_cache_new(),
        cuts: label_cache_new(),
        locale: locale_en(),
        edits: vec<ui_core_edit_t>.alloc(&ac.heap, ui_core_edit_t{}, 0),
        popup: ui_popup_state_new(),
        element_sets: vec<ui_element_set_t>.alloc(&ac.heap, ui_element_set_t{}, 0),
        looks: vec<look_t>.alloc(&ac.heap, look_t{}, 0),
        theme_scopes: vec<context_theme_scope_t>.alloc(&ac.heap, context_theme_scope_t{}, 0),
        node_scopes: vec<u32>.alloc(&ac.heap, 0 as u32, 0),
        springs: vec<ui_spring_value_t>.alloc(&ac.heap, ui_spring_value_t{}, 0),
    }
    // Context::new: the theme kept at a text scale of 1, for both appearances.
    u.ctx.settings = context_theme_state_new(theme_in)
    u.theme = u.ctx.settings.theme
    return u
}

// Ui::set_locale: the framework's own text, effective immediately. The context keeps it
// (settings.rs); `self.locale` is the copy the widgets read, as `self.theme` is.
pub fn ui_core_t.set_locale(*self, locale_t loc):void {
    self.ctx.set_locale(loc)
    self.locale = loc
}

// Ui::set_language: switches the installed translations to the language that best matches
// `tag`, and the framework's text with them; whether one matched.
pub fn ui_core_t.set_language(*self, string tag):bool {
    var found = i18n_set_language(tag)
    var locale = i18n_current_locale()
    if locale.some { self.set_locale(locale.locale) }
    return found
}

// The image data of an image element, the rich paragraph of a rich one.
pub fn ui_core_t.image_of(*self, ptr<ui_core_content_t> el):ptr<ui_core_image_content_t> {
    return &self.images[el.payload as int]
}

pub fn ui_core_t.rich_of(*self, ptr<ui_core_content_t> el):ptr<ui_core_rich_content_t> {
    return &self.riches[el.payload as int]
}

pub fn ui_core_t.deinit(*self):void {
    self.tree.nodes.deinit()
    self.tree.open_stack.deinit()
    self.tree.drawn.deinit()
    self.tree.floats.deinit()
    self.tree.grid_weights.deinit()
    self.element_sets.deinit()
    self.looks.deinit()
    self.popup.deinit()
    self.tree.how.deinit()
    self.tree.written.deinit()
    self.elements.deinit()
    self.images.deinit()
    self.riches.deinit()
    self.draw_cmds.deinit()
    ui_painter_free_paths(&self.draw_paths)
    self.image_cache.deinit()
    self.strings.deinit()
    self.widgets.deinit()
    self.passive.deinit()
    self.focusables.deinit()
    self.tab_skipped.deinit()
    self.keys.deinit()
    self.warned.deinit()
    self.free_local_boxes(self.locals.len())
    self.locals.deinit()
    self.local_index.deinit()
    self.scopes.deinit()
    self.published.deinit()
    self.scroll_areas.deinit()
    self.followers.deinit()
    self.layout_clips.deinit()
    self.layout_clips_px.deinit()
    self.focus_held.deinit()
    self.anims.deinit()
    self.anim_index.deinit()
    self.theme_scopes.deinit()
    self.node_scopes.deinit()
    self.springs.deinit()
    self.text_lines.deinit()
    self.runs.deinit()
    self.links.deinit()
    self.pieces.deinit()
    self.line_order.deinit()
    self.before.deinit()
    self.aside.deinit()
    self.painted_offsets.deinit()
    self.spans.deinit()
    self.labels.deinit()
    self.cuts.deinit()
    self.free_edits()
}

fn ui_core_t.reset_inherited(*self):void {
    self.single_line = false
    self.disabled = false
    self.disabled_by_parent = false
    self.invalid = false
    self.has_form = false
    self.has_text_color = false
    self.has_text_size = false
    self.has_line_height = false
    self.tabular_nums = false
    self.has_font_weight = false
    self.has_font_italic = false
    self.has_font_kind = false
}

fn frame_vec_clear<T>(ptr<vec<T>> values):void {
    var header = values as anyptr as ptr<vec_t>
    header.length = 0
}

fn frame_vec_append_zero<T>(ptr<vec<T>> values):ptr<T> {
    var slot = frame_vec_append_raw(values)
    libc.memset(slot as anyptr, 0, @sizeof(T))
    return slot
}

// One more element whose bytes the caller writes in full.
fn frame_vec_append_raw<T>(ptr<vec<T>> values):ptr<T> {
    var header = values as anyptr as ptr<vec_t>
    if header.length == header.capacity { (*values).grow() }
    var slot = (header.data as int + header.length * @sizeof(T)) as anyptr
    header.length += 1
    return slot as ptr<T>
}

fn frame_vec_truncate<T>(ptr<vec<T>> values, int count):void {
    var header = values as anyptr as ptr<vec_t>
    if count < header.length { header.length = count }
}

fn frame_vec_overwrite<T>(ptr<vec<T>> destination, int count):anyptr {
    var header = destination as anyptr as ptr<vec_t>
    header.length = 0
    for header.capacity < count {
        (*destination).grow()
    }
    header.length = count
    return header.data
}

fn frame_vec_copy<T>(ptr<vec<T>> destination, vec<T> source):void {
    var count = source.len()
    var data = frame_vec_overwrite(destination, count)
    if count > 0 { libc.memmove(data, &source[0] as anyptr, (count * @sizeof(T)) as u64) }
}

fn ui_core_t.clear_build(*self):void {
    self.turn_tree()
    self.tree.clear()
    self.selected = 0
    frame_vec_clear(&self.elements)
    frame_vec_clear(&self.images)
    frame_vec_clear(&self.riches)
    frame_vec_clear(&self.draw_cmds)
    self.draw_paths.clear()
    frame_vec_clear(&self.text_lines)
    frame_vec_clear(&self.runs)
    frame_vec_clear(&self.links)
    frame_vec_clear(&self.pieces)
    self.ctx.text_inputs.clear_build()
    var arena = &self.strings as anyptr as ptr<vec_t>
    arena.length = 0
    var first = arena.data as ptr<u8>
    *first = 0
    frame_vec_clear(&self.widgets)
    frame_vec_clear(&self.passive)
    frame_vec_clear(&self.ctx.selectables)
    frame_vec_clear(&self.focusables)
    frame_vec_clear(&self.tab_skipped)
    frame_vec_clear(&self.keys)
    frame_vec_clear(&self.scroll_areas)
    frame_vec_clear(&self.followers)
    frame_vec_clear(&self.element_sets)
    frame_vec_clear(&self.looks)
    self.places_changed()
    self.scope_len = 0
    self.anims_next = 0
    self.ctx.rects_next = 0
    self.inert = false
    self.popup.clear_build()
    self.parent = id_root()
    self.counts_used = 0
    self.reset_inherited()
}

// Copy the context pass's hover/press/click/focus snapshot into the fields
// Ui::respond reads. This is the bridge from Context to the Ui layer: the
// full context owns input distribution and hit testing; Ui reads its result.
fn ui_core_t.sync_context_state(*self):void {
    var it = ui_core_interaction_t{}
    var h = self.ctx.hovered()
    if h[0] { it.hovered = ui_core_opt_id_t{has: true, id: h[1]} }
    var hd = self.ctx.hovered_decoration()
    if hd[0] { it.hovered_decoration = ui_core_opt_id_t{has: true, id: hd[1]} }
    if self.ctx.has_active { it.active = ui_core_opt_id_t{has: true, id: self.ctx.active} }
    if self.ctx.has_touched { it.touched = ui_core_opt_id_t{has: true, id: self.ctx.touched} }
    if self.ctx.has_clicked { it.clicked = ui_core_opt_id_t{has: true, id: self.ctx.clicked} }
    if self.ctx.has_press_started { it.press_started = ui_core_opt_id_t{has: true, id: self.ctx.press_started} }
    if self.ctx.has_released { it.released = ui_core_opt_id_t{has: true, id: self.ctx.released} }
    if self.ctx.has_secondary { it.secondary = ui_core_opt_id_t{has: true, id: self.ctx.secondary} }
    if self.ctx.has_middle_clicked { it.middle_clicked = ui_core_opt_id_t{has: true, id: self.ctx.middle_clicked} }
    if self.ctx.focus.focus_set { it.focus = ui_core_opt_id_t{has: true, id: self.ctx.focus.focus} }
    it.clicks = self.ctx.clicks
    self.interaction = it
    frame_vec_clear(&self.focus_held)
    var i = 0
    for i < self.ctx.focus_held.len() {
        self.focus_held.push(self.ctx.focus_held[i])
        i += 1
    }
}

// Frame/pass lifecycle wrapper around context_core: call before begin_build,
// then end_frame after end_build. The caller still calls ctx.finish_output()
// to collect output and clear per-frame input.
pub fn ui_core_t.begin_frame(*self, f64 now):void {
    // Context::theme: scroll motion follows the theme's motion and its scroll effect.
    self.ctx.scroll_motion = self.theme.motion_enabled(MOTION_EFFECT_SCROLL)
    self.ctx.begin_frame(now)
    var size = self.logical_size()
    self.ctx.drag_begin(size[0], size[1])
    self.ctx.begin_pass()
    self.ctx.begin_build()
}

pub fn ui_core_t.end_frame(*self):void {
    self.ctx.apply_focus_requests()
    self.ctx.end_build()
    self.ctx.end_pass()
    self.ctx.end_frame()
}

// Context::build's per-pass reset plus root declaration and Ui::new state.
// The root node stays open while the app declares its UI; end_build closes it.
pub fn ui_core_t.begin_build(*self, f32 width, f32 height):u32 {
    self.frame += 1
    self.labels.begin(self.frame)
    self.clear_build()
    self.subtree_factor = 1.0
    frame_vec_clear(&self.subtree_totals)
    self.sync_context_state()
    // Context::build: the app's theme, also after a build left within a scoped theme.
    frame_vec_clear(&self.theme_scopes)
    self.theme_depth = 0
    self.theme = self.ctx.settings.theme
    // Rust's Ui reads the context's locale; this copy is refreshed only after it changed.
    if self.locale_seen != self.ctx.settings.locale_changes {
        self.locale = self.ctx.settings.locale
        self.locale_seen = self.ctx.settings.locale_changes
    }
    var root_style = style_column()
    root_style.width = sizing_fixed(width)
    root_style.height = sizing_fixed(height)
    // Context::build: the root keeps the window's insets clear (Context::set_insets).
    root_style.padding = self.ctx.window_state.insets
    self.start_slots()
    // Virtual lists ask the root for its size.
    var root = self.open_box(&root_style, true)
    self.tree.how[root] = SLOT_OTHER
    return root
}

// Context::locals.retain(seen == frame): a value not declared this frame goes (Drop frees a
// boxed one). The index is built again only when something went.
fn ui_core_t.prune_locals(*self):void {
    var n = self.locals.len()
    var kept = 0
    var i = 0
    for i < n {
        if self.locals[i].seen == self.frame {
            if kept != i { self.locals[kept] = self.locals[i] }
            kept += 1
        } else {
            self.locals[i].free_box()
        }
        i += 1
    }
    if kept == n { return }
    frame_vec_truncate(&self.locals, kept)
    self.local_index.clear()
    i = 0
    for i < kept {
        self.local_index.insert(self.locals[i].id, i)
        i += 1
    }
}

fn ui_core_t.free_local_boxes(*self, int n):void {
    var i = 0
    for i < n {
        self.locals[i].free_box()
        i += 1
    }
}

// Finishes the build: all scopes must be closed, the root is closed, locals
// not declared this frame are pruned (Context::end_pass's retain), and the
// element/node parallel arrays must agree.
pub fn ui_core_t.end_build(*self):bool {
    if self.scope_len != 0 { return false }
    if self.tree.open_len != 1 { return false }
    // Context::build: Ui::new(self, renderer).touch_selection() and .text_menu() after the app's
    // build.
    self.touch_selection()
    self.text_menu()
    self.tree.close()
    self.prune_locals()
    self.prune_edits()
    self.ctx.text_inputs.retain(self.ctx.frames, self.ctx.focus.focus_set, self.ctx.focus.focus)
    self.ctx.retain_toggles(self.frame)
    self.scope_nodes()
    return self.elements.len() == self.tree.nodes.len()
}

// Context::after_layout: the nearest scroll area around `node` on its layer that scrolls the same
// way (the scroll_nodes of the areas, which exist only with more than one area).
fn ui_core_t.scroll_parent(*self, u32 node, bool horizontal, vec<u32> layers):(bool, u64) {
    var areas = self.scroll_areas.len()
    if areas <= 1 { return (false, 0) }
    var layer = layers[node as int]
    var at = self.tree.nodes[node].parent
    for at != layout_none() && layers[at as int] == layer {
        var j = 0
        for j < areas {
            var other = &self.scroll_areas[j]
            if other.node == at && other.horizontal == horizontal { return (true, other.id) }
            j += 1
        }
        at = self.tree.nodes[at].parent
    }
    return (false, 0)
}

// Run the layout tree over a finished build. Returns false before a valid
// build (open scopes, still-open root or element/node count mismatch).
fn ui_core_t.apply_scroll_offsets(*self, f32 scale):void {
    var sc = scale
    if sc <= 0.0 { sc = 1.0 }
    // Ui::effective_scale where each area was built, under Container::scale.
    var has_transforms = self.tree.child_transforms.len() > 0
    var i = 0
    for i < self.scroll_areas.len() {
        var a = self.scroll_areas[i]
        var st = self.ctx.scroll_state_of(a.id)
        var asc = sc
        if has_transforms { asc = sc * self.subtree_scale_at(a.node) }
        var px = context_scroll_px(st.metrics().offset, asc)
        if a.horizontal {
            self.tree.nodes[a.node].scroll_x = px
        } else {
            self.tree.nodes[a.node].scroll_y = px
        }
        i += 1
    }
    // A header follows its rows across.
    i = 0
    for i < self.followers.len() {
        var f = self.followers[i]
        var across = self.ctx.scroll_state_of(context_across(f.id))
        var fsc = sc
        if has_transforms { fsc = sc * self.subtree_scale_at(f.node) }
        self.tree.nodes[f.node].scroll_x = context_scroll_px(across.metrics().offset, fsc)
        i += 1
    }
}

pub fn ui_core_t.layout(*self, f32 scale):bool {
    var ok = false
    if self.tree.open_len == 0 && self.elements.len() == self.tree.nodes.len() && self.tree.nodes.len() > 0 {
        var sc = scale
        if sc <= 0.0 { sc = 1.0 }
        if self.reuse_layout(sc) { return true }
        self.spans_ready = false
        self.layout_scale = sc
        self.apply_scroll_offsets(sc)
        self.tree.layout_widths()
        self.wrap_texts()
        self.tree.layout_heights(sc)
        self.places_changed()
        ok = true
    }
    return ok
}

// Each node's ancestor clip, in layout-tree order (parent before child).
pub fn ui_core_t.node_clips(*self):vec<render.rect_t> {
    var clips = vec<render.rect_t>.alloc(&ac.heap, render.rect_t{}, 0)
    self.compute_clips(&clips)
    return clips
}

fn ui_core_t.compute_clips(*self, ptr<vec<render.rect_t>> clips):void {
    var n = self.tree.nodes.len()
    frame_vec_overwrite(clips, n)
    frame_vec_overwrite(&self.layout_clips_px, n)
    if n == 0 { return }
    var all = render.rect_new(0.0, 0.0, 3.4028235e38 as f32, 3.4028235e38 as f32)
    var unbounded = render.irect_t{x1: 2147483647, y1: 2147483647}
    var none = 4294967295 as u32
    var drawn_len = self.tree.drawn.len()
    var nodes_ptr = &self.tree.nodes[0] as anyptr
    var clips_ptr = &(*clips)[0] as anyptr
    var px_ptr = &self.layout_clips_px[0] as anyptr
    var i = 0
    for i < n {
        i = compute_clips_span_asm(nodes_ptr, clips_ptr, px_ptr, i, n)
        if i >= n { break }
        var node = &self.tree.nodes[i]
        var parent_clip = all
        var physical = unbounded
        if node.parent != none {
            parent_clip = (*clips)[node.parent as int]
            physical = self.layout_clips_px[node.parent as int]
        }
        // Floating layers escape their declaration parent's clip and clip to
        // the window (Context::after_layout's float branch).
        if node.has_float {
            parent_clip = self.tree.nodes[0].rect
            physical = ui_clip_pixels(parent_clip, self.layout_scale)
        }
        if node.style.clip || node.pairs == PAIR_LIST_STACKED || node.pairs == PAIR_LIST_UNSTACKED {
            if i < self.tree.transforms.len() && !self.tree.transforms[i].is_identity() {
                // Under a transform it clips where it is in the window.
                var clipped = self.transformed_clip(i, parent_clip, physical)
                self.layout_clips_px[i] = clipped[1]
                (*clips)[i] = clipped[0]
                i += 1
                continue
            }
            var local = node.rect
            var position = layout_drawn_t{}
            if i < drawn_len {
                position = self.tree.drawn[i]
                local.x = position.x
                local.y = position.y
            }
            var bounds = ui_clip_pixels(local, self.layout_scale).translate(position.shift_x, position.shift_y)
            if !node.style.clip { bounds.y0 = physical.y0; bounds.y1 = physical.y1 }
            physical = physical.intersect(bounds)
        }
        self.layout_clips_px[i] = physical
        (*clips)[i] = node.clip_rect(parent_clip)
        i += 1
    }
}

fn ui_clip_pixels(render.rect_t rect, f32 scale):render.irect_t {
    var bounds = paint_clip_pixels(rect, scale)
    return render.irect_t{x0: bounds[0], y0: bounds[1], x1: bounds[2], y1: bounds[3]}
}

// Per-node z layer, as Context::after_layout gives it: 0 for base content; each float node, in
// preorder, opens the next layer for its subtree, and Context::layer_parents records the layer
// it was declared in. The tree lists its floats, so only their subtrees are written.
pub fn ui_core_t.node_layers(*self):vec<u32> {
    var layers = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    self.compute_layers(&layers)
    return layers
}

fn ui_core_t.compute_layers(*self, ptr<vec<u32>> layers):void {
    var n = self.tree.nodes.len()
    var data = frame_vec_overwrite(layers, n)
    if n > 0 { libc.memset(data, 0, (n * @sizeof(u32)) as u64) }
    frame_vec_clear(&self.ctx.layer_parents)
    self.ctx.layer_parents.push(0 as u16)
    var top = 0 as u32
    var i = 0
    for i < self.tree.floats.len() {
        var f = self.tree.floats[i] as int
        top += 1
        var parent = self.tree.nodes[f].parent
        var outer = 0 as u32
        if parent != layout_none() { outer = (*layers)[parent as int] }
        self.ctx.layer_parents.push(outer as u16)
        var end = self.tree.nodes[f].end as int
        if end > n || end < f { end = n }
        // The vector fill of render/asm.x: a float's subtree is one run of nodes.
        render.fill_u32(&(*layers)[f] as anyptr, end - f, top)
        i += 1
    }
}

// Where the widgets of this build are and can be hit, and the rects of what else has one. Under Container::scale /
// translate rects are in the window, and the local ones are kept.
fn ui_core_t.publish_widgets(*self, bool has_transforms):void {
    var clips = self.layout_clips
    var layers = self.ctx.layers
    var has_links = self.links.len() > 0
    self.published.settled = true
    var pi = 0
    var i = 0
    for i < self.widgets.len() {
        var w = &self.widgets[i]
        if has_links {
            var links = self.link_hits(i, w.id, w.node)
            if links > 0 {
                // The paragraph's other links follow its first, which placed them all.
                i += links
                continue
            }
        }
        var local = self.tree.nodes[w.node].rect
        var full = local
        if has_transforms { full = self.publish_local(w.id, w.node, local) }
        var vis = clips[w.node as int].intersect(full)
        // A passive widget is laid out but never hit.
        if pi < self.passive.len() && self.passive[pi] == i {
            pi += 1
        } else {
            self.ctx.add_hit(w.id, vis, layers[w.node as int] as u16)
        }
        self.ctx.set_widget_rect(w.id, vis, full)
        // Canvas commands depend on the size known at build time.
        var drawn = &self.elements[w.node as int]
        if drawn.draw_sized && drawn.kind == UI_CORE_CONTENT_DRAWING && (drawn.draw_w != local.w || drawn.draw_h != local.h) {
            self.ctx.relayout = true
            self.published.settled = false
        }
        i += 1
    }
    i = 0
    for i < self.focusables.len() {
        var f = &self.focusables[i]
        // A link inside text has the rects of its pieces (link_rects), or none.
        if self.elements[f.node as int].kind == UI_CORE_CONTENT_RICH {
            self.ctx.rich_focus_nodes.push(f.node)
            i += 1
            continue
        }
        var full2 = self.tree.nodes[f.node].rect
        if has_transforms {
            if self.ctx.has_rect(f.id) { full2 = self.tree.transforms[f.node].rect(full2) } else { full2 = self.publish_local(f.id, f.node, full2) }
        }
        if !self.ctx.has_rect(f.id) {
            var vis2 = clips[f.node as int].intersect(full2)
            self.ctx.set_widget_rect(f.id, vis2, full2)
        }
        i += 1
    }
    i = 0
    for i < self.ctx.selectables.len() {
        var s = &self.ctx.selectables[i]
        if !self.ctx.has_rect(s.id) {
            var full3 = self.tree.nodes[s.node].rect
            if has_transforms { full3 = self.publish_local(s.id, s.node, full3) }
            var vis3 = clips[s.node as int].intersect(full3)
            self.ctx.set_widget_rect(s.id, vis3, full3)
        }
        i += 1
    }
    // A label that shows a tooltip is hovered by its rect, unless something else already has one.
    i = 0
    for i < self.ctx.tooltip_labels.len() {
        var tl = &self.ctx.tooltip_labels[i]
        var ti = tl.node as int
        if !self.ctx.has_rect(tl.id) && self.ctx.opacity_of_node(tl.node) > 0.0 {
            var full4 = self.tree.window_rect(ti)
            var vis4 = clips[ti].intersect(full4)
            self.ctx.set_widget_rect(tl.id, vis4, full4)
        }
        i += 1
    }
}

// Context::after_layout's geometry publication for this Ui:
//  - clears the context layout snapshot,
//  - publishes each node's layer and cumulative opacity,
//  - registers a hit and visible/full rect for every widget,
//  - records full rects for focusables/selectables and saves Response rects,
//  - runs retain_after_layout and the focus flow.
// Call after layout (layout_and_publish does both).
pub fn ui_core_t.publish_layout(*self):void {
    var n = self.tree.nodes.len()
    if n == 0 { return }
    // Context::after_layout: a container's available width that changed builds again.
    self.available_after_layout()
    // A layout taken over has the layers and opacities it had, and unless what clips has scrolled the clips too.
    var same = self.tree_reused && self.clips_of_before && self.layout_clips.len() == n && self.layout_clips_px.len() == n && self.ctx.layers.len() == n && self.ctx.opacities.len() == n
    self.same_places = false
    if same {
        var still = !self.scrolled_since()
        self.same_places = still && self.clips_as_painted
        if !self.same_places && !self.clips_keep() { self.compute_clips(&self.layout_clips) }
    } else {
        self.ctx.clear_layout_snapshot()
        self.compute_clips(&self.layout_clips)
        self.compute_layers(&self.ctx.layers)
        self.compute_opacities(&self.ctx.opacities)
        self.clips_stay = 0
    }
    self.clips_of_tree = true
    var clips = self.layout_clips
    var layers = self.ctx.layers
    var has_transforms = self.tree.transforms.len() == n
    // With nothing moved the same widgets have the rects they had.
    var ids = same && self.published.is_for(self)
    var stay = self.same_places && ids
    // Which widget is under a decoration is a matter of the tree and its layers alone.
    self.ctx.press_through_stays = ids && id_nodes_same(self.published.decorations, self.ctx.decorations)
    if stay {
        self.ctx.clear_scroll_hits()
    } else {
        if same { self.ctx.clear_layout_rects() }
        self.publish_widgets(has_transforms)
        self.published.keep(self)
    }
    // Context::measure_rows, before the scroll areas are settled.
    self.measure_rows()
    var i = 0
    for i < self.scroll_areas.len() {
        var a = self.scroll_areas[i]
        var snode = &self.tree.nodes[a.node]
        var pad = snode.style.padding
        var viewport = snode.rect.h - pad.top - pad.bottom
        var extent = snode.extent_h
        if a.horizontal {
            viewport = snode.rect.w - pad.left - pad.right
            extent = snode.extent_w
        }
        if viewport < 0.0 { viewport = 0.0 }
        if extent < viewport + 0.01 {
            if extent > viewport { extent = viewport }
        }
        var sframe = snode.rect
        var swindow = sframe
        var st_scale = self.layout_scale
        if has_transforms {
            var st = self.tree.transforms[a.node]
            swindow = st.rect(sframe)
            st_scale = st_scale * st.scale
            if !st.is_identity() { self.ctx.keep_local_rect(a.id, sframe, st) }
            self.ctx.scroll_transform = st
        }
        var svisible = clips[a.node as int].intersect(swindow)
        var sclip = svisible.intersect(self.tree.nodes[0].rect)
        // A header and the area under it are one place to the wheel and touch.
        var fi = 0
        for fi < self.followers.len() {
            var f = self.followers[fi]
            if f.id == a.id || context_across(f.id) == a.id {
                var head = clips[f.node as int].intersect(self.tree.window_rect(f.node as int))
                if head.w > 0.0 && head.h > 0.0 {
                    var bottom = svisible.bottom()
                    if head.bottom() > bottom { bottom = head.bottom() }
                    svisible = render.rect_new(head.x, head.y, head.w, bottom - head.y)
                }
                break
            }
            fi += 1
        }
        // The pixel offset this layout drew it at; one that moves asks for another pass.
        var drawn = snode.scroll_y
        if a.horizontal { drawn = snode.scroll_x }
        var parent = self.scroll_parent(a.node, a.horizontal, layers)
        self.ctx.layout_scroll_drawn(a.id, viewport, extent, sframe, sclip, a.horizontal, drawn, st_scale, parent[0], parent[1])
        if !self.ctx.has_rect(a.id) {
            self.ctx.set_widget_rect(a.id, sclip, swindow)
        }
        self.ctx.add_scroll_hit(a.id, svisible, layers[a.node as int] as u16, a.horizontal)
        i += 1
    }
    if has_transforms { self.ctx.scroll_transform = layout_transform_identity() }
    self.settle_snaps()
    self.ctx.retain_lists()
    self.publish_culled(clips)
    if self.links.len() > 0 { self.link_rects() }
    self.ctx.rects_part()
    self.drop_focus_from_cut_links()
    self.layout_published = true
    self.popup_after_layout()
    self.ctx.retain_after_layout()
    self.ctx.run_focus_flow()
    self.prune_anims()
    self.prune_springs()
    self.painted_back()
}

pub fn ui_core_t.layout_and_publish(*self, f32 scale):bool {
    var ok = self.layout(scale)
    if ok {
        self.publish_layout()
        self.show_input_lines()
        // Context::pass after after_layout.
        self.context_select_text()
        self.show_selection()
        self.ctx.touch_end_pass()
    }
    return ok
}

// Scroll area queries and requests, backed by context_core's ScrollState.
// Ui::scroll_metrics: the offset, viewport and extent of a laid-out area, or (false, ..).
pub fn ui_core_t.scroll_metrics(*self, u64 area):(bool, scroll_metrics_t) {
    return self.scroll_metrics_of(area)
}
// Ui::scroll_offset: how far the area is scrolled, clamped to its content; 0 for one not known.
pub fn ui_core_t.scroll_offset(*self, u64 area):f32 {
    return self.scroll_offset_of(area)
}
pub fn ui_core_t.scroll_to(*self, u64 area, f32 offset):void {
    self.ctx.request_scroll_offset(area, offset)
}
pub fn ui_core_t.scroll_by(*self, u64 area, f32 delta):void {
    var cur = self.ctx.scroll_offset(area)
    self.ctx.request_scroll_offset(area, cur + delta)
}
// Ui::scroll_to_end: drops an offset asked for the area, and asks for its end once. The layout of
// this pass takes it, and lays out again only if it moves.
pub fn ui_core_t.scroll_to_end(*self, u64 area):void {
    var requests = &self.ctx.offset_requests
    var kept = 0
    var i = 0
    var n = requests.len()
    for i < n {
        if (*requests)[i].id != area {
            if kept != i { (*requests)[kept] = (*requests)[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(requests, kept)
    var ends = &self.ctx.end_requests
    i = 0
    n = ends.len()
    for i < n {
        if (*ends)[i] == area { return }
        i += 1
    }
    self.ctx.request_scroll_end(area)
}

// The nodes or their places are others from here on: what was published for them no longer holds.
fn ui_core_t.places_changed(*self):void {
    self.layout_published = false
}

fn ui_core_t.compute_opacities(*self, ptr<vec<f32>> opacities):void {
    var n = self.tree.nodes.len()
    frame_vec_overwrite(opacities, n)
    if n == 0 { return }
    compute_opacities_asm(&self.tree.nodes[0] as anyptr, &(*opacities)[0] as anyptr, n)
}

// ---------------------------------------------------------------------------
// Id counting
// ---------------------------------------------------------------------------

pub fn ui_core_t.peek_id(*self, int kind):u64 {
    return ui_core_with_kind_count(self.parent, kind, self.count_of(kind))
}

pub fn ui_core_t.next_id(*self, int kind):u64 {
    var bit = (1 as u32) << (kind as u32)
    var count = 0 as u32
    var counts = self.counts_now()
    if (self.counts_used & bit) != 0 as u32 { count = counts[kind] }
    self.counts_used = self.counts_used | bit
    counts[kind] = count + 1
    var id = ui_core_with_kind_count(self.parent, kind, count)
    return id
}

// How many widgets of `kind` the scope of the moment has declared.
pub fn ui_core_t.count_of(*self, int kind):u32 {
    if (self.counts_used & (1 as u32) << (kind as u32)) == 0 as u32 { return 0 }
    return self.counts_now()[kind]
}

// The counts of the innermost scope.
fn ui_core_t.counts_now(*self):ptr<[u32; 27]> {
    if self.scope_len == 0 { return &self.counts }
    return &self.scopes[self.scope_len - 1].counts
}

pub fn ui_core_t.within(*self, u64 id, int widgets_from, ui_core_opt_id_t target):bool {
    if !target.has { return false }
    if target.id == id { return true }
    var i = widgets_from
    for i < self.widgets.len() {
        if self.widgets[i].id == target.id { return true }
        i += 1
    }
    return false
}

// ---------------------------------------------------------------------------
// Scope stack (nested / key / container)
// ---------------------------------------------------------------------------

fn ui_core_t.push_scope(*self, u64 id, int kind):void {
    if self.scope_len == self.scopes.len() { self.scopes.push(ui_core_scope_t{}) }
    var s = &self.scopes[self.scope_len]
    s.kind = kind
    s.id = id
    s.parent = self.parent
    s.outer_counts_used = self.counts_used
    s.inherited = *self.inherited()
    self.scope_len += 1
    self.parent = id
    self.counts_used = 0
}

fn ui_core_t.inherited(*self):ptr<[u64; 8]> {
    return &self.disabled as anyptr as ptr<[u64; 8]>
}

fn ui_core_t.restore_inherited(*self, ptr<ui_core_scope_t> s):void {
    *self.inherited() = s.inherited
}

fn ui_core_t.pop_scope(*self):void {
    if self.scope_len == 0 { return }
    self.scope_len -= 1
    var s = &self.scopes[self.scope_len]
    self.parent = s.parent
    self.counts_used = s.outer_counts_used
    self.restore_inherited(s)
}

// Ui::nested: saves (parent, counts), switches to `id` with zero counts.
pub fn ui_core_t.nested_enter(*self, u64 id):void {
    self.push_scope( id, UI_CORE_SCOPE_NESTED)
}

pub fn ui_core_t.nested_leave(*self):void {
    self.pop_scope()
}

// Context::check_key: duplicate keys are only reported by a debug build of
// CPUI (cfg!(debug_assertions)); a release build, which this matches, does
// nothing.
pub fn ui_core_t.check_key(*self, u64 key_id):bool {
    return true
}

// Ui::key: id = parent.with(("key", key)), duplicate check, nested scope.
pub fn ui_core_t.key_enter(*self, u64 key):u64 {
    var id = ui_core_key_id_u64(self.parent, key)
    self.check_key( id)
    self.push_scope( id, UI_CORE_SCOPE_KEY)
    return id
}

pub fn ui_core_t.key_enter_str(*self, string key):u64 {
    var id = ui_core_key_id_str(self.parent, key)
    self.check_key( id)
    self.push_scope( id, UI_CORE_SCOPE_KEY)
    return id
}

pub fn ui_core_t.key_leave(*self):void {
    self.pop_scope()
}

pub fn ui_core_t.key(*self, u64 key, fn(ptr<ui_core_t>):void body):void {
    self.key_enter(key)
    body(self)
    self.key_leave()
}

pub fn ui_core_t.key_str(*self, string key, fn(ptr<ui_core_t>):void body):void {
    self.key_enter_str(key)
    body(self)
    self.key_leave()
}

// ---------------------------------------------------------------------------
// Ui::local / local_mut (typed subset: i64 and f32)
// ---------------------------------------------------------------------------

// A frame asks for its locals in the order of the frame before: the one after the last found comes first.
fn ui_core_t.local_find(*self, u64 id):int {
    return self.local_index.find(id)
}

// Context::locals.entry(id).or_insert(..): the slot of `id`, seen this frame.
fn ui_core_t.local_slot(*self, u64 id):ptr<ui_core_local_t> {
    var at = self.local_index.find(id)
    if at < 0 {
        at = self.locals.len()
        self.local_index.insert(id, at)
        self.locals.push(ui_core_local_t{id: id, tag: -1, drop: ui_core_local_no_drop})
    }
    var slot = &self.locals[at]
    slot.seen = self.frame
    return slot
}

fn ui_core_t.local_begin_i64(*self, u64 id, i64 init):i64 {
    var at = self.local_find( id)
    if at >= 0 {
        self.locals[at].seen = self.frame
        if self.locals[at].tag == UI_CORE_LOCAL_TAG_I64 { return self.locals[at].ivalue }
        self.locals[at].tag = UI_CORE_LOCAL_TAG_I64
        self.locals[at].ivalue = init
        self.locals[at].fvalue = 0.0
        return init
    }
    self.local_index.insert(id, self.locals.len())
    self.locals.push(ui_core_local_t{id: id, tag: UI_CORE_LOCAL_TAG_I64, ivalue: init, fvalue: 0.0, seen: self.frame, drop: ui_core_local_no_drop})
    return init
}

fn ui_core_t.local_begin_f32(*self, u64 id, f32 init):f32 {
    var at = self.local_find( id)
    if at >= 0 {
        self.locals[at].seen = self.frame
        if self.locals[at].tag == UI_CORE_LOCAL_TAG_F32 { return self.locals[at].fvalue }
        self.locals[at].tag = UI_CORE_LOCAL_TAG_F32
        self.locals[at].fvalue = init
        self.locals[at].ivalue = 0
        return init
    }
    self.local_index.insert(id, self.locals.len())
    self.locals.push(ui_core_local_t{id: id, tag: UI_CORE_LOCAL_TAG_F32, ivalue: 0, fvalue: init, seen: self.frame, drop: ui_core_local_no_drop})
    return init
}

// Local state under key, scoped to the current parent; value persists while
// declared each frame and is reset when its type changes (Any downcast).
pub fn ui_core_t.local_i64(*self, u64 key, i64 init):i64 {
    return self.local_begin_i64( ui_core_local_id_u64(self.parent, key), init)
}
pub fn ui_core_t.local_str_i64(*self, string key, i64 init):i64 {
    return self.local_begin_i64( ui_core_local_id_str(self.parent, key), init)
}
pub fn ui_core_t.local_f32(*self, u64 key, f32 init):f32 {
    return self.local_begin_f32( ui_core_local_id_u64(self.parent, key), init)
}
pub fn ui_core_t.local_str_f32(*self, string key, f32 init):f32 {
    return self.local_begin_f32( ui_core_local_id_str(self.parent, key), init)
}

pub fn ui_core_t.local_i64_set(*self, u64 key, i64 value):bool {
    var at = self.local_find( ui_core_local_id_u64(self.parent, key))
    if at < 0 { return false }
    if self.locals[at].tag != UI_CORE_LOCAL_TAG_I64 { return false }
    self.locals[at].ivalue = value
    self.locals[at].seen = self.frame
    return true
}
pub fn ui_core_t.local_str_i64_set(*self, string key, i64 value):bool {
    var at = self.local_find( ui_core_local_id_str(self.parent, key))
    if at < 0 { return false }
    if self.locals[at].tag != UI_CORE_LOCAL_TAG_I64 { return false }
    self.locals[at].ivalue = value
    self.locals[at].seen = self.frame
    return true
}
pub fn ui_core_t.local_f32_set(*self, u64 key, f32 value):bool {
    var at = self.local_find( ui_core_local_id_u64(self.parent, key))
    if at < 0 { return false }
    if self.locals[at].tag != UI_CORE_LOCAL_TAG_F32 { return false }
    self.locals[at].fvalue = value
    self.locals[at].seen = self.frame
    return true
}

// ---------------------------------------------------------------------------
// Context::edits: what a widget edits, such as the half-typed text of a number input
// ---------------------------------------------------------------------------

// edits.remove(&id): moves the kept text of `id` into `out`; false if there is none.
pub fn ui_core_t.edit_take(*self, u64 id, ptr<string> out):bool {
    var i = 0
    var n = self.edits.len()
    for i < n {
        if self.edits[i].id == id {
            *out = self.edits[i].text
            if i != n - 1 { self.edits[i] = self.edits[n - 1] }
            frame_vec_truncate(&self.edits, n - 1)
            return true
        }
        i += 1
    }
    return false
}

// edits.insert(id, (text, frame)): the store owns `text` from here.
pub fn ui_core_t.edit_put(*self, u64 id, string text):void {
    self.edits.push(ui_core_edit_t{id: id, text: text, seen: self.frame})
}

fn ui_core_edit_free(ptr<ui_core_edit_t> e):void {
    e.text.deinit()
}

// edits.retain(|_, (_, seen)| seen == frame), freeing what goes.
fn ui_core_t.prune_edits(*self):void {
    var kept = 0
    var i = 0
    for i < self.edits.len() {
        if self.edits[i].seen == self.frame {
            if kept != i { self.edits[kept] = self.edits[i] }
            kept += 1
        } else {
            ui_core_edit_free(&self.edits[i])
        }
        i += 1
    }
    frame_vec_truncate(&self.edits, kept)
}

fn ui_core_t.free_edits(*self):void {
    var i = 0
    for i < self.edits.len() {
        ui_core_edit_free(&self.edits[i])
        i += 1
    }
    self.edits.deinit()
}

// ---------------------------------------------------------------------------
// Node / element declaration (parallel arrays, Context::tree + elements)
// ---------------------------------------------------------------------------

// With `changes` the style of the node may still change.
fn ui_core_t.open_box(*self, ptr<style_t> style, bool changes):u32 {
    if changes { self.tree.late = true }
    if !self.tree.late && self.comparing() {
        if self.same_style(style, SLOT_BOX) {
            var same = self.skip_node(SLOT_BOX)
            self.tree.enter(same)
            return same
        }
        self.write_out()
    }
    var node = self.tree.open_style(style)
    self.tree.written_by(node, SLOT_BOX)
    var content = frame_vec_append_zero(&self.elements)
    content.kind = UI_CORE_CONTENT_BOX
    return node
}

// A box that is there also when it is the same as the painted one: the caller writes more of its node than its style,
// before the next node is opened.
fn ui_core_t.open_own(*self, ptr<style_t> style):u32 {
    var node = self.tree.open_style(style)
    var content = frame_vec_append_zero(&self.elements)
    content.kind = UI_CORE_CONTENT_BOX
    return node
}

// What the build decided about node `i`, which may be one that was only found to be the same.
fn ui_core_t.built_node(*self, u32 i):ptr<node_t> {
    if self.tree.skipping {
        var how = self.tree.how[i as int]
        if how != SLOT_OTHER && how != SLOT_LATE { return &self.before.nodes[i as int] }
    }
    return &self.tree.nodes[i as int]
}

// built_node for what the node shows.
fn ui_core_t.built_element(*self, u32 i):ptr<ui_core_content_t> {
    if self.tree.skipping {
        var how = self.tree.how[i as int]
        if how != SLOT_OTHER && how != SLOT_LATE { return &self.before.elements[i as int] }
    }
    return &self.elements[i as int]
}

// Ui::leaf of a box: open_box, its content size, closed.
fn ui_core_t.leaf_box(*self, ptr<style_t> style, f32 content_w, f32 content_h):u32 {
    if content_w == 0.0 && content_h == 0.0 {
        var plain = self.open_box(style, false)
        self.tree.close()
        return plain
    }
    var node = self.open_own(style)
    var n = &self.tree.nodes[node]
    n.content_w = content_w
    n.content_h = content_h
    self.tree.close()
    return node
}

// Ui::open and Ui::leaf of a box that shows nothing but its style.
fn ui_core_t.open_plain(*self, style_t style):u32 { return self.open_box(&style, false) }
fn ui_core_t.leaf_plain(*self, style_t style):u32 { return self.leaf_box(&style, 0.0, 0.0) }

pub fn ui_core_t.open(*self, style_t style, ui_core_content_t content):u32 {
    return self.open_at(&style, &content)
}

pub fn ui_core_t.leaf(*self, style_t style, f32 content_w, f32 content_h, ui_core_content_t content):u32 {
    return self.leaf_at(&style, content_w, content_h, &content)
}

// Ui::open and Ui::leaf of a style and content that are not copied on the way.
pub fn ui_core_t.open_at(*self, ptr<style_t> style, ptr<ui_core_content_t> content):u32 {
    var known = content.known()
    if !self.tree.late && self.comparing() {
        if known && self.same_leaf(style, 0.0, 0.0, content) {
            var same = self.skip_node(SLOT_LEAF)
            self.tree.enter(same)
            return same
        }
        self.write_out()
    }
    var node = self.tree.open_style(style)
    if known { self.tree.written_by(node, SLOT_LEAF) }
    self.elements.push(*content)
    return node
}

pub fn ui_core_t.leaf_at(*self, ptr<style_t> style, f32 content_w, f32 content_h, ptr<ui_core_content_t> content):u32 {
    var known = content.known()
    if !self.tree.late && self.comparing() {
        if known && self.same_leaf(style, content_w, content_h, content) { return self.skip_node(SLOT_LEAF) }
        self.write_out()
    }
    var node = self.tree.leaf(*style, content_w, content_h)
    if known { self.tree.written_by(node, SLOT_LEAF) }
    self.elements.push(*content)
    return node
}

// Whether the content and its node, as open and leaf write them, tell all that is drawn, and the layout leaves them so.
fn ui_core_content_t.known(*self):bool {
    if self.kind == UI_CORE_CONTENT_TEXT { return !self.wrap }
    return self.kind != UI_CORE_CONTENT_RICH && self.kind != UI_CORE_CONTENT_CUSTOM && self.kind != UI_CORE_CONTENT_INPUT
}

pub fn ui_core_t.elements_match(self):bool {
    return self.elements.len() == self.tree.nodes.len()
}

pub fn ui_core_t.widget_add(*self, u64 id, u32 node):void {
    self.widgets.push(ui_core_widget_t{id: id, node: node})
}

// Ui::widget: registers a widget, which the pointer passes through when `passive`.
pub fn ui_core_t.widget(*self, u64 id, u32 node, bool passive):void {
    if passive { self.passive.push(self.widgets.len()) }
    self.widgets.push(ui_core_widget_t{id: id, node: node})
}

pub fn ui_core_t.focus_order(*self, u64 id, u32 node):void {
    if !self.ctx.has_first_control {
        self.ctx.has_first_control = true
        self.ctx.first_control = id
    }
    if !self.disabled {
        self.focusables.push(ui_core_widget_t{id: id, node: node})
        self.ctx.add_focusable(id, node, true)
    }
}

// Ui::interactive: a live widget takes pointer hits, and every widget
// registers its Tab stop through focus_order.
pub fn ui_core_t.interactive(*self, u64 id, u32 node):void {
    if !self.disabled { self.widget_add(id, node) }
    self.focus_order(id, node)
}

// A laid-out rect for `id`, as publish_layout records it for a widget.
pub fn ui_core_t.set_rect(*self, u64 id, render.rect_t rect):void {
    self.ctx.set_widget_rect(id, rect, rect)
}

// Context::full_rect_of: the rect the last layout gave `id`.
pub fn ui_core_t.rect_of(*self, u64 id):(bool, render.rect_t) {
    return self.ctx.full_rect_of(id)
}

pub fn ui_core_t.focus_hold(*self, u64 id):void {
    self.focus_held.push(id)
}

pub fn ui_core_t.is_focus_held(*self, u64 id):bool {
    var i = 0
    for i < self.focus_held.len() {
        if self.focus_held[i] == id { return true }
        i += 1
    }
    return false
}

// ---------------------------------------------------------------------------
// Response construction (Ui::respond_with_focus)
// ---------------------------------------------------------------------------

// What respond does beside answering, for a widget nobody asks: a focused one holds the focus for this pass.
pub fn ui_core_t.claim(*self, u64 id, bool focusable):void {
    if focusable && self.ctx.focus.focus_set && self.ctx.focus.focus == id { self.ctx.hold_focus(id) }
}

pub fn ui_core_t.respond(*self, u64 id, bool focusable):ui_core_response_t {
    var ia = &self.interaction
    if !ia.names(id) && self.focus_held.len() == 0 && !(self.ctx.focus.focus_set && self.ctx.focus.focus == id) {
        // As most widgets: nothing happened to it.
        var quiet = ui_core_response_t{id: id}
        var known = self.ctx.rect_next(id)
        if known >= 0 { quiet.last_rect = self.ctx.rects[known].full }
        return quiet
    }
    // Each flag is worked out in a local and the response is written once at the end, so no flag
    // is stored and read back on the way.
    var live = !self.disabled && !self.inert
    // Ui::respond_with_focus: the focus as it is now, which a press or request earlier in this build may have moved;
    // a focused widget holds it for this pass.
    var focused = focusable && self.ctx.focus.focus_set && self.ctx.focus.focus == id
    if focused { self.ctx.hold_focus(id) }
    var clicked = live && ia.clicked.has && ia.clicked.id == id
    // Context::full_rect_of, read in place: a returned (bool, rect) goes through memory
    var last_rect = render.rect_t{}
    var at = self.ctx.rect_at(id)
    if at >= 0 { last_rect = self.ctx.rects[at].full }
    var hovered = live && ((ia.hovered.has && ia.hovered.id == id) || (ia.hovered_decoration.has && ia.hovered_decoration.id == id))
    var pressed = live && ((ia.active.has && ia.active.id == id) || (ia.touched.has && ia.touched.id == id))
    var clicks = 0 as u32
    if clicked {
        clicks = ia.clicks
        if clicks < 1 { clicks = 1 }
    }
    var press_started = live && ia.press_started.has && ia.press_started.id == id
    var secondary_clicked = live && ia.secondary.has && ia.secondary.id == id
    var middle_clicked = live && ia.middle_clicked.has && ia.middle_clicked.id == id
    var lost_focus = !focused && self.focus_held.len() > 0 && self.is_focus_held(id)
    var released = live && ia.released.has && ia.released.id == id
    return ui_core_response_t{
        id: id,
        last_rect: last_rect,
        hovered: hovered,
        pressed: pressed,
        clicked: clicked,
        press_started: press_started,
        clicks: clicks,
        secondary_clicked: secondary_clicked,
        middle_clicked: middle_clicked,
        focused: focused,
        lost_focus: lost_focus,
        released: released,
        ring: 0.0,
    }
}

// Ui::take_from_parts: gives a composite widget the keyboard, the pointer and the press that one of its parts has.
// Its parts start at `widgets` and `tab_stops` of this build's: the second thumb of a range slider is only the
// latter. A disabled one has none of them, though the keyboard may still rest on it. Called once the widget's own
// disabled state is undone, with its own `.disabled()`.
pub fn ui_core_t.take_from_parts(*self, ptr<ui_core_response_t> response, int widgets, int tab_stops, bool disabled):void {
    var live = !(disabled || self.disabled)
    var id = response.id
    // Kept apart from the parts, one of which may have the whole's id.
    var whole = ui_core_with_str(id, 'composite')
    var focus = ui_core_opt_id_t{has: self.ctx.focus.focus_set, id: self.ctx.focus.focus}
    var on_stop = false
    var i = tab_stops
    for i < self.focusables.len() {
        var stop = self.focusables[i].id
        if focus.has && focus.id == stop { on_stop = true }
        self.ctx.add_part(id, stop)
        i += 1
    }
    // The edit menu of a part is declared apart from it, at the end of the frame.
    var in_menu = self.popup.has_text_menu && self.within(id, widgets, ui_core_opt_id_t{has: true, id: self.popup.text_menu.target}) && self.is_focus_held(whole)
    var within = on_stop || self.within(id, widgets, focus)
    response.focused = live && (within || in_menu)
    response.lost_focus = !response.focused && self.is_focus_held(whole)
    response.released = response.released || (live && self.within(id, widgets, self.interaction.released))
    // For the pointer, only what lies in the widget's box: not its popup, declared with it.
    var area = response.last_rect
    response.hovered = response.hovered || self.part_inside(id, widgets, area, live, self.interaction.hovered)
    response.secondary_clicked = response.secondary_clicked || self.part_inside(id, widgets, area, live, self.interaction.secondary)
    response.middle_clicked = response.middle_clicked || self.part_inside(id, widgets, area, live, self.interaction.middle_clicked)
    if response.focused { self.ctx.hold_focus(whole) }
}

// Whether `target` is `id` or a part from index `widgets` whose center lies in `area`.
fn ui_core_t.part_inside(*self, u64 id, int widgets, render.rect_t area, bool live, ui_core_opt_id_t target):bool {
    if !live || !target.has { return false }
    var at = self.ctx.rect_at(target.id)
    if at < 0 { return false }
    var r = self.ctx.rects[at].full
    return area.contains(r.x + r.w / 2.0, r.y + r.h / 2.0) && self.within(id, widgets, target)
}

// Context::animate / animate_slower / animate_with / fade, backed by the
// existing context_transition_t Transition and the pass dt/frame_dt.
fn ui_core_anim_key(u64 id, int slot):u64 {
    return id_add(id, slot as u64)
}

// The entry of (id, slot), or -1: a lookup by key, as Context::anims is a HashMap. Entries pushed
// since the last lookup join the index first.
fn ui_core_t.anim_find(*self, u64 id, int slot):int {
    var n = self.anims.len()
    // Most are asked for in the order of the build before.
    var next = self.anims_next
    if next < n {
        var e = &self.anims[next]
        if e.id == id && e.slot == slot {
            self.anims_next = next + 1
            return next
        }
    }
    for self.anims_indexed < n {
        var e = &self.anims[self.anims_indexed]
        self.anims_slots = self.anims_slots | (1 as u64) << ((e.slot & 63) as u64)
        self.anim_index.insert(ui_core_anim_key(e.id, e.slot), self.anims_indexed)
        self.anims_indexed += 1
    }
    // Most effects are at rest, without an animation.
    if (self.anims_slots & (1 as u64) << ((slot & 63) as u64)) == 0 as u64 { return -1 }
    var at = self.anim_index.find(ui_core_anim_key(id, slot))
    if at < 0 { return -1 }
    if self.anims[at].id == id && self.anims[at].slot == slot {
        self.anims_next = at + 1
        return at
    }
    // Two pairs with one key: look through them all.
    var i = 0
    for i < n {
        var a = &self.anims[i]
        if a.id == id && a.slot == slot { return i }
        i += 1
    }
    return -1
}

// The entries moved: the index is built again on the next lookup.
fn ui_core_t.anims_moved(*self):void {
    self.anim_index.clear()
    self.anims_indexed = 0
    self.anims_slots = 0
}

// Removes the animation of (id, slot) in place, keeping the order of the rest.
fn ui_core_t.anim_remove(*self, u64 id, int slot):void {
    var n = self.anims.len()
    var kept = 0
    var i = 0
    for i < n {
        if !(self.anims[i].id == id && self.anims[i].slot == slot) {
            if kept != i { self.anims[kept] = self.anims[i] }
            kept += 1
        }
        i += 1
    }
    if kept == n { return }
    frame_vec_truncate(&self.anims, kept)
    self.anims_moved()
}

pub fn ui_core_t.animate_with(*self, u64 id, int slot, f32 target, motion_t motion):f32 {
    var seconds = 0.0 as f32
    if self.theme.motion > 0.0 { seconds = motion.seconds }
    return self.animate_seconds(id, slot, target, seconds, motion.easing)
}

// Context::animate_effect: as animate_with, still when the theme turns `effect` off.
pub fn ui_core_t.animate_effect(*self, u64 id, int slot, f32 target, motion_t motion, int effect):f32 {
    var seconds = 0.0 as f32
    if self.theme.motion_enabled(effect) { seconds = motion.seconds }
    return self.animate_seconds(id, slot, target, seconds, motion.easing)
}

fn ui_core_t.animate_seconds(*self, u64 id, int slot, f32 target, f32 seconds, easing_t easing):f32 {
    var frame = self.frame
    var at = self.anim_find(id, slot)
    if at < 0 {
        self.anims.push(ui_core_anim_t{id: id, slot: slot, tr: context_transition_at(target), seen: frame})
        at = self.anims.len() - 1
    }
    var anim = &self.anims[at]
    anim.seen = frame
    var dt = self.ctx.dt
    if anim.tr.to != target { dt = self.ctx.frame_dt }
    var shown = anim.tr.step_with(target, dt, seconds, easing)
    if shown != target { self.ctx.repaint = true }
    return shown
}

pub fn ui_core_t.animate_slower(*self, u64 id, int slot, f32 target, f32 factor):f32 {
    return self.animate_slower_effect(id, slot, target, factor, MOTION_EFFECT_FEEDBACK)
}

// Context::animate_slower_effect: over `factor` times the theme's motion, unless the theme turns
// `effect` off.
pub fn ui_core_t.animate_slower_effect(*self, u64 id, int slot, f32 target, f32 factor, int effect):f32 {
    var motion = motion_new(self.theme.motion * factor)
    return self.animate_effect(id, slot, target, motion, effect)
}

pub fn ui_core_t.animate(*self, u64 id, int slot, f32 target):f32 {
    return self.animate_slower(id, slot, target, 1.0)
}

pub fn ui_core_t.fade(*self, u64 id, int slot, bool on, f32 factor):f32 {
    return self.fade_effect(id, slot, on, factor, MOTION_EFFECT_FEEDBACK)
}

// Context::fade_effect: fades in and out over `factor` times the theme's motion, unless the
// theme turns `effect` off.
pub fn ui_core_t.fade_effect(*self, u64 id, int slot, bool on, f32 factor, int effect):f32 {
    var seconds = 0.0 as f32
    if self.theme.motion_enabled(effect) { seconds = self.theme.motion * factor }
    if self.anim_find(id, slot) < 0 {
        if !on { return 0.0 }
        // From 0, where it was at rest.
        self.anims.push(ui_core_anim_t{id: id, slot: slot, tr: context_transition_at(0.0), seen: self.frame})
    }
    var target = 0.0 as f32
    if on { target = 1.0 }
    var shown = self.animate_seconds(id, slot, target, seconds, easing_ease_out())
    if shown <= 0.0 { self.anim_remove(id, slot) }
    return shown
}

fn ui_core_t.prune_anims(*self):void {
    var kept = 0
    var i = 0
    for i < self.anims.len() {
        if self.anims[i].seen == self.frame {
            if kept != i { self.anims[kept] = self.anims[i] }
            kept += 1
        }
        i += 1
    }
    if kept == self.anims.len() { return }
    frame_vec_truncate(&self.anims, kept)
    self.anims_moved()
}

// Ui::take_focus / focus_state.
fn ui_core_t.focus_state(*self, u64 id, u64 keys):(bool, f32) {
    var focused = self.ctx.focus.focus_set && self.ctx.focus.focus == id
    if focused { self.ctx.claim_keys(keys) }
    var ring = self.fade(id, 255, focused && self.ctx.focus.focus_visible, 1.0)
    return (focused, ring)
}

fn ui_core_t.take_focus(*self, u64 id, u64 keys):(bool, f32) {
    if self.disabled || self.inert { return (false, 0.0) }
    if self.ctx.input.pressed && self.ctx.has_hot && self.ctx.hot == id {
        self.ctx.focus.focus_set = true
        self.ctx.focus.focus = id
        self.ctx.focus_claimed = true
        self.ctx.focus.focus_visible = false
    }
    return self.focus_state(id, keys)
}

// Ui::activated: Space or Enter on a focused widget.
pub fn ui_core_t.activated(*self, bool focused):bool {
    if !focused { return false }
    var i = 0
    var keys = self.ctx.input.widget_keys()
    for i < keys.len() {
        var k = keys[i]
        if k == KEY_SPACE || k == KEY_ENTER {
            self.ctx.has_keyboard_activation = self.ctx.focus.focus_set
            self.ctx.keyboard_activation = self.ctx.focus.focus
            return true
        }
        i += 1
    }
    return false
}

fn ui_core_keyset_of(int key):u64 {
    return (1 as u64) << (key as u64)
}

// ---------------------------------------------------------------------------
// Text (ui/text.rs)
// ---------------------------------------------------------------------------

// Context::push_text: append to the byte arena, returning Range<u32>.
pub fn ui_core_t.push_text(*self, string suffix):ui_core_range_t {
    var start = (&self.strings as anyptr as ptr<vec_t>).length
    self.write_bytes(suffix.ref(), suffix.len())
    return ui_core_range_t{start: start as u32, end: (&self.strings as anyptr as ptr<vec_t>).length as u32}
}

// Appends `n` bytes at `bytes` to Context::strings, as `write!(ctx.strings, ...)` does in Ui::push_text:
// formatted text goes straight into the arena, with no string of its own in between.
pub fn ui_core_t.write_bytes(*self, anyptr bytes, int n):void {
    var arena = &self.strings as anyptr as ptr<vec_t>
    var start = arena.length
    if n > 0 {
        var end = start + n
        if self.strings_stay {
            if end <= self.strings_painted && libc.memcmp((arena.data as int + start) as anyptr, bytes, n as u64) == 0 {
                arena.length = end
                return
            }
            self.part_strings()
        }
        var data = arena.data
        if end >= arena.capacity {
            var capacity = arena.capacity * 2
            if capacity < 128 { capacity = 128 }
            if capacity <= end { capacity = end + 1 }
            allocatable owner = (arena as anyptr as ptr<vec_header_t>).allocator
            data = owner.alloc(capacity)
            if start > 0 { libc.memmove(data, arena.data, start as u64) }
            arena.capacity = capacity
        }
        libc.memmove((data as int + start) as anyptr, bytes, n as u64)
        var terminator = (data as int + end) as anyptr as ptr<u8>
        *terminator = 0
        if data != arena.data {
            allocatable owner = (arena as anyptr as ptr<vec_header_t>).allocator
            owner.dealloc(arena.data)
            arena.data = data
        }
        arena.length = end
    }
}

// The `{}` of a string, written to Context::strings.
pub fn ui_core_t.write_str(*self, string s):void {
    self.write_bytes(s.ref(), s.len())
}

// The `{}` of an integer (Display: decimal, '-' before a negative), written to Context::strings.
pub fn ui_core_t.write_int(*self, int v):void {
    [u8; 24] digits = []
    var at = 24
    var n = v
    var negative = n < 0
    for true {
        at -= 1
        var d = n % 10
        if d < 0 { d = -d }
        digits[at] = (48 + d) as u8
        n = n / 10
        if n == 0 { break }
    }
    if negative {
        at -= 1
        digits[at] = 45 as u8
    }
    self.write_bytes(&digits[at] as anyptr, 24 - at)
}

// Where the next write_* lands in Context::strings: pass it to text_written.
pub fn ui_core_t.text_mark(*self):u32 {
    return (&self.strings as anyptr as ptr<vec_t>).length as u32
}

// A range of Context::strings borrowed, as `&ctx.strings[a..b]` in Rust: see render.text_view.
pub fn ui_core_t.text_view(*self, ptr<vec_t> header, ui_core_range_t range):string {
    var n = range.end as int - range.start as int
    if n < 0 { n = 0 }
    return text_view(header, (self.strings.ref() as int + range.start as int) as anyptr, n)
}

// Copy of a range of Context::strings as an owned string.
pub fn ui_core_t.text_slice(*self, ui_core_range_t range):string {
    var n = range.end as int - range.start as int
    if n <= 0 { return ui_core_empty_text() }
    return string.alloc(&ac.heap, (self.strings.ref() as int + range.start as int) as anyptr, n)
}

// Ui::text_from: id, inherited font/color, default wrap/shrink/align/width.
pub fn ui_core_t.text_from(*self, ui_core_range_t text):ui_core_text_t {
    var t = ui_core_text_t{}
    t.ui = self
    t.id = self.next_id(UI_KIND_TEXT)
    var spec = &t.spec
    spec.text = text
    spec.font.kind = FONT_KIND_UI
    if self.has_font_kind { spec.font.kind = self.font_kind }
    spec.font.size = self.theme.font_size
    if self.has_text_size { spec.font.size = self.text_size }
    spec.font.weight = font_weight_normal()
    if self.has_font_weight { spec.font.weight = self.font_weight }
    spec.font.italic = self.has_font_italic && self.font_italic
    spec.font.tabular_nums = self.tabular_nums
    spec.color = self.theme.foreground
    if self.has_text_color { spec.color = self.text_color }
    spec.wrap = !self.single_line
    spec.shrink = true
    spec.align = ALIGN_START
    spec.width.kind = SIZING_FIT
    return t
}

pub fn ui_core_t.text(*self, string text):ui_core_text_t {
    return self.text_range(self.push_text(text))
}

// Ui::text of what write_* put in Context::strings since `start`, as `ui.text(format_args!(...))`.
pub fn ui_core_t.text_written(*self, u32 start):ui_core_text_t {
    return self.text_range(ui_core_range_t{start: start, end: self.text_mark()})
}

fn ui_core_t.text_range(*self, ui_core_range_t range):ui_core_text_t {
    var t = self.text_from( range)
    // Ui::text wraps widget_text(...).with(|t| t.spec.line_height = self.line_height)
    // so only Ui::text (not Ui::heading/title or widget text) inherits it.
    if self.has_line_height {
        t.spec.has_line_height = true
        t.spec.line_height = self.line_height
    }
    return t
}

// ui/text.rs TextSpec builders (Element<Text> methods).
pub fn ui_core_text_t.text_color(self, render.color_t color):ui_core_text_t {
    var t = self
    t.spec.color = color
    return t
}
pub fn ui_core_text_t.text_px(self, f32 size):ui_core_text_t {
    var t = self
    t.spec.font.size = size
    return t
}
pub fn ui_core_text_t.font_bold(self):ui_core_text_t {
    var t = self
    t.spec.font.weight = font_weight_bold()
    return t
}
pub fn ui_core_text_t.font_weight(self, u16 weight):ui_core_text_t {
    var t = self
    t.spec.font.weight = weight
    return t
}
pub fn ui_core_text_t.font_italic(self, bool italic):ui_core_text_t {
    var t = self
    t.spec.font.italic = italic
    return t
}
pub fn ui_core_text_t.font_kind(self, int kind):ui_core_text_t {
    var t = self
    t.spec.font.kind = kind
    return t
}
pub fn ui_core_text_t.mono(self):ui_core_text_t {
    return self.font_kind(FONT_KIND_MONO)
}
pub fn ui_core_text_t.wrap(self, bool wrap):ui_core_text_t {
    var t = self
    t.spec.wrap = wrap
    return t
}
pub fn ui_core_text_t.truncate(self):ui_core_text_t {
    var t = self
    t.spec.wrap = false
    return t
}
pub fn ui_core_text_t.no_wrap(self):ui_core_text_t {
    var t = self
    t.spec.wrap = false
    t.spec.shrink = false
    return t
}
// Element<Text>::line_height: grows with the text, so that lines do not overlap.
pub fn ui_core_text_t.line_height(self, f32 height):ui_core_text_t {
    var t = self
    t.spec.has_line_height = true
    t.spec.line_height = height * t.ui.theme.text_scale
    return t
}
// Element<Text>::line_clamp: wraps, to at most `lines` lines (at least 1).
pub fn ui_core_text_t.line_clamp(self, u32 lines):ui_core_text_t {
    var t = self
    t.spec.wrap = true
    t.spec.has_line_clamp = true
    if lines < 1 { t.spec.line_clamp = 1 } else { t.spec.line_clamp = lines }
    return t
}
pub fn ui_core_text_t.shrink(self, bool shrink):ui_core_text_t {
    var t = self
    t.spec.shrink = shrink
    return t
}
pub fn ui_core_text_t.width(self, sizing_t width):ui_core_text_t {
    var t = self
    t.spec.width = width
    return t
}
pub fn ui_core_text_t.align(self, int align):ui_core_text_t {
    var t = self
    t.spec.align = align
    return t
}
pub fn ui_core_text_t.selectable(self):ui_core_text_t {
    var t = self
    t.is_selectable = true
    return t
}
pub fn ui_core_text_t.muted(self):ui_core_text_t {
    return self.text_color(self.ui.theme.muted_foreground)
}
pub fn ui_core_text_t.text_size(self, f32 size):ui_core_text_t {
    return self.text_px(self.ui.theme.text_size(size))
}
pub fn ui_core_text_t.text_sm(self):ui_core_text_t {
    return self.text_px(self.ui.theme.font_size_sm)
}
@ui_element_shown(ui_core_text_t, self, text_show)
pub fn ui_core_text_t.show(self):void { self.ui.text_only(&self) }

// Text::muted / text_size / text_sm need the Ui theme, so they take Ui.
pub fn ui_core_text_muted(ui_core_t ui, ui_core_text_t t):ui_core_text_t {
    return t.text_color(ui.theme.muted_foreground)
}
pub fn ui_core_text_size(ui_core_t ui, ui_core_text_t t, f32 size):ui_core_text_t {
    return t.text_px(ui.theme.text_size(size))
}
pub fn ui_core_text_sm(ui_core_t ui, ui_core_text_t t):ui_core_text_t {
    return t.text_px(ui.theme.font_size_sm)
}

// Ui::heading / title: bold heading in theme sizes.
pub fn ui_core_t.heading_from(*self, ui_core_range_t text):ui_core_text_t {
    var t = self.text_from( text)
    t = t.text_px(self.theme.font_size_heading)
    t = t.text_color(self.theme.foreground)
    t = t.font_kind(FONT_KIND_UI)
    t = t.font_italic(false)
    t = t.font_bold()
    t.is_heading = true
    return t
}
pub fn ui_core_t.heading(*self, string text):ui_core_text_t {
    var range = self.push_text( text)
    return self.heading_from( range)
}
pub fn ui_core_t.title(*self, string text):ui_core_text_t {
    var range = self.push_text( text)
    var t = self.text_from( range)
    t = t.text_px(self.theme.font_size_title)
    t = t.text_color(self.theme.foreground)
    t = t.font_kind(FONT_KIND_UI)
    t = t.font_italic(false)
    t = t.font_bold()
    t.is_heading = true
    return t
}

fn ui_core_t.append_text(*self, ptr<ui_core_text_t> t):ptr<ui_core_content_t> {
    var c = frame_vec_append_zero(&self.elements)
    c.kind = UI_CORE_CONTENT_TEXT
    c.text = t.spec.text
    c.font = t.spec.font
    c.color = t.spec.color
    c.wrap = t.spec.wrap
    c.has_line_clamp = t.spec.has_line_clamp
    c.line_clamp = t.spec.line_clamp
    c.shrink = t.spec.shrink
    c.has_line_height = t.spec.has_line_height
    c.line_height = t.spec.line_height
    c.align = t.spec.align
    c.width = t.spec.width
    c.heading = t.is_heading
    c.is_selectable = t.is_selectable
    return c
}

fn ui_core_t.text_node_done(*self, ptr<ui_core_text_t> t, u32 node):ptr<ui_core_content_t> {
    var content = self.append_text(t)
    if t.is_selectable { self.text_selectable(t, node) }
    return content
}

fn ui_core_t.text_selectable(*self, ptr<ui_core_text_t> t, u32 node):void {
    self.widget_add( t.id, node)
    self.ctx.selectables.push(ui_core_widget_t{id: t.id, node: node})
    // Text::show: a right click opens the edit menu of the text (ui/text_menu.rs).
    if self.ctx.has_secondary && self.ctx.secondary == t.id {
        self.popup.has_text_menu = true
        self.popup.text_menu = text_menu_label(t.id, self.theme)
    }
    if (self.ctx.has_hot && self.ctx.hot == t.id) || (self.ctx.has_active && self.ctx.active == t.id) { self.ctx.cursor = CURSOR_TEXT }
}

fn ui_core_measure_system_same(ptr<font_system_t> a, ptr<font_system_t> b):bool {
    if a.slots.len() != b.slots.len() || a.families.len() != b.families.len() { return false }
    if a.primary_slot(FONT_KIND_UI, 0) != b.primary_slot(FONT_KIND_UI, 0) { return false }
    if a.slots.len() > 0 {
        if a.slots[0].has_loaded != b.slots[0].has_loaded || a.slots[0].sfnt.data != b.slots[0].sfnt.data { return false }
    }
    return true
}

u64 g_measure_revs = 0

fn ui_core_t.measure_changed(*self):void {
    g_measure_revs += 1
    self.measure_rev = g_measure_revs
}

// The fonts that unmeasured text leaves and widget labels are measured with. The model, 1 KB, is written in place.
pub fn ui_core_t.set_measure_system(*self, ptr<font_system_t> system):void {
    var ok = system.ok
    var m = &self.measure_model
    var same = self.has_measure == ok && (!ok || (m.status == 1 && ui_core_measure_system_same(&m.system, system)))
    self.has_measure = ok
    if ok {
        m.status = 1
        m.system = *system
        m.source = system as anyptr
    }
    if !same {
        self.labels.clear()
        self.cuts.clear()
        self.measure_changed()
    }
    self.ell_ok = false
}

pub fn ui_core_t.clear_measure(*self):void {
    self.has_measure = false
    self.measure_model = ui_core_measure_model_t{}
    self.labels.clear()
    self.cuts.clear()
    self.measure_changed()
    self.ell_ok = false
}

// The ellipsis truncated text ends with: a literal, never freed.
pub fn ui_core_ellipsis():string {
    return '…'
}

// wrap.rs LabelMeasure: measures a display label with its font. Tracked text measures the actual
// candidate line, including gaps across words and the paragraph direction used when drawing it.
type ui_core_wrap_ctx_t = struct {
    ptr<ui_core_t> ui
    font_t font
    text_wrap_paragraphs_t paragraphs
}

fn ui_core_wrap_ctx_new(ptr<ui_core_t> ui, font_t font, string text):ui_core_wrap_ctx_t {
    return ui_core_wrap_ctx_t{ui: ui, font: font, paragraphs: text_wrap_paragraphs_new(text)}
}

fn ui_core_wrap_width(anyptr ctx, string text, int start, int end):f32 {
    if end <= start { return 0.0 as f32 }
    var wc = ctx as ptr<ui_core_wrap_ctx_t>
    // the unit borrowed from the text, as LabelMeasure::width borrows &text[range]
    var header = vec_t{}
    var slice = text_view(&header, (text.ref() as int + start) as anyptr, end - start)
    if ui_core_wrap_whole(ctx) {
        var fonts = (*wc.ui).font_system()
        if fonts != null { return fonts.measure_line(wc.font, slice, wc.paragraphs.dir(start)) }
    }
    var mr = (*wc.ui).measure_text(wc.font, slice)
    if mr.status == 1 { return mr.width }
    return 0.0 as f32
}

// LabelMeasure::whole_line: tracked text is measured as whole lines.
fn ui_core_wrap_whole(anyptr ctx):bool {
    var wc = ctx as ptr<ui_core_wrap_ctx_t>
    return wc.font.letter_spacing != (0.0 as f32)
}

// The widths of units in the font are kept with the breaks of the paragraphs (text_wrap_measure_t.key).
fn ui_core_wrap_ctx_t.measure(*self):text_wrap_measure_t {
    if self.font.letter_spacing != (0.0 as f32) {
        return text_wrap_measure_custom_full(self as anyptr, ui_core_wrap_width as text_wrap_width_fn_t, text_wrap_no_glued as text_wrap_glued_fn_t, ui_core_wrap_whole as text_wrap_whole_fn_t)
    }
    var key = id_add(label_font_hash(self.font), (*self.ui).measure_rev) | (1 as u64)
    return text_wrap_measure_keyed(self as anyptr, ui_core_wrap_width as text_wrap_width_fn_t, key)
}

fn ui_core_measure_metrics_ref(ptr<ui_core_measure_model_t> model, font_t font):(bool, text_metrics_t) {
    if model.status != 1 { return (false, text_metrics_t{}) }
    return (true, model.system.metrics_loaded_ref(font.kind, font.custom_index, font.size))
}

fn ui_core_t.measure_ellipsis_width(*self, font_t font):f32 {
    if self.ell_ok && label_font_eq(&self.ell_font, &font) { return self.ell_width }
    var mr = self.measure_text(font, ui_core_ellipsis())
    var w = 0.0 as f32
    if mr.status == 1 { w = mr.width }
    self.ell_ok = true
    self.ell_font = font
    self.ell_width = w
    return w
}

// Port of crates/cpui/src/context/text.rs Context::wrap_texts: wraps text nodes
// to their laid-out widths (or truncates unwrapped overflow with ellipsis) and
// writes back wrapped heights before layout_heights().
fn ui_core_t.wrap_texts(*self):void {
    // Context::wrap_texts clears the lines and pieces of the frame first: a paragraph that is not
    // wrapped this frame, as none is without fonts, has no lines, not those of an earlier frame.
    frame_vec_clear(&self.text_lines)
    frame_vec_clear(&self.pieces)
    if !self.has_measure { return }
    self.cuts.begin(self.frame)
    var n = self.elements.len()
    var i = 0
    for i < n {
        var el = &self.elements[i]
        if el.kind == UI_CORE_CONTENT_RICH {
            self.wrap_rich(i)
            i += 1
            continue
        }
        if el.kind != UI_CORE_CONTENT_TEXT {
            i += 1
            continue
        }
        var node = &self.tree.nodes[i]
        var width = node.rect.w - node.style.padding.left - node.style.padding.right
        var range = el.text
        var rlen = (range.end - range.start) as int
        var font = el.font
        if !el.wrap {
            if node.content_w <= width + (0.5 as f32) || rlen <= 0 {
                i += 1
                continue
            }
            var sh = vec_t{}
            var s = self.text_view(&sh, range)
            // Where it was cut the last time, in the same font and width.
            var chash = 0 as u64
            var known = self.cuts.follow(&self.cuts.wrapped, &font, s.ref(), rlen, &chash)
            var kept = self.cuts.find_lines(known, width, false, 0)
            var end_pos = 0
            if kept >= 0 {
                end_pos = self.cuts.entries[known].lines[kept].ranges[0].end
            } else {
                var ell_w = self.measure_ellipsis_width(font)
                var wc = ui_core_wrap_ctx_new(self, font, s)
                var m = wc.measure()
                end_pos = text_wrap_truncate(s, 0, s.len(), width + (0.5 as f32) - ell_w, m)
                if known < 0 {
                    known = self.cuts.insert_widths(chash, font, s.ref(), rlen, 0.0, 0.0, text_metrics_t{})
                    self.cuts.wrapped.found(known)
                }
                self.cuts.store_lines(known, width, false, 0, vec<text_wrap_range_t>.alloc(&ac.heap, text_wrap_range_t{start: 0, end: end_pos}, 1), true)
            }
            var lstart = self.text_lines.len() as u32
            self.text_lines.push(ui_core_range_t{start: range.start, end: range.start + (end_pos as u32)})
            el.text_lines_start = lstart
            el.text_lines_end = self.text_lines.len() as u32
            el.text_ellipsis = true
            i += 1
            continue
        }
        var data_ptr = (self.strings.ref() as int + (range.start as int)) as anyptr
        var lhash = 0 as u64
        var eidx = self.labels.follow(&self.labels.wrapped, &font, data_ptr, rlen, &lhash)
        var lidx = -1
        var fits = false
        if eidx >= 0 {
            var label = &self.labels.entries[eidx]
            fits = label.widest <= width && label.one_line >= 0 && (!el.has_line_clamp || el.line_clamp > 0)
        }
        if eidx >= 0 && !fits {
            lidx = self.labels.find_lines(eidx, width, el.has_line_clamp, el.line_clamp)
        }
        var cut = false
        var start_idx = self.text_lines.len() as u32
        if fits {
            // All of it stands in one line.
            self.labels.entries[eidx].seen = self.labels.pass
            self.text_lines.push(ui_core_range_t{start: range.start, end: range.start + (self.labels.entries[eidx].one_line as u32)})
        } else if eidx >= 0 && lidx >= 0 {
            var le = &self.labels.entries[eidx].lines[lidx]
            cut = le.cut
            var li = 0
            for li < le.ranges.len() {
                var r = le.ranges[li]
                self.text_lines.push(ui_core_range_t{start: range.start + (r.start as u32), end: range.start + (r.end as u32)})
                li += 1
            }
        } else {
            var s2h = vec_t{}
            var s2 = self.text_view(&s2h, range)
            var wc2 = ui_core_wrap_ctx_new(self, font, s2)
            var m2 = wc2.measure()
            var broken = vec<text_wrap_range_t>.alloc(&ac.heap, text_wrap_range_t{}, 0)
            if el.has_line_clamp {
                var ell_w2 = self.measure_ellipsis_width(font)
                var cr = text_wrap_clamp_lines(s2, width + (0.5 as f32), el.line_clamp as int, ell_w2, m2)
                broken.deinit()
                broken = cr.lines
                cut = cr.clamped
            } else {
                broken.deinit()
                broken = text_wrap_break_lines(s2, width + (0.5 as f32), m2)
                cut = false
            }
            var bi = 0
            for bi < broken.len() {
                var r2 = broken[bi]
                self.text_lines.push(ui_core_range_t{start: range.start + (r2.start as u32), end: range.start + (r2.end as u32)})
                bi += 1
            }
            if eidx >= 0 {
                self.labels.store_lines(eidx, width, el.has_line_clamp, el.line_clamp, broken, cut)
            } else {
                broken.deinit()
            }
        }
        var count = (self.text_lines.len() as int) - (start_idx as int)
        if el.text_line_box.line > (0.0 as f32) {
            self.tree.nodes[i].content_h = el.text_line_box.height(count)
        }
        el.text_lines_start = start_idx
        el.text_lines_end = self.text_lines.len() as u32
        el.text_ellipsis = cut
        i += 1
    }
}

fn ui_core_t.measure_text(*self, font_t font, string text):ui_core_measure_result_t {
    if !self.has_measure { return ui_core_measure_result_t{} }
    return ui_core_measure_ref(&self.measure_model, font, text)
}

fn ui_core_t.measure_range(*self, font_t font, ui_core_range_t range):ui_core_measure_result_t {
    if range.start < range.end {
        var header = vec_t{}
        return self.measure_text(font, self.text_view(&header, range))
    }
    var text = self.text_slice(range)
    var measured = self.measure_text(font, text)
    text.deinit()
    return measured
}

// Ui::text_node. Without a font system to measure with, a text has no width and the height of its font size.
// Places `t` as Element::place does: t.response().
pub fn ui_core_t.text_place(*self, ui_core_text_t t):ui_core_response_t {
    return t.response()
}

// t.show(): its response is worked out only when the element has settings of its own to apply to it.
pub fn ui_core_t.text_only(*self, ptr<ui_core_text_t> t):void {
    if t.el.at != 0 {
        t.placed()
        return
    }
    self.claim(t.id, !self.disabled && !t.el.disabled)
    self.text_add(t)
}

// Text::show (text.rs).
pub fn ui_core_t.text_show(*self, ptr<ui_core_text_t> t):ui_core_response_t {
    var response = self.respond(t.id, !self.disabled)
    self.text_add(t)
    return response
}

fn ui_core_t.text_add(*self, ptr<ui_core_text_t> t):u32 {
    if !self.tree.late && self.comparing() {
        if self.same_text(t) {
            if t.spec.wrap { self.labels.placed.at += 1 }
            var same = self.skip_node(SLOT_TEXT)
            if t.is_selectable { self.text_selectable(t, same) }
            self.describe_text(t, same)
            return same
        }
        self.write_out()
    }
    var line = line_box_t{}
    var node = self.text_node(&t.spec, &line)
    // Without a font to measure it, its height is not that of its line.
    if line.line > 0.0 { self.tree.written_by(node, SLOT_TEXT) }
    var content = self.text_node_done(t, node)
    content.text_line_box = line
    content.text_overflow = line.overflow()
    self.describe_text(t, node)
    return node
}

// Text::show's description: a heading is named by its text, other text holds it as its value.
fn ui_core_t.describe_text(*self, ptr<ui_core_text_t> t, u32 node):void {
    if t.is_heading {
        var heading = self.describe(t.id, node, ACCESS_ROLE_HEADING)
        heading.label = t.spec.text
    } else {
        var label = self.describe(t.id, node, ACCESS_ROLE_LABEL)
        label.value = t.spec.text
    }
}

fn ui_core_t.text_node(*self, ptr<ui_core_text_spec_t> spec, ptr<line_box_t> line):u32 {
    var node = self.tree.open_node()
    var leaf = &self.tree.nodes[node]
    style_defaults_on_zero(&leaf.style)
    leaf.style.width = spec.width
    leaf.content_h = spec.font.size
    if spec.has_line_height { leaf.content_h = spec.line_height }
    if self.has_measure {
        if spec.wrap {
            var range = spec.text
            var rlen = (range.end - range.start) as int
            var data_ptr = (self.strings.ref() as int + (range.start as int)) as anyptr
            var lhash = 0 as u64
            var eidx = self.labels.follow(&self.labels.placed, &spec.font, data_ptr, rlen, &lhash)
            var widest = 0.0 as f32
            var min_w = 0.0 as f32
            var metrics = text_metrics_t{}
            var ok = false
            if eidx >= 0 {
                var le = &self.labels.entries[eidx]
                widest = le.widest
                min_w = le.min_w
                metrics = le.metrics
                ok = true
            } else {
                var mm = ui_core_measure_metrics_ref(&self.measure_model, spec.font)
                if mm[0] {
                    metrics = mm[1]
                    var sh = vec_t{}
                    var s = self.text_view(&sh, range)
                    var wc = ui_core_wrap_ctx_new(self, spec.font, s)
                    var m = wc.measure()
                    var ext = text_wrap_measure_extent(s, m)
                    widest = ext.widest_line
                    min_w = ext.min_width
                    self.labels.placed.found(self.labels.insert_widths(lhash, spec.font, data_ptr, rlen, widest, min_w, metrics))
                    ok = true
                }
            }
            if ok {
                var lb = line_box_new(metrics, spec.font.size, spec.has_line_height, spec.line_height)
                *line = lb
                leaf.content_w = libc.ceilf(widest)
                leaf.content_h = lb.line
                leaf.shrink = true
                leaf.min_content = libc.ceilf(min_w)
                leaf.baseline = paint_baseline_in(metrics, lb.line)
            }
        } else {
            var mr = self.measure_range(spec.font, spec.text)
            if mr.status == 1 {
                var lb2 = line_box_new(mr.metrics, spec.font.size, spec.has_line_height, spec.line_height)
                *line = lb2
                leaf.content_w = libc.ceilf(mr.width)
                leaf.content_h = lb2.line
                if spec.shrink {
                    leaf.shrink = true
                    leaf.min_content = self.measure_ellipsis_width(spec.font)
                }
                leaf.baseline = paint_baseline_in(mr.metrics, lb2.line)
            }
        }
    }
    self.tree.close()
    return node
}

// ui.rs text_node with explicit measurement (renderer.font_system().measure
// and metrics are the remaining dependency). measured_width is the text's
// content width; has_min_content/min_content are the wrap minimum (or the
// ellipsis width for unwrapped shrinking text).
pub fn ui_core_t.text_place_with_metrics(*self, ui_core_text_t t, text_metrics_t m, f32 measured_width, bool has_min_content, f32 min_content):ui_core_response_t {
    var response = self.respond( t.id, !self.disabled)
    var lb = line_box_new(m, t.spec.font.size, t.spec.has_line_height, t.spec.line_height)
    var style = style_default().w(t.spec.width)
    var cw = libc.ceilf(measured_width)
    var node = 0 as u32
    if has_min_content {
        node = self.tree.wrap_leaf(style, cw, lb.line, libc.ceilf(min_content))
    } else {
        node = self.tree.leaf(style, cw, lb.line)
    }
    self.tree.set_baseline(node, paint_baseline_in(m, lb.line))
    self.text_node_done(&t, node)
    self.elements[node].text_line_box = lb
    self.elements[node].text_overflow = lb.overflow()
    self.describe_text(&t, node)
    return response
}

// Ui::text_leaf_range: single-line text leaf used by widgets
// (button/checkbox/switch/toggle labels); it consumes no widget id. With a
// measure model installed the label width/line height/baseline come from the
// font pipeline before layout, so fit-width widgets size to their label.
pub fn ui_core_t.text_leaf_range(*self, ui_core_range_t text, f32 size, render.color_t color, bool bold):u32 {
    var leaf = ui_core_text_t{}
    leaf.spec.text = text
    leaf.spec.font.kind = FONT_KIND_UI
    leaf.spec.font.size = size
    if bold { leaf.spec.font.weight = 700 as u16 } else { leaf.spec.font.weight = 400 as u16 }
    leaf.spec.color = color
    leaf.spec.align = ALIGN_START
    leaf.spec.width.kind = SIZING_FIT
    return self.text_add(&leaf)
}

// ---------------------------------------------------------------------------
// Container (ui/container.rs Mode::Plain, Ui::open/leaf/nested/close)
// ---------------------------------------------------------------------------

pub fn ui_core_container_new(style_t style):ui_core_container_t {
    return ui_core_container_t{style_value: style}
}
pub fn ui_core_row():ui_core_container_t { return ui_core_container_new(style_row()) }
pub fn ui_core_column():ui_core_container_t { return ui_core_container_new(style_column()) }
// Rust CPUI-style container constructors on Ui (ui.column().w_fill()...children(fn(ui) { ... })).
pub fn ui_core_t.row(*self):ui_core_container_t { return ui_core_container_t{ui: self, style_value: style_row()} }
pub fn ui_core_t.column(*self):ui_core_container_t { return ui_core_container_t{ui: self, style_value: style_column()} }
pub fn ui_core_t.stack(*self):ui_core_container_t { return ui_core_container_t{ui: self, style_value: style_stack()} }
pub fn ui_core_t.flow(*self):ui_core_container_t { return ui_core_container_t{ui: self, style_value: style_row().flex_wrap()} }
pub fn ui_core_t.grid_cols(*self, u32 columns):ui_core_container_t { return ui_core_container_t{ui: self, style_value: style_grid_cols(columns)} }
pub fn ui_core_t.grid(*self, f32 column_min):ui_core_container_t { return ui_core_container_t{ui: self, style_value: style_grid(column_min)} }

// Ui::scroll(): a vertical column whose overflow is clipped and scrolled by
// the scroll state of its id. Give it a bounded height (for example .h_px(120)).
pub fn ui_core_t.scroll(*self):ui_core_container_t {
    var c = ui_core_container_new(style_column())
    c.ui = self
    c.scroll_mode = true
    c.scrollbar_show = SCROLLBAR_HOVER
    return c
}

// Container style forwards (a subset of Style builder methods, same names as
// Container::p/gap/bg/etc).
pub fn ui_core_container_t.style(self, style_t style):ui_core_container_t {
    var c = self
    c.style_value = style
    return c
}
pub fn ui_core_container_t.p(self, f32 v):ui_core_container_t { var c = self; c.style_value.padding = edges_all(v); return c }
pub fn ui_core_container_t.px(self, f32 v):ui_core_container_t { var c = self; c.style_value = c.style_value.px(v); return c }
pub fn ui_core_container_t.py(self, f32 v):ui_core_container_t { var c = self; c.style_value = c.style_value.py(v); return c }
pub fn ui_core_container_t.pt(self, f32 v):ui_core_container_t { var c = self; c.style_value = c.style_value.pt(v); return c }
pub fn ui_core_container_t.pr(self, f32 v):ui_core_container_t { var c = self; c.style_value = c.style_value.pr(v); return c }
pub fn ui_core_container_t.pb(self, f32 v):ui_core_container_t { var c = self; c.style_value = c.style_value.pb(v); return c }
pub fn ui_core_container_t.pl(self, f32 v):ui_core_container_t { var c = self; c.style_value = c.style_value.pl(v); return c }
pub fn ui_core_container_t.gap(self, f32 v):ui_core_container_t { var c = self; c.style_value.gap = v; return c }
pub fn ui_core_container_t.w(self, sizing_t width):ui_core_container_t { var c = self; c.style_value.width = width; return c }
pub fn ui_core_container_t.h(self, sizing_t height):ui_core_container_t { var c = self; c.style_value.height = height; return c }
pub fn ui_core_container_t.w_px(self, f32 width):ui_core_container_t { var c = self; c.style_value = c.style_value.w_px(width); return c }
pub fn ui_core_container_t.h_px(self, f32 height):ui_core_container_t { var c = self; c.style_value = c.style_value.h_px(height); return c }
pub fn ui_core_container_t.w_fill(self):ui_core_container_t { var c = self; c.style_value.width = sizing_fill(); return c }
pub fn ui_core_container_t.h_fill(self):ui_core_container_t { var c = self; c.style_value.height = sizing_fill(); return c }
pub fn ui_core_container_t.fill(self):ui_core_container_t { var c = self; c.style_value = c.style_value.fill(); return c }
pub fn ui_core_container_t.bg(self, render.color_t color):ui_core_container_t { var c = self; c.style_value = c.style_value.bg(color); return c }
pub fn ui_core_container_t.border(self, f32 width, render.color_t color):ui_core_container_t { var c = self; c.style_value = c.style_value.border(width, color); return c }
pub fn ui_core_container_t.shadow(self, f32 blur, f32 offset, render.color_t color):ui_core_container_t { var c = self; c.style_value = c.style_value.with_shadow(blur, offset, color); return c }
pub fn ui_core_container_t.rounded(self, f32 radius):ui_core_container_t { var c = self; c.style_value = c.style_value.rounded(radius); return c }
pub fn ui_core_container_t.flex_row(self):ui_core_container_t { var c = self; c.style_value = c.style_value.flex_row(); return c }
pub fn ui_core_container_t.flex_col(self):ui_core_container_t { var c = self; c.style_value = c.style_value.flex_col(); return c }
pub fn ui_core_container_t.flex_wrap(self):ui_core_container_t { var c = self; c.style_value = c.style_value.flex_wrap(); return c }
pub fn ui_core_container_t.items_center(self):ui_core_container_t { var c = self; c.style_value = c.style_value.items_center(); return c }
pub fn ui_core_container_t.items_start(self):ui_core_container_t { var c = self; c.style_value = c.style_value.items_start(); return c }
pub fn ui_core_container_t.justify_center(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_center(); return c }
pub fn ui_core_container_t.justify_between(self):ui_core_container_t { var c = self; c.style_value = c.style_value.justify_between(); return c }

// Container inherited text state and disabled/respond flags.
pub fn ui_core_container_t.text_color(self, render.color_t color):ui_core_container_t {
    var c = self
    c.has_text_color = true
    c.text_color_value = color
    return c
}
// Container::text_size: scaled with the theme's text.
pub fn ui_core_container_t.text_size(self, f32 size):ui_core_container_t {
    var c = self
    c.has_text_size = true
    c.text_size_value = size
    if c.ui != null { c.text_size_value = c.ui.theme.text_size(size) }
    return c
}
// Container::line_height: grows with the text, so that lines do not overlap.
pub fn ui_core_container_t.line_height(self, f32 height):ui_core_container_t {
    var c = self
    c.has_line_height = true
    c.line_height_value = height
    if c.ui != null { c.line_height_value = height * c.ui.theme.text_scale }
    return c
}
pub fn ui_core_container_t.tabular_nums(self, bool on):ui_core_container_t {
    var c = self
    c.has_tabular_nums = true
    c.tabular_nums_value = on
    return c
}
pub fn ui_core_container_t.font_weight(self, u16 weight):ui_core_container_t {
    var c = self
    c.has_font_weight = true
    c.font_weight_value = weight
    return c
}
pub fn ui_core_container_t.font_bold(self):ui_core_container_t {
    return self.font_weight(font_weight_bold())
}
pub fn ui_core_container_t.font_italic(self, bool italic):ui_core_container_t {
    var c = self
    c.has_font_italic = true
    c.font_italic_value = italic
    return c
}
pub fn ui_core_container_t.font_kind(self, int kind):ui_core_container_t {
    var c = self
    c.has_font_kind = true
    c.font_kind_value = kind
    return c
}
pub fn ui_core_container_t.mono(self):ui_core_container_t {
    return self.font_kind(FONT_KIND_MONO)
}
// Container::disabled: once disabled, a later .disabled(false) does not enable it again.
pub fn ui_core_container_t.disabled(self, bool disabled):ui_core_container_t {
    var c = self
    c.is_disabled = c.is_disabled || disabled
    return c
}
// children_with_response / interaction look presence: respond to pointer and
// focus within the container, not only when hovered itself.
pub fn ui_core_container_t.respond(self):ui_core_container_t {
    var c = self
    c.wants_response = true
    return c
}
pub fn ui_core_container_t.scrollbar(self, int show):ui_core_container_t {
    var c = self
    c.scrollbar_show = show
    return c
}
// Container::stick_to_end: keeps a scroll area at its end while it is there: the bottom, or the
// right of a horizontal one. The user scrolls away, and it follows again once they scroll back. The
// area starts at its end. Other containers ignore it.
pub fn ui_core_container_t.stick_to_end(self):ui_core_container_t {
    var c = self
    c.stick_to_end_value = true
    return c
}
// Container::both_axes: makes a scroll area scroll down and across at once. Other containers
// ignore it.
pub fn ui_core_container_t.both_axes(self):ui_core_container_t {
    var c = self
    c.both_axes_value = true
    return c
}
// Container::scrollbar_gutter: keeps a strip of a scroll area for its scrollbar, so that the bar
// covers no content, and showing it moves nothing.
pub fn ui_core_container_t.scrollbar_gutter(self):ui_core_container_t {
    var c = self
    c.gutter_value = true
    return c
}
// Container::snap_start / snap_center / snap_end: brings a scroll area to rest with a child's
// start, center or end at its own once the user stops scrolling it. Areas scrolling both ways
// ignore it.
pub fn ui_core_container_t.snap_start(self):ui_core_container_t {
    var c = self
    c.has_snap_value = true
    c.snap_value = ALIGN_START
    return c
}
pub fn ui_core_container_t.snap_center(self):ui_core_container_t {
    var c = self
    c.has_snap_value = true
    c.snap_value = ALIGN_CENTER
    return c
}
pub fn ui_core_container_t.snap_end(self):ui_core_container_t {
    var c = self
    c.has_snap_value = true
    c.snap_value = ALIGN_END
    return c
}
// Container::drag_window: makes the container work as a title bar: dragging its empty space moves
// the window, a double click there does what it does on the title bar, and a right click shows the
// window menu. The widgets inside keep their clicks. Disabled, it does neither; a scroll area or an
// overlay ignores it.
pub fn ui_core_container_t.drag_window(self):ui_core_container_t {
    var c = self
    c.drag_window_value = true
    return c
}

// Container::hover / active / focus_within, closure-free: pass the Style the
// interaction looks like (built from the same style fields) and the Look diff
// is taken against the current style, exactly like Look::diff in Rust. Call
// these after the other style methods, as in CPUI.
pub fn ui_core_container_t.hover_style(self, style_t changed):ui_core_container_t {
    var c = self
    c.hover_look = style_look_diff(c.style_value, changed)
    c.has_looks = true
    return c
}
pub fn ui_core_container_t.active_style(self, style_t changed):ui_core_container_t {
    var c = self
    c.active_look = style_look_diff(c.style_value, changed)
    c.has_looks = true
    return c
}
pub fn ui_core_container_t.focus_within_style(self, style_t changed):ui_core_container_t {
    var c = self
    c.focus_look = style_look_diff(c.style_value, changed)
    c.has_looks = true
    return c
}
pub fn ui_core_container_t.with_hover_look(self, look_t look):ui_core_container_t {
    var c = self
    c.hover_look = look
    c.has_looks = true
    return c
}
pub fn ui_core_container_t.with_active_look(self, look_t look):ui_core_container_t {
    var c = self
    c.active_look = look
    c.has_looks = true
    return c
}
pub fn ui_core_container_t.with_focus_look(self, look_t look):ui_core_container_t {
    var c = self
    c.focus_look = look
    c.has_looks = true
    return c
}

// Rust CPUI-style closure methods on Container.
pub fn ui_core_container_t.hover(self, fn(style_t):style_t f):ui_core_container_t {
    var c = self
    c.hover_look = style_look_diff(c.style_value, f(c.style_value))
    c.has_looks = true
    return c
}
pub fn ui_core_container_t.active(self, fn(style_t):style_t f):ui_core_container_t {
    var c = self
    c.active_look = style_look_diff(c.style_value, f(c.style_value))
    c.has_looks = true
    return c
}
pub fn ui_core_container_t.focus_within(self, fn(style_t):style_t f):ui_core_container_t {
    var c = self
    c.focus_look = style_look_diff(c.style_value, f(c.style_value))
    c.has_looks = true
    return c
}
pub fn ui_core_container_t.children(*self, fn(ptr<ui_core_t>):void body):void {
    self.ui.container_children(self, body)
}

// Container::children of the builder at `c`, which is not copied on the way.
pub fn ui_core_t.container_children(*self, ptr<ui_core_container_t> c, fn(ptr<ui_core_t>):void body):void {
    if c.overlay_mode {
        self.container_overlay(c, body)
        return
    }
    self.container_begin_at(c)
    body(self)
    self.container_close(null)
}
pub fn ui_core_container_t.children_with_response(*self, fn(ptr<ui_core_t>):void body):ui_core_response_t {
    var ui = self.ui
    if self.overlay_mode { return ui.container_overlay(self, body) }
    // The container may be kept and placed again: only this place of it answers.
    var answers = self.wants_response
    self.wants_response = true
    ui.container_begin_at(self)
    self.wants_response = answers
    body(ui)
    return ui.container_end()
}

// Where the looks of this build have `look`: 0 when it changes nothing. Rows in a list mostly have the same one.
fn ui_core_t.keep_look(*self, ptr<look_t> look):u32 {
    if !look_has_any(look) { return 0 }
    var n = self.looks.len()
    if n == 0 || libc.memcmp(&self.looks[n - 1] as anyptr, look as anyptr, @sizeof(look_t) as u64) != 0 {
        self.looks.push(*look)
        n += 1
    }
    return n as u32
}

fn look_has_any(ptr<look_t> l):bool {
    return l.has_background || l.has_gradient || l.has_border || l.has_border_style || l.has_radius || l.has_shadow || l.has_ring || l.has_opacity
}

// Container::place Mode::Plain before calling the children closure.
pub fn ui_core_t.container_begin(*self, ui_core_container_t c):u64 {
    return self.container_begin_at(&c)
}

// container_begin reading the builder in place: the builder is about 1 KB,
// so the children helpers pass its address instead of a copy.
pub fn ui_core_t.container_begin_at(*self, ptr<ui_core_container_t> c):u64 {
    if c.scroll_mode { return self.container_scroll_begin(c) }
    var id = self.next_id(UI_KIND_CONTAINER)
    var widgets_start = self.widgets.len()
    var states = c.has_looks && (look_has_any(&c.hover_look) || look_has_any(&c.active_look) || look_has_any(&c.focus_look))
    self.push_scope( id, UI_CORE_SCOPE_CONTAINER)
    self.container_inherit(c)
    // Its looks change its style once its children are declared.
    if states { self.tree.late = true }
    var node = 0 as u32
    if c.has_child_transform || c.col_weights_len > 0 || c.row_weights_len > 0 {
        node = self.open_own(&c.style_value)
    } else {
        node = self.open_box(&c.style_value, false)
    }
    if c.has_child_transform { self.container_transform(node, c) }
    if c.col_weights_len > 0 || c.row_weights_len > 0 {
        self.tree.set_grid_weights(node, c.col_weights_start, c.col_weights_len, c.row_weights_start, c.row_weights_len)
    }
    var scope = self.scope_len - 1
    self.scopes[scope].node = node
    self.scopes[scope].widgets_start = widgets_start
    self.scopes[scope].wants_response = c.wants_response
    self.scopes[scope].container_disabled = self.disabled
    self.scopes[scope].scroll_mode = false
    self.scopes[scope].scrollbar_show = c.scrollbar_show
    self.scopes[scope].wants_states = states
    self.scopes[scope].drag_window = c.drag_window_value
    self.scopes[scope].focusables_start = self.focusables.len()
    if states {
        self.scopes[scope].hover_look = self.keep_look(&c.hover_look)
        self.scopes[scope].active_look = self.keep_look(&c.active_look)
        self.scopes[scope].focus_look = self.keep_look(&c.focus_look)
    }
    if (c.wants_response || states || c.drag_window_value) && !self.disabled {
        self.widget_add( id, node)
    }
    return id
}

// Container::place: the container's inherited text state and disabled, over the outer ones.
fn ui_core_t.container_inherit(*self, ptr<ui_core_container_t> c):void {
    if c.is_disabled { self.disabled = true }
    if c.has_tabular_nums { self.tabular_nums = c.tabular_nums_value }
    if c.has_text_color { self.has_text_color = true; self.text_color = c.text_color_value }
    if c.has_text_size { self.has_text_size = true; self.text_size = c.text_size_value }
    if c.has_line_height { self.has_line_height = true; self.line_height = c.line_height_value }
    if c.has_font_weight { self.has_font_weight = true; self.font_weight = c.font_weight_value }
    if c.has_font_italic { self.has_font_italic = true; self.font_italic = c.font_italic_value }
    if c.has_font_kind { self.has_font_kind = true; self.font_kind = c.font_kind_value }
}

// Container::place after the children closure: close the node, compute the
// response (pointer/focus within when respond), restore outer state.
pub fn ui_core_t.container_end(*self):ui_core_response_t {
    var response = ui_core_response_new(0)
    self.container_close(&response)
    return response
}

// The same, with the response written to `answer`, unless that is null.
fn ui_core_t.container_close(*self, ptr<ui_core_response_t> answer):void {
    if self.scope_len == 0 { return }
    if self.scopes[self.scope_len - 1].kind != UI_CORE_SCOPE_CONTAINER { return }
    var s = &self.scopes[self.scope_len - 1]
    if s.scroll_mode {
        var scrolled = self.container_scroll_end(s)
        if answer != null { *answer = scrolled }
        return
    }
    self.tree.close()
    if answer == null && !s.wants_response && !s.wants_states && !s.drag_window {
        self.claim(s.id, !s.container_disabled)
        self.pop_scope()
        return
    }
    var response = self.respond( s.id, !s.container_disabled)
    if s.drag_window && !s.container_disabled { self.container_drag_window(s, response) }
    if s.wants_response || s.wants_states {
        var live = !s.container_disabled
        response.hovered = live && self.within( s.id, s.widgets_start, self.interaction.hovered)
        var pressed = self.interaction.active
        if !pressed.has {
            pressed = self.interaction.touched
        }
        response.pressed = live && self.within( s.id, s.widgets_start, pressed)
    }
    if s.wants_states {
        var focused_inside = false
        if self.ctx.focus.focus_set {
            var focus_id = self.ctx.focus.focus
            var fi = s.focusables_start
            for fi < self.focusables.len() {
                if self.focusables[fi].id == focus_id {
                    focused_inside = true
                    break
                }
                fi += 1
            }
        }
        var hover_target = 0.0 as f32
        if response.hovered { hover_target = 1.0 }
        var active_target = 0.0 as f32
        if response.pressed { active_target = 1.0 }
        var focus_target = 0.0 as f32
        if focused_inside { focus_target = 1.0 }
        var hover_t = self.animate( s.id, 0, hover_target)
        var active_t = self.animate( s.id, 1, active_target)
        var focus_t = self.animate( s.id, 2, focus_target)
        self.take_look(s.node, s.hover_look, hover_t)
        self.take_look(s.node, s.active_look, active_t)
        self.take_look(s.node, s.focus_look, focus_t)
    }
    self.pop_scope()
    if answer != null { *answer = response }
}

// Moves the style of `node` by `t` towards the look at `look`.
fn ui_core_t.take_look(*self, u32 node, u32 look, f32 t):void {
    if look == 0 || t <= 0.0 { return }
    var style = &self.tree.nodes[node].style
    *style = self.looks[look as int - 1].blend(*style, t)
}

// Container::place's title bar (Container::drag_window), once the children are placed: the
// widgets inside keep their clicks, a drag of the empty space moves the window, a double click
// there does what one on the title bar does and a right click shows the window menu.
fn ui_core_t.container_drag_window(*self, ptr<ui_core_scope_t> s, ui_core_response_t response):void {
    var ctx = &self.ctx
    // The widgets inside, after the container's own.
    var i = s.widgets_start + 1
    for i < self.widgets.len() {
        ctx.title_bar_widgets.push(self.widgets[i].id)
        i += 1
    }
    if ctx.has_active && ctx.active == s.id && ctx.dragged() {
        ctx.drag_window = true
        ctx.has_active = false
        ctx.active = 0
    } else if response.double_clicked() {
        ctx.title_bar_double_click = true
    } else if ctx.has_secondary && ctx.secondary == s.id {
        ctx.has_window_menu = ctx.input.has_pointer
        ctx.window_menu_x = ctx.input.pointer_x
        ctx.window_menu_y = ctx.input.pointer_y
    }
}

// Drop for Container: a container dropped without children is placed empty.
pub fn ui_core_t.container_drop(*self, ui_core_container_t c):ui_core_response_t {
    self.container_begin( c)
    return self.container_end()
}

// ---------------------------------------------------------------------------
// Spacer / separator (Ui::spacer, Ui::rule / separator)
// ---------------------------------------------------------------------------

pub fn ui_core_t.spacer(*self):void {
    self.next_id( UI_KIND_SPACER)
    // Style::default().fill(), built in place.
    var style = style_default()
    style.width = sizing_fill()
    style.height = sizing_fill()
    self.leaf_box(&style, 0.0, 0.0)
}

pub fn ui_core_t.separator(*self):void {
    self.next_id( UI_KIND_SEPARATOR)
    var style = style_default().w_fill().h_px(1.0).bg(self.theme.border)
    self.leaf( style, 0.0, 0.0, ui_core_content_rule())
}

// ---------------------------------------------------------------------------
// Basic widgets (button.rs / checkbox.rs / switch.rs / toggle.rs); the slider is in core/ui_slider.x
// ---------------------------------------------------------------------------
// Widgets are declared with the builder returned by Ui::button/checkbox/...
// and placed by the matching *_place method. Nax has no &mut bool/f64, so
// checkbox/switch/toggle placement returns the resulting state in a
// result struct; callers write it back when changed.

// Element<Button>: a button being declared, placed by .response(), .clicked() or .show() (Rust:
// when dropped).
pub type ui_core_button_t = struct {
    ptr<ui_core_t> ui
    button_state_t state
    ui_core_range_t text
    // Button::icon and Button::icon_end, set when state.has_icon / state.has_icon_end.
    icon_source_t icon_source
    icon_source_t icon_end_source
    ui_element_t el
    // Button::action: the action and its key.
    bool has_action
    u64 action_key
    shortcut_option_t action_shortcut
}

pub fn ui_core_t.button(*self, string text):ui_core_button_t {
    return self.button_from(self.push_text(text))
}
// Ui::button of what write_* put in Context::strings since `start`, as `ui.button(format_args!(...))`.
pub fn ui_core_t.button_written(*self, u32 start):ui_core_button_t {
    return self.button_from(ui_core_range_t{start: start, end: self.text_mark()})
}
// Ui::button_from: a button of the text at `text` in Context::strings.
fn ui_core_t.button_from(*self, ui_core_range_t text):ui_core_button_t {
    var b = ui_core_button_t{}
    b.ui = self
    b.state = button_state_new()
    b.text = text
    return b
}

pub fn ui_core_button_t.variant(self, int variant):ui_core_button_t { var b = self; b.state.variant = variant; return b }
pub fn ui_core_button_t.primary(self):ui_core_button_t { return self.variant(BUTTON_PRIMARY) }
pub fn ui_core_button_t.outline(self):ui_core_button_t { return self.variant(BUTTON_OUTLINE) }
pub fn ui_core_button_t.ghost(self):ui_core_button_t { return self.variant(BUTTON_GHOST) }
pub fn ui_core_button_t.danger(self):ui_core_button_t { return self.variant(BUTTON_DANGER) }
pub fn ui_core_button_t.link(self):ui_core_button_t { return self.variant(BUTTON_LINK) }
pub fn ui_core_button_t.small(self):ui_core_button_t { var b = self; b.state.size = UI_SIZE_SMALL; return b }
pub fn ui_core_button_t.large(self):ui_core_button_t { var b = self; b.state.size = UI_SIZE_LARGE; return b }
// Button::control_size (pub(crate)): the size of the control it sits in.
pub fn ui_core_button_t.control_size(self, int size):ui_core_button_t { var b = self; b.state.size = size; return b }
pub fn ui_core_button_t.w(self, sizing_t width):ui_core_button_t { var b = self; b.state.width = width; return b }
pub fn ui_core_button_t.w_fill(self):ui_core_button_t { return self.w(sizing_fill()) }
pub fn ui_core_button_t.focusable_when_disabled(self, bool on):ui_core_button_t { var b = self; b.state.focusable_when_disabled = on; return b }
// Button::loading: disabled while it works, though not dimmed.
pub fn ui_core_button_t.loading(self, bool loading):ui_core_button_t {
    var b = self
    b.state.loading = loading
    return b.disabled(loading)
}

// Button::icon: an icon before the text, icon_named(icons.ICON_*) or icon_bitmap(bitmap) (Rust:
// impl Into<IconSource>).
pub fn ui_core_button_t.icon(self, icon_source_t icon):ui_core_button_t {
    var b = self
    b.state.has_icon = true
    b.icon_source = icon
    return b
}

// Button::icon_end: an icon after the text.
pub fn ui_core_button_t.icon_end(self, icon_source_t icon):ui_core_button_t {
    var b = self
    b.state.has_icon_end = true
    b.icon_end_source = icon
    return b
}

// Button::icon_only: a square button showing only its icon. Its text still names it for
// assistive technology; give it a tooltip as well.
pub fn ui_core_button_t.icon_only(self):ui_core_button_t {
    var b = self
    b.state.icon_only = true
    return b
}

// Button::action: a click triggers `action` (action.x), the button is disabled while the action
// is, and the action's key is shown in its tooltip, which is its text unless it has one.
pub fn ui_core_button_t.action(self, u64 action):ui_core_button_t {
    var b = self
    var ui = b.ui
    var key = ui.ctx.actions.keymap.first_key(action, ui.is_apple)
    var enabled = ui.ctx.actions.enabled(action)
    if key.ok && !ui.element_has_tooltip(&b.el) { ui.element_tooltip_range(&b.el, b.text) }
    ui.element_tooltip_key(&b.el, key)
    b.has_action = true
    b.action_key = action
    b.action_shortcut = key
    return b.disabled(!enabled)
}

@ui_element(ui_core_button_t, self, button_show)

// For callers that place a built button: b.response().
pub fn ui_core_t.button_place(*self, ui_core_button_t b):ui_core_response_t {
    return b.response()
}

// Button::show (button.rs), placed by Element::place (ui_element.x).
pub fn ui_core_t.button_show(*self, ptr<ui_core_button_t> b):ui_core_response_t {
    var bs = b.state
    bs.disabled_by_parent = self.disabled_by_parent
    var dis = self.disabled
    bs.disabled = dis
    var id = self.next_id(UI_KIND_BUTTON)
    var focus_only = ui_button_focus_only(bs)
    var response = self.respond(id, !dis || focus_only)
    var focused = false
    var ring = 0.0 as f32
    if focus_only {
        var ff = self.focus_state(id, keyset_activate())
        focused = ff[0]
        ring = ff[1]
    } else {
        var tf = self.take_focus(id, keyset_activate())
        focused = tf[0]
        ring = tf[1]
    }
    if !dis && self.activated(focused) { response.activate() }
    if response.clicked && b.has_action { self.ctx.actions.trigger(b.action_key) }
    var hover_target = 0.0 as f32
    if response.hovered { hover_target = 1.0 }
    var hover = self.animate(id, 0, hover_target)
    var colors = ui_button_colors_ref(bs.variant, &self.theme, hover)
    var style = style_t{}
    style_defaults_on_zero(&style)
    ui_button_fill_style(&style, &bs, &self.theme, &colors, response.pressed, hover, ring)
    var node = self.open_box(&style, false)
    self.interactive(id, node)
    if focus_only {
        self.widget_add(id, node)
        self.focusables.push(ui_core_widget_t{id: id, node: node})
        self.ctx.add_focusable(id, node, true)
    }
    var font_size = self.theme.font_size + (1.0 as f32)
    if bs.size == UI_SIZE_SMALL { font_size = self.theme.font_size_sm } else if bs.size == UI_SIZE_MEDIUM { font_size = self.theme.font_size }
    var icon_size = font_size + 2.0
    // A loading button shows a spinner in place of its icon.
    var icon_only = bs.icon_only && (bs.loading || bs.has_icon)
    if bs.loading {
        self.spinner_leaf(icon_size, colors.text)
    } else if bs.has_icon {
        self.icon_slot(&b.icon_source, icon_size, colors.text)
    }
    if !icon_only {
        self.text_leaf_range(b.text, font_size, colors.text, false)
        if bs.has_icon_end { self.icon_slot(&b.icon_end_source, icon_size, colors.text) }
    }
    self.tree.close()
    var access = self.describe(id, node, ACCESS_ROLE_BUTTON)
    access.label = b.text
    access.disabled = dis
    access.focus_only = focus_only
    if b.has_action && b.action_shortcut.ok { access.set_shortcut(b.action_shortcut.value) }
    response.ring = ring
    return response
}

pub type ui_core_checkbox_t = struct {
    ptr<ui_core_t> ui
    ptr<bool> bound
    bool checked
    bool is_indeterminate
    ui_core_range_t text
    ui_element_t el
}

pub fn ui_core_t.checkbox(*self, bool checked, string text):ui_core_checkbox_t {
    var c = ui_core_checkbox_t{}
    c.ui = self
    c.checked = checked
    c.text = self.push_text( text)
    return c
}
pub fn ui_core_t.checkbox_mut(*self, ptr<bool> checked, string text):ui_core_checkbox_t {
    var c = ui_core_checkbox_t{}
    c.ui = self
    c.bound = checked
    c.checked = *checked
    c.text = self.push_text(text)
    return c
}
pub fn ui_core_checkbox_t.indeterminate(self, bool indeterminate):ui_core_checkbox_t {
    var c = self
    c.is_indeterminate = indeterminate
    return c
}
@ui_element(ui_core_checkbox_t, self, checkbox_show)

// For callers that hold the value themselves (Rust binds &mut bool, as checkbox_mut does): places
// `c` and gives its new state.
pub type ui_core_check_result_t = struct {
    bool checked
    ui_core_response_t response
}
pub fn ui_core_t.checkbox_place(*self, ui_core_checkbox_t c):ui_core_check_result_t {
    var checked = c.checked
    if c.bound == null { c.bound = &checked }
    var response = c.response()
    return ui_core_check_result_t{checked: *c.bound, response: response}
}

// Checkbox::show (checkbox.rs); a bound value takes the new state.
pub fn ui_core_t.checkbox_show(*self, ptr<ui_core_checkbox_t> c):ui_core_response_t {
    var dis = self.disabled
    var id = self.next_id( UI_KIND_CHECK)
    var response = self.respond( id, !dis)
    var fr = self.take_focus( id, keyset_activate())
    var focused = fr[0]
    var ring = fr[1]
    var state = checkbox_state_t{checked: c.checked, indeterminate: c.is_indeterminate}
    var activated = response.clicked
    if self.activated( focused) { activated = true }
    var frame = ui_checkbox_interact(state, activated)
    if frame.changed { response.changed = true }
    var filled_target = 0.0 as f32
    if frame.filled { filled_target = 1.0 }
    var checked_t = self.animate( id, 0, filled_target)
    var mixed_target = 0.0 as f32
    if frame.mixed { mixed_target = 1.0 }
    var mixed_t = self.animate( id, 1, mixed_target)
    var hover = self.fade( id, 2, response.hovered && !dis, 1.0)
    var theme = &self.theme
    var style = style_t{}
    style_defaults_on_zero(&style)
    style.direction = DIRECTION_ROW
    style.cross = ALIGN_CENTER
    style.gap = 8.0 as f32
    if dis {
        var o = theme.disabled_opacity
        if o < 0.0 as f32 { o = 0.0 as f32 }
        if o > 1.0 as f32 { o = 1.0 as f32 }
        style.opacity = o
    }
    var node = self.open_box(&style, false)
    self.interactive( id, node)
    var size = theme.font_size + 2.0 as f32
    var box = style_t{}
    style_defaults_on_zero(&box)
    box.width = sizing_t{kind: SIZING_FIXED, value: size}
    box.height = box.width
    box.radius = render.corners_t{top_left: theme.radius_sm, top_right: theme.radius_sm, bottom_right: theme.radius_sm, bottom_left: theme.radius_sm}
    if ring > 0.0 as f32 {
        box.has_ring = true
        box.ring_width = 3.0 as f32
        box.ring_color = render.color_t{r: theme.ring.r, g: theme.ring.g, b: theme.ring.b, a: theme.ring.a * ring}
    }
    var box_content = ui_core_content_t{}
    box_content.kind = UI_CORE_CONTENT_CHECK
    box_content.check_checked = checked_t
    box_content.check_mixed = mixed_t
    box_content.check_hover = hover
    self.leaf_at(&box, 0.0, 0.0, &box_content)
    self.text_leaf_range( c.text, theme.font_size, theme.foreground, false)
    self.tree.close()
    var access = self.describe(id, node, ACCESS_ROLE_CHECK_BOX)
    access.label = c.text
    access.set_toggled(frame.checked)
    access.mixed = frame.mixed
    access.disabled = dis
    response.ring = ring
    if c.bound != null && frame.changed { *c.bound = frame.checked }
    return response
}

pub type ui_core_switch_t = struct {
    ptr<ui_core_t> ui
    ptr<bool> bound
    bool on
    ui_core_range_t text
    f32 min_width
    f32 min_height
    ui_element_t el
}

pub fn ui_core_t.switch(*self, bool on, string text):ui_core_switch_t {
    var s = ui_core_switch_t{}
    s.ui = self
    s.on = on
    s.text = self.push_text( text)
    return s
}
pub fn ui_core_t.switch_mut(*self, ptr<bool> on, string text):ui_core_switch_t {
    var s = ui_core_switch_t{}
    s.ui = self
    s.bound = on
    s.on = *on
    s.text = self.push_text(text)
    return s
}
pub fn ui_core_switch_t.min_w(self, f32 width):ui_core_switch_t {
    var s = self
    s.min_width = ui_switch_target_min(width)
    return s
}
pub fn ui_core_switch_t.min_h(self, f32 height):ui_core_switch_t {
    var s = self
    s.min_height = ui_switch_target_min(height)
    return s
}
@ui_element(ui_core_switch_t, self, switch_show)

// As checkbox_place.
pub type ui_core_switch_result_t = struct {
    bool on
    ui_core_response_t response
}
pub fn ui_core_t.switch_place(*self, ui_core_switch_t s):ui_core_switch_result_t {
    var on = s.on
    if s.bound == null { s.bound = &on }
    var response = s.response()
    return ui_core_switch_result_t{on: *s.bound, response: response}
}

// Switch::show (switch.rs); a bound value takes the new state.
pub fn ui_core_t.switch_show(*self, ptr<ui_core_switch_t> s):ui_core_response_t {
    var dis = self.disabled
    var id = self.next_id( UI_KIND_SWITCH)
    var response = self.respond( id, !dis)
    var fr = self.take_focus( id, keyset_activate())
    var focused = fr[0]
    var ring = fr[1]
    var on = s.on
    var changed = false
    if response.clicked { changed = true }
    if self.activated( focused) { changed = true }
    if changed {
        on = !on
        response.changed = true
    }
    var on_target = 0.0 as f32
    if on { on_target = 1.0 }
    var on_t = self.animate( id, 0, on_target)
    var hover = self.fade( id, 1, response.hovered && !dis, 1.0)
    var press = self.fade( id, 2, response.pressed && !dis, 1.0)
    var theme = self.theme
    var has_label = false
    if s.text.end > s.text.start { has_label = true }
    var style = ui_switch_style(theme, s.min_width, s.min_height, has_label, dis)
    var node = self.open_plain(style)
    if !dis { self.widget_add( id, node) }
    var track_style = style_default().w_px(ui_switch_track_width()).h_px(ui_switch_track_height()).rounded(10.0).focus_ring(theme, ring)
    var track_content = ui_core_content_t{}
    track_content.kind = UI_CORE_CONTENT_SWITCH
    track_content.switch_on = on_t
    track_content.switch_hover = hover
    track_content.switch_press = press
    track_content.thumb = ui_switch_thumb_color(theme, on_t)
    var track = self.leaf( track_style, 0.0, 0.0, track_content)
    self.text_leaf_range( s.text, theme.font_size, theme.foreground, false)
    self.tree.close()
    var focus_node = node
    if ui_switch_focus_on_track(s.min_width, s.min_height) { focus_node = track }
    self.focus_order( id, focus_node)
    var access = self.describe(id, node, ACCESS_ROLE_SWITCH)
    access.label = s.text
    access.set_toggled(on)
    access.disabled = dis
    response.ring = ring
    if s.bound != null && changed { *s.bound = on }
    return response
}

pub type ui_core_toggle_t = struct {
    ptr<ui_core_t> ui
    ptr<bool> bound
    bool pressed
    ui_core_range_t text
    toggle_state_t state
    ui_element_t el
}

pub fn ui_core_t.toggle(*self, bool pressed, string text):ui_core_toggle_t {
    var t = ui_core_toggle_t{}
    t.ui = self
    t.pressed = pressed
    t.state = toggle_state_new()
    t.text = self.push_text( text)
    return t
}
pub fn ui_core_t.toggle_mut(*self, ptr<bool> pressed, string text):ui_core_toggle_t {
    var t = ui_core_toggle_t{}
    t.ui = self
    t.bound = pressed
    t.pressed = *pressed
    t.state = toggle_state_new()
    t.text = self.push_text(text)
    return t
}
pub fn ui_core_toggle_t.outline(self):ui_core_toggle_t {
    var t = self
    t.state.outline = true
    return t
}
pub fn ui_core_toggle_t.small(self):ui_core_toggle_t {
    var t = self
    t.state.size = UI_SIZE_SMALL
    return t
}
pub fn ui_core_toggle_t.large(self):ui_core_toggle_t {
    var t = self
    t.state.size = UI_SIZE_LARGE
    return t
}
@ui_element(ui_core_toggle_t, self, toggle_show)

// As checkbox_place.
pub type ui_core_toggle_result_t = struct {
    bool pressed
    ui_core_response_t response
}
pub fn ui_core_t.toggle_place(*self, ui_core_toggle_t t):ui_core_toggle_result_t {
    var pressed = t.pressed
    if t.bound == null { t.bound = &pressed }
    var response = t.response()
    return ui_core_toggle_result_t{pressed: *t.bound, response: response}
}

// Toggle::show (toggle.rs); a bound value takes the new state.
pub fn ui_core_t.toggle_show(*self, ptr<ui_core_toggle_t> tg):ui_core_response_t {
    var dis = self.disabled
    var id = self.next_id( UI_KIND_BUTTON)
    var response = self.respond( id, !dis)
    var fr = self.take_focus( id, keyset_activate())
    var focused = fr[0]
    var ring = fr[1]
    var changed = false
    if response.clicked { changed = true }
    if self.activated( focused) { changed = true }
    if changed { response.changed = true }
    var pressed = tg.pressed
    if changed { pressed = !pressed }
    var on_target = 0.0 as f32
    if pressed { on_target = 1.0 }
    var on = self.animate( id, 0, on_target)
    var hover_target = 0.0 as f32
    if response.hovered { hover_target = 1.0 }
    var hover = self.animate( id, 1, hover_target)
    var theme = self.theme
    var rest = theme.muted.alpha(hover)
    var background = rest.mix(theme.secondary, on)
    var lit = hover
    if on > lit { lit = on }
    var color = theme.muted_foreground.mix(theme.foreground, lit)
    var height = ui_size_height(tg.state.size, theme)
    var px = ui_size_padding(tg.state.size, theme) * 10.0 / 14.0
    var style = style_row().px(px).with_gap(theme.spacing * 0.75).bg(background).center().h_px(height).rounded(theme.radius)
    if tg.state.outline { style = style.border(1.0, theme.border_strong) }
    style = style.focus_ring(theme, ring).dimmed(theme, dis)
    var node = self.open_plain(style)
    if !dis { self.widget_add( id, node) }
    var font_size = ui_size_font(tg.state.size, theme)
    self.text_leaf_range( tg.text, font_size, color, false)
    self.tree.close()
    self.focus_order( id, node)
    var access = self.describe(id, node, ACCESS_ROLE_BUTTON)
    access.label = tg.text
    access.set_toggled(pressed)
    access.disabled = dis
    response.ring = ring
    if tg.bound != null && changed { *tg.bound = pressed }
    return response
}

// ---------------------------------------------------------------------------
// Radio paint (paint.rs radio()); Ui::radio is in core/ui_radio.x
// ---------------------------------------------------------------------------

// ---------------------------------------------------------------------------
// Image content (ui/image.rs Bitmap + Content::Image)
// ---------------------------------------------------------------------------

pub type ui_core_image_t = struct {
    ptr<ui_core_t> ui
    bitmap_t bitmap
    sizing_t width
    sizing_t height
    string alt_text
    ui_core_range_t alt_range
    ui_element_t el
}

pub fn ui_core_t.image(*self, bitmap_t bitmap):ui_core_image_t {
    var img = ui_core_image_t{}
    img.ui = self
    img.bitmap = bitmap
    img.width = sizing_fit()
    img.height = sizing_fit()
    return img
}
pub fn ui_core_image_t.size(self, sizing_t width, sizing_t height):ui_core_image_t {
    var img = self
    img.width = width
    img.height = height
    return img
}
pub fn ui_core_image_t.w(self, sizing_t width):ui_core_image_t {
    var img = self
    img.width = width
    return img
}
pub fn ui_core_image_t.h(self, sizing_t height):ui_core_image_t {
    var img = self
    img.height = height
    return img
}
pub fn ui_core_image_t.w_fill(self):ui_core_image_t { return self.w(sizing_fill()) }
pub fn ui_core_image_t.h_fill(self):ui_core_image_t { return self.h(sizing_fill()) }
pub fn ui_core_image_t.alt(self, string text):ui_core_image_t {
    var img = self
    img.alt_text = text
    img.alt_range = self.ui.push_text(text)
    return img
}
@ui_element(ui_core_image_t, self, image_show)

// For callers that place a built image: img.response().
pub fn ui_core_t.image_place(*self, ui_core_image_t img):ui_core_response_t {
    return img.response()
}

// A leaf of `w` x `h` that shows `bitmap`.
pub fn ui_core_t.image_leaf(*self, ptr<style_t> style, f32 w, f32 h, ptr<bitmap_t> bitmap, string alt_text):u32 {
    var content = ui_core_content_t{}
    content.kind = UI_CORE_CONTENT_IMAGE
    content.payload = self.images.len() as u32
    var shown = frame_vec_append_raw(&self.images)
    shown.bitmap = *bitmap
    shown.alt_text = alt_text
    shown.node = self.tree.nodes.len() as u32
    return self.leaf_at(style, w, h, &content)
}

// Image::show: Image kind id, Style w/h sizing, leaf content = bitmap pixel
// size, Content::Image(bitmap), and a decoration widget registration.
pub fn ui_core_t.image_show(*self, ptr<ui_core_image_t> img):ui_core_response_t {
    var id = self.next_id( UI_KIND_IMAGE)
    var response = self.respond( id, !self.disabled)
    var style = style_default().w(img.width).h(img.height)
    var node = self.image_leaf(&style, img.bitmap.width as f32, img.bitmap.height as f32, &img.bitmap, img.alt_text)
    // Ui::decoration: its presses go to the widget around it.
    self.widget_add(id, node)
    self.ctx.register_decoration(id, node)
    if img.alt_range.end > img.alt_range.start {
        var access = self.describe(id, node, ACCESS_ROLE_IMAGE)
        access.label = img.alt_range
    }
    return response
}
