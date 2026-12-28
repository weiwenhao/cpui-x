mod image_io
import objc
import objc.core_foundation
import objc.core_graphics

// Written by tools/gen.py from the headers of ImageIO. Do not edit.

const LIBRARY = '/System/Library/Frameworks/ImageIO.framework/ImageIO'

// --- types

pub type cg_image_source_t = anyptr
pub type cg_image_metadata_t = anyptr
pub type cg_mutable_image_metadata_t = anyptr
pub type cg_image_metadata_tag_t = anyptr
pub type cg_image_metadata_type_t = i32
pub type cg_image_metadata_errors_t = i32
pub type cg_image_source_status_t = i32
pub type cg_image_destination_t = anyptr
pub type cg_image_property_orientation_t = u32
pub type cg_image_property_tga_compression_t = u32
pub type cg_image_animation_status_t = i32

// --- constants

pub const CG_IMAGE_METADATA_TYPE_INVALID = -1
pub const CG_IMAGE_METADATA_TYPE_DEFAULT = 0
pub const CG_IMAGE_METADATA_TYPE_STRING = 1
pub const CG_IMAGE_METADATA_TYPE_ARRAY_UNORDERED = 2
pub const CG_IMAGE_METADATA_TYPE_ARRAY_ORDERED = 3
pub const CG_IMAGE_METADATA_TYPE_ALTERNATE_ARRAY = 4
pub const CG_IMAGE_METADATA_TYPE_ALTERNATE_TEXT = 5
pub const CG_IMAGE_METADATA_TYPE_STRUCTURE = 6
pub const CG_IMAGE_METADATA_ERROR_UNKNOWN = 0
pub const CG_IMAGE_METADATA_ERROR_UNSUPPORTED_FORMAT = 1
pub const CG_IMAGE_METADATA_ERROR_BAD_ARGUMENT = 2
pub const CG_IMAGE_METADATA_ERROR_CONFLICTING_ARGUMENTS = 3
pub const CG_IMAGE_METADATA_ERROR_PREFIX_CONFLICT = 4
pub const CG_IMAGE_STATUS_UNEXPECTED_EOF = -5
pub const CG_IMAGE_STATUS_INVALID_DATA = -4
pub const CG_IMAGE_STATUS_UNKNOWN_TYPE = -3
pub const CG_IMAGE_STATUS_READING_HEADER = -2
pub const CG_IMAGE_STATUS_INCOMPLETE = -1
pub const CG_IMAGE_STATUS_COMPLETE = 0
pub const CG_IMAGE_PROPERTY_ORIENTATION_UP = 1
pub const CG_IMAGE_PROPERTY_ORIENTATION_UP_MIRRORED = 2
pub const CG_IMAGE_PROPERTY_ORIENTATION_DOWN = 3
pub const CG_IMAGE_PROPERTY_ORIENTATION_DOWN_MIRRORED = 4
pub const CG_IMAGE_PROPERTY_ORIENTATION_LEFT_MIRRORED = 5
pub const CG_IMAGE_PROPERTY_ORIENTATION_RIGHT = 6
pub const CG_IMAGE_PROPERTY_ORIENTATION_RIGHT_MIRRORED = 7
pub const CG_IMAGE_PROPERTY_ORIENTATION_LEFT = 8
pub const CG_IMAGE_TGA_COMPRESSION_NONE = 0
pub const CG_IMAGE_TGA_COMPRESSION_RLE = 1
pub const CG_IMAGE_ANIMATION_STATUS_PARAMETER_ERROR = -22140
pub const CG_IMAGE_ANIMATION_STATUS_CORRUPT_INPUT_IMAGE = -22141
pub const CG_IMAGE_ANIMATION_STATUS_UNSUPPORTED_FORMAT = -22142
pub const CG_IMAGE_ANIMATION_STATUS_INCOMPLETE_INPUT_IMAGE = -22143
pub const CG_IMAGE_ANIMATION_STATUS_ALLOCATION_FAILURE = -22144

// --- classes, protocols and functions

anyptr g_CGImageMetadataGetTypeID = null

pub fn cg_image_metadata_get_type_id():u64 {
    objc.cached_symbol(&g_CGImageMetadataGetTypeID, LIBRARY, 'CGImageMetadataGetTypeID')
    var call = (&g_CGImageMetadataGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGImageMetadataCreateMutable = null

pub fn cg_image_metadata_create_mutable():cg_mutable_image_metadata_t {
    objc.cached_symbol(&g_CGImageMetadataCreateMutable, LIBRARY, 'CGImageMetadataCreateMutable')
    var call = (&g_CGImageMetadataCreateMutable as anyptr) as fn():cg_mutable_image_metadata_t
    return call()
}

anyptr g_CGImageMetadataCreateMutableCopy = null

pub fn cg_image_metadata_create_mutable_copy(cg_image_metadata_t metadata):cg_mutable_image_metadata_t {
    objc.cached_symbol(&g_CGImageMetadataCreateMutableCopy, LIBRARY, 'CGImageMetadataCreateMutableCopy')
    var call = (&g_CGImageMetadataCreateMutableCopy as anyptr) as fn(cg_image_metadata_t):cg_mutable_image_metadata_t
    return call(metadata)
}

anyptr g_CGImageMetadataTagGetTypeID = null

pub fn cg_image_metadata_tag_get_type_id():u64 {
    objc.cached_symbol(&g_CGImageMetadataTagGetTypeID, LIBRARY, 'CGImageMetadataTagGetTypeID')
    var call = (&g_CGImageMetadataTagGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCGImageMetadataNamespaceExif = null

pub fn cg_image_metadata_namespace_exif():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceExif, LIBRARY, 'kCGImageMetadataNamespaceExif') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespaceExifAux = null

pub fn cg_image_metadata_namespace_exif_aux():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceExifAux, LIBRARY, 'kCGImageMetadataNamespaceExifAux') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespaceExifEX = null

pub fn cg_image_metadata_namespace_exif_ex():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceExifEX, LIBRARY, 'kCGImageMetadataNamespaceExifEX') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespaceDublinCore = null

pub fn cg_image_metadata_namespace_dublin_core():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceDublinCore, LIBRARY, 'kCGImageMetadataNamespaceDublinCore') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespaceIPTCCore = null

pub fn cg_image_metadata_namespace_iptc_core():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceIPTCCore, LIBRARY, 'kCGImageMetadataNamespaceIPTCCore') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespaceIPTCExtension = null

pub fn cg_image_metadata_namespace_iptc_extension():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceIPTCExtension, LIBRARY, 'kCGImageMetadataNamespaceIPTCExtension') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespacePhotoshop = null

pub fn cg_image_metadata_namespace_photoshop():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespacePhotoshop, LIBRARY, 'kCGImageMetadataNamespacePhotoshop') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespaceTIFF = null

pub fn cg_image_metadata_namespace_tiff():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceTIFF, LIBRARY, 'kCGImageMetadataNamespaceTIFF') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespaceXMPBasic = null

pub fn cg_image_metadata_namespace_xmp_basic():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceXMPBasic, LIBRARY, 'kCGImageMetadataNamespaceXMPBasic') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataNamespaceXMPRights = null

pub fn cg_image_metadata_namespace_xmp_rights():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataNamespaceXMPRights, LIBRARY, 'kCGImageMetadataNamespaceXMPRights') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixExif = null

pub fn cg_image_metadata_prefix_exif():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixExif, LIBRARY, 'kCGImageMetadataPrefixExif') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixExifAux = null

pub fn cg_image_metadata_prefix_exif_aux():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixExifAux, LIBRARY, 'kCGImageMetadataPrefixExifAux') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixExifEX = null

pub fn cg_image_metadata_prefix_exif_ex():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixExifEX, LIBRARY, 'kCGImageMetadataPrefixExifEX') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixDublinCore = null

pub fn cg_image_metadata_prefix_dublin_core():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixDublinCore, LIBRARY, 'kCGImageMetadataPrefixDublinCore') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixIPTCCore = null

pub fn cg_image_metadata_prefix_iptc_core():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixIPTCCore, LIBRARY, 'kCGImageMetadataPrefixIPTCCore') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixIPTCExtension = null

pub fn cg_image_metadata_prefix_iptc_extension():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixIPTCExtension, LIBRARY, 'kCGImageMetadataPrefixIPTCExtension') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixPhotoshop = null

pub fn cg_image_metadata_prefix_photoshop():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixPhotoshop, LIBRARY, 'kCGImageMetadataPrefixPhotoshop') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixTIFF = null

pub fn cg_image_metadata_prefix_tiff():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixTIFF, LIBRARY, 'kCGImageMetadataPrefixTIFF') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixXMPBasic = null

pub fn cg_image_metadata_prefix_xmp_basic():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixXMPBasic, LIBRARY, 'kCGImageMetadataPrefixXMPBasic') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataPrefixXMPRights = null

pub fn cg_image_metadata_prefix_xmp_rights():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataPrefixXMPRights, LIBRARY, 'kCGImageMetadataPrefixXMPRights') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGImageMetadataTagCreate = null

pub fn cg_image_metadata_tag_create(core_foundation.cf_string_t xmlns, core_foundation.cf_string_t prefix, core_foundation.cf_string_t name, cg_image_metadata_type_t type_, anyptr value):cg_image_metadata_tag_t {
    objc.cached_symbol(&g_CGImageMetadataTagCreate, LIBRARY, 'CGImageMetadataTagCreate')
    var call = (&g_CGImageMetadataTagCreate as anyptr) as fn(core_foundation.cf_string_t, core_foundation.cf_string_t, core_foundation.cf_string_t, cg_image_metadata_type_t, anyptr):cg_image_metadata_tag_t
    return call(xmlns, prefix, name, type_, value)
}

anyptr g_CGImageMetadataTagCopyNamespace = null

pub fn cg_image_metadata_tag_copy_namespace(cg_image_metadata_tag_t tag):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGImageMetadataTagCopyNamespace, LIBRARY, 'CGImageMetadataTagCopyNamespace')
    var call = (&g_CGImageMetadataTagCopyNamespace as anyptr) as fn(cg_image_metadata_tag_t):core_foundation.cf_string_t
    return call(tag)
}

anyptr g_CGImageMetadataTagCopyPrefix = null

pub fn cg_image_metadata_tag_copy_prefix(cg_image_metadata_tag_t tag):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGImageMetadataTagCopyPrefix, LIBRARY, 'CGImageMetadataTagCopyPrefix')
    var call = (&g_CGImageMetadataTagCopyPrefix as anyptr) as fn(cg_image_metadata_tag_t):core_foundation.cf_string_t
    return call(tag)
}

anyptr g_CGImageMetadataTagCopyName = null

pub fn cg_image_metadata_tag_copy_name(cg_image_metadata_tag_t tag):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGImageMetadataTagCopyName, LIBRARY, 'CGImageMetadataTagCopyName')
    var call = (&g_CGImageMetadataTagCopyName as anyptr) as fn(cg_image_metadata_tag_t):core_foundation.cf_string_t
    return call(tag)
}

anyptr g_CGImageMetadataTagCopyValue = null

pub fn cg_image_metadata_tag_copy_value(cg_image_metadata_tag_t tag):anyptr {
    objc.cached_symbol(&g_CGImageMetadataTagCopyValue, LIBRARY, 'CGImageMetadataTagCopyValue')
    var call = (&g_CGImageMetadataTagCopyValue as anyptr) as fn(cg_image_metadata_tag_t):anyptr
    return call(tag)
}

anyptr g_CGImageMetadataTagGetType = null

pub fn cg_image_metadata_tag_get_type(cg_image_metadata_tag_t tag):cg_image_metadata_type_t {
    objc.cached_symbol(&g_CGImageMetadataTagGetType, LIBRARY, 'CGImageMetadataTagGetType')
    var call = (&g_CGImageMetadataTagGetType as anyptr) as fn(cg_image_metadata_tag_t):cg_image_metadata_type_t
    return call(tag)
}

anyptr g_CGImageMetadataTagCopyQualifiers = null

pub fn cg_image_metadata_tag_copy_qualifiers(cg_image_metadata_tag_t tag):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGImageMetadataTagCopyQualifiers, LIBRARY, 'CGImageMetadataTagCopyQualifiers')
    var call = (&g_CGImageMetadataTagCopyQualifiers as anyptr) as fn(cg_image_metadata_tag_t):core_foundation.cf_array_t
    return call(tag)
}

anyptr g_CGImageMetadataCopyTags = null

pub fn cg_image_metadata_copy_tags(cg_image_metadata_t metadata):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGImageMetadataCopyTags, LIBRARY, 'CGImageMetadataCopyTags')
    var call = (&g_CGImageMetadataCopyTags as anyptr) as fn(cg_image_metadata_t):core_foundation.cf_array_t
    return call(metadata)
}

anyptr g_CGImageMetadataCopyTagWithPath = null

pub fn cg_image_metadata_copy_tag_with_path(cg_image_metadata_t metadata, cg_image_metadata_tag_t parent, core_foundation.cf_string_t path):cg_image_metadata_tag_t {
    objc.cached_symbol(&g_CGImageMetadataCopyTagWithPath, LIBRARY, 'CGImageMetadataCopyTagWithPath')
    var call = (&g_CGImageMetadataCopyTagWithPath as anyptr) as fn(cg_image_metadata_t, cg_image_metadata_tag_t, core_foundation.cf_string_t):cg_image_metadata_tag_t
    return call(metadata, parent, path)
}

anyptr g_CGImageMetadataCopyStringValueWithPath = null

pub fn cg_image_metadata_copy_string_value_with_path(cg_image_metadata_t metadata, cg_image_metadata_tag_t parent, core_foundation.cf_string_t path):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGImageMetadataCopyStringValueWithPath, LIBRARY, 'CGImageMetadataCopyStringValueWithPath')
    var call = (&g_CGImageMetadataCopyStringValueWithPath as anyptr) as fn(cg_image_metadata_t, cg_image_metadata_tag_t, core_foundation.cf_string_t):core_foundation.cf_string_t
    return call(metadata, parent, path)
}

anyptr g_CGImageMetadataRegisterNamespaceForPrefix = null

pub fn cg_image_metadata_register_namespace_for_prefix(cg_mutable_image_metadata_t metadata, core_foundation.cf_string_t xmlns, core_foundation.cf_string_t prefix, ptr<core_foundation.cf_error_t> err):bool {
    objc.cached_symbol(&g_CGImageMetadataRegisterNamespaceForPrefix, LIBRARY, 'CGImageMetadataRegisterNamespaceForPrefix')
    var call = (&g_CGImageMetadataRegisterNamespaceForPrefix as anyptr) as fn(cg_mutable_image_metadata_t, core_foundation.cf_string_t, core_foundation.cf_string_t, ptr<core_foundation.cf_error_t>):bool
    return call(metadata, xmlns, prefix, err)
}

anyptr g_CGImageMetadataSetTagWithPath = null

pub fn cg_image_metadata_set_tag_with_path(cg_mutable_image_metadata_t metadata, cg_image_metadata_tag_t parent, core_foundation.cf_string_t path, cg_image_metadata_tag_t tag):bool {
    objc.cached_symbol(&g_CGImageMetadataSetTagWithPath, LIBRARY, 'CGImageMetadataSetTagWithPath')
    var call = (&g_CGImageMetadataSetTagWithPath as anyptr) as fn(cg_mutable_image_metadata_t, cg_image_metadata_tag_t, core_foundation.cf_string_t, cg_image_metadata_tag_t):bool
    return call(metadata, parent, path, tag)
}

anyptr g_CGImageMetadataSetValueWithPath = null

pub fn cg_image_metadata_set_value_with_path(cg_mutable_image_metadata_t metadata, cg_image_metadata_tag_t parent, core_foundation.cf_string_t path, anyptr value):bool {
    objc.cached_symbol(&g_CGImageMetadataSetValueWithPath, LIBRARY, 'CGImageMetadataSetValueWithPath')
    var call = (&g_CGImageMetadataSetValueWithPath as anyptr) as fn(cg_mutable_image_metadata_t, cg_image_metadata_tag_t, core_foundation.cf_string_t, anyptr):bool
    return call(metadata, parent, path, value)
}

anyptr g_CGImageMetadataRemoveTagWithPath = null

pub fn cg_image_metadata_remove_tag_with_path(cg_mutable_image_metadata_t metadata, cg_image_metadata_tag_t parent, core_foundation.cf_string_t path):bool {
    objc.cached_symbol(&g_CGImageMetadataRemoveTagWithPath, LIBRARY, 'CGImageMetadataRemoveTagWithPath')
    var call = (&g_CGImageMetadataRemoveTagWithPath as anyptr) as fn(cg_mutable_image_metadata_t, cg_image_metadata_tag_t, core_foundation.cf_string_t):bool
    return call(metadata, parent, path)
}

anyptr g_CGImageMetadataEnumerateTagsUsingBlock = null

pub fn cg_image_metadata_enumerate_tags_using_block(cg_image_metadata_t metadata, core_foundation.cf_string_t root_path, core_foundation.cf_dictionary_t options, fn(core_foundation.cf_string_t, cg_image_metadata_tag_t):bool block) {
    objc.cached_symbol(&g_CGImageMetadataEnumerateTagsUsingBlock, LIBRARY, 'CGImageMetadataEnumerateTagsUsingBlock')
    var call = (&g_CGImageMetadataEnumerateTagsUsingBlock as anyptr) as fn(cg_image_metadata_t, core_foundation.cf_string_t, core_foundation.cf_dictionary_t, anyptr):void
    var block_block = objc.block2(block, block)
    call(metadata, root_path, options, &block_block as anyptr)
}

anyptr g_kCGImageMetadataEnumerateRecursively = null

pub fn cg_image_metadata_enumerate_recursively():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataEnumerateRecursively, LIBRARY, 'kCGImageMetadataEnumerateRecursively') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGImageMetadataCopyTagMatchingImageProperty = null

pub fn cg_image_metadata_copy_tag_matching_image_property(cg_image_metadata_t metadata, core_foundation.cf_string_t dictionary_name, core_foundation.cf_string_t property_name):cg_image_metadata_tag_t {
    objc.cached_symbol(&g_CGImageMetadataCopyTagMatchingImageProperty, LIBRARY, 'CGImageMetadataCopyTagMatchingImageProperty')
    var call = (&g_CGImageMetadataCopyTagMatchingImageProperty as anyptr) as fn(cg_image_metadata_t, core_foundation.cf_string_t, core_foundation.cf_string_t):cg_image_metadata_tag_t
    return call(metadata, dictionary_name, property_name)
}

anyptr g_CGImageMetadataSetValueMatchingImageProperty = null

pub fn cg_image_metadata_set_value_matching_image_property(cg_mutable_image_metadata_t metadata, core_foundation.cf_string_t dictionary_name, core_foundation.cf_string_t property_name, anyptr value):bool {
    objc.cached_symbol(&g_CGImageMetadataSetValueMatchingImageProperty, LIBRARY, 'CGImageMetadataSetValueMatchingImageProperty')
    var call = (&g_CGImageMetadataSetValueMatchingImageProperty as anyptr) as fn(cg_mutable_image_metadata_t, core_foundation.cf_string_t, core_foundation.cf_string_t, anyptr):bool
    return call(metadata, dictionary_name, property_name, value)
}

anyptr g_CGImageMetadataCreateXMPData = null

pub fn cg_image_metadata_create_xmp_data(cg_image_metadata_t metadata, core_foundation.cf_dictionary_t options):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CGImageMetadataCreateXMPData, LIBRARY, 'CGImageMetadataCreateXMPData')
    var call = (&g_CGImageMetadataCreateXMPData as anyptr) as fn(cg_image_metadata_t, core_foundation.cf_dictionary_t):core_foundation.cf_data_t
    return call(metadata, options)
}

anyptr g_CGImageMetadataCreateFromXMPData = null

pub fn cg_image_metadata_create_from_xmp_data(core_foundation.cf_data_t data):cg_image_metadata_t {
    objc.cached_symbol(&g_CGImageMetadataCreateFromXMPData, LIBRARY, 'CGImageMetadataCreateFromXMPData')
    var call = (&g_CGImageMetadataCreateFromXMPData as anyptr) as fn(core_foundation.cf_data_t):cg_image_metadata_t
    return call(data)
}

anyptr g_kCFErrorDomainCGImageMetadata = null

pub fn cf_error_domain_cg_image_metadata():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorDomainCGImageMetadata, LIBRARY, 'kCFErrorDomainCGImageMetadata') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceTypeIdentifierHint = null

pub fn cg_image_source_type_identifier_hint():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceTypeIdentifierHint, LIBRARY, 'kCGImageSourceTypeIdentifierHint') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceAllowableTypes = null

pub fn cg_image_source_allowable_types():core_foundation.cf_string_t { // macOS 27
    return *(objc.cached_symbol(&g_kCGImageSourceAllowableTypes, LIBRARY, 'kCGImageSourceAllowableTypes') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceShouldCache = null

pub fn cg_image_source_should_cache():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceShouldCache, LIBRARY, 'kCGImageSourceShouldCache') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceShouldCacheImmediately = null

pub fn cg_image_source_should_cache_immediately():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceShouldCacheImmediately, LIBRARY, 'kCGImageSourceShouldCacheImmediately') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceShouldAllowFloat = null

