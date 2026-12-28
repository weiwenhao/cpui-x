mod uniform_type_identifiers
import objc
import objc.foundation
import objc.foundation.{ns_item_provider_t, ns_string_t, ns_url_t}

// Written by tools/gen.py from the headers of UniformTypeIdentifiers. Do not edit.

const LIBRARY = '/System/Library/Frameworks/UniformTypeIdentifiers.framework/UniformTypeIdentifiers'

// --- types

pub type ut_type_t = anyptr

// --- selectors, once each was used

objc.sel_t s_alloc = null
objc.sel_t s_identifier = null
objc.sel_t s_preferredFilenameExtension = null
objc.sel_t s_preferredMIMEType = null
objc.sel_t s_localizedDescription = null
objc.sel_t s_version = null
objc.sel_t s_referenceURL = null
objc.sel_t s_isDynamic = null
objc.sel_t s_isDeclared = null
objc.sel_t s_isPublicType = null
objc.sel_t s_typeWithIdentifier_ = null
objc.sel_t s_typeWithIdentifier_allowUndeclared_ = null
objc.sel_t s_typeWithFilenameExtension_ = null
objc.sel_t s_typeWithFilenameExtension_conformingToType_ = null
objc.sel_t s_typeWithMIMEType_ = null
objc.sel_t s_typeWithMIMEType_conformingToType_ = null
objc.sel_t s_supertypes = null
objc.sel_t s_conformsToType_ = null
objc.sel_t s_isSupertypeOfType_ = null
objc.sel_t s_isSubtypeOfType_ = null
objc.sel_t s_tags = null
objc.sel_t s_typeWithTag_tagClass_conformingToType_ = null
objc.sel_t s_typesWithTag_tagClass_conformingToType_ = null
objc.sel_t s_exportedTypeWithIdentifier_ = null
objc.sel_t s_exportedTypeWithIdentifier_conformingToType_ = null
objc.sel_t s_importedTypeWithIdentifier_ = null
objc.sel_t s_importedTypeWithIdentifier_conformingToType_ = null
objc.sel_t s_stringByAppendingPathComponent_conformingToType_ = null
objc.sel_t s_stringByAppendingPathExtensionForType_ = null
objc.sel_t s_URLByAppendingPathComponent_conformingToType_ = null
objc.sel_t s_URLByAppendingPathExtensionForType_ = null
objc.sel_t s_registeredContentTypes = null
objc.sel_t s_registeredContentTypesForOpenInPlace = null
objc.sel_t s_initWithContentsOfURL_contentType_openInPlace_coordinated_visibility_ = null
objc.sel_t s_registerDataRepresentationForContentType_visibility_loadHandler_ = null
objc.sel_t s_registerFileRepresentationForContentType_visibility_openInPlace_loadHandler_ = null
objc.sel_t s_registeredContentTypesConformingToContentType_ = null
objc.sel_t s_loadDataRepresentationForContentType_completionHandler_ = null
objc.sel_t s_loadFileRepresentationForContentType_openInPlace_completionHandler_ = null

// --- classes, protocols and functions

// UTType
anyptr c_ut_type_t = null

pub fn ut_type_t.class():anyptr { return objc.cached_class(&c_ut_type_t, LIBRARY, 'UTType') }

pub fn ut_type_t.alloc():ut_type_t {
    return objc.msg0<ut_type_t>(ut_type_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn ut_type_t.identifier(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_identifier, 'identifier'))
}

pub fn ut_type_t.preferred_filename_extension(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_preferredFilenameExtension, 'preferredFilenameExtension'))
}

pub fn ut_type_t.preferred_mime_type(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_preferredMIMEType, 'preferredMIMEType'))
}

pub fn ut_type_t.localized_description(self):foundation.ns_string_t {
    return objc.msg0<foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_localizedDescription, 'localizedDescription'))
}

pub fn ut_type_t.version(self):foundation.ns_number_t {
    return objc.msg0<foundation.ns_number_t>(self as anyptr, objc.cached_sel(&s_version, 'version'))
}

pub fn ut_type_t.reference_url(self):foundation.ns_url_t {
    return objc.msg0<foundation.ns_url_t>(self as anyptr, objc.cached_sel(&s_referenceURL, 'referenceURL'))
}

pub fn ut_type_t.is_dynamic(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isDynamic, 'isDynamic'))
}

pub fn ut_type_t.is_declared(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isDeclared, 'isDeclared'))
}

pub fn ut_type_t.is_public_type(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isPublicType, 'isPublicType'))
}

pub fn ut_type_t.type_with_identifier(foundation.ns_string_t identifier):ut_type_t {
    return objc.msg1<ut_type_t, foundation.ns_string_t>(ut_type_t.class(), objc.cached_sel(&s_typeWithIdentifier_, 'typeWithIdentifier:'), identifier)
}

pub fn ut_type_t.type_with_identifier_allow_undeclared(foundation.ns_string_t identifier, bool allow_undeclared):ut_type_t { // macOS 27
    return objc.msg2<ut_type_t, foundation.ns_string_t, bool>(ut_type_t.class(), objc.cached_sel(&s_typeWithIdentifier_allowUndeclared_, 'typeWithIdentifier:allowUndeclared:'), identifier, allow_undeclared)
}

pub fn ut_type_t.type_with_filename_extension(foundation.ns_string_t filename_extension):ut_type_t {
    return objc.msg1<ut_type_t, foundation.ns_string_t>(ut_type_t.class(), objc.cached_sel(&s_typeWithFilenameExtension_, 'typeWithFilenameExtension:'), filename_extension)
}

