#!target linux, windows
mod notify

// platform/unsupported.rs: no notification service on this system (the macOS backend is
// notify_platform_darwin.x; Windows and Linux are not ported).

pub fn notify_backend_new(string app_name, ptr<notify_shared_t> shared):notify_error_t {
    return notify_error_new(NOTIFY_ERROR_UNSUPPORTED, '')
}

pub fn notify_backend_send(ptr<notify_shared_t> shared, string key, notification_t notification):notify_error_t {
    return notify_error_new(NOTIFY_ERROR_UNSUPPORTED, '')
}

pub fn notify_backend_remove(string key):void {
}

pub fn notify_backend_clear():void {
}

pub fn notify_backend_request_permission(ptr<notify_shared_t> shared):void {
}

pub fn notify_backend_poll(ptr<notify_shared_t> shared):void {
}

pub fn notify_backend_drop():void {
}
