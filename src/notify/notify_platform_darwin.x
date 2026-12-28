#!target darwin
mod notify

import allocator as ac
import objc
import objc.foundation as ns
import objc.user_notifications as un

// Port of cpui-notify/src/platform/apple.rs: UNUserNotificationCenter, with a delegate that
// reports clicks and decides whether a notification shows while the application is in front.
//
// The center needs an app bundle: without one, currentNotificationCenter raises an exception, so
// the bundle is checked first. Its completion handlers run on a queue of the system and only store
// what they are told, under g_nm_lock: in the call they answer, or in the clicks and the late
// permission answer. The application's thread takes those up (notify_backend_poll), as Rust's
// channels and Shared do.

#linkid usleep
fn nm_usleep(u32 micros):i32

#linkid os_unfair_lock_lock
fn nm_lock(ptr<u32> lock):void

#linkid os_unfair_lock_unlock
fn nm_unlock(ptr<u32> lock):void

// Longest wait for the center to answer a query or accept a request, in milliseconds.
const NM_ANSWER = 2000
// How long sending waits for a permission request: a refusal without asking comes in
// milliseconds, while asking the user takes far longer.
const NM_REFUSAL = 500
const NM_CALLS = 32
const NM_KEYS = 64

// The delegate; null when there is none.
anyptr g_nm_delegate = null

// Guards what follows, which the system's threads write.
u32 g_nm_lock = 0

// What a completion handler was told: a number, and an error, retained.
type nm_call_t = struct {
    bool done
    int answer
    ns.ns_error_t error
}

// The calls to the center. A handler may still come after the wait for it is over, so they stay.
[nm_call_t; 32] g_nm_calls = []
int g_nm_next_call = 0
// Keys, retained, of notifications to show while the application is in front.
[ns.ns_string_t; 64] g_nm_front = []
int g_nm_front_n = 0
// Keys, retained, clicked, oldest first, not yet taken.
[ns.ns_string_t; 64] g_nm_clicks = []
int g_nm_clicks_n = 0
// A permission the system's answers set, encoded; -1 when none came.
int g_nm_answer = -1

fn nm_retain(ns.ns_string_t s):ns.ns_string_t { return objc.retain(s as anyptr) as ns.ns_string_t }

fn nm_call():ptr<nm_call_t> {
    var call = &g_nm_calls[g_nm_next_call]
    g_nm_next_call = (g_nm_next_call + 1) % NM_CALLS
    *call = nm_call_t{}
    return call
}

// What a handler does with what it was told.
fn nm_told(ptr<nm_call_t> call, int answer, ns.ns_error_t error):void {
    objc.retain(error as anyptr)
    nm_lock(&g_nm_lock)
    *call = nm_call_t{done: true, answer: answer, error: error}
    nm_unlock(&g_nm_lock)
}

// Waits up to `ms` for the call's handler; `done` is false when it did not run.
fn nm_wait(ptr<nm_call_t> call, int ms):nm_call_t {
    var told = nm_call_t{}
    var waited = 0
    for !told.done && waited <= ms {
        if waited > 0 { nm_usleep(1000) }
        nm_lock(&g_nm_lock)
        told = *call
        nm_unlock(&g_nm_lock)
        waited += 1
    }
    return told
}

// Records a permission the system answered, for the application's thread.
fn nm_answer(int permission):void {
    nm_lock(&g_nm_lock)
    g_nm_answer = notify_permission_encode(permission)
    nm_unlock(&g_nm_lock)
}

// The message of an NSError, which is released here.
fn nm_system_error(ns.ns_error_t error):notify_error_t {
    var message = error.localized_description().to_string_alloc(&ac.heap)
    objc.release(error as anyptr)
    return notify_error_new(NOTIFY_ERROR_SYSTEM, message)
}

// bundled: whether the program runs from an app bundle with an identifier.
fn nm_bundled():bool {
    var bundle = ns.ns_bundle_t.main_bundle()
    return bundle.bundle_identifier() != null && bundle.bundle_path().has_suffix(ns.text('.app'))
}

// notification_center: called only after nm_bundled succeeded.
fn nm_center():un.un_user_notification_center_t { return un.un_user_notification_center_t.current_notification_center() }

// permission: reads the authorization status; -1 if the center does not answer in time.
fn nm_permission(un.un_user_notification_center_t center):int {
    var call = nm_call()
    center.get_notification_settings_with_completion_handler(fn(un.un_notification_settings_t settings):void {
        nm_told(call, settings.authorization_status() as int, null)
    })
    var told = nm_wait(call, NM_ANSWER)
    if !told.done { return -1 }
    if told.answer == un.UN_AUTHORIZATION_STATUS_NOT_DETERMINED { return PERMISSION_UNDETERMINED }
    if told.answer == un.UN_AUTHORIZATION_STATUS_DENIED { return PERMISSION_DENIED }
    // Authorized, provisional or ephemeral.
    return PERMISSION_GRANTED
}

// Not allowed means denied.
fn nm_not_allowed(ns.ns_error_t error):bool { return error != null && error.code() == un.UN_ERROR_CODE_NOTIFICATIONS_NOT_ALLOWED }

