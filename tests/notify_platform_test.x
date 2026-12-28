import cpui.notify as notify
import cpui.core as core
import cpui.testkit as tk
import libc
import allocator as ac

// Ports of cpui-notify's src/tests.rs, src/shared/tests.rs and src/platform/apple/tests.rs.
//
// notifications_can_be_shared_between_threads is Rust's compile-time Send + Sync check; nax has
// no such bound, so it is not ported.

#linkid pthread_create
fn t_pthread_create(anyptr thread, anyptr attr, anyptr start, anyptr arg):i32

#linkid pthread_join
fn t_pthread_join(u64 thread, anyptr result):i32

int g_wakes = 0

// `a`, a NUL, then `b`.
fn with_nul(string a, string b):string {
    var out = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < a.len() {
        out.push(a[i])
        i += 1
    }
    out.push(0 as u8)
    i = 0
    for i < b.len() {
        out.push(b[i])
        i += 1
    }
    return string.alloc(&ac.heap, &out[0] as anyptr, out.len())
}

fn count_wake():void {
    g_wakes += 1
}

fn counted():notify.notify_shared_t {
    g_wakes = 0
    var shared = notify.notify_shared_new()
    shared.waker = core.waker_new(count_wake)
    return shared
}

// src/tests.rs
fn a_notification_starts_with_its_title_alone() {
    var n = notify.notification_new('Approval needed')
    tk.check(n.title == 'Approval needed' && !n.has_body && !n.show_in_front && !n.silent, 'a notification starts with its title alone')
    var m = n.with_body('Run it?').with_show_in_front(true).with_silent(true)
    tk.check(m.has_body && m.body == 'Run it?' && m.show_in_front && m.silent, 'a notification takes a body, in front and silent')
}

// src/tests.rs: outside an app bundle, as under a test, the center is not touched.
fn macos_requires_an_app_bundle() {
    var (n, error) = notify.notifications_new('Tests', core.waker_none())
    tk.check(error.kind == notify.NOTIFY_ERROR_NOT_BUNDLED, 'macos requires an app bundle')
}

// shared/tests.rs
fn clicks_are_taken_once_in_order() {
    var shared = counted()
    tk.check(shared.take_clicks().len() == 0, 'clicks: none at first')
    shared.click('a')
    shared.click('b')
    shared.click('a')
    tk.check(g_wakes == 3, 'clicks: each wakes')
    var clicks = shared.take_clicks()
    tk.check(clicks.len() == 3 && clicks[0] == 'a' && clicks[1] == 'b' && clicks[2] == 'a', 'clicks are taken in order')
    tk.check(shared.take_clicks().len() == 0, 'clicks are taken once')
}

fn clicker(anyptr key):anyptr {
    notify.nm_click(key)
    return 0 as anyptr
}

// shared/tests.rs: here the system's threads record clicks, which the application's thread takes
// up (notify_backend_poll).
fn clicks_from_other_threads_arrive() {
    var shared = counted()
    [u64; 4] threads = []
    [u64; 4] keys = []
    keys[0] = notify.nm_ns_string('task-0') as u64
    keys[1] = notify.nm_ns_string('task-1') as u64
    keys[2] = notify.nm_ns_string('task-2') as u64
    keys[3] = notify.nm_ns_string('task-3') as u64
    var i = 0
    for i < 4 {
        t_pthread_create(&threads[i] as anyptr, 0 as anyptr, libc.to_cfn(clicker as anyptr), keys[i] as anyptr)
        i += 1
    }
    i = 0
    for i < 4 {
        t_pthread_join(threads[i], 0 as anyptr)
        i += 1
    }
    notify.notify_backend_poll(&shared)
    var clicks = shared.take_clicks()
    var seen = 0
    i = 0
    for i < clicks.len() {
        if clicks[i] == 'task-0' { seen |= 1 }
        if clicks[i] == 'task-1' { seen |= 2 }
        if clicks[i] == 'task-2' { seen |= 4 }
        if clicks[i] == 'task-3' { seen |= 8 }
        i += 1
    }
    tk.check(clicks.len() == 4 && seen == 15, 'clicks from other threads arrive')
    tk.check(g_wakes == 4, 'clicks from other threads: each wakes')
}

fn a_permission_change_requests_one_frame() {
    var shared = counted()
    tk.check(shared.permission() == notify.PERMISSION_GRANTED, 'permission: starts granted')
    shared.set_permission(notify.PERMISSION_GRANTED)
    tk.check(g_wakes == 0, 'permission: the same, no frame')
    shared.set_permission(notify.PERMISSION_UNDETERMINED)
    shared.set_permission(notify.PERMISSION_UNDETERMINED)
    tk.check(g_wakes == 1, 'permission: a change requests one frame')
    shared.set_permission(notify.PERMISSION_DENIED)
    tk.check(shared.permission() == notify.PERMISSION_DENIED, 'permission: denied')
    tk.check(g_wakes == 2, 'permission: a second change, a second frame')
}

// platform/apple/tests.rs
fn the_delegate_answers_the_center() {
    var delegate = notify.nm_delegate_new()
    tk.check(delegate != (0 as anyptr), 'delegate: made')
    tk.check(notify.nm_responds(delegate, 'userNotificationCenter:willPresentNotification:withCompletionHandler:'), 'the delegate answers willPresent')
    tk.check(notify.nm_responds(delegate, 'userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:'), 'the delegate answers didReceive')
}

fn a_request_carries_the_key_exactly() {
    var key = with_nul('task', '42\n')
    var request = notify.nm_request(key, notify.notification_new('Title').with_body('Body'))
    tk.check(request != (0 as anyptr), 'request: made')
    tk.check(notify.nm_request_key(request) == key, 'a request carries the key exactly')
}

fn strings_round_trip_through_foundation() {
    // Keys come back exactly, including after a NUL.
    var texts = vec<string>.alloc(&ac.heap, '', 0)
    texts.push('审批 needed 😀')
    texts.push(with_nul('task', '42'))
    texts.push('\t\n\r')
    texts.push('')
    var i = 0
    for i < 4 {
        var ns = notify.nm_ns_string(texts[i])
        tk.check(ns != (0 as anyptr) && notify.nm_rust_string(ns) == texts[i], tk.cat('strings round trip: ', tk.itoa(i)))
        i += 1
    }
    tk.check(notify.nm_rust_string(0 as anyptr) == '', 'strings: nil is empty')
}

fn main() {
    a_notification_starts_with_its_title_alone()
    macos_requires_an_app_bundle()
    clicks_are_taken_once_in_order()
    clicks_from_other_threads_arrive()
    a_permission_change_requests_one_frame()
    the_delegate_answers_the_center()
    a_request_carries_the_key_exactly()
    strings_round_trip_through_foundation()
    tk.report('notify_platform')
}
