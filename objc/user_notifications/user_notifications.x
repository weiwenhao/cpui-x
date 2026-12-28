mod user_notifications
import objc
import objc.foundation
import objc.foundation.{ns_string_t}

// Written by tools/gen.py from the headers of UserNotifications. Do not edit.

const LIBRARY = '/System/Library/Frameworks/UserNotifications.framework/UserNotifications'

// --- types

pub type un_notification_t = anyptr
pub type un_notification_request_t = anyptr
pub type un_notification_action_t = anyptr
pub type un_notification_action_options_t = uint
pub type un_notification_action_icon_t = anyptr
pub type un_text_input_notification_action_t = anyptr
pub type un_notification_attachment_t = anyptr
pub type un_notification_content_t = anyptr
pub type un_notification_sound_t = anyptr
pub type un_notification_interruption_level_t = uint
pub type un_mutable_notification_content_t = anyptr
pub type un_notification_attributed_message_context_t = anyptr
pub type in_send_message_intent_t = anyptr
pub type un_notification_category_t = anyptr
pub type un_notification_category_options_t = uint
pub type un_notification_trigger_t = anyptr
pub type un_notification_response_t = anyptr
pub type un_text_input_notification_response_t = anyptr
pub type un_notification_service_extension_t = anyptr
pub type un_notification_settings_t = anyptr
pub type un_authorization_status_t = int
pub type un_notification_setting_t = int
pub type un_alert_style_t = int
pub type un_show_previews_setting_t = int
pub type un_push_notification_trigger_t = anyptr
pub type un_time_interval_notification_trigger_t = anyptr
pub type un_calendar_notification_trigger_t = anyptr
pub type un_user_notification_center_t = anyptr
pub type un_authorization_options_t = uint
pub type un_notification_content_providing_t = anyptr
pub type un_user_notification_center_delegate_t = anyptr
pub type un_notification_presentation_options_t = uint
pub type un_error_code_t = int

// --- constants

pub const UN_ERROR_CODE_NOTIFICATIONS_NOT_ALLOWED = 1
pub const UN_ERROR_CODE_ATTACHMENT_INVALID_URL = 100
pub const UN_ERROR_CODE_ATTACHMENT_UNRECOGNIZED_TYPE = 101
pub const UN_ERROR_CODE_ATTACHMENT_INVALID_FILE_SIZE = 102
pub const UN_ERROR_CODE_ATTACHMENT_NOT_IN_DATA_STORE = 103
pub const UN_ERROR_CODE_ATTACHMENT_MOVE_INTO_DATA_STORE_FAILED = 104
pub const UN_ERROR_CODE_ATTACHMENT_CORRUPT = 105
pub const UN_ERROR_CODE_NOTIFICATION_INVALID_NO_DATE = 1400
pub const UN_ERROR_CODE_NOTIFICATION_INVALID_NO_CONTENT = 1401
pub const UN_ERROR_CODE_CONTENT_PROVIDING_OBJECT_NOT_ALLOWED = 1500
pub const UN_ERROR_CODE_CONTENT_PROVIDING_INVALID = 1501
pub const UN_ERROR_CODE_BADGE_INPUT_INVALID = 1600
pub const UN_NOTIFICATION_ACTION_OPTION_AUTHENTICATION_REQUIRED = 1
pub const UN_NOTIFICATION_ACTION_OPTION_DESTRUCTIVE = 2
pub const UN_NOTIFICATION_ACTION_OPTION_FOREGROUND = 4
pub const UN_NOTIFICATION_ACTION_OPTION_NONE = 0
pub const UN_NOTIFICATION_INTERRUPTION_LEVEL_PASSIVE = 0
pub const UN_NOTIFICATION_INTERRUPTION_LEVEL_ACTIVE = 1
pub const UN_NOTIFICATION_INTERRUPTION_LEVEL_TIME_SENSITIVE = 2
pub const UN_NOTIFICATION_INTERRUPTION_LEVEL_CRITICAL = 3
pub const UN_NOTIFICATION_CATEGORY_OPTION_CUSTOM_DISMISS_ACTION = 1
pub const UN_NOTIFICATION_CATEGORY_OPTION_HIDDEN_PREVIEWS_SHOW_TITLE = 4
pub const UN_NOTIFICATION_CATEGORY_OPTION_HIDDEN_PREVIEWS_SHOW_SUBTITLE = 8
pub const UN_NOTIFICATION_CATEGORY_OPTION_NONE = 0
pub const UN_AUTHORIZATION_STATUS_NOT_DETERMINED = 0
pub const UN_AUTHORIZATION_STATUS_DENIED = 1
pub const UN_AUTHORIZATION_STATUS_AUTHORIZED = 2
pub const UN_AUTHORIZATION_STATUS_PROVISIONAL = 3
pub const UN_SHOW_PREVIEWS_SETTING_ALWAYS = 0
pub const UN_SHOW_PREVIEWS_SETTING_WHEN_AUTHENTICATED = 1
pub const UN_SHOW_PREVIEWS_SETTING_NEVER = 2
pub const UN_NOTIFICATION_SETTING_NOT_SUPPORTED = 0
pub const UN_NOTIFICATION_SETTING_DISABLED = 1
pub const UN_NOTIFICATION_SETTING_ENABLED = 2
pub const UN_ALERT_STYLE_NONE = 0
pub const UN_ALERT_STYLE_BANNER = 1
pub const UN_ALERT_STYLE_ALERT = 2
pub const UN_AUTHORIZATION_OPTION_BADGE = 1
pub const UN_AUTHORIZATION_OPTION_SOUND = 2
pub const UN_AUTHORIZATION_OPTION_ALERT = 4
pub const UN_AUTHORIZATION_OPTION_CAR_PLAY = 8
pub const UN_AUTHORIZATION_OPTION_CRITICAL_ALERT = 16
pub const UN_AUTHORIZATION_OPTION_PROVIDES_APP_NOTIFICATION_SETTINGS = 32
pub const UN_AUTHORIZATION_OPTION_PROVISIONAL = 64
pub const UN_AUTHORIZATION_OPTION_TIME_SENSITIVE = 256
pub const UN_AUTHORIZATION_OPTION_NONE = 0
pub const UN_NOTIFICATION_PRESENTATION_OPTION_BADGE = 1
pub const UN_NOTIFICATION_PRESENTATION_OPTION_SOUND = 2
pub const UN_NOTIFICATION_PRESENTATION_OPTION_LIST = 8
pub const UN_NOTIFICATION_PRESENTATION_OPTION_BANNER = 16
pub const UN_NOTIFICATION_PRESENTATION_OPTION_NONE = 0

// --- selectors, once each was used

