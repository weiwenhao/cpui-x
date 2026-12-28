mod notify

import libc
import allocator as ac

// Port of cpui-notify/src/platform/apple.rs: UNUserNotificationCenter, with a delegate that
// reports clicks and decides whether a notification shows while the application is in front.
//
// The center needs an app bundle: without one, currentNotificationCenter raises an exception, so
// the bundle is checked first. Its completion handlers run on a queue of the system; they are
// blocks whose invoke functions are x code (no gc values, no safepoints), which only send
// messages and store words: into their own block, or under g_nm_lock into the click ring and the
// late permission answer. The application's thread takes those up (notify_backend_poll), as
// Rust's channels and Shared do.

#linkid dlopen
fn nm_dlopen(anyptr path, i32 mode):anyptr

#linkid dlsym
fn nm_dlsym(anyptr handle, anyptr name):anyptr

#linkid usleep
fn nm_usleep(u32 micros):i32

#linkid os_unfair_lock_lock
fn nm_lock(anyptr lock):void

#linkid os_unfair_lock_unlock
fn nm_unlock(anyptr lock):void

type nm_closure_t = struct {
    anyptr addr
    anyptr env
}

type nm_obj_fn_t = fn(anyptr, anyptr):anyptr
type nm_obj1_fn_t = fn(anyptr, anyptr, anyptr):anyptr
type nm_obj3_fn_t = fn(anyptr, anyptr, anyptr, anyptr, anyptr):anyptr
type nm_void1_fn_t = fn(anyptr, anyptr, anyptr):void
type nm_void2_fn_t = fn(anyptr, anyptr, anyptr, anyptr):void
type nm_i64_fn_t = fn(anyptr, anyptr):i64
type nm_bool1_fn_t = fn(anyptr, anyptr, anyptr):i32
type nm_init_bytes_fn_t = fn(anyptr, anyptr, anyptr, u64, u64):anyptr
type nm_obj_u64_fn_t = fn(anyptr, anyptr, u64):anyptr
type nm_u64_obj_fn_t = fn(anyptr, anyptr, u64, anyptr):void
type nm_class_fn_t = fn(anyptr):anyptr
type nm_alloc_class_fn_t = fn(anyptr, anyptr, u64):anyptr
type nm_add_method_fn_t = fn(anyptr, anyptr, anyptr, anyptr):i32
type nm_register_fn_t = fn(anyptr):void
type nm_block_u64_fn_t = fn(anyptr, u64):void
type nm_block_fn_t = fn(anyptr):void

const NM_UTF8 = 4
// UNAuthorizationOptions: sound and alert.
const NM_AUTHORIZE = 6
// UNNotificationPresentationOptions: sound, list and banner.
const NM_PRESENT = 26
// UNAuthorizationStatus values.
const NM_NOT_DETERMINED = 0
const NM_DENIED = 1
// UNErrorCodeNotificationsNotAllowed.
const NM_NOT_ALLOWED = 1
// Longest wait for the center to answer a query or accept a request, in milliseconds.
const NM_ANSWER = 2000
// How long sending waits for a permission request: a refusal without asking comes in
// milliseconds, while asking the user takes far longer.
const NM_REFUSAL = 500
// Block_layout flags: BLOCK_IS_GLOBAL, so that copying it gives it back.
const NM_BLOCK_IS_GLOBAL = 268435456
// Words of a block slot: isa, flags, invoke, descriptor, then done, two results and a request.
const NM_BLOCK_WORDS = 8
const NM_BLOCKS = 32
const NM_KEYS = 64