pub fn ut_type_t.type_with_filename_extension_conforming_to_type(foundation.ns_string_t filename_extension, ut_type_t supertype):ut_type_t {
    return objc.msg2<ut_type_t, foundation.ns_string_t, ut_type_t>(ut_type_t.class(), objc.cached_sel(&s_typeWithFilenameExtension_conformingToType_, 'typeWithFilenameExtension:conformingToType:'), filename_extension, supertype)
}

pub fn ut_type_t.type_with_mime_type(foundation.ns_string_t mime_type):ut_type_t {
    return objc.msg1<ut_type_t, foundation.ns_string_t>(ut_type_t.class(), objc.cached_sel(&s_typeWithMIMEType_, 'typeWithMIMEType:'), mime_type)
}

pub fn ut_type_t.type_with_mime_type_conforming_to_type(foundation.ns_string_t mime_type, ut_type_t supertype):ut_type_t {
    return objc.msg2<ut_type_t, foundation.ns_string_t, ut_type_t>(ut_type_t.class(), objc.cached_sel(&s_typeWithMIMEType_conformingToType_, 'typeWithMIMEType:conformingToType:'), mime_type, supertype)
}

pub fn ut_type_t.supertypes(self):foundation.ns_set_t {
    return objc.msg0<foundation.ns_set_t>(self as anyptr, objc.cached_sel(&s_supertypes, 'supertypes'))
}

pub fn ut_type_t.conforms_to_type(self, ut_type_t type_):bool {
    return objc.msg1<bool, ut_type_t>(self as anyptr, objc.cached_sel(&s_conformsToType_, 'conformsToType:'), type_)
}

pub fn ut_type_t.is_supertype_of_type(self, ut_type_t type_):bool {
    return objc.msg1<bool, ut_type_t>(self as anyptr, objc.cached_sel(&s_isSupertypeOfType_, 'isSupertypeOfType:'), type_)
}

pub fn ut_type_t.is_subtype_of_type(self, ut_type_t type_):bool {
    return objc.msg1<bool, ut_type_t>(self as anyptr, objc.cached_sel(&s_isSubtypeOfType_, 'isSubtypeOfType:'), type_)
}

pub fn ut_type_t.tags(self):foundation.ns_dictionary_t {
    return objc.msg0<foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_tags, 'tags'))
}

pub fn ut_type_t.type_with_tag_tag_class_conforming_to_type(foundation.ns_string_t tag, foundation.ns_string_t tag_class, ut_type_t supertype):ut_type_t {
    return objc.msg3<ut_type_t, foundation.ns_string_t, foundation.ns_string_t, ut_type_t>(ut_type_t.class(), objc.cached_sel(&s_typeWithTag_tagClass_conformingToType_, 'typeWithTag:tagClass:conformingToType:'), tag, tag_class, supertype)
}

pub fn ut_type_t.types_with_tag_tag_class_conforming_to_type(foundation.ns_string_t tag, foundation.ns_string_t tag_class, ut_type_t supertype):foundation.ns_array_t {
    return objc.msg3<foundation.ns_array_t, foundation.ns_string_t, foundation.ns_string_t, ut_type_t>(ut_type_t.class(), objc.cached_sel(&s_typesWithTag_tagClass_conformingToType_, 'typesWithTag:tagClass:conformingToType:'), tag, tag_class, supertype)
}

pub fn ut_type_t.exported_type_with_identifier(foundation.ns_string_t identifier):ut_type_t {
    return objc.msg1<ut_type_t, foundation.ns_string_t>(ut_type_t.class(), objc.cached_sel(&s_exportedTypeWithIdentifier_, 'exportedTypeWithIdentifier:'), identifier)
}

pub fn ut_type_t.exported_type_with_identifier_conforming_to_type(foundation.ns_string_t identifier, ut_type_t parent_type):ut_type_t {
    return objc.msg2<ut_type_t, foundation.ns_string_t, ut_type_t>(ut_type_t.class(), objc.cached_sel(&s_exportedTypeWithIdentifier_conformingToType_, 'exportedTypeWithIdentifier:conformingToType:'), identifier, parent_type)
}

pub fn ut_type_t.imported_type_with_identifier(foundation.ns_string_t identifier):ut_type_t {
    return objc.msg1<ut_type_t, foundation.ns_string_t>(ut_type_t.class(), objc.cached_sel(&s_importedTypeWithIdentifier_, 'importedTypeWithIdentifier:'), identifier)
}

pub fn ut_type_t.imported_type_with_identifier_conforming_to_type(foundation.ns_string_t identifier, ut_type_t parent_type):ut_type_t {
    return objc.msg2<ut_type_t, foundation.ns_string_t, ut_type_t>(ut_type_t.class(), objc.cached_sel(&s_importedTypeWithIdentifier_conformingToType_, 'importedTypeWithIdentifier:conformingToType:'), identifier, parent_type)
}

pub fn ns_string_t.string_by_appending_path_component_conforming_to_type(self, foundation.ns_string_t partial_name, ut_type_t content_type):foundation.ns_string_t {
    return objc.msg2<foundation.ns_string_t, foundation.ns_string_t, ut_type_t>(self as anyptr, objc.cached_sel(&s_stringByAppendingPathComponent_conformingToType_, 'stringByAppendingPathComponent:conformingToType:'), partial_name, content_type)
}

pub fn ns_string_t.string_by_appending_path_extension_for_type(self, ut_type_t content_type):foundation.ns_string_t {
    return objc.msg1<foundation.ns_string_t, ut_type_t>(self as anyptr, objc.cached_sel(&s_stringByAppendingPathExtensionForType_, 'stringByAppendingPathExtensionForType:'), content_type)
}

