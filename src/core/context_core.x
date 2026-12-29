mod core

import allocator as ac
import libc
import cpui.src.render

// Core of crates/cpui/src/context.rs Context: frame/pass lifecycle, input event
// distribution, hover/press state, keyboard/focus flow, modal and dialog state,
// scroll requests/routing and clipboard handoff.
//
// Omitted (kept in other ports or not yet modeled): paint tree/elements/strings,
// incremental damage, animations, theme fade, accessibility, IME, text editing,
// drag & drop, virtual lists, inertia/wheel-notch gliding, pointer-inside layer
// parents, tooltip labels, actions (Keymap triggers),
// style/widget construction. Scroll state fields are the existing scroll_state_t;
// focus request/target state is the existing context_focus_state_t.

pub const CONTEXT_MAX_PASSES = 4

fn context_core_double_click_time():f32 { return 0.5 as f32 }
fn context_core_double_click_distance():f32 { return 4.0 as f32 }
fn context_core_end_slack():f32 { return 1.0 as f32 }

fn context_core_clampf(f32 v, f32 lo, f32 hi):f32 {
    var out = v
    if out < lo { out = lo }
    if out > hi { out = hi }
    return out
}

// Nax vec<T> has no truncate/clear; reuse its storage by zeroing length.
// All vectors reset below hold plain values (no owned string/vec fields).
type context_core_vec_header_t = struct {
    anyptr data
    i64 length
    i64 capacity
    i64 element_size
    i64 hash
    anyptr allocator
}
fn context_core_clear_u64(ptr<vec<u64>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_f32(ptr<vec<f32>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_u32(ptr<vec<u32>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_hits(ptr<vec<hit_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_press(ptr<vec<context_press_through_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_focusable(ptr<vec<focusable_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_parts(ptr<vec<focus_part_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_focus_request(ptr<vec<context_focus_request_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_tooltip_labels(ptr<vec<context_tooltip_label_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_decorations(ptr<vec<context_decoration_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_scroll_request(ptr<vec<context_scroll_request_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_layout_node(ptr<vec<context_layout_node_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_clear_scroll_node(ptr<vec<context_scroll_node_t>> v):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = 0
}
fn context_core_set_dialog_len(ptr<vec<context_dialog_entry_t>> v, int n):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = n as i64
}
fn context_core_set_scroll_len(ptr<vec<context_scroll_entry_t>> v, int n):void {
    var h = v as anyptr as ptr<context_core_vec_header_t>
    h.length = n as i64
}

fn context_core_vec_has_u64(vec<u64> values, u64 id):bool {
    for var i = 0; i < values.len(); i += 1 {
        if values[i] == id { return true }
    }
    return false
}
pub type context_scroll_entry_t = struct {
    u64 id
    scroll_state_t state
    // This build knew how far there is to scroll (foresee_extent): what it was before, for a layout that finds the area
    // in another size.
    bool foreseen
    f32 offset_was
    f32 extent_was
}
pub type context_dialog_entry_t = struct {
    u64 id
    context_dialog_state_t state
}
pub type context_rect_entry_t = struct {
    u64 id
    render.rect_t visible
    render.rect_t full
}
pub type context_press_through_t = struct {
    u64 id
    u64 owner
}
pub type context_scroll_request_t = struct {
    u64 id
    f32 offset
}
pub type context_layout_node_t = struct {
    u32 parent
    bool has_float
    bool has_pin
    bool clip_style
    bool clips_x
    edges_t padding
    render.rect_t rect
    render.rect_t clip
    bool pans
    i32 scroll_x
    i32 scroll_y
}
pub fn context_layout_node_t.clip_rect(self, render.rect_t r):render.rect_t {
    if self.clip_style { return r.intersect(self.rect) }
    if self.clips_x { return r.intersect(render.rect_new(self.rect.x, r.y, self.rect.w, r.h)) }
    return r
}
pub fn context_layout_node_t.content_in(self, render.rect_t r):render.rect_t {
    var pad = self.padding
    return render.rect_new(r.x + pad.left, r.y + pad.top, r.w - pad.left - pad.right, r.h - pad.top - pad.bottom)
}
pub type context_scroll_node_t = struct {
    u32 node
    bool horizontal
    u64 id
}
pub type context_tooltip_label_t = struct {
    u64 id
    u32 node
}
pub type context_decoration_t = struct {
    u64 id
    u32 node
}
pub type context_hover_t = struct {
    bool has_widget
    u64 widget
    bool has_decoration
    u64 decoration
    bool has_scroll_y
    u64 scroll_y
    bool has_scroll_x
    u64 scroll_x
    bool has_tooltip
    u64 tooltip
    bool has_edge_y
    u64 edge_y
    bool has_edge_x
    u64 edge_x
}
pub type context_core_output_t = struct {
    bool repaint
    bool has_clipboard
    string clipboard
    bool has_clipboard_image
    clipboard_image_t clipboard_image
    bool writes_image
    bool has_wake
    f64 wake
    // FrameOutput::drag_window, title_bar_double_click and window_menu (Container::drag_window).
    bool drag_window
    bool title_bar_double_click
    bool has_window_menu
    f32 window_menu_x
    f32 window_menu_y
}

pub type context_core_t = struct {
    input_frame_t input
    context_focus_state_t focus
    // The window's title and badge and this frame's window requests (context_window_requests.x).
    context_window_requests_t window_requests
    // Frame timing and the focus inspector (context_inspect.x).
    context_inspect_t inspection
    // The themes, appearance, text scale and theme fade (context_theme_state.x).
    context_theme_state_t settings
    // Context::translations_seen: the revision of the installed translations last followed.
    u64 translations_seen
    // The insets, the title bar, where the window is, the windows open and asked to open, the
    // screens and the file dialog asked for (context_window_state.x).
    context_window_state_t window_state

    u64 frames
    f32 dt
    f32 frame_dt
    bool has_last_time
    f64 last_time
    f64 epoch
    bool repaint
    bool relayout
    // Context::built_size: the logical window size the last pass was built for.
    bool has_built_size
    f32 built_w
    f32 built_h
    // A canvas or custom area that tracks the pointer is under it (Canvas::track_pointer), so every move
    // asks for a frame: pointer_moved.
    bool pointer_tracked
    bool has_wake
    f64 wake_time
    // Theme::motion_enabled(MotionEffect::Scroll), from the theme each frame.
    bool scroll_motion
    u64 stat_hover_updates
    u64 stat_scroll_routes
    u64 stat_scroll_steps

    // Snapshot of the previous layout, supplied by the layout layer.
    vec<hit_t> hits
    vec<hit_t> scroll_hits
    vec<hit_t> scroll_hits_x
    vec<context_rect_entry_t> rects
    id_index_t rect_index
    // While a layout is published: the ids of `rects` come as those of the layout before, of which the first
    // rects_now are of this one.
    bool rects_follow
    int rects_now
    int rects_next
    // Context::local_rects (context_transform.x): the local full rect and transform of widgets
    // inside transformed subtrees; and the laid-out nodes' transforms (Tree::transforms) and child
    // transforms (scale 0 for none) for focus reveal, empty without transforms.
    vec<context_local_rect_t> local_rects
    id_index_t local_index
    vec<layout_transform_t> layout_transforms
    vec<layout_transform_t> layout_child_transforms
    // The transform of the scroll area layout_scroll_drawn records (zero is identity).
    layout_transform_t scroll_transform
    vec<u32> layers
    // Context::layer_parents: the layer each layer was declared in (the base maps to itself).
    vec<u16> layer_parents
    vec<f32> opacities
    vec<context_scroll_entry_t> scrolls
    vec<context_press_through_t> pressed_through
    // Decorations and widgets are those pressed_through was worked out for, and where they were.
    bool press_through_stays
    // Context::node_widgets: the widget of each node, kept between frames for
    // press_through_decorations.
    vec<u64> node_widgets
    f32 layout_scale
    // The nodes of the last layout, once something asked for them (take_layout); until then where they are.
    vec<context_layout_node_t> layout_nodes
    ptr<layout_tree_t> laid_out
    ptr<vec<render.rect_t>> laid_out_clips
    vec<context_scroll_node_t> scroll_nodes
    vec<context_scroll_request_t> reveal_changes
    bool reveal_override
    // Context::reveal: a widget Ui::scroll_into_view asked to show this pass.
    bool has_reveal
    u64 reveal

    // Hover, press and click state.
    bool has_hot
    u64 hot
    bool has_hot_decoration
    u64 hot_decoration
    bool has_hot_scroll_y
    u64 hot_scroll_y
    bool has_hot_scroll_x
    u64 hot_scroll_x
    bool has_hot_tooltip
    u64 hot_tooltip
    bool has_hot_edge_y
    u64 hot_edge_y
    bool has_hot_edge_x
    u64 hot_edge_x
    bool has_active
    u64 active
    bool has_touched
    u64 touched
    bool has_clicked
    u64 clicked
    bool has_released
    u64 released
    bool has_secondary
    u64 secondary
    bool has_middle_active
    u64 middle_active
    bool has_middle_clicked
    u64 middle_clicked
    u32 clicks
    bool has_last_press
    f64 last_press_time
    f32 last_press_x
    f32 last_press_y
    bool moves_window
    bool drag_window
    bool has_menu_held
    u64 menu_held
    bool has_press_started
    u64 press_started
    bool touch_scrolling
    // Context::pointer_outside: a press holds the pointer past the window's edge, where nothing is
    // hovered (pointer_left).
    bool pointer_outside
    bool tooltip_pressed
    bool has_tooltip_at
    f64 tooltip_at
    bool has_tooltip_hidden
    u64 tooltip_hidden
    vec<context_tooltip_label_t> tooltip_labels
    // The nodes of focusable links in paragraphs, whose focus rect is the link's, not the node's.
    vec<u32> rich_focus_nodes
    vec<context_decoration_t> decorations
    vec<focusable_t> layout_widgets
    bool has_hot_since
    f64 hot_since
    // Context::pointer_before / pointer_move: the pointer the frame before, and when it last
    // moved to another point and how far.
    bool has_pointer_before
    f32 pointer_before_x
    f32 pointer_before_y
    bool has_pointer_move
    f64 pointer_move_at
    f32 pointer_move_dx
    f32 pointer_move_dy
    // Context::keyboard_activation: the widget Space or Enter activated this pass.
    bool has_keyboard_activation
    u64 keyboard_activation
    // Context::composite: whether the widget being placed is made of parts, as a combobox is.
    bool composite
    // Context::maximize_button: the widget marked as the window's maximize button this build.
    bool has_maximize_button
    u64 maximize_button
    // Context::first_control: the first control placed since a field began, enabled or not.
    bool has_first_control
    u64 first_control
    bool has_last_pointer
    f32 last_pointer_x
    f32 last_pointer_y
    bool focus_claimed
    bool has_tabbed
    u64 tabbed
    vec<u64> tab_skipped
    vec<u64> focus_holders
    vec<u64> focus_held
    vec<focusable_t> menu_items_before
    vec<focus_part_t> parts_before
    u64 handled
    u64 handling
    bool ends_press
    bool pass_focus_has
    u64 pass_focus

    // Modal and dialog state.
    bool has_modal
    u32 modal
    bool modal_before
    bool modal_focus_restored
    vec<context_dialog_entry_t> dialogs
    bool has_entry_focus
    context_dialog_focus_t entry_focus
    vec<u64> dismissed
    vec<u64> closers
    // The node each closer was laid out as (Context::closers' Option<u32>), layout_none() if none.
    vec<u32> closer_nodes
    bool has_escape_target
    u64 escape_target

    // Scroll requests and gesture ownership.
    vec<context_scroll_request_t> offset_requests
    vec<context_scroll_request_t> focus_offsets
    vec<u64> end_requests
    vec<u64> sticky
    bool has_gesture_y
    u64 gesture_y_id
    f64 gesture_y_at
    bool has_gesture_x
    u64 gesture_x_id
    f64 gesture_x_at
    // Context::inertia: the fling after a touch drag and the glide of a wheel's notches, down
    // ([0]) and across ([1]).
    [inertia_t; 2] inertia
    // Context::scroll_flow (ScrollFlow): a trackpad gesture whose phases the platform reports
    // keeps to the area it began in, down and across, through the momentum after the fingers lift.
    bool flow_has_owner_y
    u64 flow_owner_y
    bool flow_has_owner_x
    u64 flow_owner_x
    bool flow_active
    bool flow_has_ended
    f64 flow_ended
    bool flow_swapped
    // Context::row_goals (ui/list.rs): the rows smooth lists glide to.
    vec<context_row_goal_t> row_goals
    // Context::snaps: the areas of this build that come to rest on a child, and on which part.
    vec<context_snap_t> snaps
    // Context::title_bar_widgets, title_bar_double_click and window_menu (Container::drag_window).
    vec<u64> title_bar_widgets
    bool title_bar_double_click
    bool has_window_menu
    f32 window_menu_x
    f32 window_menu_y

    // Clipboard handoff for the frame output.
    bool has_clipboard
    string clipboard
    // The memory of `clipboard`, which the output shows after the frame ended.
    string clipboard_copy
    bool has_clipboard_image
    clipboard_image_t clipboard_image
    bool writes_image
    context_damage_state_t damage

    // Accessibility (access.rs): what widgets recorded this build, and the actions
    // assistive technology asked for, waiting for a pass.
    vec<access_t> access
    vec<access_request_t> access_requests
    int access_request_head
    bool has_access_value
    u64 access_value_id
    string access_value
    bool has_assistive_focus
    u64 assistive_focus
    // Indices of the options noted off this build (Ui::note_off), in runs.
    vec<u32> disabled_items
    // Dates disabled this build (calendar.rs note_dates), in runs.
    vec<date_t> disabled_days
    // The toasts queued (toast.rs), where they show (TOAST_*) and the app's bars they keep clear of.
    vec<ui_toast_entry_t> toasts
    int toast_position
    edges_t toast_insets
    // Widgets Tab reaches while an ancestor that shows them is visible (toast.rs).
    vec<ui_reveal_gate_t> reveal_on_focus
    // Culled rows of this build: (id, node, top, bottom) of their window (ui/list.rs).
    vec<context_culled_t> culled
    // Rows asked to show, for virtual lists; the last request for a list counts.
    vec<context_row_request_t> row_requests
    // Context::lists: what lists whose rows differ in height or have keys keep between passes.
    vec<context_list_t> lists
    // Context::row_scopes: the scopes of the keyed rows planned this pass.
    vec<u64> row_scopes
    // Context::toggles and Context::inside (context.rs).
    vec<context_toggle_t> toggles
    id_index_t toggle_index
    int toggles_gone
    vec<context_inside_t> inside
    id_index_t inside_index
    // The text inputs' carets, histories, wrapped lines, requests and the rest (ui_text_input.x).
    ui_text_inputs_t text_inputs
    // Context::pending_drag, drag, drag_out, drag_out_source, drag_out_over (ui_drag.x).
    ui_drag_state_t drags
    // Context::tree_lines and last_tree_lines (ui/tree.rs): the rows of the trees declared this
    // pass, and last pass's, for keyboard handling.
    vec<tree_line_t> tree_lines
    vec<tree_line_t> last_tree_lines
    // Context::triggered, triggering, actions_off, actions_set and keymap (action.x).
    context_actions_t actions
    // Context::cursor: the pointer's icon this pass (a CURSOR_*), FrameOutput::cursor.
    int cursor
    // Context::grabbers: widgets a press drags, not the window under them (Ui::grab).
    vec<u64> grabbers
    // Context::pinchers: widgets that asked for pinches this build (Ui::pinch_on); pinched, the one
    // this frame's pinch zooms (context_pinch.x).
    vec<u64> pinchers
    bool has_pinched
    u64 pinched
    // Context::selectables, text_selection, edit_command and touch (context/text.rs, touch.rs).
    vec<ui_core_widget_t> selectables
    context_text_selection_t text_selection
    context_edit_command_t edit_command
    touch_selection_t touch
}

pub fn context_core_new():context_core_t {
    return context_core_t{
        input: input_frame_new(),
        clipboard_copy: '',
        window_requests: context_window_requests_t{title: context_shown_t{text: ''}, badge: context_shown_t{text: ''}},
        inspection: context_inspect_new(),
        settings: context_theme_state_new(theme_light(true)),
        window_state: context_window_state_new(),
        focus: context_focus_state_new(),
        text_inputs: ui_text_inputs_new(),
        scroll_motion: true,
        hits: vec<hit_t>.alloc(&ac.heap, hit_t{}, 0),
        scroll_hits: vec<hit_t>.alloc(&ac.heap, hit_t{}, 0),
        scroll_hits_x: vec<hit_t>.alloc(&ac.heap, hit_t{}, 0),
        rects: vec<context_rect_entry_t>.alloc(&ac.heap, context_rect_entry_t{}, 0),
        rect_index: id_index_new(),
        local_rects: vec<context_local_rect_t>.alloc(&ac.heap, context_local_rect_t{}, 0),
        local_index: id_index_new(),
        layout_transforms: vec<layout_transform_t>.alloc(&ac.heap, layout_transform_t{}, 0),
        layout_child_transforms: vec<layout_transform_t>.alloc(&ac.heap, layout_transform_t{}, 0),
        layers: vec<u32>.alloc(&ac.heap, 0, 0),
        opacities: vec<f32>.alloc(&ac.heap, 0.0 as f32, 0),
        scrolls: vec<context_scroll_entry_t>.alloc(&ac.heap, context_scroll_entry_t{}, 0),
        pressed_through: vec<context_press_through_t>.alloc(&ac.heap, context_press_through_t{}, 0),
        node_widgets: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        layout_scale: 1.0 as f32,
        layout_nodes: vec<context_layout_node_t>.alloc(&ac.heap, context_layout_node_t{}, 0),
        scroll_nodes: vec<context_scroll_node_t>.alloc(&ac.heap, context_scroll_node_t{}, 0),
        tooltip_labels: vec<context_tooltip_label_t>.alloc(&ac.heap, context_tooltip_label_t{}, 0),
        rich_focus_nodes: vec<u32>.alloc(&ac.heap, 0 as u32, 0),
        decorations: vec<context_decoration_t>.alloc(&ac.heap, context_decoration_t{}, 0),
        layout_widgets: vec<focusable_t>.alloc(&ac.heap, focusable_t{}, 0),
        reveal_changes: vec<context_scroll_request_t>.alloc(&ac.heap, context_scroll_request_t{}, 0),
        tab_skipped: vec<u64>.alloc(&ac.heap, 0, 0),
        focus_holders: vec<u64>.alloc(&ac.heap, 0, 0),
        focus_held: vec<u64>.alloc(&ac.heap, 0, 0),
        menu_items_before: vec<focusable_t>.alloc(&ac.heap, focusable_t{}, 0),
        parts_before: vec<focus_part_t>.alloc(&ac.heap, focus_part_t{}, 0),
        dialogs: vec<context_dialog_entry_t>.alloc(&ac.heap, context_dialog_entry_t{}, 0),
        dismissed: vec<u64>.alloc(&ac.heap, 0, 0),
        closers: vec<u64>.alloc(&ac.heap, 0, 0),
        closer_nodes: vec<u32>.alloc(&ac.heap, 0, 0),
        layer_parents: vec<u16>.alloc(&ac.heap, 0, 0),
        offset_requests: vec<context_scroll_request_t>.alloc(&ac.heap, context_scroll_request_t{}, 0),
        focus_offsets: vec<context_scroll_request_t>.alloc(&ac.heap, context_scroll_request_t{}, 0),
        end_requests: vec<u64>.alloc(&ac.heap, 0, 0),
        sticky: vec<u64>.alloc(&ac.heap, 0, 0),
        clipboard_image: clipboard_image_empty(),
        damage: context_damage_state_new(),
        access: vec<access_t>.alloc(&ac.heap, access_t{}, 0),
        access_requests: vec<access_request_t>.alloc(&ac.heap, access_request_t{}, 0),
        disabled_items: vec<u32>.alloc(&ac.heap, 0, 0),
        disabled_days: vec<date_t>.alloc(&ac.heap, date_t{}, 0),
        toasts: vec<ui_toast_entry_t>.alloc(&ac.heap, ui_toast_entry_t{}, 0),
        toast_position: TOAST_BOTTOM_RIGHT,
        reveal_on_focus: vec<ui_reveal_gate_t>.alloc(&ac.heap, ui_reveal_gate_t{}, 0),
        culled: vec<context_culled_t>.alloc(&ac.heap, context_culled_t{}, 0),
        row_requests: vec<context_row_request_t>.alloc(&ac.heap, context_row_request_t{}, 0),
        lists: vec<context_list_t>.alloc(&ac.heap, context_list_t{}, 0),
        row_scopes: vec<u64>.alloc(&ac.heap, 0, 0),
        toggles: vec<context_toggle_t>.alloc(&ac.heap, context_toggle_t{}, 0),
        toggle_index: id_index_new(),
        inside: vec<context_inside_t>.alloc(&ac.heap, context_inside_t{}, 0),
        inside_index: id_index_new(),
        tree_lines: vec<tree_line_t>.alloc(&ac.heap, tree_line_t{}, 0),
        last_tree_lines: vec<tree_line_t>.alloc(&ac.heap, tree_line_t{}, 0),
        actions: context_actions_new(),
        cursor: CURSOR_DEFAULT,
        grabbers: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        pinchers: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
        selectables: vec<ui_core_widget_t>.alloc(&ac.heap, ui_core_widget_t{}, 0),
        touch: touch_selection_new(),
        row_goals: vec<context_row_goal_t>.alloc(&ac.heap, context_row_goal_t{}, 0),
        snaps: vec<context_snap_t>.alloc(&ac.heap, context_snap_t{}, 0),
        title_bar_widgets: vec<u64>.alloc(&ac.heap, 0 as u64, 0),
    }
}

// ---- Layout snapshot helpers (normally filled by after_layout / UI build) ----

pub fn context_core_t.add_hit(*self, u64 id, render.rect_t rect, u16 layer):void {
    self.hits.push(hit_t{id: id, rect: rect, layer: layer})
}
pub fn context_core_t.add_scroll_hit(*self, u64 id, render.rect_t rect, u16 layer, bool horizontal):void {
    if horizontal { self.scroll_hits_x.push(hit_t{id: id, rect: rect, layer: layer}) } else { self.scroll_hits.push(hit_t{id: id, rect: rect, layer: layer}) }
}
pub fn context_core_t.set_widget_rect(*self, u64 id, render.rect_t visible, render.rect_t full):void {
    var at = self.rects_now
    if !self.rects_follow || at >= self.rects.len() || self.rects[at].id != id {
        at = self.rect_at(id)
        if at < 0 {
            self.rects_part()
            self.rect_index.insert(id, self.rects.len())
            self.rects.push(context_rect_entry_t{id: id, visible: visible, full: full})
            return
        }
    } else {
        self.rects_now = at + 1
    }
    var entry = &self.rects[at]
    entry.visible = visible
    entry.full = full
}

// The place of `id` in rects, or -1.
// rect_at for widgets asked for in turn, which mostly lie one behind the other.
fn context_core_t.rect_next(*self, u64 id):int {
    var at = self.rects_next
    if at >= self.rects.len() || self.rects[at].id != id { at = self.rect_index.find(id) }
    if at < 0 || (self.rects_follow && at >= self.rects_now) { return -1 }
    self.rects_next = at + 1
    return at
}

fn context_core_t.rect_at(*self, u64 id):int {
    var at = self.rect_index.find(id)
    if self.rects_follow && at >= self.rects_now { return -1 }
    return at
}

// The rects of the layout that is published next replace these. Mostly the same widgets come in the same order, and
// then the index stays.
fn context_core_t.rects_begin(*self):void {
    self.rects_follow = true
    self.rects_now = 0
}

// No more rects come as in the layout before: those left of it go.
fn context_core_t.rects_part(*self):void {
    if !self.rects_follow { return }
    self.rects_follow = false
    if self.rects_now == self.rects.len() { return }
    frame_vec_truncate(&self.rects, self.rects_now)
    self.rect_index.clear()
    for var i = 0; i < self.rects_now; i += 1 {
        self.rect_index.insert(self.rects[i].id, i)
    }
}

pub fn context_core_t.has_rect(*self, u64 id):bool {
    return self.rect_at(id) >= 0
}
pub fn context_core_t.full_rect_of(*self, u64 id):(bool, render.rect_t) {
    var at = self.rect_at(id)
    if at >= 0 { return (true, self.rects[at].full) }
    return (false, render.rect_t{})
}
pub fn context_core_t.visible_rect_of(*self, u64 id):(bool, render.rect_t) {
    var at = self.rect_at(id)
    if at >= 0 { return (true, self.rects[at].visible) }
    return (false, render.rect_t{})
}
pub fn context_core_t.set_layer(*self, u32 node, u32 layer):void {
    for self.layers.len() <= node as int {
        self.layers.push(0)
    }
    self.layers[node as int] = layer
}
pub fn context_core_t.set_opacity(*self, u32 node, f32 opacity):void {
    for self.opacities.len() <= node as int {
        self.opacities.push(1.0 as f32)
    }
    self.opacities[node as int] = opacity
}
pub fn context_core_t.layer_of_node(*self, u32 node):u16 {
    if (node as int) < self.layers.len() { return self.layers[node as int] as u16 }
    return 0
}
pub fn context_core_t.opacity_of_node(*self, u32 node):f32 {
    if (node as int) < self.opacities.len() { return self.opacities[node as int] }
    return 1.0 as f32
}
// The opacity of what reveals `id` on focus (reveal_on_focus), 0 if nothing does.
fn context_core_t.revealed_opacity(*self, u64 id):f32 {
    for var i = 0; i < self.reveal_on_focus.len(); i += 1 {
        if self.reveal_on_focus[i].id == id { return self.opacity_of_node(self.reveal_on_focus[i].node) }
    }
    return 0.0 as f32
}
pub fn context_core_t.add_press_through(*self, u64 decoration, u64 owner):void {
    self.pressed_through.push(context_press_through_t{id: decoration, owner: owner})
}
pub fn context_core_t.add_tooltip_label(*self, u64 id, u32 node):void {
    self.tooltip_labels.push(context_tooltip_label_t{id: id, node: node})
}
pub fn context_core_t.register_decoration(*self, u64 id, u32 node):void {
    self.decorations.push(context_decoration_t{id: id, node: node})
}
pub fn context_core_t.add_widget_node(*self, u64 id, u32 node):void {
    self.layout_widgets.push(focusable_t{id: id, node: node})
}
pub fn context_core_t.add_focusable(*self, u64 id, u32 node, bool tab_stop):void {
    self.focus.focusables.push(focusable_t{id: id, node: node})
    if !tab_stop { self.tab_skipped.push(id) }
}
pub fn context_core_t.add_menu_item(*self, u64 id, u32 node):void {
    self.focus.menu_items.push(focusable_t{id: id, node: node})
}
pub fn context_core_t.add_part(*self, u64 whole, u64 part):void {
    self.focus.parts.push(focus_part_t{whole: whole, part: part})
}
pub fn context_core_t.hold_focus(*self, u64 id):void {
    self.focus_holders.push(id)
}
pub fn context_core_t.set_modal(*self, u32 node):void {
    self.has_modal = true
    self.modal = node
}
pub fn context_core_t.clear_modal(*self):void {
    self.has_modal = false
    self.modal = 0
}

// ---- Frame and pass lifecycle ----

fn context_core_t.reset_pass_fields(*self):void {
    self.has_clicked = false
    self.has_released = false
    context_core_clear_u64(&self.dismissed)
    self.has_press_started = false
    self.has_middle_clicked = false
    self.focus_claimed = false
    self.has_wake = false
    self.wake_time = 0.0
    self.has_access_value = false
    self.has_keyboard_activation = false
    self.keyboard_activation = 0
    self.cursor = CURSOR_DEFAULT
}

// Earliest timed redraw requested during this pass (Context::wake_at).
pub fn context_core_t.wake_at(*self, f64 at):void {
    if !self.has_wake || at < self.wake_time {
        self.has_wake = true
        self.wake_time = at
    }
}

// Snapshots are rebuilt after every layout pass; starts empty for the new
// node/widget lists.
pub fn context_core_t.clear_layout_snapshot(*self):void {
    self.clear_layout_rects()
    context_core_clear_u32(&self.layers)
    context_core_clear_f32(&self.opacities)
}

// All but the layers and opacities of the nodes.
fn context_core_t.clear_layout_rects(*self):void {
    frame_vec_clear(&self.rich_focus_nodes)
    context_core_clear_hits(&self.hits)
    self.clear_scroll_hits()
    self.rects_begin()
    if self.local_rects.len() > 0 {
        frame_vec_clear(&self.local_rects)
        self.local_index.clear()
    }
    context_core_clear_press(&self.pressed_through)
}

fn context_core_t.clear_scroll_hits(*self):void {
    context_core_clear_hits(&self.scroll_hits)
    context_core_clear_hits(&self.scroll_hits_x)
}

// Layout metadata supplied by the app runner after Ui layout, matching CPUI's
// tree.nodes/clips/scroll_nodes inputs for reachability and reveal planning.
pub fn context_core_t.clear_layout_meta(*self):void {
    self.laid_out = null
    frame_vec_clear(&self.layout_transforms)
    frame_vec_clear(&self.layout_child_transforms)
    context_core_clear_layout_node(&self.layout_nodes)
    self.clear_scroll_nodes()
}

// Only a focus that moves and what is scrolled into view ask for the nodes, so that most frames do without a copy.
pub fn context_core_t.take_layout(*self):void {
    if self.laid_out == null { return }
    var tree = self.laid_out
    self.laid_out = null
    var n = tree.nodes.len()
    if n == 0 { return }
    var out = frame_vec_overwrite(&self.layout_nodes, n)
    sync_layout_meta_asm(&tree.nodes[0] as anyptr, &(*self.laid_out_clips)[0] as anyptr, out, n)
    if tree.transforms.len() > 0 { self.sync_layout_transforms(tree) }
}

// The same for a layout whose nodes are all where they were.
fn context_core_t.clear_scroll_nodes(*self):void {
    context_core_clear_scroll_node(&self.scroll_nodes)
    context_core_clear_scroll_request(&self.reveal_changes)
}
pub fn context_core_t.push_layout_node(*self, u32 parent, bool has_float, bool has_pin, bool clip_style, bool clips_x, edges_t padding, render.rect_t rect, render.rect_t clip, bool pans, i32 scroll_x, i32 scroll_y):void {
    self.layout_nodes.push(context_layout_node_t{
        parent: parent,
        has_float: has_float,
        has_pin: has_pin,
        clip_style: clip_style,
        clips_x: clips_x,
        padding: padding,
        rect: rect,
        clip: clip,
        pans: pans,
        scroll_x: scroll_x,
        scroll_y: scroll_y,
    })
}
pub fn context_core_t.set_scroll_node(*self, u32 node, bool horizontal, u64 id):void {
    for var i = 0; i < self.scroll_nodes.len(); i += 1 {
        if self.scroll_nodes[i].node == node && self.scroll_nodes[i].horizontal == horizontal {
            self.scroll_nodes[i].id = id
            return
        }
    }
    self.scroll_nodes.push(context_scroll_node_t{node: node, horizontal: horizontal, id: id})
}
pub fn context_core_t.set_layout_scale(*self, f32 scale):void {
    if scale > 0.0 as f32 { self.layout_scale = scale }
}

pub fn context_core_t.begin_frame(*self, f64 now):void {
    self.window_state.position_read = false
    self.pointer_tracked = false
    // The framework's text follows the installed translations' language.
    // Checked first: the locale is returned by value, which Rust's Option<&Locale> is not.
    if i18n_revision != self.translations_seen {
        var locale = i18n_locale_since(&self.translations_seen)
        if locale.some { self.set_locale(locale.locale) }
    }
    if !self.has_last_time { self.epoch = now }
    var longest = (1.0 as f32) / (60.0 as f32)
    if self.repaint { longest = (1.0 as f32) / (15.0 as f32) }
    var dt = 0.0 as f32
    if self.has_last_time {
        var elapsed = now - self.last_time
        if elapsed < 0.0 { elapsed = 0.0 }
        if elapsed > longest as f64 { elapsed = longest as f64 }
        dt = elapsed as f32
    }
    self.dt = dt
    self.frame_dt = dt
    self.last_time = now
    self.has_last_time = true
    // Also while a scrolling finger rests.
    self.touch_scrolling = self.input.touch_scroll || (self.input.down && (self.inertia[0].has_drag || self.inertia[1].has_drag))
    self.update_hover(now)
    self.reset_pass_fields()
    self.has_secondary = self.input.secondary && self.has_hot
    if self.has_secondary { self.secondary = self.hot } else { self.secondary = 0 }
    self.touch_begin()
    self.repaint = false
    self.relayout = false
    self.fade_theme()
    var dragged = false
    if (self.input.down || self.input.middle_down) && !self.touch_scrolling {
        if self.input.has_pointer != self.has_last_pointer {
            dragged = true
        } else if self.input.has_pointer && (self.input.pointer_x != self.last_pointer_x || self.input.pointer_y != self.last_pointer_y) {
            dragged = true
        }
    }
    var settle = self.input.pressed || self.input.secondary || self.input.released || self.input.middle_pressed || self.input.middle_released || self.input.back || self.input.forward || self.input.cancel || dragged || self.input.keys.len() > 0 || self.input.text.len() > 0 || self.input.shortcuts.len() > 0 || self.input.dropped.len() > 0 || self.input.has_dropped_text || self.input.has_file_dialog || self.input.has_file_dialog_unavailable || self.input.has_pinch
    self.focus.settle = settle
    if self.has_last_pointer && self.input.has_pointer && (self.input.pointer_x != self.last_pointer_x || self.input.pointer_y != self.last_pointer_y) {
        self.has_pointer_move = true
        self.pointer_move_at = now
        self.pointer_move_dx = self.input.pointer_x - self.last_pointer_x
        self.pointer_move_dy = self.input.pointer_y - self.last_pointer_y
    }
    self.has_pointer_before = self.has_last_pointer
    self.pointer_before_x = self.last_pointer_x
    self.pointer_before_y = self.last_pointer_y
    self.has_last_pointer = self.input.has_pointer
    self.last_pointer_x = self.input.pointer_x
    self.last_pointer_y = self.input.pointer_y
    self.ends_press = self.input.released || self.input.cancel
    var release_first = self.input.pressed && self.input.released && self.input.down
    if release_first { self.release() }
    // A press lands on what is shown: a wheel glide stops where it is.
    if self.input.pressed || self.input.secondary || self.input.middle_pressed {
        var down = &self.inertia[0]
        down.settle()
        var across = &self.inertia[1]
        across.settle()
    }
    if self.input.pressed {
        self.moves_window = false
        self.count_click(now)
        // A press that stops a fling is not a click.
        var caught = self.catch_fling()
        self.has_active = self.has_hot && !caught
        if self.has_active { self.active = self.hot } else { self.active = 0 }
        self.has_press_started = self.has_active && !self.input.touch
        if self.has_press_started { self.press_started = self.active } else { self.press_started = 0 }
    }
    if self.input.cancel {
        self.has_released = self.has_active
        if self.has_active { self.released = self.active } else { self.released = 0 }
        self.has_active = false
        self.has_touched = false
        self.has_middle_active = false
    }
    if self.input.released && !release_first { self.release() }
    self.start_window_drag()
    var middle_release_first = self.input.middle_pressed && self.input.middle_released && self.input.middle_down
    if middle_release_first {
        if self.has_middle_active && self.has_hot && self.hot == self.middle_active {
            self.has_middle_clicked = true
            self.middle_clicked = self.middle_active
        } else {
            self.has_middle_clicked = false
        }
        self.has_middle_active = false
    }
    if self.input.middle_pressed {
        self.has_middle_active = self.has_hot
        if self.has_hot { self.middle_active = self.hot } else { self.middle_active = 0 }
    }
    if self.input.middle_released && !middle_release_first {
        if self.has_middle_active && self.has_hot && self.hot == self.middle_active {
            self.has_middle_clicked = true
            self.middle_clicked = self.middle_active
        } else {
            self.has_middle_clicked = false
        }
        self.has_middle_active = false
    }
    if self.apply_access_request() { self.focus.settle = true }
    self.route_pinch()
    self.route_scroll(now)
    self.step_inertia(now)
}

// A pass starts: advance frames/actions bookkeeping and remember which focus
// holders reported focus last pass.
pub fn context_core_t.begin_pass(*self):void {
    self.frames += 1
    self.handled = self.handling
    self.handling = 0
    // Delivered actions may change widgets declared before them.
    if self.actions.pass() { self.focus.settle = true }
    // focus_held <- focus_holders, focus_holders cleared
    context_core_clear_u64(&self.focus_held)
    for var fi = 0; fi < self.focus_holders.len(); fi += 1 {
        self.focus_held.push(self.focus_holders[fi])
    }
    context_core_clear_u64(&self.focus_holders)
    // parts <- previous pass's parts before this one's parts are declared.
    var old_parts = self.focus.parts
    self.focus.parts = self.parts_before
    self.parts_before = old_parts
    context_core_clear_parts(&self.focus.parts)
    self.pass_focus_has = self.focus.focus_set
    self.pass_focus = self.focus.focus
}

// Context::pass: a pass built for another window size than the last one (the first pass, or
// after a resize) lays out again.
pub fn context_core_t.pass_size(*self, f32 w, f32 h):void {
    if !self.has_built_size || self.built_w != w || self.built_h != h { self.relayout = true }
    self.has_built_size = true
    self.built_w = w
    self.built_h = h
}

// Start of the app's declaration: per-pass widget/focus lists are cleared.
pub fn context_core_t.begin_build(*self):void {
    // The tree is about to be built anew. Tab moves the focus by where the last layout had things.
    if self.laid_out != null && self.input.brings_tab() { self.take_layout() }
    self.laid_out = null
    self.has_maximize_button = false
    context_core_clear_tooltip_labels(&self.tooltip_labels)
    context_core_clear_decorations(&self.decorations)
    context_core_clear_focusable(&self.layout_widgets)
    var fs = self.focus
    context_core_clear_focusable(&fs.focusables)
    context_core_clear_u64(&self.tab_skipped)
    // menu_items_before <- this pass's menu_items
    var old_menu = fs.menu_items
    fs.menu_items = self.menu_items_before
    self.menu_items_before = old_menu
    context_core_clear_focusable(&fs.menu_items)
    self.focus = fs
    context_core_clear_u64(&self.closers)
    context_core_clear_u32(&self.closer_nodes)
    context_core_clear_u64(&self.sticky)
    self.modal_before = self.has_modal
    self.has_modal = false
    self.modal = 0
    self.has_entry_focus = false
    frame_vec_clear(&self.access)
    context_core_clear_u32(&self.disabled_items)
    frame_vec_clear(&self.disabled_days)
    frame_vec_clear(&self.reveal_on_focus)
    frame_vec_clear(&self.culled)
    frame_vec_clear(&self.row_scopes)
    var lines = self.last_tree_lines
    self.last_tree_lines = self.tree_lines
    self.tree_lines = lines
    frame_vec_clear(&self.tree_lines)
    context_core_clear_u64(&self.grabbers)
    context_core_clear_u64(&self.pinchers)
    frame_vec_clear(&self.snaps)
    context_core_clear_u64(&self.title_bar_widgets)
}

// End of the app's declaration: a press not taken by a widget drops focus.
pub fn context_core_t.end_build(*self):void {
    if self.input.pressed && !self.focus_claimed {
        self.focus.focus_set = false
        self.focus.focus = 0
    }
}

// End of a pass after layout and focus processing: focus changes or a widget that
// no longer reports focus need another pass.
pub fn context_core_t.end_pass(*self):void {
    if self.focus.focus_set != self.pass_focus_has { self.focus.settle = true } else if self.focus.focus_set && self.focus.focus != self.pass_focus { self.focus.settle = true }
    for var i = 0; i < self.focus_held.len(); i += 1 {
        var id = self.focus_held[i]
        var present = false
        for var j = 0; j < self.focus_holders.len(); j += 1 {
            if self.focus_holders[j] == id { present = true; break }
        }
        if !present { self.focus.settle = true }
    }
}

pub fn context_core_t.unsettled(*self):bool {
    return self.focus.settle || self.relayout || self.hover_changed() || self.actions.triggering.len() > 0
}

// Later passes: input is consumed, hover is recomputed, transitions do not advance.
pub fn context_core_t.resume(*self):void {
    var h = self.compute_hover()
    var moved = h.has_widget != self.has_hot || (h.has_widget && h.widget != self.hot) || h.has_decoration != self.has_hot_decoration || (h.has_decoration && h.decoration != self.hot_decoration) || h.has_tooltip != self.has_hot_tooltip || (h.has_tooltip && h.tooltip != self.hot_tooltip)
    if moved {
        if self.has_last_time { self.hot_since = self.last_time; self.has_hot_since = true }
        self.tooltip_pressed = false
    }
    self.store_hover(h)
    self.dt = 0.0 as f32
    self.reset_pass_fields()
    self.has_secondary = false
    self.secondary = 0
    // Scrolling by a drag at an edge goes on, as a fling does.
    self.repaint = self.inertia[0].active() || self.inertia[1].active() || (self.drags.has_drag && self.drags.drag.scrolls)
    self.relayout = false
    self.focus.settle = false
}

// End of the frame's passes: expire per-frame requests and decide whether the
// next frame must run again.
pub fn context_core_t.end_frame(*self):void {
    if self.ends_press {
        self.has_menu_held = false
        self.menu_held = 0
    }
    self.ends_press = false
    context_core_clear_scroll_request(&self.offset_requests)
    context_core_clear_scroll_request(&self.focus_offsets)
    context_core_clear_u64(&self.end_requests)
    // A row request for an area that was not declared expires with the frame.
    frame_vec_clear(&self.row_requests)
    // One that did not arrive was moved by something else, one that did is settled.
    self.retain_row_goals()
    // A text request that did not arrive expires with the frame.
    self.text_inputs.end_frame()
    // A theme still fading continues next frame.
    if self.input.has_held() || self.unsettled() || self.access_requests_pending() || self.settings.has_fade { self.repaint = true }
}

// Context::run_passes loop condition: held input, an unsettled pass or a request from
// assistive technology builds again.
pub fn context_core_t.needs_pass(*self):bool {
    return self.input.has_held() || self.unsettled() || self.access_requests_pending()
}

// Context::run_passes between passes, after release_held: the oldest request from assistive
// technology goes into the next pass.
pub fn context_core_t.apply_access_between_passes(*self):void {
    if self.apply_access_request() { self.focus.settle = true }
}

// Context::run_passes between passes, after resume: the held focus input is replayed in the
// next pass, unless its request still waits for a target that one more pass may build; otherwise
// the input held for a later pass comes in, up to the next key it has to follow.
pub fn context_core_t.release_held(*self):void {
    var requests = self.focus.focus_requests
    var waiting = self.input.has_held_focus() && requests.len() > 0 && self.focus.has_sought_focus && self.focus.sought_focus == requests[requests.len() - 1].id
    if !waiting && self.input.release_held() {
        self.input.hold_later()
        self.focus.settle = true
    }
}

// Collects frame output and clears per-frame input/clipboard state.
pub fn context_core_t.finish_output(*self):context_core_output_t {
    var out = context_core_output_t{
        repaint: self.repaint,
        has_clipboard: self.has_clipboard,
        clipboard: self.clipboard,
        has_clipboard_image: self.has_clipboard_image,
        clipboard_image: self.clipboard_image,
        writes_image: self.writes_image,
        has_wake: self.has_wake,
        wake: self.wake_time,
        drag_window: self.drag_window,
        title_bar_double_click: self.title_bar_double_click,
        has_window_menu: self.has_window_menu,
        window_menu_x: self.window_menu_x,
        window_menu_y: self.window_menu_y,
    }
    self.drag_window = false
    self.title_bar_double_click = false
    self.has_window_menu = false
    self.has_clipboard = false
    self.clipboard = ''
    self.has_clipboard_image = false
    self.clipboard_image = clipboard_image_none()
    self.writes_image = false
    if self.ends_press {
        self.has_menu_held = false
        self.menu_held = 0
        self.ends_press = false
    }
    self.drag_end_frame()
    self.input.finish_frame()
    return out
}

// ---- Clipboard ----

// The text is copied; the copy stays until the next one, as a frame's output shows it.
pub fn context_core_t.copy_text(*self, string text):void {
    // Copying text drops a copied image, as CPUI does.
    if self.has_clipboard_image { self.clipboard_image.png_data.deinit() }
    self.clipboard_image = clipboard_image_none()
    var copy = string.alloc(&ac.heap, text.ref(), text.len())
    self.clipboard_copy.deinit()
    self.clipboard_copy = copy
    self.clipboard = copy
    self.has_clipboard = true
    self.has_clipboard_image = false
    self.writes_image = false
}

pub fn context_core_t.copy_image(*self, clipboard_image_t image):void {
    self.clipboard = ''
    self.has_clipboard = false
    if self.has_clipboard_image { self.clipboard_image.png_data.deinit() }
    self.clipboard_image = image
    self.has_clipboard_image = true
    self.writes_image = true
}

// ---- Hover, press and click ----

// Context::pointer_grabbed: whether the pointer is over a widget that a press drags (Ui::grab), so
// that a window dragged by its background does not move.
pub fn context_core_t.pointer_grabbed(*self):bool {
    if !self.input.has_pointer { return false }
    var hit = self.pointer_hit(self.input.pointer_x, self.input.pointer_y)
    if !hit.has_widget { return false }
    for var i = 0; i < self.grabbers.len(); i += 1 {
        if self.grabbers[i] == hit.widget { return true }
    }
    return false
}

pub fn context_core_t.pointer_hit(*self, f32 x, f32 y):context_hover_t {
    return self.hit_by(context_topmost_at(self.hits, x, y))
}

// What a pointer hits whose topmost hit is `top`: a decoration passes it on to the widget around it.
fn context_core_t.hit_by(*self, hit_option_t top):context_hover_t {
    var out = context_hover_t{}
    if !top.ok { return out }
    out.has_widget = true
    out.widget = top.id
    for var i = 0; i < self.pressed_through.len(); i += 1 {
        if self.pressed_through[i].id == top.id {
            out.widget = self.pressed_through[i].owner
            out.has_decoration = true
            out.decoration = top.id
            break
        }
    }
    return out
}

fn context_core_t.on_scrollbar_edge(*self, u64 id):bool {
    var si = self.find_scroll_index(id)
    if si < 0 { return false }
    var st = self.scrolls[si].state
    if !st.overflows() || !self.input.has_pointer { return false }
    var p = st.local_transform().inverse_point(self.input.pointer_x, self.input.pointer_y)
    var x = p[0]
    var y = p[1]
    if st.horizontal { return y >= st.frame.bottom() - scroll_gutter() && x >= st.frame.x }
    return x >= st.frame.right() - scroll_gutter() && y >= st.frame.y
}

fn context_core_t.tooltip_at_pointer(*self, u64 hit_id, bool has_hit, u16 hit_layer):(bool, u64) {
    if self.tooltip_labels.len() == 0 || self.input.touch { return (false, 0) }
    var best = false
    var best_layer = 0 as u16
    var best_node = 0 as u32
    var best_id = 0 as u64
    for var i = 0; i < self.tooltip_labels.len(); i += 1 {
        var tl = self.tooltip_labels[i]
        var vr = self.visible_rect_of(tl.id)
        if !vr[0] {
            var fr = self.full_rect_of(tl.id)
            if fr[0] { vr = fr }
        }
        if vr[0] && vr[1].contains(self.input.pointer_x, self.input.pointer_y) {
            var layer = self.layer_of_node(tl.node)
            if !best || layer > best_layer || (layer == best_layer && tl.node > best_node) {
                best = true
                best_layer = layer
                best_node = tl.node
                best_id = tl.id
            }
        }
    }
    if !best { return (false, 0) }
    if has_hit {
        var hit_node = 0 as u32
        var hit_found = false
        for var j = 0; j < self.layout_widgets.len(); j += 1 {
            if self.layout_widgets[j].id == hit_id {
                hit_node = self.layout_widgets[j].node
                hit_found = true
                break
            }
        }
        if hit_found {
            if best_layer < hit_layer { return (false, 0) }
            if best_layer == hit_layer && best_node < hit_node { return (false, 0) }
        } else {
            if best_layer < hit_layer { return (false, 0) }
        }
    }
    return (true, best_id)
}

fn context_core_t.compute_hover(*self):context_hover_t {
    var out = context_hover_t{}
    if self.touch_scrolling { return out }
    // A press holds the pointer past the edge, where its last point still tells a drag where it
    // is: nothing out there is hovered.
    if self.pointer_outside { return out }
    if self.input.has_pointer {
        var top_hit = context_topmost_at(self.hits, self.input.pointer_x, self.input.pointer_y)
        var ph = self.hit_by(top_hit)
        out.has_widget = ph.has_widget
        out.widget = ph.widget
        out.has_decoration = ph.has_decoration
        out.decoration = ph.decoration
        if !self.input.touch {
            var top = context_topmost_at(self.scroll_hits, self.input.pointer_x, self.input.pointer_y)
            if top.ok {
                out.has_scroll_y = true
                out.scroll_y = top.id
                if self.on_scrollbar_edge(top.id) { out.has_edge_y = true; out.edge_y = top.id }
            }
            var topx = context_topmost_at(self.scroll_hits_x, self.input.pointer_x, self.input.pointer_y)
            if topx.ok {
                out.has_scroll_x = true
                out.scroll_x = topx.id
                if self.on_scrollbar_edge(topx.id) { out.has_edge_x = true; out.edge_x = topx.id }
            }
            var hit_id = 0 as u64
            var has_hit = false
            var hit_layer = 0 as u16
            if top_hit.ok {
                has_hit = true
                hit_id = top_hit.id
                hit_layer = top_hit.layer
            }
            if ph.has_decoration {
                has_hit = true
                hit_id = ph.decoration
                hit_layer = top_hit.layer
            }
            var tt = self.tooltip_at_pointer(hit_id, has_hit, hit_layer)
            if tt[0] { out.has_tooltip = true; out.tooltip = tt[1] }
        }
    }
    return out
}

fn context_core_t.store_hover(*self, context_hover_t h):void {
    self.has_hot = h.has_widget
    self.hot = h.widget
    self.has_hot_decoration = h.has_decoration
    self.hot_decoration = h.decoration
    self.has_hot_scroll_y = h.has_scroll_y
    self.hot_scroll_y = h.scroll_y
    self.has_hot_scroll_x = h.has_scroll_x
    self.hot_scroll_x = h.scroll_x
    self.has_hot_tooltip = h.has_tooltip
    self.hot_tooltip = h.tooltip
    self.has_hot_edge_y = h.has_edge_y
    self.hot_edge_y = h.edge_y
    self.has_hot_edge_x = h.has_edge_x
    self.hot_edge_x = h.edge_x
    if !h.has_widget { self.hot = 0 }
    if !h.has_decoration { self.hot_decoration = 0 }
    if !h.has_scroll_y { self.hot_scroll_y = 0 }
    if !h.has_scroll_x { self.hot_scroll_x = 0 }
    if !h.has_tooltip { self.hot_tooltip = 0 }
    if !h.has_edge_y { self.hot_edge_y = 0 }
    if !h.has_edge_x { self.hot_edge_x = 0 }
}

fn context_core_t.update_hover(*self, f64 now):void {
    self.stat_hover_updates += 1
    var h = self.compute_hover()
    var moved = h.has_widget != self.has_hot || (h.has_widget && h.widget != self.hot) || h.has_decoration != self.has_hot_decoration || (h.has_decoration && h.decoration != self.hot_decoration) || h.has_tooltip != self.has_hot_tooltip || (h.has_tooltip && h.tooltip != self.hot_tooltip)
    if moved || !self.has_hot_since {
        self.has_hot_since = true
        self.hot_since = now
    }
    if moved { self.tooltip_pressed = false }
    if (h.has_widget || h.has_tooltip) && self.input.pressed { self.tooltip_pressed = true }
    self.store_hover(h)
}

// Context::pointer_moved: whether a move of the pointer to where it is now asks for a frame: it changes
// the hovered widget, drags (a button is down), or is over a canvas or custom area that tracks it.
pub fn context_core_t.pointer_moved(*self):bool {
    return self.hover_changed() || self.input.down || self.input.middle_down || self.pointer_tracked
}

// Context::pointer_left: forgets the pointer as it leaves the window. A press, or the drag it
// began, holds it past the edge, where the system keeps sending its moves: its last point stays,
// so that drag selection and edge autoscroll go on until the release, and nothing out there is
// hovered.
pub fn context_core_t.pointer_left(*self):void {
    if self.input.down || self.input.middle_down || self.drags.has_drag || self.moves_window {
        self.pointer_outside = true
    } else {
        self.input.has_pointer = false
    }
}

pub fn context_core_t.hover_changed(*self):bool {
    var h = self.compute_hover()
    if h.has_widget != self.has_hot { return true }
    if h.has_widget && h.widget != self.hot { return true }
    if h.has_decoration != self.has_hot_decoration { return true }
    if h.has_decoration && h.decoration != self.hot_decoration { return true }
    if h.has_scroll_y != self.has_hot_scroll_y { return true }
    if h.has_scroll_y && h.scroll_y != self.hot_scroll_y { return true }
    if h.has_scroll_x != self.has_hot_scroll_x { return true }
    if h.has_scroll_x && h.scroll_x != self.hot_scroll_x { return true }
    if h.has_tooltip != self.has_hot_tooltip { return true }
    if h.has_tooltip && h.tooltip != self.hot_tooltip { return true }
    if h.has_edge_y != self.has_hot_edge_y { return true }
    if h.has_edge_y && h.edge_y != self.hot_edge_y { return true }
    if h.has_edge_x != self.has_hot_edge_x { return true }
    return h.has_edge_x && h.edge_x != self.hot_edge_x
}

fn context_core_t.laid_out_parent(*self, u32 node):u32 {
    if self.laid_out != null { return self.laid_out.nodes[node as int].parent }
    return self.layout_nodes[node as int].parent
}

fn context_core_t.compute_press_through_decorations(*self):void {
    if self.press_through_stays { return }
    context_core_clear_press(&self.pressed_through)
    if self.decorations.len() == 0 { return }
    var tree = self.laid_out
    var n = self.layout_nodes.len()
    if tree != null { n = tree.nodes.len() }
    libc.memset(frame_vec_overwrite(&self.node_widgets, n), 0, (n * @sizeof(u64)) as u64)
    var owners = self.node_widgets
    for var i = 0; i < self.layout_widgets.len(); i += 1 {
        var w = &self.layout_widgets[i]
        if (w.node as int) < n { owners[w.node as int] = w.id }
    }
    for var i = 0; i < self.decorations.len(); i += 1 {
        var dnode = self.decorations[i].node
        if (dnode as int) < n { owners[dnode as int] = 0 as u64 }
    }
    for var i = 0; i < self.decorations.len(); i += 1 {
        var dec = &self.decorations[i]
        if (dec.node as int) < n {
            var layer = self.layer_of_node(dec.node)
            var at = self.laid_out_parent(dec.node)
            var running = true
            for running && at != layout_none() && self.layer_of_node(at) == layer {
                if owners[at as int] != 0 as u64 {
                    self.pressed_through.push(context_press_through_t{id: dec.id, owner: owners[at as int]})
                    running = false
                } else {
                    at = self.laid_out_parent(at)
                }
            }
        }
    }
}

pub fn context_core_t.release(*self):void {
    if self.has_active && self.has_hot && self.hot == self.active {
        self.has_clicked = true
        self.clicked = self.active
    } else {
        self.has_clicked = false
        self.clicked = 0
    }
    if self.has_active {
        self.has_released = true
        self.released = self.active
        self.has_active = false
        self.active = 0
    }
}

pub fn context_core_t.count_click(*self, f64 now):void {
    var at_x = 0.0 as f32
    var at_y = 0.0 as f32
    if self.input.has_pointer {
        at_x = self.input.pointer_x
        at_y = self.input.pointer_y
    }
    var near = false
    if self.has_last_press {
        if now - self.last_press_time <= context_core_double_click_time() as f64 {
            if render.fabs_f32(at_x - self.last_press_x) <= context_core_double_click_distance() {
                if render.fabs_f32(at_y - self.last_press_y) <= context_core_double_click_distance() { near = true }
            }
        }
    }
    if near { self.clicks += 1 } else { self.clicks = 1 }
    self.has_last_press = true
    self.last_press_time = now
    self.last_press_x = at_x
    self.last_press_y = at_y
}

pub fn context_core_t.moved_from_press(*self):bool {
    if !self.has_last_press || !self.input.has_pointer { return false }
    return render.fabs_f32(self.input.pointer_x - self.last_press_x) > context_core_double_click_distance() || render.fabs_f32(self.input.pointer_y - self.last_press_y) > context_core_double_click_distance()
}

// Context::dragged: held and moved from the press position.
pub fn context_core_t.dragged(*self):bool {
    if !self.input.down { return false }
    if !self.has_last_press { return self.input.has_pointer }
    if !self.input.has_pointer { return true }
    return self.input.pointer_x != self.last_press_x || self.input.pointer_y != self.last_press_y
}

pub fn context_core_t.start_window_drag(*self):void {
    self.moves_window = self.moves_window && self.input.down && !self.input.cancel
    if self.moves_window && self.moved_from_press() {
        self.moves_window = false
        self.drag_window = true
        self.has_active = false
        self.active = 0
    }
}

pub fn context_core_t.move_window_with_press(*self):void {
    self.moves_window = true
    self.start_window_drag()
}

pub fn context_core_t.hovered(*self):(bool, u64) {
    if self.input.touch || !self.has_hot { return (false, 0) }
    return (true, self.hot)
}
pub fn context_core_t.hovered_decoration(*self):(bool, u64) {
    if self.input.touch || !self.has_hot_decoration { return (false, 0) }
    return (true, self.hot_decoration)
}

pub fn context_core_t.take_focus_pointer(*self, u64 id):void {
    if self.input.pressed && self.has_hot && self.hot == id {
        self.focus.focus_set = true
        self.focus.focus = id
        self.focus_claimed = true
        self.focus.focus_visible = false
    }
}

// ---- Keyboard claims and focus flow ----

pub fn context_core_t.keyboard_origin(*self):bool {
    return self.input.keyboard_origin()
}

pub fn context_core_t.claim_keys(*self, u64 keys):void {
    self.handling = keyset_union(self.handling, keys)
}
pub fn context_core_t.key_claimed(*self, int key):bool {
    var both = keyset_union(self.handled, self.handling)
    return keyset_contains(both, key)
}
pub fn context_core_t.shortcut_claimed(*self, shortcut_t shortcut, bool is_apple):bool {
    var both = keyset_union(self.handled, self.handling)
    return keyset_covers(both, shortcut, is_apple)
}

pub fn context_core_t.has_focus(*self, u64 id):bool {
    var fs = self.focus
    if fs.has_focus(id) { return true }
    for var i = 0; i < self.parts_before.len(); i += 1 {
        if self.parts_before[i].whole == id && fs.focus_set && fs.focus == self.parts_before[i].part { return true }
    }
    return false
}
pub fn context_core_t.wants_focus(*self, u64 id):bool {
    var fs = self.focus
    return fs.wants_focus(id)
}
pub fn context_core_t.focus_target_full(*self, u64 id):(bool, u64, u32) {
    var fs = self.focus
    return fs.focus_target(id)
}

// Context::request_focus: nothing for a widget focused itself or in one of its parts, of this build or the last.
pub fn context_core_t.request_focus(*self, u64 id, bool keyboard):void {
    if self.has_focus(id) { return }
    var fs = self.focus
    fs.request_focus(id, keyboard)
    self.focus = fs
}

pub fn context_core_t.request_widget_focus(*self, u64 id):void {
    var keyboard = self.keyboard_origin()
    var modal = self.modal_before || self.has_modal
    var target = self.focus_target_full(id)
    if target[0] && !modal {
        context_core_clear_focus_request(&self.focus.focus_requests)
        self.request_focus(target[1], keyboard)
        return
    }
    if !target[0] && self.access_has(id) { return }
    // A request ahead of declaration must not send the remaining keys to the old focus.
    if !modal && !self.has_focus(id) && self.input.hold_for_focus(self.handling) { self.focus.settle = true }
    var fs = self.focus
    var nxt = vec<context_focus_request_t>.alloc(&ac.heap, context_focus_request_t{}, 0)
    for var i = 0; i < fs.focus_requests.len(); i += 1 {
        if fs.focus_requests[i].id != id { nxt.push(fs.focus_requests[i]) }
    }
    nxt.push(context_focus_request_t{id: id, keyboard: keyboard})
    fs.focus_requests.deinit()
    fs.focus_requests = nxt
    self.focus = fs
}

pub fn context_core_t.request_autofocus(*self, u64 id):void {
    if self.modal_before || self.has_modal {
        self.request_widget_focus(id)
        return
    }
    var fs = self.focus
    context_core_clear_focus_request(&fs.focus_requests)
    fs.request_focus(id, self.keyboard_origin())
    self.focus = fs
}

pub fn context_core_t.clear_focus(*self):void {
    var fs = self.focus
    context_core_clear_focus_request(&fs.focus_requests)
    // An item of an open menu keeps the focus: its arrows are claimed from the app either way.
    var in_menu = false
    if fs.focus_set {
        for var i = 0; i < fs.menu_items.len(); i += 1 {
            if fs.menu_items[i].id == fs.focus { in_menu = true; break }
        }
        for var i = 0; i < self.menu_items_before.len(); i += 1 {
            if self.menu_items_before[i].id == fs.focus { in_menu = true; break }
        }
    }
    if !in_menu {
        if fs.focus_set { fs.focus_set = false; fs.focus = 0; fs.settle = true }
        self.has_tabbed = false
        self.tabbed = 0
    }
    self.focus = fs
}

// Commit entry focus only if it belongs to the dialog that still owns the keyboard.
pub fn context_core_t.apply_entry_focus(*self):(bool, u64) {
    if !self.has_entry_focus { return (false, 0) }
    var entry = self.entry_focus
    self.has_entry_focus = false
    if !self.has_modal || self.modal != entry.scrim { return (false, 0) }
    var ft = self.focus_target_full(entry.target)
    if !ft[0] { return (false, 0) }
    var target = ft[1]
    var node = ft[2]
    if self.layer_of_node(node) != self.layer_of_node(entry.panel) { return (false, 0) }
    if self.opacity_of_node(node) <= (0.0 as f32) { return (false, 0) }
    if !self.has_rect(target) { return (false, 0) }
    self.request_focus(target, entry.keyboard)
    self.focus.reveal_focus = true
    self.reveal_override = true
    return (true, target)
}

pub fn context_core_t.focus_parts(*self):void {
    if self.focus.parts.len() == 0 || !self.focus.focus_set { return }
    var id = self.focus.focus
    var ft = self.focus_target_full(id)
    if ft[0] && ft[1] != id {
        self.focus.focus = ft[1]
        self.focus.settle = true
    }
}

pub fn context_core_t.modal_floor(*self):u16 {
    if self.has_modal { return self.layer_of_node(self.modal) }
    return 0
}

pub fn context_core_t.contain_modal_focus(*self):void {
    if self.modal_focus_restored {
        self.modal_focus_restored = false
        self.focus.settle = true
        return
    }
    if !self.has_modal || !self.focus.focus_set { return }
    var floor = self.modal_floor()
    var id = self.focus.focus
    var inside = false
    for var i = 0; i < self.focus.focusables.len(); i += 1 {
        if self.focus.focusables[i].id == id && self.layer_of_node(self.focus.focusables[i].node) >= floor {
            inside = true
            break
        }
    }
    if !inside {
        for var i = 0; i < self.focus.menu_items.len(); i += 1 {
            if self.focus.menu_items[i].id == id && self.layer_of_node(self.focus.menu_items[i].node) >= floor {
                inside = true
                break
            }
        }
    }
    if !inside {
        self.focus.focus_set = false
        self.focus.focus = 0
        self.focus.settle = true
    }
}

fn context_core_scroll_offset_to_reveal(scroll_state_t st, render.rect_t view, render.rect_t rect, i32 drawn, f32 scale):f32 {
    var margin = 8.0 as f32
    var start = view.y
    var at = rect.y
    var length = rect.h
    if st.horizontal {
        start = view.x
        at = rect.x
        length = rect.w
    }
    var sc = scale
    if sc <= 0.0 as f32 { sc = 1.0 as f32 }
    at = at - ((context_scroll_px(st.offset, sc) - drawn) as f32) / sc
    var before = at - (start + margin)
    var after = at + length - (start + st.viewport - margin)
    var delta = before
    if before >= 0.0 as f32 {
        var after_pos = after
        if after_pos < 0.0 as f32 { after_pos = 0.0 as f32 }
        if after_pos > before { after_pos = before }
        delta = after_pos
    }
    var out = st.offset + delta
    var max = st.extent - st.viewport
    if max < 0.0 as f32 { max = 0.0 as f32 }
    if out < 0.0 as f32 { out = 0.0 as f32 }
    if out > max { out = max }
    return out
}

fn context_core_t.find_scroll_node_for(*self, u32 node, bool horizontal):(bool, u64) {
    for var i = 0; i < self.scroll_nodes.len(); i += 1 {
        if self.scroll_nodes[i].node == node && self.scroll_nodes[i].horizontal == horizontal {
            return (true, self.scroll_nodes[i].id)
        }
    }
    return (false, 0)
}

// CPUI focus.rs::reveal_plan: returns (ok, vertical_shift). When collect is
// true, planned offset changes are appended to reveal_changes.
fn context_core_t.reveal_plan(*self, u32 node, render.rect_t rect_in, bool override_scroll, bool collect):(bool, bool) {
    if self.layout_nodes.len() == 0 { return (false, false) }
    var rect = rect_in
    var vertical = false
    var cur = node
    var running = true
    for running {
        if cur as int >= self.layout_nodes.len() { return (false, false) }
        var child = self.layout_nodes[cur as int]
        rect = child.clip_rect(rect)
        if rect.w <= 0.0 as f32 || rect.h <= 0.0 as f32 { return (false, false) }
        var parent = child.parent
        if parent == layout_none() || child.has_float {
            var visible = rect.intersect(self.layout_nodes[0].rect)
            return (visible.w > 0.0 as f32 && visible.h > 0.0 as f32, vertical)
        }
        cur = parent
        var eff_scale = self.layout_scale
        if self.layout_transforms.len() > 0 {
            rect = self.node_child_to_parent(parent, rect)
            eff_scale = eff_scale * self.node_transform(parent).scale
        }
        if child.has_pin { continue }
        var area = self.layout_nodes[parent as int]
        for var axis = 0; axis < 2; axis += 1 {
            var horizontal = axis == 1
            var node_id = self.find_scroll_node_for(parent, horizontal)
            if node_id[0] {
                var id = node_id[1]
                var si = self.find_scroll_index(id)
                if si >= 0 {
                    var st = self.scrolls[si].state
                    var drawn = area.scroll_y
                    if st.horizontal { drawn = area.scroll_x }
                    var offset = st.offset
                    var fo = self.first_request_offset(self.focus_offsets, id)
                    if override_scroll || !fo[0] {
                        offset = context_core_scroll_offset_to_reveal(st, area.content_in(area.rect), rect, drawn, eff_scale)
                    }
                    var px = context_scroll_px(offset, eff_scale) - drawn
                    var scale = eff_scale
                    if scale <= 0.0 as f32 { scale = 1.0 as f32 }
                    if st.horizontal {
                        rect.x -= (px as f32) / scale
                    } else {
                        rect.y -= (px as f32) / scale
                        if px != 0 { vertical = true }
                    }
                    if offset != st.offset || (override_scroll && px != 0) {
                        if collect { self.reveal_changes.push(context_scroll_request_t{id: id, offset: offset}) }
                    }
                }
            }
        }
    }
    return (false, false)
}

fn context_core_t.reveal_rect(*self, u32 node, render.rect_t rect, bool override_scroll):void {
    if self.scroll_nodes.len() == 0 { return }
    self.take_layout()
    context_core_clear_scroll_request(&self.reveal_changes)
    var plan = self.reveal_plan(node, rect, override_scroll, true)
    if plan[0] {
        for var i = 0; i < self.reveal_changes.len(); i += 1 {
            var id = self.reveal_changes[i].id
            var offset = self.reveal_changes[i].offset
            if override_scroll {
                var found = false
                for var k = 0; k < self.focus_offsets.len(); k += 1 {
                    if self.focus_offsets[k].id == id {
                        self.focus_offsets[k].offset = offset
                        found = true
                        break
                    }
                }
                if !found { self.focus_offsets.push(context_scroll_request_t{id: id, offset: offset}) }
            }
            var si = self.find_scroll_index(id)
            if si >= 0 {
                var st = self.scrolls[si].state
                if st.offset != offset {
                    st.offset = offset
                    self.scrolls[si].state = st
                    self.stop_scrolling(id)
                    self.relayout = true
                }
            }
        }
    }
    context_core_clear_scroll_request(&self.reveal_changes)
}

// Context::focus_rects' full rect: a link in a paragraph has its own, any other focus node its
// node's rect, in local coordinates.
fn context_core_t.focus_full(*self, u64 id, u32 node):(bool, render.rect_t) {
    self.take_layout()
    if node as int >= self.layout_nodes.len() { return (false, render.rect_t{}) }
    for var i = 0; i < self.rich_focus_nodes.len(); i += 1 {
        if self.rich_focus_nodes[i] == node {
            var full = self.full_rect_of(id)
            if !full[0] { return (false, render.rect_t{}) }
            return (true, self.focus_local_full(id, node, full[1]))
        }
    }
    return (true, self.layout_nodes[node as int].rect)
}

fn context_core_t.reveal_focused(*self, bool override_scroll):void {
    if !self.focus.focus_set { return }
    var id = self.focus.focus
    var found = false
    var node = 0 as u32
    for var i = 0; i < self.focus.focusables.len(); i += 1 {
        if self.focus.focusables[i].id == id {
            found = true
            node = self.focus.focusables[i].node
            break
        }
    }
    if !found {
        for var i = 0; i < self.focus.menu_items.len(); i += 1 {
            if self.focus.menu_items[i].id == id {
                found = true
                node = self.focus.menu_items[i].node
                break
            }
        }
    }
    if !found {
        self.focus.reveal_focus = self.focus.settle
        return
    }
    var full = self.focus_full(id, node)
    if full[0] { self.reveal_rect(node, full[1], override_scroll) }
}

// Called by app_runner after it has refreshed layout_nodes/scroll_nodes for
// the pass just laid out. Consumes the pending reveal request like
// CPUI's after_layout focus flow.
pub fn context_core_t.apply_reveal(*self):void {
    if !self.focus.reveal_focus {
        self.reveal_override = false
    } else {
        var override = self.reveal_override
        self.reveal_override = false
        self.focus.reveal_focus = false
        self.reveal_focused(override)
    }
    if self.has_reveal {
        self.has_reveal = false
        self.reveal_widget(self.reveal)
    }
}

// Context::reveal_widget: scrolls the enclosing areas minimally to show the widget `id`.
fn context_core_t.reveal_widget(*self, u64 id):void {
    var found = false
    var node = 0 as u32
    for var i = 0; i < self.layout_widgets.len(); i += 1 {
        if self.layout_widgets[i].id == id {
            found = true
            node = self.layout_widgets[i].node
            break
        }
    }
    if !found {
        for var i = 0; i < self.focus.focusables.len(); i += 1 {
            if self.focus.focusables[i].id == id {
                found = true
                node = self.focus.focusables[i].node
                break
            }
        }
    }
    self.take_layout()
    if !found || node as int >= self.layout_nodes.len() { return }
    var full = self.focus_full(id, node)
    if full[0] {
        self.reveal_rect(node, full[1], false)
    } else {
        self.reveal_rect(node, self.layout_nodes[node as int].rect, false)
    }
}

fn context_core_t.focus_node_panned(*self, u32 node, render.rect_t rect):bool {
    if self.layout_nodes.len() == 0 { return false }
    var at = self.layout_nodes[node as int].parent
    for at != layout_none() && !self.layout_nodes[at as int].pans {
        at = self.layout_nodes[at as int].parent
    }
    if at == layout_none() { return false }
    var area = self.layout_nodes[at as int].clip.intersect(self.layout_nodes[at as int].rect)
    var win = rect
    if self.layout_transforms.len() > 0 {
        area = self.layout_nodes[at as int].clip.intersect(self.node_window_rect(at))
        win = self.node_transform(node).rect(rect)
    }
    var beside = win.x >= area.right() || win.right() <= area.x
    var level = win.y < area.bottom() && win.bottom() > area.y
    return area.w > 0.0 as f32 && area.h > 0.0 as f32 && beside && level
}

fn context_core_t.focus_stop_reachable(*self, u64 id, u32 node):bool {
    if self.layer_of_node(node) < self.modal_floor() { return false }
    if self.opacity_of_node(node) <= (0.0 as f32) && self.revealed_opacity(id) <= (0.0 as f32) { return false }
    var full = self.full_rect_of(id)
    var seen = self.visible_rect_of(id)
    if !full[0] || !seen[0] { return false }
    var visible = seen[1].w > 0.0 as f32 && seen[1].h > 0.0 as f32
    if self.scroll_nodes.len() == 0 { return visible }
    var local = self.focus_local_full(id, node, full[1])
    var plan = self.reveal_plan(node, local, true, false)
    if !plan[0] { return false }
    return visible || plan[1] || self.focus_node_panned(node, local)
}

// Tab and Shift+Tab cycle through reachable focusables within the top modal.
pub fn context_core_t.move_focus(*self, bool shift):(bool, u64) {
    var count = self.focus.focusables.len()
    if count == 0 { return (false, 0) }
    self.take_layout()
    var split = 0
    for var i = 0; i < count; i += 1 {
        var stop_id = self.focus.focusables[i].id
        var stop_node = self.focus.focusables[i].node
        if self.focus.focus_set && self.focus.focus == stop_id && self.focus_stop_reachable(stop_id, stop_node) {
            split = i
            if !shift { split += 1 }
            break
        }
    }
    var found = false
    var next = 0 as u64
    for var n = 0; n < count; n += 1 {
        var idx = 0
        if shift {
            idx = split - 1 - n
            if idx < 0 { idx = idx + count }
        } else {
            idx = split + n
            if idx >= count { idx = idx - count }
        }
        var cand = self.focus.focusables[idx]
        if !context_core_vec_has_u64(self.tab_skipped, cand.id) && self.focus_stop_reachable(cand.id, cand.node) {
            found = true
            next = cand.id
            break
        }
    }
    if !found { return (false, 0) }
    self.focus.focus_set = true
    self.focus.focus = next
    self.focus.focus_visible = true
    self.focus.reveal_focus = true
    self.focus.settle = true
    self.has_tabbed = true
    self.tabbed = next
    if self.input.shift {
        self.inspection.focus_via = FOCUS_VIA_BACK_TAB
    } else {
        self.inspection.focus_via = FOCUS_VIA_TAB
    }
    return (true, next)
}

pub fn context_core_t.move_in_menu(*self, int step):void {
    if step == 0 { return }
    var floor = self.modal_floor()
    var has_top = false
    var top_layer = 0 as u16
    for var i = 0; i < self.focus.menu_items.len(); i += 1 {
        var layer = self.layer_of_node(self.focus.menu_items[i].node)
        if layer >= floor {
            if !has_top || layer > top_layer { has_top = true; top_layer = layer }
        }
    }
    if !has_top { return }
    var count = 0
    var current = -1
    for var i = 0; i < self.focus.menu_items.len(); i += 1 {
        if self.layer_of_node(self.focus.menu_items[i].node) == top_layer {
            if self.focus.focus_set && self.focus.menu_items[i].id == self.focus.focus { current = count }
            count += 1
        }
    }
    if count == 0 { return }
    var next = 0
    if current >= 0 {
        next = (current + step) % count
        if next < 0 { next = next + count }
    } else {
        if step > 0 { next = 0 } else { next = count - 1 }
    }
    var at = 0
    for var i = 0; i < self.focus.menu_items.len(); i += 1 {
        if self.layer_of_node(self.focus.menu_items[i].node) == top_layer {
            if at == next {
                self.focus.focus_set = true
                self.focus.focus = self.focus.menu_items[i].id
                self.focus.focus_visible = true
                self.focus.reveal_focus = true
                return
            }
            at += 1
        }
    }
}

pub fn context_core_t.apply_focus_requests(*self):void {
    var fs = self.focus
    var retry = true
    var running = true
    for running && fs.focus_requests.len() > 0 {
        var req = fs.focus_requests[fs.focus_requests.len() - 1]
        var ft = fs.focus_target(req.id)
        if ft[0] {
            fs.has_sought_focus = false
            fs.sought_focus = 0
            context_core_clear_focus_request(&fs.focus_requests)
            if self.layer_of_node(ft[2]) >= self.modal_floor() {
                fs.request_focus(ft[1], req.keyboard)
                self.has_entry_focus = false
                self.focus = fs
            } else {
                fs.focus_requests.push(req)
                self.focus = fs
            }
            return
        }
        if fs.has_sought_focus && fs.sought_focus == req.id { retry = false }
        if retry && !self.has_rect(req.id) && !self.access_has(req.id) {
            fs.has_sought_focus = true
            fs.sought_focus = req.id
            fs.settle = true
            self.focus = fs
            return
        }
        var nxt = vec<context_focus_request_t>.alloc(&ac.heap, context_focus_request_t{}, 0)
        for var i = 0; i < fs.focus_requests.len() - 1; i += 1 {
            nxt.push(fs.focus_requests[i])
        }
        fs.focus_requests.deinit()
        fs.focus_requests = nxt
    }
    self.focus = fs
}

// Runs the after-layout keyboard flow in CPUI order.
pub fn context_core_t.run_focus_flow(*self):void {
    self.focus_parts()
    self.contain_modal_focus()
    var assistive = self.apply_assistive_focus()
    self.apply_focus_requests()
    var entry = self.apply_entry_focus()
    var has_tab = false
    var step = 0
    var keys = self.input.widget_keys()
    for var i = 0; i < keys.len(); i += 1 {
        var k = keys[i]
        if k == KEY_TAB { has_tab = true }
        if k == KEY_DOWN { step += 1 }
        if k == KEY_UP { step -= 1 }
    }
    var tabbed = false
    if has_tab {
        var tf = self.move_focus(self.input.shift)
        tabbed = tf[0]
        if tf[0] && self.focus.focus_set && self.focus.focus == tf[1] { self.reveal_override = true }
    }
    self.move_in_menu(step)
    // tab_focus.or(entry_focus).or(assistive_focus): the focus it gave scrolls into view.
    if !tabbed && !entry[0] && assistive[0] && self.focus.focus_set && self.focus.focus == assistive[1] {
        self.reveal_override = true
    }
}

// ---- Escape closers ----

pub fn context_core_t.register_closer(*self, u64 closer):void {
    self.closers.push(closer)
    self.closer_nodes.push(layout_none())
    self.claim_keys(1 as u64 << (KEY_ESCAPE as u64))
}

// Registers `closer`, laid out as `node` and passed through by the pointer, as closable with
// Escape, which is_top_closer then tells next pass.
pub fn context_core_t.register_closer_at(*self, u64 closer, u32 node):void {
    self.closers.push(closer)
    self.closer_nodes.push(node)
    self.claim_keys(1 as u64 << (KEY_ESCAPE as u64))
}

// Context::pointer_inside: whether the pointer is in `panel` or a popup opened from it, by the
// last layout: the topmost hit's layer, or a layer it was declared in, is the panel's.
pub fn context_core_t.pointer_inside(*self, u64 panel):bool {
    if !self.input.has_pointer { return false }
    var top = context_topmost_at(self.hits, self.input.pointer_x, self.input.pointer_y)
    if !top.ok { return false }
    var own = 0 as u16
    var found = false
    for var i = 0; i < self.hits.len(); i += 1 {
        if self.hits[i].id == panel {
            own = self.hits[i].layer
            found = true
            break
        }
    }
    if !found { return false }
    var layer = top.layer
    for layer > own {
        if layer as int >= self.layer_parents.len() { return false }
        layer = self.layer_parents[layer as int]
    }
    return layer == own
}

pub fn context_core_t.escape_closes(*self, u64 closer):bool {
    self.register_closer(closer)
    var escape = false
    for var i = 0; i < self.input.keys.len(); i += 1 {
        if self.input.keys[i] == KEY_ESCAPE { escape = true; break }
    }
    if !escape { return false }
    return !self.has_escape_target || self.escape_target == closer
}

pub fn context_core_t.has_closer(*self):bool { return self.has_escape_target }
pub fn context_core_t.is_top_closer(*self, u64 closer):bool {
    return self.has_escape_target && self.escape_target == closer
}

// Context::after_layout's escape target: the closer on the topmost layer, by the node it was
// laid out as or else its hit; the last one declared on that layer wins.
fn context_core_t.update_escape_target(*self):void {
    var has_best = false
    var best_layer = 0 as u16
    var best_id = 0 as u64
    var none = layout_none()
    for var i = 0; i < self.closers.len(); i += 1 {
        var id = self.closers[i]
        var node = none
        if i < self.closer_nodes.len() { node = self.closer_nodes[i] }
        var layer = 0 as u16
        var found = false
        if node != none {
            layer = self.layer_of_node(node)
            found = true
        } else {
            for var j = 0; j < self.hits.len(); j += 1 {
                if self.hits[j].id == id { layer = self.hits[j].layer; found = true; break }
            }
        }
        if found {
            if !has_best || layer >= best_layer {
                has_best = true
                best_layer = layer
                best_id = id
            }
        }
    }
    self.has_escape_target = has_best
    self.escape_target = best_id
}

// ---- Modal dialogs (ui/popup.rs dialog_open / dismiss_dialog / end_dialog) ----

pub fn context_dialog_id(string key):u64 {
    // Id::ROOT.with(("dialog", key)): each string hashes its bytes, then 0xff on its own.
    return ui_core_with_str(ui_core_with_str(id_root(), 'dialog'), key)
}

pub fn context_core_t.open_dialog(*self, u64 id, bool keyboard_origin):void {
    for var i = 0; i < self.dialogs.len(); i += 1 {
        if self.dialogs[i].id == id {
            self.dialogs[i].state.seen = self.frames
            return
        }
    }
    var state = context_dialog_state_t{
        seen: self.frames,
        clicks: self.clicks,
        has_opening: true,
        opening: keyboard_origin,
    }
    self.dialogs.push(context_dialog_entry_t{id: id, state: state})
}

pub fn context_core_t.open_dialog_key(*self, string key, bool keyboard_origin):void {
    self.open_dialog(context_dialog_id(key), keyboard_origin)
}

pub fn context_core_t.dialog_is_open(*self, u64 id):bool {
    for var i = 0; i < self.dialogs.len(); i += 1 {
        if self.dialogs[i].id == id { return true }
    }
    return false
}

pub fn context_core_t.dialog_dismissed(*self, u64 id):bool {
    return context_core_vec_has_u64(self.dismissed, id)
}

pub fn context_core_t.dismiss_dialog(*self, u64 id):void {
    self.dismissed.push(id)
    self.end_dialog(id)
}

pub fn context_core_t.end_dialog(*self, u64 id):void {
    var has_entry = false
    var state = context_dialog_state_t{}
    var kept = vec<context_dialog_entry_t>.alloc(&ac.heap, context_dialog_entry_t{}, 0)
    for var i = 0; i < self.dialogs.len(); i += 1 {
        if self.dialogs[i].id == id {
            has_entry = true
            state = self.dialogs[i].state
        } else {
            kept.push(self.dialogs[i])
        }
    }
    if !has_entry {
        kept.deinit()
        return
    }
    self.dialogs.deinit()
    self.dialogs = kept
    if self.has_entry_focus && self.entry_focus.dialog == id {
        self.has_entry_focus = false
        self.entry_focus = context_dialog_focus_t{}
    }
    // A close and reopen may happen without a layout in between.
    for var i = 0; i < self.scrolls.len(); i += 1 {
        if self.scrolls[i].state.has_viewport_reader && self.scrolls[i].state.viewport_reader == id {
            self.scrolls[i].state.has_viewport_reader = false
            self.scrolls[i].state.viewport_reader = 0
        }
        if self.scrolls[i].state.has_viewport_query && self.scrolls[i].state.viewport_query == id {
            self.scrolls[i].state.has_viewport_query = false
            self.scrolls[i].state.viewport_query = 0
        }
    }
    if !state.has_restore { return }
    if !state.restore_has_id { return }
    var target = state.restore_id
    if !self.has_rect(target) { return }
    self.request_focus(target, self.keyboard_origin())
    self.modal_focus_restored = true
    self.focus.focus_visible = self.focus.focus_visible && state.restore_keyboard
    self.focus_claimed = true
}

// Keeps dialogs that may still be declared this frame, drops gone scroll areas,
// and picks the topmost Escape target from this pass's closers.
pub fn context_core_t.retain_after_layout(*self):void {
    var write = 0
    for var i = 0; i < self.dialogs.len(); i += 1 {
        var e = self.dialogs[i]
        if e.state.seen + 1 >= self.frames {
            self.dialogs[write] = e
            write += 1
        }
    }
    context_core_set_dialog_len(&self.dialogs, write)
    write = 0
    for var i = 0; i < self.scrolls.len(); i += 1 {
        if self.scrolls[i].state.seen == self.frames {
            self.scrolls[write] = self.scrolls[i]
            write += 1
        } else {
            var gone = self.scrolls[i]
            self.stop_scrolling(gone.id)
            // A reader may still have used the last layout of an area that is now gone.
            if gone.state.has_viewport_query && gone.state.viewport_for(gone.id, gone.state.viewport_query)[0] { self.relayout = true }
        }
    }
    context_core_set_scroll_len(&self.scrolls, write)
    self.update_escape_target()
}

pub fn context_core_t.dialog_open(*self, u64 id, u64 scrim, bool scrim_closes):bool {
    var idx = -1
    for var i = 0; i < self.dialogs.len(); i += 1 {
        if self.dialogs[i].id == id { idx = i; break }
    }
    if idx < 0 { return false }
    self.dialogs[idx].state.seen = self.frames
    // A click that continues the double click which opened the dialog is not one outside it:
    // its press began before the scrim and the panel were there.
    var opened_clicks = self.dialogs[idx].state.clicks
    var continued = opened_clicks > 0 && self.clicks > opened_clicks
    var close = self.escape_closes(scrim)
    if scrim_closes && self.has_clicked && self.clicked == scrim && !continued { close = true }
    if close {
        self.dismiss_dialog(id)
        return false
    }
    if !self.dialogs[idx].state.has_restore {
        self.dialogs[idx].state.has_restore = true
        self.dialogs[idx].state.restore_has_id = self.focus.focus_set
        self.dialogs[idx].state.restore_id = self.focus.focus
        self.dialogs[idx].state.restore_keyboard = self.focus.focus_visible
    }
    return true
}

// ---- Scroll requests, routing and layout reconciliation ----

pub fn context_core_t.request_scroll_offset(*self, u64 id, f32 offset):void {
    self.offset_requests.push(context_scroll_request_t{id: id, offset: offset})
}
pub fn context_core_t.request_scroll_end(*self, u64 id):void {
    self.end_requests.push(id)
}
pub fn context_core_t.request_scroll_into_view(*self, u64 id, f32 offset):void {
    for var i = 0; i < self.focus_offsets.len(); i += 1 {
        if self.focus_offsets[i].id == id {
            self.focus_offsets[i].offset = offset
            return
        }
    }
    self.focus_offsets.push(context_scroll_request_t{id: id, offset: offset})
}
pub fn context_core_t.mark_sticky(*self, u64 id):void {
    self.sticky.push(id)
}
pub fn context_core_t.find_scroll_index(*self, u64 id):int {
    for var i = 0; i < self.scrolls.len(); i += 1 {
        if self.scrolls[i].id == id { return i }
    }
    return -1
}
pub fn context_core_t.has_scroll(*self, u64 id):bool {
    return self.find_scroll_index(id) >= 0
}
pub fn context_core_t.scroll_offset(*self, u64 id):f32 {
    var idx = self.find_scroll_index(id)
    if idx < 0 { return 0.0 as f32 }
    return self.scrolls[idx].state.offset
}
pub fn context_core_t.scroll_state_of(*self, u64 id):scroll_state_t {
    var idx = self.find_scroll_index(id)
    if idx < 0 { return scroll_state_new() }
    return self.scrolls[idx].state
}

// pointer.rs GESTURE: wheel and trackpad scrolls this close together make one gesture, which
// keeps to one area, unless Input::scroll_began tells a new one began.
fn context_core_gesture():f64 { return 0.3 as f64 }
// context.rs MOMENTUM_HANDOFF: momentum that starts this soon after a finger lifts from a
// trackpad goes on with its gesture.
fn context_core_momentum_handoff():f64 { return 0.05 as f64 }

// Context::scrolls (named apart from the scrolls states here): whether the scroll area `id` is
// being dragged or flinging.
pub fn context_core_t.scrolling(*self, u64 id):bool {
    var down = self.inertia[0].target()
    if down[0] && down[1] == id { return true }
    var across = self.inertia[1].target()
    return across[0] && across[1] == id
}

// Context::stop_scrolling: stops a fling or wheel glide of the scroll area `id`, which a
// scrollbar or code scrolls instead.
pub fn context_core_t.stop_scrolling(*self, u64 id):void {
    var down = &self.inertia[0]
    down.stop(id)
    var across = &self.inertia[1]
    across.stop(id)
}

// Context::catch_fling: stops a fling on a press in its scroll area that nothing above covers,
// and returns whether it did, so that the press is not a click. A press elsewhere reaches its
// widget, and the fling goes on.
pub fn context_core_t.catch_fling(*self):bool {
    if !self.input.has_pointer { return false }
    var x = self.input.pointer_x
    var y = self.input.pointer_y
    var top = context_topmost_at(self.hits, x, y)
    var caught = false
    for var axis = 0; axis < 2; axis += 1 {
        var flung = self.inertia[axis].flinging()
        if flung[0] {
            var hits = self.scroll_hits
            if axis == 1 { hits = self.scroll_hits_x }
            var on = false
            for var i = 0; i < hits.len(); i += 1 {
                var h = hits[i]
                if h.id == flung[1] && h.rect.contains(x, y) && (!top.ok || h.layer >= top.layer) {
                    on = true
                    break
                }
            }
            if on {
                var inertia = &self.inertia[axis]
                if inertia.catch_fling() { caught = true }
            }
        }
    }
    return caught
}

// Context::begin, after routing the scroll: a lifted finger flings, a fling and a wheel glide
// step on by the frame's time, and an area they reach no more stops them. At an edge, the layout
// stops them.
fn context_core_t.step_inertia(*self, f64 now):void {
    // Turning off scroll motion finishes a glide where it was going, and stops it.
    var motion = self.scroll_motion
    for var axis = 0; axis < 2; axis += 1 {
        var inertia = &self.inertia[axis]
        if self.input.released { inertia.release(now) }
        if !motion {
            var finished = inertia.finish_glide()
            if finished[0] { self.inertia_move(axis, finished[1], finished[2], now) }
        }
        var glide = inertia_glide_none()
        if motion { glide = inertia.glide_step(self.dt) }
        var step = inertia.step(self.dt)
        if step[0] { self.inertia_move(axis, step[1], step[2], now) }
        if glide[0] { self.inertia_move(axis, glide[1], glide[2], now) }
        if inertia.active() { self.repaint = true }
    }
}

fn inertia_glide_none():(bool, u64, f32) { return (false, 0 as u64, 0.0 as f32) }

// Moves the area `id` by `delta` for inertia, or stops it when the area is gone.
fn context_core_t.inertia_move(*self, int axis, u64 id, f32 delta, f64 now):void {
    var at = self.find_scroll_index(id)
    if at < 0 {
        var inertia = &self.inertia[axis]
        inertia.stop(id)
        return
    }
    var state = &self.scrolls[at].state
    state.offset += delta
    state.has_moved_at = true
    state.moved_at = now
}

// pointer.rs gesture_target: the area a scroll along `axis` (0 down, 1 across) moves from `hit`,
// the innermost under the pointer: the one its gesture started in while the gesture goes on, so
// that it stops at that area's edge; else the innermost of `hit` and the areas around it that can
// still scroll in `delta`'s direction, so that a new gesture at an edge moves the area around.
fn context_core_t.gesture_target(*self, int axis, u64 hit, f32 delta, f64 now):u64 {
    if self.input.touch_scroll {
        var dragging = self.inertia[axis].dragging()
        if dragging[0] { return dragging[1] }
    } else {
        var has_gesture = self.has_gesture_y
        var gesture_id = self.gesture_y_id
        var gesture_at = self.gesture_y_at
        if axis == 1 {
            has_gesture = self.has_gesture_x
            gesture_id = self.gesture_x_id
            gesture_at = self.gesture_x_at
        }
        if has_gesture && now - gesture_at < context_core_gesture() && self.in_scroll_chain(hit, gesture_id) {
            return gesture_id
        }
    }
    var cur = hit
    for true {
        var at = self.find_scroll_index(cur)
        if at < 0 { break }
        var st = &self.scrolls[at].state
        if st.room(delta) > (0.0 as f32) { return cur }
        if !st.has_parent { break }
        cur = st.parent
    }
    return hit
}

// Whether `id` is `hit` or an area around it (successors through ScrollState::parent).
fn context_core_t.in_scroll_chain(*self, u64 hit, u64 id):bool {
    var cur = hit
    for true {
        if cur == id { return true }
        var at = self.find_scroll_index(cur)
        if at < 0 { return false }
        var st = &self.scrolls[at].state
        if !st.has_parent { return false }
        cur = st.parent
    }
    return false
}

// pointer.rs drag_axes: the axes (down, across) a finger drag moves `targets` along: both of an
// area scrolling both ways, else the one the drag started along.
fn context_core_t.drag_axes(*self, bool has_down, u64 down, bool has_across, u64 across, f32 dy, f32 dx):(bool, bool) {
    var dragging_down = self.inertia[0].has_drag
    var dragging_across = self.inertia[1].has_drag
    if dragging_down || dragging_across { return (dragging_down, dragging_across) }
    if has_down && has_across && across == context_across(down) { return (true, true) }
    var sideways = has_across && (render.fabs_f32(dx) > render.fabs_f32(dy) || !has_down)
    return (!sideways, sideways)
}

// pointer.rs end_scroll_flow: ends a phased trackpad gesture; its momentum is over.
fn context_core_t.end_scroll_flow(*self):void {
    self.flow_has_owner_y = false
    self.flow_owner_y = 0
    self.flow_has_owner_x = false
    self.flow_owner_x = 0
    self.flow_active = false
    self.flow_has_ended = false
    self.flow_ended = 0.0
    self.flow_swapped = false
}

// pointer.rs scroll_owner: the area a phased trackpad gesture owns on `axis`, while it is still
// shown and not covered by a higher layer than `top`.
fn context_core_t.scroll_owner(*self, int axis, hit_option_t top):(bool, u64) {
    var has = self.flow_has_owner_y
    var id = self.flow_owner_y
    var hits = self.scroll_hits
    if axis == 1 {
        has = self.flow_has_owner_x
        id = self.flow_owner_x
        hits = self.scroll_hits_x
    }
    if !has { return (false, 0) }
    for var i = 0; i < hits.len(); i += 1 {
        var h = hits[i]
        if h.id == id {
            var reachable = h.rect.w > (0.0 as f32) && h.rect.h > (0.0 as f32) && (!top.ok || h.layer >= top.layer) && self.find_scroll_index(id) >= 0
            if reachable { return (true, id) }
            return (false, 0)
        }
    }
    return (false, 0)
}

// The topmost area of `hits` under the pointer that no higher layer than `top` covers.
fn context_core_t.reachable_scroll(*self, vec<hit_t> hits, hit_option_t top):hit_option_t {
    if !self.input.has_pointer { return hit_option_t{} }
    var found = context_topmost_at(hits, self.input.pointer_x, self.input.pointer_y)
    if found.ok && top.ok && found.layer < top.layer { return hit_option_t{} }
    return found
}

// pointer.rs route_scroll: moves the areas under the pointer by this frame's scroll, as a wheel's
// notches (which glide), a trackpad's phased gesture (which keeps to its area through its
// momentum) or a finger's drag (which flings when it lifts) does.
pub fn context_core_t.route_scroll(*self, f64 now):void {
    if self.input.scroll_began {
        self.has_gesture_y = false
        self.has_gesture_x = false
        // A finger touched the trackpad: the next scroll picks its area afresh, even while the
        // last gesture still coasts.
        self.end_scroll_flow()
        self.flow_active = !self.input.scroll_notches
    } else if self.flow_has_ended && now - self.flow_ended >= context_core_momentum_handoff() {
        self.end_scroll_flow()
    }
    if self.input.scroll_ended {
        self.flow_has_ended = true
        self.flow_ended = now
    }
    var dx = self.input.scroll_x
    var dy = self.input.scroll
    if dx == (0.0 as f32) && dy == (0.0 as f32) { return }
    self.stat_scroll_routes += 1
    var touch = self.input.touch_scroll
    // Discrete wheel steps and backends without phases route each scroll on its own.
    var continuous = !touch && self.flow_active && !self.input.scroll_notches
    if continuous {
        // Momentum that starts as the fingers lift goes on in the same area.
        self.flow_has_ended = false
    } else if !touch && self.input.scroll_notches {
        // A wheel's notches are discrete scrolls, not the rest of a trackpad gesture.
        self.end_scroll_flow()
    }
    // Areas covered by a higher layer do not scroll.
    var top = hit_option_t{}
    if self.input.has_pointer { top = context_topmost_at(self.hits, self.input.pointer_x, self.input.pointer_y) }
    var hit_y = self.reachable_scroll(self.scroll_hits, top)
    var hit_x = self.reachable_scroll(self.scroll_hits_x, top)
    var input = hit_x.ok && context_core_vec_has_u64(self.text_inputs.editables, hit_x.id)
    var swap = !hit_y.ok
    if continuous {
        // Keep a horizontal area the vertical wheel scrolled for the whole gesture.
        swap = self.flow_swapped || (!hit_y.ok && !self.flow_has_owner_y)
    }
    if !touch && dx == (0.0 as f32) && !input && swap {
        // Only a horizontal area: the vertical wheel scrolls it, unless it is a text input, whose
        // text a wheel does not move.
        dx = dy
        dy = 0.0 as f32
        if continuous { self.flow_swapped = true }
    }
    var has_down = false
    var down = 0 as u64
    var has_across = false
    var across = 0 as u64
    if !touch && continuous {
        if dy != (0.0 as f32) {
            if self.flow_has_owner_y {
                // An area that closed or is covered takes the rest of the gesture with it.
                var owned = self.scroll_owner(0, top)
                has_down = owned[0]
                down = owned[1]
            } else if hit_y.ok {
                down = self.gesture_target(0, hit_y.id, dy, now)
                has_down = true
                self.flow_has_owner_y = true
                self.flow_owner_y = down
            }
        }
        if dx != (0.0 as f32) {
            if self.flow_has_owner_x {
                var owned_x = self.scroll_owner(1, top)
                has_across = owned_x[0]
                across = owned_x[1]
            } else if hit_x.ok {
                across = self.gesture_target(1, hit_x.id, dx, now)
                has_across = true
                self.flow_has_owner_x = true
                self.flow_owner_x = across
            }
        }
    } else {
        if hit_y.ok {
            down = self.gesture_target(0, hit_y.id, dy, now)
            has_down = true
        }
        if hit_x.ok {
            across = self.gesture_target(1, hit_x.id, dx, now)
            has_across = true
        }
    }
    var moved_down = dy != (0.0 as f32)
    var moved_across = dx != (0.0 as f32)
    if touch {
        var axes = self.drag_axes(has_down, down, has_across, across, dy, dx)
        moved_down = axes[0]
        moved_across = axes[1]
    }
    // A wheel's notches glide, unless scroll motion is off.
    var glides = self.input.scroll_notches && !touch && self.scroll_motion
    if has_down && moved_down { self.scroll_by(0, down, dy, touch, glides, now) }
    if has_across && moved_across { self.scroll_by(1, across, dx, touch, glides, now) }
}

// route_scroll's step for one axis: the area `id` moves by `delta`, now or by a glide, and a
// finger's drag is recorded for its fling.
fn context_core_t.scroll_by(*self, int axis, u64 id, f32 window_delta, bool touch, bool glides, f64 now):void {
    // In the area's local pixels, under Container::scale.
    var delta = window_delta
    var at_scale = self.find_scroll_index(id)
    if at_scale >= 0 { delta = window_delta / self.scrolls[at_scale].state.local_transform().scale }
    if !touch {
        if axis == 0 {
            self.has_gesture_y = true
            self.gesture_y_id = id
            self.gesture_y_at = now
        } else {
            self.has_gesture_x = true
            self.gesture_x_id = id
            self.gesture_x_at = now
        }
    }
    var inertia = &self.inertia[axis]
    if glides {
        var at = now
        if self.input.has_scroll_at { at = self.input.scroll_at }
        inertia.notch(id, delta, at, now, self.dt)
        return
    }
    var si = self.find_scroll_index(id)
    if si >= 0 {
        var state = &self.scrolls[si].state
        state.offset += delta
        state.has_moved_at = true
        state.moved_at = now
        self.stat_scroll_steps += 1
    }
    if touch { inertia.drag(id, delta, now) }
}

fn context_core_t.first_request_offset(*self, vec<context_scroll_request_t> requests, u64 id):(bool, f32) {
    for var i = 0; i < requests.len(); i += 1 {
        if requests[i].id == id { return (true, requests[i].offset) }
    }
    return (false, 0.0 as f32)
}

fn context_core_rect_eq(render.rect_t a, render.rect_t b):bool {
    return a.x == b.x && a.y == b.y && a.w == b.w && a.h == b.h
}

// Per-scroll-area after_layout reconciliation (context.rs after_layout, the loop over the
// scrollers, lines 1694-1761): request/end/sticky resolution, clamp, detached tracking,
// viewport reader handoff, and whether the area needs another pass. `drawn` is the pixel
// offset the area was laid out at (Node::scroll, set by apply_scroll_offsets) at `scale`.
// Another pass (self.relayout) follows when the offset no longer draws at that pixel, when
// the area was resized while it can scroll or could, when it detached from its end or
// reattached, or when a reader of its viewport would now read another clip: the build reads
// the state (the scrollbar thumb, the rows of a virtual list), so these rebuild.
// Returns whether this area asked for another pass.
// `parent` is the nearest area around it on its layer that scrolls the same way, if any.
pub fn context_core_t.layout_scroll_drawn(*self, u64 id, f32 viewport, f32 extent, render.rect_t frame, render.rect_t clip, bool horizontal, i32 drawn, f32 scale, bool has_parent, u64 parent):bool {
    var idx = self.find_scroll_index(id)
    if idx < 0 {
        self.scrolls.push(context_scroll_entry_t{id: id, state: scroll_state_new()})
        idx = self.scrolls.len() - 1
    }
    if self.scrolls[idx].foreseen {
        var entry = &self.scrolls[idx]
        entry.foreseen = false
        if entry.state.viewport != viewport || entry.state.extent != extent {
            entry.state.offset = entry.offset_was
            entry.state.extent = entry.extent_was
        }
    }
    var st = self.scrolls[idx].state
    var max = extent - viewport
    if max < (0.0 as f32) { max = 0.0 as f32 }
    var fo = self.first_request_offset(self.focus_offsets, id)
    var orq = self.first_request_offset(self.offset_requests, id)
    var asked = false
    var asked_offset = 0.0 as f32
    if fo[0] { asked = true; asked_offset = fo[1] } else if orq[0] { asked = true; asked_offset = orq[1] }
    var wanted = st.offset
    if asked { wanted = asked_offset }
    var first = st.seen == 0
    var moved_away = !first && wanted < st.laid
    var moved_toward = !first && wanted > st.laid
    var end_requested = !fo[0] && context_core_vec_has_u64(self.end_requests, id)
    var to_end = end_requested || (context_core_vec_has_u64(self.sticky, id) && !moved_away && st.at_end())
    var offset = st.offset
    if asked {
        offset = asked_offset
        if offset > max { offset = max }
    } else if to_end {
        offset = max
    } else {
        offset = context_core_clampf(offset, 0.0 as f32, max)
    }
    var detached = st.detached
    if to_end || offset >= max {
        detached = false
    } else if moved_away {
        detached = true
    } else if moved_toward && offset >= max - context_core_end_slack() {
        detached = false
    }
    var detached_changed = detached != st.detached
    // Clamped or set, it stops a fling.
    var stops = offset != st.offset || asked
    // The thumb depends on the area's size. Where an outer scroll moved the area matters
    // only to a thumb being dragged, which follows the pointer from there.
    var resized = st.viewport != viewport || st.extent != extent || st.frame.w != frame.w || st.frame.h != frame.h
    if !resized && self.has_active && self.active == context_scroll_thumb(id) {
        resized = !context_core_rect_eq(st.frame, frame)
    }
    // What was built for an overflow that is gone, as its bar, goes with another pass.
    var overflowed = st.overflows()
    var relayout = false
    if st.has_viewport_query {
        var known = st.viewport_for(id, st.viewport_query)
        relayout = !known[0] || !context_core_rect_eq(known[1], clip)
    }
    st.offset = offset
    st.viewport = viewport
    st.extent = extent
    st.frame = frame
    st.transform = self.scroll_transform
    st.clip = clip
    st.horizontal = horizontal
    st.has_parent = has_parent
    st.parent = parent
    st.laid = offset
    st.detached = detached
    st.seen = self.frames
    st.has_viewport_reader = st.has_viewport_query
    st.viewport_reader = st.viewport_query
    st.has_viewport_query = false
    st.viewport_query = 0
    self.scrolls[idx].state = st
    if stops { self.stop_scrolling(id) }
    var moved = context_scroll_px(offset, scale) != drawn
    if moved || (resized && (max > (0.0 as f32) || overflowed)) || detached_changed { relayout = true }
    if relayout { self.relayout = true }
    return relayout
}

// Before a list of rows of one height is built: what there is to scroll will be `extent`. Where layout_scroll_drawn would
// put the list for that is where it is built, so that no second pass has to follow it to its end or back from beyond it.
// Only without input, which goes by the rows that were shown.
fn context_core_t.foresee_extent(*self, u64 id, f32 extent):void {
    var at = self.find_scroll_index(id)
    if at < 0 || !self.input.quiet() || self.has_active || self.has_clicked { return }
    var entry = &self.scrolls[at]
    var st = &entry.state
    if entry.foreseen || st.seen == 0 || st.extent == extent || !(st.viewport > 0.0) || st.horizontal || st.offset != st.laid { return }
    if self.first_request_offset(self.focus_offsets, id)[0] || self.first_request_offset(self.offset_requests, id)[0] || context_core_vec_has_u64(self.end_requests, id) { return }
    var max = extent - st.viewport
    if max < 0.0 { max = 0.0 }
    var offset = st.offset
    if offset > max || (context_core_vec_has_u64(self.sticky, id) && st.at_end()) { offset = max }
    entry.foreseen = true
    entry.offset_was = st.offset
    entry.extent_was = st.extent
    st.extent = extent
    if offset != st.offset {
        st.offset = offset
        self.stop_scrolling(id)
    }
}

// layout_scroll_drawn for an area no build laid out (app_runner's headless areas): it counts
// as drawn where a build would have put it, at its offset clamped before this layout.
pub fn context_core_t.layout_scroll(*self, u64 id, f32 viewport, f32 extent, render.rect_t frame, render.rect_t clip, bool horizontal):bool {
    var scale = self.layout_scale
    var drawn = context_scroll_px(self.scroll_state_of(id).metrics().offset, scale)
    return self.layout_scroll_drawn(id, viewport, extent, frame, clip, horizontal, drawn, scale, false, 0)
}

// Frees what a window's context holds when the window goes. Its text, themes and options are the application's.
fn context_core_t.deinit(*self):void {
    for i in 0..self.toasts.len() { ui_toast_entry_free(&self.toasts[i]) }
    if self.has_clipboard_image { self.clipboard_image.png_data.deinit() }
    self.input.deinit()
    self.focus.focusables.deinit()
    self.focus.menu_items.deinit()
    self.focus.parts.deinit()
    self.focus.focus_requests.deinit()
    libc.free(self.window_requests.waker as anyptr)
    self.window_requests.title.deinit()
    self.window_requests.badge.deinit()
    self.drags.deinit()
    self.inspection.timings.deinit()
    self.inspection.focus_log.deinit()
    self.window_state.windows.deinit()
    self.window_state.open_windows.deinit()
    self.window_state.monitors.deinit()
    self.window_state.monitor_bounds.deinit()
    self.touch.menu.deinit()
    self.rect_index.deinit()
    self.local_index.deinit()
    self.toggle_index.deinit()
    self.inside_index.deinit()
    self.damage.deinit()
    self.text_inputs.deinit()
    self.actions.deinit()
    self.hits.deinit()
    self.scroll_hits.deinit()
    self.scroll_hits_x.deinit()
    self.rects.deinit()
    self.local_rects.deinit()
    self.layout_transforms.deinit()
    self.layout_child_transforms.deinit()
    self.layers.deinit()
    self.layer_parents.deinit()
    self.opacities.deinit()
    self.scrolls.deinit()
    self.pressed_through.deinit()
    self.node_widgets.deinit()
    self.layout_nodes.deinit()
    self.scroll_nodes.deinit()
    self.reveal_changes.deinit()
    self.tooltip_labels.deinit()
    self.rich_focus_nodes.deinit()
    self.decorations.deinit()
    self.layout_widgets.deinit()
    self.tab_skipped.deinit()
    self.focus_holders.deinit()
    self.focus_held.deinit()
    self.menu_items_before.deinit()
    self.parts_before.deinit()
    self.dialogs.deinit()
    self.dismissed.deinit()
    self.closers.deinit()
    self.closer_nodes.deinit()
    self.offset_requests.deinit()
    self.focus_offsets.deinit()
    self.end_requests.deinit()
    self.sticky.deinit()
    self.row_goals.deinit()
    self.snaps.deinit()
    self.title_bar_widgets.deinit()
    self.clipboard_copy.deinit()
    self.access.deinit()
    for i in self.access_request_head..self.access_requests.len() { self.access_requests[i].value.deinit() }
    self.access_requests.deinit()
    self.access_value.deinit()
    self.disabled_items.deinit()
    self.disabled_days.deinit()
    self.toasts.deinit()
    self.reveal_on_focus.deinit()
    self.culled.deinit()
    self.row_requests.deinit()
    for i in 0..self.lists.len() { self.lists[i].rows.deinit() }
    self.lists.deinit()
    self.row_scopes.deinit()
    self.toggles.deinit()
    self.inside.deinit()
    self.tree_lines.deinit()
    self.last_tree_lines.deinit()
    self.grabbers.deinit()
    self.pinchers.deinit()
    self.selectables.deinit()
}