int g_nm_state = 0
u64 g_nm_msg = 0
u64 g_nm_get_class = 0
u64 g_nm_sel = 0
u64 g_nm_global_block = 0
// The delegate; 0 when there is none.
u64 g_nm_delegate = 0
// Selectors and objects the callbacks use, made on the application's thread.
u64 g_nm_sel_status = 0
u64 g_nm_sel_retain = 0
u64 g_nm_sel_release = 0
u64 g_nm_sel_code = 0
u64 g_nm_sel_request = 0
u64 g_nm_sel_identifier = 0
u64 g_nm_sel_equal = 0
u64 g_nm_sel_action = 0
u64 g_nm_sel_notification = 0
u64 g_nm_sel_add = 0
u64 g_nm_sel_current = 0
u64 g_nm_center_class = 0
u64 g_nm_default_action = 0

[u64; 256] g_nm_blocks = []
[u64; 2] g_nm_descriptor = []
int g_nm_next_block = 0
// The block that a granted permission request posts its request with, not waited for.
[u64; 8] g_nm_late_add = []

// Guards what follows, which the system's threads write.
u32 g_nm_lock = 0
// Keys (retained NSStrings) of notifications to show while the application is in front.
[u64; 64] g_nm_front = []
int g_nm_front_n = 0
// Keys (retained NSStrings) clicked, oldest first, not yet taken.
[u64; 64] g_nm_clicks = []
int g_nm_clicks_n = 0
// A permission the system's answers set, encoded; -1 when none came.
int g_nm_answer = -1

fn nm_cstr(string s):anyptr {
    var c = s.to_cstr()
    return c as anyptr
}

fn nm_init():bool {
    if g_nm_state == 1 { return true }
    if g_nm_state == -1 { return false }
    g_nm_state = -1
    nm_dlopen(nm_cstr('/System/Library/Frameworks/Foundation.framework/Foundation'), 2)
    nm_dlopen(nm_cstr('/System/Library/Frameworks/UserNotifications.framework/UserNotifications'), 2)
    var ms = nm_dlsym(-2 as anyptr, nm_cstr('objc_msgSend'))
    var gc = nm_dlsym(-2 as anyptr, nm_cstr('objc_getClass'))
    var sr = nm_dlsym(-2 as anyptr, nm_cstr('sel_registerName'))
    var gb = nm_dlsym(-2 as anyptr, nm_cstr('_NSConcreteGlobalBlock'))
    if ms == (0 as anyptr) || gc == (0 as anyptr) || sr == (0 as anyptr) || gb == (0 as anyptr) { return false }
    g_nm_msg = ms as u64
    g_nm_get_class = gc as u64
    g_nm_sel = sr as u64
    g_nm_global_block = gb as u64
    g_nm_state = 1
    g_nm_sel_status = nm_sel('authorizationStatus') as u64
    g_nm_sel_retain = nm_sel('retain') as u64
    g_nm_sel_release = nm_sel('release') as u64
    g_nm_sel_code = nm_sel('code') as u64
    g_nm_sel_request = nm_sel('request') as u64
    g_nm_sel_identifier = nm_sel('identifier') as u64
    g_nm_sel_equal = nm_sel('isEqualToString:') as u64
    g_nm_sel_action = nm_sel('actionIdentifier') as u64
    g_nm_sel_notification = nm_sel('notification') as u64
    g_nm_sel_add = nm_sel('addNotificationRequest:withCompletionHandler:') as u64
    g_nm_sel_current = nm_sel('currentNotificationCenter') as u64
    g_nm_center_class = nm_class('UNUserNotificationCenter') as u64
    // UNNotificationDefaultActionIdentifier: the user clicked the notification itself.
    g_nm_default_action = nm_ns_string('com.apple.UNNotificationDefaultActionIdentifier') as u64
    g_nm_descriptor[0] = 0
    g_nm_descriptor[1] = (NM_BLOCK_WORDS * 8) as u64
    return true
}

fn nm_class(string name):anyptr {
    var c = nm_closure_t{addr: g_nm_get_class as anyptr}
    var f = (&c as anyptr) as nm_class_fn_t
    return f(nm_cstr(name))
}

fn nm_sel(string name):anyptr {
    var c = nm_closure_t{addr: g_nm_sel as anyptr}
    var f = (&c as anyptr) as nm_class_fn_t
    return f(nm_cstr(name))
}