pub fn ns_url_t.url_by_appending_path_component_conforming_to_type(self, foundation.ns_string_t partial_name, ut_type_t content_type):foundation.ns_url_t {
    return objc.msg2<foundation.ns_url_t, foundation.ns_string_t, ut_type_t>(self as anyptr, objc.cached_sel(&s_URLByAppendingPathComponent_conformingToType_, 'URLByAppendingPathComponent:conformingToType:'), partial_name, content_type)
}

pub fn ns_url_t.url_by_appending_path_extension_for_type(self, ut_type_t content_type):foundation.ns_url_t {
    return objc.msg1<foundation.ns_url_t, ut_type_t>(self as anyptr, objc.cached_sel(&s_URLByAppendingPathExtensionForType_, 'URLByAppendingPathExtensionForType:'), content_type)
}

pub fn ns_item_provider_t.registered_content_types(self):foundation.ns_array_t { // macOS 13
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_registeredContentTypes, 'registeredContentTypes'))
}

pub fn ns_item_provider_t.registered_content_types_for_open_in_place(self):foundation.ns_array_t { // macOS 13
    return objc.msg0<foundation.ns_array_t>(self as anyptr, objc.cached_sel(&s_registeredContentTypesForOpenInPlace, 'registeredContentTypesForOpenInPlace'))
}

pub fn ns_item_provider_t.init_with_contents_of_url_content_type_open_in_place_coordinated_visibility(self, foundation.ns_url_t file_url, ut_type_t content_type, bool open_in_place, bool coordinated, foundation.ns_item_provider_representation_visibility_t visibility):foundation.ns_item_provider_t { // macOS 13
    return objc.msg5<foundation.ns_item_provider_t, foundation.ns_url_t, ut_type_t, bool, bool, foundation.ns_item_provider_representation_visibility_t>(self as anyptr, objc.cached_sel(&s_initWithContentsOfURL_contentType_openInPlace_coordinated_visibility_, 'initWithContentsOfURL:contentType:openInPlace:coordinated:visibility:'), file_url, content_type, open_in_place, coordinated, visibility)
}

pub fn ns_item_provider_t.register_data_representation_for_content_type_visibility_load_handler(self, ut_type_t content_type, foundation.ns_item_provider_representation_visibility_t visibility, fn(anyptr):foundation.ns_progress_t load_handler) { // macOS 13
    var load_handler_block = objc.block1(load_handler, load_handler)
    objc.msg3<void, ut_type_t, foundation.ns_item_provider_representation_visibility_t, anyptr>(self as anyptr, objc.cached_sel(&s_registerDataRepresentationForContentType_visibility_loadHandler_, 'registerDataRepresentationForContentType:visibility:loadHandler:'), content_type, visibility, &load_handler_block as anyptr)
}

pub fn ns_item_provider_t.register_file_representation_for_content_type_visibility_open_in_place_load_handler(self, ut_type_t content_type, foundation.ns_item_provider_representation_visibility_t visibility, bool open_in_place, fn(anyptr):foundation.ns_progress_t load_handler) { // macOS 13
    var load_handler_block = objc.block1(load_handler, load_handler)
    objc.msg4<void, ut_type_t, foundation.ns_item_provider_representation_visibility_t, bool, anyptr>(self as anyptr, objc.cached_sel(&s_registerFileRepresentationForContentType_visibility_openInPlace_loadHandler_, 'registerFileRepresentationForContentType:visibility:openInPlace:loadHandler:'), content_type, visibility, open_in_place, &load_handler_block as anyptr)
}

pub fn ns_item_provider_t.registered_content_types_conforming_to_content_type(self, ut_type_t content_type):foundation.ns_array_t { // macOS 13
    return objc.msg1<foundation.ns_array_t, ut_type_t>(self as anyptr, objc.cached_sel(&s_registeredContentTypesConformingToContentType_, 'registeredContentTypesConformingToContentType:'), content_type)
}

pub fn ns_item_provider_t.load_data_representation_for_content_type_completion_handler(self, ut_type_t content_type, fn(foundation.ns_data_t, foundation.ns_error_t):void completion_handler):foundation.ns_progress_t { // macOS 13
    var completion_handler_block = objc.block2(completion_handler, completion_handler)
    return objc.msg2<foundation.ns_progress_t, ut_type_t, anyptr>(self as anyptr, objc.cached_sel(&s_loadDataRepresentationForContentType_completionHandler_, 'loadDataRepresentationForContentType:completionHandler:'), content_type, &completion_handler_block as anyptr)
}

pub fn ns_item_provider_t.load_file_representation_for_content_type_open_in_place_completion_handler(self, ut_type_t content_type, bool open_in_place, fn(foundation.ns_url_t, bool, foundation.ns_error_t):void completion_handler):foundation.ns_progress_t { // macOS 13
    var completion_handler_block = objc.block3(completion_handler, completion_handler)
    return objc.msg3<foundation.ns_progress_t, ut_type_t, bool, anyptr>(self as anyptr, objc.cached_sel(&s_loadFileRepresentationForContentType_openInPlace_completionHandler_, 'loadFileRepresentationForContentType:openInPlace:completionHandler:'), content_type, open_in_place, &completion_handler_block as anyptr)
}

anyptr g_UTTagClassFilenameExtension = null

pub fn ut_tag_class_filename_extension():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UTTagClassFilenameExtension, LIBRARY, 'UTTagClassFilenameExtension') as ptr<foundation.ns_string_t>)
}

anyptr g_UTTagClassMIMEType = null

pub fn ut_tag_class_mime_type():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_UTTagClassMIMEType, LIBRARY, 'UTTagClassMIMEType') as ptr<foundation.ns_string_t>)
}

anyptr g_UTTypeItem = null