pub fn cg_image_source_should_allow_float():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceShouldAllowFloat, LIBRARY, 'kCGImageSourceShouldAllowFloat') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourcePrioritizeQuality = null

pub fn cg_image_source_prioritize_quality():core_foundation.cf_string_t { // macOS 27
    return *(objc.cached_symbol(&g_kCGImageSourcePrioritizeQuality, LIBRARY, 'kCGImageSourcePrioritizeQuality') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceCreateThumbnailFromImageIfAbsent = null

pub fn cg_image_source_create_thumbnail_from_image_if_absent():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceCreateThumbnailFromImageIfAbsent, LIBRARY, 'kCGImageSourceCreateThumbnailFromImageIfAbsent') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceCreateThumbnailFromImageAlways = null

pub fn cg_image_source_create_thumbnail_from_image_always():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceCreateThumbnailFromImageAlways, LIBRARY, 'kCGImageSourceCreateThumbnailFromImageAlways') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceThumbnailMaxPixelSize = null

pub fn cg_image_source_thumbnail_max_pixel_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceThumbnailMaxPixelSize, LIBRARY, 'kCGImageSourceThumbnailMaxPixelSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceCreateThumbnailWithTransform = null

pub fn cg_image_source_create_thumbnail_with_transform():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceCreateThumbnailWithTransform, LIBRARY, 'kCGImageSourceCreateThumbnailWithTransform') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceSubsampleFactor = null

pub fn cg_image_source_subsample_factor():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageSourceSubsampleFactor, LIBRARY, 'kCGImageSourceSubsampleFactor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGImageSourceGetTypeID = null

pub fn cg_image_source_get_type_id():u64 {
    objc.cached_symbol(&g_CGImageSourceGetTypeID, LIBRARY, 'CGImageSourceGetTypeID')
    var call = (&g_CGImageSourceGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGImageSourceCopyTypeIdentifiers = null

pub fn cg_image_source_copy_type_identifiers():core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGImageSourceCopyTypeIdentifiers, LIBRARY, 'CGImageSourceCopyTypeIdentifiers')
    var call = (&g_CGImageSourceCopyTypeIdentifiers as anyptr) as fn():core_foundation.cf_array_t
    return call()
}

anyptr g_CGImageSourceCreateWithDataProvider = null

pub fn cg_image_source_create_with_data_provider(core_graphics.cg_data_provider_t provider, core_foundation.cf_dictionary_t options):cg_image_source_t {
    objc.cached_symbol(&g_CGImageSourceCreateWithDataProvider, LIBRARY, 'CGImageSourceCreateWithDataProvider')
    var call = (&g_CGImageSourceCreateWithDataProvider as anyptr) as fn(core_graphics.cg_data_provider_t, core_foundation.cf_dictionary_t):cg_image_source_t
    return call(provider, options)
}

anyptr g_CGImageSourceCreateWithData = null

pub fn cg_image_source_create_with_data(core_foundation.cf_data_t data, core_foundation.cf_dictionary_t options):cg_image_source_t {
    objc.cached_symbol(&g_CGImageSourceCreateWithData, LIBRARY, 'CGImageSourceCreateWithData')
    var call = (&g_CGImageSourceCreateWithData as anyptr) as fn(core_foundation.cf_data_t, core_foundation.cf_dictionary_t):cg_image_source_t
    return call(data, options)
}

anyptr g_CGImageSourceCreateWithURL = null

pub fn cg_image_source_create_with_url(core_foundation.cf_url_t url, core_foundation.cf_dictionary_t options):cg_image_source_t {
    objc.cached_symbol(&g_CGImageSourceCreateWithURL, LIBRARY, 'CGImageSourceCreateWithURL')
    var call = (&g_CGImageSourceCreateWithURL as anyptr) as fn(core_foundation.cf_url_t, core_foundation.cf_dictionary_t):cg_image_source_t
    return call(url, options)
}

anyptr g_CGImageSourceGetType = null

pub fn cg_image_source_get_type(cg_image_source_t isrc):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGImageSourceGetType, LIBRARY, 'CGImageSourceGetType')
    var call = (&g_CGImageSourceGetType as anyptr) as fn(cg_image_source_t):core_foundation.cf_string_t
    return call(isrc)
}

anyptr g_CGImageSourceGetCount = null

pub fn cg_image_source_get_count(cg_image_source_t isrc):u64 {
    objc.cached_symbol(&g_CGImageSourceGetCount, LIBRARY, 'CGImageSourceGetCount')
    var call = (&g_CGImageSourceGetCount as anyptr) as fn(cg_image_source_t):u64
    return call(isrc)
}

anyptr g_CGImageSourceCopyProperties = null

pub fn cg_image_source_copy_properties(cg_image_source_t isrc, core_foundation.cf_dictionary_t options):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGImageSourceCopyProperties, LIBRARY, 'CGImageSourceCopyProperties')
    var call = (&g_CGImageSourceCopyProperties as anyptr) as fn(cg_image_source_t, core_foundation.cf_dictionary_t):core_foundation.cf_dictionary_t
    return call(isrc, options)
}

anyptr g_CGImageSourceCopyPropertiesAtIndex = null

pub fn cg_image_source_copy_properties_at_index(cg_image_source_t isrc, u64 index, core_foundation.cf_dictionary_t options):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGImageSourceCopyPropertiesAtIndex, LIBRARY, 'CGImageSourceCopyPropertiesAtIndex')
    var call = (&g_CGImageSourceCopyPropertiesAtIndex as anyptr) as fn(cg_image_source_t, u64, core_foundation.cf_dictionary_t):core_foundation.cf_dictionary_t
    return call(isrc, index, options)
}

anyptr g_CGImageSourceCopyMetadataAtIndex = null

pub fn cg_image_source_copy_metadata_at_index(cg_image_source_t isrc, u64 index, core_foundation.cf_dictionary_t options):cg_image_metadata_t {
    objc.cached_symbol(&g_CGImageSourceCopyMetadataAtIndex, LIBRARY, 'CGImageSourceCopyMetadataAtIndex')
    var call = (&g_CGImageSourceCopyMetadataAtIndex as anyptr) as fn(cg_image_source_t, u64, core_foundation.cf_dictionary_t):cg_image_metadata_t
    return call(isrc, index, options)
}

anyptr g_CGImageSourceCreateImageAtIndex = null

pub fn cg_image_source_create_image_at_index(cg_image_source_t isrc, u64 index, core_foundation.cf_dictionary_t options):core_graphics.cg_image_t {
    objc.cached_symbol(&g_CGImageSourceCreateImageAtIndex, LIBRARY, 'CGImageSourceCreateImageAtIndex')
    var call = (&g_CGImageSourceCreateImageAtIndex as anyptr) as fn(cg_image_source_t, u64, core_foundation.cf_dictionary_t):core_graphics.cg_image_t
    return call(isrc, index, options)
}

anyptr g_CGImageSourceRemoveCacheAtIndex = null

pub fn cg_image_source_remove_cache_at_index(cg_image_source_t isrc, u64 index) {
    objc.cached_symbol(&g_CGImageSourceRemoveCacheAtIndex, LIBRARY, 'CGImageSourceRemoveCacheAtIndex')
    var call = (&g_CGImageSourceRemoveCacheAtIndex as anyptr) as fn(cg_image_source_t, u64):void
    call(isrc, index)
}

anyptr g_CGImageSourceCreateThumbnailAtIndex = null

pub fn cg_image_source_create_thumbnail_at_index(cg_image_source_t isrc, u64 index, core_foundation.cf_dictionary_t options):core_graphics.cg_image_t {
    objc.cached_symbol(&g_CGImageSourceCreateThumbnailAtIndex, LIBRARY, 'CGImageSourceCreateThumbnailAtIndex')
    var call = (&g_CGImageSourceCreateThumbnailAtIndex as anyptr) as fn(cg_image_source_t, u64, core_foundation.cf_dictionary_t):core_graphics.cg_image_t
    return call(isrc, index, options)
}

anyptr g_CGImageSourceCreateIncremental = null

pub fn cg_image_source_create_incremental(core_foundation.cf_dictionary_t options):cg_image_source_t {
    objc.cached_symbol(&g_CGImageSourceCreateIncremental, LIBRARY, 'CGImageSourceCreateIncremental')
    var call = (&g_CGImageSourceCreateIncremental as anyptr) as fn(core_foundation.cf_dictionary_t):cg_image_source_t
    return call(options)
}

anyptr g_CGImageSourceUpdateData = null

pub fn cg_image_source_update_data(cg_image_source_t isrc, core_foundation.cf_data_t data, bool final) {
    objc.cached_symbol(&g_CGImageSourceUpdateData, LIBRARY, 'CGImageSourceUpdateData')
    var call = (&g_CGImageSourceUpdateData as anyptr) as fn(cg_image_source_t, core_foundation.cf_data_t, bool):void
    call(isrc, data, final)
}

anyptr g_CGImageSourceUpdateDataProvider = null

pub fn cg_image_source_update_data_provider(cg_image_source_t isrc, core_graphics.cg_data_provider_t provider, bool final) {
    objc.cached_symbol(&g_CGImageSourceUpdateDataProvider, LIBRARY, 'CGImageSourceUpdateDataProvider')
    var call = (&g_CGImageSourceUpdateDataProvider as anyptr) as fn(cg_image_source_t, core_graphics.cg_data_provider_t, bool):void
    call(isrc, provider, final)
}

anyptr g_CGImageSourceGetStatus = null

pub fn cg_image_source_get_status(cg_image_source_t isrc):cg_image_source_status_t {
    objc.cached_symbol(&g_CGImageSourceGetStatus, LIBRARY, 'CGImageSourceGetStatus')
    var call = (&g_CGImageSourceGetStatus as anyptr) as fn(cg_image_source_t):cg_image_source_status_t
    return call(isrc)
}

anyptr g_CGImageSourceGetStatusAtIndex = null

pub fn cg_image_source_get_status_at_index(cg_image_source_t isrc, u64 index):cg_image_source_status_t {
    objc.cached_symbol(&g_CGImageSourceGetStatusAtIndex, LIBRARY, 'CGImageSourceGetStatusAtIndex')
    var call = (&g_CGImageSourceGetStatusAtIndex as anyptr) as fn(cg_image_source_t, u64):cg_image_source_status_t
    return call(isrc, index)
}

anyptr g_CGImageSourceGetPrimaryImageIndex = null

pub fn cg_image_source_get_primary_image_index(cg_image_source_t isrc):u64 {
    objc.cached_symbol(&g_CGImageSourceGetPrimaryImageIndex, LIBRARY, 'CGImageSourceGetPrimaryImageIndex')
    var call = (&g_CGImageSourceGetPrimaryImageIndex as anyptr) as fn(cg_image_source_t):u64
    return call(isrc)
}

anyptr g_CGImageSourceCopyAuxiliaryDataInfoAtIndex = null

pub fn cg_image_source_copy_auxiliary_data_info_at_index(cg_image_source_t isrc, u64 index, core_foundation.cf_string_t auxiliary_image_data_type):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGImageSourceCopyAuxiliaryDataInfoAtIndex, LIBRARY, 'CGImageSourceCopyAuxiliaryDataInfoAtIndex')
    var call = (&g_CGImageSourceCopyAuxiliaryDataInfoAtIndex as anyptr) as fn(cg_image_source_t, u64, core_foundation.cf_string_t):core_foundation.cf_dictionary_t
    return call(isrc, index, auxiliary_image_data_type)
}

anyptr g_kCGImageSourceDecodeRequest = null

pub fn cg_image_source_decode_request():core_foundation.cf_string_t { // macOS 14
    return *(objc.cached_symbol(&g_kCGImageSourceDecodeRequest, LIBRARY, 'kCGImageSourceDecodeRequest') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceDecodeToHDR = null

pub fn cg_image_source_decode_to_hdr():core_foundation.cf_string_t { // macOS 14
    return *(objc.cached_symbol(&g_kCGImageSourceDecodeToHDR, LIBRARY, 'kCGImageSourceDecodeToHDR') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceDecodeToSDR = null

pub fn cg_image_source_decode_to_sdr():core_foundation.cf_string_t { // macOS 14
    return *(objc.cached_symbol(&g_kCGImageSourceDecodeToSDR, LIBRARY, 'kCGImageSourceDecodeToSDR') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceGenerateImageSpecificLumaScaling = null

pub fn cg_image_source_generate_image_specific_luma_scaling():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageSourceGenerateImageSpecificLumaScaling, LIBRARY, 'kCGImageSourceGenerateImageSpecificLumaScaling') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageSourceDecodeRequestOptions = null

pub fn cg_image_source_decode_request_options():core_foundation.cf_string_t { // macOS 14
    return *(objc.cached_symbol(&g_kCGImageSourceDecodeRequestOptions, LIBRARY, 'kCGImageSourceDecodeRequestOptions') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGComputeHDRStats = null

pub fn cg_compute_hdr_stats():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGComputeHDRStats, LIBRARY, 'kCGComputeHDRStats') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGImageSourceSetAllowableTypes = null

pub fn cg_image_source_set_allowable_types(core_foundation.cf_array_t allowable_types):i32 { // macOS 14.2
    objc.cached_symbol(&g_CGImageSourceSetAllowableTypes, LIBRARY, 'CGImageSourceSetAllowableTypes')
    var call = (&g_CGImageSourceSetAllowableTypes as anyptr) as fn(core_foundation.cf_array_t):i32
    return call(allowable_types)
}

anyptr g_kCGImageDestinationLossyCompressionQuality = null

pub fn cg_image_destination_lossy_compression_quality():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationLossyCompressionQuality, LIBRARY, 'kCGImageDestinationLossyCompressionQuality') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationBackgroundColor = null

pub fn cg_image_destination_background_color():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationBackgroundColor, LIBRARY, 'kCGImageDestinationBackgroundColor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationImageMaxPixelSize = null

pub fn cg_image_destination_image_max_pixel_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationImageMaxPixelSize, LIBRARY, 'kCGImageDestinationImageMaxPixelSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEmbedThumbnail = null

pub fn cg_image_destination_embed_thumbnail():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationEmbedThumbnail, LIBRARY, 'kCGImageDestinationEmbedThumbnail') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationOptimizeColorForSharing = null

pub fn cg_image_destination_optimize_color_for_sharing():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationOptimizeColorForSharing, LIBRARY, 'kCGImageDestinationOptimizeColorForSharing') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGImageDestinationGetTypeID = null

pub fn cg_image_destination_get_type_id():u64 {
    objc.cached_symbol(&g_CGImageDestinationGetTypeID, LIBRARY, 'CGImageDestinationGetTypeID')
    var call = (&g_CGImageDestinationGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGImageDestinationCopyTypeIdentifiers = null

pub fn cg_image_destination_copy_type_identifiers():core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGImageDestinationCopyTypeIdentifiers, LIBRARY, 'CGImageDestinationCopyTypeIdentifiers')
    var call = (&g_CGImageDestinationCopyTypeIdentifiers as anyptr) as fn():core_foundation.cf_array_t
    return call()
}

anyptr g_CGImageDestinationCreateWithDataConsumer = null

pub fn cg_image_destination_create_with_data_consumer(core_graphics.cg_data_consumer_t consumer, core_foundation.cf_string_t type_, u64 count, core_foundation.cf_dictionary_t options):cg_image_destination_t {
    objc.cached_symbol(&g_CGImageDestinationCreateWithDataConsumer, LIBRARY, 'CGImageDestinationCreateWithDataConsumer')
    var call = (&g_CGImageDestinationCreateWithDataConsumer as anyptr) as fn(core_graphics.cg_data_consumer_t, core_foundation.cf_string_t, u64, core_foundation.cf_dictionary_t):cg_image_destination_t
    return call(consumer, type_, count, options)
}

anyptr g_CGImageDestinationCreateWithData = null

pub fn cg_image_destination_create_with_data(core_foundation.cf_mutable_data_t data, core_foundation.cf_string_t type_, u64 count, core_foundation.cf_dictionary_t options):cg_image_destination_t {
    objc.cached_symbol(&g_CGImageDestinationCreateWithData, LIBRARY, 'CGImageDestinationCreateWithData')
    var call = (&g_CGImageDestinationCreateWithData as anyptr) as fn(core_foundation.cf_mutable_data_t, core_foundation.cf_string_t, u64, core_foundation.cf_dictionary_t):cg_image_destination_t
    return call(data, type_, count, options)
}

anyptr g_CGImageDestinationCreateWithURL = null

pub fn cg_image_destination_create_with_url(core_foundation.cf_url_t url, core_foundation.cf_string_t type_, u64 count, core_foundation.cf_dictionary_t options):cg_image_destination_t {
    objc.cached_symbol(&g_CGImageDestinationCreateWithURL, LIBRARY, 'CGImageDestinationCreateWithURL')
    var call = (&g_CGImageDestinationCreateWithURL as anyptr) as fn(core_foundation.cf_url_t, core_foundation.cf_string_t, u64, core_foundation.cf_dictionary_t):cg_image_destination_t
    return call(url, type_, count, options)
}

anyptr g_CGImageDestinationSetProperties = null

pub fn cg_image_destination_set_properties(cg_image_destination_t idst, core_foundation.cf_dictionary_t properties) {
    objc.cached_symbol(&g_CGImageDestinationSetProperties, LIBRARY, 'CGImageDestinationSetProperties')
    var call = (&g_CGImageDestinationSetProperties as anyptr) as fn(cg_image_destination_t, core_foundation.cf_dictionary_t):void
    call(idst, properties)
}

anyptr g_CGImageDestinationAddImage = null

pub fn cg_image_destination_add_image(cg_image_destination_t idst, core_graphics.cg_image_t image, core_foundation.cf_dictionary_t properties) {
    objc.cached_symbol(&g_CGImageDestinationAddImage, LIBRARY, 'CGImageDestinationAddImage')
    var call = (&g_CGImageDestinationAddImage as anyptr) as fn(cg_image_destination_t, core_graphics.cg_image_t, core_foundation.cf_dictionary_t):void
    call(idst, image, properties)
}

anyptr g_CGImageDestinationAddImageFromSource = null

pub fn cg_image_destination_add_image_from_source(cg_image_destination_t idst, cg_image_source_t isrc, u64 index, core_foundation.cf_dictionary_t properties) {
    objc.cached_symbol(&g_CGImageDestinationAddImageFromSource, LIBRARY, 'CGImageDestinationAddImageFromSource')
    var call = (&g_CGImageDestinationAddImageFromSource as anyptr) as fn(cg_image_destination_t, cg_image_source_t, u64, core_foundation.cf_dictionary_t):void
    call(idst, isrc, index, properties)
}

anyptr g_CGImageDestinationFinalize = null

pub fn cg_image_destination_finalize(cg_image_destination_t idst):bool {
    objc.cached_symbol(&g_CGImageDestinationFinalize, LIBRARY, 'CGImageDestinationFinalize')
    var call = (&g_CGImageDestinationFinalize as anyptr) as fn(cg_image_destination_t):bool
    return call(idst)
}

anyptr g_CGImageDestinationAddImageAndMetadata = null

pub fn cg_image_destination_add_image_and_metadata(cg_image_destination_t idst, core_graphics.cg_image_t image, cg_image_metadata_t metadata, core_foundation.cf_dictionary_t options) {
    objc.cached_symbol(&g_CGImageDestinationAddImageAndMetadata, LIBRARY, 'CGImageDestinationAddImageAndMetadata')
    var call = (&g_CGImageDestinationAddImageAndMetadata as anyptr) as fn(cg_image_destination_t, core_graphics.cg_image_t, cg_image_metadata_t, core_foundation.cf_dictionary_t):void
    call(idst, image, metadata, options)
}

anyptr g_kCGImageDestinationPreserveGainMap = null

pub fn cg_image_destination_preserve_gain_map():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationPreserveGainMap, LIBRARY, 'kCGImageDestinationPreserveGainMap') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationMetadata = null

pub fn cg_image_destination_metadata():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationMetadata, LIBRARY, 'kCGImageDestinationMetadata') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationMergeMetadata = null

pub fn cg_image_destination_merge_metadata():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationMergeMetadata, LIBRARY, 'kCGImageDestinationMergeMetadata') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataShouldExcludeXMP = null

pub fn cg_image_metadata_should_exclude_xmp():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataShouldExcludeXMP, LIBRARY, 'kCGImageMetadataShouldExcludeXMP') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageMetadataShouldExcludeGPS = null

pub fn cg_image_metadata_should_exclude_gps():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageMetadataShouldExcludeGPS, LIBRARY, 'kCGImageMetadataShouldExcludeGPS') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationDateTime = null

pub fn cg_image_destination_date_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationDateTime, LIBRARY, 'kCGImageDestinationDateTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationOrientation = null