fn nm_obj(anyptr o, anyptr sel):anyptr {
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_obj_fn_t
    return f(o, sel)
}

fn nm_obj1(anyptr o, anyptr sel, anyptr a):anyptr {
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_obj1_fn_t
    return f(o, sel, a)
}

fn nm_void1(anyptr o, anyptr sel, anyptr a):void {
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_void1_fn_t
    f(o, sel, a)
}

fn nm_void2(anyptr o, anyptr sel, anyptr a, anyptr b):void {
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_void2_fn_t
    f(o, sel, a, b)
}

fn nm_i64(anyptr o, anyptr sel):i64 {
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_i64_fn_t
    return f(o, sel)
}

fn nm_bool1(anyptr o, anyptr sel, anyptr a):bool {
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_bool1_fn_t
    return (f(o, sel, a) & 0xff) != 0
}

fn nm_retain(anyptr o):anyptr {
    if o == (0 as anyptr) { return o }
    return nm_obj(o, g_nm_sel_retain as anyptr)
}

fn nm_release(anyptr o):void {
    if o == (0 as anyptr) { return }
    nm_obj(o, g_nm_sel_release as anyptr)
}

// ns_string: an NSString of the bytes of `text`, by length so that NULs stay; null on failure.
// Owned (+1).
pub fn nm_ns_string(string text):anyptr {
    if !nm_init() { return 0 as anyptr }
    var cls = nm_class('NSString')
    if cls == (0 as anyptr) { return 0 as anyptr }
    var alloc = nm_obj(cls, nm_sel('alloc'))
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_init_bytes_fn_t
    var bytes = 0 as anyptr
    if text.len() > 0 { bytes = text.ref() }
    return f(alloc, nm_sel('initWithBytes:length:encoding:'), bytes, text.len() as u64, NM_UTF8 as u64)
}

// rust_string: copies an NSString, read by length, not up to the first NUL, so that keys come
// back exactly as sent; null is empty.
pub fn nm_rust_string(anyptr ns):string {
    if ns == (0 as anyptr) || !nm_init() { return '' }
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_obj_u64_fn_t
    var data = f(ns, nm_sel('dataUsingEncoding:'), NM_UTF8 as u64)
    if data == (0 as anyptr) { return '' }
    var length = nm_i64(data, nm_sel('length'))
    var bytes = nm_obj(data, nm_sel('bytes'))
    if bytes == (0 as anyptr) || length <= 0 { return '' }
    return string.alloc(&ac.heap, bytes, length as int)
}

// The identifier of a UNNotification's request: the key, an NSString the notification owns.
fn nm_identifier(anyptr notification):anyptr {
    var request = nm_obj(notification, g_nm_sel_request as anyptr)
    if request == (0 as anyptr) { return 0 as anyptr }
    return nm_obj(request, g_nm_sel_identifier as anyptr)
}

fn nm_word(anyptr block, int i):u64 {
    return *((block as int + i * 8) as anyptr as ptr<u64>)
}

fn nm_put(anyptr block, int i, u64 value):void {
    *((block as int + i * 8) as anyptr as ptr<u64>) = value
}

// A global block whose invoke is `invoke`, in its own slot, with done and the results cleared.
fn nm_block_at(anyptr block, anyptr invoke):anyptr {
    nm_put(block, 0, g_nm_global_block)
    nm_put(block, 1, NM_BLOCK_IS_GLOBAL as u64)
    nm_put(block, 2, invoke as u64)
    nm_put(block, 3, &g_nm_descriptor[0] as anyptr as u64)
    nm_put(block, 4, 0 as u64)
    nm_put(block, 5, 0 as u64)
    nm_put(block, 6, 0 as u64)
    nm_put(block, 7, 0 as u64)
    return block
}

fn nm_block(anyptr invoke):anyptr {
    var slot = g_nm_next_block
    g_nm_next_block = (g_nm_next_block + 1) % NM_BLOCKS
    return nm_block_at(&g_nm_blocks[slot * NM_BLOCK_WORDS] as anyptr, invoke)
}