pub fn ut_type_item():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeItem, LIBRARY, 'UTTypeItem') as ptr<ut_type_t>)
}

anyptr g_UTTypeContent = null

pub fn ut_type_content():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeContent, LIBRARY, 'UTTypeContent') as ptr<ut_type_t>)
}

anyptr g_UTTypeCompositeContent = null

pub fn ut_type_composite_content():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeCompositeContent, LIBRARY, 'UTTypeCompositeContent') as ptr<ut_type_t>)
}

anyptr g_UTTypeDiskImage = null

pub fn ut_type_disk_image():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeDiskImage, LIBRARY, 'UTTypeDiskImage') as ptr<ut_type_t>)
}

anyptr g_UTTypeData = null

pub fn ut_type_data():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeData, LIBRARY, 'UTTypeData') as ptr<ut_type_t>)
}

anyptr g_UTTypeDirectory = null

pub fn ut_type_directory():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeDirectory, LIBRARY, 'UTTypeDirectory') as ptr<ut_type_t>)
}

anyptr g_UTTypeResolvable = null

pub fn ut_type_resolvable():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeResolvable, LIBRARY, 'UTTypeResolvable') as ptr<ut_type_t>)
}

anyptr g_UTTypeSymbolicLink = null

pub fn ut_type_symbolic_link():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeSymbolicLink, LIBRARY, 'UTTypeSymbolicLink') as ptr<ut_type_t>)
}

anyptr g_UTTypeExecutable = null

pub fn ut_type_executable():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeExecutable, LIBRARY, 'UTTypeExecutable') as ptr<ut_type_t>)
}

anyptr g_UTTypeMountPoint = null

pub fn ut_type_mount_point():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMountPoint, LIBRARY, 'UTTypeMountPoint') as ptr<ut_type_t>)
}

anyptr g_UTTypeAliasFile = null

pub fn ut_type_alias_file():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAliasFile, LIBRARY, 'UTTypeAliasFile') as ptr<ut_type_t>)
}

anyptr g_UTTypeURLBookmarkData = null

pub fn ut_type_url_bookmark_data():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeURLBookmarkData, LIBRARY, 'UTTypeURLBookmarkData') as ptr<ut_type_t>)
}

anyptr g_UTTypeURL = null

pub fn ut_type_url():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeURL, LIBRARY, 'UTTypeURL') as ptr<ut_type_t>)
}

anyptr g_UTTypeFileURL = null

pub fn ut_type_file_url():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeFileURL, LIBRARY, 'UTTypeFileURL') as ptr<ut_type_t>)
}

anyptr g_UTTypeText = null

pub fn ut_type_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeText, LIBRARY, 'UTTypeText') as ptr<ut_type_t>)
}

anyptr g_UTTypePlainText = null

pub fn ut_type_plain_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePlainText, LIBRARY, 'UTTypePlainText') as ptr<ut_type_t>)
}

anyptr g_UTTypeUTF8PlainText = null

pub fn ut_type_utf8_plain_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeUTF8PlainText, LIBRARY, 'UTTypeUTF8PlainText') as ptr<ut_type_t>)
}

anyptr g_UTTypeUTF16ExternalPlainText = null

pub fn ut_type_utf16_external_plain_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeUTF16ExternalPlainText, LIBRARY, 'UTTypeUTF16ExternalPlainText') as ptr<ut_type_t>)
}

anyptr g_UTTypeUTF16PlainText = null

pub fn ut_type_utf16_plain_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeUTF16PlainText, LIBRARY, 'UTTypeUTF16PlainText') as ptr<ut_type_t>)
}

anyptr g_UTTypeDelimitedText = null

pub fn ut_type_delimited_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeDelimitedText, LIBRARY, 'UTTypeDelimitedText') as ptr<ut_type_t>)
}

anyptr g_UTTypeCommaSeparatedText = null

pub fn ut_type_comma_separated_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeCommaSeparatedText, LIBRARY, 'UTTypeCommaSeparatedText') as ptr<ut_type_t>)
}

anyptr g_UTTypeTabSeparatedText = null

pub fn ut_type_tab_separated_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeTabSeparatedText, LIBRARY, 'UTTypeTabSeparatedText') as ptr<ut_type_t>)
}

anyptr g_UTTypeUTF8TabSeparatedText = null

pub fn ut_type_utf8_tab_separated_text():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeUTF8TabSeparatedText, LIBRARY, 'UTTypeUTF8TabSeparatedText') as ptr<ut_type_t>)
}

anyptr g_UTTypeRTF = null

pub fn ut_type_rtf():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeRTF, LIBRARY, 'UTTypeRTF') as ptr<ut_type_t>)
}

anyptr g_UTTypeHTML = null

pub fn ut_type_html():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeHTML, LIBRARY, 'UTTypeHTML') as ptr<ut_type_t>)
}

anyptr g_UTTypeXML = null

pub fn ut_type_xml():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeXML, LIBRARY, 'UTTypeXML') as ptr<ut_type_t>)
}

anyptr g_UTTypeYAML = null

pub fn ut_type_yaml():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeYAML, LIBRARY, 'UTTypeYAML') as ptr<ut_type_t>)
}

anyptr g_UTTypeCSS = null

pub fn ut_type_css():ut_type_t { // macOS 15
    return *(objc.cached_symbol(&g_UTTypeCSS, LIBRARY, 'UTTypeCSS') as ptr<ut_type_t>)
}

anyptr g_UTTypeSourceCode = null

pub fn ut_type_source_code():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeSourceCode, LIBRARY, 'UTTypeSourceCode') as ptr<ut_type_t>)
}

anyptr g_UTTypeAssemblyLanguageSource = null

