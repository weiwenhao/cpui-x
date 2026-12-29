#!target linux
mod core

import allocator as ac
import libc

// File dialogs on Linux: the file chooser of the desktop portal, which the desktop draws and sandboxes such as Flatpak allow, as
// CPUI's platform/linux/file_dialog.rs. Without a portal there is no dialog. The answer comes while the program waits for the
// compositor: wl_wait_readable waits for both.

// The token of the portal's request; each dialog has a connection of its own.
const PORTAL_TOKEN = 'cpui'
const PORTAL_MATCH = 2
const PORTAL_CALL = 3

type portal_dialog_t = struct {
    u64 request
    dbus_t bus
    // The window as other programs know it (xdg-foreign), so that the dialog stands over it.
    u32 exported
    string handle
    // The call, made once the bus has named this connection.
    string member
    vec<u8> body
    // Where the answer comes from: the request, and the portal's own name, known from its reply. Another program could send a
    // signal with paths of its choosing.
    string path
    string portal
    vec<string> paths
}

fn portal_dialog_t.deinit(*self):void {
    self.bus.deinit()
    if self.exported != 0 { wl_call(self.exported, 0) }
    self.handle.deinit()
    self.body.deinit()
    self.path.deinit()
    self.portal.deinit()
    for i in 0..self.paths.len() { self.paths[i].deinit() }
    self.paths.deinit()
}

// Shows `dialog` over the window `i`; its answer comes as an event.
fn portal_dialog_show(int i, u64 request, file_dialog_t dialog):bool {
    var w = &g_wl_windows[i]
    portal_dialog_drop(w)
    w.dialog = ac.new(portal_dialog_t{request: request, bus: dbus_t{fd: -1}, handle: '', path: '', portal: '', paths: vec<string>.alloc(&ac.heap, '', 0)})
    var d = w.dialog
    if g_wl_exporter != 0 {
        d.exported = wl_new_id()
        wl_call2(g_wl_exporter, 1, d.exported, w.surface)
        for d.handle.len() == 0 { wl_read(-1) }
    }
    d.member = 'OpenFile'
    if dialog.kind == FILE_DIALOG_SAVE_FILE { d.member = 'SaveFile' }
    d.body = portal_dialog_options(dialog, d.handle)
    if d.bus.connect() && d.bus.send() { return true }
    portal_dialog_done(i, false)
    return false
}

// The arguments of the call: the parent window, the title and the options.
fn portal_dialog_options(file_dialog_t dialog, string handle):vec<u8> {
    var body = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var to = &body
    var parent = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    if handle.len() > 0 {
        push_text(&parent, 'wayland:')
        push_text(&parent, handle)
    }
    var parent_text = action_bytes_string(&parent)
    dbus_put_text(to, parent_text)
    parent_text.deinit()
    dbus_put_text(to, dialog.title)
    var options = dbus_array_begin(to, 8)
    dbus_put_entry(to, 'handle_token', 's')
    dbus_put_text(to, PORTAL_TOKEN)
    if dialog.kind == FILE_DIALOG_OPEN_FILES {
        dbus_put_entry(to, 'multiple', 'b')
        dbus_put_word(to, 1)
    }
    if dialog.kind == FILE_DIALOG_OPEN_FOLDER {
        dbus_put_entry(to, 'directory', 'b')
        dbus_put_word(to, 1)
    } else if dialog.filters.len() > 0 {
        // Each filter is a name and its patterns, here globs (0).
        dbus_put_entry(to, 'filters', 'a(sa(us))')
        var filters = dbus_array_begin(to, 8)
        for i in 0..dialog.filters.len() {
            var filter = &dialog.filters[i]
            dbus_align(to, 8)
            dbus_put_text(to, filter.name)
            var patterns = dbus_array_begin(to, 8)
            for k in 0..filter.extensions.len() {
                dbus_align(to, 8)
                dbus_put_word(to, 0)
                var glob = portal_glob(filter.extensions[k])
                dbus_put_text(to, glob)
                glob.deinit()
            }
            dbus_array_end(to, patterns, 8)
        }
        dbus_array_end(to, filters, 8)
    }
    if dialog.has_directory {
        // Bytes that end with a zero, so that any name works.
        dbus_put_entry(to, 'current_folder', 'ay')
        dbus_put_word(to, dialog.directory.len() + 1)
        push_text(to, dialog.directory)
        to.push(0)
    }
    if dialog.kind == FILE_DIALOG_SAVE_FILE && dialog.has_file_name {
        dbus_put_entry(to, 'current_name', 's')
        dbus_put_text(to, dialog.file_name)
    }
    dbus_array_end(to, options, 8)
    return body
}

// A pattern for the files ending in `.extension`, whatever their case, as on macOS: patterns are matched case for case.
fn portal_glob(string extension):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    push_text(&out, '*.')
    for i in 0..extension.len() {
        var c = extension[i]
        var lower = c | 32
        if lower >= 97 && lower <= 122 {
            out.push(91)
            out.push(lower)
            out.push(lower - 32)
            out.push(93)
        } else {
            out.push(c)
        }
    }
    return action_bytes_string(&out)
}

