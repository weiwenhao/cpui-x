mod desktop

import allocator as ac

// Port of cpui-desktop/src/single_instance.rs and single_instance/message.rs: one instance of
// the application per user; a later launch hands its arguments, working directory and
// activation token to it and ends. The platform part is single_instance_platform*.x.

// How many times a launch tries to hold the name or hand over before giving up.
const SI_ATTEMPTS = 3

// message.rs: the largest body, the header (MAGIC, then the body's length) and the answer.
pub const SI_MAX_BODY = 4194304
pub const SI_HEADER = 8
pub const SI_ACK = 6

pub const SI_HELD = 0
pub const SI_FORWARDED = 1
pub const SI_FAILED = 2
// Claim::Taken: another instance holds the name.
const SI_TAKEN = 3

// Activation: what a later launch handed over.
pub type activation_t = struct {
    vec<string> args
    string cwd
    bool has_token
    string token
}

pub fn activation_t.deinit(*self):void {
    for i in 0..self.args.len() { self.args[i].deinit() }
    self.args.deinit()
    self.cwd.deinit()
    self.token.deinit()
}

// Acquired, or the Error: Held(instance), Forwarded, or failed with `error`.
pub type si_acquired_t = struct {
    int kind
    single_instance_t instance
    desktop_error_t error
}

fn si_failed(int kind, string message):si_acquired_t {
    return si_acquired_t{kind: SI_FAILED, error: desktop_error_t{kind: kind, message: message}}
}

