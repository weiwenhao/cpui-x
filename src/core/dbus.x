#!target linux
mod core

import allocator as ac
import libc

// D-Bus over its socket, as CPUI's platform/linux/dbus.rs: the desktop portal's settings and file chooser need only a few calls
// and signals of the session bus. A program may have connections of its own. Who answers is on this machine, so all numbers are
// little endian.

const DBUS_BUS = 'org.freedesktop.DBus'
const DBUS_PORTAL = 'org.freedesktop.portal.Desktop'
const DBUS_PORTAL_PATH = '/org/freedesktop/portal/desktop'
const DBUS_RETURN = 2
const DBUS_ERROR = 3
const DBUS_SIGNAL = 4
// The serial of the first call, Hello, which gives the connection its name.
const DBUS_HELLO = 1
// The longest header and body taken: the longest array the specification allows.
const DBUS_MOST = 67108864
// How deep a message's structs and variants may lie in each other, by the specification.
const DBUS_DEEPEST = 64

pub type dbus_t = struct {
    i32 fd
    // What is sent next.
    vec<u8> out
    // What has come: the line that answers to the authentication, then messages, the next at `at`.
    vec<u8> got
    int at
    bool known
    // What came is not understood.
    bool bad
}

pub type dbus_message_t = struct {
    int kind
    // The serial of the call it answers.
    int reply_to
    string path
    string member
    string sender
    // Lent by the connection until it reads again.
    dbus_reader_t body
}

#linkid send
fn dbus_c_send(i32 fd, anyptr data, u64 len, i32 flags):i64

// Connects to the session's bus and writes the authentication and Hello, for `send`. The bus takes all of it before it has
// answered, as sd-bus relies on too.
pub fn dbus_t.connect(*self):bool { return self.connect_to('DBUS_SESSION_BUS_ADDRESS', '') }

// The same to the system's bus.
pub fn dbus_t.connect_system(*self):bool { return self.connect_to('DBUS_SYSTEM_BUS_ADDRESS', 'unix:path=/run/dbus/system_bus_socket') }

// To the bus whose address is in the environment as `variable`, or `usual` when that is not set.
fn dbus_t.connect_to(*self, string variable, string usual):bool {
    *self = dbus_t{fd: -1, out: vec<u8>.alloc(&ac.heap, 0 as u8, 0), got: vec<u8>.alloc(&ac.heap, 0 as u8, 0)}
    // struct sockaddr_un: the family (AF_UNIX), then the path, or a zero and a name.
    [u8; 110] addr = []
    addr[0] = 1
    var len = 2
    var address = wl_path_t{}
    if !address.add_variable(variable) { address.add(usual.ref(), usual.len()) }
    var t = wl_text_t{base: &address.bytes[0] as anyptr as int, len: address.len}
    if t.past('unix:path=', t.len) {
        len = 2
    } else if t.past('unix:abstract=', t.len) {
        len = 3
    } else {
        return false
    }
    for t.at < t.len && t.byte(t.at) != 44 && t.byte(t.at) != 59 && len < 109 {
        addr[len] = t.byte(t.at)
        len += 1
        t.at += 1
    }
    // A path ends with a zero, a name with its length.
    if addr[2] != 0 { len += 1 }
    var fd = wl_c_socket(1, WL_SOCK_KIND as i32, 0)
    if fd < 0 { return false }
    if wl_c_connect(fd, &addr[0] as anyptr, len as u32) != 0 {
        libc.close(fd)
        return false
    }
    self.fd = fd
    self.out.push(0)
    push_text(&self.out, 'AUTH EXTERNAL ')
    // The user's number, its digits in hexadecimal: '0' is 30.
    var user = libc.getuid() as int
    var unit = 1
    for user / unit >= 10 { unit = unit * 10 }
    for unit > 0 {
        self.out.push(51)
        self.out.push((48 + user / unit % 10) as u8)
        unit = unit / 10
    }
    push_text(&self.out, '\r\nBEGIN\r\n')
    self.call(DBUS_HELLO, DBUS_BUS, '/org/freedesktop/DBus', DBUS_BUS, 'Hello', '', null)
    return true
}

pub fn dbus_t.deinit(*self):void {
    if self.fd >= 0 { libc.close(self.fd) }
    self.out.deinit()
    self.got.deinit()
    *self = dbus_t{fd: -1}
}

pub fn dbus_t.send(*self):bool {
    var at = 0
    for at < self.out.len() {
        var sent = dbus_c_send(self.fd, &self.out[at] as anyptr, (self.out.len() - at) as u64, WL_NOSIGNAL as i32)
        if sent <= 0 { return false }
        at += sent as int
    }
    frame_vec_clear(&self.out)
    return true
}

