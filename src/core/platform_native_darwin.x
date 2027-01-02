#!target darwin
mod core

import libc
import allocator as ac
import objc
import objc.app_kit as ak
import objc.core_foundation as cf
import objc.core_graphics as cg
import objc.foundation as ns
import objc.io_surface as io
import objc.quartz_core as ca
import objc.uniform_type_identifiers as ut
import cpui.src.render

// The windows of macOS: AppKit, through the library objc. A window is made hidden unless `visible` is set.
//
// Frames are presented as present/apple.rs does: an IOSurface shown by a CALayer sublayer.

// The pixels of a frame of a window to be drawn, 0xAARRGGBB, `stride` a row: the memory of its surface `index`, which `kept`
// what was drawn there last.
pub type platform_native_canvas_t = struct {
    bool ok
    int index
    anyptr base
    int stride
    bool kept
}

ak.ns_application_t g_mac_app = null

[u64; 32] g_mac_live_windows = []
int g_mac_live_count = 0
// What mac_check_window last told of each live window: whether key (-1 unknown) and its scale.
[int; 32] g_mac_live_key = []
[f32; 32] g_mac_live_scale = []
// The clock of the screen each is on, null until it first animates.
[ca.ca_display_link_t; 32] g_mac_live_link = []
// The window the events being pushed are for.
u64 g_mac_event_window = 0
[u64; 128] g_mac_q_window = []

[u32; 128] g_mac_q_kind = []
[u64; 128] g_mac_q_wparam = []
[i64; 128] g_mac_q_lparam = []
[i32; 128] g_mac_q_a = []
[i32; 128] g_mac_q_b = []
int g_mac_q_head = 0
int g_mac_q_tail = 0
int g_mac_q_count = 0
// The loop is in nextEventMatchingMask, waiting for an event of the system.
bool g_mac_waiting = false

fn mac_register_window(u64 id):bool {
    for var i = 0; i < g_mac_live_count; i += 1 {
        if g_mac_live_windows[i] == id { return true }
    }
    if g_mac_live_count >= 32 { return false }
    g_mac_live_windows[g_mac_live_count] = id
    g_mac_live_key[g_mac_live_count] = -1
    g_mac_live_scale[g_mac_live_count] = 0.0
    g_mac_live_link[g_mac_live_count] = null
    g_mac_live_count += 1
    return true
}

fn mac_unregister_window(u64 id):bool {
    for var i = 0; i < g_mac_live_count; i += 1 {
        if g_mac_live_windows[i] == id {
            mac_display_link_forget(g_mac_live_link[i])
            for var j = i; j < g_mac_live_count - 1; j += 1 {
                g_mac_live_windows[j] = g_mac_live_windows[j + 1]
                g_mac_live_key[j] = g_mac_live_key[j + 1]
                g_mac_live_scale[j] = g_mac_live_scale[j + 1]
                g_mac_live_link[j] = g_mac_live_link[j + 1]
            }
            g_mac_live_count -= 1
            return true
        }
    }
    return false
}

fn mac_window_registered(u64 id):bool {
    if id == 0 { return false }
    for var i = 0; i < g_mac_live_count; i += 1 {
        if g_mac_live_windows[i] == id { return true }
    }
    return false
}

fn mac_nswindow(platform_native_handle_t h):ak.ns_window_t {
    if h.kind != PLATFORM_HANDLE_APPKIT_WINDOW || !mac_window_registered(h.id) { return null }
    return h.id as ak.ns_window_t
}

fn mac_main_screen_height():f64 { return ak.ns_screen_t.main_screen().frame().size.height }

fn mac_shared_app():ak.ns_application_t {
    if g_mac_app == null { g_mac_app = ak.ns_application_t.shared_application() }
    return g_mac_app
}

fn mac_window_for_number(int number):ak.ns_window_t {
    if number == 0 { return null }
    for var i = 0; i < g_mac_live_count; i += 1 {
        var w = g_mac_live_windows[i] as ak.ns_window_t
        if w.window_number() == number { return w }
    }
    return null
}

fn mac_push_event(int kind, i32 a, i32 b, u64 wparam, i64 lparam):void {
    if g_mac_q_count >= 128 { return }
    var idx = g_mac_q_tail
    g_mac_q_kind[idx] = kind as u32
    g_mac_q_a[idx] = a
    g_mac_q_b[idx] = b
    g_mac_q_wparam[idx] = wparam
    g_mac_q_lparam[idx] = lparam
    g_mac_q_window[idx] = g_mac_event_window
    g_mac_q_tail = (idx + 1) % 128
    g_mac_q_count += 1
    if g_mac_waiting {
        g_mac_waiting = false
        mac_end_wait()
    }
}

// What AppKit tells while the loop waits (text an input method gives by itself, a notification) is no event that ends the wait. As winit
// does to wake its loop, an event that means nothing (NSEventTypeApplicationDefined) is posted.
fn mac_end_wait():void {
    var ev = ak.ns_event_t.other_event_with_type_location_modifier_flags_timestamp_window_number_context_subtype_data1_data2(ak.NS_EVENT_TYPE_APPLICATION_DEFINED, objc.point(0.0, 0.0), 0, 0.0, 0, null, 0, 0, 0)
    mac_shared_app().post_event_at_start(ev, false)
}

// winit's keyboard.rs: the NamedKey of a macOS virtual key code, as view.rs named_key maps it to
// a KEY_*, or -1 for a key that types a character. Help (114) is Insert, keypad Enter (76) Enter.
fn mac_named_key(i64 code):int {
    if code == 51 { return KEY_BACKSPACE }
    if code == 117 { return KEY_DELETE }
    if code == 114 { return KEY_INSERT }
    if code == 123 { return KEY_LEFT }
    if code == 124 { return KEY_RIGHT }
    if code == 125 { return KEY_DOWN }
    if code == 126 { return KEY_UP }
    if code == 115 { return KEY_HOME }
    if code == 119 { return KEY_END }
    if code == 36 || code == 76 { return KEY_ENTER }
    if code == 48 { return KEY_TAB }
    if code == 49 { return KEY_SPACE }
    if code == 53 { return KEY_ESCAPE }
    if code == 116 { return KEY_PAGE_UP }
    if code == 121 { return KEY_PAGE_DOWN }
    if code == 122 { return KEY_F1 }
    if code == 120 { return KEY_F2 }
    if code == 99 { return KEY_F3 }
    if code == 118 { return KEY_F4 }
    if code == 96 { return KEY_F5 }
    if code == 97 { return KEY_F6 }
    if code == 98 { return KEY_F7 }
    if code == 100 { return KEY_F8 }
    if code == 101 { return KEY_F9 }
    if code == 109 { return KEY_F10 }
    if code == 103 { return KEY_F11 }
    if code == 111 { return KEY_F12 }
    return -1
}

// platform.rs shortcut_char: with Control or Command, a key whose character is not ASCII (a
// Cyrillic or Greek layout) names the Latin letter or digit at its place on a US layout.
fn mac_us_key_char(i64 code):int {
    // kVK_ANSI_*: a s d f h g z x c v _ b q w e r y t 1 2 3 4 6 5 = 9 7 - 8 0 ] o u [ i p _ l j ' k ; \ , / n m
    [i32; 47] us = [97, 115, 100, 102, 104, 103, 122, 120, 99, 118, 0, 98, 113, 119, 101, 114, 121, 116, 49, 50, 51, 52, 54, 53, 0, 57, 55, 0, 56, 48, 0, 111, 117, 0, 105, 112, 0, 108, 106, 0, 107, 0, 0, 0, 0, 110, 109]
    if code < 0 || code >= 47 { return 0 }
    return us[code as int] as int
}

// The modifiers of an event, as winit's ModifiersState and platform::mods read them.
fn mac_mods(ak.ns_event_modifier_flags_t flags):u64 {
    u64 m = PLATFORM_MOD_APPLE as u64
    if (flags & ak.NS_EVENT_MODIFIER_FLAG_COMMAND) != 0 { m = m | (PLATFORM_MOD_CMD as u64) }
    if (flags & ak.NS_EVENT_MODIFIER_FLAG_CONTROL) != 0 { m = m | (PLATFORM_MOD_CTRL as u64) }
    if (flags & ak.NS_EVENT_MODIFIER_FLAG_OPTION) != 0 { m = m | (PLATFORM_MOD_ALT as u64) }
    if (flags & ak.NS_EVENT_MODIFIER_FLAG_SHIFT) != 0 { m = m | (PLATFORM_MOD_SHIFT as u64) }
    return m
}

// The first UTF-16 code unit of an NSString, 0 when it is empty (a dead key).
fn mac_first_unit(ns.ns_string_t s):int {
    if s.length() == 0 { return 0 }
    return s.character_at_index(0) as int
}

// view.rs key for a keyDown: a named key is a shortcut with the modifiers held; a character key
// is one too, as its character without modifiers (platform::shortcut_key, lowercased), and types
// its text unless Control or Command is held, the shortcut edits or pastes, or the text holds a
// control character. AppKit's function-key characters (U+F700-U+F8FF) are no text.
fn mac_key_down(ak.ns_event_t ev):void {
    // winit's keyDown: with the IME allowed the event goes to the input method first
    // (interpretKeyEvents); what it composes or commits is the IME's, not the key's.
    var inserted = ''
    var has_inserted = false
    if g_mac_ime_allowed {
        var r = mac_ime_handle(ev)
        if r.taken { return }
        inserted = r.inserted
        has_inserted = r.has_inserted
    }
    var mods = mac_mods(ev.modifier_flags())
    var kc = ev.key_code() as i64
    var named = mac_named_key(kc)
    if named >= 0 {
        mac_push_event(PLATFORM_NATIVE_EVENT_SHORTCUT, named as i32, 1, mods, 0 as i64)
        return
    }
    var command = (mods & ((PLATFORM_MOD_CMD | PLATFORM_MOD_CTRL) as u64)) != 0
    var bare = mac_first_unit(ev.characters_ignoring_modifiers())
    var key = bare
    if key >= 65 && key <= 90 { key += 32 }
    if key >= 0xF700 && key <= 0xF8FF { key = 0 }
    if key > 127 && command {
        var us = mac_us_key_char(kc)
        if us != 0 { key = us }
    }
    if key > 0 {
        mac_push_event(PLATFORM_NATIVE_EVENT_SHORTCUT, key as i32, 0, mods, 0 as i64)
        var m = mods_t{cmd: (mods & (PLATFORM_MOD_CMD as u64)) != 0, ctrl: (mods & (PLATFORM_MOD_CTRL as u64)) != 0, alt: (mods & (PLATFORM_MOD_ALT as u64)) != 0, shift: (mods & (PLATFORM_MOD_SHIFT as u64)) != 0}
        var shortcut = shortcut_t{mods: m, key: keycode_char(key)}
        if shortcut.pastes(true) || shortcut.editing(true) >= 0 { return }
    }
    if command { return }
    // inserted.rs with_inserted_text: the text the input method inserted on the key press (such as
    // Chinese punctuation or full-width letters) replaces the event's, unless it holds a control
    // character.
    if has_inserted && inserted.len() > 0 && !mac_has_control(inserted) {
        mac_push_text_units(ns.text(inserted))
        return
    }
    var chars = ev.characters()
    var len = chars.length()
    for uint i = 0; i < len; i += 1 {
        var cu = chars.character_at_index(i) as i32
        if cu < 32 || cu == 127 || (cu >= 0x80 && cu < 0xA0) || (cu >= 0xF700 && cu <= 0xF8FF) { return }
    }
    mac_push_text_units(chars)
}

// ---- The input method (winit appkit view.rs NSTextInputClient, platform/apple/inserted.rs) ----

// Whether the window takes text (Window::set_ime_allowed), and where the text being composed is,
// in logical pixels from the top left of the content (Window::set_ime_cursor_area).
bool g_mac_ime_allowed = false
bool g_mac_ime_has_area = false
f64 g_mac_ime_x = 0.0
f64 g_mac_ime_y = 0.0
f64 g_mac_ime_w = 0.0
f64 g_mac_ime_h = 0.0
// The marked (composed) text and its selection in UTF-16 units, as setMarkedText: gave them.
bool g_mac_ime_marked = false
uint g_mac_ime_marked_units = 0
// What the input method did during the key event being handled.
bool g_mac_ime_in_key = false
bool g_mac_ime_composed = false
bool g_mac_ime_has_inserted = false
string g_mac_ime_inserted = ''
// The latest preedit for the event map (Ime::Preedit): text, and the selection as byte offsets.
string g_mac_ime_preedit = ''
bool g_mac_ime_preedit_cursor = false
int g_mac_ime_preedit_start = 0
int g_mac_ime_preedit_end = 0

fn mac_ime_set_preedit(string text):void {
    g_mac_ime_preedit.deinit()
    g_mac_ime_preedit = text
}

fn mac_has_control(string s):bool {
    for var i = 0; i < s.len(); i += 1 {
        var b = s[i] as int
        if b < 32 || b == 127 { return true }
        // U+0080-U+009F in UTF-8: C2 80 .. C2 9F
        if b == 0xC2 && i + 1 < s.len() && (s[i + 1] as int) < 0xA0 { return true }
    }
    return false
}

// Queues the UTF-16 code units of an NSString as CHAR events.
fn mac_push_text_units(ns.ns_string_t s):void {
    var len = s.length()
    for uint i = 0; i < len; i += 1 {
        mac_push_event(PLATFORM_NATIVE_EVENT_CHAR, s.character_at_index(i) as i32, 0, 0 as u64, 0 as i64)
    }
}

// The NSString of an NSString or NSAttributedString argument.
fn mac_ime_plain(anyptr text):ns.ns_string_t {
    if (text as ns.ns_object_t).is_kind_of_class(ns.ns_attributed_string_t.class()) { return (text as ns.ns_attributed_string_t).string_() }
    return text as ns.ns_string_t
}

// The UTF-8 byte offset of UTF-16 unit `units` of `s`.
fn mac_utf8_offset(ns.ns_string_t s, uint units):int {
    var len = s.length()
    var bytes = 0
    for uint i = 0; i < units && i < len; i += 1 {
        var cu = s.character_at_index(i) as int
        if cu < 0x80 {
            bytes += 1
        } else if cu < 0x800 {
            bytes += 2
        } else if cu >= 0xD800 && cu <= 0xDBFF {
            // A surrogate pair is one four-byte character.
            bytes += 4
            i += 1
        } else {
            bytes += 3
        }
    }
    return bytes
}

fn mac_ime_has_marked_text(anyptr view, objc.sel_t sel):bool { return g_mac_ime_marked }

fn mac_ime_marked_range(anyptr view, objc.sel_t sel):objc.range_t {
    if g_mac_ime_marked { return objc.range(0, g_mac_ime_marked_units) }
    return objc.range(ns.NS_NOT_FOUND, 0)
}

fn mac_ime_selected_range(anyptr view, objc.sel_t sel):objc.range_t { return objc.range(ns.NS_NOT_FOUND, 0) }

// The events of a view's callbacks are for its window.
fn mac_events_of_view(anyptr view):void { g_mac_event_window = (view as ak.ns_view_t).window() as u64 }

// setMarkedText:selectedRange:replacementRange: Ime::Preedit, the selection made byte offsets;
// empty text ends the composition (Ime::Preedit of nothing).
fn mac_ime_set_marked_text(anyptr view, objc.sel_t sel, anyptr text, objc.range_t selected, objc.range_t replacement):void {
    mac_events_of_view(view)
    var plain = mac_ime_plain(text)
    g_mac_ime_marked_units = plain.length()
    g_mac_ime_marked = g_mac_ime_marked_units > 0
    g_mac_ime_composed = true
    mac_ime_set_preedit(plain.to_string(&ac.heap))
    g_mac_ime_preedit_cursor = plain != null && selected.location != ns.NS_NOT_FOUND
    if g_mac_ime_preedit_cursor {
        g_mac_ime_preedit_start = mac_utf8_offset(plain, selected.location)
        g_mac_ime_preedit_end = mac_utf8_offset(plain, selected.location + selected.length)
    }
    mac_push_event(PLATFORM_NATIVE_EVENT_PREEDIT, 0, 0, 0 as u64, 0 as i64)
}

// unmarkText: the composition is accepted as it stands (Ime::Commit of the marked text).
fn mac_ime_unmark_text(anyptr view, objc.sel_t sel):void {
    mac_events_of_view(view)
    if !g_mac_ime_marked { return }
    g_mac_ime_marked = false
    g_mac_ime_marked_units = 0
    var text = ns.text(g_mac_ime_preedit)
    mac_ime_set_preedit('')
    g_mac_ime_preedit_cursor = false
    mac_push_event(PLATFORM_NATIVE_EVENT_PREEDIT, 0, 0, 0 as u64, 0 as i64)
    mac_push_text_units(text)
}

