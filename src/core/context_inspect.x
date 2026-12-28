mod core

import allocator as ac
import cpui.src.font.{font_ui}
import cpui.src.render

// Port of inspect.rs and the inspection part of context.rs: frame timing (Ui::profile_frames,
// Context::frame_times and frame_trace) and the focus inspector (Ui::inspect_focus,
// Context::focus_history, paint::inspect).

// TIMINGS: the frames kept while timing.
pub const FRAME_TIMINGS = 120
// FOCUS_LOG: the focus changes kept while inspecting.
pub const FOCUS_LOG = 32

// FocusVia: what moved the focus.
pub const FOCUS_VIA_TAB = 0
pub const FOCUS_VIA_BACK_TAB = 1
pub const FOCUS_VIA_OTHER = 2

// FrameTiming: how long one frame took, in seconds: routing its input, building and laying out
// its passes, painting it, and in all.
pub type frame_timing_t = struct {
    f64 input
    f64 layout
    f64 paint
    f64 total
}

// FocusChange: a widget the focus moved to, and what moved it there.
pub type focus_change_t = struct {
    u64 id
    int via
}

pub type context_inspect_t = struct {
    // Whether frames are timed, and the last ones timed, oldest first.
    bool timing
    vec<frame_timing_t> timings
    // Whether the focused widget is outlined, and the focus changes kept while it is.
    bool inspect
    vec<focus_change_t> focus_log
    // The widget focus was with when last recorded, what moved it there this frame, and whether
    // the inspector drew the last frame.
    bool has_focused_seen
    u64 focused_seen
    int focus_via
    bool inspected
    // When the timed frame's hints and damage were declared, 0 before: Context::draw's layout
    // phase ends there, its paint phase begins.
    u64 declared
}

pub fn context_inspect_new():context_inspect_t {
    return context_inspect_t{
        timings: vec<frame_timing_t>.alloc(&ac.heap, frame_timing_t{}, 0),
        focus_log: vec<focus_change_t>.alloc(&ac.heap, focus_change_t{}, 0),
        focus_via: FOCUS_VIA_OTHER,
    }
}

// Context::profile_frames: times each frame from the next one on; off forgets the frames kept.
pub fn context_core_t.profile_frames(*self, bool on):void {
    self.inspection.timing = on
    if !on { frame_vec_clear(&self.inspection.timings) }
}

// Context::frame_times: the last frames timed, oldest first.
pub fn context_core_t.frame_times(*self):vec<frame_timing_t> {
    return self.inspection.timings
}

fn inspect_push_str(ptr<vec<u8>> out, string s) {
    var i = 0
    for i < s.len() {
        out.push(s[i])
        i += 1
    }
}

fn inspect_push_u64(ptr<vec<u8>> out, u64 value) {
    [u8; 24] digits = [0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0]
    var n = 0
    var v = value
    if v == 0 {
        out.push(48 as u8)
        return
    }
    for v > 0 {
        digits[n] = (48 + (v % 10)) as u8
        v = v / 10
        n += 1
    }
    for n > 0 {
        n -= 1
        out.push(digits[n])
    }
}

// {:.0}: rounded to a whole number, halves away from zero as Rust's formatting does.
fn inspect_push_whole(ptr<vec<u8>> out, f32 v) {
    var x = v as f64
    if x < 0.0 {
        out.push(45 as u8)
        x = -x
    }
    inspect_push_u64(out, (x + 0.5) as u64)
}

// {:.3} of `seconds` in milliseconds.
fn inspect_push_ms(ptr<vec<u8>> out, f64 seconds) {
    var thousandths = (seconds * 1000000.0 + 0.5) as u64
    inspect_push_u64(out, thousandths / 1000)
    out.push(46 as u8)
    var rest = thousandths % 1000
    out.push((48 + rest / 100) as u8)
    out.push((48 + (rest / 10) % 10) as u8)
    out.push((48 + rest % 10) as u8)
}

fn inspect_string(vec<u8> bytes):string {
    if bytes.len() == 0 { return '' }
    return string.alloc(&ac.heap, &bytes[0] as anyptr, bytes.len())
}

// Context::frame_trace: the frames timed as JSON, in milliseconds:
// {"frames":[{"input":..,"layout":..,"paint":..,"total":..},..]}.
pub fn context_core_t.frame_trace(*self):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    inspect_push_str(&out, '{"frames":[')
    var i = 0
    for i < self.inspection.timings.len() {
        var t = self.inspection.timings[i]
        if i > 0 { out.push(44 as u8) }
        inspect_push_str(&out, '{"input":')
        inspect_push_ms(&out, t.input)
        inspect_push_str(&out, ',"layout":')
        inspect_push_ms(&out, t.layout)
        inspect_push_str(&out, ',"paint":')
        inspect_push_ms(&out, t.paint)
        inspect_push_str(&out, ',"total":')
        inspect_push_ms(&out, t.total)
        out.push(125 as u8)
        i += 1
    }
    inspect_push_str(&out, ']}')
    var s = inspect_string(out)
    out.deinit()
    return s
}