pub fn ut_type_assembly_language_source():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAssemblyLanguageSource, LIBRARY, 'UTTypeAssemblyLanguageSource') as ptr<ut_type_t>)
}

anyptr g_UTTypeCSource = null

pub fn ut_type_c_source():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeCSource, LIBRARY, 'UTTypeCSource') as ptr<ut_type_t>)
}

anyptr g_UTTypeObjectiveCSource = null

pub fn ut_type_objective_c_source():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeObjectiveCSource, LIBRARY, 'UTTypeObjectiveCSource') as ptr<ut_type_t>)
}

anyptr g_UTTypeSwiftSource = null

pub fn ut_type_swift_source():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeSwiftSource, LIBRARY, 'UTTypeSwiftSource') as ptr<ut_type_t>)
}

anyptr g_UTTypeCPlusPlusSource = null

pub fn ut_type_c_plus_plus_source():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeCPlusPlusSource, LIBRARY, 'UTTypeCPlusPlusSource') as ptr<ut_type_t>)
}

anyptr g_UTTypeObjectiveCPlusPlusSource = null

pub fn ut_type_objective_c_plus_plus_source():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeObjectiveCPlusPlusSource, LIBRARY, 'UTTypeObjectiveCPlusPlusSource') as ptr<ut_type_t>)
}

anyptr g_UTTypeCHeader = null

pub fn ut_type_c_header():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeCHeader, LIBRARY, 'UTTypeCHeader') as ptr<ut_type_t>)
}

anyptr g_UTTypeCPlusPlusHeader = null

pub fn ut_type_c_plus_plus_header():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeCPlusPlusHeader, LIBRARY, 'UTTypeCPlusPlusHeader') as ptr<ut_type_t>)
}

anyptr g_UTTypeScript = null

pub fn ut_type_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeScript, LIBRARY, 'UTTypeScript') as ptr<ut_type_t>)
}

anyptr g_UTTypeAppleScript = null

pub fn ut_type_apple_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAppleScript, LIBRARY, 'UTTypeAppleScript') as ptr<ut_type_t>)
}

anyptr g_UTTypeOSAScript = null

pub fn ut_type_osa_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeOSAScript, LIBRARY, 'UTTypeOSAScript') as ptr<ut_type_t>)
}

anyptr g_UTTypeOSAScriptBundle = null

pub fn ut_type_osa_script_bundle():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeOSAScriptBundle, LIBRARY, 'UTTypeOSAScriptBundle') as ptr<ut_type_t>)
}

anyptr g_UTTypeJavaScript = null

pub fn ut_type_java_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeJavaScript, LIBRARY, 'UTTypeJavaScript') as ptr<ut_type_t>)
}

anyptr g_UTTypeShellScript = null

pub fn ut_type_shell_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeShellScript, LIBRARY, 'UTTypeShellScript') as ptr<ut_type_t>)
}

anyptr g_UTTypePerlScript = null

pub fn ut_type_perl_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePerlScript, LIBRARY, 'UTTypePerlScript') as ptr<ut_type_t>)
}

anyptr g_UTTypePythonScript = null

pub fn ut_type_python_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePythonScript, LIBRARY, 'UTTypePythonScript') as ptr<ut_type_t>)
}

anyptr g_UTTypeRubyScript = null

pub fn ut_type_ruby_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeRubyScript, LIBRARY, 'UTTypeRubyScript') as ptr<ut_type_t>)
}

anyptr g_UTTypePHPScript = null

pub fn ut_type_php_script():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePHPScript, LIBRARY, 'UTTypePHPScript') as ptr<ut_type_t>)
}

anyptr g_UTTypeMakefile = null

pub fn ut_type_makefile():ut_type_t { // macOS 12
    return *(objc.cached_symbol(&g_UTTypeMakefile, LIBRARY, 'UTTypeMakefile') as ptr<ut_type_t>)
}

anyptr g_UTTypeJSON = null

pub fn ut_type_json():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeJSON, LIBRARY, 'UTTypeJSON') as ptr<ut_type_t>)
}

anyptr g_UTTypeMarkdown = null

pub fn ut_type_markdown():ut_type_t { // macOS 27
    return *(objc.cached_symbol(&g_UTTypeMarkdown, LIBRARY, 'UTTypeMarkdown') as ptr<ut_type_t>)
}

anyptr g_UTTypePropertyList = null

pub fn ut_type_property_list():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePropertyList, LIBRARY, 'UTTypePropertyList') as ptr<ut_type_t>)
}

anyptr g_UTTypeXMLPropertyList = null

pub fn ut_type_xml_property_list():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeXMLPropertyList, LIBRARY, 'UTTypeXMLPropertyList') as ptr<ut_type_t>)
}

anyptr g_UTTypeBinaryPropertyList = null

pub fn ut_type_binary_property_list():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeBinaryPropertyList, LIBRARY, 'UTTypeBinaryPropertyList') as ptr<ut_type_t>)
}

anyptr g_UTTypePDF = null

pub fn ut_type_pdf():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePDF, LIBRARY, 'UTTypePDF') as ptr<ut_type_t>)
}

anyptr g_UTTypeRTFD = null

pub fn ut_type_rtfd():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeRTFD, LIBRARY, 'UTTypeRTFD') as ptr<ut_type_t>)
}

anyptr g_UTTypeFlatRTFD = null

pub fn ut_type_flat_rtfd():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeFlatRTFD, LIBRARY, 'UTTypeFlatRTFD') as ptr<ut_type_t>)
}

anyptr g_UTTypeWebArchive = null

pub fn ut_type_web_archive():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeWebArchive, LIBRARY, 'UTTypeWebArchive') as ptr<ut_type_t>)
}

