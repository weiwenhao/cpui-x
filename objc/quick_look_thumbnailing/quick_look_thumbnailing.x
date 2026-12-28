mod quick_look_thumbnailing
import objc
import objc.app_kit
import objc.core_graphics
import objc.foundation
import objc.uniform_type_identifiers

// Written by tools/gen.py from the headers of QuickLookThumbnailing. Do not edit.

const LIBRARY = '/System/Library/Frameworks/QuickLookThumbnailing.framework/QuickLookThumbnailing'

// --- types

pub type ql_thumbnail_representation_t = anyptr
pub type ql_thumbnail_representation_type_t = int
pub type ql_thumbnail_provider_t = anyptr
pub type ql_file_thumbnail_request_t = anyptr
pub type ql_thumbnail_reply_t = anyptr
pub type ql_thumbnail_generation_request_t = anyptr
pub type ql_thumbnail_generation_request_representation_types_t = uint
pub type ql_thumbnail_generator_t = anyptr
pub type ql_thumbnail_error_t = int

// --- constants

pub const QL_THUMBNAIL_REPRESENTATION_TYPE_ICON = 0
pub const QL_THUMBNAIL_REPRESENTATION_TYPE_LOW_QUALITY_THUMBNAIL = 1
pub const QL_THUMBNAIL_REPRESENTATION_TYPE_THUMBNAIL = 2
pub const QL_THUMBNAIL_GENERATION_REQUEST_REPRESENTATION_TYPE_ICON = 1
pub const QL_THUMBNAIL_GENERATION_REQUEST_REPRESENTATION_TYPE_LOW_QUALITY_THUMBNAIL = 2
pub const QL_THUMBNAIL_GENERATION_REQUEST_REPRESENTATION_TYPE_THUMBNAIL = 4
pub const QL_THUMBNAIL_GENERATION_REQUEST_REPRESENTATION_TYPE_ALL = -1
pub const QL_THUMBNAIL_ERROR_GENERATION_FAILED = 0
pub const QL_THUMBNAIL_ERROR_SAVING_TO_URL_FAILED = 1
pub const QL_THUMBNAIL_ERROR_NO_CACHED_THUMBNAIL = 2
pub const QL_THUMBNAIL_ERROR_NO_CLOUD_THUMBNAIL = 3
pub const QL_THUMBNAIL_ERROR_REQUEST_INVALID = 4
pub const QL_THUMBNAIL_ERROR_REQUEST_CANCELLED = 5

// --- selectors, once each was used

objc.sel_t s_alloc = null
objc.sel_t s_new = null
objc.sel_t s_init = null
objc.sel_t s_type = null
objc.sel_t s_CGImage = null
objc.sel_t s_NSImage = null
objc.sel_t s_contentRect = null
objc.sel_t s_provideThumbnailForFileRequest_completionHandler_ = null
objc.sel_t s_extensionBadge = null
objc.sel_t s_setExtensionBadge_ = null
objc.sel_t s_replyWithContextSize_drawingBlock_ = null
objc.sel_t s_replyWithContextSize_currentContextDrawingBlock_ = null
objc.sel_t s_replyWithImageFileURL_ = null
objc.sel_t s_maximumSize = null
objc.sel_t s_minimumSize = null
objc.sel_t s_scale = null
objc.sel_t s_fileURL = null
objc.sel_t s_contentType = null
objc.sel_t s_setContentType_ = null
objc.sel_t s_minimumDimension = null
objc.sel_t s_setMinimumDimension_ = null
objc.sel_t s_iconMode = null
objc.sel_t s_setIconMode_ = null
objc.sel_t s_size = null
objc.sel_t s_representationTypes = null
objc.sel_t s_initWithFileAtURL_size_scale_representationTypes_ = null
objc.sel_t s_sharedGenerator = null
objc.sel_t s_generateBestRepresentationForRequest_completionHandler_ = null
objc.sel_t s_generateRepresentationsForRequest_updateHandler_ = null
objc.sel_t s_cancelRequest_ = null
objc.sel_t s_saveBestRepresentationForRequest_toFileAtURL_asContentType_completionHandler_ = null
objc.sel_t s_saveBestRepresentationForRequest_toFileAtURL_withContentType_completionHandler_ = null

// --- classes, protocols and functions

// QLThumbnailRepresentation
anyptr c_ql_thumbnail_representation_t = null

pub fn ql_thumbnail_representation_t.class():anyptr { return objc.cached_class(&c_ql_thumbnail_representation_t, LIBRARY, 'QLThumbnailRepresentation') }

