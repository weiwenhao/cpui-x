#!target linux
mod core

import allocator as ac

// Whether the desktop is dark, and GNOME's text size, from the XDG desktop portal over D-Bus, as CPUI's platform/linux/portal.rs.
// All is asked at once when the program starts, and the answers are read when the first window needs them; without a bus or a
// portal the desktop is light and the text as it is. Changes come later over the same connection, which wl_wait_readable waits for.

// FIRST_READ: the longest the first window waits.
const DESKTOP_WAIT_MS = 100
// The serials of the two reads; those of the rules follow.
const DESKTOP_DARK_SERIAL = 2
const DESKTOP_TEXT_SERIAL = 3
const DESKTOP_DARK_SPACE = 'org.freedesktop.appearance'
const DESKTOP_DARK_KEY = 'color-scheme'
const DESKTOP_TEXT_SPACE = 'org.gnome.desktop.interface'
const DESKTOP_TEXT_KEY = 'text-scaling-factor'

var g_desktop_bus = dbus_t{fd: -1}
// The reads that wait for their answer, and those that failed.
int g_desktop_left = 2
int g_desktop_failed = 0
// The windows know the settings, so that they are told of a change.
bool g_desktop_told = false
bool g_desktop_dark = false
f32 g_desktop_text_scale = 1.0

fn desktop_settings_ask():void {
    if g_desktop_bus.connect() {
        desktop_settings_follow(4, DESKTOP_DARK_SPACE, DESKTOP_DARK_KEY)
        desktop_settings_follow(5, DESKTOP_TEXT_SPACE, DESKTOP_TEXT_KEY)
        desktop_settings_read_of(DESKTOP_DARK_SERIAL, DESKTOP_DARK_SPACE, DESKTOP_DARK_KEY)
        desktop_settings_read_of(DESKTOP_TEXT_SERIAL, DESKTOP_TEXT_SPACE, DESKTOP_TEXT_KEY)
        if g_desktop_bus.send() { return }
    }
    g_desktop_bus.deinit()
}

// Asks the bus for the signals about a setting.
fn desktop_settings_follow(int serial, string space, string key):void {
    var rule = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    push_text(&rule, 'type=\'signal\',sender=\'org.freedesktop.portal.Desktop\',interface=\'org.freedesktop.portal.Settings\',member=\'SettingChanged\',path=\'/org/freedesktop/portal/desktop\',arg0=\'')
    push_text(&rule, space)
    push_text(&rule, '\',arg1=\'')
    push_text(&rule, key)
    push_text(&rule, '\'')
    var text = action_bytes_string(&rule)
    g_desktop_bus.add_match(serial, text)
    text.deinit()
}

fn desktop_settings_read_of(int serial, string space, string key):void {
    var body = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    dbus_put_text(&body, space)
    dbus_put_text(&body, key)
    g_desktop_bus.call(serial, DBUS_PORTAL, DBUS_PORTAL_PATH, 'org.freedesktop.portal.Settings', 'Read', 'ss', &body)
    body.deinit()
}

// Waits for the answers, the first time it is called.
fn desktop_settings_read():void {
    if g_desktop_told { return }
    var until = monotonic_now_ns() + (DESKTOP_WAIT_MS * 1000000) as u64
    for g_desktop_left > 0 && g_desktop_bus.fd >= 0 {
        var now = monotonic_now_ns()
        if now >= until { break }
        // POLLIN
        var p = wl_pollfd_t{fd: g_desktop_bus.fd, events: 1}
        if wl_c_poll(&p as anyptr, 1, ((until - now) / 1000000 + 1) as i32) <= 0 { break }
        desktop_settings_take()
    }
    g_desktop_told = true
}

// The bus has something to read.
fn desktop_settings_take():void {
    var bus = &g_desktop_bus
    var open = bus.read()
    var message = dbus_message_t{}
    for open && bus.next(&message) {
        var body = &message.body
        var reply = message.reply_to
        if reply == DESKTOP_DARK_SERIAL || reply == DESKTOP_TEXT_SERIAL {
            g_desktop_left -= 1
            if message.kind == DBUS_RETURN { desktop_answer(reply == DESKTOP_DARK_SERIAL, body) } else { g_desktop_failed += 1 }
        } else if message.kind == DBUS_SIGNAL && message.member == 'SettingChanged' {
            var space = body.text()
            var key = body.text()
            if space == DESKTOP_DARK_SPACE && key == DESKTOP_DARK_KEY { desktop_answer(true, body) }
            if space == DESKTOP_TEXT_SPACE && key == DESKTOP_TEXT_KEY { desktop_answer(false, body) }
            space.deinit()
            key.deinit()
        }
        message.deinit()
    }
    // Without a portal, or one that has none of the settings, there is nothing to follow.
    if !open || bus.bad || g_desktop_failed == 2 { bus.deinit() }
}

// Takes a setting from a variant, in another as Read gives it.
fn desktop_answer(bool of_dark, ptr<dbus_reader_t> body):void {
    var kind = body.signature()
    for kind == 'v' {
        kind.deinit()
        kind = body.signature()
    }
    var dark = g_desktop_dark
    var scale = g_desktop_text_scale
    if kind == 'u' && of_dark { dark = body.word() == 1 }
    if kind == 'd' && !of_dark { scale = body.real() as f32 }
    kind.deinit()
    if scale <= 0.0 || (dark == g_desktop_dark && scale == g_desktop_text_scale) { return }
    g_desktop_dark = dark
    g_desktop_text_scale = scale
    if !g_desktop_told { return }
    wl_push(-1, PLATFORM_NATIVE_EVENT_SETTINGS, 0, 0, 0)
    // The bars of the windows follow the desktop too.
    for i in 0..WL_WINDOWS { wl_frame_changed(&g_wl_windows[i]) }
}
