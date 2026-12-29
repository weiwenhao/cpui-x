#!target linux
mod core

import allocator as ac
import libc

// The Wayland protocol over its socket, without libwayland: programs are linked statically and load no library. A message
// is the object it is for, then its size and opcode, then its arguments, in 32-bit words; files go beside the bytes.

type wl_iovec_t = struct {
    anyptr base
    u64 len
}

// struct msghdr and struct cmsghdr with one file, as 64-bit Linux has them.
type wl_msghdr_t = struct {
    anyptr name
    u64 name_len
    anyptr iov
    u64 iov_len
    anyptr control
    u64 control_len
    u64 flags
}

type wl_control_t = struct {
    u64 len
    i32 level
    i32 kind
    [i32; 28] fds
}

type wl_pollfd_t = struct {
    i32 fd
    i16 events
    i16 revents
}

#linkid socket
fn wl_c_socket(i32 domain, i32 kind, i32 protocol):i32
#linkid connect
fn wl_c_connect(i32 fd, anyptr addr, u32 len):i32
#linkid sendmsg
fn wl_c_sendmsg(i32 fd, anyptr msg, i32 flags):i64
#linkid recvmsg
fn wl_c_recvmsg(i32 fd, anyptr msg, i32 flags):i64
#linkid poll
fn wl_c_poll(anyptr fds, u64 count, i32 timeout):i32
#linkid mmap
fn wl_c_mmap(anyptr addr, u64 len, i32 prot, i32 flags, i32 fd, i64 off):anyptr
#linkid munmap
fn wl_c_munmap(anyptr addr, u64 len):i32
#linkid memfd_create
fn wl_c_memfd_create(anyptr name, u32 flags):i32

const WL_BUF = 16384
// The longest string sent: libwayland takes messages of 4096 bytes.
const WL_STRING = 4000
// SOCK_STREAM | SOCK_CLOEXEC
const WL_SOCK_KIND = 524289
// MSG_NOSIGNAL and MSG_CMSG_CLOEXEC
const WL_NOSIGNAL = 16384
const WL_CLOEXEC = 1073741824

i32 g_wl_fd = -1
type wl_bytes_t = struct { [u8; 16384] at = [] }

// Both are made when the program connects: a program without a window does not carry them.
ptr<wl_bytes_t> g_wl_out = null
int g_wl_out_len = 0
int g_wl_out_at = 0
ptr<wl_bytes_t> g_wl_in = null
int g_wl_in_len = 0
[i32; 28] g_wl_fds = []
int g_wl_fds_len = 0
u32 g_wl_next_id = 2
[u32; 64] g_wl_free_ids = []
int g_wl_free_len = 0

// An object this program has destroyed while a message with a file, `opcode`, may be on its way to it: wl_map's zombies in
// libwayland. It is one until the compositor says that the number is free.
type wl_zombie_t = struct {
    u32 id
    int opcode
}

vec<wl_zombie_t> g_wl_zombies = []

// $WAYLAND_DISPLAY in $XDG_RUNTIME_DIR, or a whole path. Without the variable there is no display to connect to.
fn wl_connect():bool {
    var name = libc.getenv('WAYLAND_DISPLAY'.to_cstr())
    if name == null { return false }
    // struct sockaddr_un: the family (AF_UNIX), then the path.
    [u8; 110] addr = []
    addr[0] = 1
    var len = 2
    var first = *(name as anyptr as ptr<u8>)
    if first != 47 {
        var dir = libc.getenv('XDG_RUNTIME_DIR'.to_cstr())
        if dir == null { return false }
        var n = libc.strlen(dir) as int
        if n > 80 { return false }
        libc.memmove(&addr[len] as anyptr, dir as anyptr, n as u64)
        len += n
        addr[len] = 47
        len += 1
    }
    var m = libc.strlen(name) as int
    if m == 0 || len + m > 108 { return false }
    libc.memmove(&addr[len] as anyptr, name as anyptr, m as u64)
    var fd = wl_c_socket(1, WL_SOCK_KIND as i32, 0)
    if fd < 0 { return false }
    if wl_c_connect(fd, &addr[0] as anyptr, 110) != 0 {
        libc.close(fd)
        return false
    }
    g_wl_out = ac.new(wl_bytes_t{})
    g_wl_in = ac.new(wl_bytes_t{})
    g_wl_zombies = vec<wl_zombie_t>.alloc(&ac.heap, wl_zombie_t{}, 0)
    g_wl_fd = fd
    return true
}

