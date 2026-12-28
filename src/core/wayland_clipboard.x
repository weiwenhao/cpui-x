#!target linux
mod core

import allocator as ac
import libc

// The clipboard for text on Wayland (wl_data_device): a program offers what it copied in some types, and sends it through a
// pipe to who asks. What it copied goes with it when it ends, unless a clipboard manager took it, as for all programs.

// The types of a text, best first: ALLOWED_MIME_TYPES of smithay-clipboard, which winit programs use.
const WL_TEXT_TYPES = 3
const WL_TEXT_UTF8 = 'text/plain;charset=utf-8'
const WL_TEXT_X11 = 'UTF8_STRING'
const WL_TEXT_PLAIN = 'text/plain'
// How long the other program may take for its next part, before it counts as hanging.
const WL_CLIPBOARD_MS = 1000

// Something offered, by a copy or a drag; `best` is the index of its best text type, WL_TEXT_TYPES for no text.
type wl_offer_t = struct {
    u32 id
    int best
}

u32 g_wl_data_manager = 0
u32 g_wl_data_device = 0
[wl_offer_t; 4] g_wl_offers = []
// The offer of the clipboard, 0 when it is empty or not told; told only while a window has the keyboard.
u32 g_wl_selection = 0
u32 g_wl_drag = 0
// What this program copied last, while it has the clipboard.
u32 g_wl_source = 0
string g_wl_copied = ''

#linkid pipe2
fn wl_c_pipe2(ptr<i32> fds, i32 flags):i32
#linkid signal
fn wl_c_signal(i32 signal, anyptr handler):anyptr

fn wl_text_type(int index):string {
    if index == 0 { return WL_TEXT_UTF8 }
    if index == 1 { return WL_TEXT_X11 }
    return WL_TEXT_PLAIN
}

fn wl_clipboard_start():void {
    if g_wl_data_manager == 0 || g_wl_seat == 0 { return }
    g_wl_data_device = wl_new_id()
    wl_call2(g_wl_data_manager, 1, g_wl_data_device, g_wl_seat)
}

fn wl_offer_at(u32 id):ptr<wl_offer_t> {
    var i = 0
    for i < 4 {
        if g_wl_offers[i].id == id { return &g_wl_offers[i] }
        i += 1
    }
    return null
}

fn wl_offer_drop(u32 id):void {
    if id == 0 { return }
    var offer = wl_offer_at(id)
    if offer == null { return }
    wl_call(id, 2)
    *offer = wl_offer_t{}
}

fn wl_data_event(int opcode, int at):void {
    if opcode == 0 {
        // An offer comes with its types, and then what it is for.
        var free = wl_offer_at(0)
        if free != null { *free = wl_offer_t{id: wl_word(at), best: WL_TEXT_TYPES} }
    } else if opcode == 1 {
        // Drops are not taken: the offer is only kept to be given back.
        g_wl_drag = wl_word(at + 16)
    } else if opcode == 2 {
        wl_offer_drop(g_wl_drag)
        g_wl_drag = 0
    } else if opcode == 5 {
        if g_wl_selection != wl_word(at) { wl_offer_drop(g_wl_selection) }
        g_wl_selection = wl_word(at)
    }
}

fn wl_offer_event(ptr<wl_offer_t> offer, int opcode, int at):void {
    if opcode != 0 { return }
    var i = 0
    for i < offer.best {
        if wl_is(at, wl_text_type(i)) { offer.best = i }
        i += 1
    }
}

fn wl_source_event(int opcode, int at):void {
    if opcode == 1 {
        var fd = wl_take_fd()
        if fd < 0 { return }
        wl_write_all(fd, g_wl_copied)
        libc.close(fd)
    } else if opcode == 2 {
        // Another program copied something.
        wl_source_drop()
    }
}

fn wl_source_drop():void {
    wl_call(g_wl_source, 1)
    // Its message with a file is send.
    wl_zombie_add(g_wl_source, 1)
    g_wl_source = 0
    g_wl_copied.deinit()
    g_wl_copied = ''
}

// Writes `text` to a pipe. The reader may close it before the end, which would end this program (SIGPIPE).
fn wl_write_all(i32 fd, string text):void {
    // F_SETFL, O_NONBLOCK; SIGPIPE, SIG_IGN
    var nonblock = 2048
    var ignore = 1
    libc.fcntl(fd, 4, nonblock as anyptr)
    var before = wl_c_signal(13, ignore as anyptr)
    var at = 0
    for at < text.len() {
        var part = libc.write(fd, (text.ref() as int + at) as anyptr, (text.len() - at) as u64)
        if part > 0 {
            at += part as int
        } else {
            // POLLOUT; POLLERR says that the reader has closed the pipe.
            var p = wl_pollfd_t{fd: fd, events: 4}
            if wl_c_poll(&p as anyptr, 1, WL_CLIPBOARD_MS as i32) <= 0 || (p.revents & 8) != 0 { break }
        }
    }
    wl_c_signal(13, before)
}

fn wl_clipboard_read():(bool, string) {
    if g_wl_source != 0 { return (true, string.alloc(&ac.heap, g_wl_copied.ref(), g_wl_copied.len())) }
    if g_wl_selection == 0 { return (false, '') }
    var offer = wl_offer_at(g_wl_selection)
    if offer == null || offer.best == WL_TEXT_TYPES { return (false, '') }
    [i32; 2] ends = []
    // O_CLOEXEC
    if wl_c_pipe2(&ends[0], 524288) != 0 { return (false, '') }
    wl_flush()
    wl_begin(offer.id, 1, 64)
    wl_put_string(wl_text_type(offer.best))
    wl_end()
    wl_send(ends[1])
    libc.close(ends[1])
    var bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    [u8; 4096] part = []
    var whole = false
    for true {
        var p = wl_pollfd_t{fd: ends[0], events: 1}
        if wl_c_poll(&p as anyptr, 1, WL_CLIPBOARD_MS as i32) <= 0 { break }
        var got = libc.read(ends[0], &part[0] as anyptr, 4096) as int
        if got <= 0 {
            whole = got == 0
            break
        }
        var i = 0
        for i < got {
            // Lines end as here, whatever the other program ends them with (smithay-clipboard normalize_to_lf).
            if part[i] == 10 && bytes.len() > 0 && bytes[bytes.len() - 1] == 13 { bytes[bytes.len() - 1] = 10 } else { bytes.push(part[i]) }
            i += 1
        }
    }
    libc.close(ends[0])
    var text = ''
    if whole && bytes.len() > 0 { text = string.alloc(&ac.heap, &bytes[0] as anyptr, bytes.len()) }
    bytes.deinit()
    return (whole, text)
}

fn wl_clipboard_write(string text):bool {
    if g_wl_data_device == 0 { return false }
    if g_wl_source != 0 { wl_source_drop() }
    g_wl_copied = string.alloc(&ac.heap, text.ref(), text.len())
    g_wl_source = wl_new_id()
    wl_call1(g_wl_data_manager, 0, g_wl_source)
    var i = 0
    for i < WL_TEXT_TYPES {
        wl_call_string(g_wl_source, 0, wl_text_type(i))
        i += 1
    }
    wl_call2(g_wl_data_device, 1, g_wl_source, g_wl_input_serial)
    wl_flush()
    return true
}