objc.sel_t s_alloc = null
objc.sel_t s_new = null
objc.sel_t s_date = null
objc.sel_t s_request = null
objc.sel_t s_identifier = null
objc.sel_t s_title = null
objc.sel_t s_options = null
objc.sel_t s_icon = null
objc.sel_t s_actionWithIdentifier_title_options_ = null
objc.sel_t s_actionWithIdentifier_title_options_icon_ = null
objc.sel_t s_init = null
objc.sel_t s_textInputButtonTitle = null
objc.sel_t s_textInputPlaceholder = null
objc.sel_t s_actionWithIdentifier_title_options_textInputButtonTitle_textInputPlaceholder_ = null
objc.sel_t s_actionWithIdentifier_title_options_icon_textInputButtonTitle_textInputPlaceholder_ = null
objc.sel_t s_iconWithTemplateImageName_ = null
objc.sel_t s_iconWithSystemImageName_ = null
objc.sel_t s_URL = null
objc.sel_t s_type = null
objc.sel_t s_attachmentWithIdentifier_URL_options_error_ = null
objc.sel_t s_attachments = null
objc.sel_t s_badge = null
objc.sel_t s_body = null
objc.sel_t s_categoryIdentifier = null
objc.sel_t s_sound = null
objc.sel_t s_subtitle = null
objc.sel_t s_threadIdentifier = null
objc.sel_t s_userInfo = null
objc.sel_t s_summaryArgument = null
objc.sel_t s_summaryArgumentCount = null
objc.sel_t s_targetContentIdentifier = null
objc.sel_t s_interruptionLevel = null
objc.sel_t s_relevanceScore = null
objc.sel_t s_filterCriteria = null
objc.sel_t s_contentByUpdatingWithProvider_error_ = null
objc.sel_t s_setAttachments_ = null
objc.sel_t s_setBadge_ = null
objc.sel_t s_setBody_ = null
objc.sel_t s_setCategoryIdentifier_ = null
objc.sel_t s_setSound_ = null
objc.sel_t s_setSubtitle_ = null
objc.sel_t s_setThreadIdentifier_ = null
objc.sel_t s_setTitle_ = null
objc.sel_t s_setUserInfo_ = null
objc.sel_t s_setSummaryArgument_ = null
objc.sel_t s_setSummaryArgumentCount_ = null
objc.sel_t s_setTargetContentIdentifier_ = null
objc.sel_t s_setInterruptionLevel_ = null
objc.sel_t s_setRelevanceScore_ = null
objc.sel_t s_setFilterCriteria_ = null
objc.sel_t s_contextWithSendMessageIntent_attributedContent_ = null
objc.sel_t s_actions = null
objc.sel_t s_intentIdentifiers = null
objc.sel_t s_hiddenPreviewsBodyPlaceholder = null
objc.sel_t s_categorySummaryFormat = null
objc.sel_t s_categoryWithIdentifier_actions_intentIdentifiers_options_ = null
objc.sel_t s_categoryWithIdentifier_actions_intentIdentifiers_hiddenPreviewsBodyPlaceholder_options_ = null
objc.sel_t s_categoryWithIdentifier_actions_intentIdentifiers_hiddenPreviewsBodyPlaceholder_categorySummaryFormat_options_ = null
objc.sel_t s_content = null
objc.sel_t s_trigger = null
objc.sel_t s_requestWithIdentifier_content_trigger_ = null
objc.sel_t s_notification = null
objc.sel_t s_actionIdentifier = null
objc.sel_t s_userText = null
objc.sel_t s_didReceiveNotificationRequest_withContentHandler_ = null
objc.sel_t s_serviceExtensionTimeWillExpire = null
objc.sel_t s_authorizationStatus = null
objc.sel_t s_soundSetting = null
objc.sel_t s_badgeSetting = null
objc.sel_t s_alertSetting = null
objc.sel_t s_notificationCenterSetting = null
objc.sel_t s_lockScreenSetting = null
objc.sel_t s_alertStyle = null
objc.sel_t s_showPreviewsSetting = null
objc.sel_t s_criticalAlertSetting = null
objc.sel_t s_providesAppNotificationSettings = null
objc.sel_t s_timeSensitiveSetting = null
objc.sel_t s_scheduledDeliverySetting = null
objc.sel_t s_directMessagesSetting = null
objc.sel_t s_defaultSound = null
objc.sel_t s_defaultCriticalSound = null
objc.sel_t s_defaultCriticalSoundWithAudioVolume_ = null
objc.sel_t s_soundNamed_ = null
objc.sel_t s_criticalSoundNamed_ = null
objc.sel_t s_criticalSoundNamed_withAudioVolume_ = null
objc.sel_t s_repeats = null
objc.sel_t s_timeInterval = null
objc.sel_t s_triggerWithTimeInterval_repeats_ = null
objc.sel_t s_nextTriggerDate = null
objc.sel_t s_dateComponents = null
objc.sel_t s_triggerWithDateMatchingComponents_repeats_ = null
objc.sel_t s_delegate = null
objc.sel_t s_setDelegate_ = null
objc.sel_t s_supportsContentExtensions = null
objc.sel_t s_currentNotificationCenter = null
objc.sel_t s_requestAuthorizationWithOptions_completionHandler_ = null
objc.sel_t s_setNotificationCategories_ = null
objc.sel_t s_getNotificationCategoriesWithCompletionHandler_ = null
objc.sel_t s_getNotificationSettingsWithCompletionHandler_ = null
objc.sel_t s_addNotificationRequest_withCompletionHandler_ = null
objc.sel_t s_getPendingNotificationRequestsWithCompletionHandler_ = null
objc.sel_t s_removePendingNotificationRequestsWithIdentifiers_ = null
objc.sel_t s_removeAllPendingNotificationRequests = null
objc.sel_t s_getDeliveredNotificationsWithCompletionHandler_ = null
objc.sel_t s_removeDeliveredNotificationsWithIdentifiers_ = null
objc.sel_t s_removeAllDeliveredNotifications = null
objc.sel_t s_setBadgeCount_withCompletionHandler_ = null
objc.sel_t s_localizedUserNotificationStringForKey_arguments_ = null
objc.sel_t s_userNotificationCenter_willPresentNotification_withCompletionHandler_ = null
objc.sel_t s_userNotificationCenter_didReceiveNotificationResponse_withCompletionHandler_ = null
objc.sel_t s_userNotificationCenter_openSettingsForNotification_ = null

// --- classes, protocols and functions

// UNNotification
anyptr c_un_notification_t = null

pub fn un_notification_t.class():anyptr { return objc.cached_class(&c_un_notification_t, LIBRARY, 'UNNotification') }