// The bus of the dialog of the window `i` has something to read.
fn portal_dialog_read(int i):void {
    var d = g_wl_windows[i].dialog
    var open = d.bus.read()
    var message = dbus_message_t{}
    for open && d.bus.next(&message) {
        if message.kind == DBUS_ERROR {
            open = false
        } else if message.reply_to == DBUS_HELLO {
            open = portal_dialog_call(d, &message.body)
        } else if message.reply_to == PORTAL_CALL {
            d.portal = message.sender
            message.sender = ''
        } else if message.kind == DBUS_SIGNAL && message.member == 'Response' && message.path == d.path && d.portal.len() > 0 && message.sender == d.portal {
            var answered = portal_dialog_answer(d, &message.body)
            message.deinit()
            portal_dialog_done(i, answered)
            return
        }
        message.deinit()
    }
    if !open || d.bus.bad { portal_dialog_done(i, false) }
}

// Hello's answer is the connection's name. The request's path is made of it and the token, and watched before the call.
fn portal_dialog_call(ptr<portal_dialog_t> d, ptr<dbus_reader_t> hello):bool {
    var name = hello.text()
    var path = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    push_text(&path, DBUS_PORTAL_PATH)
    push_text(&path, '/request/')
    // ':1.42' is 1_42.
    for i in 1..name.len() {
        var c = name[i]
        if c == 46 { c = 95 }
        path.push(c)
    }
    name.deinit()
    path.push(47)
    push_text(&path, PORTAL_TOKEN)
    d.path = action_bytes_string(&path)
    var text = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    push_text(&text, 'type=\'signal\',sender=\'org.freedesktop.portal.Desktop\',interface=\'org.freedesktop.portal.Request\',member=\'Response\',path=\'')
    push_text(&text, d.path)
    push_text(&text, '\'')
    var rule = action_bytes_string(&text)
    var body = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    dbus_put_text(&body, rule)
    d.bus.call(PORTAL_MATCH, DBUS_BUS, '/org/freedesktop/DBus', DBUS_BUS, 'AddMatch', 's', &body)
    rule.deinit()
    body.deinit()
    d.bus.call(PORTAL_CALL, DBUS_PORTAL, DBUS_PORTAL_PATH, 'org.freedesktop.portal.FileChooser', d.member, 'ssa{sv}', &d.body)
    return d.bus.send()
}

// Takes the chosen paths from the portal's answer, none if cancelled (1) or closed (2, which is also what Esc gives in GTK's dialog).
// False if it is not understood.
fn portal_dialog_answer(ptr<portal_dialog_t> d, ptr<dbus_reader_t> body):bool {
    if body.word() != 0 { return !body.bad }
    var end = body.array(8)
    for body.at < end && !body.bad {
        body.align(8)
        var key = body.text()
        var kind = body.signature()
        if key == 'uris' && kind == 'as' {
            var uris = body.array(4)
            for body.at < uris && !body.bad {
                var uri = body.text()
                portal_path_push(&d.paths, uri)
                uri.deinit()
            }
        } else {
            body.skip(kind)
        }
        key.deinit()
        kind.deinit()
    }
    return !body.bad
}

// The path of `file:///path`, or with a host before the path, its %XX made bytes.
fn portal_path_push(ptr<vec<string>> paths, string uri):void {
    var scheme = 'file://'
    for i in 0..scheme.len() {
        if i >= uri.len() || uri[i] != scheme[i] { return }
    }
    var at = scheme.len()
    for at < uri.len() && uri[at] != 47 { at += 1 }
    var path = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    for at < uri.len() {
        var c = uri[at]
        if c == 37 && at + 2 < uri.len() {
            c = (portal_hex(uri[at + 1]) * 16 + portal_hex(uri[at + 2])) as u8
            at += 2
        }
        path.push(c)
        at += 1
    }
    paths.push(action_bytes_string(&path))
}

fn portal_hex(u8 c):int {
    if c >= 97 { return c as int - 87 }
    if c >= 65 { return c as int - 55 }
    return c as int - 48
}

// The dialog closed, or could not be shown: its paths wait for platform_native_file_dialog_paths.
fn portal_dialog_done(int i, bool shown):void {
    var d = g_wl_windows[i].dialog
    var a = 0 as i32
    if shown { a = 1 }
    d.bus.deinit()
    wl_push(i, PLATFORM_NATIVE_EVENT_FILE_DIALOG, a, 0, d.request)
}

fn portal_dialog_drop(ptr<wl_window_t> w):void {
    if w.dialog == null { return }
    w.dialog.deinit()
    libc.free(w.dialog as anyptr)
    w.dialog = null
}

// The paths of the dialog that answered `request`, taken.
fn portal_dialog_paths(u64 request):vec<string> {
    var paths = vec<string>.alloc(&ac.heap, '', 0)
    for i in 0..WL_WINDOWS {
        var w = &g_wl_windows[i]
        if w.dialog != null && w.dialog.request == request {
            var chosen = w.dialog.paths
            w.dialog.paths = paths
            portal_dialog_drop(w)
            return chosen
        }
    }
    return paths
}