anyptr g_UTTypeImage = null

pub fn ut_type_image():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeImage, LIBRARY, 'UTTypeImage') as ptr<ut_type_t>)
}

anyptr g_UTTypeJPEG = null

pub fn ut_type_jpeg():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeJPEG, LIBRARY, 'UTTypeJPEG') as ptr<ut_type_t>)
}

anyptr g_UTTypeTIFF = null

pub fn ut_type_tiff():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeTIFF, LIBRARY, 'UTTypeTIFF') as ptr<ut_type_t>)
}

anyptr g_UTTypeGIF = null

pub fn ut_type_gif():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeGIF, LIBRARY, 'UTTypeGIF') as ptr<ut_type_t>)
}

anyptr g_UTTypePNG = null

pub fn ut_type_png():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePNG, LIBRARY, 'UTTypePNG') as ptr<ut_type_t>)
}

anyptr g_UTTypeICNS = null

pub fn ut_type_icns():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeICNS, LIBRARY, 'UTTypeICNS') as ptr<ut_type_t>)
}

anyptr g_UTTypeBMP = null

pub fn ut_type_bmp():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeBMP, LIBRARY, 'UTTypeBMP') as ptr<ut_type_t>)
}

anyptr g_UTTypeICO = null

pub fn ut_type_ico():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeICO, LIBRARY, 'UTTypeICO') as ptr<ut_type_t>)
}

anyptr g_UTTypeRAWImage = null

pub fn ut_type_raw_image():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeRAWImage, LIBRARY, 'UTTypeRAWImage') as ptr<ut_type_t>)
}

anyptr g_UTTypeSVG = null

pub fn ut_type_svg():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeSVG, LIBRARY, 'UTTypeSVG') as ptr<ut_type_t>)
}

anyptr g_UTTypeLivePhoto = null

pub fn ut_type_live_photo():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeLivePhoto, LIBRARY, 'UTTypeLivePhoto') as ptr<ut_type_t>)
}

anyptr g_UTTypeHEIF = null

pub fn ut_type_heif():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeHEIF, LIBRARY, 'UTTypeHEIF') as ptr<ut_type_t>)
}

anyptr g_UTTypeHEIC = null

pub fn ut_type_heic():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeHEIC, LIBRARY, 'UTTypeHEIC') as ptr<ut_type_t>)
}

anyptr g_UTTypeHEICS = null

pub fn ut_type_heics():ut_type_t { // macOS 15
    return *(objc.cached_symbol(&g_UTTypeHEICS, LIBRARY, 'UTTypeHEICS') as ptr<ut_type_t>)
}

anyptr g_UTTypeWebP = null

pub fn ut_type_web_p():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeWebP, LIBRARY, 'UTTypeWebP') as ptr<ut_type_t>)
}

anyptr g_UTTypeEXR = null

pub fn ut_type_exr():ut_type_t { // macOS 15
    return *(objc.cached_symbol(&g_UTTypeEXR, LIBRARY, 'UTTypeEXR') as ptr<ut_type_t>)
}

anyptr g_UTTypeDNG = null

pub fn ut_type_dng():ut_type_t { // macOS 15
    return *(objc.cached_symbol(&g_UTTypeDNG, LIBRARY, 'UTTypeDNG') as ptr<ut_type_t>)
}

anyptr g_UTTypeJPEGXL = null

pub fn ut_type_jpegxl():ut_type_t { // macOS 15.2
    return *(objc.cached_symbol(&g_UTTypeJPEGXL, LIBRARY, 'UTTypeJPEGXL') as ptr<ut_type_t>)
}

anyptr g_UTType3DContent = null

pub fn ut_type3d_content():ut_type_t {
    return *(objc.cached_symbol(&g_UTType3DContent, LIBRARY, 'UTType3DContent') as ptr<ut_type_t>)
}

anyptr g_UTTypeUSD = null

pub fn ut_type_usd():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeUSD, LIBRARY, 'UTTypeUSD') as ptr<ut_type_t>)
}

anyptr g_UTTypeUSDZ = null

pub fn ut_type_usdz():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeUSDZ, LIBRARY, 'UTTypeUSDZ') as ptr<ut_type_t>)
}

anyptr g_UTTypeRealityFile = null

pub fn ut_type_reality_file():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeRealityFile, LIBRARY, 'UTTypeRealityFile') as ptr<ut_type_t>)
}

anyptr g_UTTypeSceneKitScene = null

pub fn ut_type_scene_kit_scene():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeSceneKitScene, LIBRARY, 'UTTypeSceneKitScene') as ptr<ut_type_t>)
}

anyptr g_UTTypeARReferenceObject = null

pub fn ut_type_ar_reference_object():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeARReferenceObject, LIBRARY, 'UTTypeARReferenceObject') as ptr<ut_type_t>)
}

anyptr g_UTTypeAudiovisualContent = null

pub fn ut_type_audiovisual_content():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAudiovisualContent, LIBRARY, 'UTTypeAudiovisualContent') as ptr<ut_type_t>)
}

anyptr g_UTTypeMovie = null

pub fn ut_type_movie():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMovie, LIBRARY, 'UTTypeMovie') as ptr<ut_type_t>)
}

anyptr g_UTTypeVideo = null

pub fn ut_type_video():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeVideo, LIBRARY, 'UTTypeVideo') as ptr<ut_type_t>)
}

anyptr g_UTTypeAudio = null

pub fn ut_type_audio():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAudio, LIBRARY, 'UTTypeAudio') as ptr<ut_type_t>)
}

anyptr g_UTTypeQuickTimeMovie = null