// Context::inspect_focus: outlines the focused widget and keeps where focus goes; off forgets it.
pub fn context_core_t.inspect_focus(*self, bool on):void {
    self.inspection.inspect = on
    if !on {
        frame_vec_clear(&self.inspection.focus_log)
        self.inspection.has_focused_seen = false
        self.inspection.focused_seen = 0
    }
}

// Context::focus_history: the widgets focus moved to while inspecting, oldest first.
pub fn context_core_t.focus_history(*self):vec<focus_change_t> {
    return self.inspection.focus_log
}

// Context::draw's record of a focus change, after the passes of a frame.
pub fn context_core_t.record_focus_change(*self):void {
    var s = &self.inspection
    if !s.inspect { return }
    var focus_set = self.focus.focus_set
    var focus = self.focus.focus
    if focus_set == s.has_focused_seen && (!focus_set || focus == s.focused_seen) { return }
    s.has_focused_seen = focus_set
    s.focused_seen = focus
    if !focus_set { return }
    if s.focus_log.len() >= FOCUS_LOG {
        var i = 0
        for i + 1 < s.focus_log.len() {
            s.focus_log[i] = s.focus_log[i + 1]
            i += 1
        }
        s.focus_log[s.focus_log.len() - 1] = focus_change_t{id: focus, via: s.focus_via}
        return
    }
    s.focus_log.push(focus_change_t{id: focus, via: s.focus_via})
}

// Context::draw's timing of a frame, kept while timing.
pub fn context_core_t.record_frame_timing(*self, frame_timing_t timing):void {
    var s = &self.inspection
    if s.timings.len() >= FRAME_TIMINGS {
        var i = 0
        for i + 1 < s.timings.len() {
            s.timings[i] = s.timings[i + 1]
            i += 1
        }
        s.timings[s.timings.len() - 1] = timing
        return
    }
    s.timings.push(timing)
}

// Debug for accesskit::Role.
pub fn access_role_debug_name(int role):string {
    if role == ACCESS_ROLE_ALERT { return 'Alert' }
    if role == ACCESS_ROLE_BUTTON { return 'Button' }
    if role == ACCESS_ROLE_CHECK_BOX { return 'CheckBox' }
    if role == ACCESS_ROLE_COLUMN_HEADER { return 'ColumnHeader' }
    if role == ACCESS_ROLE_COMBO_BOX { return 'ComboBox' }
    if role == ACCESS_ROLE_DEFINITION { return 'Definition' }
    if role == ACCESS_ROLE_DESCRIPTION_LIST { return 'DescriptionList' }
    if role == ACCESS_ROLE_DIALOG { return 'Dialog' }
    if role == ACCESS_ROLE_GROUP { return 'Group' }
    if role == ACCESS_ROLE_HEADING { return 'Heading' }
    if role == ACCESS_ROLE_IMAGE { return 'Image' }
    if role == ACCESS_ROLE_LABEL { return 'Label' }
    if role == ACCESS_ROLE_LINK { return 'Link' }
    if role == ACCESS_ROLE_LIST { return 'List' }
    if role == ACCESS_ROLE_LIST_BOX { return 'ListBox' }
    if role == ACCESS_ROLE_LIST_BOX_OPTION { return 'ListBoxOption' }
    if role == ACCESS_ROLE_LIST_ITEM { return 'ListItem' }
    if role == ACCESS_ROLE_MENU { return 'Menu' }
    if role == ACCESS_ROLE_MENU_BAR { return 'MenuBar' }
    if role == ACCESS_ROLE_MENU_ITEM { return 'MenuItem' }
    if role == ACCESS_ROLE_MENU_ITEM_CHECK_BOX { return 'MenuItemCheckBox' }
    if role == ACCESS_ROLE_METER { return 'Meter' }
    if role == ACCESS_ROLE_MULTILINE_TEXT_INPUT { return 'MultilineTextInput' }
    if role == ACCESS_ROLE_NAVIGATION { return 'Navigation' }
    if role == ACCESS_ROLE_PASSWORD_INPUT { return 'PasswordInput' }
    if role == ACCESS_ROLE_PROGRESS_INDICATOR { return 'ProgressIndicator' }
    if role == ACCESS_ROLE_RADIO_BUTTON { return 'RadioButton' }
    if role == ACCESS_ROLE_RADIO_GROUP { return 'RadioGroup' }
    if role == ACCESS_ROLE_ROW { return 'Row' }
    if role == ACCESS_ROLE_SLIDER { return 'Slider' }
    if role == ACCESS_ROLE_SPIN_BUTTON { return 'SpinButton' }
    if role == ACCESS_ROLE_SPLITTER { return 'Splitter' }
    if role == ACCESS_ROLE_STATUS { return 'Status' }
    if role == ACCESS_ROLE_SWITCH { return 'Switch' }
    if role == ACCESS_ROLE_TAB { return 'Tab' }
    if role == ACCESS_ROLE_TAB_LIST { return 'TabList' }
    if role == ACCESS_ROLE_TABLE { return 'Table' }
    if role == ACCESS_ROLE_TERM { return 'Term' }
    if role == ACCESS_ROLE_TEXT_INPUT { return 'TextInput' }
    if role == ACCESS_ROLE_TITLE_BAR { return 'TitleBar' }
    if role == ACCESS_ROLE_TOOLTIP { return 'Tooltip' }
    if role == ACCESS_ROLE_TREE { return 'Tree' }
    if role == ACCESS_ROLE_TREE_ITEM { return 'TreeItem' }
    if role == ACCESS_ROLE_WINDOW { return 'Window' }
    return 'Unknown'
}