pub fn un_notification_t.alloc():un_notification_t {
    return objc.msg0<un_notification_t>(un_notification_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_t.new():un_notification_t {
    return objc.msg0<un_notification_t>(un_notification_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_t.date(self):foundation.ns_date_t {
    return objc.msg0<foundation.ns_date_t>(self as anyptr, objc.cached_sel(&s_date, 'date'))
}

pub fn un_notification_t.request(self):un_notification_request_t {
    return objc.msg0<un_notification_request_t>(self as anyptr, objc.cached_sel(&s_request, 'request'))
}

// UNNotificationAction
anyptr c_un_notification_action_t = null

pub fn un_notification_action_t.class():anyptr { return objc.cached_class(&c_un_notification_action_t, LIBRARY, 'UNNotificationAction') }

pub fn un_notification_action_t.alloc():un_notification_action_t {
    return objc.msg0<un_notification_action_t>(un_notification_action_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_action_t.new():un_notification_action_t {
    return objc.msg0<un_notification_action_t>(un_notification_action_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_action_t.identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_identifier, 'identifier'))
}

pub fn un_notification_action_t.title(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_title, 'title'))
}

pub fn un_notification_action_t.options(self):un_notification_action_options_t {
    return objc.msg0<un_notification_action_options_t>(self as anyptr, objc.cached_sel(&s_options, 'options'))
}

pub fn un_notification_action_t.icon(self):un_notification_action_icon_t { // macOS 12
    return objc.msg0<un_notification_action_icon_t>(self as anyptr, objc.cached_sel(&s_icon, 'icon'))
}

pub fn un_notification_action_t.action_with_identifier_title_options(foundation.ns_string_t identifier, foundation.ns_string_t title, un_notification_action_options_t options):un_notification_action_t {
    return objc.msg3<un_notification_action_t, foundation.ns_string_t, foundation.ns_string_t, un_notification_action_options_t>(un_notification_action_t.class(), objc.cached_sel(&s_actionWithIdentifier_title_options_, 'actionWithIdentifier:title:options:'), identifier, title, options)
}

pub fn un_notification_action_t.action_with_identifier_title_options_icon(foundation.ns_string_t identifier, foundation.ns_string_t title, un_notification_action_options_t options, un_notification_action_icon_t icon):un_notification_action_t { // macOS 12
    return objc.msg4<un_notification_action_t, foundation.ns_string_t, foundation.ns_string_t, un_notification_action_options_t, un_notification_action_icon_t>(un_notification_action_t.class(), objc.cached_sel(&s_actionWithIdentifier_title_options_icon_, 'actionWithIdentifier:title:options:icon:'), identifier, title, options, icon)
}

// UNTextInputNotificationAction
anyptr c_un_text_input_notification_action_t = null

pub fn un_text_input_notification_action_t.class():anyptr { return objc.cached_class(&c_un_text_input_notification_action_t, LIBRARY, 'UNTextInputNotificationAction') }

pub fn un_text_input_notification_action_t.alloc():un_text_input_notification_action_t {
    return objc.msg0<un_text_input_notification_action_t>(un_text_input_notification_action_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_text_input_notification_action_t.new():un_text_input_notification_action_t {
    return objc.msg0<un_text_input_notification_action_t>(un_text_input_notification_action_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_text_input_notification_action_t.init(self):un_text_input_notification_action_t {
    return objc.msg0<un_text_input_notification_action_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn un_text_input_notification_action_t.text_input_button_title(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_textInputButtonTitle, 'textInputButtonTitle'))
}

pub fn un_text_input_notification_action_t.text_input_placeholder(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_textInputPlaceholder, 'textInputPlaceholder'))
}

pub fn un_text_input_notification_action_t.action_with_identifier_title_options_text_input_button_title_text_input_placeholder(foundation.ns_string_t identifier, foundation.ns_string_t title, un_notification_action_options_t options, foundation.ns_string_t text_input_button_title, foundation.ns_string_t text_input_placeholder):un_text_input_notification_action_t {
    return objc.msg5<un_text_input_notification_action_t, foundation.ns_string_t, foundation.ns_string_t, un_notification_action_options_t, foundation.ns_string_t, foundation.ns_string_t>(un_text_input_notification_action_t.class(), objc.cached_sel(&s_actionWithIdentifier_title_options_textInputButtonTitle_textInputPlaceholder_, 'actionWithIdentifier:title:options:textInputButtonTitle:textInputPlaceholder:'), identifier, title, options, text_input_button_title, text_input_placeholder)
}

pub fn un_text_input_notification_action_t.action_with_identifier_title_options_icon_text_input_button_title_text_input_placeholder(foundation.ns_string_t identifier, foundation.ns_string_t title, un_notification_action_options_t options, un_notification_action_icon_t icon, foundation.ns_string_t text_input_button_title, foundation.ns_string_t text_input_placeholder):un_text_input_notification_action_t { // macOS 12
    return objc.msg6<un_text_input_notification_action_t, foundation.ns_string_t, foundation.ns_string_t, un_notification_action_options_t, un_notification_action_icon_t, foundation.ns_string_t, foundation.ns_string_t>(un_text_input_notification_action_t.class(), objc.cached_sel(&s_actionWithIdentifier_title_options_icon_textInputButtonTitle_textInputPlaceholder_, 'actionWithIdentifier:title:options:icon:textInputButtonTitle:textInputPlaceholder:'), identifier, title, options, icon, text_input_button_title, text_input_placeholder)
}

// UNNotificationActionIcon, macOS 12
anyptr c_un_notification_action_icon_t = null

pub fn un_notification_action_icon_t.class():anyptr { return objc.cached_class(&c_un_notification_action_icon_t, LIBRARY, 'UNNotificationActionIcon') }

pub fn un_notification_action_icon_t.alloc():un_notification_action_icon_t {
    return objc.msg0<un_notification_action_icon_t>(un_notification_action_icon_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_action_icon_t.new():un_notification_action_icon_t {
    return objc.msg0<un_notification_action_icon_t>(un_notification_action_icon_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_action_icon_t.icon_with_template_image_name(foundation.ns_string_t template_image_name):un_notification_action_icon_t { // macOS 12
    return objc.msg1<un_notification_action_icon_t, foundation.ns_string_t>(un_notification_action_icon_t.class(), objc.cached_sel(&s_iconWithTemplateImageName_, 'iconWithTemplateImageName:'), template_image_name)
}

pub fn un_notification_action_icon_t.icon_with_system_image_name(foundation.ns_string_t system_image_name):un_notification_action_icon_t { // macOS 12
    return objc.msg1<un_notification_action_icon_t, foundation.ns_string_t>(un_notification_action_icon_t.class(), objc.cached_sel(&s_iconWithSystemImageName_, 'iconWithSystemImageName:'), system_image_name)
}

// UNNotificationAttachment
anyptr c_un_notification_attachment_t = null

pub fn un_notification_attachment_t.class():anyptr { return objc.cached_class(&c_un_notification_attachment_t, LIBRARY, 'UNNotificationAttachment') }

pub fn un_notification_attachment_t.alloc():un_notification_attachment_t {
    return objc.msg0<un_notification_attachment_t>(un_notification_attachment_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_attachment_t.new():un_notification_attachment_t {
    return objc.msg0<un_notification_attachment_t>(un_notification_attachment_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_attachment_t.identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_identifier, 'identifier'))
}

pub fn un_notification_attachment_t.url(self):foundation.ns_url_t {
    return objc.msg0<foundation.ns_url_t>(self as anyptr, objc.cached_sel(&s_URL, 'URL'))
}

pub fn un_notification_attachment_t.type_(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_type, 'type'))
}

pub fn un_notification_attachment_t.attachment_with_identifier_url_options_error(foundation.ns_string_t identifier, foundation.ns_url_t url, foundation.ns_dictionary_t options, ptr<foundation.ns_error_t> error):un_notification_attachment_t {
    return objc.msg4<un_notification_attachment_t, foundation.ns_string_t, foundation.ns_url_t, foundation.ns_dictionary_t, ptr<foundation.ns_error_t>>(un_notification_attachment_t.class(), objc.cached_sel(&s_attachmentWithIdentifier_URL_options_error_, 'attachmentWithIdentifier:URL:options:error:'), identifier, url, options, error)
}

// UNNotificationContent
anyptr c_un_notification_content_t = null

pub fn un_notification_content_t.class():anyptr { return objc.cached_class(&c_un_notification_content_t, LIBRARY, 'UNNotificationContent') }

pub fn un_notification_content_t.alloc():un_notification_content_t {
    return objc.msg0<un_notification_content_t>(un_notification_content_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_content_t.new():un_notification_content_t {
    return objc.msg0<un_notification_content_t>(un_notification_content_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_content_t.init(self):un_notification_content_t {
    return objc.msg0<un_notification_content_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn un_notification_content_t.attachments(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_attachments, 'attachments'))
}

pub fn un_notification_content_t.badge(self):foundation.ns_number_t {
    return objc.msg0<foundation.ns_number_t>(self as anyptr, objc.cached_sel(&s_badge, 'badge'))
}

pub fn un_notification_content_t.body(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_body, 'body'))
}

pub fn un_notification_content_t.category_identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_categoryIdentifier, 'categoryIdentifier'))
}

pub fn un_notification_content_t.sound(self):un_notification_sound_t {
    return objc.msg0<un_notification_sound_t>(self as anyptr, objc.cached_sel(&s_sound, 'sound'))
}

pub fn un_notification_content_t.subtitle(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_subtitle, 'subtitle'))
}

pub fn un_notification_content_t.thread_identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_threadIdentifier, 'threadIdentifier'))
}