// name: FNV-1a over the id, a NUL and the scope: fixed by definition.
pub fn single_instance_name(string id, string scope):string {
    u64 hash = 0xcbf29ce484222325
    for var i = 0; i < id.len(); i += 1 {
        hash = (hash ^ (id[i] as u64)) * (0x100000001b3 as u64)
    }
    hash = (hash ^ (0 as u64)) * (0x100000001b3 as u64)
    for var i = 0; i < scope.len(); i += 1 {
        hash = (hash ^ (scope[i] as u64)) * (0x100000001b3 as u64)
    }
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer out.deinit()
    var prefix = 'cpui-'
    for var i = 0; i < prefix.len(); i += 1 {
        out.push(prefix[i])
    }
    var shift = 60
    for shift >= 0 {
        var digit = ((hash >> (shift as u64)) & (15 as u64)) as int
        if digit < 10 { out.push((48 + digit) as u8) } else { out.push((87 + digit) as u8) }
        shift -= 4
    }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

fn si_push_u32(ptr<vec<u8>> out, int value):void {
    out.push((value & 255) as u8)
    out.push(((value >> 8) & 255) as u8)
    out.push(((value >> 16) & 255) as u8)
    out.push(((value >> 24) & 255) as u8)
}

fn si_push(ptr<vec<u8>> body, string bytes):void {
    si_push_u32(body, bytes.len())
    for var i = 0; i < bytes.len(); i += 1 {
        body.push(bytes[i])
    }
}

// message::encode: the token (empty without), the working directory and each argument, each with
// its length; false when the arguments are too long to hand over.
pub fn single_instance_encode(bool has_token, string token, string cwd, vec<string> args):(bool, vec<u8>) {
    var body = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer body.deinit()
    if has_token { si_push(&body, token) } else { si_push(&body, '') }
    si_push(&body, cwd)
    for var i = 0; i < args.len(); i += 1 {
        si_push(&body, args[i])
    }
    var message = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if body.len() > SI_MAX_BODY { return (false, message) }
    // MAGIC: "CPI\x02".
    message.push(67 as u8)
    message.push(80 as u8)
    message.push(73 as u8)
    message.push(2 as u8)
    si_push_u32(&message, body.len())
    for var i = 0; i < body.len(); i += 1 {
        message.push(body[i])
    }
    return (true, message)
}

fn si_u32_at(anyptr p, int at):int {
    var b0 = *((p as int + at) as anyptr as ptr<u8>) as int
    var b1 = *((p as int + at + 1) as anyptr as ptr<u8>) as int
    var b2 = *((p as int + at + 2) as anyptr as ptr<u8>) as int
    var b3 = *((p as int + at + 3) as anyptr as ptr<u8>) as int
    return b0 | (b1 << 8) | (b2 << 16) | (b3 << 24)
}

// message::body_len: the body's length from a header, -1 if it is not one of ours or is longer
// than any message.
pub fn single_instance_body_len(anyptr header):int {
    var m0 = *(header as ptr<u8>)
    var m1 = *((header as int + 1) as anyptr as ptr<u8>)
    var m2 = *((header as int + 2) as anyptr as ptr<u8>)
    var m3 = *((header as int + 3) as anyptr as ptr<u8>)
    if m0 != (67 as u8) || m1 != (80 as u8) || m2 != (73 as u8) || m3 != (2 as u8) { return -1 }
    var len = si_u32_at(header, 4)
    if len > SI_MAX_BODY { return -1 }
    return len
}

// Whether bytes [at, at + len) are UTF-8 (String::from_utf8).
fn si_utf8(anyptr p, int at, int len):bool {
    var i = at
    var end = at + len
    for i < end {
        var b = *((p as int + i) as anyptr as ptr<u8>) as int
        var n = 0
        if b < 128 {
            n = 0
        } else if b >= 194 && b < 224 {
            n = 1
        } else if b >= 224 && b < 240 {
            n = 2
        } else if b >= 240 && b < 245 {
            n = 3
        } else {
            return false
        }
        if i + n >= end && n > 0 { return false }
        for var k = 1; k <= n; k += 1 {
            var c = *((p as int + i + k) as anyptr as ptr<u8>) as int
            if (c & 192) != 128 { return false }
        }
        if n == 2 {
            var c1 = *((p as int + i + 1) as anyptr as ptr<u8>) as int
            if b == 224 && c1 < 160 { return false }
            if b == 237 && c1 >= 160 { return false }
        }
        if n == 3 {
            var c1 = *((p as int + i + 1) as anyptr as ptr<u8>) as int
            if b == 240 && c1 < 144 { return false }
            if b == 244 && c1 >= 144 { return false }
        }
        i += n + 1
    }
    return true
}

// message::decode's checks, without making strings: whole items to the end, the token UTF-8.
pub fn single_instance_body_whole(anyptr body, int len):bool {
    var at = 0
    var items = 0
    for at < len || items < 2 {
        if at + 4 > len { return false }
        var n = si_u32_at(body, at)
        if n > len - at - 4 { return false }
        if items == 0 && !si_utf8(body, at + 4, n) { return false }
        at += 4 + n
        items += 1
    }
    return true
}

fn si_string_at(anyptr body, int at, int n):string {
    if n == 0 { return '' }
    return string.alloc(&ac.heap, (body as int + at) as anyptr, n)
}

// message::decode: the activation of a body; false if it is not whole.
pub fn single_instance_decode(anyptr body, int len):(bool, activation_t) {
    var activation = activation_t{args: vec<string>.alloc(&ac.heap, '', 0)}
    if !single_instance_body_whole(body, len) { return (false, activation) }
    var at = 0
    var items = 0
    for at < len || items < 2 {
        var n = si_u32_at(body, at)
        var text = si_string_at(body, at + 4, n)
        if items == 0 {
            activation.has_token = n > 0
            activation.token = text
        } else if items == 1 {
            activation.cwd = text
        } else {
            activation.args.push(text)
        }
        at += 4 + n
        items += 1
    }
    return (true, activation)
}

// SingleInstance: holds the name while kept; drop lets it go.
pub type single_instance_t = struct {
    bool live
    int slot
    string socket
}

// SingleInstance::acquire_with: holds the name `id`, or hands `args` to the instance that holds
// it, with the desktop's activation token.
pub fn single_instance_acquire_with(string id, vec<string> args):si_acquired_t {
    var (has, token) = si_launch_token()
    defer token.deinit()
    return single_instance_acquire_with_token(id, args, has, token)
}

pub fn single_instance_acquire_with_token(string id, vec<string> args, bool has_token, string token):si_acquired_t {
    var encoded = false
    var message = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer message.deinit()
    for var attempt = 0; attempt < SI_ATTEMPTS; attempt += 1 {
        var claim = si_claim(id)
        if claim.kind == SI_HELD || claim.kind == SI_FAILED { return claim }
        if !encoded {
            var cwd = si_current_dir()
            var (ok, built) = single_instance_encode(has_token, token, cwd, args)
            cwd.deinit()
            if !ok { return si_failed(DESKTOP_ERROR_UNAVAILABLE, 'the arguments are too long to hand over') }
            message = built
            encoded = true
        }
        var (sent, error) = si_forward(id, message)
        if error.kind >= 0 { return si_acquired_t{kind: SI_FAILED, error: error} }
        if sent { return si_acquired_t{kind: SI_FORWARDED} }
    }
    return si_failed(DESKTOP_ERROR_UNREACHABLE, '')
}

// launch_token: XDG_ACTIVATION_TOKEN or DESKTOP_STARTUP_ID, if not empty.
fn si_launch_token():(bool, string) {
    var token = si_env('XDG_ACTIVATION_TOKEN')
    if token.len() > 0 { return (true, token) }
    token = si_env('DESKTOP_STARTUP_ID')
    if token.len() > 0 { return (true, token) }
    return (false, '')
}
