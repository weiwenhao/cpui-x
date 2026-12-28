#!target linux
mod core

import libc

// Whether the desktop is dark, and GNOME's text size, from the XDG desktop portal over D-Bus, as CPUI's platform/linux/portal.rs
// and dbus.rs. All is asked at once when the program starts, and the answers are read when the first window needs them; without
// a bus or a portal the desktop is light and the text as it is. Changes while the program runs are not followed.

// FIRST_READ: the longest the first window waits.
const DESKTOP_WAIT_MS = 100
const DESKTOP_BYTES = 4096
// The serials of the two reads, after Hello's.
const DESKTOP_DARK_SERIAL = 2
const DESKTOP_TEXT_SERIAL = 3

type desktop_bytes_t = struct {
    [u8; 4096] at
    int len
}

i32 g_desktop_bus = -1
bool g_desktop_dark = false
f32 g_desktop_text_scale = 1.0

fn desktop_bytes_t.byte(*self, int b):void {
    if self.len < DESKTOP_BYTES {
        self.at[self.len] = b as u8
        self.len += 1
    }
}

fn desktop_bytes_t.text(*self, string s):void {
    var i = 0
    for i < s.len() {
        self.byte(s[i] as int)
        i += 1
    }
}

// Zeros up to a multiple of `to`, counted from `start`.
fn desktop_bytes_t.align(*self, int start, int to):void {
    for (self.len - start) % to != 0 { self.byte(0) }
}

fn desktop_bytes_t.word(*self, int v):void {
    var i = 0
    for i < 4 {
        self.byte((v >> (i * 8)) & 255)
        i += 1
    }
}

fn desktop_bytes_t.set_word(*self, int at, int v):void {
    var len = self.len
    self.len = at
    self.word(v)
    self.len = len
}

fn desktop_bytes_t.word_at(*self, int at):int {
    if at < 0 || at + 4 > self.len { return 0 }
    return (self.at[at] as int) | ((self.at[at + 1] as int) << 8) | ((self.at[at + 2] as int) << 16) | ((self.at[at + 3] as int) << 24)
}

fn desktop_bytes_t.put_string(*self, int start, string s):void {
    self.align(start, 4)
    self.word(s.len())
    self.text(s)
    self.byte(0)
}

fn desktop_bytes_t.field(*self, int start, int code, string kind, string value):void {
    self.align(start, 8)
    self.byte(code)
    self.byte(1)
    self.text(kind)
    self.byte(0)
    if kind == 'g' {
        self.byte(value.len())
        self.text(value)
        self.byte(0)
    } else {
        self.put_string(start, value)
    }
}

// dbus.rs call, with a body of two strings or none.
fn desktop_bytes_t.call(*self, int serial, string to, string path, string from, string member, string first, string second):void {
    var start = self.len
    // Little endian, a method call, no flags, protocol 1.
    self.text('l')
    self.byte(1)
    self.byte(0)
    self.byte(1)
    self.word(0)
    self.word(serial)
    self.word(0)
    self.field(start, 1, 'o', path)
    self.field(start, 2, 's', from)
    self.field(start, 3, 's', member)
    self.field(start, 6, 's', to)
    if first.len() > 0 { self.field(start, 8, 'g', 'ss') }
    self.set_word(start + 12, self.len - start - 16)
    self.align(start, 8)
    var body = self.len
    if first.len() > 0 {
        self.put_string(body, first)
        self.put_string(body, second)
    }
    self.set_word(start + 4, self.len - body)
}

// Connects to the session's bus and asks. The bus takes all of it before it has answered to the authentication, as sd-bus
// relies on too.
fn desktop_settings_ask():void {
    // struct sockaddr_un: the family (AF_UNIX), then the path, or a zero and a name.
    [u8; 110] addr = []
    addr[0] = 1
    var len = 2
    var address = wl_path_t{}
    if !address.add_variable('DBUS_SESSION_BUS_ADDRESS') { return }
    var t = wl_text_t{base: &address.bytes[0] as anyptr as int, len: address.len}
    if t.past('unix:path=', t.len) {
        len = 2
    } else if t.past('unix:abstract=', t.len) {
        len = 3
    } else {
        return
    }
    for t.at < t.len && t.byte(t.at) != 44 && t.byte(t.at) != 59 && len < 109 {
        addr[len] = t.byte(t.at)
        len += 1
        t.at += 1
    }
    // A path ends with a zero, a name with its length.
    if addr[2] != 0 { len += 1 }
    var fd = wl_c_socket(1, WL_SOCK_KIND as i32, 0)
    if fd < 0 { return }
    var out = desktop_bytes_t{}
    out.byte(0)
    out.text('AUTH EXTERNAL ')
    // The user's number, its digits in hexadecimal: '0' is 30.
    var user = libc.getuid() as int
    var unit = 1
    for user / unit >= 10 { unit = unit * 10 }
    for unit > 0 {
        out.text('3')
        out.byte(48 + user / unit % 10)
        unit = unit / 10
    }
    out.text('\r\nBEGIN\r\n')
    out.call(1, 'org.freedesktop.DBus', '/org/freedesktop/DBus', 'org.freedesktop.DBus', 'Hello', '', '')
    out.call(DESKTOP_DARK_SERIAL, 'org.freedesktop.portal.Desktop', '/org/freedesktop/portal/desktop', 'org.freedesktop.portal.Settings', 'Read', 'org.freedesktop.appearance', 'color-scheme')
    out.call(DESKTOP_TEXT_SERIAL, 'org.freedesktop.portal.Desktop', '/org/freedesktop/portal/desktop', 'org.freedesktop.portal.Settings', 'Read', 'org.gnome.desktop.interface', 'text-scaling-factor')
    // MSG_NOSIGNAL
    if wl_c_connect(fd, &addr[0] as anyptr, len as u32) != 0 || desktop_c_send(fd, &out.at[0] as anyptr, out.len as u64, WL_NOSIGNAL as i32) as int != out.len {
        libc.close(fd)
        return
    }
    g_desktop_bus = fd
}

