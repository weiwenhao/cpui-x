#!target darwin
mod desktop

import libc
import allocator as ac
import cpui.src.core

// Port of cpui-desktop/src/single_instance/platform/unix.rs on macOS: a lock file says who holds
// the name, and the instance listens on a Unix socket beside it, on a thread of its own. The
// thread is x code (no gc values, no safepoints): it reads each launch's message into malloc'd
// bytes, checks it is whole, answers ACK and queues it under the endpoint's lock; the
// application's thread makes the activations of it (single_instance_t.activations). The waker
// is called from that thread, as Rust's Mailbox does.

#linkid creat
fn si_creat(anyptr path, u16 mode):i32
#linkid flock
fn si_flock(i32 fd, i32 op):i32
#linkid close
fn si_close(i32 fd):i32
#linkid unlink
fn si_unlink(anyptr path):i32
#linkid socket
fn si_socket(i32 domain, i32 kind, i32 protocol):i32
#linkid bind
fn si_bind(i32 fd, anyptr addr, u32 len):i32
#linkid listen
fn si_listen(i32 fd, i32 backlog):i32
#linkid accept
fn si_accept(i32 fd, anyptr addr, anyptr len):i32
#linkid connect
fn si_connect(i32 fd, anyptr addr, u32 len):i32
#linkid read
fn si_read(i32 fd, anyptr buf, u64 len):i64
#linkid write
fn si_write(i32 fd, anyptr buf, u64 len):i64
#linkid setsockopt
fn si_setsockopt(i32 fd, i32 level, i32 name, anyptr value, u32 len):i32
#linkid geteuid
fn si_geteuid():u32
#linkid mkdir
fn si_mkdir(anyptr path, u16 mode):i32
#linkid lstat
fn si_lstat(anyptr path, anyptr buf):i32
#linkid getenv
fn si_getenv(anyptr name):anyptr
#linkid getcwd
fn si_getcwd(anyptr buf, u64 size):anyptr
#linkid strlen
fn si_strlen(anyptr s):u64
#linkid malloc
fn si_malloc(u64 size):anyptr
#linkid free
fn si_free(anyptr p):void
#linkid usleep
fn si_usleep(u32 micros):i32
#linkid __error
fn si_errno_at():anyptr
#linkid pthread_create
fn si_pthread_create(anyptr thread, anyptr attr, anyptr start, anyptr arg):i32
#linkid pthread_join
fn si_pthread_join(u64 thread, anyptr result):i32
#linkid os_unfair_lock_lock
fn si_lock(anyptr lock):void
#linkid os_unfair_lock_unlock
fn si_unlock(anyptr lock):void

const SI_LOCK_EX = 2
const SI_LOCK_NB = 4
const SI_EWOULDBLOCK = 35
const SI_ENOENT = 2
const SI_ECONNREFUSED = 61
const SI_EEXIST = 17
const SI_SOL_SOCKET = 65535
const SI_SO_SNDTIMEO = 4101
const SI_SO_RCVTIMEO = 4102
// Longest wait for the other side, in milliseconds (WAIT).
const SI_WAIT = 2000
const SI_QUEUE = 32

// What the serving thread shares with the application's thread.
type si_endpoint_t = struct {
    i32 listener
    i32 lock_fd
    u64 thread
    int closing
    u32 lock
    [u64; 32] bodies
    [u64; 32] lengths
    int count
    bool has_waker
    core.waker_t waker
}

// Endpoints of the instances held, by slot: each the element of a vec of one, never grown or
// freed while held, so it stays put.
[u64; 8] g_si_endpoints = []

fn si_errno():i32 {
    return *(si_errno_at() as ptr<i32>)
}

fn si_env(string name):string {
    var value = si_getenv(gs_cstr(name))
    if value == (0 as anyptr) { return '' }
    var n = si_strlen(value) as int
    if n == 0 { return '' }
    return string.alloc(&ac.heap, value, n)
}

// std::env::current_dir.
fn si_current_dir():string {
    [u8; 1024] buf = []
    var at = si_getcwd(&buf[0] as anyptr, 1024 as u64)
    if at == (0 as anyptr) { return '' }
    var n = si_strlen(at) as int
    if n == 0 { return '' }
    return string.alloc(&ac.heap, at, n)
}