// Writes the call `member` of `from`, an interface of the object `path` of `to`, with a body of type `signature`, or none.
pub fn dbus_t.call(*self, int serial, string to, string path, string from, string member, string signature, ptr<vec<u8>> body):void {
    var head = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer head.deinit()
    // Little endian, a method call, no flags, protocol 1.
    push_text(&head, 'l')
    head.push(1)
    head.push(0)
    head.push(1)
    var size = 0
    if body != null { size = body.len() }
    dbus_put_word(&head, size)
    dbus_put_word(&head, serial)
    var fields = dbus_array_begin(&head, 8)
    dbus_put_field(&head, 1, 'o', path)
    dbus_put_field(&head, 2, 's', from)
    dbus_put_field(&head, 3, 's', member)
    dbus_put_field(&head, 6, 's', to)
    if signature.len() > 0 { dbus_put_field(&head, 8, 'g', signature) }
    dbus_array_end(&head, fields, 8)
    dbus_align(&head, 8)
    for var i = 0; i < head.len(); i += 1 { self.out.push(head[i]) }
    for var i = 0; i < size; i += 1 { self.out.push((*body)[i]) }
}

// Asks the bus for the signals that `rule` describes.
pub fn dbus_t.add_match(*self, int serial, string rule):void {
    var body = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    dbus_put_text(&body, rule)
    self.call(serial, DBUS_BUS, '/org/freedesktop/DBus', DBUS_BUS, 'AddMatch', 's', &body)
    body.deinit()
}

// Reads once what has come. False when the bus has closed the connection.
pub fn dbus_t.read(*self):bool {
    [u8; 4096] bytes = []
    var n = libc.read(self.fd, &bytes[0] as anyptr, 4096) as int
    for var i = 0; i < n; i += 1 { self.got.push(bytes[i]) }
    return n > 0
}

// The next message that has come whole.
pub fn dbus_t.next(*self, ptr<dbus_message_t> message):bool {
    if self.bad { return false }
    if !self.known {
        for self.at < self.got.len() && self.got[self.at] != 10 { self.at += 1 }
        if self.at == self.got.len() { return false }
        self.at += 1
        self.known = true
        // OK, or REJECTED.
        self.bad = self.got[0] != 79
        if self.bad { return false }
    }
    if self.at == self.got.len() {
        frame_vec_clear(&self.got)
        self.at = 0
    }
    if self.got.len() - self.at < 16 { return false }
    var head = dbus_reader_t{base: &self.got[self.at] as anyptr as int, at: 4, end: 16}
    var size = head.word()
    head.word()
    var fields = head.word()
    if self.got[self.at] != 108 || size > DBUS_MOST || fields > DBUS_MOST {
        self.bad = true
        return false
    }
    var body = 16 + (fields + 7) / 8 * 8
    if self.got.len() - self.at < body + size { return false }
    head.end = 16 + fields
    *message = dbus_message_t{kind: self.got[self.at + 1] as int, path: '', member: '', sender: ''}
    message.body = dbus_reader_t{base: head.base + body, end: size}
    self.at += body + size
    for head.at < head.end && !head.bad {
        head.align(8)
        var code = head.byte()
        var kind = head.signature()
        if code == 5 {
            message.reply_to = head.word()
        } else if code == 1 {
            message.path = head.text()
        } else if code == 3 {
            message.member = head.text()
        } else if code == 7 {
            message.sender = head.text()
        } else {
            head.skip(kind)
        }
        kind.deinit()
    }
    self.bad = head.bad
    if self.bad { message.deinit() }
    return !self.bad
}

pub fn dbus_message_t.deinit(*self):void {
    self.path.deinit()
    self.member.deinit()
    self.sender.deinit()
}

// ---- Values being written, aligned from the start of the message or of its body ----

pub fn dbus_align(ptr<vec<u8>> to, int size):void {
    for to.len() % size != 0 { to.push(0) }
}

fn dbus_set_word(ptr<vec<u8>> to, int at, int v):void {
    for var i = 0; i < 4; i += 1 { (*to)[at + i] = ((v >> (i * 8)) & 255) as u8 }
}

pub fn dbus_put_word(ptr<vec<u8>> to, int v):void {
    dbus_align(to, 4)
    for var i = 0; i < 4; i += 1 { to.push(0) }
    dbus_set_word(to, to.len() - 4, v)
}

// A string or the path of an object.
pub fn dbus_put_text(ptr<vec<u8>> to, string s):void {
    dbus_put_word(to, s.len())
    push_text(to, s)
    to.push(0)
}

pub fn dbus_put_signature(ptr<vec<u8>> to, string s):void {
    to.push(s.len() as u8)
    push_text(to, s)
    to.push(0)
}