fn mac_ime_valid_attributes(anyptr view, objc.sel_t sel):ns.ns_array_t { return ns.ns_array_t.array() }

fn mac_ime_attributed_substring(anyptr view, objc.sel_t sel, objc.range_t range, ptr<objc.range_t> actual):ns.ns_attributed_string_t {
    return null
}

fn mac_ime_character_index(anyptr view, objc.sel_t sel, objc.point_t point):uint { return ns.NS_NOT_FOUND }

// firstRectForCharacterRange:actualRange: where the candidates go: the area set by
// set_ime_cursor_area, in screen points (bottom-left origin).
fn mac_ime_first_rect(anyptr view, objc.sel_t sel, objc.range_t range, ptr<objc.range_t> actual):objc.rect_t {
    var height = (view as ak.ns_view_t).bounds().size.height
    var r = objc.rect(0.0, height, 0.0, 0.0)
    if g_mac_ime_has_area { r = objc.rect(g_mac_ime_x, height - g_mac_ime_y - g_mac_ime_h, g_mac_ime_w, g_mac_ime_h) }
    return (view as ak.ns_view_t).window().convert_rect_to_screen(r)
}

// insertText:replacementRange: ending a composition, Ime::Commit; inserted without one during a
// key press, the key's text (inserted.rs).
fn mac_ime_insert_text(anyptr view, objc.sel_t sel, anyptr text, objc.range_t replacement):void {
    mac_events_of_view(view)
    var plain = mac_ime_plain(text)
    if g_mac_ime_marked || !g_mac_ime_in_key {
        g_mac_ime_marked = false
        g_mac_ime_marked_units = 0
        mac_ime_set_preedit('')
        g_mac_ime_preedit_cursor = false
        g_mac_ime_composed = true
        mac_push_event(PLATFORM_NATIVE_EVENT_PREEDIT, 0, 0, 0 as u64, 0 as i64)
        mac_push_text_units(plain)
        return
    }
    g_mac_ime_has_inserted = true
    g_mac_ime_inserted.deinit()
    g_mac_ime_inserted = plain.to_string(&ac.heap)
}

// doCommandBySelector: the key's own action follows from its event (moveLeft:, insertNewline:);
// NSResponder's would beep.
fn mac_ime_do_command(anyptr view, objc.sel_t sel, objc.sel_t command):void {}

fn mac_ime_add_methods(objc.new_class_t c):void {
    ak.ns_text_input_client_t.impl_has_marked_text(c, mac_ime_has_marked_text)
    ak.ns_text_input_client_t.impl_marked_range(c, mac_ime_marked_range)
    ak.ns_text_input_client_t.impl_selected_range(c, mac_ime_selected_range)
    ak.ns_text_input_client_t.impl_set_marked_text_selected_range_replacement_range(c, mac_ime_set_marked_text)
    ak.ns_text_input_client_t.impl_unmark_text(c, mac_ime_unmark_text)
    ak.ns_text_input_client_t.impl_valid_attributes_for_marked_text(c, mac_ime_valid_attributes)
    ak.ns_text_input_client_t.impl_attributed_substring_for_proposed_range_actual_range(c, mac_ime_attributed_substring)
    ak.ns_text_input_client_t.impl_insert_text_replacement_range(c, mac_ime_insert_text)
    ak.ns_text_input_client_t.impl_character_index_for_point(c, mac_ime_character_index)
    ak.ns_text_input_client_t.impl_first_rect_for_character_range_actual_range(c, mac_ime_first_rect)
    ak.ns_text_input_client_t.impl_do_command_by_selector(c, mac_ime_do_command)
    c.method('acceptsFirstResponder', mac_yes)
}

type mac_ime_result_t = struct {
    bool taken
    bool has_inserted
    string inserted
}

// winit's keyDown with the IME allowed: the key goes to the input context of the window's content
// view (interpretKeyEvents). It is the IME's when it composed or committed text, or text was being
// composed already; otherwise the key acts, with the text the IME inserted, if any.
fn mac_ime_handle(ak.ns_event_t ev):mac_ime_result_t {
    var out = mac_ime_result_t{inserted: ''}
    var context = mac_window_for_number(ev.window_number()).content_view().input_context()
    if context == null { return out }
    var was_marked = g_mac_ime_marked
    g_mac_ime_in_key = true
    g_mac_ime_composed = false
    g_mac_ime_has_inserted = false
    context.handle_event(ev)
    g_mac_ime_in_key = false
    out.taken = was_marked || g_mac_ime_composed
    out.has_inserted = g_mac_ime_has_inserted
    out.inserted = g_mac_ime_inserted
    return out
}

// Window::set_ime_allowed and set_ime_cursor_area: whether the window takes text and where it is
// composed, in logical pixels of the content; disallowed, a composition is dropped
// (discardMarkedText).
pub fn platform_native_set_ime(platform_native_handle_t h, bool allowed, bool has_area, render.rect_t area):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    if !allowed && g_mac_ime_allowed && g_mac_ime_marked {
        win.content_view().input_context().discard_marked_text()
        g_mac_ime_marked = false
        g_mac_ime_marked_units = 0
        mac_ime_set_preedit('')
    }
    // The content view takes the keys, so that its input context is the active one.
    if allowed && !g_mac_ime_allowed { win.make_first_responder(win.content_view() as ak.ns_responder_t) }
    g_mac_ime_allowed = allowed
    g_mac_ime_has_area = has_area
    if has_area {
        g_mac_ime_x = area.x as f64
        g_mac_ime_y = area.y as f64
        g_mac_ime_w = area.w as f64
        g_mac_ime_h = area.h as f64
    }
    return true
}

// The composition the IME shows (Ime::Preedit): its text, and the selection in it as byte offsets
// when it has one.
pub fn platform_native_preedit():(string, bool, int, int) {
    return (g_mac_ime_preedit, g_mac_ime_preedit_cursor, g_mac_ime_preedit_start, g_mac_ime_preedit_end)
}

// One NSEvent: mapped into the queue, then given to the application as its run loop would
// ([NSApp run] sends each), which activates the app and makes the window key on a click, keeps
// currentEvent for performWindowDragWithEvent: and handles the system's own events. Key events
// are not sent on: the view takes no keys, and the responder chain would beep for each.
fn mac_take_ns_event(ak.ns_application_t app, ak.ns_event_t ev):void {
    var t = ev.type_()
    mac_handle_ns_event(ev)
    if t != ak.NS_EVENT_TYPE_KEY_DOWN && t != ak.NS_EVENT_TYPE_KEY_UP && t != ak.NS_EVENT_TYPE_FLAGS_CHANGED { app.send_event(ev) }
}

fn mac_handle_ns_event(ak.ns_event_t ev):void {
    var t = ev.type_()
    var loc = ev.location_in_window()
    var lx = loc.x as i32
    var ly = loc.y as i32
    var flags = ev.modifier_flags()
    var win = mac_window_for_number(ev.window_number())
    g_mac_event_window = win as u64
    if win != null { ly = (win.content_view().bounds().size.height as i32) - ly }

    if t == ak.NS_EVENT_TYPE_LEFT_MOUSE_DOWN {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_DOWN, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == ak.NS_EVENT_TYPE_LEFT_MOUSE_UP {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_UP, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == ak.NS_EVENT_TYPE_RIGHT_MOUSE_DOWN {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_DOWN, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == ak.NS_EVENT_TYPE_RIGHT_MOUSE_UP {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_RIGHT_UP, lx, ly, 0 as u64, 0 as i64)
        return
    }
    var dragged = t == ak.NS_EVENT_TYPE_LEFT_MOUSE_DRAGGED || t == ak.NS_EVENT_TYPE_RIGHT_MOUSE_DRAGGED || t == ak.NS_EVENT_TYPE_OTHER_MOUSE_DRAGGED
    if dragged || t == ak.NS_EVENT_TYPE_MOUSE_MOVED || t == ak.NS_EVENT_TYPE_MOUSE_ENTERED {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_MOVE, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == ak.NS_EVENT_TYPE_MOUSE_EXITED {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_LEAVE, 0, 0, 0 as u64, 0 as i64)
        return
    }
    // view.rs: releases are not acted on (only Pressed reaches View::key).
    if t == ak.NS_EVENT_TYPE_KEY_DOWN {
        mac_key_down(ev)
        return
    }
    if t == ak.NS_EVENT_TYPE_FLAGS_CHANGED {
        mac_push_modifier((flags & ak.NS_EVENT_MODIFIER_FLAG_SHIFT) != 0, 16)
        mac_push_modifier((flags & ak.NS_EVENT_MODIFIER_FLAG_COMMAND) != 0, 17)
        return
    }
    if t == ak.NS_EVENT_TYPE_SCROLL_WHEEL {
        mac_scroll(ev)
        return
    }
    // winit's PinchGesture, its delta the event's magnification.
    if t == ak.NS_EVENT_TYPE_MAGNIFY {
        var delta = ev.magnification()
        var bits = *(&delta as anyptr as ptr<i64>)
        mac_push_event(PLATFORM_NATIVE_EVENT_PINCH, 0, 0, 0 as u64, bits)
        return
    }
    if t == ak.NS_EVENT_TYPE_OTHER_MOUSE_DOWN {
        var kind = PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_DOWN
        if ev.button_number() == 3 { kind = PLATFORM_NATIVE_EVENT_MOUSE_BACK }
        if ev.button_number() == 4 { kind = PLATFORM_NATIVE_EVENT_MOUSE_FORWARD }
        mac_push_event(kind, lx, ly, 0 as u64, 0 as i64)
        return
    }
    if t == ak.NS_EVENT_TYPE_OTHER_MOUSE_UP && ev.button_number() == 2 {
        mac_push_event(PLATFORM_NATIVE_EVENT_MOUSE_MIDDLE_UP, lx, ly, 0 as u64, 0 as i64)
    }
}

fn mac_push_modifier(bool down, i32 key):void {
    var kind = PLATFORM_NATIVE_EVENT_KEY_UP
    if down { kind = PLATFORM_NATIVE_EVENT_KEY_DOWN }
    mac_push_event(kind, key, 0, 0 as u64, 0 as i64)
}

fn mac_scroll(ak.ns_event_t ev):void {
    // WHEEL_X carries a as WM_MOUSEHWHEEL does: right is positive, against winit's x.
    var ay = (ev.delta_y() * 120.0) as i32
    var ax = (-ev.delta_x() * 120.0) as i32
    u64 wp = 0
    if (ev.modifier_flags() & ak.NS_EVENT_MODIFIER_FLAG_CONTROL) != 0 { wp = 8 }
    // A trackpad's pixels (MouseScrollDelta::PixelDelta) are no wheel notches.
    if ev.has_precise_scrolling_deltas() {
        ay = (ev.scrolling_delta_y() * 2.0) as i32
        ax = (-ev.scrolling_delta_x() * 2.0) as i32
        wp = wp | 16
    }
    // winit's TouchPhase of the event: its momentum phase, else its own.
    var phase = ev.momentum_phase()
    if phase == ak.NS_EVENT_PHASE_NONE { phase = ev.phase() }
    if (phase & (ak.NS_EVENT_PHASE_BEGAN | ak.NS_EVENT_PHASE_MAY_BEGIN)) != 0 {
        wp = wp | (PLATFORM_WHEEL_STARTED as u64)
    } else if (phase & ak.NS_EVENT_PHASE_ENDED) != 0 {
        wp = wp | (PLATFORM_WHEEL_ENDED as u64)
    } else if (phase & ak.NS_EVENT_PHASE_CANCELLED) != 0 {
        wp = wp | (PLATFORM_WHEEL_CANCELLED as u64)
    }
    // One MouseWheel event: the vertical part carries its phase, even with no movement.
    if ay != 0 || ax == 0 { mac_push_event(PLATFORM_NATIVE_EVENT_WHEEL, ay, 0, wp, 0 as i64) }
    if ax != 0 {
        if ay != 0 { wp = wp & (24 as u64) }
        mac_push_event(PLATFORM_NATIVE_EVENT_WHEEL_X, ax, 0, wp, 0 as i64)
    }
}

pub fn platform_native_available():bool { return true }
pub fn platform_native_backend_name():string { return 'appkit-dynamic' }

// The phase bits of a WHEEL event's wparam, above Win32's key-state bits: winit's TouchPhase Started, Ended and Cancelled.
pub const PLATFORM_WHEEL_STARTED = 0x100000000
pub const PLATFORM_WHEEL_ENDED = 0x200000000
pub const PLATFORM_WHEEL_CANCELLED = 0x400000000

f32 g_mac_wheel_line = 0.0

// platform/apple.rs wheel_line: the points a wheel line scrolls, as the system's scroll views do:
// what the system gives a line of a wheel event, 10 by default. Read once.
pub fn platform_wheel_line():f32 {
    if g_mac_wheel_line > 0.0 { return g_mac_wheel_line }
    g_mac_wheel_line = 10.0
    var source = cg.cg_event_source_create(cg.CG_EVENT_SOURCE_STATE_HID_SYSTEM_STATE)
    if source == null { return g_mac_wheel_line }
    var line = cg.cg_event_source_get_pixels_per_line(source)
    cf.cf_release(source as anyptr)
    if line > 0.0 { g_mac_wheel_line = line as f32 }
    return g_mac_wheel_line
}

// platform.rs wheel_step on macOS: the lines macOS counts, already sped up as the wheel turns
// faster, as tall as its own scroll views make them.
pub fn platform_native_wheel_step(f32 char, f32 line, f32 page_x, f32 page_y):(f32, f32) {
    return platform_wheel_step(PLATFORM_MACOS, char, line, page_x, page_y, false, 0.0, false, 0.0, true, platform_wheel_line())
}

// platform.rs wheel_notches: macOS counts a wheel in parts, which glide too.
pub fn platform_native_wheel_notches(f32 x, f32 y):bool {
    return platform_wheel_notches(PLATFORM_MACOS, x, y)
}

pub fn platform_native_window_create(i32 width, i32 height, bool visible):platform_native_window_t {
    return platform_native_window_create_styled(width, height, visible, true, true)
}

const MAC_STYLE_DECORATED = ak.NS_WINDOW_STYLE_MASK_TITLED | ak.NS_WINDOW_STYLE_MASK_CLOSABLE | ak.NS_WINDOW_STYLE_MASK_MINIATURIZABLE

// Made with its style, as winit's window is: a title bar with its buttons takes AppKit 15 ms or more,
// also when it is taken away right after.
pub fn platform_native_window_create_styled(i32 width, i32 height, bool visible, bool decorations, bool resizable):platform_native_window_t {
    mac_shared_app()
    ak.ns_window_style_mask_t style = ak.NS_WINDOW_STYLE_MASK_BORDERLESS
    if decorations { style = MAC_STYLE_DECORATED }
    if resizable { style = style | ak.NS_WINDOW_STYLE_MASK_RESIZABLE }
    var win = objc.msg0<ak.ns_window_t>(mac_window_class(), objc.sel('alloc'))
        .init_with_content_rect_style_mask_backing_defer(objc.rect(100.0, 100.0, width as f64, height as f64), style, ak.NS_BACKING_STORE_BUFFERED, false)
    if win == null { return platform_native_window_t{status: PLATFORM_NATIVE_UNAVAILABLE, handle: platform_native_handle_none()} }
    mac_track_mouse(win)
    // winit's window delegate: the close button asks, and resizes, moves and visibility are told.
    win.set_delegate(mac_window_delegate())
    // winit's view: the content view takes the keyboard and is the input method's client.
    mac_install_view_class(win)
    if visible {
        mac_activate_app()
        win.order_front(null)
        mac_finish_launching()
    }
    mac_register_window(win as u64)
    return platform_native_window_t{status: PLATFORM_NATIVE_OK, handle: platform_native_handle_t{kind: PLATFORM_HANDLE_APPKIT_WINDOW, id: win as u64}}
}

// winit's window and view: the window reports the pointer moving over it (CursorMoved without a
// button held: setAcceptsMouseMovedEvents), and a tracking area over the content view, kept to its
// visible rect, reports it entering and leaving (CursorEntered, CursorLeft).
fn mac_track_mouse(ak.ns_window_t win):void {
    win.set_accepts_mouse_moved_events(true)
    var view = win.content_view()
    ak.ns_tracking_area_options_t options = ak.NS_TRACKING_MOUSE_ENTERED_AND_EXITED | ak.NS_TRACKING_ACTIVE_ALWAYS | ak.NS_TRACKING_IN_VISIBLE_RECT
    var area = ak.ns_tracking_area_t.alloc().init_with_rect_options_owner_user_info(objc.rect_t{}, options, view as anyptr, null)
    view.add_tracking_area(area)
    objc.release(area as anyptr)
}

pub fn platform_native_window_destroy(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    mac_presenter_forget(h.id)
    win.close()
    mac_unregister_window(h.id)
    mac_forget_cursor(h.id)
    return true
}

pub fn platform_native_window_valid(platform_native_handle_t h):bool { return mac_nswindow(h) != null }

pub fn platform_native_window_show(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    mac_activate_app()
    win.order_front(null)
    mac_finish_launching()
    return true
}

pub fn platform_native_window_hide(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.order_out(null)
    return true
}

pub fn platform_native_window_set_title(platform_native_handle_t h, string title):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.set_title(ns.text(title))
    return true
}

pub fn platform_native_window_set_position(platform_native_handle_t h, i32 x, i32 y):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.set_frame_origin(objc.point(x as f64, mac_flipped(y as f64, win.frame().size.height)))
    return true
}