fn si_join(string dir, string name):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer out.deinit()
    for var i = 0; i < dir.len(); i += 1 {
        out.push(dir[i])
    }
    if dir.len() > 0 && dir[dir.len() - 1] != (47 as u8) { out.push(47 as u8) }
    for var i = 0; i < name.len(); i += 1 {
        out.push(name[i])
    }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

fn si_cat(string a, string b):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer out.deinit()
    for var i = 0; i < a.len(); i += 1 {
        out.push(a[i])
    }
    for var i = 0; i < b.len(); i += 1 {
        out.push(b[i])
    }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

fn si_itoa(u32 v):string {
    if v == 0 { return '0' }
    var digits = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer digits.deinit()
    var n = v
    for n > 0 {
        digits.push((48 + (n % 10) as int) as u8)
        n = n / 10
    }
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    defer out.deinit()
    var i = digits.len() - 1
    for i >= 0 {
        out.push(digits[i])
        i -= 1
    }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

// is_private: a directory of the user's that no one else may enter. struct stat on macOS:
// st_mode (u16) at 4, st_uid (u32) at 16.
fn si_is_private(string path):bool {
    [u64; 32] st = []
    if si_lstat(gs_cstr(path), &st[0] as anyptr) != 0 { return false }
    var mode = *((&st[0] as anyptr as int + 4) as anyptr as ptr<u16>) as int
    var uid = *((&st[0] as anyptr as int + 16) as anyptr as ptr<u32>)
    return (mode & 0xF000) == 0x4000 && uid == si_geteuid() && (mode & 63) == 0
}

// directory: XDG_RUNTIME_DIR if it is the user's alone, else cpui-<uid> in the temporary
// directory, made private to the user.
fn si_directory():(bool, string) {
    var runtime = si_env('XDG_RUNTIME_DIR')
    if runtime.len() > 0 && runtime[0] == (47 as u8) && si_is_private(runtime) { return (true, runtime) }
    runtime.deinit()
    var temp = si_env('TMPDIR')
    if temp.len() == 0 { temp = '/tmp' }
    defer temp.deinit()
    var uid = si_itoa(si_geteuid())
    defer uid.deinit()
    var name = si_cat('cpui-', uid)
    defer name.deinit()
    var path = si_join(temp, name)
    if si_mkdir(gs_cstr(path), 448 as u16) != 0 && si_errno() != SI_EEXIST {
        path.deinit()
        return (false, 'cannot make the directory')
    }
    if !si_is_private(path) {
        defer path.deinit()
        return (false, si_cat(path, ' is not private to the user'))
    }
    return (true, path)
}

// paths: the lock file and the socket of `id`.
pub fn single_instance_paths(string id):(bool, string, string) {
    var name = single_instance_name(id, '')
    defer name.deinit()
    var (ok, dir) = si_directory()
    if !ok { return (false, dir, '') }
    defer dir.deinit()
    var lock = si_cat(name, '.lock')
    defer lock.deinit()
    var socket = si_cat(name, '.sock')
    defer socket.deinit()
    return (true, si_join(dir, lock), si_join(dir, socket))
}

// sockaddr_un: sun_len, sun_family (AF_UNIX), then the path; false if it does not fit.
fn si_address(string path, ptr<[u8; 106]> addr):bool {
    if path.len() >= 104 { return false }
    (*addr)[0] = 106 as u8
    (*addr)[1] = 1 as u8
    for var i = 0; i < path.len(); i += 1 {
        (*addr)[2 + i] = path[i]
    }
    (*addr)[2 + path.len()] = 0 as u8
    return true
}

fn si_timeouts(i32 fd):void {
    // struct timeval: seconds, then microseconds.
    [i64; 2] tv = [2, 0]
    si_setsockopt(fd, SI_SOL_SOCKET as i32, SI_SO_RCVTIMEO as i32, &tv[0] as anyptr, 16 as u32)
    si_setsockopt(fd, SI_SOL_SOCKET as i32, SI_SO_SNDTIMEO as i32, &tv[0] as anyptr, 16 as u32)
}

fn si_read_exact(i32 fd, anyptr buf, int len):bool {
    var got = 0
    for got < len {
        var n = si_read(fd, (buf as int + got) as anyptr, (len - got) as u64)
        if n <= 0 { return false }
        got += n as int
    }
    return true
}

fn si_write_all(i32 fd, anyptr buf, int len):bool {
    var sent = 0
    for sent < len {
        var n = si_write(fd, (buf as int + sent) as anyptr, (len - sent) as u64)
        if n <= 0 { return false }
        sent += n as int
    }
    return true
}

// receive: reads a launch's message; a whole one is queued and answered.
fn si_receive(ptr<si_endpoint_t> ep, i32 fd):void {
    si_timeouts(fd)
    [u8; 8] header = []
    if !si_read_exact(fd, &header[0] as anyptr, SI_HEADER) { return }
    var len = single_instance_body_len(&header[0] as anyptr)
    if len < 0 { return }
    var body = si_malloc((len + 1) as u64)
    if body == (0 as anyptr) { return }
    if !si_read_exact(fd, body, len) || !single_instance_body_whole(body, len) {
        si_free(body)
        return
    }
    var queued = false
    si_lock(&ep.lock as anyptr)
    if ep.count < SI_QUEUE {
        ep.bodies[ep.count] = body as u64
        ep.lengths[ep.count] = len as u64
        ep.count += 1
        queued = true
    }
    si_unlock(&ep.lock as anyptr)
    if !queued {
        si_free(body)
        return
    }
    [u8; 1] ack = [6]
    si_write_all(fd, &ack[0] as anyptr, 1)
    if ep.has_waker { ep.waker.wake() }
}

// serve: until the endpoint closes; out of descriptors or memory, it waits for some to come back.
fn si_serve(anyptr arg):anyptr {
    var ep = arg as ptr<si_endpoint_t>
    for true {
        var fd = si_accept(ep.listener, 0 as anyptr, 0 as anyptr)
        if ep.closing != 0 {
            if fd >= 0 { si_close(fd) }
            return 0 as anyptr
        }
        if fd < 0 {
            si_usleep(50000 as u32)
        } else {
            si_receive(ep, fd)
            si_close(fd)
        }
    }
    return 0 as anyptr
}

fn si_free_slot():int {
    for var slot = 0; slot < 8; slot += 1 {
        if g_si_endpoints[slot] == 0 { return slot }
    }
    return -1
}

// claim: the lock held means the name is ours; then a socket left by an instance that crashed is
// nobody's, and the endpoint listens on it.
fn si_claim(string id):si_acquired_t {
    var (ok, lock, socket) = single_instance_paths(id)
    if !ok { return si_failed(DESKTOP_ERROR_UNAVAILABLE, lock) }
    defer lock.deinit()
    // The instance keeps the path of its socket; without one it goes.
    var held = false
    defer { if !held { socket.deinit() } }
    var slot = si_free_slot()
    if slot < 0 { return si_failed(DESKTOP_ERROR_UNAVAILABLE, 'too many instances held') }
    var file = si_creat(gs_cstr(lock), 384 as u16)
    if file < 0 { return si_failed(DESKTOP_ERROR_UNAVAILABLE, 'cannot open the lock file') }
    if si_flock(file, (SI_LOCK_EX | SI_LOCK_NB) as i32) != 0 {
        var error = si_errno()
        si_close(file)
        if error == SI_EWOULDBLOCK { return si_acquired_t{kind: SI_TAKEN} }
        return si_failed(DESKTOP_ERROR_UNAVAILABLE, 'cannot lock the lock file')
    }
    si_unlink(gs_cstr(socket))
    [u8; 106] addr = []
    var listener = si_socket(1, 1, 0)
    if listener < 0 || !si_address(socket, &addr) || si_bind(listener, &addr[0] as anyptr, 106 as u32) != 0 || si_listen(listener, 16) != 0 {
        if listener >= 0 { si_close(listener) }
        si_close(file)
        return si_failed(DESKTOP_ERROR_UNAVAILABLE, 'cannot listen on the socket')
    }
    var keep = vec<si_endpoint_t>.alloc(&ac.heap, si_endpoint_t{waker: core.waker_none()}, 1)
    var ep = &keep[0]
    ep.listener = listener
    ep.lock_fd = file
    if si_pthread_create(&ep.thread as anyptr, 0 as anyptr, libc.to_cfn(si_serve as anyptr), ep as anyptr) != 0 {
        si_close(listener)
        si_close(file)
        si_unlink(gs_cstr(socket))
        keep.deinit()
        return si_failed(DESKTOP_ERROR_UNAVAILABLE, 'cannot start the thread')
    }
    g_si_endpoints[slot] = ep as anyptr as u64
    held = true
    return si_acquired_t{kind: SI_HELD, instance: single_instance_t{live: true, slot: slot, socket: socket}}
}

// forward: hands `message` to the instance; false when it is gone (nothing listens on its socket
// within WAIT), the error's kind -1 when there is none.
fn si_forward(string id, vec<u8> message):(bool, desktop_error_t) {
    var none = desktop_error_t{kind: -1}
    var (ok, lock, socket) = single_instance_paths(id)
    if !ok { return (false, desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: lock}) }
    defer lock.deinit()
    defer socket.deinit()
    [u8; 106] addr = []
    if !si_address(socket, &addr) { return (false, desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the socket path is too long'}) }
    var waited = 0
    var fd = -1 as i32
    for true {
        fd = si_socket(1, 1, 0)
        if fd < 0 { return (false, desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'cannot make a socket'}) }
        if si_connect(fd, &addr[0] as anyptr, 106 as u32) == 0 { break }
        var error = si_errno()
        si_close(fd)
        // The instance may hold the lock and not yet have bound the socket; if it never does, it
        // is gone.
        if error != SI_ENOENT && error != SI_ECONNREFUSED { return (false, desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'cannot connect'}) }
        if waited >= SI_WAIT { return (false, none) }
        si_usleep(20000 as u32)
        waited += 20
    }
    si_timeouts(fd)
    [u8; 1] answer = [0]
    var sent = si_write_all(fd, &message[0] as anyptr, message.len()) && si_read_exact(fd, &answer[0] as anyptr, 1)
    si_close(fd)
    if sent && answer[0] == (SI_ACK as u8) { return (true, none) }
    return (false, desktop_error_t{kind: DESKTOP_ERROR_UNREACHABLE})
}