pub fn ql_thumbnail_representation_t.alloc():ql_thumbnail_representation_t {
    return objc.msg0<ql_thumbnail_representation_t>(ql_thumbnail_representation_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ql_thumbnail_representation_t.new():ql_thumbnail_representation_t {
    return objc.msg0<ql_thumbnail_representation_t>(ql_thumbnail_representation_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ql_thumbnail_representation_t.init(self):ql_thumbnail_representation_t {
    return objc.msg0<ql_thumbnail_representation_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ql_thumbnail_representation_t.type_(self):ql_thumbnail_representation_type_t {
    return objc.msg0<ql_thumbnail_representation_type_t>(self as anyptr, objc.cached_sel(&s_type, 'type'))
}

pub fn ql_thumbnail_representation_t.cg_image(self):core_graphics.cg_image_t {
    return objc.msg0<core_graphics.cg_image_t>(self as anyptr, objc.cached_sel(&s_CGImage, 'CGImage'))
}

pub fn ql_thumbnail_representation_t.ns_image(self):app_kit.ns_image_t {
    return objc.msg0<app_kit.ns_image_t>(self as anyptr, objc.cached_sel(&s_NSImage, 'NSImage'))
}

pub fn ql_thumbnail_representation_t.content_rect(self):objc.rect_t { // macOS 12
    return objc.msg0<objc.rect_t>(self as anyptr, objc.cached_sel(&s_contentRect, 'contentRect'))
}

// QLThumbnailProvider
anyptr c_ql_thumbnail_provider_t = null

pub fn ql_thumbnail_provider_t.class():anyptr { return objc.cached_class(&c_ql_thumbnail_provider_t, LIBRARY, 'QLThumbnailProvider') }

pub fn ql_thumbnail_provider_t.alloc():ql_thumbnail_provider_t {
    return objc.msg0<ql_thumbnail_provider_t>(ql_thumbnail_provider_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ql_thumbnail_provider_t.new():ql_thumbnail_provider_t {
    return objc.msg0<ql_thumbnail_provider_t>(ql_thumbnail_provider_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ql_thumbnail_provider_t.init(self):ql_thumbnail_provider_t {
    return objc.msg0<ql_thumbnail_provider_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ql_thumbnail_provider_t.provide_thumbnail_for_file_request_completion_handler(self, ql_file_thumbnail_request_t request, fn(ql_thumbnail_reply_t, foundation.ns_error_t):void handler) {
    var handler_block = objc.block2(handler, handler)
    objc.msg2<void, ql_file_thumbnail_request_t, anyptr>(self as anyptr, objc.cached_sel(&s_provideThumbnailForFileRequest_completionHandler_, 'provideThumbnailForFileRequest:completionHandler:'), request, &handler_block as anyptr)
}

// QLThumbnailReply
anyptr c_ql_thumbnail_reply_t = null

pub fn ql_thumbnail_reply_t.class():anyptr { return objc.cached_class(&c_ql_thumbnail_reply_t, LIBRARY, 'QLThumbnailReply') }

pub fn ql_thumbnail_reply_t.alloc():ql_thumbnail_reply_t {
    return objc.msg0<ql_thumbnail_reply_t>(ql_thumbnail_reply_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ql_thumbnail_reply_t.new():ql_thumbnail_reply_t {
    return objc.msg0<ql_thumbnail_reply_t>(ql_thumbnail_reply_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ql_thumbnail_reply_t.extension_badge(self):foundation.ns_string_t { // macOS 12
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_extensionBadge, 'extensionBadge'))
}

pub fn ql_thumbnail_reply_t.set_extension_badge(self, foundation.ns_string_t extension_badge) { // macOS 12
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setExtensionBadge_, 'setExtensionBadge:'), extension_badge)
}

pub fn ql_thumbnail_reply_t.reply_with_context_size_drawing_block(objc.size_t context_size, fn(core_graphics.cg_context_t):bool drawing_block):ql_thumbnail_reply_t {
    var drawing_block_block = objc.block1(drawing_block, drawing_block)
    return objc.msg2<ql_thumbnail_reply_t, objc.size_t, anyptr>(ql_thumbnail_reply_t.class(), objc.cached_sel(&s_replyWithContextSize_drawingBlock_, 'replyWithContextSize:drawingBlock:'), context_size, &drawing_block_block as anyptr)
}

pub fn ql_thumbnail_reply_t.reply_with_context_size_current_context_drawing_block(objc.size_t context_size, fn():bool drawing_block):ql_thumbnail_reply_t {
    var drawing_block_block = objc.block0(drawing_block, drawing_block)
    return objc.msg2<ql_thumbnail_reply_t, objc.size_t, anyptr>(ql_thumbnail_reply_t.class(), objc.cached_sel(&s_replyWithContextSize_currentContextDrawingBlock_, 'replyWithContextSize:currentContextDrawingBlock:'), context_size, &drawing_block_block as anyptr)
}

pub fn ql_thumbnail_reply_t.reply_with_image_file_url(foundation.ns_url_t file_url):ql_thumbnail_reply_t {
    return objc.msg1<ql_thumbnail_reply_t, foundation.ns_url_t>(ql_thumbnail_reply_t.class(), objc.cached_sel(&s_replyWithImageFileURL_, 'replyWithImageFileURL:'), file_url)
}

// QLFileThumbnailRequest
anyptr c_ql_file_thumbnail_request_t = null

pub fn ql_file_thumbnail_request_t.class():anyptr { return objc.cached_class(&c_ql_file_thumbnail_request_t, LIBRARY, 'QLFileThumbnailRequest') }

pub fn ql_file_thumbnail_request_t.alloc():ql_file_thumbnail_request_t {
    return objc.msg0<ql_file_thumbnail_request_t>(ql_file_thumbnail_request_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ql_file_thumbnail_request_t.new():ql_file_thumbnail_request_t {
    return objc.msg0<ql_file_thumbnail_request_t>(ql_file_thumbnail_request_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ql_file_thumbnail_request_t.init(self):ql_file_thumbnail_request_t {
    return objc.msg0<ql_file_thumbnail_request_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ql_file_thumbnail_request_t.maximum_size(self):objc.size_t {
    return objc.msg0<objc.size_t>(self as anyptr, objc.cached_sel(&s_maximumSize, 'maximumSize'))
}

pub fn ql_file_thumbnail_request_t.minimum_size(self):objc.size_t {
    return objc.msg0<objc.size_t>(self as anyptr, objc.cached_sel(&s_minimumSize, 'minimumSize'))
}

pub fn ql_file_thumbnail_request_t.scale(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_scale, 'scale'))
}

pub fn ql_file_thumbnail_request_t.file_url(self):foundation.ns_url_t {
    return objc.msg0<foundation.ns_url_t>(self as anyptr, objc.cached_sel(&s_fileURL, 'fileURL'))
}

// QLThumbnailGenerationRequest
anyptr c_ql_thumbnail_generation_request_t = null

pub fn ql_thumbnail_generation_request_t.class():anyptr { return objc.cached_class(&c_ql_thumbnail_generation_request_t, LIBRARY, 'QLThumbnailGenerationRequest') }

pub fn ql_thumbnail_generation_request_t.alloc():ql_thumbnail_generation_request_t {
    return objc.msg0<ql_thumbnail_generation_request_t>(ql_thumbnail_generation_request_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ql_thumbnail_generation_request_t.content_type(self):uniform_type_identifiers.ut_type_t {
    return objc.msg0<uniform_type_identifiers.ut_type_t>(self as anyptr, objc.cached_sel(&s_contentType, 'contentType'))
}

pub fn ql_thumbnail_generation_request_t.set_content_type(self, uniform_type_identifiers.ut_type_t content_type) {
    objc.msg1<void, uniform_type_identifiers.ut_type_t>(self as anyptr, objc.cached_sel(&s_setContentType_, 'setContentType:'), content_type)
}

pub fn ql_thumbnail_generation_request_t.minimum_dimension(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_minimumDimension, 'minimumDimension'))
}

pub fn ql_thumbnail_generation_request_t.set_minimum_dimension(self, f64 minimum_dimension) {
    objc.msg1<void, f64>(self as anyptr, objc.cached_sel(&s_setMinimumDimension_, 'setMinimumDimension:'), minimum_dimension)
}

pub fn ql_thumbnail_generation_request_t.icon_mode(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_iconMode, 'iconMode'))
}

pub fn ql_thumbnail_generation_request_t.set_icon_mode(self, bool icon_mode) {
    objc.msg1<void, bool>(self as anyptr, objc.cached_sel(&s_setIconMode_, 'setIconMode:'), icon_mode)
}

pub fn ql_thumbnail_generation_request_t.size(self):objc.size_t {
    return objc.msg0<objc.size_t>(self as anyptr, objc.cached_sel(&s_size, 'size'))
}

pub fn ql_thumbnail_generation_request_t.scale(self):f64 {
    return objc.msg0<f64>(self as anyptr, objc.cached_sel(&s_scale, 'scale'))
}

pub fn ql_thumbnail_generation_request_t.representation_types(self):ql_thumbnail_generation_request_representation_types_t {
    return objc.msg0<ql_thumbnail_generation_request_representation_types_t>(self as anyptr, objc.cached_sel(&s_representationTypes, 'representationTypes'))
}

pub fn ql_thumbnail_generation_request_t.init_with_file_at_url_size_scale_representation_types(self, foundation.ns_url_t url, objc.size_t size, f64 scale, ql_thumbnail_generation_request_representation_types_t representation_types):ql_thumbnail_generation_request_t {
    return objc.msg4<ql_thumbnail_generation_request_t, foundation.ns_url_t, objc.size_t, f64, ql_thumbnail_generation_request_representation_types_t>(self as anyptr, objc.cached_sel(&s_initWithFileAtURL_size_scale_representationTypes_, 'initWithFileAtURL:size:scale:representationTypes:'), url, size, scale, representation_types)
}

// QLThumbnailGenerator
anyptr c_ql_thumbnail_generator_t = null

pub fn ql_thumbnail_generator_t.class():anyptr { return objc.cached_class(&c_ql_thumbnail_generator_t, LIBRARY, 'QLThumbnailGenerator') }

pub fn ql_thumbnail_generator_t.alloc():ql_thumbnail_generator_t {
    return objc.msg0<ql_thumbnail_generator_t>(ql_thumbnail_generator_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ql_thumbnail_generator_t.new():ql_thumbnail_generator_t {
    return objc.msg0<ql_thumbnail_generator_t>(ql_thumbnail_generator_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn ql_thumbnail_generator_t.init(self):ql_thumbnail_generator_t {
    return objc.msg0<ql_thumbnail_generator_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn ql_thumbnail_generator_t.shared_generator():ql_thumbnail_generator_t {
    return objc.msg0<ql_thumbnail_generator_t>(ql_thumbnail_generator_t.class(), objc.cached_sel(&s_sharedGenerator, 'sharedGenerator'))
}

pub fn ql_thumbnail_generator_t.generate_best_representation_for_request_completion_handler(self, ql_thumbnail_generation_request_t request, fn(ql_thumbnail_representation_t, foundation.ns_error_t):void completion_handler) {
    var completion_handler_block = objc.block2(completion_handler, completion_handler)
    objc.msg2<void, ql_thumbnail_generation_request_t, anyptr>(self as anyptr, objc.cached_sel(&s_generateBestRepresentationForRequest_completionHandler_, 'generateBestRepresentationForRequest:completionHandler:'), request, &completion_handler_block as anyptr)
}

pub fn ql_thumbnail_generator_t.generate_representations_for_request_update_handler(self, ql_thumbnail_generation_request_t request, fn(ql_thumbnail_representation_t, ql_thumbnail_representation_type_t, foundation.ns_error_t):void update_handler) {
    var update_handler_block = objc.block3(update_handler, update_handler)
    objc.msg2<void, ql_thumbnail_generation_request_t, anyptr>(self as anyptr, objc.cached_sel(&s_generateRepresentationsForRequest_updateHandler_, 'generateRepresentationsForRequest:updateHandler:'), request, &update_handler_block as anyptr)
}

pub fn ql_thumbnail_generator_t.cancel_request(self, ql_thumbnail_generation_request_t request) {
    objc.msg1<void, ql_thumbnail_generation_request_t>(self as anyptr, objc.cached_sel(&s_cancelRequest_, 'cancelRequest:'), request)
}

pub fn ql_thumbnail_generator_t.save_best_representation_for_request_to_file_at_url_as_content_type_completion_handler(self, ql_thumbnail_generation_request_t request, foundation.ns_url_t file_url, uniform_type_identifiers.ut_type_t content_type, fn(foundation.ns_error_t):void completion_handler) {
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg4<void, ql_thumbnail_generation_request_t, foundation.ns_url_t, uniform_type_identifiers.ut_type_t, anyptr>(self as anyptr, objc.cached_sel(&s_saveBestRepresentationForRequest_toFileAtURL_asContentType_completionHandler_, 'saveBestRepresentationForRequest:toFileAtURL:asContentType:completionHandler:'), request, file_url, content_type, &completion_handler_block as anyptr)
}

pub fn ql_thumbnail_generator_t.save_best_representation_for_request_to_file_at_url_with_content_type_completion_handler(self, ql_thumbnail_generation_request_t request, foundation.ns_url_t file_url, foundation.ns_string_t content_type, fn(foundation.ns_error_t):void completion_handler) {
    var completion_handler_block = objc.block1(completion_handler, completion_handler)
    objc.msg4<void, ql_thumbnail_generation_request_t, foundation.ns_url_t, foundation.ns_string_t, anyptr>(self as anyptr, objc.cached_sel(&s_saveBestRepresentationForRequest_toFileAtURL_withContentType_completionHandler_, 'saveBestRepresentationForRequest:toFileAtURL:withContentType:completionHandler:'), request, file_url, content_type, &completion_handler_block as anyptr)
}

anyptr g_QLThumbnailErrorDomain = null

pub fn ql_thumbnail_error_domain():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_QLThumbnailErrorDomain, LIBRARY, 'QLThumbnailErrorDomain') as ptr<foundation.ns_string_t>)
}