// Between a place measured from the top of the main screen and AppKit's, from its bottom: the y of a thing `height` tall.
fn mac_flipped(f64 y, f64 height):f64 {
    var screen = mac_main_screen_height()
    if screen <= 0.0 { return y }
    return screen - y - height
}

pub fn platform_native_window_resize(platform_native_handle_t h, i32 width, i32 height):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.set_content_size(objc.size(width as f64, height as f64))
    return true
}

pub fn platform_native_window_invalidate(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.content_view().set_needs_display(true)
    return true
}

pub fn platform_native_window_rect(platform_native_handle_t h):platform_native_window_info_t {
    var out = platform_native_window_outer_rect(h)
    var size = mac_nswindow(h).content_view().bounds().size
    out.width = size.width as i32
    out.height = size.height as i32
    return out
}

pub fn platform_native_window_post(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):bool {
    return false
}

pub fn platform_native_window_send(platform_native_handle_t h, u32 msg, u64 wparam, i64 lparam):i64 {
    return 0
}

pub fn platform_native_events_pending():int { return g_mac_q_count }

pub fn platform_native_poll_event():platform_native_event_t {
    var out = platform_native_event_t{}
    if g_mac_q_count == 0 { return out }
    var idx = g_mac_q_head
    out.kind = g_mac_q_kind[idx] as int
    out.a = g_mac_q_a[idx]
    out.b = g_mac_q_b[idx]
    out.wparam = g_mac_q_wparam[idx]
    out.lparam = g_mac_q_lparam[idx]
    out.window = g_mac_q_window[idx]
    g_mac_q_head = (idx + 1) % 128
    g_mac_q_count -= 1
    return out
}

// What the system lends between the two is given back.
pub fn platform_native_turn_begin():anyptr { return objc.pool_open() }
pub fn platform_native_turn_end(anyptr turn):void { objc.pool_close(turn) }

// Drain the application's NSEvent queue without blocking (untilDate is
// distantPast, default run-loop mode) and map each event into the normalized
// event queue. Returns how many NSEvents were dequeued.
pub fn platform_native_pump():int {
    // Events, and what is asked of them, are lent until the pool is closed.
    var pool = objc.pool_open()
    defer objc.pool_close(pool)
    var app = mac_shared_app()
    mac_file_dialog_pump()
    var past = ns.ns_date_t.distant_past()
    var count = 0
    for count < 256 {
        var ev = app.next_event_matching_mask_until_date_in_mode_dequeue(ak.NS_EVENT_MASK_ANY, past, ns.ns_default_run_loop_mode(), true)
        if ev == null { break }
        mac_take_ns_event(app, ev)
        count += 1
    }
    mac_check_window()
    return count
}

pub fn platform_native_surface_acquire(platform_native_handle_t h):platform_native_surface_t {
    return platform_native_surface_t{}
}

pub fn platform_native_surface_release(platform_native_handle_t h, platform_native_surface_t surface):bool {
    return false
}

// Port of cpui-render/src/present/apple.rs: the frame goes into an IOSurface shown by a CALayer
// sublayer of the content view. The renderer draws into the surface itself (0xAARRGGBB, BGRA bytes).

// kCVPixelFormatType_32BGRA, matching a little-endian 0xAARRGGBB.
const MAC_PIXEL_FORMAT_BGRA = 0x42475241
// The compositor may hold the displayed and the queued surface; the third is drawn.
const MAC_MAX_SURFACES = 3
const MAC_MAX_PRESENTERS = 16

#linkid usleep
fn mac_usleep(u32 micros):i32

// PURGEABLE_IDLE: idle time before surfaces off screen become purgeable, longer than a frame and
// shorter than the caret blink. In Rust the spare has two seconds (SPARE_IDLE), because one that was purged costs a
// frame drawn in full. Only a system short of memory purges, and then one such frame for each blink is little.
const MAC_PURGEABLE_IDLE = 0.1
// How long nothing is drawn before the picture is cut into parts: longer than the caret blinks and than one waits
// between two keys.
const MAC_REST_IDLE = 0.6

// Presenter per window: Presenter { layer, surfaces, next, width, height, shown, spare, serial }.
[u64; 16] g_mac_pr_win = []
[ca.ca_layer_t; 16] g_mac_pr_layer = []
[i32; 16] g_mac_pr_width = []
[i32; 16] g_mac_pr_height = []
[f64; 16] g_mac_pr_scale = []
[int; 16] g_mac_pr_count = []
[int; 16] g_mac_pr_next = []
[int; 16] g_mac_pr_shown = []
[int; 16] g_mac_pr_spare = []
[u64; 16] g_mac_pr_serial = []
// Presenter::idle_since (seconds of monotonic_now_ns; None when not has_idle) and reclaimed.
[bool; 16] g_mac_pr_has_idle = []
[f64; 16] g_mac_pr_idle = []
[u32; 16] g_mac_pr_reclaimed = []
// Presenter::unseen: out of sight since the last frame. The window server then keeps what it had until it shows the window again,
// though of all that only the displayed surface can come on the screen.
[bool; 16] g_mac_pr_unseen = []
// While the window rests: when that begins, 0 with nothing to wait for; then the layer that shows the parts of the picture
// that hold something (resting_picture.x), in the presenter's own, which shows nothing; and the sheet they are in.
[f64; 16] g_mac_pr_rest_at = []
[ca.ca_layer_t; 16] g_mac_pr_rest = []
[io.io_surface_t; 16] g_mac_pr_sheet = []
[bool; 16] g_mac_pr_sheet_purgeable = []
// Whether the picture has no holes, which the presenter's layer says while it shows it.
[bool; 16] g_mac_pr_opaque = []
int g_mac_pr_n = 0
// Surface k of presenter p at p * MAC_MAX_SURFACES + k: Surface { surface, stride, drawn }.
[io.io_surface_t; 48] g_mac_sf_ref = []
[int; 48] g_mac_sf_stride = []
[u64; 48] g_mac_sf_drawn = []
// Whether it holds what was drawn into it last.
[bool; 48] g_mac_sf_kept = []
[bool; 48] g_mac_sf_purgeable = []

// Surface::new: width, height, 4 bytes per element and BGRA, tagged sRGB or wide-gamut displays
// oversaturate it; null if the system cannot allocate it.
fn mac_surface_new(i32 width, i32 height):io.io_surface_t {
    var properties = ns.ns_mutable_dictionary_t.dictionary_with_capacity(5)
    mac_set_number(properties, io.io_surface_width(), width)
    mac_set_number(properties, io.io_surface_height(), height)
    mac_set_number(properties, io.io_surface_bytes_per_element(), 4)
    mac_set_number(properties, io.io_surface_pixel_format(), MAC_PIXEL_FORMAT_BGRA)
    var surface = io.io_surface_create(properties as cf.cf_dictionary_t)
    if surface != null { io.io_surface_set_value(surface, io.io_surface_color_space(), cg.cg_color_space_srgb() as anyptr) }
    return surface
}

fn mac_set_number(ns.ns_mutable_dictionary_t to, cf.cf_string_t key, i32 value):void {
    to.set_object_for_key(ns.ns_number_t.number_with_int(value) as anyptr, key as anyptr)
}

fn mac_presenter_find(u64 win):int {
    for var p = 0; p < g_mac_pr_n; p += 1 {
        if g_mac_pr_win[p] == win { return p }
    }
    return -1
}

fn mac_transaction_begin():void {
    ca.ca_transaction_t.begin()
    // Disable implicit animations.
    ca.ca_transaction_t.set_disable_actions(true)
}

// Presenter::new: a dedicated sublayer of the view's layer, anchored at the origin, flipped (macOS
// layers have a bottom-left origin), its contents at the top left, opaque unless the window is not.
fn mac_presenter_new(ak.ns_window_t win):int {
    if g_mac_pr_n >= MAC_MAX_PRESENTERS { return -1 }
    var view = win.content_view()
    view.set_wants_layer(true)
    var layer = ca.ca_layer_t.new()
    layer.set_anchor_point(objc.point(0.0, 0.0))
    layer.set_geometry_flipped(true)
    layer.set_contents_gravity(ca.ca_gravity_top_left())
    g_mac_pr_opaque[g_mac_pr_n] = win.is_opaque()
    layer.set_opaque(win.is_opaque())
    view.layer().add_sublayer(layer)
    var p = g_mac_pr_n
    g_mac_pr_n += 1
    g_mac_pr_win[p] = win as u64
    g_mac_pr_layer[p] = layer
    g_mac_pr_width[p] = 0
    g_mac_pr_height[p] = 0
    g_mac_pr_scale[p] = 0.0
    g_mac_pr_count[p] = 0
    g_mac_pr_next[p] = 0
    g_mac_pr_shown[p] = -1
    g_mac_pr_spare[p] = -1
    g_mac_pr_serial[p] = 0
    g_mac_pr_has_idle[p] = false
    g_mac_pr_idle[p] = 0.0
    g_mac_pr_reclaimed[p] = 0
    g_mac_pr_rest_at[p] = 0.0
    g_mac_pr_rest[p] = null
    g_mac_pr_sheet[p] = null
    return p
}

// Surface::set_purgeable: returns whether the content was lost when becoming non-purgeable.
fn mac_surface_set_purgeable(int at, bool purgeable):bool {
    if g_mac_sf_purgeable[at] == purgeable { return false }
    io.io_surface_purgeability_state_t state = io.IO_SURFACE_PURGEABLE_NON_VOLATILE
    if purgeable { state = io.IO_SURFACE_PURGEABLE_VOLATILE }
    io.io_surface_purgeability_state_t old = 0
    g_mac_sf_ref[at].set_purgeable_old_state(state, &old)
    g_mac_sf_purgeable[at] = purgeable
    var lost = !purgeable && old == io.IO_SURFACE_PURGEABLE_EMPTY
    if lost { g_mac_sf_kept[at] = false }
    return lost
}

fn mac_presenter_clear_surfaces(int p):void {
    for var k = 0; k < g_mac_pr_count[p]; k += 1 {
        objc.release(g_mac_sf_ref[p * MAC_MAX_SURFACES + k] as anyptr)
        g_mac_sf_ref[p * MAC_MAX_SURFACES + k] = null
    }
    g_mac_pr_count[p] = 0
    g_mac_pr_next[p] = 0
    g_mac_pr_shown[p] = -1
    g_mac_pr_spare[p] = -1
}

// Presenter::resize: matches the sublayer to the root; a new size discards the surfaces.
fn mac_presenter_resize(int p, i32 width, i32 height, f64 scale):void {
    var layer = g_mac_pr_layer[p]
    var w = width
    var h = height
    if w < 1 { w = 1 }
    if h < 1 { h = 1 }
    if w == g_mac_pr_width[p] && h == g_mac_pr_height[p] && scale == g_mac_pr_scale[p] { return }
    mac_transaction_begin()
    layer.set_frame(objc.rect_t{size: layer.superlayer().bounds().size})
    layer.set_contents_scale(scale)
    ca.ca_transaction_t.commit()
    g_mac_pr_scale[p] = scale
    if w != g_mac_pr_width[p] || h != g_mac_pr_height[p] {
        g_mac_pr_width[p] = w
        g_mac_pr_height[p] = h
        mac_presenter_clear_surfaces(p)
    }
}

// Presenter::is_free.
fn mac_presenter_is_free(int p, int k):bool {
    return (g_mac_pr_unseen[p] && (g_mac_pr_shown[p] != k || g_mac_pr_rest[p] != null)) || !g_mac_sf_ref[p * MAC_MAX_SURFACES + k].is_in_use()
}

fn mac_presenter_all_in_use(int p):bool {
    for var k = 0; k < g_mac_pr_count[p]; k += 1 {
        if mac_presenter_is_free(p, k) { return false }
    }
    return true
}

// wait_for_free: up to SURFACE_WAIT (4 ms) in steps of 100 µs.
fn mac_presenter_wait_for_free(int p):void {
    for var tries = 0; tries < 40 && mac_presenter_all_in_use(p); tries += 1 {
        mac_usleep(100 as u32)
    }
}

// Presenter::acquire: picks a surface, creating or waiting for one; -1 if none can be had. The
// previously displayed one is preferred.
fn mac_presenter_acquire(int p):int {
    if mac_presenter_all_in_use(p) {
        if g_mac_pr_count[p] < MAC_MAX_SURFACES {
            // If allocation fails, wait for an existing surface.
            var s = mac_surface_new(g_mac_pr_width[p], g_mac_pr_height[p])
            if s != null {
                var at = p * MAC_MAX_SURFACES + g_mac_pr_count[p]
                g_mac_sf_ref[at] = s
                g_mac_sf_stride[at] = s.bytes_per_row() / 4
                g_mac_sf_drawn[at] = 0
                g_mac_sf_kept[at] = false
                g_mac_sf_purgeable[at] = false
                g_mac_pr_count[p] += 1
            } else if g_mac_pr_count[p] == 0 {
                return -1
            } else {
                mac_presenter_wait_for_free(p)
            }
        } else {
            mac_presenter_wait_for_free(p)
        }
    }
    var count = g_mac_pr_count[p]
    var spare = g_mac_pr_spare[p]
    var index = -1
    if spare >= 0 && spare < count && mac_presenter_is_free(p, spare) {
        index = spare
    } else {
        for var k = 0; k < count; k += 1 {
            var at = (g_mac_pr_next[p] + k) % count
            if mac_presenter_is_free(p, at) {
                index = at
                break
            }
        }
    }
    if index < 0 { return -1 }
    g_mac_pr_next[p] = (index + 1) % count
    return index
}

// A surface whose base address is unusable is dropped; shown and spare follow the indices.
fn mac_presenter_remove(int p, int index):void {
    var base = p * MAC_MAX_SURFACES
    objc.release(g_mac_sf_ref[base + index] as anyptr)
    var k = index
    for k + 1 < g_mac_pr_count[p] {
        g_mac_sf_ref[base + k] = g_mac_sf_ref[base + k + 1]
        g_mac_sf_stride[base + k] = g_mac_sf_stride[base + k + 1]
        g_mac_sf_drawn[base + k] = g_mac_sf_drawn[base + k + 1]
        g_mac_sf_kept[base + k] = g_mac_sf_kept[base + k + 1]
        g_mac_sf_purgeable[base + k] = g_mac_sf_purgeable[base + k + 1]
        k += 1
    }
    g_mac_pr_count[p] -= 1
    var shown = g_mac_pr_shown[p]
    if shown == index { shown = -1 } else if shown > index { shown -= 1 }
    var spare = g_mac_pr_spare[p]
    if spare == index { spare = -1 } else if spare > index { spare -= 1 }
    g_mac_pr_shown[p] = shown
    g_mac_pr_spare[p] = spare
    g_mac_pr_next[p] = 0
}

// Presenter::frame up to `paint`: a free surface, locked until mac_presenter_show shows it; not ok when none can be had
// (all busy, or allocation or locking fails), to retry at the next refresh.
fn mac_presenter_open(int p):platform_native_canvas_t {
    var index = mac_presenter_acquire(p)
    if index < 0 { return platform_native_canvas_t{} }
    var at = p * MAC_MAX_SURFACES + index
    var lost = mac_surface_set_purgeable(at, false)
    if lost { g_mac_pr_reclaimed[p] += 1 }
    var surface = g_mac_sf_ref[at]
    // From <mach/kern_return.h>: KERN_SUCCESS is 0.
    if surface.lock_with_options_seed(0, null) != 0 {
        mac_presenter_remove(p, index)
        return platform_native_canvas_t{}
    }
    return platform_native_canvas_t{ok: true, index: index, base: surface.base_address(), stride: g_mac_sf_stride[at], kept: g_mac_sf_kept[at]}
}