pub fn un_notification_content_t.title(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_title, 'title'))
}

pub fn un_notification_content_t.user_info(self):foundation.ns_dictionary_t {
    return objc.msg0<foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_userInfo, 'userInfo'))
}

pub fn un_notification_content_t.summary_argument(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_summaryArgument, 'summaryArgument'))
}

pub fn un_notification_content_t.summary_argument_count(self):uint {
    return objc.msg0<uint>(self as anyptr, objc.cached_sel(&s_summaryArgumentCount, 'summaryArgumentCount'))
}

pub fn un_notification_content_t.target_content_identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_targetContentIdentifier, 'targetContentIdentifier'))
}

pub fn un_notification_content_t.interruption_level(self):un_notification_interruption_level_t { // macOS 12
    return objc.msg0<un_notification_interruption_level_t>(self as anyptr, objc.cached_sel(&s_interruptionLevel, 'interruptionLevel'))
}

pub fn un_notification_content_t.relevance_score(self):f64 { // macOS 12
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_relevanceScore, 'relevanceScore'))
}

pub fn un_notification_content_t.filter_criteria(self):foundation.ns_string_t { // macOS 13
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_filterCriteria, 'filterCriteria'))
}

pub fn un_notification_content_t.content_by_updating_with_provider_error(self, anyptr provider, ptr<foundation.ns_error_t> out_error):un_notification_content_t { // macOS 12
    return objc.msg2<un_notification_content_t, anyptr, ptr<foundation.ns_error_t>>(self as anyptr, objc.cached_sel(&s_contentByUpdatingWithProvider_error_, 'contentByUpdatingWithProvider:error:'), provider, out_error)
}

// UNMutableNotificationContent
anyptr c_un_mutable_notification_content_t = null

pub fn un_mutable_notification_content_t.class():anyptr { return objc.cached_class(&c_un_mutable_notification_content_t, LIBRARY, 'UNMutableNotificationContent') }

pub fn un_mutable_notification_content_t.alloc():un_mutable_notification_content_t {
    return objc.msg0<un_mutable_notification_content_t>(un_mutable_notification_content_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_mutable_notification_content_t.new():un_mutable_notification_content_t {
    return objc.msg0<un_mutable_notification_content_t>(un_mutable_notification_content_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_mutable_notification_content_t.init(self):un_mutable_notification_content_t {
    return objc.msg0<un_mutable_notification_content_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn un_mutable_notification_content_t.attachments(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_attachments, 'attachments'))
}

pub fn un_mutable_notification_content_t.set_attachments(self, foundation.ns_array_t attachments) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_setAttachments_, 'setAttachments:'), attachments)
}

pub fn un_mutable_notification_content_t.badge(self):foundation.ns_number_t {
    return objc.msg0<foundation.ns_number_t>(self as anyptr, objc.cached_sel(&s_badge, 'badge'))
}

pub fn un_mutable_notification_content_t.set_badge(self, foundation.ns_number_t badge) {
    objc.msg1<void, foundation.ns_number_t>(self as anyptr, objc.cached_sel(&s_setBadge_, 'setBadge:'), badge)
}

pub fn un_mutable_notification_content_t.body(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_body, 'body'))
}

pub fn un_mutable_notification_content_t.set_body(self, foundation.ns_string_t body) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setBody_, 'setBody:'), body)
}

pub fn un_mutable_notification_content_t.category_identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_categoryIdentifier, 'categoryIdentifier'))
}

pub fn un_mutable_notification_content_t.set_category_identifier(self, foundation.ns_string_t category_identifier) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setCategoryIdentifier_, 'setCategoryIdentifier:'), category_identifier)
}

pub fn un_mutable_notification_content_t.sound(self):un_notification_sound_t {
    return objc.msg0<un_notification_sound_t>(self as anyptr, objc.cached_sel(&s_sound, 'sound'))
}

pub fn un_mutable_notification_content_t.set_sound(self, un_notification_sound_t sound) {
    objc.msg1<void, un_notification_sound_t>(self as anyptr, objc.cached_sel(&s_setSound_, 'setSound:'), sound)
}

pub fn un_mutable_notification_content_t.subtitle(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_subtitle, 'subtitle'))
}

pub fn un_mutable_notification_content_t.set_subtitle(self, foundation.ns_string_t subtitle) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setSubtitle_, 'setSubtitle:'), subtitle)
}

pub fn un_mutable_notification_content_t.thread_identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_threadIdentifier, 'threadIdentifier'))
}

pub fn un_mutable_notification_content_t.set_thread_identifier(self, foundation.ns_string_t thread_identifier) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setThreadIdentifier_, 'setThreadIdentifier:'), thread_identifier)
}

pub fn un_mutable_notification_content_t.title(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_title, 'title'))
}

pub fn un_mutable_notification_content_t.set_title(self, foundation.ns_string_t title) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setTitle_, 'setTitle:'), title)
}

pub fn un_mutable_notification_content_t.user_info(self):foundation.ns_dictionary_t {
    return objc.msg0<foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_userInfo, 'userInfo'))
}

pub fn un_mutable_notification_content_t.set_user_info(self, foundation.ns_dictionary_t user_info) {
    objc.msg1<void, foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_setUserInfo_, 'setUserInfo:'), user_info)
}

pub fn un_mutable_notification_content_t.summary_argument(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_summaryArgument, 'summaryArgument'))
}

pub fn un_mutable_notification_content_t.set_summary_argument(self, foundation.ns_string_t summary_argument) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setSummaryArgument_, 'setSummaryArgument:'), summary_argument)
}

pub fn un_mutable_notification_content_t.summary_argument_count(self):uint {
    return objc.msg0<uint>(self as anyptr, objc.cached_sel(&s_summaryArgumentCount, 'summaryArgumentCount'))
}

pub fn un_mutable_notification_content_t.set_summary_argument_count(self, uint summary_argument_count) {
    objc.msg1<void, uint>(self as anyptr, objc.cached_sel(&s_setSummaryArgumentCount_, 'setSummaryArgumentCount:'), summary_argument_count)
}

pub fn un_mutable_notification_content_t.target_content_identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_targetContentIdentifier, 'targetContentIdentifier'))
}

pub fn un_mutable_notification_content_t.set_target_content_identifier(self, foundation.ns_string_t target_content_identifier) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setTargetContentIdentifier_, 'setTargetContentIdentifier:'), target_content_identifier)
}

pub fn un_mutable_notification_content_t.interruption_level(self):un_notification_interruption_level_t { // macOS 12
    return objc.msg0<un_notification_interruption_level_t>(self as anyptr, objc.cached_sel(&s_interruptionLevel, 'interruptionLevel'))
}

pub fn un_mutable_notification_content_t.set_interruption_level(self, un_notification_interruption_level_t interruption_level) { // macOS 12
    objc.msg1<void, un_notification_interruption_level_t>(self as anyptr, objc.cached_sel(&s_setInterruptionLevel_, 'setInterruptionLevel:'), interruption_level)
}

pub fn un_mutable_notification_content_t.relevance_score(self):f64 { // macOS 12
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_relevanceScore, 'relevanceScore'))
}

pub fn un_mutable_notification_content_t.set_relevance_score(self, f64 relevance_score) { // macOS 12
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setRelevanceScore_, 'setRelevanceScore:'), relevance_score)
}