pub fn ut_type_quick_time_movie():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeQuickTimeMovie, LIBRARY, 'UTTypeQuickTimeMovie') as ptr<ut_type_t>)
}

anyptr g_UTTypeMPEG = null

pub fn ut_type_mpeg():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMPEG, LIBRARY, 'UTTypeMPEG') as ptr<ut_type_t>)
}

anyptr g_UTTypeMPEG2Video = null

pub fn ut_type_mpeg2_video():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMPEG2Video, LIBRARY, 'UTTypeMPEG2Video') as ptr<ut_type_t>)
}

anyptr g_UTTypeMPEG2TransportStream = null

pub fn ut_type_mpeg2_transport_stream():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMPEG2TransportStream, LIBRARY, 'UTTypeMPEG2TransportStream') as ptr<ut_type_t>)
}

anyptr g_UTTypeMP3 = null

pub fn ut_type_mp3():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMP3, LIBRARY, 'UTTypeMP3') as ptr<ut_type_t>)
}

anyptr g_UTTypeMPEG4Movie = null

pub fn ut_type_mpeg4_movie():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMPEG4Movie, LIBRARY, 'UTTypeMPEG4Movie') as ptr<ut_type_t>)
}

anyptr g_UTTypeMPEG4Audio = null

pub fn ut_type_mpeg4_audio():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMPEG4Audio, LIBRARY, 'UTTypeMPEG4Audio') as ptr<ut_type_t>)
}

anyptr g_UTTypeAppleProtectedMPEG4Audio = null

pub fn ut_type_apple_protected_mpeg4_audio():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAppleProtectedMPEG4Audio, LIBRARY, 'UTTypeAppleProtectedMPEG4Audio') as ptr<ut_type_t>)
}

anyptr g_UTTypeAppleProtectedMPEG4Video = null

pub fn ut_type_apple_protected_mpeg4_video():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAppleProtectedMPEG4Video, LIBRARY, 'UTTypeAppleProtectedMPEG4Video') as ptr<ut_type_t>)
}

anyptr g_UTTypeAVI = null

pub fn ut_type_avi():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAVI, LIBRARY, 'UTTypeAVI') as ptr<ut_type_t>)
}

anyptr g_UTTypeAIFF = null

pub fn ut_type_aiff():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAIFF, LIBRARY, 'UTTypeAIFF') as ptr<ut_type_t>)
}

anyptr g_UTTypeWAV = null

pub fn ut_type_wav():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeWAV, LIBRARY, 'UTTypeWAV') as ptr<ut_type_t>)
}

anyptr g_UTTypeMIDI = null

pub fn ut_type_midi():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMIDI, LIBRARY, 'UTTypeMIDI') as ptr<ut_type_t>)
}

anyptr g_UTTypePlaylist = null

pub fn ut_type_playlist():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePlaylist, LIBRARY, 'UTTypePlaylist') as ptr<ut_type_t>)
}

anyptr g_UTTypeM3UPlaylist = null

pub fn ut_type_m3_u_playlist():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeM3UPlaylist, LIBRARY, 'UTTypeM3UPlaylist') as ptr<ut_type_t>)
}

anyptr g_UTTypeFolder = null

pub fn ut_type_folder():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeFolder, LIBRARY, 'UTTypeFolder') as ptr<ut_type_t>)
}

anyptr g_UTTypeVolume = null

pub fn ut_type_volume():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeVolume, LIBRARY, 'UTTypeVolume') as ptr<ut_type_t>)
}

anyptr g_UTTypePackage = null

pub fn ut_type_package():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePackage, LIBRARY, 'UTTypePackage') as ptr<ut_type_t>)
}

anyptr g_UTTypeBundle = null

pub fn ut_type_bundle():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeBundle, LIBRARY, 'UTTypeBundle') as ptr<ut_type_t>)
}

anyptr g_UTTypePluginBundle = null

pub fn ut_type_plugin_bundle():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePluginBundle, LIBRARY, 'UTTypePluginBundle') as ptr<ut_type_t>)
}

anyptr g_UTTypeSpotlightImporter = null

pub fn ut_type_spotlight_importer():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeSpotlightImporter, LIBRARY, 'UTTypeSpotlightImporter') as ptr<ut_type_t>)
}

anyptr g_UTTypeQuickLookGenerator = null

pub fn ut_type_quick_look_generator():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeQuickLookGenerator, LIBRARY, 'UTTypeQuickLookGenerator') as ptr<ut_type_t>)
}

anyptr g_UTTypeXPCService = null

pub fn ut_type_xpc_service():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeXPCService, LIBRARY, 'UTTypeXPCService') as ptr<ut_type_t>)
}

anyptr g_UTTypeFramework = null

pub fn ut_type_framework():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeFramework, LIBRARY, 'UTTypeFramework') as ptr<ut_type_t>)
}

anyptr g_UTTypeApplication = null

pub fn ut_type_application():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeApplication, LIBRARY, 'UTTypeApplication') as ptr<ut_type_t>)
}

anyptr g_UTTypeApplicationBundle = null

pub fn ut_type_application_bundle():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeApplicationBundle, LIBRARY, 'UTTypeApplicationBundle') as ptr<ut_type_t>)
}

anyptr g_UTTypeApplicationExtension = null

pub fn ut_type_application_extension():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeApplicationExtension, LIBRARY, 'UTTypeApplicationExtension') as ptr<ut_type_t>)
}

anyptr g_UTTypeUnixExecutable = null

pub fn ut_type_unix_executable():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeUnixExecutable, LIBRARY, 'UTTypeUnixExecutable') as ptr<ut_type_t>)
}

anyptr g_UTTypeEXE = null