// Waits up to `ms` for the block's handler to have run; whether it did.
fn nm_wait(anyptr block, int ms):bool {
    var waited = 0
    for nm_word(block, 4) == 0 {
        if waited >= ms { return false }
        nm_usleep(1000 as u32)
        waited += 1
    }
    return true
}

// Records a permission the system answered, for the application's thread.
fn nm_answer(int permission):void {
    nm_lock(&g_nm_lock as anyptr)
    g_nm_answer = notify_permission_encode(permission)
    nm_unlock(&g_nm_lock as anyptr)
}

// The code and message of an NSError, released here.
fn nm_describe(anyptr error):(i64, string) {
    var code = nm_i64(error, nm_sel('code'))
    var message = nm_rust_string(nm_obj(error, nm_sel('localizedDescription')))
    nm_release(error)
    return (code, message)
}

// bundled: whether the program runs from an app bundle with an identifier.
fn nm_bundled():bool {
    var cls = nm_class('NSBundle')
    if cls == (0 as anyptr) { return false }
    var bundle = nm_obj(cls, nm_sel('mainBundle'))
    if bundle == (0 as anyptr) { return false }
    var id = nm_obj(bundle, nm_sel('bundleIdentifier'))
    var path = nm_rust_string(nm_obj(bundle, nm_sel('bundlePath')))
    if id == (0 as anyptr) || path.len() < 4 { return false }
    var n = path.len()
    // Ends with ".app".
    return path[n - 4] == (46 as u8) && path[n - 3] == (97 as u8) && path[n - 2] == (112 as u8) && path[n - 1] == (112 as u8)
}

// notification_center: called only after nm_bundled succeeded.
fn nm_center():anyptr {
    if g_nm_center_class == 0 { return 0 as anyptr }
    return nm_obj(g_nm_center_class as anyptr, g_nm_sel_current as anyptr)
}

// getNotificationSettings' handler: the authorization status, -1 without settings.
fn nm_settings_invoke(anyptr block, anyptr settings):void {
    i64 status = -1
    if settings != (0 as anyptr) { status = nm_i64(settings, g_nm_sel_status as anyptr) }
    nm_put(block, 5, status as u64)
    nm_put(block, 4, 1 as u64)
}

// permission: reads the authorization status; -1 if the center does not answer in time.
fn nm_permission(anyptr center):int {
    var block = nm_block(libc.to_cfn(nm_settings_invoke as anyptr))
    nm_void1(center, nm_sel('getNotificationSettingsWithCompletionHandler:'), block)
    if !nm_wait(block, NM_ANSWER) { return -1 }
    var status = nm_word(block, 5) as i64
    if status < 0 { return -1 }
    if status == NM_NOT_DETERMINED { return PERMISSION_UNDETERMINED }
    if status == NM_DENIED { return PERMISSION_DENIED }
    // Authorized, provisional or ephemeral.
    return PERMISSION_GRANTED
}

// addNotificationRequest's handler: the error, retained, if any. Not allowed means denied.
fn nm_add_invoke(anyptr block, anyptr error):void {
    if error != (0 as anyptr) {
        if nm_i64(error, g_nm_sel_code as anyptr) == NM_NOT_ALLOWED { nm_answer(PERMISSION_DENIED) }
        nm_put(block, 5, nm_retain(error) as u64)
    }
    nm_put(block, 4, 1 as u64)
}

// The add made from a permission answer: nothing waits for it, so its error is let go.
fn nm_late_add_invoke(anyptr block, anyptr error):void {
    if error != (0 as anyptr) && nm_i64(error, g_nm_sel_code as anyptr) == NM_NOT_ALLOWED {
        nm_answer(PERMISSION_DENIED)
    }
}