pub fn un_mutable_notification_content_t.filter_criteria(self):foundation.ns_string_t { // macOS 13
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_filterCriteria, 'filterCriteria'))
}

pub fn un_mutable_notification_content_t.set_filter_criteria(self, foundation.ns_string_t filter_criteria) { // macOS 13
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setFilterCriteria_, 'setFilterCriteria:'), filter_criteria)
}

// UNNotificationAttributedMessageContext, macOS 15
anyptr c_un_notification_attributed_message_context_t = null

pub fn un_notification_attributed_message_context_t.class():anyptr { return objc.cached_class(&c_un_notification_attributed_message_context_t, LIBRARY, 'UNNotificationAttributedMessageContext') }

pub fn un_notification_attributed_message_context_t.alloc():un_notification_attributed_message_context_t {
    return objc.msg0<un_notification_attributed_message_context_t>(un_notification_attributed_message_context_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_attributed_message_context_t.new():un_notification_attributed_message_context_t {
    return objc.msg0<un_notification_attributed_message_context_t>(un_notification_attributed_message_context_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_attributed_message_context_t.context_with_send_message_intent_attributed_content(in_send_message_intent_t send_message_intent, foundation.ns_attributed_string_t attributed_content):un_notification_attributed_message_context_t { // macOS 15
    return objc.msg2<un_notification_attributed_message_context_t, in_send_message_intent_t, foundation.ns_attributed_string_t>(un_notification_attributed_message_context_t.class(), objc.cached_sel(&s_contextWithSendMessageIntent_attributedContent_, 'contextWithSendMessageIntent:attributedContent:'), send_message_intent, attributed_content)
}

// UNNotificationCategory
anyptr c_un_notification_category_t = null

pub fn un_notification_category_t.class():anyptr { return objc.cached_class(&c_un_notification_category_t, LIBRARY, 'UNNotificationCategory') }

pub fn un_notification_category_t.alloc():un_notification_category_t {
    return objc.msg0<un_notification_category_t>(un_notification_category_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_category_t.new():un_notification_category_t {
    return objc.msg0<un_notification_category_t>(un_notification_category_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_category_t.identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_identifier, 'identifier'))
}

pub fn un_notification_category_t.actions(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_actions, 'actions'))
}

pub fn un_notification_category_t.intent_identifiers(self):foundation.ns_array_t {
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_intentIdentifiers, 'intentIdentifiers'))
}

pub fn un_notification_category_t.options(self):un_notification_category_options_t {
    return objc.msg0<un_notification_category_options_t>(self as anyptr, objc.cached_sel(&s_options, 'options'))
}

pub fn un_notification_category_t.hidden_previews_body_placeholder(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_hiddenPreviewsBodyPlaceholder, 'hiddenPreviewsBodyPlaceholder'))
}

pub fn un_notification_category_t.category_summary_format(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_categorySummaryFormat, 'categorySummaryFormat'))
}

pub fn un_notification_category_t.category_with_identifier_actions_intent_identifiers_options(foundation.ns_string_t identifier, foundation.ns_array_t actions, foundation.ns_array_t intent_identifiers, un_notification_category_options_t options):un_notification_category_t {
    return objc.msg4<un_notification_category_t, foundation.ns_string_t, foundation.ns_array_t, foundation.ns_array_t, un_notification_category_options_t>(un_notification_category_t.class(), objc.cached_sel(&s_categoryWithIdentifier_actions_intentIdentifiers_options_, 'categoryWithIdentifier:actions:intentIdentifiers:options:'), identifier, actions, intent_identifiers, options)
}

pub fn un_notification_category_t.category_with_identifier_actions_intent_identifiers_hidden_previews_body_placeholder_options(foundation.ns_string_t identifier, foundation.ns_array_t actions, foundation.ns_array_t intent_identifiers, foundation.ns_string_t hidden_previews_body_placeholder, un_notification_category_options_t options):un_notification_category_t {
    return objc.msg5<un_notification_category_t, foundation.ns_string_t, foundation.ns_array_t, foundation.ns_array_t, foundation.ns_string_t, un_notification_category_options_t>(un_notification_category_t.class(), objc.cached_sel(&s_categoryWithIdentifier_actions_intentIdentifiers_hiddenPreviewsBodyPlaceholder_options_, 'categoryWithIdentifier:actions:intentIdentifiers:hiddenPreviewsBodyPlaceholder:options:'), identifier, actions, intent_identifiers, hidden_previews_body_placeholder, options)
}

pub fn un_notification_category_t.category_with_identifier_actions_intent_identifiers_hidden_previews_body_placeholder_category_summary_format_options(foundation.ns_string_t identifier, foundation.ns_array_t actions, foundation.ns_array_t intent_identifiers, foundation.ns_string_t hidden_previews_body_placeholder, foundation.ns_string_t category_summary_format, un_notification_category_options_t options):un_notification_category_t {
    return objc.msg6<un_notification_category_t, foundation.ns_string_t, foundation.ns_array_t, foundation.ns_array_t, foundation.ns_string_t, foundation.ns_string_t, un_notification_category_options_t>(un_notification_category_t.class(), objc.cached_sel(&s_categoryWithIdentifier_actions_intentIdentifiers_hiddenPreviewsBodyPlaceholder_categorySummaryFormat_options_, 'categoryWithIdentifier:actions:intentIdentifiers:hiddenPreviewsBodyPlaceholder:categorySummaryFormat:options:'), identifier, actions, intent_identifiers, hidden_previews_body_placeholder, category_summary_format, options)
}

// UNNotificationRequest
anyptr c_un_notification_request_t = null

pub fn un_notification_request_t.class():anyptr { return objc.cached_class(&c_un_notification_request_t, LIBRARY, 'UNNotificationRequest') }

