mod service_management
import objc
import objc.core_foundation
import objc.foundation

// Written by tools/gen.py from the headers of ServiceManagement. Do not edit.

const LIBRARY = '/System/Library/Frameworks/ServiceManagement.framework/ServiceManagement'

// --- types

pub type sm_app_service_t = anyptr
pub type sm_app_service_status_t = int

// --- constants

pub const SM_ERROR_INTERNAL_FAILURE = 2
pub const SM_ERROR_INVALID_SIGNATURE = 3
pub const SM_ERROR_AUTHORIZATION_FAILURE = 4
pub const SM_ERROR_TOOL_NOT_VALID = 5
pub const SM_ERROR_JOB_NOT_FOUND = 6
pub const SM_ERROR_SERVICE_UNAVAILABLE = 7
pub const SM_ERROR_JOB_PLIST_NOT_FOUND = 8
pub const SM_ERROR_JOB_MUST_BE_ENABLED = 9
pub const SM_ERROR_INVALID_PLIST = 10
pub const SM_ERROR_LAUNCH_DENIED_BY_USER = 11
pub const SM_ERROR_ALREADY_REGISTERED = 12
pub const SM_APP_SERVICE_STATUS_NOT_REGISTERED = 0
pub const SM_APP_SERVICE_STATUS_ENABLED = 1
pub const SM_APP_SERVICE_STATUS_REQUIRES_APPROVAL = 2
pub const SM_APP_SERVICE_STATUS_NOT_FOUND = 3

// --- selectors, once each was used

objc.sel_t s_alloc = null
objc.sel_t s_new = null
objc.sel_t s_init = null
objc.sel_t s_mainAppService = null
objc.sel_t s_status = null
objc.sel_t s_loginItemServiceWithIdentifier_ = null
objc.sel_t s_agentServiceWithPlistName_ = null
objc.sel_t s_daemonServiceWithPlistName_ = null
objc.sel_t s_registerAndReturnError_ = null
objc.sel_t s_unregisterAndReturnError_ = null
objc.sel_t s_unregisterWithCompletionHandler_ = null
objc.sel_t s_statusForLegacyURL_ = null
objc.sel_t s_openSystemSettingsLoginItems = null

// --- classes, protocols and functions

// SMAppService, macOS 13
anyptr c_sm_app_service_t = null

pub fn sm_app_service_t.class():anyptr { return objc.cached_class(&c_sm_app_service_t, LIBRARY, 'SMAppService') }