// "Id(<id>) <role> <w>×<h> at <x>,<y>", as paint::inspect names the focused widget.
fn inspect_label(u64 id, bool has_role, int role, render.rect_t rect):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    inspect_push_str(&out, 'Id(')
    inspect_push_u64(&out, id)
    inspect_push_str(&out, ') ')
    if has_role {
        inspect_push_str(&out, access_role_debug_name(role))
    } else {
        inspect_push_str(&out, 'unknown')
    }
    out.push(32 as u8)
    inspect_push_whole(&out, rect.w)
    inspect_push_str(&out, '×')
    inspect_push_whole(&out, rect.h)
    inspect_push_str(&out, ' at ')
    inspect_push_whole(&out, rect.x)
    out.push(44 as u8)
    inspect_push_whole(&out, rect.y)
    var s = inspect_string(out)
    out.deinit()
    return s
}

// paint::inspect: outlines the focused widget and names it by id, role and bounds, over the frame
// it was drawn in.
fn paint_inspect(ptr<ui_core_t> ui, ptr<render.frame_t> frame, ptr<paint_text_source_t> src) {
    var ctx = &ui.ctx
    if !ctx.focus.focus_set { return }
    var id = ctx.focus.focus
    var visible = ctx.visible_rect_of(id)
    if !visible[0] { return }
    var clip = frame.bounds_rect()
    var rect = visible[1].intersect(clip)
    if rect.w <= 0.0 || rect.h <= 0.0 { return }
    var accent = ui.theme.accent
    var width = 1.5 as f32
    var none = render.corners_t{}
    frame.rect_clipped(render.rect_t{x: rect.x, y: rect.y, w: rect.w, h: width}, none, accent, clip)
    frame.rect_clipped(render.rect_t{x: rect.x, y: rect.y + rect.h - width, w: rect.w, h: width}, none, accent, clip)
    frame.rect_clipped(render.rect_t{x: rect.x, y: rect.y, w: width, h: rect.h}, none, accent, clip)
    frame.rect_clipped(render.rect_t{x: rect.x + rect.w - width, y: rect.y, w: width, h: rect.h}, none, accent, clip)
    var role = ctx.role_of(id)
    var text = inspect_label(id, role[0], role[1], rect)
    var face = font_ui(11.0)
    var layout = paint_sw_input_layout(src, face, text, 0)
    var ascent = 8.8 as f32
    var descent = 2.2 as f32
    var text_width = 6.6 * (text.len() as f32)
    if layout.status == 1 {
        ascent = layout.ascent
        descent = layout.descent
        text_width = layout.width
    }
    var height = ascent + descent
    var top = rect.y - height - 4.0
    if top < clip.y { top = clip.y }
    var band = render.rect_t{x: rect.x, y: top, w: text_width + 6.0, h: height + 4.0}
    frame.rect_clipped(band, render.corners_t{top_left: 3.0, top_right: 3.0, bottom_right: 3.0, bottom_left: 3.0}, ui.theme.foreground, clip)
    paint_sw_rich_text(frame, face, rect.x + 3.0, top + 2.0 + ascent, text, ui.theme.background, clip, src as anyptr)
}

// ---- Ui ----

// Ui::profile_frames: times each frame (Context::frame_times, frame_trace) from the next one on.
pub fn ui_core_t.profile_frames(*self, bool on):void {
    self.ctx.profile_frames(on)
}

// Ui::frame_times: the last frames timed, oldest first.
pub fn ui_core_t.frame_times(*self):vec<frame_timing_t> {
    return self.ctx.frame_times()
}

// Ui::frame_trace: the frames timed as JSON.
pub fn ui_core_t.frame_trace(*self):string {
    return self.ctx.frame_trace()
}

// Ui::inspect_focus: outlines the focused widget, named by id, role and bounds, and keeps where
// focus goes (Ui::focus_history).
pub fn ui_core_t.inspect_focus(*self, bool on):void {
    self.ctx.inspect_focus(on)
}

// Ui::focus_history: the widgets focus moved to while inspecting, oldest first.
pub fn ui_core_t.focus_history(*self):vec<focus_change_t> {
    return self.ctx.focus_history()
}