pub fn cg_image_destination_orientation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageDestinationOrientation, LIBRARY, 'kCGImageDestinationOrientation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyEncoder = null

pub fn cg_image_property_encoder():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyEncoder, LIBRARY, 'kCGImagePropertyEncoder') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyASTCEncoder = null

pub fn cg_image_property_astc_encoder():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyASTCEncoder, LIBRARY, 'kCGImagePropertyASTCEncoder') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPVREncoder = null

pub fn cg_image_property_pvr_encoder():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPVREncoder, LIBRARY, 'kCGImagePropertyPVREncoder') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyBCEncoder = null

pub fn cg_image_property_bc_encoder():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyBCEncoder, LIBRARY, 'kCGImagePropertyBCEncoder') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyBCFormat = null

pub fn cg_image_property_bc_format():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyBCFormat, LIBRARY, 'kCGImagePropertyBCFormat') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyASTCBlockSize = null

pub fn cg_image_property_astc_block_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyASTCBlockSize, LIBRARY, 'kCGImagePropertyASTCBlockSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyASTCBlockSize4x4 = null

pub fn cg_image_property_astc_block_size4x4():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImagePropertyASTCBlockSize4x4, LIBRARY, 'kCGImagePropertyASTCBlockSize4x4') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyASTCBlockSize8x8 = null

pub fn cg_image_property_astc_block_size8x8():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImagePropertyASTCBlockSize8x8, LIBRARY, 'kCGImagePropertyASTCBlockSize8x8') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGImageDestinationCopyImageSource = null

pub fn cg_image_destination_copy_image_source(cg_image_destination_t idst, cg_image_source_t isrc, core_foundation.cf_dictionary_t options, ptr<core_foundation.cf_error_t> err):bool {
    objc.cached_symbol(&g_CGImageDestinationCopyImageSource, LIBRARY, 'CGImageDestinationCopyImageSource')
    var call = (&g_CGImageDestinationCopyImageSource as anyptr) as fn(cg_image_destination_t, cg_image_source_t, core_foundation.cf_dictionary_t, ptr<core_foundation.cf_error_t>):bool
    return call(idst, isrc, options, err)
}

anyptr g_CGImageDestinationAddAuxiliaryDataInfo = null

pub fn cg_image_destination_add_auxiliary_data_info(cg_image_destination_t idst, core_foundation.cf_string_t auxiliary_image_data_type, core_foundation.cf_dictionary_t auxiliary_data_info_dictionary) {
    objc.cached_symbol(&g_CGImageDestinationAddAuxiliaryDataInfo, LIBRARY, 'CGImageDestinationAddAuxiliaryDataInfo')
    var call = (&g_CGImageDestinationAddAuxiliaryDataInfo as anyptr) as fn(cg_image_destination_t, core_foundation.cf_string_t, core_foundation.cf_dictionary_t):void
    call(idst, auxiliary_image_data_type, auxiliary_data_info_dictionary)
}

anyptr g_kCGImageDestinationEncodeRequest = null

pub fn cg_image_destination_encode_request():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeRequest, LIBRARY, 'kCGImageDestinationEncodeRequest') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeToSDR = null

pub fn cg_image_destination_encode_to_sdr():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeToSDR, LIBRARY, 'kCGImageDestinationEncodeToSDR') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeToISOHDR = null

pub fn cg_image_destination_encode_to_isohdr():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeToISOHDR, LIBRARY, 'kCGImageDestinationEncodeToISOHDR') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeToISOGainmap = null

pub fn cg_image_destination_encode_to_iso_gainmap():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeToISOGainmap, LIBRARY, 'kCGImageDestinationEncodeToISOGainmap') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeRequestOptions = null

pub fn cg_image_destination_encode_request_options():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeRequestOptions, LIBRARY, 'kCGImageDestinationEncodeRequestOptions') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeBaseIsSDR = null

pub fn cg_image_destination_encode_base_is_sdr():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeBaseIsSDR, LIBRARY, 'kCGImageDestinationEncodeBaseIsSDR') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeTonemapMode = null

pub fn cg_image_destination_encode_tonemap_mode():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeTonemapMode, LIBRARY, 'kCGImageDestinationEncodeTonemapMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeIsBaseImage = null

pub fn cg_image_destination_encode_is_base_image():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeIsBaseImage, LIBRARY, 'kCGImageDestinationEncodeIsBaseImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeBaseColorSpace = null

pub fn cg_image_destination_encode_base_color_space():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeBaseColorSpace, LIBRARY, 'kCGImageDestinationEncodeBaseColorSpace') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeBasePixelFormatRequest = null

pub fn cg_image_destination_encode_base_pixel_format_request():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeBasePixelFormatRequest, LIBRARY, 'kCGImageDestinationEncodeBasePixelFormatRequest') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeGenerateGainMapWithBaseImage = null

pub fn cg_image_destination_encode_generate_gain_map_with_base_image():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeGenerateGainMapWithBaseImage, LIBRARY, 'kCGImageDestinationEncodeGenerateGainMapWithBaseImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeGainMapPixelFormatRequest = null

pub fn cg_image_destination_encode_gain_map_pixel_format_request():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeGainMapPixelFormatRequest, LIBRARY, 'kCGImageDestinationEncodeGainMapPixelFormatRequest') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeGainMapSubsampleFactor = null

pub fn cg_image_destination_encode_gain_map_subsample_factor():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeGainMapSubsampleFactor, LIBRARY, 'kCGImageDestinationEncodeGainMapSubsampleFactor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageDestinationEncodeAlternateColorSpace = null

pub fn cg_image_destination_encode_alternate_color_space():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageDestinationEncodeAlternateColorSpace, LIBRARY, 'kCGImageDestinationEncodeAlternateColorSpace') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFDictionary = null

pub fn cg_image_property_tiff_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFDictionary, LIBRARY, 'kCGImagePropertyTIFFDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFDictionary = null

pub fn cg_image_property_gif_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFDictionary, LIBRARY, 'kCGImagePropertyGIFDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyJFIFDictionary = null

pub fn cg_image_property_jfif_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyJFIFDictionary, LIBRARY, 'kCGImagePropertyJFIFDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHEIFDictionary = null

pub fn cg_image_property_heif_dictionary():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kCGImagePropertyHEIFDictionary, LIBRARY, 'kCGImagePropertyHEIFDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHEICSDictionary = null

pub fn cg_image_property_heics_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHEICSDictionary, LIBRARY, 'kCGImagePropertyHEICSDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifDictionary = null

pub fn cg_image_property_exif_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifDictionary, LIBRARY, 'kCGImagePropertyExifDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGDictionary = null

pub fn cg_image_property_png_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGDictionary, LIBRARY, 'kCGImagePropertyPNGDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCDictionary = null

pub fn cg_image_property_iptc_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCDictionary, LIBRARY, 'kCGImagePropertyIPTCDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDictionary = null

pub fn cg_image_property_gps_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDictionary, LIBRARY, 'kCGImagePropertyGPSDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyRawDictionary = null

pub fn cg_image_property_raw_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyRawDictionary, LIBRARY, 'kCGImagePropertyRawDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFDictionary = null

pub fn cg_image_property_ciff_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFDictionary, LIBRARY, 'kCGImagePropertyCIFFDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonDictionary = null

pub fn cg_image_property_maker_canon_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonDictionary, LIBRARY, 'kCGImagePropertyMakerCanonDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonDictionary = null

pub fn cg_image_property_maker_nikon_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonDictionary, LIBRARY, 'kCGImagePropertyMakerNikonDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerMinoltaDictionary = null

pub fn cg_image_property_maker_minolta_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerMinoltaDictionary, LIBRARY, 'kCGImagePropertyMakerMinoltaDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerFujiDictionary = null

pub fn cg_image_property_maker_fuji_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerFujiDictionary, LIBRARY, 'kCGImagePropertyMakerFujiDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerOlympusDictionary = null

pub fn cg_image_property_maker_olympus_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerOlympusDictionary, LIBRARY, 'kCGImagePropertyMakerOlympusDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerPentaxDictionary = null

pub fn cg_image_property_maker_pentax_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerPentaxDictionary, LIBRARY, 'kCGImagePropertyMakerPentaxDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageProperty8BIMDictionary = null

pub fn cg_image_property8_bim_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageProperty8BIMDictionary, LIBRARY, 'kCGImageProperty8BIMDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGDictionary = null

pub fn cg_image_property_dng_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGDictionary, LIBRARY, 'kCGImagePropertyDNGDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxDictionary = null

pub fn cg_image_property_exif_aux_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxDictionary, LIBRARY, 'kCGImagePropertyExifAuxDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyOpenEXRDictionary = null

pub fn cg_image_property_open_exr_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyOpenEXRDictionary, LIBRARY, 'kCGImagePropertyOpenEXRDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerAppleDictionary = null

pub fn cg_image_property_maker_apple_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerAppleDictionary, LIBRARY, 'kCGImagePropertyMakerAppleDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyFileContentsDictionary = null

pub fn cg_image_property_file_contents_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyFileContentsDictionary, LIBRARY, 'kCGImagePropertyFileContentsDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyWebPDictionary = null

pub fn cg_image_property_web_p_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyWebPDictionary, LIBRARY, 'kCGImagePropertyWebPDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAVISDictionary = null

pub fn cg_image_property_avis_dictionary():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kCGImagePropertyAVISDictionary, LIBRARY, 'kCGImagePropertyAVISDictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTGADictionary = null

pub fn cg_image_property_tga_dictionary():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTGADictionary, LIBRARY, 'kCGImagePropertyTGADictionary') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyFileSize = null

pub fn cg_image_property_file_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyFileSize, LIBRARY, 'kCGImagePropertyFileSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPixelHeight = null

pub fn cg_image_property_pixel_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPixelHeight, LIBRARY, 'kCGImagePropertyPixelHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPixelWidth = null

pub fn cg_image_property_pixel_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPixelWidth, LIBRARY, 'kCGImagePropertyPixelWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDPIHeight = null

pub fn cg_image_property_dpi_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDPIHeight, LIBRARY, 'kCGImagePropertyDPIHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDPIWidth = null

pub fn cg_image_property_dpi_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDPIWidth, LIBRARY, 'kCGImagePropertyDPIWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDepth = null

pub fn cg_image_property_depth():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDepth, LIBRARY, 'kCGImagePropertyDepth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyOrientation = null

pub fn cg_image_property_orientation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyOrientation, LIBRARY, 'kCGImagePropertyOrientation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIsFloat = null

pub fn cg_image_property_is_float():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIsFloat, LIBRARY, 'kCGImagePropertyIsFloat') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIsIndexed = null

pub fn cg_image_property_is_indexed():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIsIndexed, LIBRARY, 'kCGImagePropertyIsIndexed') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHasAlpha = null

pub fn cg_image_property_has_alpha():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHasAlpha, LIBRARY, 'kCGImagePropertyHasAlpha') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyColorModel = null

pub fn cg_image_property_color_model():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyColorModel, LIBRARY, 'kCGImagePropertyColorModel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyProfileName = null

pub fn cg_image_property_profile_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyProfileName, LIBRARY, 'kCGImagePropertyProfileName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPrimaryImage = null

pub fn cg_image_property_primary_image():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPrimaryImage, LIBRARY, 'kCGImagePropertyPrimaryImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyColorModelRGB = null

pub fn cg_image_property_color_model_rgb():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyColorModelRGB, LIBRARY, 'kCGImagePropertyColorModelRGB') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyColorModelGray = null

pub fn cg_image_property_color_model_gray():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyColorModelGray, LIBRARY, 'kCGImagePropertyColorModelGray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyColorModelCMYK = null

pub fn cg_image_property_color_model_cmyk():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyColorModelCMYK, LIBRARY, 'kCGImagePropertyColorModelCMYK') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyColorModelLab = null

pub fn cg_image_property_color_model_lab():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyColorModelLab, LIBRARY, 'kCGImagePropertyColorModelLab') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFCompression = null

pub fn cg_image_property_tiff_compression():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFCompression, LIBRARY, 'kCGImagePropertyTIFFCompression') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFPhotometricInterpretation = null

pub fn cg_image_property_tiff_photometric_interpretation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFPhotometricInterpretation, LIBRARY, 'kCGImagePropertyTIFFPhotometricInterpretation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFDocumentName = null

pub fn cg_image_property_tiff_document_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFDocumentName, LIBRARY, 'kCGImagePropertyTIFFDocumentName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFImageDescription = null

pub fn cg_image_property_tiff_image_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFImageDescription, LIBRARY, 'kCGImagePropertyTIFFImageDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFMake = null

pub fn cg_image_property_tiff_make():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFMake, LIBRARY, 'kCGImagePropertyTIFFMake') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFModel = null

pub fn cg_image_property_tiff_model():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFModel, LIBRARY, 'kCGImagePropertyTIFFModel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFOrientation = null

pub fn cg_image_property_tiff_orientation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFOrientation, LIBRARY, 'kCGImagePropertyTIFFOrientation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFXResolution = null

pub fn cg_image_property_tiffx_resolution():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFXResolution, LIBRARY, 'kCGImagePropertyTIFFXResolution') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFYResolution = null

pub fn cg_image_property_tiffy_resolution():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFYResolution, LIBRARY, 'kCGImagePropertyTIFFYResolution') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFXPosition = null

pub fn cg_image_property_tiffx_position():core_foundation.cf_string_t { // macOS 14.4
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFXPosition, LIBRARY, 'kCGImagePropertyTIFFXPosition') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFYPosition = null

pub fn cg_image_property_tiffy_position():core_foundation.cf_string_t { // macOS 14.4
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFYPosition, LIBRARY, 'kCGImagePropertyTIFFYPosition') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFResolutionUnit = null

pub fn cg_image_property_tiff_resolution_unit():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFResolutionUnit, LIBRARY, 'kCGImagePropertyTIFFResolutionUnit') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFSoftware = null

pub fn cg_image_property_tiff_software():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFSoftware, LIBRARY, 'kCGImagePropertyTIFFSoftware') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFTransferFunction = null

pub fn cg_image_property_tiff_transfer_function():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFTransferFunction, LIBRARY, 'kCGImagePropertyTIFFTransferFunction') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFDateTime = null

pub fn cg_image_property_tiff_date_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFDateTime, LIBRARY, 'kCGImagePropertyTIFFDateTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFArtist = null

pub fn cg_image_property_tiff_artist():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFArtist, LIBRARY, 'kCGImagePropertyTIFFArtist') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFHostComputer = null

pub fn cg_image_property_tiff_host_computer():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFHostComputer, LIBRARY, 'kCGImagePropertyTIFFHostComputer') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFCopyright = null

pub fn cg_image_property_tiff_copyright():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFCopyright, LIBRARY, 'kCGImagePropertyTIFFCopyright') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFWhitePoint = null

pub fn cg_image_property_tiff_white_point():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFWhitePoint, LIBRARY, 'kCGImagePropertyTIFFWhitePoint') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFPrimaryChromaticities = null

pub fn cg_image_property_tiff_primary_chromaticities():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFPrimaryChromaticities, LIBRARY, 'kCGImagePropertyTIFFPrimaryChromaticities') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFTileWidth = null

pub fn cg_image_property_tiff_tile_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFTileWidth, LIBRARY, 'kCGImagePropertyTIFFTileWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTIFFTileLength = null

pub fn cg_image_property_tiff_tile_length():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTIFFTileLength, LIBRARY, 'kCGImagePropertyTIFFTileLength') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyJFIFVersion = null

pub fn cg_image_property_jfif_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyJFIFVersion, LIBRARY, 'kCGImagePropertyJFIFVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyJFIFXDensity = null

pub fn cg_image_property_jfifx_density():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyJFIFXDensity, LIBRARY, 'kCGImagePropertyJFIFXDensity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyJFIFYDensity = null

pub fn cg_image_property_jfify_density():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyJFIFYDensity, LIBRARY, 'kCGImagePropertyJFIFYDensity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyJFIFDensityUnit = null

pub fn cg_image_property_jfif_density_unit():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyJFIFDensityUnit, LIBRARY, 'kCGImagePropertyJFIFDensityUnit') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyJFIFIsProgressive = null

pub fn cg_image_property_jfifis_progressive():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyJFIFIsProgressive, LIBRARY, 'kCGImagePropertyJFIFIsProgressive') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHEICSLoopCount = null

pub fn cg_image_property_heics_loop_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHEICSLoopCount, LIBRARY, 'kCGImagePropertyHEICSLoopCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHEICSDelayTime = null

pub fn cg_image_property_heics_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHEICSDelayTime, LIBRARY, 'kCGImagePropertyHEICSDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHEICSUnclampedDelayTime = null

pub fn cg_image_property_heics_unclamped_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHEICSUnclampedDelayTime, LIBRARY, 'kCGImagePropertyHEICSUnclampedDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHEICSCanvasPixelWidth = null

pub fn cg_image_property_heics_canvas_pixel_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHEICSCanvasPixelWidth, LIBRARY, 'kCGImagePropertyHEICSCanvasPixelWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHEICSCanvasPixelHeight = null

pub fn cg_image_property_heics_canvas_pixel_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHEICSCanvasPixelHeight, LIBRARY, 'kCGImagePropertyHEICSCanvasPixelHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHEICSFrameInfoArray = null

pub fn cg_image_property_heics_frame_info_array():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHEICSFrameInfoArray, LIBRARY, 'kCGImagePropertyHEICSFrameInfoArray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifExposureTime = null

pub fn cg_image_property_exif_exposure_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifExposureTime, LIBRARY, 'kCGImagePropertyExifExposureTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFNumber = null

pub fn cg_image_property_exif_f_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFNumber, LIBRARY, 'kCGImagePropertyExifFNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifExposureProgram = null

pub fn cg_image_property_exif_exposure_program():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifExposureProgram, LIBRARY, 'kCGImagePropertyExifExposureProgram') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSpectralSensitivity = null

pub fn cg_image_property_exif_spectral_sensitivity():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSpectralSensitivity, LIBRARY, 'kCGImagePropertyExifSpectralSensitivity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifISOSpeedRatings = null

pub fn cg_image_property_exif_iso_speed_ratings():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifISOSpeedRatings, LIBRARY, 'kCGImagePropertyExifISOSpeedRatings') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifOECF = null

pub fn cg_image_property_exif_oecf():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifOECF, LIBRARY, 'kCGImagePropertyExifOECF') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSensitivityType = null

pub fn cg_image_property_exif_sensitivity_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSensitivityType, LIBRARY, 'kCGImagePropertyExifSensitivityType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifStandardOutputSensitivity = null

pub fn cg_image_property_exif_standard_output_sensitivity():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifStandardOutputSensitivity, LIBRARY, 'kCGImagePropertyExifStandardOutputSensitivity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifRecommendedExposureIndex = null

pub fn cg_image_property_exif_recommended_exposure_index():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifRecommendedExposureIndex, LIBRARY, 'kCGImagePropertyExifRecommendedExposureIndex') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifISOSpeed = null

pub fn cg_image_property_exif_iso_speed():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifISOSpeed, LIBRARY, 'kCGImagePropertyExifISOSpeed') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifISOSpeedLatitudeyyy = null

pub fn cg_image_property_exif_iso_speed_latitudeyyy():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifISOSpeedLatitudeyyy, LIBRARY, 'kCGImagePropertyExifISOSpeedLatitudeyyy') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifISOSpeedLatitudezzz = null

pub fn cg_image_property_exif_iso_speed_latitudezzz():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifISOSpeedLatitudezzz, LIBRARY, 'kCGImagePropertyExifISOSpeedLatitudezzz') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifVersion = null

pub fn cg_image_property_exif_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifVersion, LIBRARY, 'kCGImagePropertyExifVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifDateTimeOriginal = null

pub fn cg_image_property_exif_date_time_original():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifDateTimeOriginal, LIBRARY, 'kCGImagePropertyExifDateTimeOriginal') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifDateTimeDigitized = null

pub fn cg_image_property_exif_date_time_digitized():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifDateTimeDigitized, LIBRARY, 'kCGImagePropertyExifDateTimeDigitized') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifOffsetTime = null

pub fn cg_image_property_exif_offset_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifOffsetTime, LIBRARY, 'kCGImagePropertyExifOffsetTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifOffsetTimeOriginal = null

pub fn cg_image_property_exif_offset_time_original():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifOffsetTimeOriginal, LIBRARY, 'kCGImagePropertyExifOffsetTimeOriginal') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifOffsetTimeDigitized = null

pub fn cg_image_property_exif_offset_time_digitized():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifOffsetTimeDigitized, LIBRARY, 'kCGImagePropertyExifOffsetTimeDigitized') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifComponentsConfiguration = null

pub fn cg_image_property_exif_components_configuration():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifComponentsConfiguration, LIBRARY, 'kCGImagePropertyExifComponentsConfiguration') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifCompressedBitsPerPixel = null

pub fn cg_image_property_exif_compressed_bits_per_pixel():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifCompressedBitsPerPixel, LIBRARY, 'kCGImagePropertyExifCompressedBitsPerPixel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifShutterSpeedValue = null