pub fn sm_app_service_t.alloc():sm_app_service_t {
    return objc.msg0<sm_app_service_t>(sm_app_service_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn sm_app_service_t.new():sm_app_service_t {
    return objc.msg0<sm_app_service_t>(sm_app_service_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn sm_app_service_t.init(self):sm_app_service_t {
    return objc.msg0<sm_app_service_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn sm_app_service_t.main_app_service():sm_app_service_t { // macOS 13
    return objc.msg0<sm_app_service_t>(sm_app_service_t.class(), objc.cached_sel(&s_mainAppService, 'mainAppService'))
}

pub fn sm_app_service_t.status(self):sm_app_service_status_t { // macOS 13
    return objc.msg0<sm_app_service_status_t>(self as anyptr, objc.cached_sel(&s_status, 'status'))
}

pub fn sm_app_service_t.login_item_service_with_identifier(foundation.ns_string_t identifier):sm_app_service_t { // macOS 13
    return objc.msg1<sm_app_service_t, foundation.ns_string_t>(sm_app_service_t.class(), objc.cached_sel(&s_loginItemServiceWithIdentifier_, 'loginItemServiceWithIdentifier:'), identifier)
}

pub fn sm_app_service_t.agent_service_with_plist_name(foundation.ns_string_t plist_name):sm_app_service_t { // macOS 13
    return objc.msg1<sm_app_service_t, foundation.ns_string_t>(sm_app_service_t.class(), objc.cached_sel(&s_agentServiceWithPlistName_, 'agentServiceWithPlistName:'), plist_name)
}

pub fn sm_app_service_t.daemon_service_with_plist_name(foundation.ns_string_t plist_name):sm_app_service_t { // macOS 13
    return objc.msg1<sm_app_service_t, foundation.ns_string_t>(sm_app_service_t.class(), objc.cached_sel(&s_daemonServiceWithPlistName_, 'daemonServiceWithPlistName:'), plist_name)
}

pub fn sm_app_service_t.register_and_return_error(self, ptr<foundation.ns_error_t> error):bool { // macOS 13
    return objc.msg1<bool, ptr<foundation.ns_error_t>>(self as anyptr, objc.cached_sel(&s_registerAndReturnError_, 'registerAndReturnError:'), error)
}

pub fn sm_app_service_t.unregister_and_return_error(self, ptr<foundation.ns_error_t> error):bool { // macOS 13
    return objc.msg1<bool, ptr<foundation.ns_error_t>>(self as anyptr, objc.cached_sel(&s_unregisterAndReturnError_, 'unregisterAndReturnError:'), error)
}

pub fn sm_app_service_t.unregister_with_completion_handler(self, fn(foundation.ns_error_t):void handler) { // macOS 13
    var handler_block = objc.block1(handler, handler)
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_unregisterWithCompletionHandler_, 'unregisterWithCompletionHandler:'), &handler_block as anyptr)
}

pub fn sm_app_service_t.status_for_legacy_url(foundation.ns_url_t url):sm_app_service_status_t { // macOS 13
    return objc.msg1<sm_app_service_status_t, foundation.ns_url_t>(sm_app_service_t.class(), objc.cached_sel(&s_statusForLegacyURL_, 'statusForLegacyURL:'), url)
}

pub fn sm_app_service_t.open_system_settings_login_items() { // macOS 13
    objc.msg0<void>(sm_app_service_t.class(), objc.cached_sel(&s_openSystemSettingsLoginItems, 'openSystemSettingsLoginItems'))
}

anyptr g_SMAppServiceErrorDomain = null

pub fn sm_app_service_error_domain():foundation.ns_string_t { // macOS 15
    return *(objc.cached_symbol(&g_SMAppServiceErrorDomain, LIBRARY, 'SMAppServiceErrorDomain') as ptr<foundation.ns_string_t>)
}

anyptr g_SMLoginItemSetEnabled = null

pub fn sm_login_item_set_enabled(core_foundation.cf_string_t identifier, bool enabled):bool {
    objc.cached_symbol(&g_SMLoginItemSetEnabled, LIBRARY, 'SMLoginItemSetEnabled')
    var call = (&g_SMLoginItemSetEnabled as anyptr) as fn(core_foundation.cf_string_t, bool):bool
    return call(identifier, enabled)
}

anyptr g_kSMDomainSystemLaunchd = null

pub fn sm_domain_system_launchd():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kSMDomainSystemLaunchd, LIBRARY, 'kSMDomainSystemLaunchd') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kSMDomainUserLaunchd = null

pub fn sm_domain_user_launchd():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kSMDomainUserLaunchd, LIBRARY, 'kSMDomainUserLaunchd') as ptr<core_foundation.cf_string_t>)
}

anyptr g_SMJobBless = null

pub fn sm_job_bless(core_foundation.cf_string_t domain, core_foundation.cf_string_t executable_label, anyptr auth, ptr<core_foundation.cf_error_t> out_error):bool {
    objc.cached_symbol(&g_SMJobBless, LIBRARY, 'SMJobBless')
    var call = (&g_SMJobBless as anyptr) as fn(core_foundation.cf_string_t, core_foundation.cf_string_t, anyptr, ptr<core_foundation.cf_error_t>):bool
    return call(domain, executable_label, auth, out_error)
}