pub fn un_notification_request_t.alloc():un_notification_request_t {
    return objc.msg0<un_notification_request_t>(un_notification_request_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_request_t.new():un_notification_request_t {
    return objc.msg0<un_notification_request_t>(un_notification_request_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_request_t.identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_identifier, 'identifier'))
}

pub fn un_notification_request_t.content(self):un_notification_content_t {
    return objc.msg0<un_notification_content_t>(self as anyptr, objc.cached_sel(&s_content, 'content'))
}

pub fn un_notification_request_t.trigger(self):un_notification_trigger_t {
    return objc.msg0<un_notification_trigger_t>(self as anyptr, objc.cached_sel(&s_trigger, 'trigger'))
}

pub fn un_notification_request_t.request_with_identifier_content_trigger(foundation.ns_string_t identifier, un_notification_content_t content, un_notification_trigger_t trigger):un_notification_request_t {
    return objc.msg3<un_notification_request_t, foundation.ns_string_t, un_notification_content_t, un_notification_trigger_t>(un_notification_request_t.class(), objc.cached_sel(&s_requestWithIdentifier_content_trigger_, 'requestWithIdentifier:content:trigger:'), identifier, content, trigger)
}

// UNNotificationResponse
anyptr c_un_notification_response_t = null

pub fn un_notification_response_t.class():anyptr { return objc.cached_class(&c_un_notification_response_t, LIBRARY, 'UNNotificationResponse') }

pub fn un_notification_response_t.alloc():un_notification_response_t {
    return objc.msg0<un_notification_response_t>(un_notification_response_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_response_t.new():un_notification_response_t {
    return objc.msg0<un_notification_response_t>(un_notification_response_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_response_t.notification(self):un_notification_t {
    return objc.msg0<un_notification_t>(self as anyptr, objc.cached_sel(&s_notification, 'notification'))
}

pub fn un_notification_response_t.action_identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_actionIdentifier, 'actionIdentifier'))
}

// UNTextInputNotificationResponse
anyptr c_un_text_input_notification_response_t = null

pub fn un_text_input_notification_response_t.class():anyptr { return objc.cached_class(&c_un_text_input_notification_response_t, LIBRARY, 'UNTextInputNotificationResponse') }

pub fn un_text_input_notification_response_t.alloc():un_text_input_notification_response_t {
    return objc.msg0<un_text_input_notification_response_t>(un_text_input_notification_response_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_text_input_notification_response_t.new():un_text_input_notification_response_t {
    return objc.msg0<un_text_input_notification_response_t>(un_text_input_notification_response_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_text_input_notification_response_t.init(self):un_text_input_notification_response_t {
    return objc.msg0<un_text_input_notification_response_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn un_text_input_notification_response_t.user_text(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_userText, 'userText'))
}

// UNNotificationServiceExtension
anyptr c_un_notification_service_extension_t = null

pub fn un_notification_service_extension_t.class():anyptr { return objc.cached_class(&c_un_notification_service_extension_t, LIBRARY, 'UNNotificationServiceExtension') }

pub fn un_notification_service_extension_t.alloc():un_notification_service_extension_t {
    return objc.msg0<un_notification_service_extension_t>(un_notification_service_extension_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_service_extension_t.new():un_notification_service_extension_t {
    return objc.msg0<un_notification_service_extension_t>(un_notification_service_extension_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_service_extension_t.init(self):un_notification_service_extension_t {
    return objc.msg0<un_notification_service_extension_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn un_notification_service_extension_t.did_receive_notification_request_with_content_handler(self, un_notification_request_t request, fn(un_notification_content_t):void content_handler) {
    var content_handler_block = objc.block1(content_handler, content_handler)
    objc.msg2<void, un_notification_request_t, anyptr>(self as anyptr, objc.cached_sel(&s_didReceiveNotificationRequest_withContentHandler_, 'didReceiveNotificationRequest:withContentHandler:'), request, &content_handler_block as anyptr)
}

pub fn un_notification_service_extension_t.service_extension_time_will_expire(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_serviceExtensionTimeWillExpire, 'serviceExtensionTimeWillExpire'))
}

// UNNotificationSettings
anyptr c_un_notification_settings_t = null

pub fn un_notification_settings_t.class():anyptr { return objc.cached_class(&c_un_notification_settings_t, LIBRARY, 'UNNotificationSettings') }

pub fn un_notification_settings_t.alloc():un_notification_settings_t {
    return objc.msg0<un_notification_settings_t>(un_notification_settings_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_settings_t.new():un_notification_settings_t {
    return objc.msg0<un_notification_settings_t>(un_notification_settings_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_settings_t.authorization_status(self):un_authorization_status_t {
    return objc.msg0<un_authorization_status_t>(self as anyptr, objc.cached_sel(&s_authorizationStatus, 'authorizationStatus'))
}

pub fn un_notification_settings_t.sound_setting(self):un_notification_setting_t {
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_soundSetting, 'soundSetting'))
}

pub fn un_notification_settings_t.badge_setting(self):un_notification_setting_t {
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_badgeSetting, 'badgeSetting'))
}

pub fn un_notification_settings_t.alert_setting(self):un_notification_setting_t {
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_alertSetting, 'alertSetting'))
}

pub fn un_notification_settings_t.notification_center_setting(self):un_notification_setting_t {
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_notificationCenterSetting, 'notificationCenterSetting'))
}

pub fn un_notification_settings_t.lock_screen_setting(self):un_notification_setting_t {
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_lockScreenSetting, 'lockScreenSetting'))
}

pub fn un_notification_settings_t.alert_style(self):un_alert_style_t {
    return objc.msg0<un_alert_style_t>(self as anyptr, objc.cached_sel(&s_alertStyle, 'alertStyle'))
}

pub fn un_notification_settings_t.show_previews_setting(self):un_show_previews_setting_t {
    return objc.msg0<un_show_previews_setting_t>(self as anyptr, objc.cached_sel(&s_showPreviewsSetting, 'showPreviewsSetting'))
}

pub fn un_notification_settings_t.critical_alert_setting(self):un_notification_setting_t {
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_criticalAlertSetting, 'criticalAlertSetting'))
}

pub fn un_notification_settings_t.provides_app_notification_settings(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_providesAppNotificationSettings, 'providesAppNotificationSettings'))
}

pub fn un_notification_settings_t.time_sensitive_setting(self):un_notification_setting_t { // macOS 12
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_timeSensitiveSetting, 'timeSensitiveSetting'))
}

pub fn un_notification_settings_t.scheduled_delivery_setting(self):un_notification_setting_t { // macOS 12
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_scheduledDeliverySetting, 'scheduledDeliverySetting'))
}

pub fn un_notification_settings_t.direct_messages_setting(self):un_notification_setting_t { // macOS 12
    return objc.msg0<un_notification_setting_t>(self as anyptr, objc.cached_sel(&s_directMessagesSetting, 'directMessagesSetting'))
}

// UNNotificationSound
anyptr c_un_notification_sound_t = null

pub fn un_notification_sound_t.class():anyptr { return objc.cached_class(&c_un_notification_sound_t, LIBRARY, 'UNNotificationSound') }