pub fn cg_image_property_exif_shutter_speed_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifShutterSpeedValue, LIBRARY, 'kCGImagePropertyExifShutterSpeedValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifApertureValue = null

pub fn cg_image_property_exif_aperture_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifApertureValue, LIBRARY, 'kCGImagePropertyExifApertureValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifBrightnessValue = null

pub fn cg_image_property_exif_brightness_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifBrightnessValue, LIBRARY, 'kCGImagePropertyExifBrightnessValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifExposureBiasValue = null

pub fn cg_image_property_exif_exposure_bias_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifExposureBiasValue, LIBRARY, 'kCGImagePropertyExifExposureBiasValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifMaxApertureValue = null

pub fn cg_image_property_exif_max_aperture_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifMaxApertureValue, LIBRARY, 'kCGImagePropertyExifMaxApertureValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSubjectDistance = null

pub fn cg_image_property_exif_subject_distance():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSubjectDistance, LIBRARY, 'kCGImagePropertyExifSubjectDistance') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifMeteringMode = null

pub fn cg_image_property_exif_metering_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifMeteringMode, LIBRARY, 'kCGImagePropertyExifMeteringMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifLightSource = null

pub fn cg_image_property_exif_light_source():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifLightSource, LIBRARY, 'kCGImagePropertyExifLightSource') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFlash = null

pub fn cg_image_property_exif_flash():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFlash, LIBRARY, 'kCGImagePropertyExifFlash') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFocalLength = null

pub fn cg_image_property_exif_focal_length():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFocalLength, LIBRARY, 'kCGImagePropertyExifFocalLength') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSubjectArea = null

pub fn cg_image_property_exif_subject_area():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSubjectArea, LIBRARY, 'kCGImagePropertyExifSubjectArea') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifMakerNote = null

pub fn cg_image_property_exif_maker_note():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifMakerNote, LIBRARY, 'kCGImagePropertyExifMakerNote') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifUserComment = null

pub fn cg_image_property_exif_user_comment():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifUserComment, LIBRARY, 'kCGImagePropertyExifUserComment') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSubsecTime = null

pub fn cg_image_property_exif_subsec_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSubsecTime, LIBRARY, 'kCGImagePropertyExifSubsecTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSubsecTimeOriginal = null

pub fn cg_image_property_exif_subsec_time_original():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSubsecTimeOriginal, LIBRARY, 'kCGImagePropertyExifSubsecTimeOriginal') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSubsecTimeDigitized = null

pub fn cg_image_property_exif_subsec_time_digitized():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSubsecTimeDigitized, LIBRARY, 'kCGImagePropertyExifSubsecTimeDigitized') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFlashPixVersion = null

pub fn cg_image_property_exif_flash_pix_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFlashPixVersion, LIBRARY, 'kCGImagePropertyExifFlashPixVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifColorSpace = null

pub fn cg_image_property_exif_color_space():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifColorSpace, LIBRARY, 'kCGImagePropertyExifColorSpace') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifPixelXDimension = null

pub fn cg_image_property_exif_pixel_x_dimension():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifPixelXDimension, LIBRARY, 'kCGImagePropertyExifPixelXDimension') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifPixelYDimension = null

pub fn cg_image_property_exif_pixel_y_dimension():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifPixelYDimension, LIBRARY, 'kCGImagePropertyExifPixelYDimension') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifRelatedSoundFile = null

pub fn cg_image_property_exif_related_sound_file():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifRelatedSoundFile, LIBRARY, 'kCGImagePropertyExifRelatedSoundFile') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFlashEnergy = null

pub fn cg_image_property_exif_flash_energy():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFlashEnergy, LIBRARY, 'kCGImagePropertyExifFlashEnergy') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSpatialFrequencyResponse = null

pub fn cg_image_property_exif_spatial_frequency_response():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSpatialFrequencyResponse, LIBRARY, 'kCGImagePropertyExifSpatialFrequencyResponse') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFocalPlaneXResolution = null

pub fn cg_image_property_exif_focal_plane_x_resolution():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFocalPlaneXResolution, LIBRARY, 'kCGImagePropertyExifFocalPlaneXResolution') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFocalPlaneYResolution = null

pub fn cg_image_property_exif_focal_plane_y_resolution():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFocalPlaneYResolution, LIBRARY, 'kCGImagePropertyExifFocalPlaneYResolution') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFocalPlaneResolutionUnit = null

pub fn cg_image_property_exif_focal_plane_resolution_unit():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFocalPlaneResolutionUnit, LIBRARY, 'kCGImagePropertyExifFocalPlaneResolutionUnit') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSubjectLocation = null

pub fn cg_image_property_exif_subject_location():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSubjectLocation, LIBRARY, 'kCGImagePropertyExifSubjectLocation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifExposureIndex = null

pub fn cg_image_property_exif_exposure_index():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifExposureIndex, LIBRARY, 'kCGImagePropertyExifExposureIndex') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSensingMethod = null

pub fn cg_image_property_exif_sensing_method():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSensingMethod, LIBRARY, 'kCGImagePropertyExifSensingMethod') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFileSource = null

pub fn cg_image_property_exif_file_source():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFileSource, LIBRARY, 'kCGImagePropertyExifFileSource') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSceneType = null

pub fn cg_image_property_exif_scene_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSceneType, LIBRARY, 'kCGImagePropertyExifSceneType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifCFAPattern = null

pub fn cg_image_property_exif_cfa_pattern():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifCFAPattern, LIBRARY, 'kCGImagePropertyExifCFAPattern') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifCustomRendered = null

pub fn cg_image_property_exif_custom_rendered():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifCustomRendered, LIBRARY, 'kCGImagePropertyExifCustomRendered') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifExposureMode = null

pub fn cg_image_property_exif_exposure_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifExposureMode, LIBRARY, 'kCGImagePropertyExifExposureMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifWhiteBalance = null

pub fn cg_image_property_exif_white_balance():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifWhiteBalance, LIBRARY, 'kCGImagePropertyExifWhiteBalance') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifDigitalZoomRatio = null

pub fn cg_image_property_exif_digital_zoom_ratio():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifDigitalZoomRatio, LIBRARY, 'kCGImagePropertyExifDigitalZoomRatio') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifFocalLenIn35mmFilm = null

pub fn cg_image_property_exif_focal_len_in35mm_film():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifFocalLenIn35mmFilm, LIBRARY, 'kCGImagePropertyExifFocalLenIn35mmFilm') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSceneCaptureType = null

pub fn cg_image_property_exif_scene_capture_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSceneCaptureType, LIBRARY, 'kCGImagePropertyExifSceneCaptureType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifGainControl = null

pub fn cg_image_property_exif_gain_control():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifGainControl, LIBRARY, 'kCGImagePropertyExifGainControl') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifContrast = null

pub fn cg_image_property_exif_contrast():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifContrast, LIBRARY, 'kCGImagePropertyExifContrast') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSaturation = null

pub fn cg_image_property_exif_saturation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSaturation, LIBRARY, 'kCGImagePropertyExifSaturation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSharpness = null

pub fn cg_image_property_exif_sharpness():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSharpness, LIBRARY, 'kCGImagePropertyExifSharpness') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifDeviceSettingDescription = null

pub fn cg_image_property_exif_device_setting_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifDeviceSettingDescription, LIBRARY, 'kCGImagePropertyExifDeviceSettingDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSubjectDistRange = null

pub fn cg_image_property_exif_subject_dist_range():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSubjectDistRange, LIBRARY, 'kCGImagePropertyExifSubjectDistRange') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifImageUniqueID = null

pub fn cg_image_property_exif_image_unique_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifImageUniqueID, LIBRARY, 'kCGImagePropertyExifImageUniqueID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifCameraOwnerName = null

pub fn cg_image_property_exif_camera_owner_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifCameraOwnerName, LIBRARY, 'kCGImagePropertyExifCameraOwnerName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifBodySerialNumber = null

pub fn cg_image_property_exif_body_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifBodySerialNumber, LIBRARY, 'kCGImagePropertyExifBodySerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifLensSpecification = null

pub fn cg_image_property_exif_lens_specification():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifLensSpecification, LIBRARY, 'kCGImagePropertyExifLensSpecification') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifLensMake = null

pub fn cg_image_property_exif_lens_make():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifLensMake, LIBRARY, 'kCGImagePropertyExifLensMake') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifLensModel = null

pub fn cg_image_property_exif_lens_model():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifLensModel, LIBRARY, 'kCGImagePropertyExifLensModel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifLensSerialNumber = null

pub fn cg_image_property_exif_lens_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifLensSerialNumber, LIBRARY, 'kCGImagePropertyExifLensSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifGamma = null

pub fn cg_image_property_exif_gamma():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifGamma, LIBRARY, 'kCGImagePropertyExifGamma') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifCompositeImage = null

pub fn cg_image_property_exif_composite_image():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifCompositeImage, LIBRARY, 'kCGImagePropertyExifCompositeImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSourceImageNumberOfCompositeImage = null

pub fn cg_image_property_exif_source_image_number_of_composite_image():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSourceImageNumberOfCompositeImage, LIBRARY, 'kCGImagePropertyExifSourceImageNumberOfCompositeImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifSourceExposureTimesOfCompositeImage = null

pub fn cg_image_property_exif_source_exposure_times_of_composite_image():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifSourceExposureTimesOfCompositeImage, LIBRARY, 'kCGImagePropertyExifSourceExposureTimesOfCompositeImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxLensInfo = null

pub fn cg_image_property_exif_aux_lens_info():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxLensInfo, LIBRARY, 'kCGImagePropertyExifAuxLensInfo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxLensModel = null

pub fn cg_image_property_exif_aux_lens_model():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxLensModel, LIBRARY, 'kCGImagePropertyExifAuxLensModel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxSerialNumber = null

pub fn cg_image_property_exif_aux_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxSerialNumber, LIBRARY, 'kCGImagePropertyExifAuxSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxLensID = null

pub fn cg_image_property_exif_aux_lens_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxLensID, LIBRARY, 'kCGImagePropertyExifAuxLensID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxLensSerialNumber = null

pub fn cg_image_property_exif_aux_lens_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxLensSerialNumber, LIBRARY, 'kCGImagePropertyExifAuxLensSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxImageNumber = null

pub fn cg_image_property_exif_aux_image_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxImageNumber, LIBRARY, 'kCGImagePropertyExifAuxImageNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxFlashCompensation = null

pub fn cg_image_property_exif_aux_flash_compensation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxFlashCompensation, LIBRARY, 'kCGImagePropertyExifAuxFlashCompensation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxOwnerName = null

pub fn cg_image_property_exif_aux_owner_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxOwnerName, LIBRARY, 'kCGImagePropertyExifAuxOwnerName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyExifAuxFirmware = null

pub fn cg_image_property_exif_aux_firmware():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyExifAuxFirmware, LIBRARY, 'kCGImagePropertyExifAuxFirmware') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFLoopCount = null

pub fn cg_image_property_gif_loop_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFLoopCount, LIBRARY, 'kCGImagePropertyGIFLoopCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFDelayTime = null

pub fn cg_image_property_gif_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFDelayTime, LIBRARY, 'kCGImagePropertyGIFDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFImageColorMap = null

pub fn cg_image_property_gif_image_color_map():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFImageColorMap, LIBRARY, 'kCGImagePropertyGIFImageColorMap') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFHasGlobalColorMap = null

pub fn cg_image_property_gif_has_global_color_map():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFHasGlobalColorMap, LIBRARY, 'kCGImagePropertyGIFHasGlobalColorMap') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFUnclampedDelayTime = null

pub fn cg_image_property_gif_unclamped_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFUnclampedDelayTime, LIBRARY, 'kCGImagePropertyGIFUnclampedDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFCanvasPixelWidth = null

pub fn cg_image_property_gif_canvas_pixel_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFCanvasPixelWidth, LIBRARY, 'kCGImagePropertyGIFCanvasPixelWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFCanvasPixelHeight = null

pub fn cg_image_property_gif_canvas_pixel_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFCanvasPixelHeight, LIBRARY, 'kCGImagePropertyGIFCanvasPixelHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGIFFrameInfoArray = null

pub fn cg_image_property_gif_frame_info_array():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGIFFrameInfoArray, LIBRARY, 'kCGImagePropertyGIFFrameInfoArray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGAuthor = null

pub fn cg_image_property_png_author():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGAuthor, LIBRARY, 'kCGImagePropertyPNGAuthor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGChromaticities = null

pub fn cg_image_property_png_chromaticities():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGChromaticities, LIBRARY, 'kCGImagePropertyPNGChromaticities') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGComment = null

pub fn cg_image_property_png_comment():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGComment, LIBRARY, 'kCGImagePropertyPNGComment') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGCopyright = null

pub fn cg_image_property_png_copyright():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGCopyright, LIBRARY, 'kCGImagePropertyPNGCopyright') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGCreationTime = null

pub fn cg_image_property_png_creation_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGCreationTime, LIBRARY, 'kCGImagePropertyPNGCreationTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGDescription = null

pub fn cg_image_property_png_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGDescription, LIBRARY, 'kCGImagePropertyPNGDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGDisclaimer = null

pub fn cg_image_property_png_disclaimer():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGDisclaimer, LIBRARY, 'kCGImagePropertyPNGDisclaimer') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGGamma = null

pub fn cg_image_property_png_gamma():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGGamma, LIBRARY, 'kCGImagePropertyPNGGamma') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGInterlaceType = null

pub fn cg_image_property_png_interlace_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGInterlaceType, LIBRARY, 'kCGImagePropertyPNGInterlaceType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGModificationTime = null

pub fn cg_image_property_png_modification_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGModificationTime, LIBRARY, 'kCGImagePropertyPNGModificationTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGSoftware = null

pub fn cg_image_property_png_software():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGSoftware, LIBRARY, 'kCGImagePropertyPNGSoftware') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGSource = null

pub fn cg_image_property_png_source():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGSource, LIBRARY, 'kCGImagePropertyPNGSource') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGsRGBIntent = null

pub fn cg_image_property_pngs_rgb_intent():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGsRGBIntent, LIBRARY, 'kCGImagePropertyPNGsRGBIntent') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGTitle = null

pub fn cg_image_property_png_title():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGTitle, LIBRARY, 'kCGImagePropertyPNGTitle') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGWarning = null

pub fn cg_image_property_png_warning():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGWarning, LIBRARY, 'kCGImagePropertyPNGWarning') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGXPixelsPerMeter = null

pub fn cg_image_property_pngx_pixels_per_meter():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGXPixelsPerMeter, LIBRARY, 'kCGImagePropertyPNGXPixelsPerMeter') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGYPixelsPerMeter = null

pub fn cg_image_property_pngy_pixels_per_meter():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGYPixelsPerMeter, LIBRARY, 'kCGImagePropertyPNGYPixelsPerMeter') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGPixelsAspectRatio = null

pub fn cg_image_property_png_pixels_aspect_ratio():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGPixelsAspectRatio, LIBRARY, 'kCGImagePropertyPNGPixelsAspectRatio') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAPNGLoopCount = null

pub fn cg_image_property_apng_loop_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyAPNGLoopCount, LIBRARY, 'kCGImagePropertyAPNGLoopCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAPNGDelayTime = null

pub fn cg_image_property_apng_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyAPNGDelayTime, LIBRARY, 'kCGImagePropertyAPNGDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAPNGUnclampedDelayTime = null

pub fn cg_image_property_apng_unclamped_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyAPNGUnclampedDelayTime, LIBRARY, 'kCGImagePropertyAPNGUnclampedDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAPNGFrameInfoArray = null

pub fn cg_image_property_apng_frame_info_array():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyAPNGFrameInfoArray, LIBRARY, 'kCGImagePropertyAPNGFrameInfoArray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAPNGCanvasPixelWidth = null

pub fn cg_image_property_apng_canvas_pixel_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyAPNGCanvasPixelWidth, LIBRARY, 'kCGImagePropertyAPNGCanvasPixelWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAPNGCanvasPixelHeight = null

pub fn cg_image_property_apng_canvas_pixel_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyAPNGCanvasPixelHeight, LIBRARY, 'kCGImagePropertyAPNGCanvasPixelHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyWebPLoopCount = null

pub fn cg_image_property_web_p_loop_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyWebPLoopCount, LIBRARY, 'kCGImagePropertyWebPLoopCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyWebPDelayTime = null

pub fn cg_image_property_web_p_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyWebPDelayTime, LIBRARY, 'kCGImagePropertyWebPDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyWebPUnclampedDelayTime = null

pub fn cg_image_property_web_p_unclamped_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyWebPUnclampedDelayTime, LIBRARY, 'kCGImagePropertyWebPUnclampedDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyWebPFrameInfoArray = null

pub fn cg_image_property_web_p_frame_info_array():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyWebPFrameInfoArray, LIBRARY, 'kCGImagePropertyWebPFrameInfoArray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyWebPCanvasPixelWidth = null

pub fn cg_image_property_web_p_canvas_pixel_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyWebPCanvasPixelWidth, LIBRARY, 'kCGImagePropertyWebPCanvasPixelWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyWebPCanvasPixelHeight = null

pub fn cg_image_property_web_p_canvas_pixel_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyWebPCanvasPixelHeight, LIBRARY, 'kCGImagePropertyWebPCanvasPixelHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSVersion = null

pub fn cg_image_property_gps_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSVersion, LIBRARY, 'kCGImagePropertyGPSVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSLatitudeRef = null

pub fn cg_image_property_gps_latitude_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSLatitudeRef, LIBRARY, 'kCGImagePropertyGPSLatitudeRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSLatitude = null

pub fn cg_image_property_gps_latitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSLatitude, LIBRARY, 'kCGImagePropertyGPSLatitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSLongitudeRef = null

pub fn cg_image_property_gps_longitude_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSLongitudeRef, LIBRARY, 'kCGImagePropertyGPSLongitudeRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSLongitude = null

pub fn cg_image_property_gps_longitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSLongitude, LIBRARY, 'kCGImagePropertyGPSLongitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSAltitudeRef = null

pub fn cg_image_property_gps_altitude_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSAltitudeRef, LIBRARY, 'kCGImagePropertyGPSAltitudeRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSAltitude = null

pub fn cg_image_property_gps_altitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSAltitude, LIBRARY, 'kCGImagePropertyGPSAltitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSTimeStamp = null

pub fn cg_image_property_gps_time_stamp():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSTimeStamp, LIBRARY, 'kCGImagePropertyGPSTimeStamp') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSSatellites = null

pub fn cg_image_property_gps_satellites():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSSatellites, LIBRARY, 'kCGImagePropertyGPSSatellites') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSStatus = null

pub fn cg_image_property_gps_status():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSStatus, LIBRARY, 'kCGImagePropertyGPSStatus') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSMeasureMode = null

pub fn cg_image_property_gps_measure_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSMeasureMode, LIBRARY, 'kCGImagePropertyGPSMeasureMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDOP = null

pub fn cg_image_property_gpsdop():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDOP, LIBRARY, 'kCGImagePropertyGPSDOP') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSSpeedRef = null

pub fn cg_image_property_gps_speed_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSSpeedRef, LIBRARY, 'kCGImagePropertyGPSSpeedRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSSpeed = null

pub fn cg_image_property_gps_speed():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSSpeed, LIBRARY, 'kCGImagePropertyGPSSpeed') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSTrackRef = null

pub fn cg_image_property_gps_track_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSTrackRef, LIBRARY, 'kCGImagePropertyGPSTrackRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSTrack = null

pub fn cg_image_property_gps_track():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSTrack, LIBRARY, 'kCGImagePropertyGPSTrack') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSImgDirectionRef = null

pub fn cg_image_property_gps_img_direction_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSImgDirectionRef, LIBRARY, 'kCGImagePropertyGPSImgDirectionRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSImgDirection = null

pub fn cg_image_property_gps_img_direction():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSImgDirection, LIBRARY, 'kCGImagePropertyGPSImgDirection') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSMapDatum = null

pub fn cg_image_property_gps_map_datum():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSMapDatum, LIBRARY, 'kCGImagePropertyGPSMapDatum') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDestLatitudeRef = null

pub fn cg_image_property_gps_dest_latitude_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDestLatitudeRef, LIBRARY, 'kCGImagePropertyGPSDestLatitudeRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDestLatitude = null

pub fn cg_image_property_gps_dest_latitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDestLatitude, LIBRARY, 'kCGImagePropertyGPSDestLatitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDestLongitudeRef = null

pub fn cg_image_property_gps_dest_longitude_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDestLongitudeRef, LIBRARY, 'kCGImagePropertyGPSDestLongitudeRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDestLongitude = null

pub fn cg_image_property_gps_dest_longitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDestLongitude, LIBRARY, 'kCGImagePropertyGPSDestLongitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDestBearingRef = null