// add: posts `request`, waiting up to `ms` for the center to accept it.
fn nm_add(anyptr center, anyptr request, int ms):notify_error_t {
    var block = nm_block(libc.to_cfn(nm_add_invoke as anyptr))
    nm_void2(center, nm_sel('addNotificationRequest:withCompletionHandler:'), request, block)
    // Accepted, or not answered yet: a late failure is not reported.
    if !nm_wait(block, ms) { return notify_error_new(NOTIFY_OK, '') }
    var error = nm_word(block, 5) as anyptr
    if error == (0 as anyptr) { return notify_error_new(NOTIFY_OK, '') }
    var (code, message) = nm_describe(error)
    if code == NM_NOT_ALLOWED { return notify_error_new(NOTIFY_ERROR_DENIED, '') }
    return notify_error_new(NOTIFY_ERROR_SYSTEM, message)
}

// requestAuthorization's handler: granted and the error; a failure is no answer from the user,
// so the status stays as it was. Once granted, the request waiting for it is posted.
fn nm_authorize_invoke(anyptr block, i32 granted, anyptr error):void {
    var yes = (granted & 0xff) != 0
    if error == (0 as anyptr) {
        if yes { nm_answer(PERMISSION_GRANTED) } else { nm_answer(PERMISSION_DENIED) }
    } else {
        nm_put(block, 6, nm_retain(error) as u64)
    }
    var request = nm_word(block, 7) as anyptr
    if yes && request != (0 as anyptr) {
        var center = nm_center()
        // Not waiting: completion handlers may share one queue.
        if center != (0 as anyptr) {
            var late = nm_block_at(&g_nm_late_add[0] as anyptr, libc.to_cfn(nm_late_add_invoke as anyptr))
            nm_void2(center, g_nm_sel_add as anyptr, request, late)
        }
    }
    nm_release(request)
    if yes { nm_put(block, 5, 1 as u64) }
    nm_put(block, 4, 1 as u64)
}

// authorize: asks the user if they have not been asked, then posts `request` if allowed. Returns
// the answer if it comes within `ms`: the system refuses at once, without asking, for example an
// application that Launch Services does not know.
fn nm_authorize(anyptr center, anyptr request, int ms):notify_error_t {
    var block = nm_block(libc.to_cfn(nm_authorize_invoke as anyptr))
    nm_put(block, 7, nm_retain(request) as u64)
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_u64_obj_fn_t
    f(center, nm_sel('requestAuthorizationWithOptions:completionHandler:'), NM_AUTHORIZE as u64, block)
    // Allowed, or the user is being asked.
    if !nm_wait(block, ms) { return notify_error_new(NOTIFY_OK, '') }
    var error = nm_word(block, 6) as anyptr
    if error != (0 as anyptr) {
        var (failure, message) = nm_describe(error)
        return notify_error_new(NOTIFY_ERROR_SYSTEM, message)
    }
    if nm_word(block, 5) == 0 { return notify_error_new(NOTIFY_ERROR_DENIED, '') }
    return notify_error_new(NOTIFY_OK, '')
}

// request: an immediate notification with `key` as its identifier; null if it cannot be made.
pub fn nm_request(string key, notification_t notification):anyptr {
    if !nm_init() { return 0 as anyptr }
    var ns_key = nm_ns_string(key)
    var title = nm_ns_string(notification.title)
    if ns_key == (0 as anyptr) || title == (0 as anyptr) { return 0 as anyptr }
    var content_cls = nm_class('UNMutableNotificationContent')
    var request_cls = nm_class('UNNotificationRequest')
    if content_cls == (0 as anyptr) || request_cls == (0 as anyptr) { return 0 as anyptr }
    var content = nm_obj(content_cls, nm_sel('new'))
    if content == (0 as anyptr) { return 0 as anyptr }
    nm_void1(content, nm_sel('setTitle:'), title)
    if notification.has_body {
        var body = nm_ns_string(notification.body)
        if body != (0 as anyptr) {
            nm_void1(content, nm_sel('setBody:'), body)
            nm_release(body)
        }
    }
    if !notification.silent {
        var sound_cls = nm_class('UNNotificationSound')
        if sound_cls != (0 as anyptr) {
            nm_void1(content, nm_sel('setSound:'), nm_obj(sound_cls, nm_sel('defaultSound')))
        }
    }
    var c = nm_closure_t{addr: g_nm_msg as anyptr}
    var f = (&c as anyptr) as nm_obj3_fn_t
    var request = f(request_cls, nm_sel('requestWithIdentifier:content:trigger:'), ns_key, content, 0 as anyptr)
    nm_release(content)
    nm_release(title)
    nm_release(ns_key)
    return request
}