// The rest of Presenter::frame: shows the surface that mac_presenter_open gave.
fn mac_presenter_show(int p, int index):void {
    var at = p * MAC_MAX_SURFACES + index
    var surface = g_mac_sf_ref[at]
    surface.unlock_with_options_seed(0, null)
    mac_transaction_begin()
    if g_mac_pr_rest[p] != null { mac_presenter_end_rest(p) }
    // Setting the same contents object does not refresh, so clear it first.
    g_mac_pr_layer[p].set_contents(null)
    g_mac_pr_layer[p].set_contents(surface as anyptr)
    ca.ca_transaction_t.commit()
    g_mac_pr_serial[p] += 1
    g_mac_sf_drawn[at] = g_mac_pr_serial[p]
    var shown = g_mac_pr_shown[p]
    if shown == index { shown = -1 }
    g_mac_pr_spare[p] = shown
    g_mac_pr_shown[p] = index
    g_mac_pr_unseen[p] = false
    g_mac_pr_has_idle[p] = true
    g_mac_pr_idle[p] = app_run_now()
    g_mac_pr_rest_at[p] = g_mac_pr_idle[p] + MAC_REST_IDLE
}

// Shows the parts of the picture that hold something instead of the picture, whose memory the system may have until the next
// frame. In that one the picture is still there, unless the system took it: then all of it is drawn.
fn mac_presenter_rest(int p):void {
    g_mac_pr_rest_at[p] = 0.0
    var shown = g_mac_pr_shown[p]
    if shown < 0 { return }
    var at = p * MAC_MAX_SURFACES + shown
    var surface = g_mac_sf_ref[at]
    if surface.lock_with_options_seed(io.IO_SURFACE_LOCK_READ_ONLY, null) != 0 { return }
    var parts = rest_parts(surface.base_address(), g_mac_sf_stride[at], g_mac_pr_width[p] as int, g_mac_pr_height[p] as int, g_mac_pr_opaque[p])
    io.io_surface_t sheet = null
    if parts.parts.len() > 0 { sheet = mac_surface_new(parts.width, parts.height) }
    if sheet != null {
        sheet.lock_with_options_seed(0, null)
        parts.fill(sheet.base_address(), sheet.bytes_per_row() / 4, surface.base_address(), g_mac_sf_stride[at])
        sheet.unlock_with_options_seed(0, null)
    }
    surface.unlock_with_options_seed(io.IO_SURFACE_LOCK_READ_ONLY, null)
    if sheet != null {
        mac_transaction_begin()
        var layer = g_mac_pr_layer[p]
        var all = ca.ca_layer_t.new()
        for var i = 0; i < parts.parts.len(); i += 1 { mac_rest_layer(all, parts, i, sheet, g_mac_pr_scale[p]) }
        layer.set_contents(null)
        layer.set_opaque(false)
        layer.add_sublayer(all)
        ca.ca_transaction_t.commit()
        g_mac_pr_rest[p] = all
        g_mac_pr_sheet[p] = sheet
        g_mac_pr_sheet_purgeable[p] = false
        mac_surface_set_purgeable(at, true)
        // The next frame changes the least in it.
        g_mac_pr_spare[p] = shown
    }
    parts.deinit()
}

// Part `i` of the sheet as a layer in `all`.
fn mac_rest_layer(ca.ca_layer_t all, rest_sheet_t parts, int i, io.io_surface_t sheet, f64 scale):void {
    var part = parts.parts[i]
    var w = parts.width as f64
    var h = parts.height as f64
    var layer = ca.ca_layer_t.new()
    layer.set_anchor_point(objc.point(0.0, 0.0))
    layer.set_frame(objc.rect(part.area.x0 as f64 / scale, part.area.y0 as f64 / scale, (part.area.x1 - part.area.x0) as f64 / scale, (part.area.y1 - part.area.y0) as f64 / scale))
    layer.set_contents_gravity(ca.ca_gravity_resize())
    layer.set_contents_rect(objc.rect(part.sheet_x as f64 / w, part.sheet_y as f64 / h, part.sheet_w as f64 / w, part.sheet_h as f64 / h))
    layer.set_magnification_filter(ca.ca_filter_nearest())
    layer.set_minification_filter(ca.ca_filter_nearest())
    layer.set_edge_antialiasing_mask(0)
    layer.set_opaque(parts.opaque)
    layer.set_contents(sheet as anyptr)
    all.add_sublayer(layer)
    objc.release(layer as anyptr)
}

fn mac_presenter_end_rest(int p):void {
    g_mac_pr_rest[p].remove_from_superlayer()
    objc.release(g_mac_pr_rest[p] as anyptr)
    objc.release(g_mac_pr_sheet[p] as anyptr)
    g_mac_pr_rest[p] = null
    g_mac_pr_sheet[p] = null
    g_mac_pr_layer[p].set_opaque(g_mac_pr_opaque[p])
}

// The same as mac_surface_set_purgeable for what a window at rest shows.
fn mac_sheet_set_purgeable(int p, bool purgeable):bool {
    if g_mac_pr_sheet_purgeable[p] == purgeable { return false }
    io.io_surface_purgeability_state_t state = io.IO_SURFACE_PURGEABLE_NON_VOLATILE
    if purgeable { state = io.IO_SURFACE_PURGEABLE_VOLATILE }
    io.io_surface_purgeability_state_t old = 0
    g_mac_pr_sheet[p].set_purgeable_old_state(state, &old)
    g_mac_pr_sheet_purgeable[p] = purgeable
    return !purgeable && old == io.IO_SURFACE_PURGEABLE_EMPTY
}

// Presenter::set_foreground: going to the background marks idle surfaces purgeable at once.
fn mac_presenter_set_foreground(int p, bool foreground):void {
    if !foreground {
        g_mac_pr_has_idle[p] = false
        mac_presenter_make_idle_purgeable(p)
    }
}

// Presenter::set_occluded: while invisible, the displayed surface is purgeable too; redraw once
// visible. Returns whether its content was lost. Unlike in Rust so are those the window server still
// holds: it can hold the one before the last for as long as the window stays hidden.
fn mac_presenter_set_occluded(int p, bool occluded):bool {
    if occluded {
        g_mac_pr_unseen[p] = true
        g_mac_pr_has_idle[p] = false
        g_mac_pr_rest_at[p] = 0.0
        for var k = 0; k < g_mac_pr_count[p]; k += 1 {
            mac_surface_set_purgeable(p * MAC_MAX_SURFACES + k, true)
        }
        if g_mac_pr_rest[p] != null { mac_sheet_set_purgeable(p, true) }
        return false
    }
    if g_mac_pr_rest[p] != null { return mac_sheet_set_purgeable(p, false) }
    var shown = g_mac_pr_shown[p]
    if shown < 0 || shown >= g_mac_pr_count[p] { return false }
    return mac_surface_set_purgeable(p * MAC_MAX_SURFACES + shown, false)
}

fn mac_presenter_pending(int p, int k):bool {
    return k != g_mac_pr_shown[p] && !g_mac_sf_purgeable[p * MAC_MAX_SURFACES + k]
}

// Presenter::purgeable_at: when to mark idle surfaces purgeable, and then when the rest begins; (false, _) after that.
fn mac_presenter_purgeable_at(int p):(bool, f64) {
    var pending = false
    for var k = 0; k < g_mac_pr_count[p]; k += 1 {
        if mac_presenter_pending(p, k) { pending = true }
    }
    if !pending { return (g_mac_pr_rest_at[p] > 0.0, g_mac_pr_rest_at[p]) }
    if !g_mac_pr_has_idle[p] { return (true, app_run_now()) }
    return (true, g_mac_pr_idle[p] + MAC_PURGEABLE_IDLE)
}

// Presenter::make_idle_purgeable: marks idle surfaces purgeable after PURGEABLE_IDLE, at once without
// an idle start. Busy ones are retried.
fn mac_presenter_make_idle_purgeable(int p):void {
    var now = app_run_now()
    if g_mac_pr_rest_at[p] > 0.0 && now >= g_mac_pr_rest_at[p] { mac_presenter_rest(p) }
    if g_mac_pr_has_idle[p] && now - g_mac_pr_idle[p] < MAC_PURGEABLE_IDLE { return }
    g_mac_pr_has_idle[p] = false
    for var k = 0; k < g_mac_pr_count[p]; k += 1 {
        if mac_presenter_pending(p, k) {
            var at = p * MAC_MAX_SURFACES + k
            if g_mac_sf_ref[at].is_in_use() {
                g_mac_pr_has_idle[p] = true
                g_mac_pr_idle[p] = now
            } else {
                mac_surface_set_purgeable(at, true)
            }
        }
    }
}

// Presenter::set_transparent: shows the alpha of the frames or covers what is behind the layer.
fn mac_presenter_set_opaque(u64 win, bool opaque):void {
    var p = mac_presenter_find(win)
    if p < 0 { return }
    g_mac_pr_opaque[p] = opaque
    if g_mac_pr_rest[p] == null { g_mac_pr_layer[p].set_opaque(opaque) }
}

// Dropping the Presenter with its window: the surfaces and the sublayer go.
fn mac_presenter_forget(u64 win):void {
    var p = mac_presenter_find(win)
    if p < 0 { return }
    mac_presenter_clear_surfaces(p)
    if g_mac_pr_rest[p] != null { mac_presenter_end_rest(p) }
    g_mac_pr_layer[p].remove_from_superlayer()
    objc.release(g_mac_pr_layer[p] as anyptr)
    var last = g_mac_pr_n - 1
    if p != last {
        g_mac_pr_win[p] = g_mac_pr_win[last]
        g_mac_pr_layer[p] = g_mac_pr_layer[last]
        g_mac_pr_width[p] = g_mac_pr_width[last]
        g_mac_pr_height[p] = g_mac_pr_height[last]
        g_mac_pr_scale[p] = g_mac_pr_scale[last]
        g_mac_pr_count[p] = g_mac_pr_count[last]
        g_mac_pr_next[p] = g_mac_pr_next[last]
        g_mac_pr_shown[p] = g_mac_pr_shown[last]
        g_mac_pr_spare[p] = g_mac_pr_spare[last]
        g_mac_pr_serial[p] = g_mac_pr_serial[last]
        g_mac_pr_has_idle[p] = g_mac_pr_has_idle[last]
        g_mac_pr_idle[p] = g_mac_pr_idle[last]
        g_mac_pr_reclaimed[p] = g_mac_pr_reclaimed[last]
        g_mac_pr_unseen[p] = g_mac_pr_unseen[last]
        g_mac_pr_rest_at[p] = g_mac_pr_rest_at[last]
        g_mac_pr_rest[p] = g_mac_pr_rest[last]
        g_mac_pr_sheet[p] = g_mac_pr_sheet[last]
        g_mac_pr_sheet_purgeable[p] = g_mac_pr_sheet_purgeable[last]
        g_mac_pr_opaque[p] = g_mac_pr_opaque[last]
        for var k = 0; k < MAC_MAX_SURFACES; k += 1 {
            g_mac_sf_ref[p * MAC_MAX_SURFACES + k] = g_mac_sf_ref[last * MAC_MAX_SURFACES + k]
            g_mac_sf_stride[p * MAC_MAX_SURFACES + k] = g_mac_sf_stride[last * MAC_MAX_SURFACES + k]
            g_mac_sf_drawn[p * MAC_MAX_SURFACES + k] = g_mac_sf_drawn[last * MAC_MAX_SURFACES + k]
            g_mac_sf_kept[p * MAC_MAX_SURFACES + k] = g_mac_sf_kept[last * MAC_MAX_SURFACES + k]
            g_mac_sf_purgeable[p * MAC_MAX_SURFACES + k] = g_mac_sf_purgeable[last * MAC_MAX_SURFACES + k]
        }
    }
    g_mac_pr_n -= 1
}

// The window's presenter for frames of that size; -1 without one.
fn mac_presenter_for(platform_native_handle_t h, i32 width, i32 height):int {
    var win = mac_nswindow(h)
    if win == null || width <= 0 || height <= 0 { return -1 }
    var p = mac_presenter_find(win as u64)
    if p < 0 { p = mac_presenter_new(win) }
    if p < 0 { return -1 }
    var scale = win.backing_scale_factor()
    if scale <= 0.0 { scale = 1.0 }
    mac_presenter_resize(p, width, height, scale)
    return p
}

// Whether a window's frames are drawn into its own surfaces, with the two that follow.
pub const PLATFORM_NATIVE_LENDS = true

// Where the next frame of the window is to be drawn; not ok when there is no such place now.
pub fn platform_native_present_begin(platform_native_handle_t h, i32 width, i32 height):platform_native_canvas_t {
    var p = mac_presenter_for(h, width, height)
    if p < 0 { return platform_native_canvas_t{} }
    return mac_presenter_open(p)
}

// Shows what was drawn there.
pub fn platform_native_present_end(platform_native_handle_t h, int index):bool {
    var p = mac_presenter_of(h)
    if p < 0 { return false }
    g_mac_sf_kept[p * MAC_MAX_SURFACES + index] = true
    mac_presenter_show(p, index)
    return true
}

// Presents pixels of the renderer's own (0xAARRGGBB words, BGRA bytes) through the window's presenter.
pub fn platform_native_surface_present_bgra(platform_native_handle_t h, anyptr bgra, i32 width, i32 height):bool {
    if bgra == null { return false }
    var p = mac_presenter_for(h, width, height)
    if p < 0 { return false }
    var to = mac_presenter_open(p)
    if !to.ok { return false }
    g_mac_sf_kept[p * MAC_MAX_SURFACES + to.index] = false
    for var y = 0; y < height as int; y += 1 {
        libc.memmove((to.base as int + y * to.stride * 4) as anyptr, (bgra as int + y * (width as int) * 4) as anyptr, ((width as int) * 4) as u64)
    }
    mac_presenter_show(p, to.index)
    return true
}

fn mac_presenter_of(platform_native_handle_t h):int {
    var win = mac_nswindow(h)
    if win == null { return -1 }
    return mac_presenter_find(win as u64)
}

// Renderer::purgeable_at: when to call platform_native_present_make_idle_purgeable; (false, _)
// once done or without a presenter. Seconds of monotonic_now_ns.
pub fn platform_native_present_purgeable_at(platform_native_handle_t h):(bool, f64) {
    var p = mac_presenter_of(h)
    if p < 0 { return (false, 0.0) }
    return mac_presenter_purgeable_at(p)
}

// Renderer::make_idle_purgeable's presenter part: all but the displayed surface purgeable once
// idle long enough.
pub fn platform_native_present_make_idle_purgeable(platform_native_handle_t h):void {
    var p = mac_presenter_of(h)
    if p >= 0 { mac_presenter_make_idle_purgeable(p) }
}

// Renderer::set_foreground: the window focused and not fully covered, or not.
pub fn platform_native_present_set_foreground(platform_native_handle_t h, bool foreground):void {
    var p = mac_presenter_of(h)
    if p >= 0 { mac_presenter_set_foreground(p, foreground) }
}

// Renderer::set_occluded's presenter part: returns whether the displayed content was lost, which
// makes the renderer draw all of the next frame.
pub fn platform_native_present_set_occluded(platform_native_handle_t h, bool occluded):bool {
    var p = mac_presenter_of(h)
    if p < 0 { return false }
    return mac_presenter_set_occluded(p, occluded)
}

// Renderer::take_reclaimed: surfaces whose content the system reclaimed while purgeable.
pub fn platform_native_present_take_reclaimed(platform_native_handle_t h):u32 {
    var p = mac_presenter_of(h)
    if p < 0 { return 0 as u32 }
    var n = g_mac_pr_reclaimed[p]
    g_mac_pr_reclaimed[p] = 0
    return n
}

// A pixel of the frame that is shown, 0xAARRGGBB; 0 outside of it.
pub fn platform_native_surface_read_pixel(platform_native_handle_t h, i32 x, i32 y):u32 {
    var p = mac_presenter_of(h)
    if p < 0 || g_mac_pr_shown[p] < 0 || x < 0 || y < 0 || x >= g_mac_pr_width[p] || y >= g_mac_pr_height[p] { return 0 as u32 }
    var at = p * MAC_MAX_SURFACES + g_mac_pr_shown[p]
    var surface = g_mac_sf_ref[at]
    if surface.lock_with_options_seed(0, null) != 0 { return 0 as u32 }
    var color = *((surface.base_address() as int + ((y as int) * g_mac_sf_stride[at] + (x as int)) * 4) as anyptr as ptr<u32>)
    surface.unlock_with_options_seed(0, null)
    return color
}

pub fn platform_native_surface_present_memory_bgra(platform_native_handle_t h, anyptr bgra, i32 width, i32 height):u32 {
    return 0xFFFFFFFF as u32
}

// Headless test hook (macOS): synthesize a mouse-moved NSEvent and post it to
// the application's event queue with atStart. No window is shown.
pub fn platform_native_test_post_mouse_move(i32 x, i32 y):bool {
    return mac_post_front(ak.ns_event_t.mouse_event_with_type_location_modifier_flags_timestamp_window_number_context_event_number_click_count_pressure(ak.NS_EVENT_TYPE_MOUSE_MOVED, objc.point(x as f64, y as f64), 0, 0.0, 0, null, 0, 0, 0.0))
}