// An array of elements aligned to `size`: its length is written at the end, where this says.
pub fn dbus_array_begin(ptr<vec<u8>> to, int size):int {
    dbus_put_word(to, 0)
    var at = to.len() - 4
    dbus_align(to, size)
    return at
}

pub fn dbus_array_end(ptr<vec<u8>> to, int at, int size):void {
    dbus_set_word(to, at, to.len() - (at + 4 + size - 1) / size * size)
}

// The start of an entry of a dictionary of variants: its value, of type `signature`, comes next.
pub fn dbus_put_entry(ptr<vec<u8>> to, string key, string signature):void {
    dbus_align(to, 8)
    dbus_put_text(to, key)
    dbus_put_signature(to, signature)
}

fn dbus_put_field(ptr<vec<u8>> to, int code, string kind, string value):void {
    dbus_align(to, 8)
    to.push(code as u8)
    dbus_put_signature(to, kind)
    if kind == 'g' { dbus_put_signature(to, value) } else { dbus_put_text(to, value) }
}

// ---- Values being read ----

pub type dbus_reader_t = struct {
    int base
    int at
    int end
    // It ended too soon, or has a type that is none.
    bool bad
}

pub fn dbus_reader_t.align(*self, int size):void { self.at = (self.at + size - 1) / size * size }

// Goes past `size` bytes and returns where they are, or null.
pub fn dbus_reader_t.take(*self, int size):anyptr {
    if self.bad || size > self.end - self.at {
        self.bad = true
        return null
    }
    self.at += size
    return (self.base + self.at - size) as anyptr
}

pub fn dbus_reader_t.byte(*self):int {
    var p = self.take(1)
    if p == null { return 0 }
    return *(p as ptr<u8>) as int
}

pub fn dbus_reader_t.word(*self):int {
    self.align(4)
    var p = self.take(4)
    if p == null { return 0 }
    return *(p as ptr<u32>) as int
}

pub fn dbus_reader_t.real(*self):f64 {
    self.align(8)
    var p = self.take(8)
    if p == null { return 0.0 }
    return *(p as ptr<f64>)
}

// `len` bytes and a zero, copied.
pub fn dbus_reader_t.copy(*self, int len):string {
    var p = self.take(len + 1)
    if p == null || len == 0 { return '' }
    return string.alloc(&ac.heap, p, len)
}

pub fn dbus_reader_t.text(*self):string { return self.copy(self.word()) }
pub fn dbus_reader_t.signature(*self):string { return self.copy(self.byte()) }

// Starts an array of elements aligned to `size` and returns where it ends.
pub fn dbus_reader_t.array(*self, int size):int {
    var len = self.word()
    self.align(size)
    if len > self.end - self.at { self.bad = true }
    return self.at + len
}

// Goes past values of the types in `signature`.
pub fn dbus_reader_t.skip(*self, string signature):void { self.skip_within(signature, 0) }

// `depth`: how many variants and structs they lie in. Arrays are gone past as a whole.
fn dbus_reader_t.skip_within(*self, string signature, int depth):void {
    var i = 0
    for i < signature.len() && !self.bad {
        var c = signature[i]
        if depth > DBUS_DEEPEST || (c == 97 && i + 1 == signature.len()) {
            self.bad = true
            return
        }
        if c == 97 {
            self.at = self.array(dbus_alignment(signature[i + 1]))
            i = dbus_type_end(signature, i + 1)
            continue
        }
        if c == 118 {
            var inner = self.signature()
            self.skip_within(inner, depth + 1)
            inner.deinit()
        } else if c == 40 || c == 123 {
            self.align(8)
            depth += 1
        } else if c == 41 || c == 125 {
            depth -= 1
        } else if c == 121 {
            self.byte()
        } else if c == 103 {
            var s = self.signature()
            s.deinit()
        } else if c == 115 || c == 111 {
            self.take(self.word() + 1)
        } else if c == 120 || c == 116 || c == 100 {
            self.real()
        } else if c == 110 || c == 113 {
            self.align(2)
            self.take(2)
        } else {
            // A number, a boolean or a file.
            self.word()
        }
        i += 1
    }
}

// Where the type that starts at `at` ends: a struct or an entry with its bracket.
fn dbus_type_end(string signature, int at):int {
    var open = 0
    for at < signature.len() {
        var c = signature[at]
        if c == 40 || c == 123 { open += 1 }
        if c == 41 || c == 125 { open -= 1 }
        at += 1
        if open == 0 && c != 97 { return at }
    }
    return at
}

fn dbus_alignment(u8 code):int {
    if code == 121 || code == 103 || code == 118 { return 1 }
    if code == 110 || code == 113 { return 2 }
    if code == 120 || code == 116 || code == 100 || code == 40 || code == 123 { return 8 }
    return 4
}