// add: posts `request`, waiting up to `ms` for the center to accept it.
fn nm_add(un.un_user_notification_center_t center, un.un_notification_request_t request, int ms):notify_error_t {
    var call = nm_call()
    center.add_notification_request_with_completion_handler(request, fn(ns.ns_error_t error):void {
        if nm_not_allowed(error) { nm_answer(PERMISSION_DENIED) }
        nm_told(call, 0, error)
    })
    // Accepted, or not answered yet: a late failure is not reported.
    var error = nm_wait(call, ms).error
    if error == null { return notify_error_new(NOTIFY_OK, '') }
    if nm_not_allowed(error) {
        objc.release(error as anyptr)
        return notify_error_new(NOTIFY_ERROR_DENIED, '')
    }
    return nm_system_error(error)
}

// authorize: asks the user if they have not been asked, then posts `request` if allowed. Returns
// the answer if it comes within `ms`: the system refuses at once, without asking, for example an
// application that Launch Services does not know.
fn nm_authorize(un.un_user_notification_center_t center, un.un_notification_request_t request, int ms):notify_error_t {
    var call = nm_call()
    objc.retain(request as anyptr)
    center.request_authorization_with_options_completion_handler(un.UN_AUTHORIZATION_OPTION_SOUND | un.UN_AUTHORIZATION_OPTION_ALERT, fn(bool granted, ns.ns_error_t error):void {
        var permission = PERMISSION_DENIED
        if granted { permission = PERMISSION_GRANTED }
        // A failure is no answer from the user, so the status stays as it was.
        if error == null { nm_answer(permission) }
        if granted && request != null {
            // Not waiting: completion handlers may share one queue.
            nm_center().add_notification_request_with_completion_handler(request, fn(ns.ns_error_t late):void {
                if nm_not_allowed(late) { nm_answer(PERMISSION_DENIED) }
            })
        }
        objc.release(request as anyptr)
        nm_told(call, permission, error)
    })
    var told = nm_wait(call, ms)
    // Allowed, or the user is being asked.
    if !told.done { return notify_error_new(NOTIFY_OK, '') }
    if told.error != null { return nm_system_error(told.error) }
    if told.answer == PERMISSION_DENIED { return notify_error_new(NOTIFY_ERROR_DENIED, '') }
    return notify_error_new(NOTIFY_OK, '')
}

// request: an immediate notification with `key` as its identifier.
pub fn nm_request(string key, notification_t notification):un.un_notification_request_t {
    var content = un.un_mutable_notification_content_t.new()
    content.set_title(ns.text(notification.title))
    if notification.has_body { content.set_body(ns.text(notification.body)) }
    if !notification.silent { content.set_sound(un.un_notification_sound_t.default_sound()) }
    objc.autorelease(content as anyptr)
    return un.un_notification_request_t.request_with_identifier_content_trigger(ns.text(key), content as un.un_notification_content_t, null)
}

// Whether `key` is among the keys to show in front; with g_nm_lock held.
fn nm_front_index(ns.ns_string_t key):int {
    var i = 0
    for i < g_nm_front_n {
        if g_nm_front[i].is_equal_to_string(key) { return i }
        i += 1
    }
    return -1
}

// Drops `key` from the keys to show in front.
fn nm_front_remove(ns.ns_string_t key):void {
    nm_lock(&g_nm_lock)
    var i = nm_front_index(key)
    if i >= 0 {
        objc.release(g_nm_front[i] as anyptr)
        g_nm_front_n -= 1
        for i < g_nm_front_n {
            g_nm_front[i] = g_nm_front[i + 1]
            i += 1
        }
    }
    nm_unlock(&g_nm_lock)
}

fn nm_front_add(ns.ns_string_t key):void {
    nm_lock(&g_nm_lock)
    if g_nm_front_n < NM_KEYS {
        g_nm_front[g_nm_front_n] = nm_retain(key)
        g_nm_front_n += 1
    }
    nm_unlock(&g_nm_lock)
}

fn nm_front_clear():void {
    nm_lock(&g_nm_lock)
    var i = 0
    for i < g_nm_front_n {
        objc.release(g_nm_front[i] as anyptr)
        i += 1
    }
    g_nm_front_n = 0
    nm_unlock(&g_nm_lock)
}

// Records a click on the notification under `key`, retained here, from any thread.
pub fn nm_click(ns.ns_string_t key):void {
    nm_lock(&g_nm_lock)
    if g_nm_clicks_n < NM_KEYS {
        g_nm_clicks[g_nm_clicks_n] = nm_retain(key)
        g_nm_clicks_n += 1
    }
    nm_unlock(&g_nm_lock)
}

// Delegate userNotificationCenter:willPresentNotification:withCompletionHandler: shown in front
// only if it was sent so.
fn nm_will_present(anyptr self, objc.sel_t sel, un.un_user_notification_center_t center, un.un_notification_t notification, anyptr handler):void {
    nm_lock(&g_nm_lock)
    var show = nm_front_index(notification.request().identifier()) >= 0
    nm_unlock(&g_nm_lock)
    un.un_notification_presentation_options_t options = un.UN_NOTIFICATION_PRESENTATION_OPTION_NONE
    if show { options = un.UN_NOTIFICATION_PRESENTATION_OPTION_SOUND | un.UN_NOTIFICATION_PRESENTATION_OPTION_LIST | un.UN_NOTIFICATION_PRESENTATION_OPTION_BANNER }
    objc.call1<void, un.un_notification_presentation_options_t>(handler, options)
}