fn mac_post_front(ak.ns_event_t ev):bool {
    if ev == null { return false }
    mac_shared_app().post_event_at_start(ev, true)
    return true
}

// Headless test hook (macOS): synthesize a keyDown NSEvent with the given
// keyCode/characters and post it at the front of the application queue.
pub fn platform_native_test_post_key(i32 keycode, i32 flags, string chars):bool {
    var text = ns.text(chars)
    return mac_post_front(ak.ns_event_t.key_event_with_type_location_modifier_flags_timestamp_window_number_context_characters_characters_ignoring_modifiers_is_a_repeat_key_code(ak.NS_EVENT_TYPE_KEY_DOWN, objc.point(0.0, 0.0), flags as ak.ns_event_modifier_flags_t, 0.0, 0, null, text, text, false, keycode as u16))
}

// Headless test hook (macOS): synthesize a keyDown/keyUp NSEvent through
// CoreGraphics CGEventCreateKeyboardEvent so the real keyCode is preserved.
pub fn platform_native_test_post_keycode(i32 keycode, i32 key_down):bool {
    var event = cg.cg_event_create_keyboard_event(null, keycode as u16, key_down != 0)
    var posted = mac_post_front(ak.ns_event_t.event_with_cg_event(event))
    cf.cf_release(event as anyptr)
    return posted
}

// Waits up to timeout_ms for one event and maps it. Returns 1 when an event was handled, 0 on timeout
// or with normalized events pending.
pub fn platform_native_wait_events(i32 timeout_ms):int {
    if g_mac_q_count > 0 { return 0 }
    var pool = objc.pool_open()
    defer objc.pool_close(pool)
    var app = mac_shared_app()
    var until = ns.ns_date_t.distant_past()
    if timeout_ms > 0 { until = ns.ns_date_t.date_with_time_interval_since_now((timeout_ms as f64) / 1000.0) }
    g_mac_waiting = true
    var ev = app.next_event_matching_mask_until_date_in_mode_dequeue(ak.NS_EVENT_MASK_ANY, until, ns.ns_default_run_loop_mode(), true)
    g_mac_waiting = false
    if ev != null { mac_take_ns_event(app, ev) }
    mac_check_window()
    if ev == null { return 0 }
    return 1
}

// NSPasteboard text via NSPasteboardTypeString, newlines normalized to \n.
pub fn platform_native_clipboard_text():(bool, string) {
    var text = ak.ns_pasteboard_t.general_pasteboard().string_for_type(ak.ns_pasteboard_type_string())
    if text == null { return (false, '') }
    var s = text.to_string(&ac.heap)
    var norm = platform_unix_newlines(s)
    if norm.ref() != s.ref() { s.deinit() }
    return (true, norm)
}

// NSPasteboard text via NSPasteboardTypeString (clearContents then
// setString:forType:).
pub fn platform_native_set_clipboard_text(string text):bool {
    var board = ak.ns_pasteboard_t.general_pasteboard()
    var s = ns.text(text)
    if s == null { return false }
    board.clear_contents()
    return board.set_string_for_type(s, ak.ns_pasteboard_type_string())
}

fn mac_nsdata_to_clipboard_image(ns.ns_data_t from):clipboard_image_result_t {
    var length = from.length() as int
    if length == 0 { return clipboard_image_result_t{image: clipboard_image_empty()} }
    var data = vec<u8>.alloc(&ac.heap, 0, length)
    libc.memmove(&data[0] as anyptr, from.bytes(), length as u64)
    return clipboard_image_from_png(data)
}

// The pasteboard's image data, PNG: as is, or the TIFF made PNG; null without one.
fn mac_clipboard_image_data():ns.ns_data_t {
    var board = ak.ns_pasteboard_t.general_pasteboard()
    var png = board.data_for_type(ak.ns_pasteboard_type_png())
    if png != null { return png }
    if board.types().contains_object(ak.ns_pasteboard_type_file_url() as anyptr) { return null }
    var tiff = board.data_for_type(ak.ns_pasteboard_type_tiff())
    if tiff == null { return null }
    return ak.ns_bitmap_image_rep_t.image_rep_with_data(tiff).representation_using_type_properties(ak.NS_BITMAP_IMAGE_FILE_TYPE_PNG, ns.ns_dictionary_t.dictionary())
}

// NSPasteboard image as CPUI apple/clipboard.rs: PNG data as is, else TIFF
// (unless the pasteboard carries a file URL) -> NSBitmapImageRep -> PNG.
pub fn platform_native_clipboard_image():clipboard_image_result_t {
    return mac_nsdata_to_clipboard_image(mac_clipboard_image_data())
}

// Writes PNG data and its TIFF representation (via NSBitmapImageRep) to the
// general pasteboard, like CPUI apple/clipboard.rs set_image.
pub fn platform_native_set_clipboard_image(clipboard_image_t image):bool {
    if image.png_data.len() == 0 { return false }
    var board = ak.ns_pasteboard_t.general_pasteboard()
    var png = ns.ns_data_t.data_with_bytes_length(&image.png_data[0] as anyptr, image.png_data.len() as uint)
    board.clear_contents()
    var ok = board.set_data_for_type(png, ak.ns_pasteboard_type_png())
    var tiff = ak.ns_bitmap_image_rep_t.image_rep_with_data(png).tiff_representation()
    if tiff != null && board.set_data_for_type(tiff, ak.ns_pasteboard_type_tiff()) { ok = true }
    return ok
}

// Sets or clears bits of the window's style.
fn mac_style(platform_native_handle_t h, ak.ns_window_style_mask_t bits, bool on):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    if on { win.set_style_mask(win.style_mask() | bits) } else { win.set_style_mask(win.style_mask() & ~bits) }
    return true
}

fn mac_has_style(platform_native_handle_t h, ak.ns_window_style_mask_t bits):bool { return (mac_nswindow(h).style_mask() & bits) != 0 }

pub fn platform_native_window_set_resizable(platform_native_handle_t h, bool resizable):bool { return mac_style(h, ak.NS_WINDOW_STYLE_MASK_RESIZABLE, resizable) }

pub fn platform_native_window_set_decorations(platform_native_handle_t h, bool decorations):bool { return mac_style(h, MAC_STYLE_DECORATED, decorations) }

pub fn platform_native_window_flags(platform_native_handle_t h):int {
    var flags = 0
    if mac_has_style(h, ak.NS_WINDOW_STYLE_MASK_RESIZABLE) { flags = flags | 1 }
    if mac_has_style(h, ak.NS_WINDOW_STYLE_MASK_TITLED) { flags = flags | 2 }
    return flags
}

pub fn platform_native_window_set_min_size(platform_native_handle_t h, i32 width, i32 height):bool {
    var win = mac_nswindow(h)
    if win == null || width < 0 || height < 0 { return false }
    win.set_content_min_size(objc.size(width as f64, height as f64))
    return true
}

pub fn platform_native_window_set_max_size(platform_native_handle_t h, i32 width, i32 height):bool {
    var win = mac_nswindow(h)
    if win == null || width < 0 || height < 0 { return false }
    f64 mw = width as f64
    f64 mh = height as f64
    if width <= 0 { mw = 1000000000.0 }
    if height <= 0 { mh = 1000000000.0 }
    win.set_content_max_size(objc.size(mw, mh))
    return true
}

pub fn platform_native_window_size_limits(platform_native_handle_t h):(i32, i32, i32, i32) {
    var win = mac_nswindow(h)
    if win == null { return (0, 0, 0, 0) }
    var mn = win.content_min_size()
    var mx = win.content_max_size()
    var mw = mx.width as i32
    var mh = mx.height as i32
    if mx.width > 1000000000.0 { mw = 0 }
    if mx.height > 1000000000.0 { mh = 0 }
    return (mn.width as i32, mn.height as i32, mw, mh)
}

pub fn platform_native_window_set_maximized(platform_native_handle_t h, bool maximized):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    if win.is_zoomed() != maximized { win.zoom(null) }
    return true
}

pub fn platform_native_window_is_maximized(platform_native_handle_t h):bool { return mac_nswindow(h).is_zoomed() }

pub fn platform_native_window_set_minimized(platform_native_handle_t h, bool minimized):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    if win.is_miniaturized() == minimized { return true }
    if minimized { win.miniaturize(null) } else { win.deminiaturize(null) }
    return true
}

pub fn platform_native_window_is_minimized(platform_native_handle_t h):bool { return mac_nswindow(h).is_miniaturized() }

pub fn platform_native_window_set_fullscreen(platform_native_handle_t h, bool fullscreen):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    if platform_native_window_is_fullscreen(h) != fullscreen { win.toggle_full_screen(null) }
    return true
}

pub fn platform_native_window_is_fullscreen(platform_native_handle_t h):bool { return mac_has_style(h, ak.NS_WINDOW_STYLE_MASK_FULL_SCREEN) }

pub fn platform_native_window_set_always_on_top(platform_native_handle_t h, bool top):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    if top { win.set_level(ak.NS_FLOATING_WINDOW_LEVEL) } else { win.set_level(ak.NS_NORMAL_WINDOW_LEVEL) }
    return true
}

pub fn platform_native_window_is_always_on_top(platform_native_handle_t h):bool { return mac_nswindow(h).level() != ak.NS_NORMAL_WINDOW_LEVEL }

pub fn platform_native_window_set_click_through(platform_native_handle_t h, bool through):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.set_ignores_mouse_events(through)
    return true
}

pub fn platform_native_window_is_click_through(platform_native_handle_t h):bool { return mac_nswindow(h).ignores_mouse_events() }

pub fn platform_native_window_set_title_visible(platform_native_handle_t h, bool visible):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    if visible { win.set_title_visibility(ak.NS_WINDOW_TITLE_VISIBLE) } else { win.set_title_visibility(ak.NS_WINDOW_TITLE_HIDDEN) }
    return true
}

pub fn platform_native_window_title_visible(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    return win != null && win.title_visibility() == ak.NS_WINDOW_TITLE_VISIBLE
}

pub fn platform_native_window_set_titlebar_transparent(platform_native_handle_t h, bool transparent):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.set_titlebar_appears_transparent(transparent)
    return true
}

pub fn platform_native_window_titlebar_transparent(platform_native_handle_t h):bool { return mac_nswindow(h).titlebar_appears_transparent() }

// ---------------------------------------------------------------------------
// What View::frame and Runner::create ask of the window beyond its size and state
// (app/view.rs, platform.rs, platform/apple.rs, platform/apple/dock.rs, title_bar.rs,
// file_dialog.rs and winit's appkit window): the cursor, attention, the Dock badge, the system's
// window drag, the title bar's double click, the screens, the appearance and file dialogs.
// ---------------------------------------------------------------------------

// ---- The cursor (winit appkit cursor.rs, view.rs resetCursorRects, window_delegate set_cursor) ----

// The cursor each window's view shows over its bounds, by window; the content view's
// resetCursorRects adds it, as winit's view does.
[u64; 32] g_mac_cursor_window = []
[ak.ns_cursor_t; 32] g_mac_cursor_object = []
[int; 32] g_mac_cursor_icon = []
int g_mac_cursor_count = 0
int g_mac_cursor_rects = 0
anyptr g_mac_view_class = null
ak.ns_cursor_t g_mac_move_cursor = null
ak.ns_cursor_t g_mac_cell_cursor = null

fn mac_cursor_slot(u64 window, bool create):int {
    for var i = 0; i < g_mac_cursor_count; i += 1 {
        if g_mac_cursor_window[i] == window { return i }
    }
    if !create || g_mac_cursor_count >= 32 { return -1 }
    var slot = g_mac_cursor_count
    g_mac_cursor_window[slot] = window
    g_mac_cursor_object[slot] = null
    g_mac_cursor_icon[slot] = CURSOR_DEFAULT
    g_mac_cursor_count += 1
    return slot
}

fn mac_forget_cursor(u64 window):void {
    for var i = 0; i < g_mac_cursor_count; i += 1 {
        if g_mac_cursor_window[i] == window {
            objc.release(g_mac_cursor_object[i] as anyptr)
            for var j = i; j < g_mac_cursor_count - 1; j += 1 {
                g_mac_cursor_window[j] = g_mac_cursor_window[j + 1]
                g_mac_cursor_object[j] = g_mac_cursor_object[j + 1]
                g_mac_cursor_icon[j] = g_mac_cursor_icon[j + 1]
            }
            g_mac_cursor_count -= 1
            return
        }
    }
}

// cursor.rs try_cursor_from_selector: an undocumented NSCursor class method, or the arrow.
fn mac_undocumented_cursor(string name):ak.ns_cursor_t {
    var cls = ak.ns_cursor_t.class() as ns.ns_object_t
    var sel = objc.sel(name)
    if cls.responds_to_selector(sel) { return cls.perform_selector(sel) as ak.ns_cursor_t }
    return ak.ns_cursor_t.arrow_cursor()
}

// cursor.rs load_webkit_cursor: a cursor from WebKit's, which fit the style of the native ones.
// The hot spot's y reads "hotx" too, as winit's does.
fn mac_webkit_cursor(string name):ak.ns_cursor_t {
    var path = ns.text('/System/Library/Frameworks/ApplicationServices.framework/Versions/A/Frameworks/HIServices.framework/Versions/A/Resources/cursors')
        .string_by_appending_path_component(ns.text(name))
    var image = ak.ns_image_t.alloc().init_by_referencing_file(path.string_by_appending_path_component(ns.text('cursor.pdf')))
    if image == null { return ak.ns_cursor_t.arrow_cursor() }
    var info = ns.ns_dictionary_t.dictionary_with_contents_of_file(path.string_by_appending_path_component(ns.text('info.plist')))
    var at = (info.object_for_key(ns.text('hotx') as anyptr) as ns.ns_number_t).double_value()
    defer objc.release(image as anyptr)
    return ak.ns_cursor_t.alloc().init_with_image_hot_spot(image, objc.point(at, at))
}

// cursor.rs cursor_from_icon.
fn mac_cursor_for(int icon):ak.ns_cursor_t {
    if icon == CURSOR_POINTER { return ak.ns_cursor_t.pointing_hand_cursor() }
    if icon == CURSOR_GRAB { return ak.ns_cursor_t.open_hand_cursor() }
    if icon == CURSOR_GRABBING { return ak.ns_cursor_t.closed_hand_cursor() }
    if icon == CURSOR_TEXT { return ak.ns_cursor_t.i_beam_cursor() }
    if icon == CURSOR_VERTICAL_TEXT { return ak.ns_cursor_t.i_beam_cursor_for_vertical_layout() }
    if icon == CURSOR_COPY { return ak.ns_cursor_t.drag_copy_cursor() }
    if icon == CURSOR_ALIAS { return ak.ns_cursor_t.drag_link_cursor() }
    if icon == CURSOR_NOT_ALLOWED { return ak.ns_cursor_t.operation_not_allowed_cursor() }
    if icon == CURSOR_CONTEXT_MENU { return ak.ns_cursor_t.contextual_menu_cursor() }
    if icon == CURSOR_CROSSHAIR { return ak.ns_cursor_t.crosshair_cursor() }
    if icon == CURSOR_RESIZE_HORIZONTAL || icon == CURSOR_RESIZE_COLUMN { return ak.ns_cursor_t.resize_left_right_cursor() }
    if icon == CURSOR_RESIZE_VERTICAL || icon == CURSOR_RESIZE_ROW { return ak.ns_cursor_t.resize_up_down_cursor() }
    if icon == CURSOR_HELP { return mac_undocumented_cursor('_helpCursor') }
    if icon == CURSOR_ZOOM_IN { return mac_undocumented_cursor('_zoomInCursor') }
    if icon == CURSOR_ZOOM_OUT { return mac_undocumented_cursor('_zoomOutCursor') }
    if icon == CURSOR_RESIZE_NESW { return mac_undocumented_cursor('_windowResizeNorthEastSouthWestCursor') }
    if icon == CURSOR_RESIZE_NWSE { return mac_undocumented_cursor('_windowResizeNorthWestSouthEastCursor') }
    // The wrong meaning for Wait, but what Safari and Chrome show.
    if icon == CURSOR_WAIT || icon == CURSOR_PROGRESS { return mac_undocumented_cursor('busyButClickableCursor') }
    // Loaded once: each load makes a new cursor, and the view keeps the one it shows.
    if icon == CURSOR_MOVE || icon == CURSOR_ALL_SCROLL {
        if g_mac_move_cursor == null { g_mac_move_cursor = mac_webkit_cursor('move') }
        return g_mac_move_cursor
    }
    if icon == CURSOR_CELL {
        if g_mac_cell_cursor == null { g_mac_cell_cursor = mac_webkit_cursor('cell') }
        return g_mac_cell_cursor
    }
    return ak.ns_cursor_t.arrow_cursor()
}