// The compositor closed the connection, or can not be understood.
fn wl_lost():void {
    wl_fail('lost the connection to the Wayland compositor')
}

// Sends what is written, with a file beside it if `file` is one.
fn wl_send(i32 file):void {
    var at = 0
    for g_wl_fd >= 0 && at < g_wl_out_len {
        var iov = wl_iovec_t{base: &g_wl_out.at[at] as anyptr, len: (g_wl_out_len - at) as u64}
        var msg = wl_msghdr_t{iov: &iov as anyptr, iov_len: 1}
        var control = wl_control_t{len: 20, level: 1, kind: 1}
        if file >= 0 {
            control.fds[0] = file
            msg.control = &control as anyptr
            msg.control_len = 24
        }
        var sent = wl_c_sendmsg(g_wl_fd, &msg as anyptr, WL_NOSIGNAL as i32)
        if sent <= 0 {
            wl_lost()
            return
        }
        at += sent as int
        file = -1
    }
    g_wl_out_len = 0
}

fn wl_flush():void { wl_send(-1) }

fn wl_new_id():u32 {
    if g_wl_free_len > 0 {
        g_wl_free_len -= 1
        return g_wl_free_ids[g_wl_free_len]
    }
    g_wl_next_id += 1
    return g_wl_next_id - 1
}

// wl_display.delete_id: the number may be used again.
fn wl_id_free(u32 id):void {
    var zombie = wl_zombie_at(id)
    if zombie >= 0 { g_wl_zombies[zombie] = wl_zombie_t{} }
    if g_wl_free_len == 64 { return }
    g_wl_free_ids[g_wl_free_len] = id
    g_wl_free_len += 1
}

fn wl_zombie_at(u32 id):int {
    for var i = 0; i < g_wl_zombies.len(); i += 1 {
        if g_wl_zombies[i].id == id { return i }
    }
    return -1
}

fn wl_zombie_add(u32 id, int opcode):void {
    var free = wl_zombie_at(0)
    if free < 0 {
        g_wl_zombies.push(wl_zombie_t{})
        free = g_wl_zombies.len() - 1
    }
    g_wl_zombies[free] = wl_zombie_t{id: id, opcode: opcode}
}

// The file of a message to a zombie is taken and closed, or the next message with a file would get it.
fn wl_zombie_event(u32 id, int opcode):void {
    var zombie = wl_zombie_at(id)
    if zombie < 0 || g_wl_zombies[zombie].opcode != opcode { return }
    var fd = wl_take_fd()
    if fd >= 0 { libc.close(fd) }
}

fn wl_put(u32 v):void {
    *(&g_wl_out.at[g_wl_out_len] as anyptr as ptr<u32>) = v
    g_wl_out_len += 4
}

fn wl_put_string(string s):void {
    var n = s.len()
    if n > WL_STRING { n = WL_STRING }
    wl_put((n + 1) as u32)
    var i = 0
    for i < (n + 4) / 4 * 4 {
        if i < n { g_wl_out.at[g_wl_out_len + i] = s[i] } else { g_wl_out.at[g_wl_out_len + i] = 0 }
        i += 1
    }
    g_wl_out_len += i
}

fn wl_begin(u32 object, int opcode, int room):void {
    if g_wl_out_len + room + 64 > WL_BUF { wl_flush() }
    g_wl_out_at = g_wl_out_len
    wl_put(object)
    wl_put(opcode as u32)
}

fn wl_end():void {
    var size = (g_wl_out_len - g_wl_out_at) as u32
    var head = &g_wl_out.at[g_wl_out_at + 4] as anyptr as ptr<u32>
    *head = *head | (size << 16)
}

fn wl_call(u32 object, int opcode):void {
    wl_begin(object, opcode, 0)
    wl_end()
}

fn wl_call1(u32 object, int opcode, u32 a):void {
    wl_begin(object, opcode, 0)
    wl_put(a)
    wl_end()
}

fn wl_call2(u32 object, int opcode, u32 a, u32 b):void {
    wl_begin(object, opcode, 0)
    wl_put(a)
    wl_put(b)
    wl_end()
}

fn wl_call4(u32 object, int opcode, u32 a, u32 b, u32 c, u32 d):void {
    wl_begin(object, opcode, 0)
    wl_put(a)
    wl_put(b)
    wl_put(c)
    wl_put(d)
    wl_end()
}

fn wl_call_string(u32 object, int opcode, string s):void {
    wl_begin(object, opcode, WL_STRING)
    wl_put_string(s)
    wl_end()
}