pub fn un_notification_sound_t.alloc():un_notification_sound_t {
    return objc.msg0<un_notification_sound_t>(un_notification_sound_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_sound_t.new():un_notification_sound_t {
    return objc.msg0<un_notification_sound_t>(un_notification_sound_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_sound_t.default_sound():un_notification_sound_t {
    return objc.msg0<un_notification_sound_t>(un_notification_sound_t.class(), objc.cached_sel(&s_defaultSound, 'defaultSound'))
}

pub fn un_notification_sound_t.default_critical_sound():un_notification_sound_t {
    return objc.msg0<un_notification_sound_t>(un_notification_sound_t.class(), objc.cached_sel(&s_defaultCriticalSound, 'defaultCriticalSound'))
}

pub fn un_notification_sound_t.default_critical_sound_with_audio_volume(f32 volume):un_notification_sound_t {
    return objc.msg1<un_notification_sound_t, f32>(un_notification_sound_t.class(), objc.cached_sel(&s_defaultCriticalSoundWithAudioVolume_, 'defaultCriticalSoundWithAudioVolume:'), volume)
}

pub fn un_notification_sound_t.sound_named(foundation.ns_string_t name):un_notification_sound_t {
    return objc.msg1<un_notification_sound_t, foundation.ns_string_t>(un_notification_sound_t.class(), objc.cached_sel(&s_soundNamed_, 'soundNamed:'), name)
}

pub fn un_notification_sound_t.critical_sound_named(foundation.ns_string_t name):un_notification_sound_t {
    return objc.msg1<un_notification_sound_t, foundation.ns_string_t>(un_notification_sound_t.class(), objc.cached_sel(&s_criticalSoundNamed_, 'criticalSoundNamed:'), name)
}

pub fn un_notification_sound_t.critical_sound_named_with_audio_volume(foundation.ns_string_t name, f32 volume):un_notification_sound_t {
    return objc.msg2<un_notification_sound_t, foundation.ns_string_t, f32>(un_notification_sound_t.class(), objc.cached_sel(&s_criticalSoundNamed_withAudioVolume_, 'criticalSoundNamed:withAudioVolume:'), name, volume)
}

// UNNotificationTrigger
anyptr c_un_notification_trigger_t = null

pub fn un_notification_trigger_t.class():anyptr { return objc.cached_class(&c_un_notification_trigger_t, LIBRARY, 'UNNotificationTrigger') }

pub fn un_notification_trigger_t.alloc():un_notification_trigger_t {
    return objc.msg0<un_notification_trigger_t>(un_notification_trigger_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_notification_trigger_t.new():un_notification_trigger_t {
    return objc.msg0<un_notification_trigger_t>(un_notification_trigger_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_notification_trigger_t.repeats(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_repeats, 'repeats'))
}

// UNPushNotificationTrigger
anyptr c_un_push_notification_trigger_t = null

pub fn un_push_notification_trigger_t.class():anyptr { return objc.cached_class(&c_un_push_notification_trigger_t, LIBRARY, 'UNPushNotificationTrigger') }

pub fn un_push_notification_trigger_t.alloc():un_push_notification_trigger_t {
    return objc.msg0<un_push_notification_trigger_t>(un_push_notification_trigger_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_push_notification_trigger_t.new():un_push_notification_trigger_t {
    return objc.msg0<un_push_notification_trigger_t>(un_push_notification_trigger_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_push_notification_trigger_t.init(self):un_push_notification_trigger_t {
    return objc.msg0<un_push_notification_trigger_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

// UNTimeIntervalNotificationTrigger
anyptr c_un_time_interval_notification_trigger_t = null

pub fn un_time_interval_notification_trigger_t.class():anyptr { return objc.cached_class(&c_un_time_interval_notification_trigger_t, LIBRARY, 'UNTimeIntervalNotificationTrigger') }

pub fn un_time_interval_notification_trigger_t.alloc():un_time_interval_notification_trigger_t {
    return objc.msg0<un_time_interval_notification_trigger_t>(un_time_interval_notification_trigger_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_time_interval_notification_trigger_t.new():un_time_interval_notification_trigger_t {
    return objc.msg0<un_time_interval_notification_trigger_t>(un_time_interval_notification_trigger_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_time_interval_notification_trigger_t.init(self):un_time_interval_notification_trigger_t {
    return objc.msg0<un_time_interval_notification_trigger_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn un_time_interval_notification_trigger_t.time_interval(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_timeInterval, 'timeInterval'))
}

pub fn un_time_interval_notification_trigger_t.trigger_with_time_interval_repeats(f64 time_interval, bool repeats):un_time_interval_notification_trigger_t {
    return objc.msg2<un_time_interval_notification_trigger_t, f64, bool>(un_time_interval_notification_trigger_t.class(), objc.cached_sel(&s_triggerWithTimeInterval_repeats_, 'triggerWithTimeInterval:repeats:'), time_interval, repeats)
}

pub fn un_time_interval_notification_trigger_t.next_trigger_date(self):foundation.ns_date_t {
    return objc.msg0<foundation.ns_date_t>(self as anyptr, objc.cached_sel(&s_nextTriggerDate, 'nextTriggerDate'))
}

// UNCalendarNotificationTrigger
anyptr c_un_calendar_notification_trigger_t = null

pub fn un_calendar_notification_trigger_t.class():anyptr { return objc.cached_class(&c_un_calendar_notification_trigger_t, LIBRARY, 'UNCalendarNotificationTrigger') }

pub fn un_calendar_notification_trigger_t.alloc():un_calendar_notification_trigger_t {
    return objc.msg0<un_calendar_notification_trigger_t>(un_calendar_notification_trigger_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_calendar_notification_trigger_t.new():un_calendar_notification_trigger_t {
    return objc.msg0<un_calendar_notification_trigger_t>(un_calendar_notification_trigger_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_calendar_notification_trigger_t.init(self):un_calendar_notification_trigger_t {
    return objc.msg0<un_calendar_notification_trigger_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn un_calendar_notification_trigger_t.date_components(self):foundation.ns_date_components_t {
    return objc.msg0<foundation.ns_date_components_t>(self as anyptr, objc.cached_sel(&s_dateComponents, 'dateComponents'))
}

pub fn un_calendar_notification_trigger_t.trigger_with_date_matching_components_repeats(foundation.ns_date_components_t date_components, bool repeats):un_calendar_notification_trigger_t {
    return objc.msg2<un_calendar_notification_trigger_t, foundation.ns_date_components_t, bool>(un_calendar_notification_trigger_t.class(), objc.cached_sel(&s_triggerWithDateMatchingComponents_repeats_, 'triggerWithDateMatchingComponents:repeats:'), date_components, repeats)
}

pub fn un_calendar_notification_trigger_t.next_trigger_date(self):foundation.ns_date_t {
    return objc.msg0<foundation.ns_date_t>(self as anyptr, objc.cached_sel(&s_nextTriggerDate, 'nextTriggerDate'))
}

// UNUserNotificationCenter
anyptr c_un_user_notification_center_t = null

pub fn un_user_notification_center_t.class():anyptr { return objc.cached_class(&c_un_user_notification_center_t, LIBRARY, 'UNUserNotificationCenter') }

pub fn un_user_notification_center_t.alloc():un_user_notification_center_t {
    return objc.msg0<un_user_notification_center_t>(un_user_notification_center_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn un_user_notification_center_t.new():un_user_notification_center_t {
    return objc.msg0<un_user_notification_center_t>(un_user_notification_center_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn un_user_notification_center_t.delegate(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_delegate, 'delegate'))
}

pub fn un_user_notification_center_t.set_delegate(self, anyptr delegate) {
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_setDelegate_, 'setDelegate:'), delegate)
}

pub fn un_user_notification_center_t.supports_content_extensions(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_supportsContentExtensions, 'supportsContentExtensions'))
}

pub fn un_user_notification_center_t.current_notification_center():un_user_notification_center_t {
    return objc.msg0<un_user_notification_center_t>(un_user_notification_center_t.class(), objc.cached_sel(&s_currentNotificationCenter, 'currentNotificationCenter'))
}

pub fn un_user_notification_center_t.request_authorization_with_options_completion_handler(self, un_authorization_options_t options, fn(bool, foundation.ns_error_t):void completion_handler) {
    var completion_handler_block = objc.block2(completion_handler, completion_handler)
    objc.msg2<void, un_authorization_options_t, anyptr>(self as anyptr, objc.cached_sel(&s_requestAuthorizationWithOptions_completionHandler_, 'requestAuthorizationWithOptions:completionHandler:'), options, &completion_handler_block as anyptr)
}

pub fn un_user_notification_center_t.set_notification_categories(self, foundation.ns_set_t categories) {
    objc.msg1<void, foundation.ns_set_t>(self as anyptr, objc.cached_sel(&s_setNotificationCategories_, 'setNotificationCategories:'), categories)
}

pub fn un_user_notification_center_t.get_notification_categories_with_completion_handler(self, fn(foundation.ns_set_t):void completion_handler) {
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_getNotificationCategoriesWithCompletionHandler_, 'getNotificationCategoriesWithCompletionHandler:'), &completion_handler_block as anyptr)
}

pub fn un_user_notification_center_t.get_notification_settings_with_completion_handler(self, fn(un_notification_settings_t):void completion_handler) {
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_getNotificationSettingsWithCompletionHandler_, 'getNotificationSettingsWithCompletionHandler:'), &completion_handler_block as anyptr)
}

pub fn un_user_notification_center_t.add_notification_request_with_completion_handler(self, un_notification_request_t request, fn(foundation.ns_error_t):void completion_handler) {
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg2<void, un_notification_request_t, anyptr>(self as anyptr, objc.cached_sel(&s_addNotificationRequest_withCompletionHandler_, 'addNotificationRequest:withCompletionHandler:'), request, &completion_handler_block as anyptr)
}

pub fn un_user_notification_center_t.get_pending_notification_requests_with_completion_handler(self, fn(foundation.ns_array_t):void completion_handler) {
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_getPendingNotificationRequestsWithCompletionHandler_, 'getPendingNotificationRequestsWithCompletionHandler:'), &completion_handler_block as anyptr)
}

pub fn un_user_notification_center_t.remove_pending_notification_requests_with_identifiers(self, foundation.ns_array_t identifiers) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_removePendingNotificationRequestsWithIdentifiers_, 'removePendingNotificationRequestsWithIdentifiers:'), identifiers)
}

pub fn un_user_notification_center_t.remove_all_pending_notification_requests(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_removeAllPendingNotificationRequests, 'removeAllPendingNotificationRequests'))
}

pub fn un_user_notification_center_t.get_delivered_notifications_with_completion_handler(self, fn(foundation.ns_array_t):void completion_handler) {
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg1<void, anyptr>(self as anyptr, objc.cached_sel(&s_getDeliveredNotificationsWithCompletionHandler_, 'getDeliveredNotificationsWithCompletionHandler:'), &completion_handler_block as anyptr)
}

pub fn un_user_notification_center_t.remove_delivered_notifications_with_identifiers(self, foundation.ns_array_t identifiers) {
    objc.msg1<void, foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_removeDeliveredNotificationsWithIdentifiers_, 'removeDeliveredNotificationsWithIdentifiers:'), identifiers)
}

pub fn un_user_notification_center_t.remove_all_delivered_notifications(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_removeAllDeliveredNotifications, 'removeAllDeliveredNotifications'))
}

pub fn un_user_notification_center_t.set_badge_count_with_completion_handler(self, int new_badge_count, fn(foundation.ns_error_t):void completion_handler) { // macOS 13
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg2<void, int, anyptr>(self as anyptr, objc.cached_sel(&s_setBadgeCount_withCompletionHandler_, 'setBadgeCount:withCompletionHandler:'), new_badge_count, &completion_handler_block as anyptr)
}

pub fn ns_string_t.localized_user_notification_string_for_key_arguments(foundation.ns_string_t key, foundation.ns_array_t arguments):foundation.ns_string_t {
    return objc.msg2<foundation.ns_string_t, foundation.ns_string_t, foundation.ns_array_t>(foundation.ns_string_t.class(), objc.cached_sel(&s_localizedUserNotificationStringForKey_arguments_, 'localizedUserNotificationStringForKey:arguments:'), key, arguments)
}

// the protocol UNNotificationContentProviding, macOS 12

// the protocol UNUserNotificationCenterDelegate

pub fn un_user_notification_center_delegate_t.user_notification_center_will_present_notification_with_completion_handler(self, un_user_notification_center_t center, un_notification_t notification, fn(un_notification_presentation_options_t):void completion_handler) {
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg3<void, un_user_notification_center_t, un_notification_t, anyptr>(self as anyptr, objc.cached_sel(&s_userNotificationCenter_willPresentNotification_withCompletionHandler_, 'userNotificationCenter:willPresentNotification:withCompletionHandler:'), center, notification, &completion_handler_block as anyptr)
}

pub fn un_user_notification_center_delegate_t.impl_user_notification_center_will_present_notification_with_completion_handler(objc.new_class_t cls, fn(anyptr, objc.sel_t, un_user_notification_center_t, un_notification_t, anyptr):void code) {
    cls.of_protocol('UNUserNotificationCenterDelegate', 'userNotificationCenter:willPresentNotification:withCompletionHandler:', false, code as anyptr)
}

pub fn un_user_notification_center_delegate_t.user_notification_center_did_receive_notification_response_with_completion_handler(self, un_user_notification_center_t center, un_notification_response_t response, fn():void completion_handler) {
    var completion_handler_block = objc.block0(completion_handler, completion_handler)
    objc.msg3<void, un_user_notification_center_t, un_notification_response_t, anyptr>(self as anyptr, objc.cached_sel(&s_userNotificationCenter_didReceiveNotificationResponse_withCompletionHandler_, 'userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:'), center, response, &completion_handler_block as anyptr)
}

pub fn un_user_notification_center_delegate_t.impl_user_notification_center_did_receive_notification_response_with_completion_handler(objc.new_class_t cls, fn(anyptr, objc.sel_t, un_user_notification_center_t, un_notification_response_t, anyptr):void code) {
    cls.of_protocol('UNUserNotificationCenterDelegate', 'userNotificationCenter:didReceiveNotificationResponse:withCompletionHandler:', false, code as anyptr)
}

pub fn un_user_notification_center_delegate_t.user_notification_center_open_settings_for_notification(self, un_user_notification_center_t center, un_notification_t notification) {
    objc.msg2<void, un_user_notification_center_t, un_notification_t>(self as anyptr, objc.cached_sel(&s_userNotificationCenter_openSettingsForNotification_, 'userNotificationCenter:openSettingsForNotification:'), center, notification)
}

pub fn un_user_notification_center_delegate_t.impl_user_notification_center_open_settings_for_notification(objc.new_class_t cls, fn(anyptr, objc.sel_t, un_user_notification_center_t, un_notification_t):void code) {
    cls.of_protocol('UNUserNotificationCenterDelegate', 'userNotificationCenter:openSettingsForNotification:', false, code as anyptr)
}

anyptr g_UNErrorDomain = null

pub fn un_error_domain():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UNErrorDomain, LIBRARY, 'UNErrorDomain') as ptr<foundation.ns_string_t>)
}

