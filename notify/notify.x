mod notify

import allocator as ac
import cpui.core as core

// Pure cpui-notify value types and shared callback state:
// Notification builder, Permission/Error values and Display text, plus the
// click/permission mailbox (single-threaded model of shared.rs).

pub const PERMISSION_GRANTED = 0
pub const PERMISSION_DENIED = 1
pub const PERMISSION_UNDETERMINED = 2

// No error: the call succeeded.
pub const NOTIFY_OK = -1
pub const NOTIFY_ERROR_UNSUPPORTED = 0
pub const NOTIFY_ERROR_NOT_BUNDLED = 1
pub const NOTIFY_ERROR_DENIED = 2
pub const NOTIFY_ERROR_UNAVAILABLE = 3
pub const NOTIFY_ERROR_SYSTEM = 4

pub fn notify_permission_encode(int permission):int {
    if permission == PERMISSION_GRANTED { return 0 }
    if permission == PERMISSION_DENIED { return 1 }
    return 2
}

pub fn notify_permission_decode(int value):int {
    if value == 0 { return PERMISSION_GRANTED }
    if value == 1 { return PERMISSION_DENIED }
    return PERMISSION_UNDETERMINED
}

pub fn notify_concat(string a, string b):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < a.len() {
        out.push(a[i])
        i += 1
    }
    i = 0
    for i < b.len() {
        out.push(b[i])
        i += 1
    }
    if out.len() == 0 {
        out.deinit()
        return ''
    }
    var text = string.alloc(&ac.heap, &out[0] as anyptr, out.len())
    out.deinit()
    return text
}

pub type notification_t = struct {
    string title
    bool has_body
    string body
    bool show_in_front
    bool silent
}

pub fn notification_new(string title):notification_t {
    return notification_t{title: title}
}

pub fn notification_t.with_body(self, string body):notification_t {
    var n = self
    n.has_body = true
    n.body = body
    return n
}

pub fn notification_t.with_show_in_front(self, bool show):notification_t {
    var n = self
    n.show_in_front = show
    return n
}

pub fn notification_t.with_silent(self, bool silent):notification_t {
    var n = self
    n.silent = silent
    return n
}

pub type notify_error_t = struct {
    int kind
    string message
}

pub fn notify_error_new(int kind, string message):notify_error_t {
    return notify_error_t{kind: kind, message: message}
}

pub fn notify_error_message(notify_error_t e):string {
    if e.kind == NOTIFY_ERROR_UNSUPPORTED { return 'notifications are not supported on this platform' }
    if e.kind == NOTIFY_ERROR_NOT_BUNDLED { return 'notifications need the application to run from an app bundle with a bundle identifier' }
    if e.kind == NOTIFY_ERROR_DENIED { return 'notifications are turned off for this application' }
    if e.kind == NOTIFY_ERROR_UNAVAILABLE { return notify_concat('the notification service is unavailable: ', e.message) }
    if e.kind == NOTIFY_ERROR_SYSTEM { return notify_concat('the notification service failed: ', e.message) }
    return ''
}

// Pure state shared by platform callbacks: clicked keys, permission and the
// waker count (the waker itself is a platform hook).
pub type notify_shared_t = struct {
    vec<string> clicks
    int encoded
    int wakes
    // shared.rs Shared::waker: requests a frame when there is news.
    core.waker_t waker
}

pub fn notify_shared_new():notify_shared_t {
    return notify_shared_t{
        clicks: vec<string>.alloc(&ac.heap, '', 0),
        encoded: PERMISSION_GRANTED,
        wakes: 0,
        waker: core.waker_none(),
    }
}

fn notify_shared_t.wake(*self):void {
    self.wakes += 1
    self.waker.wake()
}

pub fn notify_shared_t.click(*self, string key):void {
    self.clicks.push(key)
    self.wake()
}

pub fn notify_shared_t.take_clicks(*self):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    var i = 0
    for i < self.clicks.len() {
        out.push(self.clicks[i])
        i += 1
    }
    self.clicks = vec<string>.alloc(&ac.heap, '', 0)
    return out
}

pub fn notify_shared_t.permission(self):int {
    return notify_permission_decode(self.encoded)
}

pub fn notify_shared_t.set_permission(*self, int permission):void {
    var encoded = notify_permission_encode(permission)
    if self.encoded != encoded {
        self.encoded = encoded
        self.wake()
    }
}

// lib.rs Notifications: the system notification center of the application. Create one and keep
// it. The system's answers (clicks, a permission) are taken up on each call.
pub type notifications_t = struct {
    notify_shared_t shared
    bool live
}

// Notifications::new: connects to the system's notification service, calling `waker` whenever
// there is news for clicked or permission. The error's kind is NOTIFY_OK on success.
pub fn notifications_new(string app_name, core.waker_t waker):(notifications_t, notify_error_t) {
    var n = notifications_t{shared: notify_shared_new()}
    n.shared.waker = waker
    var error = notify_backend_new(app_name, &n.shared)
    n.live = error.kind == NOTIFY_OK
    return (n, error)
}

// Notifications::send: shows `notification` under `key`, replacing the one shown under the same
// key; NOTIFY_OK, or why it could not be shown.
pub fn notifications_t.send(*self, string key, notification_t notification):notify_error_t {
    notify_backend_poll(&self.shared)
    return notify_backend_send(&self.shared, key, notification)
}

// Notifications::remove: removes the notification shown under `key`; nothing if there is none.
pub fn notifications_t.remove(*self, string key):void {
    notify_backend_remove(key)
}

// Notifications::clear: removes all notifications of the application.
pub fn notifications_t.clear(*self):void {
    notify_backend_clear()
}

// Notifications::clicked: the keys of the notifications clicked since the last call, oldest first.
pub fn notifications_t.clicked(*self):vec<string> {
    notify_backend_poll(&self.shared)
    return self.shared.take_clicks()
}

// Notifications::permission: whether the application may show notifications.
pub fn notifications_t.permission(*self):int {
    notify_backend_poll(&self.shared)
    return self.shared.permission()
}

// Notifications::request_permission: asks the user if they have not been asked (macOS); the
// answer arrives later through the waker and permission.
pub fn notifications_t.request_permission(*self):void {
    notify_backend_request_permission(&self.shared)
}

// Drop for Backend: stops reporting clicks; notifications shown stay.
pub fn notifications_t.drop(*self):void {
    if self.live { notify_backend_drop() }
    self.live = false
}