fn wl_word(int at):u32 { return *(&g_wl_in.at[at] as anyptr as ptr<u32>) }

// Waits for the compositor, for the answers of open file dialogs, which are read here, and for the file `beside`, if it is one:
// whether the first and the last have something to read.
fn wl_wait_readable(int timeout_ms, i32 beside):(bool, bool) {
    if g_wl_fd < 0 { return (false, false) }
    [wl_pollfd_t; 11] p = []
    p[9] = wl_pollfd_t{fd: beside, events: 1}
    p[10] = wl_pollfd_t{fd: g_desktop_bus.fd, events: 1}
    p[0] = wl_pollfd_t{fd: g_wl_fd, events: 1}
    for i in 0..WL_WINDOWS {
        // poll goes past those without a file.
        p[i + 1] = wl_pollfd_t{fd: -1, events: 1}
        var d = g_wl_windows[i].dialog
        if d != null { p[i + 1].fd = d.bus.fd }
    }
    if wl_c_poll(&p[0] as anyptr, 11, timeout_ms as i32) <= 0 { return (false, false) }
    for i in 0..WL_WINDOWS {
        if p[i + 1].revents != 0 { portal_dialog_read(i) }
    }
    if p[10].revents != 0 { desktop_settings_take() }
    return (p[0].revents != 0, p[9].revents != 0)
}

// Reads once what has come, waiting at most `timeout_ms`; whether something had.
fn wl_read(int timeout_ms):bool {
    wl_flush()
    return wl_wait_readable(timeout_ms, -1)[0] && wl_take()
}

// As wl_read, waiting for the file `beside` too; whether that has something to read.
fn wl_read_beside(int timeout_ms, i32 beside):bool {
    wl_flush()
    var (ours, other) = wl_wait_readable(timeout_ms, beside)
    if ours { wl_take() }
    return other
}

// Takes what has come and hands each whole message to wl_event.
fn wl_take():bool {
    var iov = wl_iovec_t{base: &g_wl_in.at[g_wl_in_len] as anyptr, len: (WL_BUF - g_wl_in_len) as u64}
    var control = wl_control_t{}
    var msg = wl_msghdr_t{iov: &iov as anyptr, iov_len: 1, control: &control as anyptr, control_len: 128}
    var got = wl_c_recvmsg(g_wl_fd, &msg as anyptr, WL_CLOEXEC as i32)
    if got <= 0 {
        wl_lost()
        return false
    }
    if (msg.control_len & 0xFFFFFFFF) >= 20 && control.level == 1 && control.kind == 1 {
        var n = ((control.len & 0xFFFFFFFF) as int - 16) / 4
        for var i = 0; i < n && g_wl_fds_len < 28; i += 1 {
            g_wl_fds[g_wl_fds_len] = control.fds[i]
            g_wl_fds_len += 1
        }
    }
    g_wl_in_len += got as int
    var at = 0
    for g_wl_in_len - at >= 8 {
        var head = wl_word(at + 4)
        var size = (head >> 16) as int
        if size < 8 {
            wl_lost()
            return false
        }
        if g_wl_in_len - at < size { break }
        wl_event(wl_word(at), (head & 0xFFFF) as int, at + 8, size - 8)
        at += size
    }
    g_wl_in_len -= at
    if at > 0 && g_wl_in_len > 0 { libc.memmove(&g_wl_in.at[0] as anyptr, &g_wl_in.at[at] as anyptr, g_wl_in_len as u64) }
    return true
}

// The file that came with the message being read.
fn wl_take_fd():i32 {
    if g_wl_fds_len == 0 { return -1 }
    var fd = g_wl_fds[0]
    g_wl_fds_len -= 1
    for var i = 0; i < g_wl_fds_len; i += 1 {
        g_wl_fds[i] = g_wl_fds[i + 1]
    }
    return fd
}

// Shared memory of `size` bytes: its file and where it is.
fn wl_shared(int size):(i32, anyptr) {
    var fd = wl_c_memfd_create('cpui'.to_cstr() as anyptr, 1)
    if fd < 0 { return (-1 as i32, null) }
    var failed = -1
    var base = null as anyptr
    if libc.ftruncate(fd, size as i64) == 0 { base = wl_c_mmap(null, size as u64, 3, 1, fd, 0) }
    if base == null || base as int == failed {
        libc.close(fd)
        return (-1 as i32, null)
    }
    return (fd, base)
}