// winit view.rs resetCursorRects: the view's bounds show its window's cursor.
fn mac_reset_cursor_rects(anyptr self, objc.sel_t sel):void {
    var view = self as ak.ns_view_t
    var cursor = ak.ns_cursor_t.arrow_cursor()
    var slot = mac_cursor_slot(view.window() as u64, false)
    if slot >= 0 && g_mac_cursor_object[slot] != null { cursor = g_mac_cursor_object[slot] }
    view.add_cursor_rect_cursor(view.bounds(), cursor)
    g_mac_cursor_rects += 1
}

anyptr g_mac_window_class = null
bool g_mac_activated = false
bool g_mac_launched = false

fn mac_yes(anyptr self, objc.sel_t sel):bool { return true }

// winit's WinitWindow: an NSWindow that can become key and main even without a title bar, so that
// a window without decorations takes the keyboard. A subclass made once; windows are made of it
// (changing the class of a made window breaks the title bar's observers).
fn mac_window_class():anyptr {
    if g_mac_window_class == null {
        var c = objc.new_class('CPUIWindow', ak.ns_window_t.class())
        c.method('canBecomeKeyWindow', mac_yes)
        c.method('canBecomeMainWindow', mac_yes)
        g_mac_window_class = c.done()
    }
    return g_mac_window_class
}

// winit's application launch, once, when a window first shows: a regular app (in the Dock, with
// key windows), brought to the front, and finished launching.
fn mac_activate_app():void {
    if g_mac_activated { return }
    g_mac_activated = true
    var app = mac_shared_app()
    app.set_activation_policy(ak.NS_APPLICATION_ACTIVATION_POLICY_REGULAR)
    // dock.rs activate: `activate` replaces activateIgnoringOtherApps: from macOS 14.
    if (app as ns.ns_object_t).responds_to_selector(objc.sel('activate')) { app.activate() } else { app.activate_ignoring_other_apps(true) }
}

// Apart from mac_activate_app, for after the first window is on the screen: AppKit builds the menus here, which takes 10 ms. So
// does an app with a window in its main nib, whose window shows before NSApplicationMain finishes the launch.
fn mac_finish_launching():void {
    if g_mac_launched { return }
    g_mac_launched = true
    mac_shared_app().finish_launching()
}

#linkid pthread_create
fn mac_pthread_create(ptr<anyptr> thread, anyptr attributes, anyptr start, anyptr argument):i32

#linkid pthread_detach
fn mac_pthread_detach(anyptr thread):i32

anyptr g_mac_metal_devices = null

// What AppKit waits for when the application and its first window are made, begun on a thread of its own while the main thread
// loads AppKit: the connection to the window server and the graphics driver, 10 and 5 ms. Both are made once in a process, by
// whoever asks first.
fn mac_warm_up(anyptr none):anyptr {
    var pool = objc.pool_open()
    cg.cg_main_display_id()
    objc.cached_symbol(&g_mac_metal_devices, '/System/Library/Frameworks/Metal.framework/Metal', 'MTLCopyAllDevices')
    var devices = (&g_mac_metal_devices as anyptr) as fn():anyptr
    objc.release(devices())
    objc.pool_close(pool)
    return null
}

// For a program that is about to open a window: call it first of all.
pub fn platform_native_warm_up():void {
    anyptr thread = null
    if mac_pthread_create(&thread, null, libc.to_cfn(mac_warm_up as anyptr), null) == 0 { mac_pthread_detach(thread) }
}

// Gives the content view of `win` winit's resetCursorRects: a subclass of its class, made once,
// with that one method, set as the view's class.
fn mac_install_view_class(ak.ns_window_t win):void {
    var view = win.content_view() as anyptr
    if g_mac_view_class == null {
        var c = objc.new_class('CPUIContentView', objc.class_of(view))
        c.method('resetCursorRects', mac_reset_cursor_rects)
        mac_ime_add_methods(c)
        g_mac_view_class = c.done()
    }
    if objc.class_of(view) != g_mac_view_class { objc.set_class_of(view, g_mac_view_class) }
}

// Window::set_cursor (winit window_delegate.rs): the view's cursor, if it changed, and its cursor
// rects again.
pub fn platform_native_window_set_cursor(platform_native_handle_t h, int icon):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    var cursor = mac_cursor_for(icon)
    var slot = mac_cursor_slot(h.id, true)
    if slot < 0 { return false }
    if g_mac_cursor_object[slot] == cursor { return true }
    // AppKit makes some cursors anew each time and does not keep them.
    objc.retain(cursor as anyptr)
    objc.release(g_mac_cursor_object[slot] as anyptr)
    g_mac_cursor_object[slot] = cursor
    g_mac_cursor_icon[slot] = icon
    win.invalidate_cursor_rects_for_view(win.content_view())
    return true
}

// The cursor last set on the window (a CURSOR_*), CURSOR_DEFAULT before any.
pub fn platform_native_window_cursor(platform_native_handle_t h):int {
    var slot = mac_cursor_slot(h.id, false)
    if slot < 0 { return CURSOR_DEFAULT }
    return g_mac_cursor_icon[slot]
}

// Test hook: runs the content view's resetCursorRects, as AppKit does when the cursor rects were
// invalidated, and returns whether it added the window's cursor over the view.
pub fn platform_native_test_reset_cursor_rects(platform_native_handle_t h):bool {
    var before = g_mac_cursor_rects
    mac_nswindow(h).content_view().reset_cursor_rects()
    return g_mac_cursor_rects == before + 1
}

// Test hook: whether the NSCursor the window shows is the one cursor_from_icon gives `icon`.
pub fn platform_native_test_cursor_is(platform_native_handle_t h, int icon):bool {
    var slot = mac_cursor_slot(h.id, false)
    if slot < 0 { return false }
    return g_mac_cursor_object[slot] == mac_cursor_for(icon)
}

// ---- Attention and the badge (platform/apple/dock.rs) ----

// The pending attention request, to cancel it.
int g_mac_attention_request = 0
int g_mac_attention_calls = 0

// dock.rs request_attention: bounces the Dock icon, or stops; a new request replaces the pending
// one. `has` false stops.
pub fn platform_native_request_attention(platform_native_handle_t h, bool has, int attention):bool {
    var app = mac_shared_app()
    g_mac_attention_calls += 1
    if g_mac_attention_request != 0 { app.cancel_user_attention_request(g_mac_attention_request) }
    g_mac_attention_request = 0
    if !has { return true }
    ak.ns_request_user_attention_type_t kind = ak.NS_INFORMATIONAL_REQUEST
    if attention == ATTENTION_CRITICAL { kind = ak.NS_CRITICAL_REQUEST }
    // Zero while the application is active: nothing to cancel.
    g_mac_attention_request = app.request_user_attention(kind)
    return true
}

// Test hook: how many times the window asked the system for attention, or stopped asking.
pub fn platform_native_attention_calls():int {
    return g_mac_attention_calls
}

// dock.rs set_badge: shows `text` on the Dock icon, or with `has` false removes the badge. The
// colors are for systems where CPUI draws the badge (Windows).
pub fn platform_native_set_badge(bool has, string text, render.color_t fill, render.color_t ink):bool {
    ns.ns_string_t label = null
    if has { label = ns.text(text) }
    mac_shared_app().dock_tile().set_badge_label(label)
    return true
}

// The badge on the Dock icon, read back: (shown, text).
pub fn platform_native_badge():(bool, string) {
    var label = mac_shared_app().dock_tile().badge_label()
    return (label != null, label.to_string(&ac.heap))
}

// ---- Moving the window, its title bar and its menu ----

// Window::drag_window (winit window_delegate.rs): the system moves the window with the event
// being handled; ignored without one.
pub fn platform_native_window_drag(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    var event = mac_shared_app().current_event()
    if win == null || event == null { return false }
    win.perform_window_drag_with_event(event)
    return true
}

// apple/title_bar.rs double_click: what System Settings choose for a double click on a title bar.
pub fn platform_native_title_bar_double_click_action():int {
    var action = ns.ns_user_defaults_t.standard_user_defaults().string_for_key(ns.text('AppleActionOnDoubleClick'))
    var name = action.to_string(&ac.heap)
    defer name.deinit()
    return platform_double_click_of(name)
}

// platform::show_window_menu: winit shows the window menu only on Windows.
pub fn platform_native_window_show_menu(platform_native_handle_t h, i32 x, i32 y):bool {
    return false
}

// ---- Window attributes (View::attributes, winit appkit window creation) ----

// The window's title, read back.
pub fn platform_native_window_title(platform_native_handle_t h):string { return mac_nswindow(h).title().to_string(&ac.heap) }

// The window's frame, with its title bar and border: x and y of its top left corner on the
// screen, and its size, in logical pixels.
pub fn platform_native_window_outer_rect(platform_native_handle_t h):platform_native_window_info_t {
    var out = platform_native_window_info_t{}
    var win = mac_nswindow(h)
    if win == null { return out }
    var frame = win.frame()
    out.x = frame.origin.x as i32
    out.y = mac_flipped(frame.origin.y, frame.size.height) as i32
    out.width = frame.size.width as i32
    out.height = frame.size.height as i32
    out.visible = win.is_visible()
    return out
}

// NSWindow center, where winit places a window created without a position.
pub fn platform_native_window_center(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.center()
    return true
}

// winit set_transparent: not opaque, and drawn over a clear background so that what is behind
// shows where the content keeps alpha.
pub fn platform_native_window_set_transparent(platform_native_handle_t h, bool transparent):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.set_opaque(!transparent)
    mac_presenter_set_opaque(h.id, !transparent)
    if transparent { win.set_background_color(ak.ns_color_t.clear_color()) } else { win.set_background_color(ak.ns_color_t.window_background_color()) }
    return true
}

pub fn platform_native_window_is_opaque(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    return win == null || win.is_opaque()
}

// WindowAttributesExtMacOS::with_has_shadow.
pub fn platform_native_window_set_has_shadow(platform_native_handle_t h, bool shadow):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.set_has_shadow(shadow)
    return true
}

// NSWindow windowNumber: the window server's number for the window (a CGWindowID), 0 without one.
pub fn platform_native_window_number(platform_native_handle_t h):u64 { return mac_nswindow(h).window_number() as u64 }

pub fn platform_native_window_has_shadow(platform_native_handle_t h):bool { return mac_nswindow(h).has_shadow() }

// WindowAttributesExtMacOS::with_fullsize_content_view: the content under the title bar
// (NSWindowStyleMaskFullSizeContentView).
pub fn platform_native_window_set_fullsize_content(platform_native_handle_t h, bool fullsize):bool { return mac_style(h, ak.NS_WINDOW_STYLE_MASK_FULL_SIZE_CONTENT_VIEW, fullsize) }

pub fn platform_native_window_fullsize_content(platform_native_handle_t h):bool { return mac_has_style(h, ak.NS_WINDOW_STYLE_MASK_FULL_SIZE_CONTENT_VIEW) }

// Window::set_theme (winit theme_to_appearance): the window's appearance, Aqua or Dark Aqua, or
// none to follow the application's. APPEARANCE_SYSTEM is none (view.rs window_theme: macOS knows
// the system's).
pub fn platform_native_window_set_theme(platform_native_handle_t h, int appearance):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    ak.ns_appearance_t named = null
    if appearance == APPEARANCE_LIGHT { named = ak.ns_appearance_t.appearance_named(ak.ns_appearance_name_aqua()) }
    if appearance == APPEARANCE_DARK { named = ak.ns_appearance_t.appearance_named(ak.ns_appearance_name_dark_aqua()) }
    (win as ak.ns_appearance_customization_t).set_appearance(named)
    return true
}

// winit appearance_to_theme: whether an appearance is closer to Dark Aqua than to Aqua.
fn mac_appearance_dark(ak.ns_appearance_t appearance):bool {
    [anyptr; 2] names = [ak.ns_appearance_name_aqua() as anyptr, ak.ns_appearance_name_dark_aqua() as anyptr]
    var best = appearance.best_match_from_appearances_with_names(ns.ns_array_t.array_with_objects_count(&names[0], 2))
    return best.is_equal_to_string(ak.ns_appearance_name_dark_aqua())
}

// platform::system_dark on macOS: winit's Window::theme() is Dark: the window's appearance if it
// has one, else the application's effective appearance.
pub fn platform_native_system_dark(platform_native_handle_t h):bool {
    var own = (mac_nswindow(h) as ak.ns_appearance_customization_t).appearance()
    if own == null { own = mac_shared_app().effective_appearance() }
    return mac_appearance_dark(own)
}

// platform::text_scale: macOS has no text size setting.
pub fn platform_native_text_scale(platform_native_handle_t h):f32 {
    return 1.0
}

// Window::scale_factor: the backing store's pixels per point, 0 if there is no window.
pub fn platform_native_window_scale(platform_native_handle_t h):f32 { return mac_nswindow(h).backing_scale_factor() as f32 }

// What the runner was last told of the window: one that moves to a screen of another scale gets
// DPI_CHANGED (a = 96 dots per inch at 1), as viewDidChangeBackingProperties tells Rust's view,
// and one that becomes or stops being the key window FOCUS or BLUR (windowDidBecomeKey,
// windowDidResignKey).

fn mac_check_window():void {
    for var i = 0; i < g_mac_live_count; i += 1 {
        var id = g_mac_live_windows[i]
        g_mac_event_window = id
        var h = platform_native_handle_t{kind: PLATFORM_HANDLE_APPKIT_WINDOW, id: id}
        var key = 0
        if platform_native_window_has_focus(h) { key = 1 }
        if key != g_mac_live_key[i] {
            g_mac_live_key[i] = key
            if key == 1 {
                mac_push_event(PLATFORM_NATIVE_EVENT_FOCUS, 0, 0, 0, 0)
            } else {
                mac_push_event(PLATFORM_NATIVE_EVENT_BLUR, 0, 0, 0, 0)
            }
        }
        var scale = platform_native_window_scale(h)
        if scale > 0.0 as f32 && scale != g_mac_live_scale[i] {
            var first_scale = g_mac_live_scale[i] == 0.0 as f32
            g_mac_live_scale[i] = scale
            if !first_scale { mac_push_event(PLATFORM_NATIVE_EVENT_DPI_CHANGED, (scale * 96.0 as f32) as i32, 0, 0, 0) }
        }
    }
    g_mac_event_window = 0
}

// Window::has_focus: the key window.
pub fn platform_native_window_has_focus(platform_native_handle_t h):bool { return mac_nswindow(h).is_key_window() }

// platform::show_window on macOS: a window that takes the keyboard shows as winit's set_visible
// does (makeKeyAndOrderFront), one that does not comes to the front without becoming key.
pub fn platform_native_window_show_focused(platform_native_handle_t h, bool focused):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    mac_activate_app()
    if focused {
        win.make_key_and_order_front(null)
    } else {
        win.order_front(null)
    }
    // AppKit keeps the window back until its next look for events. One that has its frame goes to
    // the screen now, with it.
    if mac_presenter_find(win as u64) >= 0 { ca.ca_transaction_t.flush() }
    mac_finish_launching()
    return true
}

// WindowAttributesExtWindows::with_skip_taskbar: Windows only.
pub fn platform_native_window_set_skip_taskbar(platform_native_handle_t h, bool skip):bool {
    return false
}

// platform::set_app_id: Windows' AppUserModelID; macOS knows the app by its bundle.
pub fn platform_native_set_app_id(string id):bool {
    return false
}

// WindowAttributes::with_window_icon: the icon of Windows and X11 windows; a macOS window has
// none of its own (winit ignores it there), the Dock shows the app's.
pub fn platform_native_window_set_icon(platform_native_handle_t h, bitmap_t icon):bool {
    return false
}

// ---- Screens (winit appkit monitor.rs, platform/apple.rs work_area) ----

fn mac_screen_number(ak.ns_screen_t screen):u32 {
    return (screen.device_description().object_for_key(ns.text('NSScreenNumber') as anyptr) as ns.ns_number_t).unsigned_int_value()
}

// winit's MonitorHandle::ns_screen: the NSScreen of a display.
fn mac_screen_of(u32 display):ak.ns_screen_t {
    var screens = ak.ns_screen_t.screens()
    for uint i = 0; i < screens.count(); i += 1 {
        var screen = screens.object_at_index(i) as ak.ns_screen_t
        if mac_screen_number(screen) == display { return screen }
    }
    return null
}