pub fn cg_image_property_gps_dest_bearing_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDestBearingRef, LIBRARY, 'kCGImagePropertyGPSDestBearingRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDestBearing = null

pub fn cg_image_property_gps_dest_bearing():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDestBearing, LIBRARY, 'kCGImagePropertyGPSDestBearing') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDestDistanceRef = null

pub fn cg_image_property_gps_dest_distance_ref():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDestDistanceRef, LIBRARY, 'kCGImagePropertyGPSDestDistanceRef') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDestDistance = null

pub fn cg_image_property_gps_dest_distance():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDestDistance, LIBRARY, 'kCGImagePropertyGPSDestDistance') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSProcessingMethod = null

pub fn cg_image_property_gps_processing_method():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSProcessingMethod, LIBRARY, 'kCGImagePropertyGPSProcessingMethod') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSAreaInformation = null

pub fn cg_image_property_gps_area_information():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSAreaInformation, LIBRARY, 'kCGImagePropertyGPSAreaInformation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDateStamp = null

pub fn cg_image_property_gps_date_stamp():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDateStamp, LIBRARY, 'kCGImagePropertyGPSDateStamp') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSDifferental = null

pub fn cg_image_property_gps_differental():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSDifferental, LIBRARY, 'kCGImagePropertyGPSDifferental') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGPSHPositioningError = null

pub fn cg_image_property_gpsh_positioning_error():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyGPSHPositioningError, LIBRARY, 'kCGImagePropertyGPSHPositioningError') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCObjectTypeReference = null

pub fn cg_image_property_iptc_object_type_reference():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCObjectTypeReference, LIBRARY, 'kCGImagePropertyIPTCObjectTypeReference') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCObjectAttributeReference = null

pub fn cg_image_property_iptc_object_attribute_reference():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCObjectAttributeReference, LIBRARY, 'kCGImagePropertyIPTCObjectAttributeReference') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCObjectName = null

pub fn cg_image_property_iptc_object_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCObjectName, LIBRARY, 'kCGImagePropertyIPTCObjectName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCEditStatus = null

pub fn cg_image_property_iptc_edit_status():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCEditStatus, LIBRARY, 'kCGImagePropertyIPTCEditStatus') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCEditorialUpdate = null

pub fn cg_image_property_iptc_editorial_update():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCEditorialUpdate, LIBRARY, 'kCGImagePropertyIPTCEditorialUpdate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCUrgency = null

pub fn cg_image_property_iptc_urgency():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCUrgency, LIBRARY, 'kCGImagePropertyIPTCUrgency') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCSubjectReference = null

pub fn cg_image_property_iptc_subject_reference():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCSubjectReference, LIBRARY, 'kCGImagePropertyIPTCSubjectReference') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCCategory = null

pub fn cg_image_property_iptc_category():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCCategory, LIBRARY, 'kCGImagePropertyIPTCCategory') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCSupplementalCategory = null

pub fn cg_image_property_iptc_supplemental_category():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCSupplementalCategory, LIBRARY, 'kCGImagePropertyIPTCSupplementalCategory') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCFixtureIdentifier = null

pub fn cg_image_property_iptc_fixture_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCFixtureIdentifier, LIBRARY, 'kCGImagePropertyIPTCFixtureIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCKeywords = null

pub fn cg_image_property_iptc_keywords():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCKeywords, LIBRARY, 'kCGImagePropertyIPTCKeywords') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContentLocationCode = null

pub fn cg_image_property_iptc_content_location_code():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContentLocationCode, LIBRARY, 'kCGImagePropertyIPTCContentLocationCode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContentLocationName = null

pub fn cg_image_property_iptc_content_location_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContentLocationName, LIBRARY, 'kCGImagePropertyIPTCContentLocationName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCReleaseDate = null

pub fn cg_image_property_iptc_release_date():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCReleaseDate, LIBRARY, 'kCGImagePropertyIPTCReleaseDate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCReleaseTime = null

pub fn cg_image_property_iptc_release_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCReleaseTime, LIBRARY, 'kCGImagePropertyIPTCReleaseTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExpirationDate = null

pub fn cg_image_property_iptc_expiration_date():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExpirationDate, LIBRARY, 'kCGImagePropertyIPTCExpirationDate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExpirationTime = null

pub fn cg_image_property_iptc_expiration_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExpirationTime, LIBRARY, 'kCGImagePropertyIPTCExpirationTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCSpecialInstructions = null

pub fn cg_image_property_iptc_special_instructions():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCSpecialInstructions, LIBRARY, 'kCGImagePropertyIPTCSpecialInstructions') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCActionAdvised = null

pub fn cg_image_property_iptc_action_advised():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCActionAdvised, LIBRARY, 'kCGImagePropertyIPTCActionAdvised') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCReferenceService = null

pub fn cg_image_property_iptc_reference_service():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCReferenceService, LIBRARY, 'kCGImagePropertyIPTCReferenceService') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCReferenceDate = null

pub fn cg_image_property_iptc_reference_date():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCReferenceDate, LIBRARY, 'kCGImagePropertyIPTCReferenceDate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCReferenceNumber = null

pub fn cg_image_property_iptc_reference_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCReferenceNumber, LIBRARY, 'kCGImagePropertyIPTCReferenceNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCDateCreated = null

pub fn cg_image_property_iptc_date_created():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCDateCreated, LIBRARY, 'kCGImagePropertyIPTCDateCreated') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCTimeCreated = null

pub fn cg_image_property_iptc_time_created():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCTimeCreated, LIBRARY, 'kCGImagePropertyIPTCTimeCreated') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCDigitalCreationDate = null

pub fn cg_image_property_iptc_digital_creation_date():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCDigitalCreationDate, LIBRARY, 'kCGImagePropertyIPTCDigitalCreationDate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCDigitalCreationTime = null

pub fn cg_image_property_iptc_digital_creation_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCDigitalCreationTime, LIBRARY, 'kCGImagePropertyIPTCDigitalCreationTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCOriginatingProgram = null

pub fn cg_image_property_iptc_originating_program():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCOriginatingProgram, LIBRARY, 'kCGImagePropertyIPTCOriginatingProgram') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCProgramVersion = null

pub fn cg_image_property_iptc_program_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCProgramVersion, LIBRARY, 'kCGImagePropertyIPTCProgramVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCObjectCycle = null

pub fn cg_image_property_iptc_object_cycle():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCObjectCycle, LIBRARY, 'kCGImagePropertyIPTCObjectCycle') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCByline = null

pub fn cg_image_property_iptc_byline():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCByline, LIBRARY, 'kCGImagePropertyIPTCByline') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCBylineTitle = null

pub fn cg_image_property_iptc_byline_title():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCBylineTitle, LIBRARY, 'kCGImagePropertyIPTCBylineTitle') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCCity = null

pub fn cg_image_property_iptc_city():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCCity, LIBRARY, 'kCGImagePropertyIPTCCity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCSubLocation = null

pub fn cg_image_property_iptc_sub_location():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCSubLocation, LIBRARY, 'kCGImagePropertyIPTCSubLocation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCProvinceState = null

pub fn cg_image_property_iptc_province_state():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCProvinceState, LIBRARY, 'kCGImagePropertyIPTCProvinceState') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCCountryPrimaryLocationCode = null

pub fn cg_image_property_iptc_country_primary_location_code():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCCountryPrimaryLocationCode, LIBRARY, 'kCGImagePropertyIPTCCountryPrimaryLocationCode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCCountryPrimaryLocationName = null

pub fn cg_image_property_iptc_country_primary_location_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCCountryPrimaryLocationName, LIBRARY, 'kCGImagePropertyIPTCCountryPrimaryLocationName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCOriginalTransmissionReference = null

pub fn cg_image_property_iptc_original_transmission_reference():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCOriginalTransmissionReference, LIBRARY, 'kCGImagePropertyIPTCOriginalTransmissionReference') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCHeadline = null

pub fn cg_image_property_iptc_headline():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCHeadline, LIBRARY, 'kCGImagePropertyIPTCHeadline') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCCredit = null

pub fn cg_image_property_iptc_credit():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCCredit, LIBRARY, 'kCGImagePropertyIPTCCredit') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCSource = null

pub fn cg_image_property_iptc_source():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCSource, LIBRARY, 'kCGImagePropertyIPTCSource') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCCopyrightNotice = null

pub fn cg_image_property_iptc_copyright_notice():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCCopyrightNotice, LIBRARY, 'kCGImagePropertyIPTCCopyrightNotice') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContact = null

pub fn cg_image_property_iptc_contact():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContact, LIBRARY, 'kCGImagePropertyIPTCContact') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCCaptionAbstract = null

pub fn cg_image_property_iptc_caption_abstract():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCCaptionAbstract, LIBRARY, 'kCGImagePropertyIPTCCaptionAbstract') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCWriterEditor = null

pub fn cg_image_property_iptc_writer_editor():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCWriterEditor, LIBRARY, 'kCGImagePropertyIPTCWriterEditor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCImageType = null

pub fn cg_image_property_iptc_image_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCImageType, LIBRARY, 'kCGImagePropertyIPTCImageType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCImageOrientation = null

pub fn cg_image_property_iptc_image_orientation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCImageOrientation, LIBRARY, 'kCGImagePropertyIPTCImageOrientation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCLanguageIdentifier = null

pub fn cg_image_property_iptc_language_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCLanguageIdentifier, LIBRARY, 'kCGImagePropertyIPTCLanguageIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCStarRating = null

pub fn cg_image_property_iptc_star_rating():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCStarRating, LIBRARY, 'kCGImagePropertyIPTCStarRating') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCCreatorContactInfo = null

pub fn cg_image_property_iptc_creator_contact_info():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCCreatorContactInfo, LIBRARY, 'kCGImagePropertyIPTCCreatorContactInfo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCRightsUsageTerms = null

pub fn cg_image_property_iptc_rights_usage_terms():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCRightsUsageTerms, LIBRARY, 'kCGImagePropertyIPTCRightsUsageTerms') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCScene = null

pub fn cg_image_property_iptc_scene():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCScene, LIBRARY, 'kCGImagePropertyIPTCScene') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAboutCvTerm = null

pub fn cg_image_property_iptc_ext_about_cv_term():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAboutCvTerm, LIBRARY, 'kCGImagePropertyIPTCExtAboutCvTerm') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAboutCvTermCvId = null

pub fn cg_image_property_iptc_ext_about_cv_term_cv_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAboutCvTermCvId, LIBRARY, 'kCGImagePropertyIPTCExtAboutCvTermCvId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAboutCvTermId = null

pub fn cg_image_property_iptc_ext_about_cv_term_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAboutCvTermId, LIBRARY, 'kCGImagePropertyIPTCExtAboutCvTermId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAboutCvTermName = null

pub fn cg_image_property_iptc_ext_about_cv_term_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAboutCvTermName, LIBRARY, 'kCGImagePropertyIPTCExtAboutCvTermName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAboutCvTermRefinedAbout = null

pub fn cg_image_property_iptc_ext_about_cv_term_refined_about():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAboutCvTermRefinedAbout, LIBRARY, 'kCGImagePropertyIPTCExtAboutCvTermRefinedAbout') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAddlModelInfo = null

pub fn cg_image_property_iptc_ext_addl_model_info():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAddlModelInfo, LIBRARY, 'kCGImagePropertyIPTCExtAddlModelInfo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkOrObject = null

pub fn cg_image_property_iptc_ext_artwork_or_object():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkOrObject, LIBRARY, 'kCGImagePropertyIPTCExtArtworkOrObject') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkCircaDateCreated = null

pub fn cg_image_property_iptc_ext_artwork_circa_date_created():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkCircaDateCreated, LIBRARY, 'kCGImagePropertyIPTCExtArtworkCircaDateCreated') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkContentDescription = null

pub fn cg_image_property_iptc_ext_artwork_content_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkContentDescription, LIBRARY, 'kCGImagePropertyIPTCExtArtworkContentDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkContributionDescription = null

pub fn cg_image_property_iptc_ext_artwork_contribution_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkContributionDescription, LIBRARY, 'kCGImagePropertyIPTCExtArtworkContributionDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkCopyrightNotice = null

pub fn cg_image_property_iptc_ext_artwork_copyright_notice():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkCopyrightNotice, LIBRARY, 'kCGImagePropertyIPTCExtArtworkCopyrightNotice') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkCreator = null

pub fn cg_image_property_iptc_ext_artwork_creator():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkCreator, LIBRARY, 'kCGImagePropertyIPTCExtArtworkCreator') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkCreatorID = null

pub fn cg_image_property_iptc_ext_artwork_creator_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkCreatorID, LIBRARY, 'kCGImagePropertyIPTCExtArtworkCreatorID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkCopyrightOwnerID = null

pub fn cg_image_property_iptc_ext_artwork_copyright_owner_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkCopyrightOwnerID, LIBRARY, 'kCGImagePropertyIPTCExtArtworkCopyrightOwnerID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkCopyrightOwnerName = null

pub fn cg_image_property_iptc_ext_artwork_copyright_owner_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkCopyrightOwnerName, LIBRARY, 'kCGImagePropertyIPTCExtArtworkCopyrightOwnerName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkLicensorID = null

pub fn cg_image_property_iptc_ext_artwork_licensor_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkLicensorID, LIBRARY, 'kCGImagePropertyIPTCExtArtworkLicensorID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkLicensorName = null

pub fn cg_image_property_iptc_ext_artwork_licensor_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkLicensorName, LIBRARY, 'kCGImagePropertyIPTCExtArtworkLicensorName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkDateCreated = null

pub fn cg_image_property_iptc_ext_artwork_date_created():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkDateCreated, LIBRARY, 'kCGImagePropertyIPTCExtArtworkDateCreated') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkPhysicalDescription = null

pub fn cg_image_property_iptc_ext_artwork_physical_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkPhysicalDescription, LIBRARY, 'kCGImagePropertyIPTCExtArtworkPhysicalDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkSource = null

pub fn cg_image_property_iptc_ext_artwork_source():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkSource, LIBRARY, 'kCGImagePropertyIPTCExtArtworkSource') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkSourceInventoryNo = null

pub fn cg_image_property_iptc_ext_artwork_source_inventory_no():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkSourceInventoryNo, LIBRARY, 'kCGImagePropertyIPTCExtArtworkSourceInventoryNo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkSourceInvURL = null

pub fn cg_image_property_iptc_ext_artwork_source_inv_url():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkSourceInvURL, LIBRARY, 'kCGImagePropertyIPTCExtArtworkSourceInvURL') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkStylePeriod = null

pub fn cg_image_property_iptc_ext_artwork_style_period():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkStylePeriod, LIBRARY, 'kCGImagePropertyIPTCExtArtworkStylePeriod') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtArtworkTitle = null

pub fn cg_image_property_iptc_ext_artwork_title():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtArtworkTitle, LIBRARY, 'kCGImagePropertyIPTCExtArtworkTitle') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAudioBitrate = null

pub fn cg_image_property_iptc_ext_audio_bitrate():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAudioBitrate, LIBRARY, 'kCGImagePropertyIPTCExtAudioBitrate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAudioBitrateMode = null

pub fn cg_image_property_iptc_ext_audio_bitrate_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAudioBitrateMode, LIBRARY, 'kCGImagePropertyIPTCExtAudioBitrateMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtAudioChannelCount = null

pub fn cg_image_property_iptc_ext_audio_channel_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtAudioChannelCount, LIBRARY, 'kCGImagePropertyIPTCExtAudioChannelCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtCircaDateCreated = null

pub fn cg_image_property_iptc_ext_circa_date_created():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtCircaDateCreated, LIBRARY, 'kCGImagePropertyIPTCExtCircaDateCreated') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtContainerFormat = null

pub fn cg_image_property_iptc_ext_container_format():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtContainerFormat, LIBRARY, 'kCGImagePropertyIPTCExtContainerFormat') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtContainerFormatIdentifier = null

pub fn cg_image_property_iptc_ext_container_format_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtContainerFormatIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtContainerFormatIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtContainerFormatName = null

pub fn cg_image_property_iptc_ext_container_format_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtContainerFormatName, LIBRARY, 'kCGImagePropertyIPTCExtContainerFormatName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtContributor = null

pub fn cg_image_property_iptc_ext_contributor():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtContributor, LIBRARY, 'kCGImagePropertyIPTCExtContributor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtContributorIdentifier = null

pub fn cg_image_property_iptc_ext_contributor_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtContributorIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtContributorIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtContributorName = null

pub fn cg_image_property_iptc_ext_contributor_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtContributorName, LIBRARY, 'kCGImagePropertyIPTCExtContributorName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtContributorRole = null

pub fn cg_image_property_iptc_ext_contributor_role():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtContributorRole, LIBRARY, 'kCGImagePropertyIPTCExtContributorRole') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtCopyrightYear = null

pub fn cg_image_property_iptc_ext_copyright_year():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtCopyrightYear, LIBRARY, 'kCGImagePropertyIPTCExtCopyrightYear') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtCreator = null

pub fn cg_image_property_iptc_ext_creator():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtCreator, LIBRARY, 'kCGImagePropertyIPTCExtCreator') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtCreatorIdentifier = null

pub fn cg_image_property_iptc_ext_creator_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtCreatorIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtCreatorIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtCreatorName = null

pub fn cg_image_property_iptc_ext_creator_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtCreatorName, LIBRARY, 'kCGImagePropertyIPTCExtCreatorName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtCreatorRole = null

pub fn cg_image_property_iptc_ext_creator_role():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtCreatorRole, LIBRARY, 'kCGImagePropertyIPTCExtCreatorRole') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtControlledVocabularyTerm = null

pub fn cg_image_property_iptc_ext_controlled_vocabulary_term():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtControlledVocabularyTerm, LIBRARY, 'kCGImagePropertyIPTCExtControlledVocabularyTerm') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreen = null

pub fn cg_image_property_iptc_ext_data_on_screen():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreen, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreen') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreenRegion = null

pub fn cg_image_property_iptc_ext_data_on_screen_region():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreenRegion, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreenRegion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreenRegionD = null

pub fn cg_image_property_iptc_ext_data_on_screen_region_d():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreenRegionD, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreenRegionD') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreenRegionH = null

pub fn cg_image_property_iptc_ext_data_on_screen_region_h():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreenRegionH, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreenRegionH') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreenRegionText = null

pub fn cg_image_property_iptc_ext_data_on_screen_region_text():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreenRegionText, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreenRegionText') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreenRegionUnit = null

pub fn cg_image_property_iptc_ext_data_on_screen_region_unit():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreenRegionUnit, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreenRegionUnit') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreenRegionW = null

pub fn cg_image_property_iptc_ext_data_on_screen_region_w():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreenRegionW, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreenRegionW') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreenRegionX = null

pub fn cg_image_property_iptc_ext_data_on_screen_region_x():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreenRegionX, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreenRegionX') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDataOnScreenRegionY = null

pub fn cg_image_property_iptc_ext_data_on_screen_region_y():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDataOnScreenRegionY, LIBRARY, 'kCGImagePropertyIPTCExtDataOnScreenRegionY') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDigitalImageGUID = null

pub fn cg_image_property_iptc_ext_digital_image_guid():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDigitalImageGUID, LIBRARY, 'kCGImagePropertyIPTCExtDigitalImageGUID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDigitalSourceFileType = null

pub fn cg_image_property_iptc_ext_digital_source_file_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDigitalSourceFileType, LIBRARY, 'kCGImagePropertyIPTCExtDigitalSourceFileType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDigitalSourceType = null

pub fn cg_image_property_iptc_ext_digital_source_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDigitalSourceType, LIBRARY, 'kCGImagePropertyIPTCExtDigitalSourceType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDopesheet = null

pub fn cg_image_property_iptc_ext_dopesheet():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDopesheet, LIBRARY, 'kCGImagePropertyIPTCExtDopesheet') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDopesheetLink = null

pub fn cg_image_property_iptc_ext_dopesheet_link():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDopesheetLink, LIBRARY, 'kCGImagePropertyIPTCExtDopesheetLink') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDopesheetLinkLink = null

pub fn cg_image_property_iptc_ext_dopesheet_link_link():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDopesheetLinkLink, LIBRARY, 'kCGImagePropertyIPTCExtDopesheetLinkLink') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtDopesheetLinkLinkQualifier = null

pub fn cg_image_property_iptc_ext_dopesheet_link_link_qualifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtDopesheetLinkLinkQualifier, LIBRARY, 'kCGImagePropertyIPTCExtDopesheetLinkLinkQualifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEmbdEncRightsExpr = null

pub fn cg_image_property_iptc_ext_embd_enc_rights_expr():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEmbdEncRightsExpr, LIBRARY, 'kCGImagePropertyIPTCExtEmbdEncRightsExpr') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEmbeddedEncodedRightsExpr = null

pub fn cg_image_property_iptc_ext_embedded_encoded_rights_expr():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEmbeddedEncodedRightsExpr, LIBRARY, 'kCGImagePropertyIPTCExtEmbeddedEncodedRightsExpr') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEmbeddedEncodedRightsExprType = null

pub fn cg_image_property_iptc_ext_embedded_encoded_rights_expr_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEmbeddedEncodedRightsExprType, LIBRARY, 'kCGImagePropertyIPTCExtEmbeddedEncodedRightsExprType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEmbeddedEncodedRightsExprLangID = null

pub fn cg_image_property_iptc_ext_embedded_encoded_rights_expr_lang_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEmbeddedEncodedRightsExprLangID, LIBRARY, 'kCGImagePropertyIPTCExtEmbeddedEncodedRightsExprLangID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEpisode = null

pub fn cg_image_property_iptc_ext_episode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEpisode, LIBRARY, 'kCGImagePropertyIPTCExtEpisode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEpisodeIdentifier = null

pub fn cg_image_property_iptc_ext_episode_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEpisodeIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtEpisodeIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEpisodeName = null

pub fn cg_image_property_iptc_ext_episode_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEpisodeName, LIBRARY, 'kCGImagePropertyIPTCExtEpisodeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEpisodeNumber = null

pub fn cg_image_property_iptc_ext_episode_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEpisodeNumber, LIBRARY, 'kCGImagePropertyIPTCExtEpisodeNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtEvent = null

pub fn cg_image_property_iptc_ext_event():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtEvent, LIBRARY, 'kCGImagePropertyIPTCExtEvent') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtShownEvent = null

pub fn cg_image_property_iptc_ext_shown_event():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtShownEvent, LIBRARY, 'kCGImagePropertyIPTCExtShownEvent') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtShownEventIdentifier = null

pub fn cg_image_property_iptc_ext_shown_event_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtShownEventIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtShownEventIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtShownEventName = null

pub fn cg_image_property_iptc_ext_shown_event_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtShownEventName, LIBRARY, 'kCGImagePropertyIPTCExtShownEventName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtExternalMetadataLink = null

pub fn cg_image_property_iptc_ext_external_metadata_link():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtExternalMetadataLink, LIBRARY, 'kCGImagePropertyIPTCExtExternalMetadataLink') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtFeedIdentifier = null

pub fn cg_image_property_iptc_ext_feed_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtFeedIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtFeedIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtGenre = null

pub fn cg_image_property_iptc_ext_genre():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtGenre, LIBRARY, 'kCGImagePropertyIPTCExtGenre') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtGenreCvId = null

pub fn cg_image_property_iptc_ext_genre_cv_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtGenreCvId, LIBRARY, 'kCGImagePropertyIPTCExtGenreCvId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtGenreCvTermId = null

pub fn cg_image_property_iptc_ext_genre_cv_term_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtGenreCvTermId, LIBRARY, 'kCGImagePropertyIPTCExtGenreCvTermId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtGenreCvTermName = null

pub fn cg_image_property_iptc_ext_genre_cv_term_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtGenreCvTermName, LIBRARY, 'kCGImagePropertyIPTCExtGenreCvTermName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtGenreCvTermRefinedAbout = null

pub fn cg_image_property_iptc_ext_genre_cv_term_refined_about():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtGenreCvTermRefinedAbout, LIBRARY, 'kCGImagePropertyIPTCExtGenreCvTermRefinedAbout') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtHeadline = null

pub fn cg_image_property_iptc_ext_headline():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtHeadline, LIBRARY, 'kCGImagePropertyIPTCExtHeadline') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtIPTCLastEdited = null

pub fn cg_image_property_iptc_ext_iptc_last_edited():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtIPTCLastEdited, LIBRARY, 'kCGImagePropertyIPTCExtIPTCLastEdited') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLinkedEncRightsExpr = null

pub fn cg_image_property_iptc_ext_linked_enc_rights_expr():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLinkedEncRightsExpr, LIBRARY, 'kCGImagePropertyIPTCExtLinkedEncRightsExpr') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLinkedEncodedRightsExpr = null

pub fn cg_image_property_iptc_ext_linked_encoded_rights_expr():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLinkedEncodedRightsExpr, LIBRARY, 'kCGImagePropertyIPTCExtLinkedEncodedRightsExpr') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLinkedEncodedRightsExprType = null

pub fn cg_image_property_iptc_ext_linked_encoded_rights_expr_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLinkedEncodedRightsExprType, LIBRARY, 'kCGImagePropertyIPTCExtLinkedEncodedRightsExprType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLinkedEncodedRightsExprLangID = null

pub fn cg_image_property_iptc_ext_linked_encoded_rights_expr_lang_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLinkedEncodedRightsExprLangID, LIBRARY, 'kCGImagePropertyIPTCExtLinkedEncodedRightsExprLangID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationCreated = null

pub fn cg_image_property_iptc_ext_location_created():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationCreated, LIBRARY, 'kCGImagePropertyIPTCExtLocationCreated') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationCity = null

pub fn cg_image_property_iptc_ext_location_city():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationCity, LIBRARY, 'kCGImagePropertyIPTCExtLocationCity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationCountryCode = null

pub fn cg_image_property_iptc_ext_location_country_code():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationCountryCode, LIBRARY, 'kCGImagePropertyIPTCExtLocationCountryCode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationCountryName = null

pub fn cg_image_property_iptc_ext_location_country_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationCountryName, LIBRARY, 'kCGImagePropertyIPTCExtLocationCountryName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationGPSAltitude = null

pub fn cg_image_property_iptc_ext_location_gps_altitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationGPSAltitude, LIBRARY, 'kCGImagePropertyIPTCExtLocationGPSAltitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationGPSLatitude = null

pub fn cg_image_property_iptc_ext_location_gps_latitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationGPSLatitude, LIBRARY, 'kCGImagePropertyIPTCExtLocationGPSLatitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationGPSLongitude = null

pub fn cg_image_property_iptc_ext_location_gps_longitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationGPSLongitude, LIBRARY, 'kCGImagePropertyIPTCExtLocationGPSLongitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationIdentifier = null

pub fn cg_image_property_iptc_ext_location_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtLocationIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationLocationId = null

pub fn cg_image_property_iptc_ext_location_location_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationLocationId, LIBRARY, 'kCGImagePropertyIPTCExtLocationLocationId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationLocationName = null

pub fn cg_image_property_iptc_ext_location_location_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationLocationName, LIBRARY, 'kCGImagePropertyIPTCExtLocationLocationName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationProvinceState = null

pub fn cg_image_property_iptc_ext_location_province_state():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationProvinceState, LIBRARY, 'kCGImagePropertyIPTCExtLocationProvinceState') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationSublocation = null

pub fn cg_image_property_iptc_ext_location_sublocation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationSublocation, LIBRARY, 'kCGImagePropertyIPTCExtLocationSublocation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationWorldRegion = null

pub fn cg_image_property_iptc_ext_location_world_region():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationWorldRegion, LIBRARY, 'kCGImagePropertyIPTCExtLocationWorldRegion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtLocationShown = null

pub fn cg_image_property_iptc_ext_location_shown():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtLocationShown, LIBRARY, 'kCGImagePropertyIPTCExtLocationShown') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtMaxAvailHeight = null

pub fn cg_image_property_iptc_ext_max_avail_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtMaxAvailHeight, LIBRARY, 'kCGImagePropertyIPTCExtMaxAvailHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtMaxAvailWidth = null

pub fn cg_image_property_iptc_ext_max_avail_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtMaxAvailWidth, LIBRARY, 'kCGImagePropertyIPTCExtMaxAvailWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtModelAge = null

pub fn cg_image_property_iptc_ext_model_age():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtModelAge, LIBRARY, 'kCGImagePropertyIPTCExtModelAge') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtOrganisationInImageCode = null

pub fn cg_image_property_iptc_ext_organisation_in_image_code():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtOrganisationInImageCode, LIBRARY, 'kCGImagePropertyIPTCExtOrganisationInImageCode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtOrganisationInImageName = null

pub fn cg_image_property_iptc_ext_organisation_in_image_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtOrganisationInImageName, LIBRARY, 'kCGImagePropertyIPTCExtOrganisationInImageName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonHeard = null

pub fn cg_image_property_iptc_ext_person_heard():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonHeard, LIBRARY, 'kCGImagePropertyIPTCExtPersonHeard') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonHeardIdentifier = null

pub fn cg_image_property_iptc_ext_person_heard_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonHeardIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtPersonHeardIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonHeardName = null

pub fn cg_image_property_iptc_ext_person_heard_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonHeardName, LIBRARY, 'kCGImagePropertyIPTCExtPersonHeardName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImage = null

pub fn cg_image_property_iptc_ext_person_in_image():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImage, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageWDetails = null

pub fn cg_image_property_iptc_ext_person_in_image_w_details():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageWDetails, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageWDetails') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageCharacteristic = null

pub fn cg_image_property_iptc_ext_person_in_image_characteristic():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageCharacteristic, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageCharacteristic') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageCvTermCvId = null

pub fn cg_image_property_iptc_ext_person_in_image_cv_term_cv_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageCvTermCvId, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageCvTermCvId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageCvTermId = null

pub fn cg_image_property_iptc_ext_person_in_image_cv_term_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageCvTermId, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageCvTermId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageCvTermName = null

pub fn cg_image_property_iptc_ext_person_in_image_cv_term_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageCvTermName, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageCvTermName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageCvTermRefinedAbout = null

pub fn cg_image_property_iptc_ext_person_in_image_cv_term_refined_about():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageCvTermRefinedAbout, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageCvTermRefinedAbout') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageDescription = null

pub fn cg_image_property_iptc_ext_person_in_image_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageDescription, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageId = null

pub fn cg_image_property_iptc_ext_person_in_image_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageId, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPersonInImageName = null

pub fn cg_image_property_iptc_ext_person_in_image_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPersonInImageName, LIBRARY, 'kCGImagePropertyIPTCExtPersonInImageName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtProductInImage = null

pub fn cg_image_property_iptc_ext_product_in_image():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtProductInImage, LIBRARY, 'kCGImagePropertyIPTCExtProductInImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtProductInImageDescription = null

pub fn cg_image_property_iptc_ext_product_in_image_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtProductInImageDescription, LIBRARY, 'kCGImagePropertyIPTCExtProductInImageDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtProductInImageGTIN = null

pub fn cg_image_property_iptc_ext_product_in_image_gtin():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtProductInImageGTIN, LIBRARY, 'kCGImagePropertyIPTCExtProductInImageGTIN') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtProductInImageName = null

pub fn cg_image_property_iptc_ext_product_in_image_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtProductInImageName, LIBRARY, 'kCGImagePropertyIPTCExtProductInImageName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPublicationEvent = null

pub fn cg_image_property_iptc_ext_publication_event():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPublicationEvent, LIBRARY, 'kCGImagePropertyIPTCExtPublicationEvent') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPublicationEventDate = null

pub fn cg_image_property_iptc_ext_publication_event_date():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPublicationEventDate, LIBRARY, 'kCGImagePropertyIPTCExtPublicationEventDate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPublicationEventIdentifier = null

pub fn cg_image_property_iptc_ext_publication_event_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPublicationEventIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtPublicationEventIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtPublicationEventName = null

pub fn cg_image_property_iptc_ext_publication_event_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtPublicationEventName, LIBRARY, 'kCGImagePropertyIPTCExtPublicationEventName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRating = null

pub fn cg_image_property_iptc_ext_rating():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRating, LIBRARY, 'kCGImagePropertyIPTCExtRating') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRatingRegion = null

pub fn cg_image_property_iptc_ext_rating_rating_region():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRatingRegion, LIBRARY, 'kCGImagePropertyIPTCExtRatingRatingRegion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionCity = null

pub fn cg_image_property_iptc_ext_rating_region_city():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionCity, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionCity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionCountryCode = null

pub fn cg_image_property_iptc_ext_rating_region_country_code():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionCountryCode, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionCountryCode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionCountryName = null

pub fn cg_image_property_iptc_ext_rating_region_country_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionCountryName, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionCountryName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionGPSAltitude = null

pub fn cg_image_property_iptc_ext_rating_region_gps_altitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionGPSAltitude, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionGPSAltitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionGPSLatitude = null

pub fn cg_image_property_iptc_ext_rating_region_gps_latitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionGPSLatitude, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionGPSLatitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionGPSLongitude = null

pub fn cg_image_property_iptc_ext_rating_region_gps_longitude():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionGPSLongitude, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionGPSLongitude') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionIdentifier = null

pub fn cg_image_property_iptc_ext_rating_region_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionLocationId = null

pub fn cg_image_property_iptc_ext_rating_region_location_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionLocationId, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionLocationId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionLocationName = null

pub fn cg_image_property_iptc_ext_rating_region_location_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionLocationName, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionLocationName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionProvinceState = null

pub fn cg_image_property_iptc_ext_rating_region_province_state():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionProvinceState, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionProvinceState') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionSublocation = null

pub fn cg_image_property_iptc_ext_rating_region_sublocation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionSublocation, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionSublocation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingRegionWorldRegion = null

pub fn cg_image_property_iptc_ext_rating_region_world_region():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingRegionWorldRegion, LIBRARY, 'kCGImagePropertyIPTCExtRatingRegionWorldRegion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingScaleMaxValue = null

pub fn cg_image_property_iptc_ext_rating_scale_max_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingScaleMaxValue, LIBRARY, 'kCGImagePropertyIPTCExtRatingScaleMaxValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingScaleMinValue = null

pub fn cg_image_property_iptc_ext_rating_scale_min_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingScaleMinValue, LIBRARY, 'kCGImagePropertyIPTCExtRatingScaleMinValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingSourceLink = null

pub fn cg_image_property_iptc_ext_rating_source_link():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingSourceLink, LIBRARY, 'kCGImagePropertyIPTCExtRatingSourceLink') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingValue = null

pub fn cg_image_property_iptc_ext_rating_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingValue, LIBRARY, 'kCGImagePropertyIPTCExtRatingValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRatingValueLogoLink = null

pub fn cg_image_property_iptc_ext_rating_value_logo_link():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRatingValueLogoLink, LIBRARY, 'kCGImagePropertyIPTCExtRatingValueLogoLink') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRegistryID = null

pub fn cg_image_property_iptc_ext_registry_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRegistryID, LIBRARY, 'kCGImagePropertyIPTCExtRegistryID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRegistryEntryRole = null

pub fn cg_image_property_iptc_ext_registry_entry_role():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRegistryEntryRole, LIBRARY, 'kCGImagePropertyIPTCExtRegistryEntryRole') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRegistryItemID = null

pub fn cg_image_property_iptc_ext_registry_item_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRegistryItemID, LIBRARY, 'kCGImagePropertyIPTCExtRegistryItemID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtRegistryOrganisationID = null

pub fn cg_image_property_iptc_ext_registry_organisation_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtRegistryOrganisationID, LIBRARY, 'kCGImagePropertyIPTCExtRegistryOrganisationID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtReleaseReady = null

pub fn cg_image_property_iptc_ext_release_ready():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtReleaseReady, LIBRARY, 'kCGImagePropertyIPTCExtReleaseReady') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSeason = null

pub fn cg_image_property_iptc_ext_season():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSeason, LIBRARY, 'kCGImagePropertyIPTCExtSeason') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSeasonIdentifier = null

pub fn cg_image_property_iptc_ext_season_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSeasonIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtSeasonIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSeasonName = null

pub fn cg_image_property_iptc_ext_season_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSeasonName, LIBRARY, 'kCGImagePropertyIPTCExtSeasonName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSeasonNumber = null

pub fn cg_image_property_iptc_ext_season_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSeasonNumber, LIBRARY, 'kCGImagePropertyIPTCExtSeasonNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSeries = null

pub fn cg_image_property_iptc_ext_series():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSeries, LIBRARY, 'kCGImagePropertyIPTCExtSeries') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSeriesIdentifier = null

pub fn cg_image_property_iptc_ext_series_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSeriesIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtSeriesIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSeriesName = null

pub fn cg_image_property_iptc_ext_series_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSeriesName, LIBRARY, 'kCGImagePropertyIPTCExtSeriesName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtStorylineIdentifier = null

pub fn cg_image_property_iptc_ext_storyline_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtStorylineIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtStorylineIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtStreamReady = null

pub fn cg_image_property_iptc_ext_stream_ready():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtStreamReady, LIBRARY, 'kCGImagePropertyIPTCExtStreamReady') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtStylePeriod = null

pub fn cg_image_property_iptc_ext_style_period():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtStylePeriod, LIBRARY, 'kCGImagePropertyIPTCExtStylePeriod') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSupplyChainSource = null

pub fn cg_image_property_iptc_ext_supply_chain_source():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSupplyChainSource, LIBRARY, 'kCGImagePropertyIPTCExtSupplyChainSource') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSupplyChainSourceIdentifier = null

pub fn cg_image_property_iptc_ext_supply_chain_source_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSupplyChainSourceIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtSupplyChainSourceIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtSupplyChainSourceName = null

pub fn cg_image_property_iptc_ext_supply_chain_source_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtSupplyChainSourceName, LIBRARY, 'kCGImagePropertyIPTCExtSupplyChainSourceName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtTemporalCoverage = null

pub fn cg_image_property_iptc_ext_temporal_coverage():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtTemporalCoverage, LIBRARY, 'kCGImagePropertyIPTCExtTemporalCoverage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtTemporalCoverageFrom = null

pub fn cg_image_property_iptc_ext_temporal_coverage_from():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtTemporalCoverageFrom, LIBRARY, 'kCGImagePropertyIPTCExtTemporalCoverageFrom') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtTemporalCoverageTo = null

pub fn cg_image_property_iptc_ext_temporal_coverage_to():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtTemporalCoverageTo, LIBRARY, 'kCGImagePropertyIPTCExtTemporalCoverageTo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtTranscript = null

pub fn cg_image_property_iptc_ext_transcript():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtTranscript, LIBRARY, 'kCGImagePropertyIPTCExtTranscript') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtTranscriptLink = null

pub fn cg_image_property_iptc_ext_transcript_link():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtTranscriptLink, LIBRARY, 'kCGImagePropertyIPTCExtTranscriptLink') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtTranscriptLinkLink = null

pub fn cg_image_property_iptc_ext_transcript_link_link():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtTranscriptLinkLink, LIBRARY, 'kCGImagePropertyIPTCExtTranscriptLinkLink') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtTranscriptLinkLinkQualifier = null

pub fn cg_image_property_iptc_ext_transcript_link_link_qualifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtTranscriptLinkLinkQualifier, LIBRARY, 'kCGImagePropertyIPTCExtTranscriptLinkLinkQualifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVideoBitrate = null

pub fn cg_image_property_iptc_ext_video_bitrate():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVideoBitrate, LIBRARY, 'kCGImagePropertyIPTCExtVideoBitrate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVideoBitrateMode = null

pub fn cg_image_property_iptc_ext_video_bitrate_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVideoBitrateMode, LIBRARY, 'kCGImagePropertyIPTCExtVideoBitrateMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVideoDisplayAspectRatio = null

pub fn cg_image_property_iptc_ext_video_display_aspect_ratio():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVideoDisplayAspectRatio, LIBRARY, 'kCGImagePropertyIPTCExtVideoDisplayAspectRatio') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVideoEncodingProfile = null

pub fn cg_image_property_iptc_ext_video_encoding_profile():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVideoEncodingProfile, LIBRARY, 'kCGImagePropertyIPTCExtVideoEncodingProfile') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVideoShotType = null

pub fn cg_image_property_iptc_ext_video_shot_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVideoShotType, LIBRARY, 'kCGImagePropertyIPTCExtVideoShotType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVideoShotTypeIdentifier = null

pub fn cg_image_property_iptc_ext_video_shot_type_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVideoShotTypeIdentifier, LIBRARY, 'kCGImagePropertyIPTCExtVideoShotTypeIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVideoShotTypeName = null

pub fn cg_image_property_iptc_ext_video_shot_type_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVideoShotTypeName, LIBRARY, 'kCGImagePropertyIPTCExtVideoShotTypeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVideoStreamsCount = null

pub fn cg_image_property_iptc_ext_video_streams_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVideoStreamsCount, LIBRARY, 'kCGImagePropertyIPTCExtVideoStreamsCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtVisualColor = null

pub fn cg_image_property_iptc_ext_visual_color():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtVisualColor, LIBRARY, 'kCGImagePropertyIPTCExtVisualColor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtWorkflowTag = null

pub fn cg_image_property_iptc_ext_workflow_tag():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtWorkflowTag, LIBRARY, 'kCGImagePropertyIPTCExtWorkflowTag') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtWorkflowTagCvId = null

pub fn cg_image_property_iptc_ext_workflow_tag_cv_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtWorkflowTagCvId, LIBRARY, 'kCGImagePropertyIPTCExtWorkflowTagCvId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtWorkflowTagCvTermId = null

pub fn cg_image_property_iptc_ext_workflow_tag_cv_term_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtWorkflowTagCvTermId, LIBRARY, 'kCGImagePropertyIPTCExtWorkflowTagCvTermId') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtWorkflowTagCvTermName = null

pub fn cg_image_property_iptc_ext_workflow_tag_cv_term_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtWorkflowTagCvTermName, LIBRARY, 'kCGImagePropertyIPTCExtWorkflowTagCvTermName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCExtWorkflowTagCvTermRefinedAbout = null

pub fn cg_image_property_iptc_ext_workflow_tag_cv_term_refined_about():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCExtWorkflowTagCvTermRefinedAbout, LIBRARY, 'kCGImagePropertyIPTCExtWorkflowTagCvTermRefinedAbout') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContactInfoCity = null

pub fn cg_image_property_iptc_contact_info_city():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContactInfoCity, LIBRARY, 'kCGImagePropertyIPTCContactInfoCity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContactInfoCountry = null

pub fn cg_image_property_iptc_contact_info_country():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContactInfoCountry, LIBRARY, 'kCGImagePropertyIPTCContactInfoCountry') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContactInfoAddress = null

pub fn cg_image_property_iptc_contact_info_address():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContactInfoAddress, LIBRARY, 'kCGImagePropertyIPTCContactInfoAddress') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContactInfoPostalCode = null

pub fn cg_image_property_iptc_contact_info_postal_code():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContactInfoPostalCode, LIBRARY, 'kCGImagePropertyIPTCContactInfoPostalCode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContactInfoStateProvince = null

pub fn cg_image_property_iptc_contact_info_state_province():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContactInfoStateProvince, LIBRARY, 'kCGImagePropertyIPTCContactInfoStateProvince') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContactInfoEmails = null

pub fn cg_image_property_iptc_contact_info_emails():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContactInfoEmails, LIBRARY, 'kCGImagePropertyIPTCContactInfoEmails') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContactInfoPhones = null

pub fn cg_image_property_iptc_contact_info_phones():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContactInfoPhones, LIBRARY, 'kCGImagePropertyIPTCContactInfoPhones') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyIPTCContactInfoWebURLs = null

pub fn cg_image_property_iptc_contact_info_web_urls():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyIPTCContactInfoWebURLs, LIBRARY, 'kCGImagePropertyIPTCContactInfoWebURLs') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageProperty8BIMLayerNames = null

pub fn cg_image_property8_bim_layer_names():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageProperty8BIMLayerNames, LIBRARY, 'kCGImageProperty8BIMLayerNames') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageProperty8BIMVersion = null

pub fn cg_image_property8_bim_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageProperty8BIMVersion, LIBRARY, 'kCGImageProperty8BIMVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGVersion = null

pub fn cg_image_property_dng_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGVersion, LIBRARY, 'kCGImagePropertyDNGVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBackwardVersion = null

pub fn cg_image_property_dng_backward_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBackwardVersion, LIBRARY, 'kCGImagePropertyDNGBackwardVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGUniqueCameraModel = null

pub fn cg_image_property_dng_unique_camera_model():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGUniqueCameraModel, LIBRARY, 'kCGImagePropertyDNGUniqueCameraModel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGLocalizedCameraModel = null

pub fn cg_image_property_dng_localized_camera_model():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGLocalizedCameraModel, LIBRARY, 'kCGImagePropertyDNGLocalizedCameraModel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCameraSerialNumber = null

pub fn cg_image_property_dng_camera_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCameraSerialNumber, LIBRARY, 'kCGImagePropertyDNGCameraSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGLensInfo = null

pub fn cg_image_property_dng_lens_info():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGLensInfo, LIBRARY, 'kCGImagePropertyDNGLensInfo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBlackLevel = null

pub fn cg_image_property_dng_black_level():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBlackLevel, LIBRARY, 'kCGImagePropertyDNGBlackLevel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGWhiteLevel = null

pub fn cg_image_property_dng_white_level():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGWhiteLevel, LIBRARY, 'kCGImagePropertyDNGWhiteLevel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCalibrationIlluminant1 = null

pub fn cg_image_property_dng_calibration_illuminant1():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCalibrationIlluminant1, LIBRARY, 'kCGImagePropertyDNGCalibrationIlluminant1') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCalibrationIlluminant2 = null

pub fn cg_image_property_dng_calibration_illuminant2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCalibrationIlluminant2, LIBRARY, 'kCGImagePropertyDNGCalibrationIlluminant2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGColorMatrix1 = null

pub fn cg_image_property_dng_color_matrix1():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGColorMatrix1, LIBRARY, 'kCGImagePropertyDNGColorMatrix1') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGColorMatrix2 = null

pub fn cg_image_property_dng_color_matrix2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGColorMatrix2, LIBRARY, 'kCGImagePropertyDNGColorMatrix2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCameraCalibration1 = null

pub fn cg_image_property_dng_camera_calibration1():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCameraCalibration1, LIBRARY, 'kCGImagePropertyDNGCameraCalibration1') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCameraCalibration2 = null

pub fn cg_image_property_dng_camera_calibration2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCameraCalibration2, LIBRARY, 'kCGImagePropertyDNGCameraCalibration2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGAsShotNeutral = null

pub fn cg_image_property_dngas_shot_neutral():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGAsShotNeutral, LIBRARY, 'kCGImagePropertyDNGAsShotNeutral') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGAsShotWhiteXY = null

pub fn cg_image_property_dngas_shot_white_xy():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGAsShotWhiteXY, LIBRARY, 'kCGImagePropertyDNGAsShotWhiteXY') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBaselineExposure = null

pub fn cg_image_property_dng_baseline_exposure():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBaselineExposure, LIBRARY, 'kCGImagePropertyDNGBaselineExposure') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBaselineNoise = null

pub fn cg_image_property_dng_baseline_noise():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBaselineNoise, LIBRARY, 'kCGImagePropertyDNGBaselineNoise') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBaselineSharpness = null

pub fn cg_image_property_dng_baseline_sharpness():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBaselineSharpness, LIBRARY, 'kCGImagePropertyDNGBaselineSharpness') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGPrivateData = null

pub fn cg_image_property_dng_private_data():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGPrivateData, LIBRARY, 'kCGImagePropertyDNGPrivateData') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCameraCalibrationSignature = null

pub fn cg_image_property_dng_camera_calibration_signature():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCameraCalibrationSignature, LIBRARY, 'kCGImagePropertyDNGCameraCalibrationSignature') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileCalibrationSignature = null

pub fn cg_image_property_dng_profile_calibration_signature():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileCalibrationSignature, LIBRARY, 'kCGImagePropertyDNGProfileCalibrationSignature') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGNoiseProfile = null

pub fn cg_image_property_dng_noise_profile():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGNoiseProfile, LIBRARY, 'kCGImagePropertyDNGNoiseProfile') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGWarpRectilinear = null

pub fn cg_image_property_dng_warp_rectilinear():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGWarpRectilinear, LIBRARY, 'kCGImagePropertyDNGWarpRectilinear') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGWarpFisheye = null

pub fn cg_image_property_dng_warp_fisheye():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGWarpFisheye, LIBRARY, 'kCGImagePropertyDNGWarpFisheye') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGFixVignetteRadial = null

pub fn cg_image_property_dng_fix_vignette_radial():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGFixVignetteRadial, LIBRARY, 'kCGImagePropertyDNGFixVignetteRadial') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGActiveArea = null

pub fn cg_image_property_dng_active_area():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGActiveArea, LIBRARY, 'kCGImagePropertyDNGActiveArea') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGAnalogBalance = null

pub fn cg_image_property_dng_analog_balance():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGAnalogBalance, LIBRARY, 'kCGImagePropertyDNGAnalogBalance') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGAntiAliasStrength = null

pub fn cg_image_property_dng_anti_alias_strength():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGAntiAliasStrength, LIBRARY, 'kCGImagePropertyDNGAntiAliasStrength') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGAsShotICCProfile = null

pub fn cg_image_property_dngas_shot_icc_profile():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGAsShotICCProfile, LIBRARY, 'kCGImagePropertyDNGAsShotICCProfile') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGAsShotPreProfileMatrix = null

pub fn cg_image_property_dngas_shot_pre_profile_matrix():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGAsShotPreProfileMatrix, LIBRARY, 'kCGImagePropertyDNGAsShotPreProfileMatrix') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGAsShotProfileName = null

pub fn cg_image_property_dngas_shot_profile_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGAsShotProfileName, LIBRARY, 'kCGImagePropertyDNGAsShotProfileName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBaselineExposureOffset = null

pub fn cg_image_property_dng_baseline_exposure_offset():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBaselineExposureOffset, LIBRARY, 'kCGImagePropertyDNGBaselineExposureOffset') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBayerGreenSplit = null

pub fn cg_image_property_dng_bayer_green_split():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBayerGreenSplit, LIBRARY, 'kCGImagePropertyDNGBayerGreenSplit') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBestQualityScale = null

pub fn cg_image_property_dng_best_quality_scale():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBestQualityScale, LIBRARY, 'kCGImagePropertyDNGBestQualityScale') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBlackLevelDeltaH = null

pub fn cg_image_property_dng_black_level_delta_h():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBlackLevelDeltaH, LIBRARY, 'kCGImagePropertyDNGBlackLevelDeltaH') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBlackLevelDeltaV = null

pub fn cg_image_property_dng_black_level_delta_v():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBlackLevelDeltaV, LIBRARY, 'kCGImagePropertyDNGBlackLevelDeltaV') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGBlackLevelRepeatDim = null

pub fn cg_image_property_dng_black_level_repeat_dim():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGBlackLevelRepeatDim, LIBRARY, 'kCGImagePropertyDNGBlackLevelRepeatDim') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCFALayout = null

pub fn cg_image_property_dngcfa_layout():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCFALayout, LIBRARY, 'kCGImagePropertyDNGCFALayout') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCFAPlaneColor = null

pub fn cg_image_property_dngcfa_plane_color():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCFAPlaneColor, LIBRARY, 'kCGImagePropertyDNGCFAPlaneColor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGChromaBlurRadius = null

pub fn cg_image_property_dng_chroma_blur_radius():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGChromaBlurRadius, LIBRARY, 'kCGImagePropertyDNGChromaBlurRadius') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGColorimetricReference = null

pub fn cg_image_property_dng_colorimetric_reference():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGColorimetricReference, LIBRARY, 'kCGImagePropertyDNGColorimetricReference') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCurrentICCProfile = null

pub fn cg_image_property_dng_current_icc_profile():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCurrentICCProfile, LIBRARY, 'kCGImagePropertyDNGCurrentICCProfile') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGCurrentPreProfileMatrix = null

pub fn cg_image_property_dng_current_pre_profile_matrix():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGCurrentPreProfileMatrix, LIBRARY, 'kCGImagePropertyDNGCurrentPreProfileMatrix') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGDefaultBlackRender = null

pub fn cg_image_property_dng_default_black_render():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGDefaultBlackRender, LIBRARY, 'kCGImagePropertyDNGDefaultBlackRender') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGDefaultCropOrigin = null

pub fn cg_image_property_dng_default_crop_origin():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGDefaultCropOrigin, LIBRARY, 'kCGImagePropertyDNGDefaultCropOrigin') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGDefaultCropSize = null

pub fn cg_image_property_dng_default_crop_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGDefaultCropSize, LIBRARY, 'kCGImagePropertyDNGDefaultCropSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGDefaultScale = null

pub fn cg_image_property_dng_default_scale():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGDefaultScale, LIBRARY, 'kCGImagePropertyDNGDefaultScale') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGDefaultUserCrop = null

pub fn cg_image_property_dng_default_user_crop():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGDefaultUserCrop, LIBRARY, 'kCGImagePropertyDNGDefaultUserCrop') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGExtraCameraProfiles = null

pub fn cg_image_property_dng_extra_camera_profiles():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGExtraCameraProfiles, LIBRARY, 'kCGImagePropertyDNGExtraCameraProfiles') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGForwardMatrix1 = null

pub fn cg_image_property_dng_forward_matrix1():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGForwardMatrix1, LIBRARY, 'kCGImagePropertyDNGForwardMatrix1') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGForwardMatrix2 = null

pub fn cg_image_property_dng_forward_matrix2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGForwardMatrix2, LIBRARY, 'kCGImagePropertyDNGForwardMatrix2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGLinearizationTable = null

pub fn cg_image_property_dng_linearization_table():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGLinearizationTable, LIBRARY, 'kCGImagePropertyDNGLinearizationTable') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGLinearResponseLimit = null

pub fn cg_image_property_dng_linear_response_limit():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGLinearResponseLimit, LIBRARY, 'kCGImagePropertyDNGLinearResponseLimit') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGMakerNoteSafety = null

pub fn cg_image_property_dng_maker_note_safety():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGMakerNoteSafety, LIBRARY, 'kCGImagePropertyDNGMakerNoteSafety') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGMaskedAreas = null

pub fn cg_image_property_dng_masked_areas():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGMaskedAreas, LIBRARY, 'kCGImagePropertyDNGMaskedAreas') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGNewRawImageDigest = null

pub fn cg_image_property_dng_new_raw_image_digest():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGNewRawImageDigest, LIBRARY, 'kCGImagePropertyDNGNewRawImageDigest') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGNoiseReductionApplied = null

pub fn cg_image_property_dng_noise_reduction_applied():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGNoiseReductionApplied, LIBRARY, 'kCGImagePropertyDNGNoiseReductionApplied') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOpcodeList1 = null

pub fn cg_image_property_dng_opcode_list1():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOpcodeList1, LIBRARY, 'kCGImagePropertyDNGOpcodeList1') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOpcodeList2 = null

pub fn cg_image_property_dng_opcode_list2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOpcodeList2, LIBRARY, 'kCGImagePropertyDNGOpcodeList2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOpcodeList3 = null

pub fn cg_image_property_dng_opcode_list3():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOpcodeList3, LIBRARY, 'kCGImagePropertyDNGOpcodeList3') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOriginalBestQualityFinalSize = null

pub fn cg_image_property_dng_original_best_quality_final_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOriginalBestQualityFinalSize, LIBRARY, 'kCGImagePropertyDNGOriginalBestQualityFinalSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOriginalDefaultCropSize = null

pub fn cg_image_property_dng_original_default_crop_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOriginalDefaultCropSize, LIBRARY, 'kCGImagePropertyDNGOriginalDefaultCropSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOriginalDefaultFinalSize = null

pub fn cg_image_property_dng_original_default_final_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOriginalDefaultFinalSize, LIBRARY, 'kCGImagePropertyDNGOriginalDefaultFinalSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOriginalRawFileData = null

pub fn cg_image_property_dng_original_raw_file_data():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOriginalRawFileData, LIBRARY, 'kCGImagePropertyDNGOriginalRawFileData') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOriginalRawFileDigest = null

pub fn cg_image_property_dng_original_raw_file_digest():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOriginalRawFileDigest, LIBRARY, 'kCGImagePropertyDNGOriginalRawFileDigest') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGOriginalRawFileName = null

pub fn cg_image_property_dng_original_raw_file_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGOriginalRawFileName, LIBRARY, 'kCGImagePropertyDNGOriginalRawFileName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGPreviewApplicationName = null

pub fn cg_image_property_dng_preview_application_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGPreviewApplicationName, LIBRARY, 'kCGImagePropertyDNGPreviewApplicationName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGPreviewApplicationVersion = null

pub fn cg_image_property_dng_preview_application_version():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGPreviewApplicationVersion, LIBRARY, 'kCGImagePropertyDNGPreviewApplicationVersion') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGPreviewColorSpace = null

pub fn cg_image_property_dng_preview_color_space():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGPreviewColorSpace, LIBRARY, 'kCGImagePropertyDNGPreviewColorSpace') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGPreviewDateTime = null

pub fn cg_image_property_dng_preview_date_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGPreviewDateTime, LIBRARY, 'kCGImagePropertyDNGPreviewDateTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGPreviewSettingsDigest = null

pub fn cg_image_property_dng_preview_settings_digest():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGPreviewSettingsDigest, LIBRARY, 'kCGImagePropertyDNGPreviewSettingsDigest') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGPreviewSettingsName = null

pub fn cg_image_property_dng_preview_settings_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGPreviewSettingsName, LIBRARY, 'kCGImagePropertyDNGPreviewSettingsName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileCopyright = null

pub fn cg_image_property_dng_profile_copyright():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileCopyright, LIBRARY, 'kCGImagePropertyDNGProfileCopyright') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileEmbedPolicy = null

pub fn cg_image_property_dng_profile_embed_policy():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileEmbedPolicy, LIBRARY, 'kCGImagePropertyDNGProfileEmbedPolicy') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileHueSatMapData1 = null

pub fn cg_image_property_dng_profile_hue_sat_map_data1():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileHueSatMapData1, LIBRARY, 'kCGImagePropertyDNGProfileHueSatMapData1') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileHueSatMapData2 = null

pub fn cg_image_property_dng_profile_hue_sat_map_data2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileHueSatMapData2, LIBRARY, 'kCGImagePropertyDNGProfileHueSatMapData2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileHueSatMapDims = null

pub fn cg_image_property_dng_profile_hue_sat_map_dims():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileHueSatMapDims, LIBRARY, 'kCGImagePropertyDNGProfileHueSatMapDims') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileHueSatMapEncoding = null

pub fn cg_image_property_dng_profile_hue_sat_map_encoding():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileHueSatMapEncoding, LIBRARY, 'kCGImagePropertyDNGProfileHueSatMapEncoding') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileLookTableData = null

pub fn cg_image_property_dng_profile_look_table_data():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileLookTableData, LIBRARY, 'kCGImagePropertyDNGProfileLookTableData') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileLookTableDims = null

pub fn cg_image_property_dng_profile_look_table_dims():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileLookTableDims, LIBRARY, 'kCGImagePropertyDNGProfileLookTableDims') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileLookTableEncoding = null

pub fn cg_image_property_dng_profile_look_table_encoding():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileLookTableEncoding, LIBRARY, 'kCGImagePropertyDNGProfileLookTableEncoding') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileName = null

pub fn cg_image_property_dng_profile_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileName, LIBRARY, 'kCGImagePropertyDNGProfileName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGProfileToneCurve = null

pub fn cg_image_property_dng_profile_tone_curve():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGProfileToneCurve, LIBRARY, 'kCGImagePropertyDNGProfileToneCurve') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGRawDataUniqueID = null

pub fn cg_image_property_dng_raw_data_unique_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGRawDataUniqueID, LIBRARY, 'kCGImagePropertyDNGRawDataUniqueID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGRawImageDigest = null

pub fn cg_image_property_dng_raw_image_digest():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGRawImageDigest, LIBRARY, 'kCGImagePropertyDNGRawImageDigest') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGRawToPreviewGain = null

pub fn cg_image_property_dng_raw_to_preview_gain():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGRawToPreviewGain, LIBRARY, 'kCGImagePropertyDNGRawToPreviewGain') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGReductionMatrix1 = null

pub fn cg_image_property_dng_reduction_matrix1():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGReductionMatrix1, LIBRARY, 'kCGImagePropertyDNGReductionMatrix1') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGReductionMatrix2 = null

pub fn cg_image_property_dng_reduction_matrix2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGReductionMatrix2, LIBRARY, 'kCGImagePropertyDNGReductionMatrix2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGRowInterleaveFactor = null

pub fn cg_image_property_dng_row_interleave_factor():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGRowInterleaveFactor, LIBRARY, 'kCGImagePropertyDNGRowInterleaveFactor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGShadowScale = null

pub fn cg_image_property_dng_shadow_scale():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGShadowScale, LIBRARY, 'kCGImagePropertyDNGShadowScale') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyDNGSubTileBlockSize = null

pub fn cg_image_property_dng_sub_tile_block_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyDNGSubTileBlockSize, LIBRARY, 'kCGImagePropertyDNGSubTileBlockSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFDescription = null

pub fn cg_image_property_ciff_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFDescription, LIBRARY, 'kCGImagePropertyCIFFDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFFirmware = null

pub fn cg_image_property_ciff_firmware():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFFirmware, LIBRARY, 'kCGImagePropertyCIFFFirmware') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFOwnerName = null

pub fn cg_image_property_ciff_owner_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFOwnerName, LIBRARY, 'kCGImagePropertyCIFFOwnerName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFImageName = null

pub fn cg_image_property_ciff_image_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFImageName, LIBRARY, 'kCGImagePropertyCIFFImageName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFImageFileName = null

pub fn cg_image_property_ciff_image_file_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFImageFileName, LIBRARY, 'kCGImagePropertyCIFFImageFileName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFReleaseMethod = null

pub fn cg_image_property_ciff_release_method():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFReleaseMethod, LIBRARY, 'kCGImagePropertyCIFFReleaseMethod') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFReleaseTiming = null

pub fn cg_image_property_ciff_release_timing():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFReleaseTiming, LIBRARY, 'kCGImagePropertyCIFFReleaseTiming') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFRecordID = null

pub fn cg_image_property_ciff_record_id():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFRecordID, LIBRARY, 'kCGImagePropertyCIFFRecordID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFSelfTimingTime = null

pub fn cg_image_property_ciff_self_timing_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFSelfTimingTime, LIBRARY, 'kCGImagePropertyCIFFSelfTimingTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFCameraSerialNumber = null