#linkid send
fn desktop_c_send(i32 fd, anyptr data, u64 len, i32 flags):i64

// Reads the answers, the first time it is called.
fn desktop_settings_read():void {
    if g_desktop_bus < 0 { return }
    var got = desktop_bytes_t{}
    var until = monotonic_now_ns() + (DESKTOP_WAIT_MS * 1000000) as u64
    var left = 2
    // The line that answers to the authentication, then messages.
    var at = 0
    for left > 0 && got.len < DESKTOP_BYTES {
        var now = monotonic_now_ns()
        if now >= until { break }
        // POLLIN
        var p = wl_pollfd_t{fd: g_desktop_bus, events: 1}
        if wl_c_poll(&p as anyptr, 1, ((until - now) / 1000000 + 1) as i32) <= 0 { break }
        var n = libc.read(g_desktop_bus, &got.at[got.len] as anyptr, (DESKTOP_BYTES - got.len) as u64) as int
        if n <= 0 { break }
        got.len += n
        if at == 0 {
            for at < got.len && got.at[at] != 10 { at += 1 }
            if at == got.len {
                at = 0
                continue
            }
            at += 1
            if got.at[0] != 79 { break }
        }
        for left > 0 && at + 16 <= got.len {
            var fields = got.word_at(at + 12)
            var body = at + 16 + (fields + 7) / 8 * 8
            var end = body + got.word_at(at + 4)
            if fields < 0 || end < body || end > DESKTOP_BYTES {
                left = 0
                break
            }
            if end > got.len { break }
            left -= desktop_answer(&got, at, body, end)
            at = end
        }
    }
    libc.close(g_desktop_bus)
    g_desktop_bus = -1
}

// The message from `at` to `end`, its body at `body`: 1 if it answers one of the reads.
fn desktop_answer(ptr<desktop_bytes_t> got, int at, int body, int end):int {
    var reply = 0
    var i = at + 16
    var fields_end = i + got.word_at(at + 12)
    for i < fields_end {
        i = at + (i - at + 7) / 8 * 8
        if i + 8 > end { break }
        var code = got.at[i]
        var kind = got.at[i + 2]
        // The code, the length of the type, the type, a zero.
        i += 4
        if kind == 117 {
            if code == 5 { reply = got.word_at(i) }
            i += 4
        } else if kind == 103 {
            i += 2 + got.at[i] as int
        } else {
            var len = got.word_at(i)
            if len < 0 || len > DESKTOP_BYTES { break }
            i += 5 + len
        }
    }
    if reply != DESKTOP_DARK_SERIAL && reply != DESKTOP_TEXT_SERIAL { return 0 }
    // METHOD_RETURN; the other is an error.
    if got.at[at + 1] != 2 { return 1 }
    // A variant, in another as Read gives it.
    i = body
    for i + 3 <= end && got.at[i + 1] == 118 { i += 3 }
    if i + 3 > end { return 1 }
    var value = got.at[i + 1]
    i += 3
    if value == 117 && reply == DESKTOP_DARK_SERIAL {
        i = body + (i - body + 3) / 4 * 4
        g_desktop_dark = got.word_at(i) == 1
    }
    if value == 100 && reply == DESKTOP_TEXT_SERIAL {
        i = body + (i - body + 7) / 8 * 8
        var scale = 0.0 as f64
        if i + 8 <= end { libc.memcpy(&scale as anyptr, &got.at[i] as anyptr, 8) }
        if scale > 0.0 { g_desktop_text_scale = scale as f32 }
    }
    return 1
}