// Delegate userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler: a click
// on the notification itself is reported.
fn nm_did_receive(anyptr self, objc.sel_t sel, un.un_user_notification_center_t center, un.un_notification_response_t response, anyptr handler):void {
    if response.action_identifier().is_equal_to_string(un.un_notification_default_action_identifier()) {
        var key = response.notification().request().identifier()
        nm_front_remove(key)
        nm_click(key)
    }
    objc.call0<void>(handler)
}

anyptr g_nm_delegate_class = null

// Delegate::new: an object that answers the center.
pub fn nm_delegate_new():anyptr {
    if g_nm_delegate_class == null {
        var c = objc.new_class('CPUINotifyDelegate', ns.ns_object_t.class())
        un.un_user_notification_center_delegate_t.impl_user_notification_center_will_present_notification_with_completion_handler(c, nm_will_present)
        un.un_user_notification_center_delegate_t.impl_user_notification_center_did_receive_notification_response_with_completion_handler(c, nm_did_receive)
        g_nm_delegate_class = c.done()
    }
    return objc.msg0<anyptr>(g_nm_delegate_class, objc.sel('new'))
}

// Backend::new.
pub fn notify_backend_new(string app_name, ptr<notify_shared_t> shared):notify_error_t {
    if !nm_bundled() { return notify_error_new(NOTIFY_ERROR_NOT_BUNDLED, '') }
    var center = nm_center()
    if center == null { return notify_error_new(NOTIFY_ERROR_UNAVAILABLE, 'no notification center') }
    // The center keeps a weak reference; the delegate lives until notify_backend_drop.
    objc.release(g_nm_delegate)
    g_nm_delegate = nm_delegate_new()
    center.set_delegate(g_nm_delegate)
    var permission = nm_permission(center)
    if permission >= 0 { shared.set_permission(permission) }
    return notify_error_new(NOTIFY_OK, '')
}

// Backend::send.
pub fn notify_backend_send(ptr<notify_shared_t> shared, string key, notification_t notification):notify_error_t {
    if g_nm_delegate == null { return notify_error_new(NOTIFY_ERROR_UNAVAILABLE, 'no notification center') }
    var center = nm_center()
    var permission = nm_permission(center)
    if permission < 0 { permission = shared.permission() }
    shared.set_permission(permission)
    if permission == PERMISSION_DENIED { return notify_error_new(NOTIFY_ERROR_DENIED, '') }
    var request = nm_request(key, notification)
    if request == null { return notify_error_new(NOTIFY_ERROR_SYSTEM, 'cannot create the notification') }
    nm_front_remove(request.identifier())
    if notification.show_in_front { nm_front_add(request.identifier()) }
    if permission == PERMISSION_UNDETERMINED { return nm_authorize(center, request, NM_REFUSAL) }
    return nm_add(center, request, NM_ANSWER)
}

// Backend::remove.
pub fn notify_backend_remove(string key):void {
    if g_nm_delegate == null { return }
    var id = ns.text(key)
    nm_front_remove(id)
    var keys = ns.ns_array_t.array_with_object(id as anyptr)
    nm_center().remove_delivered_notifications_with_identifiers(keys)
    nm_center().remove_pending_notification_requests_with_identifiers(keys)
}

// Backend::clear.
pub fn notify_backend_clear():void {
    if g_nm_delegate == null { return }
    nm_front_clear()
    nm_center().remove_all_delivered_notifications()
    nm_center().remove_all_pending_notification_requests()
}

// Backend::request_permission: the answer arrives later, through notify_backend_poll.
pub fn notify_backend_request_permission(ptr<notify_shared_t> shared):void {
    if g_nm_delegate != null { nm_authorize(nm_center(), null, 0) }
}

// Takes up what the system's threads recorded: clicks, oldest first, each requesting a frame,
// and the permission last answered.
pub fn notify_backend_poll(ptr<notify_shared_t> shared):void {
    nm_lock(&g_nm_lock)
    var n = g_nm_clicks_n
    var keys = g_nm_clicks
    g_nm_clicks_n = 0
    var answer = g_nm_answer
    g_nm_answer = -1
    nm_unlock(&g_nm_lock)
    var i = 0
    for i < n {
        shared.click(keys[i].to_string_alloc(&ac.heap))
        objc.release(keys[i] as anyptr)
        i += 1
    }
    if answer >= 0 { shared.set_permission(notify_permission_decode(answer)) }
}

// Drop for Backend: the delegate is removed only if it is still this one.
pub fn notify_backend_drop():void {
    if g_nm_delegate == null { return }
    if nm_center().delegate() == g_nm_delegate { nm_center().set_delegate(null) }
    objc.release(g_nm_delegate)
    g_nm_delegate = null
}