// The request's identifier, copied.
pub fn nm_request_key(anyptr request):string {
    if request == (0 as anyptr) { return '' }
    return nm_rust_string(nm_obj(request, nm_sel('identifier')))
}

// Whether `key` is among the keys to show in front; with g_nm_lock held.
fn nm_front_index(anyptr key):int {
    var i = 0
    for i < g_nm_front_n {
        if nm_bool1(g_nm_front[i] as anyptr, g_nm_sel_equal as anyptr, key) { return i }
        i += 1
    }
    return -1
}

// Drops `key` from the keys to show in front; with g_nm_lock held.
fn nm_front_remove(anyptr key):void {
    var i = nm_front_index(key)
    if i < 0 { return }
    nm_release(g_nm_front[i] as anyptr)
    var k = i
    for k + 1 < g_nm_front_n {
        g_nm_front[k] = g_nm_front[k + 1]
        k += 1
    }
    g_nm_front_n -= 1
}

fn nm_front_set(string key, bool show):void {
    var ns = nm_ns_string(key)
    if ns == (0 as anyptr) { return }
    nm_lock(&g_nm_lock as anyptr)
    nm_front_remove(ns)
    if show && g_nm_front_n < NM_KEYS {
        g_nm_front[g_nm_front_n] = ns as u64
        g_nm_front_n += 1
        ns = 0 as anyptr
    }
    nm_unlock(&g_nm_lock as anyptr)
    nm_release(ns)
}

fn nm_front_clear():void {
    nm_lock(&g_nm_lock as anyptr)
    var i = 0
    for i < g_nm_front_n {
        nm_release(g_nm_front[i] as anyptr)
        i += 1
    }
    g_nm_front_n = 0
    nm_unlock(&g_nm_lock as anyptr)
}

// Records a click on the notification under `key` (an NSString, retained here), from any thread.
pub fn nm_click(anyptr key):void {
    nm_lock(&g_nm_lock as anyptr)
    if g_nm_clicks_n < NM_KEYS {
        g_nm_clicks[g_nm_clicks_n] = nm_retain(key) as u64
        g_nm_clicks_n += 1
    }
    nm_unlock(&g_nm_lock as anyptr)
}

fn nm_call_block_u64(anyptr block, u64 value):void {
    if block == (0 as anyptr) { return }
    var c = nm_closure_t{addr: nm_word(block, 2) as anyptr}
    var f = (&c as anyptr) as nm_block_u64_fn_t
    f(block, value)
}

fn nm_call_block(anyptr block):void {
    if block == (0 as anyptr) { return }
    var c = nm_closure_t{addr: nm_word(block, 2) as anyptr}
    var f = (&c as anyptr) as nm_block_fn_t
    f(block)
}

// Delegate userNotificationCenter:willPresentNotification:withCompletionHandler: shown in front
// only if it was sent so.
fn nm_will_present(anyptr this, anyptr cmd, anyptr center, anyptr notification, anyptr handler):void {
    var key = nm_identifier(notification)
    nm_lock(&g_nm_lock as anyptr)
    var show = key != (0 as anyptr) && nm_front_index(key) >= 0
    nm_unlock(&g_nm_lock as anyptr)
    u64 options = 0
    if show { options = NM_PRESENT as u64 }
    nm_call_block_u64(handler, options)
}