pub fn cg_image_property_ciff_camera_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFCameraSerialNumber, LIBRARY, 'kCGImagePropertyCIFFCameraSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFImageSerialNumber = null

pub fn cg_image_property_ciff_image_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFImageSerialNumber, LIBRARY, 'kCGImagePropertyCIFFImageSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFContinuousDrive = null

pub fn cg_image_property_ciff_continuous_drive():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFContinuousDrive, LIBRARY, 'kCGImagePropertyCIFFContinuousDrive') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFFocusMode = null

pub fn cg_image_property_ciff_focus_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFFocusMode, LIBRARY, 'kCGImagePropertyCIFFFocusMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFMeteringMode = null

pub fn cg_image_property_ciff_metering_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFMeteringMode, LIBRARY, 'kCGImagePropertyCIFFMeteringMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFShootingMode = null

pub fn cg_image_property_ciff_shooting_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFShootingMode, LIBRARY, 'kCGImagePropertyCIFFShootingMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFLensModel = null

pub fn cg_image_property_ciff_lens_model():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFLensModel, LIBRARY, 'kCGImagePropertyCIFFLensModel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFLensMaxMM = null

pub fn cg_image_property_ciff_lens_max_mm():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFLensMaxMM, LIBRARY, 'kCGImagePropertyCIFFLensMaxMM') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFLensMinMM = null

pub fn cg_image_property_ciff_lens_min_mm():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFLensMinMM, LIBRARY, 'kCGImagePropertyCIFFLensMinMM') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFWhiteBalanceIndex = null

pub fn cg_image_property_ciff_white_balance_index():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFWhiteBalanceIndex, LIBRARY, 'kCGImagePropertyCIFFWhiteBalanceIndex') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFFlashExposureComp = null

pub fn cg_image_property_ciff_flash_exposure_comp():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFFlashExposureComp, LIBRARY, 'kCGImagePropertyCIFFFlashExposureComp') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyCIFFMeasuredEV = null

pub fn cg_image_property_ciff_measured_ev():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyCIFFMeasuredEV, LIBRARY, 'kCGImagePropertyCIFFMeasuredEV') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonISOSetting = null

pub fn cg_image_property_maker_nikon_iso_setting():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonISOSetting, LIBRARY, 'kCGImagePropertyMakerNikonISOSetting') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonColorMode = null

pub fn cg_image_property_maker_nikon_color_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonColorMode, LIBRARY, 'kCGImagePropertyMakerNikonColorMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonQuality = null

pub fn cg_image_property_maker_nikon_quality():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonQuality, LIBRARY, 'kCGImagePropertyMakerNikonQuality') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonWhiteBalanceMode = null

pub fn cg_image_property_maker_nikon_white_balance_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonWhiteBalanceMode, LIBRARY, 'kCGImagePropertyMakerNikonWhiteBalanceMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonSharpenMode = null

pub fn cg_image_property_maker_nikon_sharpen_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonSharpenMode, LIBRARY, 'kCGImagePropertyMakerNikonSharpenMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonFocusMode = null

pub fn cg_image_property_maker_nikon_focus_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonFocusMode, LIBRARY, 'kCGImagePropertyMakerNikonFocusMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonFlashSetting = null

pub fn cg_image_property_maker_nikon_flash_setting():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonFlashSetting, LIBRARY, 'kCGImagePropertyMakerNikonFlashSetting') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonISOSelection = null

pub fn cg_image_property_maker_nikon_iso_selection():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonISOSelection, LIBRARY, 'kCGImagePropertyMakerNikonISOSelection') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonFlashExposureComp = null

pub fn cg_image_property_maker_nikon_flash_exposure_comp():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonFlashExposureComp, LIBRARY, 'kCGImagePropertyMakerNikonFlashExposureComp') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonImageAdjustment = null

pub fn cg_image_property_maker_nikon_image_adjustment():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonImageAdjustment, LIBRARY, 'kCGImagePropertyMakerNikonImageAdjustment') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonLensAdapter = null

pub fn cg_image_property_maker_nikon_lens_adapter():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonLensAdapter, LIBRARY, 'kCGImagePropertyMakerNikonLensAdapter') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonLensType = null

pub fn cg_image_property_maker_nikon_lens_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonLensType, LIBRARY, 'kCGImagePropertyMakerNikonLensType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonLensInfo = null

pub fn cg_image_property_maker_nikon_lens_info():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonLensInfo, LIBRARY, 'kCGImagePropertyMakerNikonLensInfo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonFocusDistance = null

pub fn cg_image_property_maker_nikon_focus_distance():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonFocusDistance, LIBRARY, 'kCGImagePropertyMakerNikonFocusDistance') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonDigitalZoom = null

pub fn cg_image_property_maker_nikon_digital_zoom():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonDigitalZoom, LIBRARY, 'kCGImagePropertyMakerNikonDigitalZoom') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonShootingMode = null

pub fn cg_image_property_maker_nikon_shooting_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonShootingMode, LIBRARY, 'kCGImagePropertyMakerNikonShootingMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonCameraSerialNumber = null

pub fn cg_image_property_maker_nikon_camera_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonCameraSerialNumber, LIBRARY, 'kCGImagePropertyMakerNikonCameraSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerNikonShutterCount = null

pub fn cg_image_property_maker_nikon_shutter_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerNikonShutterCount, LIBRARY, 'kCGImagePropertyMakerNikonShutterCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonOwnerName = null

pub fn cg_image_property_maker_canon_owner_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonOwnerName, LIBRARY, 'kCGImagePropertyMakerCanonOwnerName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonCameraSerialNumber = null

pub fn cg_image_property_maker_canon_camera_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonCameraSerialNumber, LIBRARY, 'kCGImagePropertyMakerCanonCameraSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonImageSerialNumber = null

pub fn cg_image_property_maker_canon_image_serial_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonImageSerialNumber, LIBRARY, 'kCGImagePropertyMakerCanonImageSerialNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonFlashExposureComp = null

pub fn cg_image_property_maker_canon_flash_exposure_comp():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonFlashExposureComp, LIBRARY, 'kCGImagePropertyMakerCanonFlashExposureComp') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonContinuousDrive = null

pub fn cg_image_property_maker_canon_continuous_drive():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonContinuousDrive, LIBRARY, 'kCGImagePropertyMakerCanonContinuousDrive') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonLensModel = null

pub fn cg_image_property_maker_canon_lens_model():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonLensModel, LIBRARY, 'kCGImagePropertyMakerCanonLensModel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonFirmware = null

pub fn cg_image_property_maker_canon_firmware():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonFirmware, LIBRARY, 'kCGImagePropertyMakerCanonFirmware') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyMakerCanonAspectRatioInfo = null

pub fn cg_image_property_maker_canon_aspect_ratio_info():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyMakerCanonAspectRatioInfo, LIBRARY, 'kCGImagePropertyMakerCanonAspectRatioInfo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyOpenEXRCompression = null

pub fn cg_image_property_open_exr_compression():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kCGImagePropertyOpenEXRCompression, LIBRARY, 'kCGImagePropertyOpenEXRCompression') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyOpenEXRAspectRatio = null

pub fn cg_image_property_open_exr_aspect_ratio():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyOpenEXRAspectRatio, LIBRARY, 'kCGImagePropertyOpenEXRAspectRatio') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyTGACompression = null

pub fn cg_image_property_tga_compression():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyTGACompression, LIBRARY, 'kCGImagePropertyTGACompression') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGCompressionFilter = null

pub fn cg_image_property_png_compression_filter():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGCompressionFilter, LIBRARY, 'kCGImagePropertyPNGCompressionFilter') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPNGTransparency = null

pub fn cg_image_property_png_transparency():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPNGTransparency, LIBRARY, 'kCGImagePropertyPNGTransparency') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeDepth = null

pub fn cg_image_auxiliary_data_type_depth():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeDepth, LIBRARY, 'kCGImageAuxiliaryDataTypeDepth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeDisparity = null

pub fn cg_image_auxiliary_data_type_disparity():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeDisparity, LIBRARY, 'kCGImageAuxiliaryDataTypeDisparity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypePortraitEffectsMatte = null

pub fn cg_image_auxiliary_data_type_portrait_effects_matte():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypePortraitEffectsMatte, LIBRARY, 'kCGImageAuxiliaryDataTypePortraitEffectsMatte') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeSemanticSegmentationSkinMatte = null

pub fn cg_image_auxiliary_data_type_semantic_segmentation_skin_matte():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeSemanticSegmentationSkinMatte, LIBRARY, 'kCGImageAuxiliaryDataTypeSemanticSegmentationSkinMatte') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeSemanticSegmentationHairMatte = null

pub fn cg_image_auxiliary_data_type_semantic_segmentation_hair_matte():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeSemanticSegmentationHairMatte, LIBRARY, 'kCGImageAuxiliaryDataTypeSemanticSegmentationHairMatte') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeSemanticSegmentationTeethMatte = null

pub fn cg_image_auxiliary_data_type_semantic_segmentation_teeth_matte():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeSemanticSegmentationTeethMatte, LIBRARY, 'kCGImageAuxiliaryDataTypeSemanticSegmentationTeethMatte') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeSemanticSegmentationGlassesMatte = null

pub fn cg_image_auxiliary_data_type_semantic_segmentation_glasses_matte():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeSemanticSegmentationGlassesMatte, LIBRARY, 'kCGImageAuxiliaryDataTypeSemanticSegmentationGlassesMatte') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeSemanticSegmentationSkyMatte = null

pub fn cg_image_auxiliary_data_type_semantic_segmentation_sky_matte():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeSemanticSegmentationSkyMatte, LIBRARY, 'kCGImageAuxiliaryDataTypeSemanticSegmentationSkyMatte') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeHDRGainMap = null

pub fn cg_image_auxiliary_data_type_hdr_gain_map():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeHDRGainMap, LIBRARY, 'kCGImageAuxiliaryDataTypeHDRGainMap') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataTypeISOGainMap = null

pub fn cg_image_auxiliary_data_type_iso_gain_map():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataTypeISOGainMap, LIBRARY, 'kCGImageAuxiliaryDataTypeISOGainMap') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataInfoData = null

pub fn cg_image_auxiliary_data_info_data():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataInfoData, LIBRARY, 'kCGImageAuxiliaryDataInfoData') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataInfoDataDescription = null

pub fn cg_image_auxiliary_data_info_data_description():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataInfoDataDescription, LIBRARY, 'kCGImageAuxiliaryDataInfoDataDescription') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataInfoMetadata = null

pub fn cg_image_auxiliary_data_info_metadata():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataInfoMetadata, LIBRARY, 'kCGImageAuxiliaryDataInfoMetadata') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAuxiliaryDataInfoColorSpace = null

pub fn cg_image_auxiliary_data_info_color_space():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImageAuxiliaryDataInfoColorSpace, LIBRARY, 'kCGImageAuxiliaryDataInfoColorSpace') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyImageCount = null

pub fn cg_image_property_image_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyImageCount, LIBRARY, 'kCGImagePropertyImageCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyWidth = null

pub fn cg_image_property_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyWidth, LIBRARY, 'kCGImagePropertyWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyHeight = null

pub fn cg_image_property_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyHeight, LIBRARY, 'kCGImagePropertyHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyBytesPerRow = null

pub fn cg_image_property_bytes_per_row():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyBytesPerRow, LIBRARY, 'kCGImagePropertyBytesPerRow') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyNamedColorSpace = null

pub fn cg_image_property_named_color_space():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyNamedColorSpace, LIBRARY, 'kCGImagePropertyNamedColorSpace') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyPixelFormat = null

pub fn cg_image_property_pixel_format():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyPixelFormat, LIBRARY, 'kCGImagePropertyPixelFormat') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyImages = null

pub fn cg_image_property_images():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyImages, LIBRARY, 'kCGImagePropertyImages') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyThumbnailImages = null

pub fn cg_image_property_thumbnail_images():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyThumbnailImages, LIBRARY, 'kCGImagePropertyThumbnailImages') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAuxiliaryData = null

pub fn cg_image_property_auxiliary_data():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyAuxiliaryData, LIBRARY, 'kCGImagePropertyAuxiliaryData') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyAuxiliaryDataType = null

pub fn cg_image_property_auxiliary_data_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImagePropertyAuxiliaryDataType, LIBRARY, 'kCGImagePropertyAuxiliaryDataType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyImageIndex = null

pub fn cg_image_property_image_index():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyImageIndex, LIBRARY, 'kCGImagePropertyImageIndex') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroups = null

pub fn cg_image_property_groups():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroups, LIBRARY, 'kCGImagePropertyGroups') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupIndex = null

pub fn cg_image_property_group_index():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupIndex, LIBRARY, 'kCGImagePropertyGroupIndex') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupType = null

pub fn cg_image_property_group_type():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupType, LIBRARY, 'kCGImagePropertyGroupType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupTypeStereoPair = null

pub fn cg_image_property_group_type_stereo_pair():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupTypeStereoPair, LIBRARY, 'kCGImagePropertyGroupTypeStereoPair') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupTypeAlternate = null

pub fn cg_image_property_group_type_alternate():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupTypeAlternate, LIBRARY, 'kCGImagePropertyGroupTypeAlternate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImagesAlternate = null

pub fn cg_image_property_group_images_alternate():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImagesAlternate, LIBRARY, 'kCGImagePropertyGroupImagesAlternate') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageIndexLeft = null

pub fn cg_image_property_group_image_index_left():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageIndexLeft, LIBRARY, 'kCGImagePropertyGroupImageIndexLeft') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageIndexRight = null

pub fn cg_image_property_group_image_index_right():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageIndexRight, LIBRARY, 'kCGImagePropertyGroupImageIndexRight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageIndexMonoscopic = null

pub fn cg_image_property_group_image_index_monoscopic():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageIndexMonoscopic, LIBRARY, 'kCGImagePropertyGroupImageIndexMonoscopic') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageIsLeftImage = null

pub fn cg_image_property_group_image_is_left_image():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageIsLeftImage, LIBRARY, 'kCGImagePropertyGroupImageIsLeftImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageIsRightImage = null

pub fn cg_image_property_group_image_is_right_image():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageIsRightImage, LIBRARY, 'kCGImagePropertyGroupImageIsRightImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageIsMonoscopicImage = null

pub fn cg_image_property_group_image_is_monoscopic_image():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageIsMonoscopicImage, LIBRARY, 'kCGImagePropertyGroupImageIsMonoscopicImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageIsAlternateImage = null

pub fn cg_image_property_group_image_is_alternate_image():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageIsAlternateImage, LIBRARY, 'kCGImagePropertyGroupImageIsAlternateImage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageBaseline = null

pub fn cg_image_property_group_image_baseline():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageBaseline, LIBRARY, 'kCGImagePropertyGroupImageBaseline') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageDisparityAdjustment = null

pub fn cg_image_property_group_image_disparity_adjustment():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageDisparityAdjustment, LIBRARY, 'kCGImagePropertyGroupImageDisparityAdjustment') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupImageStereoAggressors = null

pub fn cg_image_property_group_image_stereo_aggressors():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupImageStereoAggressors, LIBRARY, 'kCGImagePropertyGroupImageStereoAggressors') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOStereoAggressors_Type = null

pub fn iio_stereo_aggressors_type():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kIIOStereoAggressors_Type, LIBRARY, 'kIIOStereoAggressors_Type') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOStereoAggressors_SubTypeURI = null

pub fn iio_stereo_aggressors_sub_type_uri():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kIIOStereoAggressors_SubTypeURI, LIBRARY, 'kIIOStereoAggressors_SubTypeURI') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOStereoAggressors_Severity = null

pub fn iio_stereo_aggressors_severity():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kIIOStereoAggressors_Severity, LIBRARY, 'kIIOStereoAggressors_Severity') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImagePropertyGroupMonoscopicImageLocation = null

pub fn cg_image_property_group_monoscopic_image_location():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGImagePropertyGroupMonoscopicImageLocation, LIBRARY, 'kCGImagePropertyGroupMonoscopicImageLocation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOMonoscopicImageLocation_Unspecified = null

pub fn iio_monoscopic_image_location_unspecified():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kIIOMonoscopicImageLocation_Unspecified, LIBRARY, 'kIIOMonoscopicImageLocation_Unspecified') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOMonoscopicImageLocation_Left = null

pub fn iio_monoscopic_image_location_left():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kIIOMonoscopicImageLocation_Left, LIBRARY, 'kIIOMonoscopicImageLocation_Left') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOMonoscopicImageLocation_Right = null

pub fn iio_monoscopic_image_location_right():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kIIOMonoscopicImageLocation_Right, LIBRARY, 'kIIOMonoscopicImageLocation_Right') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOMonoscopicImageLocation_Center = null

pub fn iio_monoscopic_image_location_center():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kIIOMonoscopicImageLocation_Center, LIBRARY, 'kIIOMonoscopicImageLocation_Center') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOMetadata_CameraExtrinsicsKey = null

pub fn iio_metadata_camera_extrinsics_key():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOMetadata_CameraExtrinsicsKey, LIBRARY, 'kIIOMetadata_CameraExtrinsicsKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOCameraExtrinsics_CoordinateSystemID = null

pub fn iio_camera_extrinsics_coordinate_system_id():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOCameraExtrinsics_CoordinateSystemID, LIBRARY, 'kIIOCameraExtrinsics_CoordinateSystemID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOCameraExtrinsics_Position = null

pub fn iio_camera_extrinsics_position():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOCameraExtrinsics_Position, LIBRARY, 'kIIOCameraExtrinsics_Position') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOCameraExtrinsics_Rotation = null

pub fn iio_camera_extrinsics_rotation():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOCameraExtrinsics_Rotation, LIBRARY, 'kIIOCameraExtrinsics_Rotation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOMetadata_CameraModelKey = null

pub fn iio_metadata_camera_model_key():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOMetadata_CameraModelKey, LIBRARY, 'kIIOMetadata_CameraModelKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOCameraModel_ModelType = null

pub fn iio_camera_model_model_type():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOCameraModel_ModelType, LIBRARY, 'kIIOCameraModel_ModelType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOCameraModelType_SimplifiedPinhole = null

pub fn iio_camera_model_type_simplified_pinhole():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOCameraModelType_SimplifiedPinhole, LIBRARY, 'kIIOCameraModelType_SimplifiedPinhole') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOCameraModelType_GenericPinhole = null

pub fn iio_camera_model_type_generic_pinhole():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOCameraModelType_GenericPinhole, LIBRARY, 'kIIOCameraModelType_GenericPinhole') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIIOCameraModel_Intrinsics = null

pub fn iio_camera_model_intrinsics():core_foundation.cf_string_t { // macOS 13
    return *(objc.cached_symbol(&g_kIIOCameraModel_Intrinsics, LIBRARY, 'kIIOCameraModel_Intrinsics') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageProviderPreferredTileWidth = null

pub fn cg_image_provider_preferred_tile_width():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageProviderPreferredTileWidth, LIBRARY, 'kCGImageProviderPreferredTileWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageProviderPreferredTileHeight = null

pub fn cg_image_provider_preferred_tile_height():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGImageProviderPreferredTileHeight, LIBRARY, 'kCGImageProviderPreferredTileHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAnimationStartIndex = null

pub fn cg_image_animation_start_index():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAnimationStartIndex, LIBRARY, 'kCGImageAnimationStartIndex') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAnimationDelayTime = null

pub fn cg_image_animation_delay_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAnimationDelayTime, LIBRARY, 'kCGImageAnimationDelayTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGImageAnimationLoopCount = null

pub fn cg_image_animation_loop_count():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGImageAnimationLoopCount, LIBRARY, 'kCGImageAnimationLoopCount') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGAnimateImageAtURLWithBlock = null

pub fn cg_animate_image_at_url_with_block(core_foundation.cf_url_t url, core_foundation.cf_dictionary_t options, fn(u64, core_graphics.cg_image_t, ptr<bool>):void block):i32 {
    objc.cached_symbol(&g_CGAnimateImageAtURLWithBlock, LIBRARY, 'CGAnimateImageAtURLWithBlock')
    var call = (&g_CGAnimateImageAtURLWithBlock as anyptr) as fn(core_foundation.cf_url_t, core_foundation.cf_dictionary_t, anyptr):i32
    var block_block = objc.block3(block, block)
    return call(url, options, &block_block as anyptr)
}

anyptr g_CGAnimateImageDataWithBlock = null

pub fn cg_animate_image_data_with_block(core_foundation.cf_data_t data, core_foundation.cf_dictionary_t options, fn(u64, core_graphics.cg_image_t, ptr<bool>):void block):i32 {
    objc.cached_symbol(&g_CGAnimateImageDataWithBlock, LIBRARY, 'CGAnimateImageDataWithBlock')
    var call = (&g_CGAnimateImageDataWithBlock as anyptr) as fn(core_foundation.cf_data_t, core_foundation.cf_dictionary_t, anyptr):i32
    var block_block = objc.block3(block, block)
    return call(data, options, &block_block as anyptr)
}