anyptr g_UNNotificationAttachmentOptionsTypeHintKey = null

pub fn un_notification_attachment_options_type_hint_key():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UNNotificationAttachmentOptionsTypeHintKey, LIBRARY, 'UNNotificationAttachmentOptionsTypeHintKey') as ptr<foundation.ns_string_t>)
}

anyptr g_UNNotificationAttachmentOptionsThumbnailHiddenKey = null

pub fn un_notification_attachment_options_thumbnail_hidden_key():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UNNotificationAttachmentOptionsThumbnailHiddenKey, LIBRARY, 'UNNotificationAttachmentOptionsThumbnailHiddenKey') as ptr<foundation.ns_string_t>)
}

anyptr g_UNNotificationAttachmentOptionsThumbnailClippingRectKey = null

pub fn un_notification_attachment_options_thumbnail_clipping_rect_key():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UNNotificationAttachmentOptionsThumbnailClippingRectKey, LIBRARY, 'UNNotificationAttachmentOptionsThumbnailClippingRectKey') as ptr<foundation.ns_string_t>)
}

anyptr g_UNNotificationAttachmentOptionsThumbnailTimeKey = null

pub fn un_notification_attachment_options_thumbnail_time_key():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UNNotificationAttachmentOptionsThumbnailTimeKey, LIBRARY, 'UNNotificationAttachmentOptionsThumbnailTimeKey') as ptr<foundation.ns_string_t>)
}

anyptr g_UNNotificationDefaultActionIdentifier = null

pub fn un_notification_default_action_identifier():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UNNotificationDefaultActionIdentifier, LIBRARY, 'UNNotificationDefaultActionIdentifier') as ptr<foundation.ns_string_t>)
}

anyptr g_UNNotificationDismissActionIdentifier = null

pub fn un_notification_dismiss_action_identifier():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UNNotificationDismissActionIdentifier, LIBRARY, 'UNNotificationDismissActionIdentifier') as ptr<foundation.ns_string_t>)
}