// Delegate userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler: a click
// on the notification itself is reported.
fn nm_did_receive(anyptr this, anyptr cmd, anyptr center, anyptr response, anyptr handler):void {
    var action = nm_obj(response, g_nm_sel_action as anyptr)
    if action != (0 as anyptr) && nm_bool1(action, g_nm_sel_equal as anyptr, g_nm_default_action as anyptr) {
        var notification = nm_obj(response, g_nm_sel_notification as anyptr)
        if notification != (0 as anyptr) {
            var key = nm_identifier(notification)
            if key != (0 as anyptr) {
                nm_lock(&g_nm_lock as anyptr)
                nm_front_remove(key)
                nm_unlock(&g_nm_lock as anyptr)
                nm_click(key)
            }
        }
    }
    nm_call_block(handler)
}

// Delegate::new: an NSObject of class CpuiNotifyDelegate, made once, answering the center.
pub fn nm_delegate_new():anyptr {
    if !nm_init() { return 0 as anyptr }
    var cls = nm_class('CpuiNotifyDelegate')
    if cls == (0 as anyptr) {
        var alloc_class = nm_dlsym(-2 as anyptr, nm_cstr('objc_allocateClassPair'))
        var add_method = nm_dlsym(-2 as anyptr, nm_cstr('class_addMethod'))
        var register = nm_dlsym(-2 as anyptr, nm_cstr('objc_registerClassPair'))
        if alloc_class == (0 as anyptr) || add_method == (0 as anyptr) || register == (0 as anyptr) { return 0 as anyptr }
        var ac_c = nm_closure_t{addr: alloc_class}
        var ac_fn = (&ac_c as anyptr) as nm_alloc_class_fn_t
        cls = ac_fn(nm_class('NSObject'), nm_cstr('CpuiNotifyDelegate'), 0 as u64)
        if cls == (0 as anyptr) { return 0 as anyptr }
        var am_c = nm_closure_t{addr: add_method}
        var am_fn = (&am_c as anyptr) as nm_add_method_fn_t
        am_fn(cls, nm_sel('userNotificationCenter:willPresentNotification:withCompletionHandler:'), libc.to_cfn(nm_will_present as anyptr), nm_cstr('v@:@@@?'))
        am_fn(cls, nm_sel('userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:'), libc.to_cfn(nm_did_receive as anyptr), nm_cstr('v@:@@@?'))
        var rg_c = nm_closure_t{addr: register}
        var rg_fn = (&rg_c as anyptr) as nm_register_fn_t
        rg_fn(cls)
    }
    return nm_obj(nm_obj(cls, nm_sel('alloc')), nm_sel('init'))
}

// Whether the delegate answers `selector`.
pub fn nm_responds(anyptr object, string selector):bool {
    if object == (0 as anyptr) { return false }
    return nm_bool1(object, nm_sel('respondsToSelector:'), nm_sel(selector))
}

// Backend::new.
pub fn notify_backend_new(string app_name, ptr<notify_shared_t> shared):notify_error_t {
    if !nm_init() { return notify_error_new(NOTIFY_ERROR_UNAVAILABLE, 'no Objective-C runtime') }
    if !nm_bundled() { return notify_error_new(NOTIFY_ERROR_NOT_BUNDLED, '') }
    var center = nm_center()
    if center == (0 as anyptr) { return notify_error_new(NOTIFY_ERROR_UNAVAILABLE, 'no notification center') }
    var delegate = nm_delegate_new()
    if delegate == (0 as anyptr) { return notify_error_new(NOTIFY_ERROR_UNAVAILABLE, 'no delegate') }
    // The center keeps a weak reference; the delegate lives until notify_backend_drop.
    nm_release(g_nm_delegate as anyptr)
    g_nm_delegate = delegate as u64
    nm_void1(center, nm_sel('setDelegate:'), delegate)
    var permission = nm_permission(center)
    if permission >= 0 { shared.set_permission(permission) }
    return notify_error_new(NOTIFY_OK, '')
}