// One display as winit's MonitorHandle gives it: CGDisplayBounds in points times the screen's
// backing scale, with the work area of apple.rs work_area.
fn mac_monitor(u32 display):platform_native_monitor_t {
    var b = cg.cg_display_bounds(display)
    var screen = mac_screen_of(display)
    var scale = screen.backing_scale_factor()
    if scale <= 0.0 { scale = 1.0 }
    var out = platform_native_monitor_t{scale: scale as f32}
    out.primary = display == cg.cg_main_display_id()
    out.physical = render.rect_new(libc.round(b.origin.x * scale) as f32, libc.round(b.origin.y * scale) as f32, libc.round(b.size.width * scale) as f32, libc.round(b.size.height * scale) as f32)
    if screen != null {
        out.has_work = true
        out.work = platform_apple_work_area(platform_work_area_args_t{
            frame: mac_rect(screen.frame()),
            visible: mac_rect(screen.visible_frame()),
            monitor: out.physical,
            scale: scale as f32,
        })
    }
    return out
}

fn mac_rect(objc.rect_t r):render.rect_t { return render.rect_new(r.origin.x as f32, r.origin.y as f32, r.size.width as f32, r.size.height as f32) }

// Window::available_monitors (winit monitor.rs): the active displays in CGGetActiveDisplayList's
// order, each with its scale and work area. None without a window.
pub fn platform_native_monitors(platform_native_handle_t h):vec<platform_native_monitor_t> {
    var out = vec<platform_native_monitor_t>.alloc(&ac.heap, platform_native_monitor_t{}, 0)
    if mac_nswindow(h) == null { return out }
    [u32; 32] displays = []
    u32 count = 0
    if cg.cg_get_active_display_list(32, &displays[0], &count) != 0 { return out }
    for var i = 0; i < (count as int); i += 1 {
        out.push(mac_monitor(displays[i]))
    }
    return out
}

// Window::current_monitor (winit window_delegate.rs): the display of the window's screen, by its
// bounds in physical pixels (screens::bounds). False off every screen.
pub fn platform_native_window_current_monitor(platform_native_handle_t h):(bool, render.rect_t) {
    var display = mac_screen_number(mac_nswindow(h).screen())
    if display == 0 { return (false, render.rect_t{}) }
    return (true, mac_monitor(display).physical)
}

// ---- File dialogs (platform/apple/file_dialog.rs) ----

// The dialog waiting for the run loop's timer, and the paths of the one that closed.
type mac_dialog_job_t = struct {
    bool pending
    // The window that showed the dialog, whose answer the event carries.
    u64 window
    u64 request
    file_dialog_t dialog
    bool has_answer
    bool answer_ok
    vec<string> answer
    bool has_result
    u64 result_request
    vec<string> result
}

mac_dialog_job_t g_mac_dialog = mac_dialog_job_t{}

fn mac_empty_paths():vec<string> {
    return vec<string>.alloc(&ac.heap, '', 0)
}

// The panel of present, set as `dialog` asks: an NSSavePanel or NSOpenPanel.
fn mac_file_dialog_panel(file_dialog_t dialog):ak.ns_save_panel_t {
    var panel = ak.ns_open_panel_t.open_panel() as ak.ns_save_panel_t
    if dialog.kind == FILE_DIALOG_SAVE_FILE {
        panel = ak.ns_save_panel_t.save_panel()
        panel.set_can_create_directories(true)
        if dialog.has_file_name { panel.set_name_field_string_value(ns.text(dialog.file_name)) }
    } else {
        var open = panel as ak.ns_open_panel_t
        open.set_can_choose_files(dialog.kind != FILE_DIALOG_OPEN_FOLDER)
        open.set_can_choose_directories(dialog.kind == FILE_DIALOG_OPEN_FOLDER)
        open.set_allows_multiple_selection(dialog.kind == FILE_DIALOG_OPEN_FILES)
    }
    if dialog.has_title { panel.set_message(ns.text(dialog.title)) }
    if dialog.has_directory { panel.set_directory_url(ns.ns_url_t.file_url_with_path_is_directory(ns.text(dialog.directory), true)) }
    if dialog.filters.len() > 0 {
        var types = ns.ns_mutable_array_t.array_with_capacity(4)
        for filter in dialog.filters {
            for extension in filter.extensions {
                var kind = ut.ut_type_t.type_with_filename_extension(ns.text(extension))
                if kind != null { types.add_object(kind as anyptr) }
            }
        }
        panel.set_allowed_content_types(types as ns.ns_array_t)
    }
    return panel
}

fn mac_url_path(anyptr url):string { return (url as ns.ns_url_t).path().to_string(&ac.heap) }

// The paths of a list of URLs.
fn mac_url_paths(ns.ns_array_t urls):vec<string> {
    var paths = mac_empty_paths()
    for uint i = 0; i < urls.count(); i += 1 {
        paths.push(mac_url_path(urls.object_at_index(i)))
    }
    return paths
}

// file_dialog.rs present: runs the dialog; (true, paths) once chosen, (false, _) if cancelled.
fn mac_file_dialog_present(file_dialog_t dialog):(bool, vec<string>) {
    var panel = mac_file_dialog_panel(dialog)
    if g_mac_dialog.has_answer {
        // Test hook: the user's answer, in place of running the panel.
        g_mac_dialog.has_answer = false
        return (g_mac_dialog.answer_ok && g_mac_dialog.answer.len() > 0, g_mac_dialog.answer)
    }
    var paths = mac_empty_paths()
    if panel.run_modal() != ak.NS_MODAL_RESPONSE_OK { return (false, paths) }
    if dialog.kind == FILE_DIALOG_SAVE_FILE {
        paths.push(mac_url_path(panel.url() as anyptr))
    } else {
        paths = mac_url_paths((panel as ak.ns_open_panel_t).urls())
    }
    return (paths.len() > 0, paths)
}

// The request's answer, for the runner to take (Event::FileDialog through the proxy).
fn mac_file_dialog_done(u64 request, bool shown, vec<string> paths):void {
    g_mac_dialog.has_result = true
    g_mac_dialog.result_request = request
    g_mac_dialog.result = paths
    i32 a = 0
    if shown { a = 1 }
    g_mac_event_window = g_mac_dialog.window
    mac_push_event(PLATFORM_NATIVE_EVENT_FILE_DIALOG, a, 0, request, 0 as i64)
}

// file_dialog.rs run: the timer fired; runs the dialog and hands over what was chosen, empty if
// cancelled.
fn mac_file_dialog_fire(cf.cf_run_loop_timer_t timer, anyptr info):void {
    if !g_mac_dialog.pending { return }
    g_mac_dialog.pending = false
    var outcome = mac_file_dialog_present(g_mac_dialog.dialog)
    var paths = outcome[1]
    if !outcome[0] { paths = mac_empty_paths() }
    mac_file_dialog_done(g_mac_dialog.request, true, paths)
}

// platform::show_file_dialog (file_dialog.rs show): opens `dialog` from a one-shot timer on the
// main run loop, outside event handling, and answers `request` with a FILE_DIALOG event. A timer
// that cannot be made answers at once that the dialog could not be shown.
pub fn platform_native_show_file_dialog(platform_native_handle_t h, u64 request, file_dialog_t dialog):bool {
    g_mac_dialog.window = h.id
    g_mac_dialog.request = request
    g_mac_dialog.dialog = dialog
    var timer = cf.cf_run_loop_timer_create(null, cf.cf_absolute_time_get_current(), 0.0, 0, 0, libc.to_cfn(mac_file_dialog_fire as anyptr), null)
    if timer == null {
        mac_file_dialog_done(request, false, mac_empty_paths())
        return false
    }
    g_mac_dialog.pending = true
    cf.cf_run_loop_add_timer(cf.cf_run_loop_get_main(), timer, cf.cf_run_loop_default_mode())
    cf.cf_release(timer as anyptr)
    return true
}

// A pump that does not wait leaves the main run loop's timers due: the dialog's timer fires here,
// as it would in the event loop's wait.
fn mac_file_dialog_pump():void {
    if g_mac_dialog.pending { cf.cf_run_loop_run_in_mode(cf.cf_run_loop_default_mode(), 0.0, true) }
}

// The paths of the dialog that answered `request`, taken.
pub fn platform_native_file_dialog_paths(u64 request):vec<string> {
    if !g_mac_dialog.has_result || g_mac_dialog.result_request != request { return mac_empty_paths() }
    g_mac_dialog.has_result = false
    return g_mac_dialog.result
}

// Test hook: the next dialog closes with `paths` chosen (`ok`), or cancelled, instead of running
// its panel.
pub fn platform_native_test_file_dialog_answer(bool ok, vec<string> paths):void {
    g_mac_dialog.has_answer = true
    g_mac_dialog.answer_ok = ok
    g_mac_dialog.answer = paths
}

// Test hook: what present sets the panel of `dialog` to, read back without running it.
pub fn platform_native_test_file_dialog_panel(file_dialog_t dialog):platform_native_panel_info_t {
    var out = platform_native_panel_info_t{ok: true}
    var panel = mac_file_dialog_panel(dialog)
    out.save = dialog.kind == FILE_DIALOG_SAVE_FILE
    if !out.save {
        var open = panel as ak.ns_open_panel_t
        out.can_choose_files = open.can_choose_files()
        out.can_choose_directories = open.can_choose_directories()
        out.multiple = open.allows_multiple_selection()
    }
    out.can_create_directories = panel.can_create_directories()
    out.message = panel.message().to_string(&ac.heap)
    out.name = panel.name_field_string_value().to_string(&ac.heap)
    out.directory = mac_url_path(panel.directory_url() as anyptr)
    out.content_types = panel.allowed_content_types().count() as int
    return out
}

// ---- Watching the screens (platform/apple/delegate.rs watch_screens) ----

anyptr g_mac_screen_observer = null

// applicationDidChangeScreenParameters: the screens changed.
fn mac_screens_changed(anyptr self, objc.sel_t sel, anyptr note):void {
    g_mac_event_window = 0
    mac_push_event(PLATFORM_NATIVE_EVENT_SCREENS, 0, 0, 0 as u64, 0 as i64)
}

// platform::watch_screens: a SCREENS event whenever screens are connected, removed or rearranged,
// or their work areas change. Rust adds the method to winit's application delegate; this backend
// has none, so an object of its own observes the same notification. Once.
pub fn platform_native_watch_screens():bool {
    if g_mac_screen_observer != null { return true }
    var c = objc.new_class('CPUIScreenObserver', ns.ns_object_t.class())
    c.action('screensChanged:', mac_screens_changed)
    g_mac_screen_observer = objc.msg0<anyptr>(c.done(), objc.sel('new'))
    ns.ns_notification_center_t.default_center().add_observer_selector_name_object(g_mac_screen_observer, objc.sel('screensChanged:'),
        ak.ns_application_did_change_screen_parameters_notification(), null)
    return true
}

// Test hook: posts the notification AppKit posts when the screens change.
pub fn platform_native_test_post_screens_changed():bool {
    ns.ns_notification_center_t.default_center().post_notification_name_object(ak.ns_application_did_change_screen_parameters_notification(), null)
    return g_mac_screen_observer != null
}

// ---- What other programs drag over a window (platform/apple/drop.rs) ----
//
// Files, text and links, through the drag destination of the window's view, which also reports
// where the pointer is. The view is registered for them, and its class given the destination
// methods where it has none.

// TARGETS: the drop target of each view that has one, by the view's address.
[u64; 32] g_mac_drop_views = []
bool g_mac_drop_ready = false
type mac_drop_table_t = struct {
    vec<platform_drop_state_t> states
}
var g_mac_drop_table = mac_drop_table_t{}
int g_mac_drop_count = 0

fn mac_drop_state(int slot):ptr<platform_drop_state_t> {
    return &g_mac_drop_table.states[slot]
}

fn mac_drop_slot(u64 view):int {
    for var i = 0; i < g_mac_drop_count; i += 1 {
        if g_mac_drop_views[i] == view { return i }
    }
    return -1
}

// register: makes `view` take what it is sent: files, text and links.
fn mac_drop_register(ak.ns_view_t view):bool {
    if !g_mac_drop_ready {
        g_mac_drop_table.states = vec<platform_drop_state_t>.alloc(&ac.heap, platform_drop_state_t{}, 0)
        g_mac_drop_ready = true
    }
    var slot = mac_drop_slot(view as u64)
    if slot < 0 {
        if g_mac_drop_count >= 32 { return false }
        slot = g_mac_drop_count
        g_mac_drop_views[slot] = view as u64
        g_mac_drop_count += 1
        if slot < g_mac_drop_table.states.len() {
            g_mac_drop_table.states[slot] = platform_drop_state_new()
        } else {
            g_mac_drop_table.states.push(platform_drop_state_new())
        }
    }
    var types = ns.ns_mutable_array_t.array_with_capacity(4)
    types.add_object(ak.ns_pasteboard_type_file_url() as anyptr)
    // The older name of files too, which some programs still write.
    types.add_object(ns.text('NSFilenamesPboardType') as anyptr)
    types.add_object(ak.ns_pasteboard_type_string() as anyptr)
    types.add_object(ak.ns_pasteboard_type_url() as anyptr)
    view.register_for_dragged_types(types as ns.ns_array_t)
    return true
}

// DropTarget::drop: forgets the view's target and unregisters it.
fn mac_drop_forget(ak.ns_view_t view):void {
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return }
    var last = g_mac_drop_count - 1
    g_mac_drop_views[slot] = g_mac_drop_views[last]
    g_mac_drop_table.states[slot] = g_mac_drop_table.states[last]
    g_mac_drop_views[last] = 0
    g_mac_drop_count = last
    view.unregister_dragged_types()
}

// add_methods: the drag destination methods on `cls`, the view's. class_addMethod adds only where
// the class has no such method itself, so a class gets them once and NSView is unchanged.
fn mac_drop_add_methods(anyptr cls):void {
    var c = objc.open_class(cls)
    ak.ns_dragging_destination_t.impl_dragging_entered(c, mac_drop_dragging)
    ak.ns_dragging_destination_t.impl_dragging_updated(c, mac_drop_dragging)
    ak.ns_dragging_destination_t.impl_dragging_exited(c, mac_drop_dragging_exited)
    ak.ns_dragging_destination_t.impl_perform_drag_operation(c, mac_drop_perform_drag)
}

// file_query: the classes a pasteboard is read as to get files: NSURL, of file URLs only. It reads
// what is written as file URLs and as the older list of paths alike.
fn mac_drop_file_query():(ns.ns_array_t, ns.ns_dictionary_t) {
    var yes = ns.ns_number_t.number_with_bool(true) as anyptr
    return (ns.ns_array_t.array_with_object(ns.ns_url_t.class()), ns.ns_dictionary_t.dictionary_with_object_for_key(yes, ak.ns_pasteboard_url_reading_file_urls_only_key() as anyptr))
}

fn mac_drop_has_type(ak.ns_pasteboard_t board, ns.ns_string_t name):bool {
    return board.available_type_from_array(ns.ns_array_t.array_with_object(name as anyptr)) != null
}

// kinds: what a drag carries that the window takes. A drag of files may carry their names as text
// too, which is not text to insert: files are not also text.
fn mac_drop_kinds(ak.ns_pasteboard_t board):platform_drop_kinds_t {
    var query = mac_drop_file_query()
    var files = board.can_read_object_for_classes_options(query[0], query[1])
    var text = mac_drop_has_type(board, ak.ns_pasteboard_type_string()) || mac_drop_has_type(board, ak.ns_pasteboard_type_url())
    return platform_drop_kinds_new(files, text && !files)
}

// files: the files of a drag, by their paths.
fn mac_drop_files(ak.ns_pasteboard_t board):vec<string> {
    var query = mac_drop_file_query()
    return mac_url_paths(board.read_objects_for_classes_options(query[0], query[1]))
}

// text: the text of a drag, or the address of a link, with \n for line breaks; (false, _) for none.
fn mac_drop_text(ak.ns_pasteboard_t board):(bool, string) {
    var text = board.string_for_type(ak.ns_pasteboard_type_string())
    if text == null { text = board.string_for_type(ak.ns_pasteboard_type_url()) }
    var s = text.to_string(&ac.heap)
    var norm = mac_drop_crlf(s)
    if norm.ref() != s.ref() { s.deinit() }
    return (norm.len() > 0, norm)
}

// str::replace("\r\n", "\n"): a lone \r stays.
fn mac_drop_crlf(string s):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer out.deinit()
    var changed = false
    for var i = 0; i < s.len(); i += 1 {
        if s[i] == 13 && i + 1 < s.len() && s[i + 1] == 10 {
            changed = true
        } else {
            out.push(s[i])
        }
    }
    if !changed || out.len() == 0 { return s }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