pub fn ut_type_exe():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeEXE, LIBRARY, 'UTTypeEXE') as ptr<ut_type_t>)
}

anyptr g_UTTypeSystemPreferencesPane = null

pub fn ut_type_system_preferences_pane():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeSystemPreferencesPane, LIBRARY, 'UTTypeSystemPreferencesPane') as ptr<ut_type_t>)
}

anyptr g_UTTypeArchive = null

pub fn ut_type_archive():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeArchive, LIBRARY, 'UTTypeArchive') as ptr<ut_type_t>)
}

anyptr g_UTTypeGZIP = null

pub fn ut_type_gzip():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeGZIP, LIBRARY, 'UTTypeGZIP') as ptr<ut_type_t>)
}

anyptr g_UTTypeBZ2 = null

pub fn ut_type_bz2():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeBZ2, LIBRARY, 'UTTypeBZ2') as ptr<ut_type_t>)
}

anyptr g_UTTypeZIP = null

pub fn ut_type_zip():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeZIP, LIBRARY, 'UTTypeZIP') as ptr<ut_type_t>)
}

anyptr g_UTTypeAppleArchive = null

pub fn ut_type_apple_archive():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeAppleArchive, LIBRARY, 'UTTypeAppleArchive') as ptr<ut_type_t>)
}

anyptr g_UTTypeTarArchive = null

pub fn ut_type_tar_archive():ut_type_t { // macOS 15
    return *(objc.cached_symbol(&g_UTTypeTarArchive, LIBRARY, 'UTTypeTarArchive') as ptr<ut_type_t>)
}

anyptr g_UTTypeSpreadsheet = null

pub fn ut_type_spreadsheet():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeSpreadsheet, LIBRARY, 'UTTypeSpreadsheet') as ptr<ut_type_t>)
}

anyptr g_UTTypePresentation = null

pub fn ut_type_presentation():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePresentation, LIBRARY, 'UTTypePresentation') as ptr<ut_type_t>)
}

anyptr g_UTTypeDatabase = null

pub fn ut_type_database():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeDatabase, LIBRARY, 'UTTypeDatabase') as ptr<ut_type_t>)
}

anyptr g_UTTypeMessage = null

pub fn ut_type_message():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeMessage, LIBRARY, 'UTTypeMessage') as ptr<ut_type_t>)
}

anyptr g_UTTypeContact = null

pub fn ut_type_contact():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeContact, LIBRARY, 'UTTypeContact') as ptr<ut_type_t>)
}

anyptr g_UTTypeVCard = null

pub fn ut_type_v_card():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeVCard, LIBRARY, 'UTTypeVCard') as ptr<ut_type_t>)
}

anyptr g_UTTypeToDoItem = null

pub fn ut_type_to_do_item():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeToDoItem, LIBRARY, 'UTTypeToDoItem') as ptr<ut_type_t>)
}

anyptr g_UTTypeCalendarEvent = null

pub fn ut_type_calendar_event():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeCalendarEvent, LIBRARY, 'UTTypeCalendarEvent') as ptr<ut_type_t>)
}

anyptr g_UTTypeEmailMessage = null

pub fn ut_type_email_message():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeEmailMessage, LIBRARY, 'UTTypeEmailMessage') as ptr<ut_type_t>)
}

anyptr g_UTTypeInternetLocation = null

pub fn ut_type_internet_location():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeInternetLocation, LIBRARY, 'UTTypeInternetLocation') as ptr<ut_type_t>)
}

anyptr g_UTTypeInternetShortcut = null

pub fn ut_type_internet_shortcut():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeInternetShortcut, LIBRARY, 'UTTypeInternetShortcut') as ptr<ut_type_t>)
}

anyptr g_UTTypeFont = null

pub fn ut_type_font():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeFont, LIBRARY, 'UTTypeFont') as ptr<ut_type_t>)
}

anyptr g_UTTypeBookmark = null

pub fn ut_type_bookmark():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeBookmark, LIBRARY, 'UTTypeBookmark') as ptr<ut_type_t>)
}

anyptr g_UTTypePKCS12 = null

pub fn ut_type_pkcs12():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypePKCS12, LIBRARY, 'UTTypePKCS12') as ptr<ut_type_t>)
}

anyptr g_UTTypeX509Certificate = null

pub fn ut_type_x509_certificate():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeX509Certificate, LIBRARY, 'UTTypeX509Certificate') as ptr<ut_type_t>)
}

anyptr g_UTTypeEPUB = null

pub fn ut_type_epub():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeEPUB, LIBRARY, 'UTTypeEPUB') as ptr<ut_type_t>)
}

anyptr g_UTTypeLog = null

pub fn ut_type_log():ut_type_t {
    return *(objc.cached_symbol(&g_UTTypeLog, LIBRARY, 'UTTypeLog') as ptr<ut_type_t>)
}

anyptr g_UTTypeAHAP = null

pub fn ut_type_ahap():ut_type_t { // macOS 14
    return *(objc.cached_symbol(&g_UTTypeAHAP, LIBRARY, 'UTTypeAHAP') as ptr<ut_type_t>)
}

anyptr g_UTTypeGeoJSON = null

pub fn ut_type_geo_json():ut_type_t { // macOS 15
    return *(objc.cached_symbol(&g_UTTypeGeoJSON, LIBRARY, 'UTTypeGeoJSON') as ptr<ut_type_t>)
}

anyptr g_UTTypeLinkPresentationMetadata = null

pub fn ut_type_link_presentation_metadata():ut_type_t { // macOS 15
    return *(objc.cached_symbol(&g_UTTypeLinkPresentationMetadata, LIBRARY, 'UTTypeLinkPresentationMetadata') as ptr<ut_type_t>)
}