// Backend::send.
pub fn notify_backend_send(ptr<notify_shared_t> shared, string key, notification_t notification):notify_error_t {
    if g_nm_delegate == 0 { return notify_error_new(NOTIFY_ERROR_UNAVAILABLE, 'no notification center') }
    var center = nm_center()
    if center == (0 as anyptr) { return notify_error_new(NOTIFY_ERROR_UNAVAILABLE, 'no notification center') }
    var permission = nm_permission(center)
    if permission < 0 { permission = shared.permission() }
    shared.set_permission(permission)
    if permission == PERMISSION_DENIED { return notify_error_new(NOTIFY_ERROR_DENIED, '') }
    var request = nm_request(key, notification)
    if request == (0 as anyptr) { return notify_error_new(NOTIFY_ERROR_SYSTEM, 'cannot create the notification') }
    nm_front_set(key, notification.show_in_front)
    if permission == PERMISSION_UNDETERMINED { return nm_authorize(center, request, NM_REFUSAL) }
    return nm_add(center, request, NM_ANSWER)
}

// Backend::remove.
pub fn notify_backend_remove(string key):void {
    if g_nm_delegate == 0 { return }
    var ns = nm_ns_string(key)
    if ns == (0 as anyptr) { return }
    nm_lock(&g_nm_lock as anyptr)
    nm_front_remove(ns)
    nm_unlock(&g_nm_lock as anyptr)
    var center = nm_center()
    var array_cls = nm_class('NSArray')
    if center != (0 as anyptr) && array_cls != (0 as anyptr) {
        var keys = nm_obj1(array_cls, nm_sel('arrayWithObject:'), ns)
        if keys != (0 as anyptr) {
            nm_void1(center, nm_sel('removeDeliveredNotificationsWithIdentifiers:'), keys)
            nm_void1(center, nm_sel('removePendingNotificationRequestsWithIdentifiers:'), keys)
        }
    }
    nm_release(ns)
}

// Backend::clear.
pub fn notify_backend_clear():void {
    if g_nm_delegate == 0 { return }
    nm_front_clear()
    var center = nm_center()
    if center == (0 as anyptr) { return }
    nm_obj(center, nm_sel('removeAllDeliveredNotifications'))
    nm_obj(center, nm_sel('removeAllPendingNotificationRequests'))
}

// Backend::request_permission: the answer arrives later, through notify_backend_poll.
pub fn notify_backend_request_permission(ptr<notify_shared_t> shared):void {
    if g_nm_delegate == 0 { return }
    var center = nm_center()
    if center == (0 as anyptr) { return }
    nm_authorize(center, 0 as anyptr, 0)
}

// Takes up what the system's threads recorded: clicks, oldest first, each requesting a frame,
// and the permission last answered.
pub fn notify_backend_poll(ptr<notify_shared_t> shared):void {
    if g_nm_state != 1 { return }
    nm_lock(&g_nm_lock as anyptr)
    var n = g_nm_clicks_n
    [u64; 64] keys = []
    var i = 0
    for i < n {
        keys[i] = g_nm_clicks[i]
        i += 1
    }
    g_nm_clicks_n = 0
    var answer = g_nm_answer
    g_nm_answer = -1
    nm_unlock(&g_nm_lock as anyptr)
    i = 0
    for i < n {
        shared.click(nm_rust_string(keys[i] as anyptr))
        nm_release(keys[i] as anyptr)
        i += 1
    }
    if answer >= 0 { shared.set_permission(notify_permission_decode(answer)) }
}

// Drop for Backend: the delegate is removed only if it is still this one.
pub fn notify_backend_drop():void {
    if g_nm_delegate == 0 { return }
    var center = nm_center()
    if center != (0 as anyptr) {
        var current = nm_obj(center, nm_sel('delegate'))
        if current == (g_nm_delegate as anyptr) { nm_void1(center, nm_sel('setDelegate:'), 0 as anyptr) }
    }
    nm_release(g_nm_delegate as anyptr)
    g_nm_delegate = 0
}