fn si_endpoint(single_instance_t s):ptr<si_endpoint_t> {
    return g_si_endpoints[s.slot] as anyptr as ptr<si_endpoint_t>
}

// SingleInstance::wake_with: the waker called after each activation; the first one set stays.
pub fn single_instance_t.wake_with(*self, core.waker_t waker):void {
    if !self.live { return }
    var ep = si_endpoint(*self)
    si_lock(&ep.lock as anyptr)
    if !ep.has_waker {
        ep.waker = waker
        ep.has_waker = true
    }
    si_unlock(&ep.lock as anyptr)
}

// SingleInstance::activations: what later launches handed over since the last call, oldest first.
pub fn single_instance_t.activations(*self):vec<activation_t> {
    var out = vec<activation_t>.alloc(&ac.heap, activation_t{args: vec<string>.alloc(&ac.heap, '', 0)}, 0)
    if !self.live { return out }
    var ep = si_endpoint(*self)
    [u64; 32] bodies = []
    [u64; 32] lengths = []
    si_lock(&ep.lock as anyptr)
    var n = ep.count
    for var i = 0; i < n; i += 1 {
        bodies[i] = ep.bodies[i]
        lengths[i] = ep.lengths[i]
    }
    ep.count = 0
    si_unlock(&ep.lock as anyptr)
    for var i = 0; i < n; i += 1 {
        var (ok, activation) = single_instance_decode(bodies[i] as anyptr, lengths[i] as int)
        if ok { out.push(activation) }
        si_free(bodies[i] as anyptr)
    }
    return out
}

// Drop for Endpoint: the thread waits in accept, so a connection wakes it to see that it is to
// stop; then the socket goes, and closing the lock file lets the name go.
pub fn single_instance_t.drop(*self):void {
    if !self.live { return }
    self.live = false
    var ep = si_endpoint(*self)
    ep.closing = 1
    [u8; 106] addr = []
    if si_address(self.socket, &addr) {
        var fd = si_socket(1, 1, 0)
        if fd >= 0 {
            si_connect(fd, &addr[0] as anyptr, 106 as u32)
            si_close(fd)
        }
    }
    si_pthread_join(ep.thread, 0 as anyptr)
    si_unlink(gs_cstr(self.socket))
    si_close(ep.listener)
    si_close(ep.lock_fd)
    for var i = 0; i < ep.count; i += 1 {
        si_free(ep.bodies[i] as anyptr)
    }
    g_si_endpoints[self.slot] = 0
}
