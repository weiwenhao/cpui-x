#!target linux
mod core

import allocator as ac

// Whether the desktop is dark, and GNOME's text size, from the XDG desktop portal over D-Bus, as CPUI's platform/linux/portal.rs.
// All is asked at once when the program starts, and the answers are read when the first window needs them; without a bus or a
// portal the desktop is light and the text as it is. Changes while the program runs are not followed.

// FIRST_READ: the longest the first window waits.
const DESKTOP_WAIT_MS = 100
// The serials of the two reads.
const DESKTOP_DARK_SERIAL = 2
const DESKTOP_TEXT_SERIAL = 3

var g_desktop_bus = dbus_t{fd: -1}
bool g_desktop_dark = false
f32 g_desktop_text_scale = 1.0

fn desktop_settings_ask():void {
    var bus = &g_desktop_bus
    if bus.connect() {
        desktop_settings_read_of(DESKTOP_DARK_SERIAL, 'org.freedesktop.appearance', 'color-scheme')
        desktop_settings_read_of(DESKTOP_TEXT_SERIAL, 'org.gnome.desktop.interface', 'text-scaling-factor')
        if bus.send() { return }
    }
    bus.deinit()
}

fn desktop_settings_read_of(int serial, string space, string key):void {
    var body = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    dbus_put_text(&body, space)
    dbus_put_text(&body, key)
    g_desktop_bus.call(serial, DBUS_PORTAL, DBUS_PORTAL_PATH, 'org.freedesktop.portal.Settings', 'Read', 'ss', &body)
    body.deinit()
}

// Reads the answers, the first time it is called.
fn desktop_settings_read():void {
    var bus = &g_desktop_bus
    if bus.fd < 0 { return }
    var until = monotonic_now_ns() + (DESKTOP_WAIT_MS * 1000000) as u64
    var left = 2
    for left > 0 && !bus.bad {
        var now = monotonic_now_ns()
        if now >= until { break }
        // POLLIN
        var p = wl_pollfd_t{fd: bus.fd, events: 1}
        if wl_c_poll(&p as anyptr, 1, ((until - now) / 1000000 + 1) as i32) <= 0 || !bus.read() { break }
        var message = dbus_message_t{}
        for bus.next(&message) {
            if message.reply_to == DESKTOP_DARK_SERIAL || message.reply_to == DESKTOP_TEXT_SERIAL {
                left -= 1
                if message.kind == DBUS_RETURN { desktop_answer(message.reply_to, &message.body) }
            }
            message.deinit()
        }
    }
    bus.deinit()
}

// A variant, in another as Read gives it.
fn desktop_answer(int serial, ptr<dbus_reader_t> body):void {
    var kind = body.signature()
    for kind == 'v' {
        kind.deinit()
        kind = body.signature()
    }
    if kind == 'u' && serial == DESKTOP_DARK_SERIAL { g_desktop_dark = body.word() == 1 }
    if kind == 'd' && serial == DESKTOP_TEXT_SERIAL {
        var scale = body.real()
        if scale > 0.0 { g_desktop_text_scale = scale as f32 }
    }
    kind.deinit()
}