// place: where the drag is in `view`, in logical pixels from its top left.
fn mac_drop_place(ak.ns_view_t view, ak.ns_dragging_info_t info):(f32, f32) {
    var at = view.convert_point_from_view(info.dragging_location(), null)
    if !view.is_flipped() { at.y = view.bounds().size.height - at.y }
    return (at.x as f32, at.y as f32)
}

// operation: what the window answers a drag whose source allows `mask`: a copy, or what the
// source leaves to the destination. Moving or linking is left to the source's other destinations.
fn mac_drop_operation(ak.ns_dragging_info_t info):ak.ns_drag_operation_t {
    var mask = info.dragging_source_operation_mask()
    if (mask & ak.NS_DRAG_OPERATION_COPY) != 0 { return ak.NS_DRAG_OPERATION_COPY }
    return mask & ak.NS_DRAG_OPERATION_GENERIC
}

// dragging: the drag in `info` has entered the view or moved in it.
fn mac_drop_dragging(anyptr self, objc.sel_t sel, anyptr sender):ak.ns_drag_operation_t {
    var view = self as ak.ns_view_t
    var info = sender as ak.ns_dragging_info_t
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return ak.NS_DRAG_OPERATION_NONE }
    var kinds = mac_drop_kinds(info.dragging_pasteboard())
    var operation = mac_drop_operation(info)
    if platform_drop_kinds_any(kinds) && operation != ak.NS_DRAG_OPERATION_NONE {
        var at = mac_drop_place(view, info)
        mac_drop_state(slot).over(kinds, at[0], at[1])
    } else {
        operation = ak.NS_DRAG_OPERATION_NONE
        mac_drop_state(slot).left()
    }
    mac_drop_redraw(view)
    return operation
}

fn mac_drop_dragging_exited(anyptr self, objc.sel_t sel, anyptr sender):void {
    var slot = mac_drop_slot(self as u64)
    if slot < 0 { return }
    mac_drop_state(slot).left()
    mac_drop_redraw(self as ak.ns_view_t)
}

fn mac_drop_perform_drag(anyptr self, objc.sel_t sel, anyptr sender):bool {
    var view = self as ak.ns_view_t
    var info = sender as ak.ns_dragging_info_t
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return false }
    var board = info.dragging_pasteboard()
    var kinds = mac_drop_kinds(board)
    var files = mac_empty_paths()
    if kinds.files { files = mac_drop_files(board) }
    var text = (false, '')
    if kinds.text { text = mac_drop_text(board) }
    var taken = files.len() > 0 || text[0]
    if taken {
        var at = mac_drop_place(view, info)
        mac_drop_state(slot).dropped(files, text[0], text[1], at[0], at[1])
        files.deinit()
    } else {
        mac_drop_state(slot).left()
    }
    mac_drop_redraw(view)
    return taken
}

// Shared::redraw: asks the window for a frame (request_redraw).
fn mac_drop_redraw(ak.ns_view_t view):void {
    var win = view.window()
    if win == null { return }
    g_mac_event_window = win as u64
    mac_push_event(PLATFORM_NATIVE_EVENT_PAINT, 0, 0, 0 as u64, 0 as i64)
}

// DropTarget::attach: the window's view takes drops; false where the window has no view.
pub fn platform_native_attach_drops(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    var view = win.content_view()
    mac_drop_add_methods(objc.class_of(view as anyptr))
    return mac_drop_register(view)
}

// DropTarget::take: what was dragged over the window or dropped on it since the last call.
pub fn platform_native_take_drops(platform_native_handle_t h):(bool, platform_drops_t) {
    var win = mac_nswindow(h)
    if win == null { return (false, platform_drops_new()) }
    return platform_native_drop_take(win.content_view() as anyptr)
}

// DropTarget's Drop: the view takes no more drops.
pub fn platform_native_detach_drops(platform_native_handle_t h):void {
    var win = mac_nswindow(h)
    if win == null { return }
    mac_drop_forget(win.content_view())
}

// For tests, as drop/tests.rs reaches them: register, the destination methods called as the
// system calls them, and the view's state.
pub fn platform_native_drop_register(anyptr view):bool { return mac_drop_register(view as ak.ns_view_t) }
pub fn platform_native_drop_forget(anyptr view):void { mac_drop_forget(view as ak.ns_view_t) }
pub fn platform_native_drop_dragging(anyptr view, anyptr info):u64 { return mac_drop_dragging(view, null, info) as u64 }
pub fn platform_native_drop_perform(anyptr view, anyptr info):bool { return mac_drop_perform_drag(view, null, info) }
pub fn platform_native_drop_take(anyptr view):(bool, platform_drops_t) {
    var slot = mac_drop_slot(view as u64)
    if slot < 0 { return (false, platform_drops_new()) }
    return mac_drop_state(slot).take()
}

// ---- Window delegate (winit's window_delegate.rs) ----
//
// One delegate for every window: the close button asks (WindowEvent::CloseRequested) and the window
// stays open until the runner closes it; a resize, a move and a change of visibility are told to
// the window's runner (Resized, Moved, Occluded).

anyptr g_mac_window_delegate = null

fn mac_delegate_should_close(anyptr self, objc.sel_t sel, ak.ns_window_t win):bool {
    mac_push_for(win, PLATFORM_NATIVE_EVENT_CLOSE, 0, 0)
    return false
}

// Tells the runner of a window something of it.
fn mac_push_for(ak.ns_window_t win, int kind, i32 a, i32 b):void {
    g_mac_event_window = win as u64
    mac_push_event(kind, a, b, 0 as u64, 0 as i64)
    g_mac_event_window = 0
}

// The window a notification is of, null for one that is not ours.
fn mac_note_window(ns.ns_notification_t note):ak.ns_window_t {
    if !mac_window_registered(note.object() as u64) { return null }
    return note.object() as ak.ns_window_t
}

// windowDidResize: Resized, the content's new size in logical pixels.
fn mac_delegate_did_resize(anyptr self, objc.sel_t sel, ns.ns_notification_t note):void {
    var win = mac_note_window(note)
    if win == null { return }
    var size = win.content_view().bounds().size
    mac_push_for(win, PLATFORM_NATIVE_EVENT_RESIZE, size.width as i32, size.height as i32)
}

fn mac_delegate_did_move(anyptr self, objc.sel_t sel, ns.ns_notification_t note):void {
    var win = mac_note_window(note)
    if win != null { mac_push_for(win, PLATFORM_NATIVE_EVENT_MOVED, 0, 0) }
}

// windowDidChangeOcclusionState: Occluded, when no part of the window is visible.
fn mac_delegate_did_change_occlusion(anyptr self, objc.sel_t sel, ns.ns_notification_t note):void {
    var win = mac_note_window(note)
    if win == null { return }
    i32 occluded = 1
    if (win.occlusion_state() & ak.NS_WINDOW_OCCLUSION_STATE_VISIBLE) != 0 { occluded = 0 }
    mac_push_for(win, PLATFORM_NATIVE_EVENT_OCCLUDED, occluded, 0)
}

fn mac_window_delegate():anyptr {
    if g_mac_window_delegate == null {
        var c = objc.new_class('CPUIWindowDelegate', ns.ns_object_t.class())
        ak.ns_window_delegate_t.impl_window_should_close(c, mac_delegate_should_close)
        ak.ns_window_delegate_t.impl_window_did_resize(c, mac_delegate_did_resize)
        ak.ns_window_delegate_t.impl_window_did_move(c, mac_delegate_did_move)
        ak.ns_window_delegate_t.impl_window_did_change_occlusion_state(c, mac_delegate_did_change_occlusion)
        g_mac_window_delegate = objc.msg0<anyptr>(c.done(), objc.sel('new'))
    }
    return g_mac_window_delegate
}

// ---- The screen's clock (platform/apple/display_link.rs) ----
//
// A CADisplayLink for each window that animates, made by its view and so of the screen it is on. Paused unless the window animates.

anyptr g_mac_frame_target = null
// A platform_native_refresh_fn_t, null for none, and its state.
anyptr g_mac_refresh = null
anyptr g_mac_refresh_state = null

pub fn platform_native_on_refresh(platform_native_refresh_fn_t code, anyptr state):void {
    g_mac_refresh = code as anyptr
    g_mac_refresh_state = state
}

fn mac_frame(anyptr self, objc.sel_t sel, anyptr link):void {
    for var i = 0; i < g_mac_live_count; i += 1 {
        if g_mac_live_link[i] as anyptr == link {
            mac_refreshed(g_mac_live_windows[i])
            return
        }
    }
}

fn mac_refreshed(u64 win):void {
    if g_mac_refresh == null || !g_mac_waiting {
        mac_push_frame(win)
        return
    }
    // Not while it draws, which may run the run loop itself.
    g_mac_waiting = false
    var refreshed = g_mac_refresh as platform_native_refresh_fn_t
    var ends = refreshed(g_mac_refresh_state, win)
    mac_check_window()
    if ends || g_mac_q_count > 0 { mac_end_wait() } else { g_mac_waiting = true }
}

// One is enough until the loop comes to it, which a menu or a resize keeps from doing so.
fn mac_push_frame(u64 win):void {
    for var k = 0; k < g_mac_q_count; k += 1 {
        var at = (g_mac_q_head + k) % 128
        if g_mac_q_kind[at] == PLATFORM_NATIVE_EVENT_FRAME && g_mac_q_window[at] == win { return }
    }
    mac_push_for(win as ak.ns_window_t, PLATFORM_NATIVE_EVENT_FRAME, 0, 0)
}

// Null before macOS 14.
fn mac_display_link_new(ak.ns_window_t win):ca.ca_display_link_t {
    var view = win.content_view()
    if !(view as ns.ns_object_t).responds_to_selector(objc.sel('displayLinkWithTarget:selector:')) { return null }
    if g_mac_frame_target == null {
        var c = objc.new_class('CPUIFrameTarget', ns.ns_object_t.class())
        c.action('cpuiFrame:', mac_frame)
        g_mac_frame_target = objc.msg0<anyptr>(c.done(), objc.sel('new'))
    }
    var link = view.display_link_with_target_selector(g_mac_frame_target, objc.sel('cpuiFrame:'))
    if link == null { return null }
    objc.retain(link as anyptr)
    link.set_preferred_frame_rate_range(ca.ca_frame_rate_range_t{minimum: 60.0, maximum: 120.0, preferred: 120.0})
    link.set_paused(true)
    link.add_to_run_loop_for_mode(ns.ns_run_loop_t.main_run_loop(), ns.ns_run_loop_common_modes())
    return link
}

fn mac_display_link_forget(ca.ca_display_link_t link):void {
    if link == null { return }
    link.invalidate()
    objc.release(link as anyptr)
}

fn mac_live_index(platform_native_handle_t h):int {
    for var i = 0; i < g_mac_live_count; i += 1 {
        if g_mac_live_windows[i] == h.id { return i }
    }
    return -1
}

// Native::set_animating: FRAME events of the window with every refresh of its screen while `animating`.
pub fn platform_native_window_set_animating(platform_native_handle_t h, bool animating):void {
    var i = mac_live_index(h)
    if i < 0 { return }
    if g_mac_live_link[i] == null && animating {
        var pool = objc.pool_open()
        g_mac_live_link[i] = mac_display_link_new(h.id as ak.ns_window_t)
        objc.pool_close(pool)
    }
    if g_mac_live_link[i] != null { g_mac_live_link[i].set_paused(!animating) }
}

// Native::has_frame_clock: whether those events come; else the program goes by the refresh rate.
pub fn platform_native_window_has_frame_clock(platform_native_handle_t h):bool {
    var i = mac_live_index(h)
    return i >= 0 && g_mac_live_link[i] != null
}

// Refreshes a second of the window's screen, 0 when the screen does not say.
pub fn platform_native_window_refresh_rate(platform_native_handle_t h):f64 {
    var win = mac_nswindow(h)
    if win == null { return 0.0 }
    var mode = cg.cg_display_copy_display_mode(mac_screen_number(win.screen()))
    if mode == null { return 0.0 }
    var rate = cg.cg_display_mode_get_refresh_rate(mode)
    cg.cg_display_mode_release(mode)
    return rate
}

// ---- Child windows (platform/apple.rs add_child, remove_from_parent) ----

// add_child: `child` stays over `parent` (NSWindowAbove), shown as soon as it is added.
pub fn platform_native_window_add_child(platform_native_handle_t parent, platform_native_handle_t child):bool {
    var p = mac_nswindow(parent)
    var c = mac_nswindow(child)
    if p == null || c == null { return false }
    p.add_child_window_ordered(c, ak.NS_WINDOW_ABOVE)
    return true
}

// remove_from_parent: a child window leaves its parent, so that it stays hidden when the parent is
// ordered in.
pub fn platform_native_window_remove_from_parent(platform_native_handle_t h):void {
    var win = mac_nswindow(h)
    win.parent_window().remove_child_window(win)
}

// platform::parent_attributes: a window over another has no minimize button, as it minimizes with it.
pub fn platform_native_window_without_minimize(platform_native_handle_t h):void { mac_style(h, ak.NS_WINDOW_STYLE_MASK_MINIATURIZABLE, false) }

// platform::minimize: minimizes the window unless it minimizes only with its parent.
pub fn platform_native_window_minimize(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    if mac_has_style(h, ak.NS_WINDOW_STYLE_MASK_MINIATURIZABLE) { win.miniaturize(null) }
    return true
}

// ---- Application events (platform/apple/delegate.rs) ----
//
// The user quitting (from the Dock, or the system asking) is a request the runner answers by
// asking each window: terminate is cancelled and QUIT pushed, unless the session ends, which waits
// for no one. Opening the running application again pushes REOPEN.

bool g_mac_app_events = false

// The kAEQuitReason of the quit event being handled: logging out, restarting or shutting down.
fn mac_quit_reason():u32 {
    var event = ns.ns_apple_event_manager_t.shared_apple_event_manager().current_apple_event()
    // 'aevt' 'quit'
    if event.event_class() != 0x61657674 || event.event_id() != 0x71756974 { return 0 }
    // 'why?'
    var reason = event.attribute_descriptor_for_keyword(0x7768793f)
    if reason == null { reason = event.param_descriptor_for_keyword(0x7768793f) }
    var code = reason.type_code_value()
    if code == 0 { code = reason.enum_code_value() }
    return code
}

fn mac_session_ends(u32 reason):bool {
    // logo rlgo rrst rest rsdn shut quia
    [u32; 7] ends = [0x6c6f676f, 0x726c676f, 0x72727374, 0x72657374, 0x7273646e, 0x73687574, 0x71756961]
    for var i = 0; i < 7; i += 1 {
        if ends[i] == reason { return true }
    }
    return false
}

fn mac_app_should_terminate(anyptr self, objc.sel_t sel, ak.ns_application_t app):ak.ns_application_terminate_reply_t {
    if mac_session_ends(mac_quit_reason()) { return ak.NS_TERMINATE_NOW }
    g_mac_event_window = 0
    mac_push_event(PLATFORM_NATIVE_EVENT_QUIT, 0, 0, 0 as u64, 0 as i64)
    return ak.NS_TERMINATE_CANCEL
}

fn mac_app_should_reopen(anyptr self, objc.sel_t sel, ak.ns_application_t app, bool visible):bool {
    g_mac_event_window = 0
    mac_push_event(PLATFORM_NATIVE_EVENT_REOPEN, 0, 0, 0 as u64, 0 as i64)
    return true
}

// platform::handle_app_events: from now on QUIT and REOPEN are pushed. The application's delegate
// takes the methods; one is made if it has none.
pub fn platform_native_handle_app_events():void {
    if g_mac_app_events { return }
    g_mac_app_events = true
    var app = mac_shared_app()
    if app.delegate() != null {
        mac_app_add_methods(objc.open_class(objc.class_of(app.delegate())))
        return
    }
    var c = objc.new_class('CPUIAppDelegate', ns.ns_object_t.class())
    mac_app_add_methods(c)
    app.set_delegate(objc.msg0<anyptr>(c.done(), objc.sel('new')))
}

fn mac_app_add_methods(objc.new_class_t c):void {
    ak.ns_application_delegate_t.impl_application_should_terminate(c, mac_app_should_terminate)
    ak.ns_application_delegate_t.impl_application_should_handle_reopen_has_visible_windows(c, mac_app_should_reopen)
}

// Test hooks: what the application delegate does when the user quits or opens the app again.
pub fn platform_native_test_quit_requested():bool { return mac_app_should_terminate(null, null, null) == ak.NS_TERMINATE_CANCEL }
pub fn platform_native_test_reopen():void { mac_app_should_reopen(null, null, null, true) }
// Test hook: the close button of the window pressed (performClose: asks the delegate).
pub fn platform_native_test_close_button(platform_native_handle_t h):bool {
    var win = mac_nswindow(h)
    if win == null { return false }
    win.perform_close(null)
    return true
}
