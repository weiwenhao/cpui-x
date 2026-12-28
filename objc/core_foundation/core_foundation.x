mod core_foundation
import libc
import objc

// Written by tools/gen.py from the headers of CoreFoundation. Do not edit.

const LIBRARY = '/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation'

// --- types

pub type cf_run_loop_t = anyptr
pub type cg_affine_transform_t = struct {
    f64 a
    f64 b
    f64 c
    f64 d
    f64 tx
    f64 ty
}
pub type cg_rect_edge_t = u32
pub type cf_string_t = anyptr
pub type cf_mutable_string_t = anyptr
pub type cf_property_list_t = anyptr
pub type cf_comparison_result_t = i64
pub type cf_range_t = struct {
    int location
    int length
}
pub type cf_null_t = anyptr
pub type cf_allocator_t = anyptr
pub type cf_allocator_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr allocate
    anyptr reallocate
    anyptr deallocate
    anyptr preferred_size
}
pub type cf_array_call_backs_t = struct {
    int version
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr equal
}
pub type cf_array_t = anyptr
pub type cf_mutable_array_t = anyptr
pub type cf_bag_call_backs_t = struct {
    int version
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr equal
    anyptr hash
}
pub type cf_bag_t = anyptr
pub type cf_mutable_bag_t = anyptr
pub type cf_binary_heap_compare_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_binary_heap_call_backs_t = struct {
    int version
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr compare
}
pub type cf_binary_heap_t = anyptr
pub type cf_bit_vector_t = anyptr
pub type cf_mutable_bit_vector_t = anyptr
pub type cf_swapped_float32_t = struct {
    u32 v
}
pub type cf_swapped_float64_t = struct {
    u64 v
}
pub type cf_dictionary_key_call_backs_t = struct {
    int version
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr equal
    anyptr hash
}
pub type cf_dictionary_value_call_backs_t = struct {
    int version
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr equal
}
pub type cf_dictionary_t = anyptr
pub type cf_mutable_dictionary_t = anyptr
pub type cf_notification_name_t = anyptr
pub type cf_notification_center_t = anyptr
pub type cf_notification_suspension_behavior_t = i64
pub type cf_locale_identifier_t = anyptr
pub type cf_locale_key_t = anyptr
pub type cf_locale_t = anyptr
pub type cf_locale_language_direction_t = i64
pub type cf_calendar_identifier_t = anyptr
pub type cf_date_t = anyptr
pub type cf_time_zone_t = anyptr
pub type cf_gregorian_unit_flags_t = u64
pub type cf_data_t = anyptr
pub type cf_mutable_data_t = anyptr
pub type cf_data_search_flags_t = u64
pub type cf_character_set_t = anyptr
pub type cf_mutable_character_set_t = anyptr
pub type cf_character_set_predefined_set_t = i64
pub type cf_error_domain_t = anyptr
pub type cf_error_t = anyptr
pub type cf_string_built_in_encodings_t = u32
pub type cf_string_compare_flags_t = u64
pub type cf_string_normalization_form_t = i64
pub type cf_string_inline_buffer_t = struct {
    [u16; 64] buffer
    cf_string_t the_string
    ptr<u16> direct_uni_char_buffer
    libc.cstr direct_c_string_buffer
    cf_range_t range_to_buffer
    int buffered_range_start
    int buffered_range_end
}
pub type cf_time_zone_name_style_t = i64
pub type cf_calendar_t = anyptr
pub type cf_calendar_unit_t = u64
pub type cg_vector_t = struct {
    f64 dx
    f64 dy
}
pub type cg_affine_transform_components_t = struct {
    objc.size_t scale
    f64 horizontal_shear
    f64 rotation
    cg_vector_t translation
}
pub type cf_date_formatter_key_t = anyptr
pub type cf_date_formatter_t = anyptr
pub type cf_date_formatter_style_t = i64
pub type cf_iso8601_date_format_options_t = u64
pub type cf_boolean_t = anyptr
pub type cf_number_type_t = i64
pub type cf_number_t = anyptr
pub type cf_number_formatter_key_t = anyptr
pub type cf_number_formatter_t = anyptr
pub type cf_number_formatter_style_t = i64
pub type cf_number_formatter_option_flags_t = u64
pub type cf_number_formatter_rounding_mode_t = i64
pub type cf_number_formatter_pad_position_t = i64
pub type cf_url_path_style_t = i64
pub type cf_url_t = anyptr
pub type cf_url_component_type_t = i64
pub type cf_url_bookmark_creation_options_t = u64
pub type cf_url_bookmark_resolution_options_t = u64
pub type cf_run_loop_mode_t = anyptr
pub type cf_run_loop_source_t = anyptr
pub type cf_run_loop_observer_t = anyptr
pub type cf_run_loop_timer_t = anyptr
pub type cf_run_loop_run_result_t = i32
pub type cf_run_loop_activity_t = u64
pub type cf_run_loop_source_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr equal
    anyptr hash
    anyptr schedule
    anyptr cancel
    anyptr perform
}
pub type cf_run_loop_source_context1_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr equal
    anyptr hash
    anyptr get_port
    anyptr perform
}
pub type cf_run_loop_observer_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_run_loop_timer_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_socket_t = anyptr
pub type cf_socket_error_t = i64
pub type cf_socket_signature_t = struct {
    i32 protocol_family
    i32 socket_type
    i32 protocol
    cf_data_t address
}
pub type cf_socket_call_back_type_t = u64
pub type cf_socket_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_stream_error_t = struct {
    int domain
    i32 error
}
pub type cf_stream_property_key_t = anyptr
pub type cf_stream_status_t = i64
pub type cf_stream_event_type_t = u64
pub type cf_stream_client_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_read_stream_t = anyptr
pub type cf_write_stream_t = anyptr
pub type cf_stream_error_domain_t = i64
pub type cf_property_list_mutability_options_t = u64
pub type cf_property_list_format_t = i64
pub type cf_set_call_backs_t = struct {
    int version
    anyptr retain
    anyptr release
    anyptr copy_description
    anyptr equal
    anyptr hash
}
pub type cf_set_t = anyptr
pub type cf_mutable_set_t = anyptr
pub type cf_string_encodings_t = i64
pub type cf_tree_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_tree_t = anyptr
pub type cf_url_error_t = i64
pub type cf_uuid_t = anyptr
pub type cf_uuid_bytes_t = struct {
    u8 byte0
    u8 byte1
    u8 byte2
    u8 byte3
    u8 byte4
    u8 byte5
    u8 byte6
    u8 byte7
    u8 byte8
    u8 byte9
    u8 byte10
    u8 byte11
    u8 byte12
    u8 byte13
    u8 byte14
    u8 byte15
}
pub type cf_bundle_t = anyptr
pub type cf_plug_in_t = anyptr
pub type cf_message_port_t = anyptr
pub type cf_message_port_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_plug_in_instance_t = anyptr
pub type cf_mach_port_t = anyptr
pub type cf_mach_port_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_attributed_string_t = anyptr
pub type cf_mutable_attributed_string_t = anyptr
pub type cf_url_enumerator_t = anyptr
pub type cf_url_enumerator_options_t = u64
pub type cf_url_enumerator_result_t = i64
pub type cf_file_security_t = anyptr
pub type cf_file_security_clear_options_t = u64
pub type cf_string_tokenizer_t = anyptr
pub type cf_string_tokenizer_token_type_t = u64
pub type cf_file_descriptor_t = anyptr
pub type cf_file_descriptor_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}
pub type cf_user_notification_t = anyptr
pub type cf_xml_node_t = anyptr
pub type cf_xml_tree_t = anyptr
pub type cf_xml_node_type_code_t = i64
pub type cf_xml_element_info_t = struct {
    cf_dictionary_t attributes
    cf_array_t attribute_order
    bool is_empty
    [i8; 3] reserved
}
pub type cf_xml_processing_instruction_info_t = struct {
    cf_string_t data_string
}
pub type cf_xml_document_info_t = struct {
    cf_url_t source_url
    u32 encoding
}
pub type cf_xml_external_id_t = struct {
    cf_url_t system_id
    cf_string_t public_id
}
pub type cf_xml_document_type_info_t = struct {
    cf_xml_external_id_t external_id
}
pub type cf_xml_notation_info_t = struct {
    cf_xml_external_id_t external_id
}
pub type cf_xml_element_type_declaration_info_t = struct {
    cf_string_t content_description
}
pub type cf_xml_attribute_declaration_info_t = struct {
    cf_string_t attribute_name
    cf_string_t type_string
    cf_string_t default_string
}
pub type cf_xml_attribute_list_declaration_info_t = struct {
    int number_of_attributes
    ptr<cf_xml_attribute_declaration_info_t> attributes
}
pub type cf_xml_entity_type_code_t = i64
pub type cf_xml_entity_info_t = struct {
    cf_xml_entity_type_code_t entity_type
    cf_string_t replacement_text
    cf_xml_external_id_t entity_id
    cf_string_t notation_name
}
pub type cf_xml_entity_reference_info_t = struct {
    cf_xml_entity_type_code_t entity_type
}
pub type cf_xml_parser_t = anyptr
pub type cf_xml_parser_options_t = u64
pub type cf_xml_parser_status_code_t = i64
pub type cf_xml_parser_call_backs_t = struct {
    int version
    anyptr create_xml_structure
    anyptr add_child
    anyptr end_xml_structure
    anyptr resolve_external_entity
    anyptr handle_error
}
pub type cf_xml_parser_context_t = struct {
    int version
    anyptr info
    anyptr retain
    anyptr release
    anyptr copy_description
}

// --- constants

pub const CF_COMPARE_LESS_THAN = -1
pub const CF_COMPARE_EQUAL_TO = 0
pub const CF_COMPARE_GREATER_THAN = 1
pub const CF_NOT_FOUND = -1
pub const CF_BYTE_ORDER_UNKNOWN = 0
pub const CF_BYTE_ORDER_LITTLE_ENDIAN = 1
pub const CF_BYTE_ORDER_BIG_ENDIAN = 2
pub const CF_NOTIFICATION_SUSPENSION_BEHAVIOR_DROP = 1
pub const CF_NOTIFICATION_SUSPENSION_BEHAVIOR_COALESCE = 2
pub const CF_NOTIFICATION_SUSPENSION_BEHAVIOR_HOLD = 3
pub const CF_NOTIFICATION_SUSPENSION_BEHAVIOR_DELIVER_IMMEDIATELY = 4
pub const CF_NOTIFICATION_DELIVER_IMMEDIATELY = 1
pub const CF_NOTIFICATION_POST_TO_ALL_SESSIONS = 2
pub const CF_LOCALE_LANGUAGE_DIRECTION_UNKNOWN = 0
pub const CF_LOCALE_LANGUAGE_DIRECTION_LEFT_TO_RIGHT = 1
pub const CF_LOCALE_LANGUAGE_DIRECTION_RIGHT_TO_LEFT = 2
pub const CF_LOCALE_LANGUAGE_DIRECTION_TOP_TO_BOTTOM = 3
pub const CF_LOCALE_LANGUAGE_DIRECTION_BOTTOM_TO_TOP = 4
pub const CF_DATA_SEARCH_BACKWARDS = 1
pub const CF_DATA_SEARCH_ANCHORED = 2
pub const CF_CHARACTER_SET_CONTROL = 1
pub const CF_CHARACTER_SET_WHITESPACE = 2
pub const CF_CHARACTER_SET_WHITESPACE_AND_NEWLINE = 3
pub const CF_CHARACTER_SET_DECIMAL_DIGIT = 4
pub const CF_CHARACTER_SET_LETTER = 5
pub const CF_CHARACTER_SET_LOWERCASE_LETTER = 6
pub const CF_CHARACTER_SET_UPPERCASE_LETTER = 7
pub const CF_CHARACTER_SET_NON_BASE = 8
pub const CF_CHARACTER_SET_DECOMPOSABLE = 9
pub const CF_CHARACTER_SET_ALPHA_NUMERIC = 10
pub const CF_CHARACTER_SET_PUNCTUATION = 11
pub const CF_CHARACTER_SET_CAPITALIZED_LETTER = 13
pub const CF_CHARACTER_SET_SYMBOL = 14
pub const CF_CHARACTER_SET_NEWLINE = 15
pub const CF_CHARACTER_SET_ILLEGAL = 12
pub const CF_STRING_ENCODING_MAC_ROMAN = 0
pub const CF_STRING_ENCODING_WINDOWS_LATIN1 = 1280
pub const CF_STRING_ENCODING_ISO_LATIN1 = 513
pub const CF_STRING_ENCODING_NEXT_STEP_LATIN = 2817
pub const CF_STRING_ENCODING_ASCII = 1536
pub const CF_STRING_ENCODING_UNICODE = 256
pub const CF_STRING_ENCODING_UTF8 = 134217984
pub const CF_STRING_ENCODING_NON_LOSSY_ASCII = 3071
pub const CF_STRING_ENCODING_UTF16 = 256
pub const CF_STRING_ENCODING_UTF16_BE = 268435712
pub const CF_STRING_ENCODING_UTF16_LE = 335544576
pub const CF_STRING_ENCODING_UTF32 = 201326848
pub const CF_STRING_ENCODING_UTF32_BE = 402653440
pub const CF_STRING_ENCODING_UTF32_LE = 469762304
pub const CF_COMPARE_CASE_INSENSITIVE = 1
pub const CF_COMPARE_BACKWARDS = 4
pub const CF_COMPARE_ANCHORED = 8
pub const CF_COMPARE_NONLITERAL = 16
pub const CF_COMPARE_LOCALIZED = 32
pub const CF_COMPARE_NUMERICALLY = 64
pub const CF_COMPARE_DIACRITIC_INSENSITIVE = 128
pub const CF_COMPARE_WIDTH_INSENSITIVE = 256
pub const CF_COMPARE_FORCED_ORDERING = 512
pub const CF_STRING_NORMALIZATION_FORM_D = 0
pub const CF_STRING_NORMALIZATION_FORM_KD = 1
pub const CF_STRING_NORMALIZATION_FORM_C = 2
pub const CF_STRING_NORMALIZATION_FORM_KC = 3
pub const CF_TIME_ZONE_NAME_STYLE_STANDARD = 0
pub const CF_TIME_ZONE_NAME_STYLE_SHORT_STANDARD = 1
pub const CF_TIME_ZONE_NAME_STYLE_DAYLIGHT_SAVING = 2
pub const CF_TIME_ZONE_NAME_STYLE_SHORT_DAYLIGHT_SAVING = 3
pub const CF_TIME_ZONE_NAME_STYLE_GENERIC = 4
pub const CF_TIME_ZONE_NAME_STYLE_SHORT_GENERIC = 5
pub const CF_CALENDAR_UNIT_ERA = 2
pub const CF_CALENDAR_UNIT_YEAR = 4
pub const CF_CALENDAR_UNIT_MONTH = 8
pub const CF_CALENDAR_UNIT_DAY = 16
pub const CF_CALENDAR_UNIT_HOUR = 32
pub const CF_CALENDAR_UNIT_MINUTE = 64
pub const CF_CALENDAR_UNIT_SECOND = 128
pub const CF_CALENDAR_UNIT_WEEKDAY = 512
pub const CF_CALENDAR_UNIT_WEEKDAY_ORDINAL = 1024
pub const CF_CALENDAR_UNIT_QUARTER = 2048
pub const CF_CALENDAR_UNIT_WEEK_OF_MONTH = 4096
pub const CF_CALENDAR_UNIT_WEEK_OF_YEAR = 8192
pub const CF_CALENDAR_UNIT_YEAR_FOR_WEEK_OF_YEAR = 16384
pub const CF_CALENDAR_UNIT_DAY_OF_YEAR = 65536
pub const CF_CALENDAR_COMPONENTS_WRAP = 1
pub const CG_RECT_MIN_X_EDGE = 0
pub const CG_RECT_MIN_Y_EDGE = 1
pub const CG_RECT_MAX_X_EDGE = 2
pub const CG_RECT_MAX_Y_EDGE = 3
pub const CF_DATE_FORMATTER_NO_STYLE = 0
pub const CF_DATE_FORMATTER_SHORT_STYLE = 1
pub const CF_DATE_FORMATTER_MEDIUM_STYLE = 2
pub const CF_DATE_FORMATTER_LONG_STYLE = 3
pub const CF_DATE_FORMATTER_FULL_STYLE = 4
pub const CF_ISO8601_DATE_FORMAT_WITH_YEAR = 1
pub const CF_ISO8601_DATE_FORMAT_WITH_MONTH = 2
pub const CF_ISO8601_DATE_FORMAT_WITH_WEEK_OF_YEAR = 4
pub const CF_ISO8601_DATE_FORMAT_WITH_DAY = 16
pub const CF_ISO8601_DATE_FORMAT_WITH_TIME = 32
pub const CF_ISO8601_DATE_FORMAT_WITH_TIME_ZONE = 64
pub const CF_ISO8601_DATE_FORMAT_WITH_SPACE_BETWEEN_DATE_AND_TIME = 128
pub const CF_ISO8601_DATE_FORMAT_WITH_DASH_SEPARATOR_IN_DATE = 256
pub const CF_ISO8601_DATE_FORMAT_WITH_COLON_SEPARATOR_IN_TIME = 512
pub const CF_ISO8601_DATE_FORMAT_WITH_COLON_SEPARATOR_IN_TIME_ZONE = 1024
pub const CF_ISO8601_DATE_FORMAT_WITH_FRACTIONAL_SECONDS = 2048
pub const CF_ISO8601_DATE_FORMAT_WITH_FULL_DATE = 275
pub const CF_ISO8601_DATE_FORMAT_WITH_FULL_TIME = 1632
pub const CF_ISO8601_DATE_FORMAT_WITH_INTERNET_DATE_TIME = 1907
pub const CF_NUMBER_S_INT8_TYPE = 1
pub const CF_NUMBER_S_INT16_TYPE = 2
pub const CF_NUMBER_S_INT32_TYPE = 3
pub const CF_NUMBER_S_INT64_TYPE = 4
pub const CF_NUMBER_FLOAT32_TYPE = 5
pub const CF_NUMBER_FLOAT64_TYPE = 6
pub const CF_NUMBER_CHAR_TYPE = 7
pub const CF_NUMBER_SHORT_TYPE = 8
pub const CF_NUMBER_INT_TYPE = 9
pub const CF_NUMBER_LONG_TYPE = 10
pub const CF_NUMBER_LONG_LONG_TYPE = 11
pub const CF_NUMBER_FLOAT_TYPE = 12
pub const CF_NUMBER_DOUBLE_TYPE = 13
pub const CF_NUMBER_CF_INDEX_TYPE = 14
pub const CF_NUMBER_NS_INTEGER_TYPE = 15
pub const CF_NUMBER_CG_FLOAT_TYPE = 16
pub const CF_NUMBER_MAX_TYPE = 16
pub const CF_NUMBER_FORMATTER_NO_STYLE = 0
pub const CF_NUMBER_FORMATTER_DECIMAL_STYLE = 1
pub const CF_NUMBER_FORMATTER_CURRENCY_STYLE = 2
pub const CF_NUMBER_FORMATTER_PERCENT_STYLE = 3
pub const CF_NUMBER_FORMATTER_SCIENTIFIC_STYLE = 4
pub const CF_NUMBER_FORMATTER_SPELL_OUT_STYLE = 5
pub const CF_NUMBER_FORMATTER_ORDINAL_STYLE = 6
pub const CF_NUMBER_FORMATTER_CURRENCY_ISO_CODE_STYLE = 8
pub const CF_NUMBER_FORMATTER_CURRENCY_PLURAL_STYLE = 9
pub const CF_NUMBER_FORMATTER_CURRENCY_ACCOUNTING_STYLE = 10
pub const CF_NUMBER_FORMATTER_PARSE_INTEGERS_ONLY = 1
pub const CF_NUMBER_FORMATTER_ROUND_CEILING = 0
pub const CF_NUMBER_FORMATTER_ROUND_FLOOR = 1
pub const CF_NUMBER_FORMATTER_ROUND_DOWN = 2
pub const CF_NUMBER_FORMATTER_ROUND_UP = 3
pub const CF_NUMBER_FORMATTER_ROUND_HALF_EVEN = 4
pub const CF_NUMBER_FORMATTER_ROUND_HALF_DOWN = 5
pub const CF_NUMBER_FORMATTER_ROUND_HALF_UP = 6
pub const CF_NUMBER_FORMATTER_PAD_BEFORE_PREFIX = 0
pub const CF_NUMBER_FORMATTER_PAD_AFTER_PREFIX = 1
pub const CF_NUMBER_FORMATTER_PAD_BEFORE_SUFFIX = 2
pub const CF_NUMBER_FORMATTER_PAD_AFTER_SUFFIX = 3
pub const CF_URLPOSIX_PATH_STYLE = 0
pub const CF_URL_WINDOWS_PATH_STYLE = 2
pub const CF_URL_COMPONENT_SCHEME = 1
pub const CF_URL_COMPONENT_NET_LOCATION = 2
pub const CF_URL_COMPONENT_PATH = 3
pub const CF_URL_COMPONENT_RESOURCE_SPECIFIER = 4
pub const CF_URL_COMPONENT_USER = 5
pub const CF_URL_COMPONENT_PASSWORD = 6
pub const CF_URL_COMPONENT_USER_INFO = 7
pub const CF_URL_COMPONENT_HOST = 8
pub const CF_URL_COMPONENT_PORT = 9
pub const CF_URL_COMPONENT_PARAMETER_STRING = 10
pub const CF_URL_COMPONENT_QUERY = 11
pub const CF_URL_COMPONENT_FRAGMENT = 12
pub const CF_URL_BOOKMARK_CREATION_MINIMAL_BOOKMARK_MASK = 512
pub const CF_URL_BOOKMARK_CREATION_SUITABLE_FOR_BOOKMARK_FILE = 1024
pub const CF_URL_BOOKMARK_CREATION_WITH_SECURITY_SCOPE = 2048
pub const CF_URL_BOOKMARK_CREATION_SECURITY_SCOPE_ALLOW_ONLY_READ_ACCESS = 4096
pub const CF_URL_BOOKMARK_CREATION_WITHOUT_IMPLICIT_SECURITY_SCOPE = 536870912
pub const CF_URL_BOOKMARK_RESOLUTION_WITHOUT_UI_MASK = 256
pub const CF_URL_BOOKMARK_RESOLUTION_WITHOUT_MOUNTING_MASK = 512
pub const CF_URL_BOOKMARK_RESOLUTION_WITH_SECURITY_SCOPE = 1024
pub const CF_URL_BOOKMARK_RESOLUTION_WITHOUT_IMPLICIT_START_ACCESSING = 32768
pub const CF_BOOKMARK_RESOLUTION_WITHOUT_UI_MASK = 256
pub const CF_BOOKMARK_RESOLUTION_WITHOUT_MOUNTING_MASK = 512
pub const CF_RUN_LOOP_RUN_FINISHED = 1
pub const CF_RUN_LOOP_RUN_STOPPED = 2
pub const CF_RUN_LOOP_RUN_TIMED_OUT = 3
pub const CF_RUN_LOOP_RUN_HANDLED_SOURCE = 4
pub const CF_RUN_LOOP_ENTRY = 1
pub const CF_RUN_LOOP_BEFORE_TIMERS = 2
pub const CF_RUN_LOOP_BEFORE_SOURCES = 4
pub const CF_RUN_LOOP_BEFORE_WAITING = 32
pub const CF_RUN_LOOP_AFTER_WAITING = 64
pub const CF_RUN_LOOP_EXIT = 128
pub const CF_RUN_LOOP_ALL_ACTIVITIES = 268435455
pub const CF_SOCKET_SUCCESS = 0
pub const CF_SOCKET_ERROR = -1
pub const CF_SOCKET_TIMEOUT = -2
pub const CF_SOCKET_NO_CALL_BACK = 0
pub const CF_SOCKET_READ_CALL_BACK = 1
pub const CF_SOCKET_ACCEPT_CALL_BACK = 2
pub const CF_SOCKET_DATA_CALL_BACK = 3
pub const CF_SOCKET_CONNECT_CALL_BACK = 4
pub const CF_SOCKET_WRITE_CALL_BACK = 8
pub const CF_SOCKET_AUTOMATICALLY_REENABLE_READ_CALL_BACK = 1
pub const CF_SOCKET_AUTOMATICALLY_REENABLE_ACCEPT_CALL_BACK = 2
pub const CF_SOCKET_AUTOMATICALLY_REENABLE_DATA_CALL_BACK = 3
pub const CF_SOCKET_AUTOMATICALLY_REENABLE_WRITE_CALL_BACK = 8
pub const CF_SOCKET_LEAVE_ERRORS = 64
pub const CF_SOCKET_CLOSE_ON_INVALIDATE = 128
pub const CF_STREAM_STATUS_NOT_OPEN = 0
pub const CF_STREAM_STATUS_OPENING = 1
pub const CF_STREAM_STATUS_OPEN = 2
pub const CF_STREAM_STATUS_READING = 3
pub const CF_STREAM_STATUS_WRITING = 4
pub const CF_STREAM_STATUS_AT_END = 5
pub const CF_STREAM_STATUS_CLOSED = 6
pub const CF_STREAM_STATUS_ERROR = 7
pub const CF_STREAM_EVENT_NONE = 0
pub const CF_STREAM_EVENT_OPEN_COMPLETED = 1
pub const CF_STREAM_EVENT_HAS_BYTES_AVAILABLE = 2
pub const CF_STREAM_EVENT_CAN_ACCEPT_BYTES = 4
pub const CF_STREAM_EVENT_ERROR_OCCURRED = 8
pub const CF_STREAM_EVENT_END_ENCOUNTERED = 16
pub const CF_STREAM_ERROR_DOMAIN_CUSTOM = -1
pub const CF_STREAM_ERROR_DOMAIN_POSIX = 1
pub const CF_STREAM_ERROR_DOMAIN_MAC_OS_STATUS = 2
pub const CF_PROPERTY_LIST_IMMUTABLE = 0
pub const CF_PROPERTY_LIST_MUTABLE_CONTAINERS = 1
pub const CF_PROPERTY_LIST_MUTABLE_CONTAINERS_AND_LEAVES = 2
pub const CF_PROPERTY_LIST_OPEN_STEP_FORMAT = 1
pub const CF_PROPERTY_LIST_XML_FORMAT_V1_0 = 100
pub const CF_PROPERTY_LIST_BINARY_FORMAT_V1_0 = 200
pub const CF_PROPERTY_LIST_READ_CORRUPT_ERROR = 3840
pub const CF_PROPERTY_LIST_READ_UNKNOWN_VERSION_ERROR = 3841
pub const CF_PROPERTY_LIST_READ_STREAM_ERROR = 3842
pub const CF_PROPERTY_LIST_WRITE_STREAM_ERROR = 3851
pub const CF_STRING_ENCODING_MAC_JAPANESE = 1
pub const CF_STRING_ENCODING_MAC_CHINESE_TRAD = 2
pub const CF_STRING_ENCODING_MAC_KOREAN = 3
pub const CF_STRING_ENCODING_MAC_ARABIC = 4
pub const CF_STRING_ENCODING_MAC_HEBREW = 5
pub const CF_STRING_ENCODING_MAC_GREEK = 6
pub const CF_STRING_ENCODING_MAC_CYRILLIC = 7
pub const CF_STRING_ENCODING_MAC_DEVANAGARI = 9
pub const CF_STRING_ENCODING_MAC_GURMUKHI = 10
pub const CF_STRING_ENCODING_MAC_GUJARATI = 11
pub const CF_STRING_ENCODING_MAC_ORIYA = 12
pub const CF_STRING_ENCODING_MAC_BENGALI = 13
pub const CF_STRING_ENCODING_MAC_TAMIL = 14
pub const CF_STRING_ENCODING_MAC_TELUGU = 15
pub const CF_STRING_ENCODING_MAC_KANNADA = 16
pub const CF_STRING_ENCODING_MAC_MALAYALAM = 17
pub const CF_STRING_ENCODING_MAC_SINHALESE = 18
pub const CF_STRING_ENCODING_MAC_BURMESE = 19
pub const CF_STRING_ENCODING_MAC_KHMER = 20
pub const CF_STRING_ENCODING_MAC_THAI = 21
pub const CF_STRING_ENCODING_MAC_LAOTIAN = 22
pub const CF_STRING_ENCODING_MAC_GEORGIAN = 23
pub const CF_STRING_ENCODING_MAC_ARMENIAN = 24
pub const CF_STRING_ENCODING_MAC_CHINESE_SIMP = 25
pub const CF_STRING_ENCODING_MAC_TIBETAN = 26
pub const CF_STRING_ENCODING_MAC_MONGOLIAN = 27
pub const CF_STRING_ENCODING_MAC_ETHIOPIC = 28
pub const CF_STRING_ENCODING_MAC_CENTRAL_EUR_ROMAN = 29
pub const CF_STRING_ENCODING_MAC_VIETNAMESE = 30
pub const CF_STRING_ENCODING_MAC_EXT_ARABIC = 31
pub const CF_STRING_ENCODING_MAC_SYMBOL = 33
pub const CF_STRING_ENCODING_MAC_DINGBATS = 34
pub const CF_STRING_ENCODING_MAC_TURKISH = 35
pub const CF_STRING_ENCODING_MAC_CROATIAN = 36
pub const CF_STRING_ENCODING_MAC_ICELANDIC = 37
pub const CF_STRING_ENCODING_MAC_ROMANIAN = 38
pub const CF_STRING_ENCODING_MAC_CELTIC = 39
pub const CF_STRING_ENCODING_MAC_GAELIC = 40
pub const CF_STRING_ENCODING_MAC_FARSI = 140
pub const CF_STRING_ENCODING_MAC_UKRAINIAN = 152
pub const CF_STRING_ENCODING_MAC_INUIT = 236
pub const CF_STRING_ENCODING_MAC_VT100 = 252
pub const CF_STRING_ENCODING_MAC_HFS = 255
pub const CF_STRING_ENCODING_ISO_LATIN2 = 514
pub const CF_STRING_ENCODING_ISO_LATIN3 = 515
pub const CF_STRING_ENCODING_ISO_LATIN4 = 516
pub const CF_STRING_ENCODING_ISO_LATIN_CYRILLIC = 517
pub const CF_STRING_ENCODING_ISO_LATIN_ARABIC = 518
pub const CF_STRING_ENCODING_ISO_LATIN_GREEK = 519
pub const CF_STRING_ENCODING_ISO_LATIN_HEBREW = 520
pub const CF_STRING_ENCODING_ISO_LATIN5 = 521
pub const CF_STRING_ENCODING_ISO_LATIN6 = 522
pub const CF_STRING_ENCODING_ISO_LATIN_THAI = 523
pub const CF_STRING_ENCODING_ISO_LATIN7 = 525
pub const CF_STRING_ENCODING_ISO_LATIN8 = 526
pub const CF_STRING_ENCODING_ISO_LATIN9 = 527
pub const CF_STRING_ENCODING_ISO_LATIN10 = 528
pub const CF_STRING_ENCODING_DOS_LATIN_US = 1024
pub const CF_STRING_ENCODING_DOS_GREEK = 1029
pub const CF_STRING_ENCODING_DOS_BALTIC_RIM = 1030
pub const CF_STRING_ENCODING_DOS_LATIN1 = 1040
pub const CF_STRING_ENCODING_DOS_GREEK1 = 1041
pub const CF_STRING_ENCODING_DOS_LATIN2 = 1042
pub const CF_STRING_ENCODING_DOS_CYRILLIC = 1043
pub const CF_STRING_ENCODING_DOS_TURKISH = 1044
pub const CF_STRING_ENCODING_DOS_PORTUGUESE = 1045
pub const CF_STRING_ENCODING_DOS_ICELANDIC = 1046
pub const CF_STRING_ENCODING_DOS_HEBREW = 1047
pub const CF_STRING_ENCODING_DOS_CANADIAN_FRENCH = 1048
pub const CF_STRING_ENCODING_DOS_ARABIC = 1049
pub const CF_STRING_ENCODING_DOS_NORDIC = 1050
pub const CF_STRING_ENCODING_DOS_RUSSIAN = 1051
pub const CF_STRING_ENCODING_DOS_GREEK2 = 1052
pub const CF_STRING_ENCODING_DOS_THAI = 1053
pub const CF_STRING_ENCODING_DOS_JAPANESE = 1056
pub const CF_STRING_ENCODING_DOS_CHINESE_SIMPLIF = 1057
pub const CF_STRING_ENCODING_DOS_KOREAN = 1058
pub const CF_STRING_ENCODING_DOS_CHINESE_TRAD = 1059
pub const CF_STRING_ENCODING_WINDOWS_LATIN2 = 1281
pub const CF_STRING_ENCODING_WINDOWS_CYRILLIC = 1282
pub const CF_STRING_ENCODING_WINDOWS_GREEK = 1283
pub const CF_STRING_ENCODING_WINDOWS_LATIN5 = 1284
pub const CF_STRING_ENCODING_WINDOWS_HEBREW = 1285
pub const CF_STRING_ENCODING_WINDOWS_ARABIC = 1286
pub const CF_STRING_ENCODING_WINDOWS_BALTIC_RIM = 1287
pub const CF_STRING_ENCODING_WINDOWS_VIETNAMESE = 1288
pub const CF_STRING_ENCODING_WINDOWS_KOREAN_JOHAB = 1296
pub const CF_STRING_ENCODING_ANSEL = 1537
pub const CF_STRING_ENCODING_JIS_X0201_76 = 1568
pub const CF_STRING_ENCODING_JIS_X0208_83 = 1569
pub const CF_STRING_ENCODING_JIS_X0208_90 = 1570
pub const CF_STRING_ENCODING_JIS_X0212_90 = 1571
pub const CF_STRING_ENCODING_JIS_C6226_78 = 1572
pub const CF_STRING_ENCODING_SHIFT_JIS_X0213 = 1576
pub const CF_STRING_ENCODING_SHIFT_JIS_X0213_MEN_KU_TEN = 1577
pub const CF_STRING_ENCODING_GB_2312_80 = 1584
pub const CF_STRING_ENCODING_GBK_95 = 1585
pub const CF_STRING_ENCODING_GB_18030_2000 = 1586
pub const CF_STRING_ENCODING_KSC_5601_87 = 1600
pub const CF_STRING_ENCODING_KSC_5601_92_JOHAB = 1601
pub const CF_STRING_ENCODING_CNS_11643_92_P1 = 1617
pub const CF_STRING_ENCODING_CNS_11643_92_P2 = 1618
pub const CF_STRING_ENCODING_CNS_11643_92_P3 = 1619
pub const CF_STRING_ENCODING_ISO_2022_JP = 2080
pub const CF_STRING_ENCODING_ISO_2022_JP_2 = 2081
pub const CF_STRING_ENCODING_ISO_2022_JP_1 = 2082
pub const CF_STRING_ENCODING_ISO_2022_JP_3 = 2083
pub const CF_STRING_ENCODING_ISO_2022_CN = 2096
pub const CF_STRING_ENCODING_ISO_2022_CN_EXT = 2097
pub const CF_STRING_ENCODING_ISO_2022_KR = 2112
pub const CF_STRING_ENCODING_EUC_JP = 2336
pub const CF_STRING_ENCODING_EUC_CN = 2352
pub const CF_STRING_ENCODING_EUC_TW = 2353
pub const CF_STRING_ENCODING_EUC_KR = 2368
pub const CF_STRING_ENCODING_SHIFT_JIS = 2561
pub const CF_STRING_ENCODING_KOI8_R = 2562
pub const CF_STRING_ENCODING_BIG5 = 2563
pub const CF_STRING_ENCODING_MAC_ROMAN_LATIN1 = 2564
pub const CF_STRING_ENCODING_HZ_GB_2312 = 2565
pub const CF_STRING_ENCODING_BIG5_HKSCS_1999 = 2566
pub const CF_STRING_ENCODING_VISCII = 2567
pub const CF_STRING_ENCODING_KOI8_U = 2568
pub const CF_STRING_ENCODING_BIG5_E = 2569
pub const CF_STRING_ENCODING_NEXT_STEP_JAPANESE = 2818
pub const CF_STRING_ENCODING_EBCDIC_US = 3073
pub const CF_STRING_ENCODING_EBCDIC_CP037 = 3074
pub const CF_STRING_ENCODING_UTF7 = 67109120
pub const CF_STRING_ENCODING_UTF7_IMAP = 2576
pub const CF_STRING_ENCODING_SHIFT_JIS_X0213_00 = 1576
pub const CF_BUNDLE_EXECUTABLE_ARCHITECTURE_I386 = 7
pub const CF_BUNDLE_EXECUTABLE_ARCHITECTURE_PPC = 18
pub const CF_BUNDLE_EXECUTABLE_ARCHITECTURE_X86_64 = 16777223
pub const CF_BUNDLE_EXECUTABLE_ARCHITECTURE_PPC64 = 16777234
pub const CF_BUNDLE_EXECUTABLE_ARCHITECTURE_ARM64 = 16777228
pub const CF_MESSAGE_PORT_SUCCESS = 0
pub const CF_MESSAGE_PORT_SEND_TIMEOUT = -1
pub const CF_MESSAGE_PORT_RECEIVE_TIMEOUT = -2
pub const CF_MESSAGE_PORT_IS_INVALID = -3
pub const CF_MESSAGE_PORT_TRANSPORT_ERROR = -4
pub const CF_MESSAGE_PORT_BECAME_INVALID_ERROR = -5
pub const CF_URL_ENUMERATOR_DEFAULT_BEHAVIOR = 0
pub const CF_URL_ENUMERATOR_DESCEND_RECURSIVELY = 1
pub const CF_URL_ENUMERATOR_SKIP_INVISIBLES = 2
pub const CF_URL_ENUMERATOR_GENERATE_FILE_REFERENCE_URLS = 4
pub const CF_URL_ENUMERATOR_SKIP_PACKAGE_CONTENTS = 8
pub const CF_URL_ENUMERATOR_INCLUDE_DIRECTORIES_PRE_ORDER = 16
pub const CF_URL_ENUMERATOR_INCLUDE_DIRECTORIES_POST_ORDER = 32
pub const CF_URL_ENUMERATOR_GENERATE_RELATIVE_PATH_URLS = 64
pub const CF_URL_ENUMERATOR_SUCCESS = 1
pub const CF_URL_ENUMERATOR_END = 2
pub const CF_URL_ENUMERATOR_ERROR = 3
pub const CF_URL_ENUMERATOR_DIRECTORY_POST_ORDER_SUCCESS = 4
pub const CF_FILE_SECURITY_CLEAR_OWNER = 1
pub const CF_FILE_SECURITY_CLEAR_GROUP = 2
pub const CF_FILE_SECURITY_CLEAR_MODE = 4
pub const CF_FILE_SECURITY_CLEAR_OWNER_UUID = 8
pub const CF_FILE_SECURITY_CLEAR_GROUP_UUID = 16
pub const CF_FILE_SECURITY_CLEAR_ACCESS_CONTROL_LIST = 32
pub const CF_STRING_TOKENIZER_UNIT_WORD = 0
pub const CF_STRING_TOKENIZER_UNIT_SENTENCE = 1
pub const CF_STRING_TOKENIZER_UNIT_PARAGRAPH = 2
pub const CF_STRING_TOKENIZER_UNIT_LINE_BREAK = 3
pub const CF_STRING_TOKENIZER_UNIT_WORD_BOUNDARY = 4
pub const CF_STRING_TOKENIZER_ATTRIBUTE_LATIN_TRANSCRIPTION = 65536
pub const CF_STRING_TOKENIZER_ATTRIBUTE_LANGUAGE = 131072
pub const CF_STRING_TOKENIZER_TOKEN_NONE = 0
pub const CF_STRING_TOKENIZER_TOKEN_NORMAL = 1
pub const CF_STRING_TOKENIZER_TOKEN_HAS_SUB_TOKENS_MASK = 2
pub const CF_STRING_TOKENIZER_TOKEN_HAS_DERIVED_SUB_TOKENS_MASK = 4
pub const CF_STRING_TOKENIZER_TOKEN_HAS_HAS_NUMBERS_MASK = 8
pub const CF_STRING_TOKENIZER_TOKEN_HAS_NON_LETTERS_MASK = 16
pub const CF_STRING_TOKENIZER_TOKEN_IS_CJ_WORD_MASK = 32
pub const CF_FILE_DESCRIPTOR_READ_CALL_BACK = 1
pub const CF_FILE_DESCRIPTOR_WRITE_CALL_BACK = 2
pub const CF_USER_NOTIFICATION_STOP_ALERT_LEVEL = 0
pub const CF_USER_NOTIFICATION_NOTE_ALERT_LEVEL = 1
pub const CF_USER_NOTIFICATION_CAUTION_ALERT_LEVEL = 2
pub const CF_USER_NOTIFICATION_PLAIN_ALERT_LEVEL = 3
pub const CF_USER_NOTIFICATION_DEFAULT_RESPONSE = 0
pub const CF_USER_NOTIFICATION_ALTERNATE_RESPONSE = 1
pub const CF_USER_NOTIFICATION_OTHER_RESPONSE = 2
pub const CF_USER_NOTIFICATION_CANCEL_RESPONSE = 3
pub const CF_USER_NOTIFICATION_NO_DEFAULT_BUTTON_FLAG = 32
pub const CF_USER_NOTIFICATION_USE_RADIO_BUTTONS_FLAG = 64
pub const CF_XML_NODE_CURRENT_VERSION = 1
pub const CF_XML_NODE_TYPE_DOCUMENT = 1
pub const CF_XML_NODE_TYPE_ELEMENT = 2
pub const CF_XML_NODE_TYPE_ATTRIBUTE = 3
pub const CF_XML_NODE_TYPE_PROCESSING_INSTRUCTION = 4
pub const CF_XML_NODE_TYPE_COMMENT = 5
pub const CF_XML_NODE_TYPE_TEXT = 6
pub const CF_XML_NODE_TYPE_CDATA_SECTION = 7
pub const CF_XML_NODE_TYPE_DOCUMENT_FRAGMENT = 8
pub const CF_XML_NODE_TYPE_ENTITY = 9
pub const CF_XML_NODE_TYPE_ENTITY_REFERENCE = 10
pub const CF_XML_NODE_TYPE_DOCUMENT_TYPE = 11
pub const CF_XML_NODE_TYPE_WHITESPACE = 12
pub const CF_XML_NODE_TYPE_NOTATION = 13
pub const CF_XML_NODE_TYPE_ELEMENT_TYPE_DECLARATION = 14
pub const CF_XML_NODE_TYPE_ATTRIBUTE_LIST_DECLARATION = 15
pub const CF_XML_ENTITY_TYPE_PARAMETER = 0
pub const CF_XML_ENTITY_TYPE_PARSED_INTERNAL = 1
pub const CF_XML_ENTITY_TYPE_PARSED_EXTERNAL = 2
pub const CF_XML_ENTITY_TYPE_UNPARSED = 3
pub const CF_XML_ENTITY_TYPE_CHARACTER = 4
pub const CF_XML_PARSER_VALIDATE_DOCUMENT = 1
pub const CF_XML_PARSER_SKIP_META_DATA = 2
pub const CF_XML_PARSER_REPLACE_PHYSICAL_ENTITIES = 4
pub const CF_XML_PARSER_SKIP_WHITESPACE = 8
pub const CF_XML_PARSER_RESOLVE_EXTERNAL_ENTITIES = 16
pub const CF_XML_PARSER_ADD_IMPLIED_ATTRIBUTES = 32
pub const CF_XML_PARSER_ALL_OPTIONS = 16777215
pub const CF_XML_PARSER_NO_OPTIONS = 0
pub const CF_XML_STATUS_PARSE_NOT_BEGUN = -2
pub const CF_XML_STATUS_PARSE_IN_PROGRESS = -1
pub const CF_XML_STATUS_PARSE_SUCCESSFUL = 0
pub const CF_XML_ERROR_UNEXPECTED_EOF = 1
pub const CF_XML_ERROR_UNKNOWN_ENCODING = 2
pub const CF_XML_ERROR_ENCODING_CONVERSION_FAILURE = 3
pub const CF_XML_ERROR_MALFORMED_PROCESSING_INSTRUCTION = 4
pub const CF_XML_ERROR_MALFORMED_DTD = 5
pub const CF_XML_ERROR_MALFORMED_NAME = 6
pub const CF_XML_ERROR_MALFORMED_CD_SECT = 7
pub const CF_XML_ERROR_MALFORMED_CLOSE_TAG = 8
pub const CF_XML_ERROR_MALFORMED_START_TAG = 9
pub const CF_XML_ERROR_MALFORMED_DOCUMENT = 10
pub const CF_XML_ERROR_ELEMENTLESS_DOCUMENT = 11
pub const CF_XML_ERROR_MALFORMED_COMMENT = 12
pub const CF_XML_ERROR_MALFORMED_CHARACTER_REFERENCE = 13
pub const CF_XML_ERROR_MALFORMED_PARSED_CHARACTER_DATA = 14
pub const CF_XML_ERROR_NO_DATA = 15

// --- classes, protocols and functions

anyptr g_kCFCoreFoundationVersionNumber = null

pub fn cf_core_foundation_version_number():f64 {
    return *(objc.cached_symbol(&g_kCFCoreFoundationVersionNumber, LIBRARY, 'kCFCoreFoundationVersionNumber') as ptr<f64>)
}

anyptr g___CFRangeMake = null

pub fn cf_range_make(int loc, int len):cf_range_t {
    objc.cached_symbol(&g___CFRangeMake, LIBRARY, '__CFRangeMake')
    var call = (&g___CFRangeMake as anyptr) as fn(int, int):cf_range_t
    return call(loc, len)
}

anyptr g_CFNullGetTypeID = null

pub fn cf_null_get_type_id():u64 {
    objc.cached_symbol(&g_CFNullGetTypeID, LIBRARY, 'CFNullGetTypeID')
    var call = (&g_CFNullGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCFNull = null

pub fn cf_null():cf_null_t {
    return *(objc.cached_symbol(&g_kCFNull, LIBRARY, 'kCFNull') as ptr<cf_null_t>)
}

anyptr g_kCFAllocatorDefault = null

pub fn cf_allocator_default():cf_allocator_t {
    return *(objc.cached_symbol(&g_kCFAllocatorDefault, LIBRARY, 'kCFAllocatorDefault') as ptr<cf_allocator_t>)
}

anyptr g_kCFAllocatorSystemDefault = null

pub fn cf_allocator_system_default():cf_allocator_t {
    return *(objc.cached_symbol(&g_kCFAllocatorSystemDefault, LIBRARY, 'kCFAllocatorSystemDefault') as ptr<cf_allocator_t>)
}

anyptr g_kCFAllocatorMalloc = null

pub fn cf_allocator_malloc():cf_allocator_t {
    return *(objc.cached_symbol(&g_kCFAllocatorMalloc, LIBRARY, 'kCFAllocatorMalloc') as ptr<cf_allocator_t>)
}

anyptr g_kCFAllocatorMallocZone = null

pub fn cf_allocator_malloc_zone():cf_allocator_t {
    return *(objc.cached_symbol(&g_kCFAllocatorMallocZone, LIBRARY, 'kCFAllocatorMallocZone') as ptr<cf_allocator_t>)
}

anyptr g_kCFAllocatorNull = null

pub fn cf_allocator_null():cf_allocator_t {
    return *(objc.cached_symbol(&g_kCFAllocatorNull, LIBRARY, 'kCFAllocatorNull') as ptr<cf_allocator_t>)
}

anyptr g_kCFAllocatorUseContext = null

pub fn cf_allocator_use_context():cf_allocator_t {
    return *(objc.cached_symbol(&g_kCFAllocatorUseContext, LIBRARY, 'kCFAllocatorUseContext') as ptr<cf_allocator_t>)
}

anyptr g_CFAllocatorGetTypeID = null

pub fn cf_allocator_get_type_id():u64 {
    objc.cached_symbol(&g_CFAllocatorGetTypeID, LIBRARY, 'CFAllocatorGetTypeID')
    var call = (&g_CFAllocatorGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFAllocatorSetDefault = null

pub fn cf_allocator_set_default(cf_allocator_t allocator) {
    objc.cached_symbol(&g_CFAllocatorSetDefault, LIBRARY, 'CFAllocatorSetDefault')
    var call = (&g_CFAllocatorSetDefault as anyptr) as fn(cf_allocator_t):void
    call(allocator)
}

anyptr g_CFAllocatorGetDefault = null

pub fn cf_allocator_get_default():cf_allocator_t {
    objc.cached_symbol(&g_CFAllocatorGetDefault, LIBRARY, 'CFAllocatorGetDefault')
    var call = (&g_CFAllocatorGetDefault as anyptr) as fn():cf_allocator_t
    return call()
}

anyptr g_CFAllocatorCreate = null

pub fn cf_allocator_create(cf_allocator_t allocator, ptr<cf_allocator_context_t> context):cf_allocator_t {
    objc.cached_symbol(&g_CFAllocatorCreate, LIBRARY, 'CFAllocatorCreate')
    var call = (&g_CFAllocatorCreate as anyptr) as fn(cf_allocator_t, ptr<cf_allocator_context_t>):cf_allocator_t
    return call(allocator, context)
}

anyptr g_CFAllocatorAllocateTyped = null

pub fn cf_allocator_allocate_typed(cf_allocator_t allocator, int size, u64 descriptor, u64 hint):anyptr { // macOS 15
    objc.cached_symbol(&g_CFAllocatorAllocateTyped, LIBRARY, 'CFAllocatorAllocateTyped')
    var call = (&g_CFAllocatorAllocateTyped as anyptr) as fn(cf_allocator_t, int, u64, u64):anyptr
    return call(allocator, size, descriptor, hint)
}

anyptr g_CFAllocatorReallocateTyped = null

pub fn cf_allocator_reallocate_typed(cf_allocator_t allocator, anyptr ptr_, int newsize, u64 descriptor, u64 hint):anyptr { // macOS 15
    objc.cached_symbol(&g_CFAllocatorReallocateTyped, LIBRARY, 'CFAllocatorReallocateTyped')
    var call = (&g_CFAllocatorReallocateTyped as anyptr) as fn(cf_allocator_t, anyptr, int, u64, u64):anyptr
    return call(allocator, ptr_, newsize, descriptor, hint)
}

anyptr g_CFAllocatorAllocateBytes = null

pub fn cf_allocator_allocate_bytes(cf_allocator_t allocator, int size, u64 hint):anyptr { // macOS 15
    objc.cached_symbol(&g_CFAllocatorAllocateBytes, LIBRARY, 'CFAllocatorAllocateBytes')
    var call = (&g_CFAllocatorAllocateBytes as anyptr) as fn(cf_allocator_t, int, u64):anyptr
    return call(allocator, size, hint)
}

anyptr g_CFAllocatorReallocateBytes = null

pub fn cf_allocator_reallocate_bytes(cf_allocator_t allocator, anyptr ptr_, int newsize, u64 hint):anyptr { // macOS 15
    objc.cached_symbol(&g_CFAllocatorReallocateBytes, LIBRARY, 'CFAllocatorReallocateBytes')
    var call = (&g_CFAllocatorReallocateBytes as anyptr) as fn(cf_allocator_t, anyptr, int, u64):anyptr
    return call(allocator, ptr_, newsize, hint)
}

anyptr g_CFAllocatorAllocate = null

pub fn cf_allocator_allocate(cf_allocator_t allocator, int size, u64 hint):anyptr {
    objc.cached_symbol(&g_CFAllocatorAllocate, LIBRARY, 'CFAllocatorAllocate')
    var call = (&g_CFAllocatorAllocate as anyptr) as fn(cf_allocator_t, int, u64):anyptr
    return call(allocator, size, hint)
}

anyptr g_CFAllocatorReallocate = null

pub fn cf_allocator_reallocate(cf_allocator_t allocator, anyptr ptr_, int newsize, u64 hint):anyptr {
    objc.cached_symbol(&g_CFAllocatorReallocate, LIBRARY, 'CFAllocatorReallocate')
    var call = (&g_CFAllocatorReallocate as anyptr) as fn(cf_allocator_t, anyptr, int, u64):anyptr
    return call(allocator, ptr_, newsize, hint)
}

anyptr g_CFAllocatorDeallocate = null

pub fn cf_allocator_deallocate(cf_allocator_t allocator, anyptr ptr_) {
    objc.cached_symbol(&g_CFAllocatorDeallocate, LIBRARY, 'CFAllocatorDeallocate')
    var call = (&g_CFAllocatorDeallocate as anyptr) as fn(cf_allocator_t, anyptr):void
    call(allocator, ptr_)
}

anyptr g_CFAllocatorGetPreferredSizeForSize = null

pub fn cf_allocator_get_preferred_size_for_size(cf_allocator_t allocator, int size, u64 hint):int {
    objc.cached_symbol(&g_CFAllocatorGetPreferredSizeForSize, LIBRARY, 'CFAllocatorGetPreferredSizeForSize')
    var call = (&g_CFAllocatorGetPreferredSizeForSize as anyptr) as fn(cf_allocator_t, int, u64):int
    return call(allocator, size, hint)
}

anyptr g_CFAllocatorGetContext = null

pub fn cf_allocator_get_context(cf_allocator_t allocator, ptr<cf_allocator_context_t> context) {
    objc.cached_symbol(&g_CFAllocatorGetContext, LIBRARY, 'CFAllocatorGetContext')
    var call = (&g_CFAllocatorGetContext as anyptr) as fn(cf_allocator_t, ptr<cf_allocator_context_t>):void
    call(allocator, context)
}

anyptr g_CFGetTypeID = null

pub fn cf_get_type_id(anyptr cf):u64 {
    objc.cached_symbol(&g_CFGetTypeID, LIBRARY, 'CFGetTypeID')
    var call = (&g_CFGetTypeID as anyptr) as fn(anyptr):u64
    return call(cf)
}

anyptr g_CFCopyTypeIDDescription = null

pub fn cf_copy_type_id_description(u64 type_id):cf_string_t {
    objc.cached_symbol(&g_CFCopyTypeIDDescription, LIBRARY, 'CFCopyTypeIDDescription')
    var call = (&g_CFCopyTypeIDDescription as anyptr) as fn(u64):cf_string_t
    return call(type_id)
}

anyptr g_CFRetain = null

pub fn cf_retain(anyptr cf):anyptr {
    objc.cached_symbol(&g_CFRetain, LIBRARY, 'CFRetain')
    var call = (&g_CFRetain as anyptr) as fn(anyptr):anyptr
    return call(cf)
}

anyptr g_CFRelease = null

pub fn cf_release(anyptr cf) {
    objc.cached_symbol(&g_CFRelease, LIBRARY, 'CFRelease')
    var call = (&g_CFRelease as anyptr) as fn(anyptr):void
    call(cf)
}

anyptr g_CFAutorelease = null

pub fn cf_autorelease(anyptr arg):anyptr {
    objc.cached_symbol(&g_CFAutorelease, LIBRARY, 'CFAutorelease')
    var call = (&g_CFAutorelease as anyptr) as fn(anyptr):anyptr
    return call(arg)
}

anyptr g_CFGetRetainCount = null

pub fn cf_get_retain_count(anyptr cf):int {
    objc.cached_symbol(&g_CFGetRetainCount, LIBRARY, 'CFGetRetainCount')
    var call = (&g_CFGetRetainCount as anyptr) as fn(anyptr):int
    return call(cf)
}

anyptr g_CFEqual = null

pub fn cf_equal(anyptr cf1, anyptr cf2):bool {
    objc.cached_symbol(&g_CFEqual, LIBRARY, 'CFEqual')
    var call = (&g_CFEqual as anyptr) as fn(anyptr, anyptr):bool
    return call(cf1, cf2)
}

anyptr g_CFHash = null

pub fn cf_hash(anyptr cf):u64 {
    objc.cached_symbol(&g_CFHash, LIBRARY, 'CFHash')
    var call = (&g_CFHash as anyptr) as fn(anyptr):u64
    return call(cf)
}

anyptr g_CFCopyDescription = null

pub fn cf_copy_description(anyptr cf):cf_string_t {
    objc.cached_symbol(&g_CFCopyDescription, LIBRARY, 'CFCopyDescription')
    var call = (&g_CFCopyDescription as anyptr) as fn(anyptr):cf_string_t
    return call(cf)
}

anyptr g_CFGetAllocator = null

pub fn cf_get_allocator(anyptr cf):cf_allocator_t {
    objc.cached_symbol(&g_CFGetAllocator, LIBRARY, 'CFGetAllocator')
    var call = (&g_CFGetAllocator as anyptr) as fn(anyptr):cf_allocator_t
    return call(cf)
}

anyptr g_kCFTypeArrayCallBacks = null

pub fn cf_type_array_call_backs():cf_array_call_backs_t {
    return *(objc.cached_symbol(&g_kCFTypeArrayCallBacks, LIBRARY, 'kCFTypeArrayCallBacks') as ptr<cf_array_call_backs_t>)
}

anyptr g_CFArrayGetTypeID = null

pub fn cf_array_get_type_id():u64 {
    objc.cached_symbol(&g_CFArrayGetTypeID, LIBRARY, 'CFArrayGetTypeID')
    var call = (&g_CFArrayGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFArrayCreate = null

pub fn cf_array_create(cf_allocator_t allocator, ptr<anyptr> values, int num_values, ptr<cf_array_call_backs_t> call_backs):cf_array_t {
    objc.cached_symbol(&g_CFArrayCreate, LIBRARY, 'CFArrayCreate')
    var call = (&g_CFArrayCreate as anyptr) as fn(cf_allocator_t, ptr<anyptr>, int, ptr<cf_array_call_backs_t>):cf_array_t
    return call(allocator, values, num_values, call_backs)
}

anyptr g_CFArrayCreateCopy = null

pub fn cf_array_create_copy(cf_allocator_t allocator, cf_array_t the_array):cf_array_t {
    objc.cached_symbol(&g_CFArrayCreateCopy, LIBRARY, 'CFArrayCreateCopy')
    var call = (&g_CFArrayCreateCopy as anyptr) as fn(cf_allocator_t, cf_array_t):cf_array_t
    return call(allocator, the_array)
}

anyptr g_CFArrayCreateMutable = null

pub fn cf_array_create_mutable(cf_allocator_t allocator, int capacity, ptr<cf_array_call_backs_t> call_backs):cf_mutable_array_t {
    objc.cached_symbol(&g_CFArrayCreateMutable, LIBRARY, 'CFArrayCreateMutable')
    var call = (&g_CFArrayCreateMutable as anyptr) as fn(cf_allocator_t, int, ptr<cf_array_call_backs_t>):cf_mutable_array_t
    return call(allocator, capacity, call_backs)
}

anyptr g_CFArrayCreateMutableCopy = null

pub fn cf_array_create_mutable_copy(cf_allocator_t allocator, int capacity, cf_array_t the_array):cf_mutable_array_t {
    objc.cached_symbol(&g_CFArrayCreateMutableCopy, LIBRARY, 'CFArrayCreateMutableCopy')
    var call = (&g_CFArrayCreateMutableCopy as anyptr) as fn(cf_allocator_t, int, cf_array_t):cf_mutable_array_t
    return call(allocator, capacity, the_array)
}

anyptr g_CFArrayGetCount = null

pub fn cf_array_get_count(cf_array_t the_array):int {
    objc.cached_symbol(&g_CFArrayGetCount, LIBRARY, 'CFArrayGetCount')
    var call = (&g_CFArrayGetCount as anyptr) as fn(cf_array_t):int
    return call(the_array)
}

anyptr g_CFArrayGetCountOfValue = null

pub fn cf_array_get_count_of_value(cf_array_t the_array, cf_range_t range, anyptr value):int {
    objc.cached_symbol(&g_CFArrayGetCountOfValue, LIBRARY, 'CFArrayGetCountOfValue')
    var call = (&g_CFArrayGetCountOfValue as anyptr) as fn(cf_array_t, cf_range_t, anyptr):int
    return call(the_array, range, value)
}

anyptr g_CFArrayContainsValue = null

pub fn cf_array_contains_value(cf_array_t the_array, cf_range_t range, anyptr value):bool {
    objc.cached_symbol(&g_CFArrayContainsValue, LIBRARY, 'CFArrayContainsValue')
    var call = (&g_CFArrayContainsValue as anyptr) as fn(cf_array_t, cf_range_t, anyptr):bool
    return call(the_array, range, value)
}

anyptr g_CFArrayGetValueAtIndex = null

pub fn cf_array_get_value_at_index(cf_array_t the_array, int idx):anyptr {
    objc.cached_symbol(&g_CFArrayGetValueAtIndex, LIBRARY, 'CFArrayGetValueAtIndex')
    var call = (&g_CFArrayGetValueAtIndex as anyptr) as fn(cf_array_t, int):anyptr
    return call(the_array, idx)
}

anyptr g_CFArrayGetValues = null

pub fn cf_array_get_values(cf_array_t the_array, cf_range_t range, ptr<anyptr> values) {
    objc.cached_symbol(&g_CFArrayGetValues, LIBRARY, 'CFArrayGetValues')
    var call = (&g_CFArrayGetValues as anyptr) as fn(cf_array_t, cf_range_t, ptr<anyptr>):void
    call(the_array, range, values)
}

anyptr g_CFArrayApplyFunction = null

pub fn cf_array_apply_function(cf_array_t the_array, cf_range_t range, anyptr applier, anyptr context) {
    objc.cached_symbol(&g_CFArrayApplyFunction, LIBRARY, 'CFArrayApplyFunction')
    var call = (&g_CFArrayApplyFunction as anyptr) as fn(cf_array_t, cf_range_t, anyptr, anyptr):void
    call(the_array, range, applier, context)
}

anyptr g_CFArrayGetFirstIndexOfValue = null

pub fn cf_array_get_first_index_of_value(cf_array_t the_array, cf_range_t range, anyptr value):int {
    objc.cached_symbol(&g_CFArrayGetFirstIndexOfValue, LIBRARY, 'CFArrayGetFirstIndexOfValue')
    var call = (&g_CFArrayGetFirstIndexOfValue as anyptr) as fn(cf_array_t, cf_range_t, anyptr):int
    return call(the_array, range, value)
}

anyptr g_CFArrayGetLastIndexOfValue = null

pub fn cf_array_get_last_index_of_value(cf_array_t the_array, cf_range_t range, anyptr value):int {
    objc.cached_symbol(&g_CFArrayGetLastIndexOfValue, LIBRARY, 'CFArrayGetLastIndexOfValue')
    var call = (&g_CFArrayGetLastIndexOfValue as anyptr) as fn(cf_array_t, cf_range_t, anyptr):int
    return call(the_array, range, value)
}

anyptr g_CFArrayBSearchValues = null

pub fn cf_array_b_search_values(cf_array_t the_array, cf_range_t range, anyptr value, anyptr comparator, anyptr context):int {
    objc.cached_symbol(&g_CFArrayBSearchValues, LIBRARY, 'CFArrayBSearchValues')
    var call = (&g_CFArrayBSearchValues as anyptr) as fn(cf_array_t, cf_range_t, anyptr, anyptr, anyptr):int
    return call(the_array, range, value, comparator, context)
}

anyptr g_CFArrayAppendValue = null

pub fn cf_array_append_value(cf_mutable_array_t the_array, anyptr value) {
    objc.cached_symbol(&g_CFArrayAppendValue, LIBRARY, 'CFArrayAppendValue')
    var call = (&g_CFArrayAppendValue as anyptr) as fn(cf_mutable_array_t, anyptr):void
    call(the_array, value)
}

anyptr g_CFArrayInsertValueAtIndex = null

pub fn cf_array_insert_value_at_index(cf_mutable_array_t the_array, int idx, anyptr value) {
    objc.cached_symbol(&g_CFArrayInsertValueAtIndex, LIBRARY, 'CFArrayInsertValueAtIndex')
    var call = (&g_CFArrayInsertValueAtIndex as anyptr) as fn(cf_mutable_array_t, int, anyptr):void
    call(the_array, idx, value)
}

anyptr g_CFArraySetValueAtIndex = null

pub fn cf_array_set_value_at_index(cf_mutable_array_t the_array, int idx, anyptr value) {
    objc.cached_symbol(&g_CFArraySetValueAtIndex, LIBRARY, 'CFArraySetValueAtIndex')
    var call = (&g_CFArraySetValueAtIndex as anyptr) as fn(cf_mutable_array_t, int, anyptr):void
    call(the_array, idx, value)
}

anyptr g_CFArrayRemoveValueAtIndex = null

pub fn cf_array_remove_value_at_index(cf_mutable_array_t the_array, int idx) {
    objc.cached_symbol(&g_CFArrayRemoveValueAtIndex, LIBRARY, 'CFArrayRemoveValueAtIndex')
    var call = (&g_CFArrayRemoveValueAtIndex as anyptr) as fn(cf_mutable_array_t, int):void
    call(the_array, idx)
}

anyptr g_CFArrayRemoveAllValues = null

pub fn cf_array_remove_all_values(cf_mutable_array_t the_array) {
    objc.cached_symbol(&g_CFArrayRemoveAllValues, LIBRARY, 'CFArrayRemoveAllValues')
    var call = (&g_CFArrayRemoveAllValues as anyptr) as fn(cf_mutable_array_t):void
    call(the_array)
}

anyptr g_CFArrayReplaceValues = null

pub fn cf_array_replace_values(cf_mutable_array_t the_array, cf_range_t range, ptr<anyptr> new_values, int new_count) {
    objc.cached_symbol(&g_CFArrayReplaceValues, LIBRARY, 'CFArrayReplaceValues')
    var call = (&g_CFArrayReplaceValues as anyptr) as fn(cf_mutable_array_t, cf_range_t, ptr<anyptr>, int):void
    call(the_array, range, new_values, new_count)
}

anyptr g_CFArrayExchangeValuesAtIndices = null

pub fn cf_array_exchange_values_at_indices(cf_mutable_array_t the_array, int idx1, int idx2) {
    objc.cached_symbol(&g_CFArrayExchangeValuesAtIndices, LIBRARY, 'CFArrayExchangeValuesAtIndices')
    var call = (&g_CFArrayExchangeValuesAtIndices as anyptr) as fn(cf_mutable_array_t, int, int):void
    call(the_array, idx1, idx2)
}

anyptr g_CFArraySortValues = null

pub fn cf_array_sort_values(cf_mutable_array_t the_array, cf_range_t range, anyptr comparator, anyptr context) {
    objc.cached_symbol(&g_CFArraySortValues, LIBRARY, 'CFArraySortValues')
    var call = (&g_CFArraySortValues as anyptr) as fn(cf_mutable_array_t, cf_range_t, anyptr, anyptr):void
    call(the_array, range, comparator, context)
}

anyptr g_CFArrayAppendArray = null

pub fn cf_array_append_array(cf_mutable_array_t the_array, cf_array_t other_array, cf_range_t other_range) {
    objc.cached_symbol(&g_CFArrayAppendArray, LIBRARY, 'CFArrayAppendArray')
    var call = (&g_CFArrayAppendArray as anyptr) as fn(cf_mutable_array_t, cf_array_t, cf_range_t):void
    call(the_array, other_array, other_range)
}

anyptr g_kCFTypeBagCallBacks = null

pub fn cf_type_bag_call_backs():cf_bag_call_backs_t {
    return *(objc.cached_symbol(&g_kCFTypeBagCallBacks, LIBRARY, 'kCFTypeBagCallBacks') as ptr<cf_bag_call_backs_t>)
}

anyptr g_kCFCopyStringBagCallBacks = null

pub fn cf_copy_string_bag_call_backs():cf_bag_call_backs_t {
    return *(objc.cached_symbol(&g_kCFCopyStringBagCallBacks, LIBRARY, 'kCFCopyStringBagCallBacks') as ptr<cf_bag_call_backs_t>)
}

anyptr g_CFBagGetTypeID = null

pub fn cf_bag_get_type_id():u64 {
    objc.cached_symbol(&g_CFBagGetTypeID, LIBRARY, 'CFBagGetTypeID')
    var call = (&g_CFBagGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFBagCreate = null

pub fn cf_bag_create(cf_allocator_t allocator, ptr<anyptr> values, int num_values, ptr<cf_bag_call_backs_t> call_backs):cf_bag_t {
    objc.cached_symbol(&g_CFBagCreate, LIBRARY, 'CFBagCreate')
    var call = (&g_CFBagCreate as anyptr) as fn(cf_allocator_t, ptr<anyptr>, int, ptr<cf_bag_call_backs_t>):cf_bag_t
    return call(allocator, values, num_values, call_backs)
}

anyptr g_CFBagCreateCopy = null

pub fn cf_bag_create_copy(cf_allocator_t allocator, cf_bag_t the_bag):cf_bag_t {
    objc.cached_symbol(&g_CFBagCreateCopy, LIBRARY, 'CFBagCreateCopy')
    var call = (&g_CFBagCreateCopy as anyptr) as fn(cf_allocator_t, cf_bag_t):cf_bag_t
    return call(allocator, the_bag)
}

anyptr g_CFBagCreateMutable = null

pub fn cf_bag_create_mutable(cf_allocator_t allocator, int capacity, ptr<cf_bag_call_backs_t> call_backs):cf_mutable_bag_t {
    objc.cached_symbol(&g_CFBagCreateMutable, LIBRARY, 'CFBagCreateMutable')
    var call = (&g_CFBagCreateMutable as anyptr) as fn(cf_allocator_t, int, ptr<cf_bag_call_backs_t>):cf_mutable_bag_t
    return call(allocator, capacity, call_backs)
}

anyptr g_CFBagCreateMutableCopy = null

pub fn cf_bag_create_mutable_copy(cf_allocator_t allocator, int capacity, cf_bag_t the_bag):cf_mutable_bag_t {
    objc.cached_symbol(&g_CFBagCreateMutableCopy, LIBRARY, 'CFBagCreateMutableCopy')
    var call = (&g_CFBagCreateMutableCopy as anyptr) as fn(cf_allocator_t, int, cf_bag_t):cf_mutable_bag_t
    return call(allocator, capacity, the_bag)
}

anyptr g_CFBagGetCount = null

pub fn cf_bag_get_count(cf_bag_t the_bag):int {
    objc.cached_symbol(&g_CFBagGetCount, LIBRARY, 'CFBagGetCount')
    var call = (&g_CFBagGetCount as anyptr) as fn(cf_bag_t):int
    return call(the_bag)
}

anyptr g_CFBagGetCountOfValue = null

pub fn cf_bag_get_count_of_value(cf_bag_t the_bag, anyptr value):int {
    objc.cached_symbol(&g_CFBagGetCountOfValue, LIBRARY, 'CFBagGetCountOfValue')
    var call = (&g_CFBagGetCountOfValue as anyptr) as fn(cf_bag_t, anyptr):int
    return call(the_bag, value)
}

anyptr g_CFBagContainsValue = null

pub fn cf_bag_contains_value(cf_bag_t the_bag, anyptr value):bool {
    objc.cached_symbol(&g_CFBagContainsValue, LIBRARY, 'CFBagContainsValue')
    var call = (&g_CFBagContainsValue as anyptr) as fn(cf_bag_t, anyptr):bool
    return call(the_bag, value)
}

anyptr g_CFBagGetValue = null

pub fn cf_bag_get_value(cf_bag_t the_bag, anyptr value):anyptr {
    objc.cached_symbol(&g_CFBagGetValue, LIBRARY, 'CFBagGetValue')
    var call = (&g_CFBagGetValue as anyptr) as fn(cf_bag_t, anyptr):anyptr
    return call(the_bag, value)
}

anyptr g_CFBagGetValueIfPresent = null

pub fn cf_bag_get_value_if_present(cf_bag_t the_bag, anyptr candidate, ptr<anyptr> value):bool {
    objc.cached_symbol(&g_CFBagGetValueIfPresent, LIBRARY, 'CFBagGetValueIfPresent')
    var call = (&g_CFBagGetValueIfPresent as anyptr) as fn(cf_bag_t, anyptr, ptr<anyptr>):bool
    return call(the_bag, candidate, value)
}

anyptr g_CFBagGetValues = null

pub fn cf_bag_get_values(cf_bag_t the_bag, ptr<anyptr> values) {
    objc.cached_symbol(&g_CFBagGetValues, LIBRARY, 'CFBagGetValues')
    var call = (&g_CFBagGetValues as anyptr) as fn(cf_bag_t, ptr<anyptr>):void
    call(the_bag, values)
}

anyptr g_CFBagApplyFunction = null

pub fn cf_bag_apply_function(cf_bag_t the_bag, anyptr applier, anyptr context) {
    objc.cached_symbol(&g_CFBagApplyFunction, LIBRARY, 'CFBagApplyFunction')
    var call = (&g_CFBagApplyFunction as anyptr) as fn(cf_bag_t, anyptr, anyptr):void
    call(the_bag, applier, context)
}

anyptr g_CFBagAddValue = null

pub fn cf_bag_add_value(cf_mutable_bag_t the_bag, anyptr value) {
    objc.cached_symbol(&g_CFBagAddValue, LIBRARY, 'CFBagAddValue')
    var call = (&g_CFBagAddValue as anyptr) as fn(cf_mutable_bag_t, anyptr):void
    call(the_bag, value)
}

anyptr g_CFBagReplaceValue = null

pub fn cf_bag_replace_value(cf_mutable_bag_t the_bag, anyptr value) {
    objc.cached_symbol(&g_CFBagReplaceValue, LIBRARY, 'CFBagReplaceValue')
    var call = (&g_CFBagReplaceValue as anyptr) as fn(cf_mutable_bag_t, anyptr):void
    call(the_bag, value)
}

anyptr g_CFBagSetValue = null

pub fn cf_bag_set_value(cf_mutable_bag_t the_bag, anyptr value) {
    objc.cached_symbol(&g_CFBagSetValue, LIBRARY, 'CFBagSetValue')
    var call = (&g_CFBagSetValue as anyptr) as fn(cf_mutable_bag_t, anyptr):void
    call(the_bag, value)
}

anyptr g_CFBagRemoveValue = null

pub fn cf_bag_remove_value(cf_mutable_bag_t the_bag, anyptr value) {
    objc.cached_symbol(&g_CFBagRemoveValue, LIBRARY, 'CFBagRemoveValue')
    var call = (&g_CFBagRemoveValue as anyptr) as fn(cf_mutable_bag_t, anyptr):void
    call(the_bag, value)
}

anyptr g_CFBagRemoveAllValues = null

pub fn cf_bag_remove_all_values(cf_mutable_bag_t the_bag) {
    objc.cached_symbol(&g_CFBagRemoveAllValues, LIBRARY, 'CFBagRemoveAllValues')
    var call = (&g_CFBagRemoveAllValues as anyptr) as fn(cf_mutable_bag_t):void
    call(the_bag)
}

anyptr g_kCFStringBinaryHeapCallBacks = null

pub fn cf_string_binary_heap_call_backs():cf_binary_heap_call_backs_t {
    return *(objc.cached_symbol(&g_kCFStringBinaryHeapCallBacks, LIBRARY, 'kCFStringBinaryHeapCallBacks') as ptr<cf_binary_heap_call_backs_t>)
}

anyptr g_CFBinaryHeapGetTypeID = null

pub fn cf_binary_heap_get_type_id():u64 {
    objc.cached_symbol(&g_CFBinaryHeapGetTypeID, LIBRARY, 'CFBinaryHeapGetTypeID')
    var call = (&g_CFBinaryHeapGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFBinaryHeapCreate = null

pub fn cf_binary_heap_create(cf_allocator_t allocator, int capacity, ptr<cf_binary_heap_call_backs_t> call_backs, ptr<cf_binary_heap_compare_context_t> compare_context):cf_binary_heap_t {
    objc.cached_symbol(&g_CFBinaryHeapCreate, LIBRARY, 'CFBinaryHeapCreate')
    var call = (&g_CFBinaryHeapCreate as anyptr) as fn(cf_allocator_t, int, ptr<cf_binary_heap_call_backs_t>, ptr<cf_binary_heap_compare_context_t>):cf_binary_heap_t
    return call(allocator, capacity, call_backs, compare_context)
}

anyptr g_CFBinaryHeapCreateCopy = null

pub fn cf_binary_heap_create_copy(cf_allocator_t allocator, int capacity, cf_binary_heap_t heap):cf_binary_heap_t {
    objc.cached_symbol(&g_CFBinaryHeapCreateCopy, LIBRARY, 'CFBinaryHeapCreateCopy')
    var call = (&g_CFBinaryHeapCreateCopy as anyptr) as fn(cf_allocator_t, int, cf_binary_heap_t):cf_binary_heap_t
    return call(allocator, capacity, heap)
}

anyptr g_CFBinaryHeapGetCount = null

pub fn cf_binary_heap_get_count(cf_binary_heap_t heap):int {
    objc.cached_symbol(&g_CFBinaryHeapGetCount, LIBRARY, 'CFBinaryHeapGetCount')
    var call = (&g_CFBinaryHeapGetCount as anyptr) as fn(cf_binary_heap_t):int
    return call(heap)
}

anyptr g_CFBinaryHeapGetCountOfValue = null

pub fn cf_binary_heap_get_count_of_value(cf_binary_heap_t heap, anyptr value):int {
    objc.cached_symbol(&g_CFBinaryHeapGetCountOfValue, LIBRARY, 'CFBinaryHeapGetCountOfValue')
    var call = (&g_CFBinaryHeapGetCountOfValue as anyptr) as fn(cf_binary_heap_t, anyptr):int
    return call(heap, value)
}

anyptr g_CFBinaryHeapContainsValue = null

pub fn cf_binary_heap_contains_value(cf_binary_heap_t heap, anyptr value):bool {
    objc.cached_symbol(&g_CFBinaryHeapContainsValue, LIBRARY, 'CFBinaryHeapContainsValue')
    var call = (&g_CFBinaryHeapContainsValue as anyptr) as fn(cf_binary_heap_t, anyptr):bool
    return call(heap, value)
}

anyptr g_CFBinaryHeapGetMinimum = null

pub fn cf_binary_heap_get_minimum(cf_binary_heap_t heap):anyptr {
    objc.cached_symbol(&g_CFBinaryHeapGetMinimum, LIBRARY, 'CFBinaryHeapGetMinimum')
    var call = (&g_CFBinaryHeapGetMinimum as anyptr) as fn(cf_binary_heap_t):anyptr
    return call(heap)
}

anyptr g_CFBinaryHeapGetMinimumIfPresent = null

pub fn cf_binary_heap_get_minimum_if_present(cf_binary_heap_t heap, ptr<anyptr> value):bool {
    objc.cached_symbol(&g_CFBinaryHeapGetMinimumIfPresent, LIBRARY, 'CFBinaryHeapGetMinimumIfPresent')
    var call = (&g_CFBinaryHeapGetMinimumIfPresent as anyptr) as fn(cf_binary_heap_t, ptr<anyptr>):bool
    return call(heap, value)
}

anyptr g_CFBinaryHeapGetValues = null

pub fn cf_binary_heap_get_values(cf_binary_heap_t heap, ptr<anyptr> values) {
    objc.cached_symbol(&g_CFBinaryHeapGetValues, LIBRARY, 'CFBinaryHeapGetValues')
    var call = (&g_CFBinaryHeapGetValues as anyptr) as fn(cf_binary_heap_t, ptr<anyptr>):void
    call(heap, values)
}

anyptr g_CFBinaryHeapApplyFunction = null

pub fn cf_binary_heap_apply_function(cf_binary_heap_t heap, anyptr applier, anyptr context) {
    objc.cached_symbol(&g_CFBinaryHeapApplyFunction, LIBRARY, 'CFBinaryHeapApplyFunction')
    var call = (&g_CFBinaryHeapApplyFunction as anyptr) as fn(cf_binary_heap_t, anyptr, anyptr):void
    call(heap, applier, context)
}

anyptr g_CFBinaryHeapAddValue = null

pub fn cf_binary_heap_add_value(cf_binary_heap_t heap, anyptr value) {
    objc.cached_symbol(&g_CFBinaryHeapAddValue, LIBRARY, 'CFBinaryHeapAddValue')
    var call = (&g_CFBinaryHeapAddValue as anyptr) as fn(cf_binary_heap_t, anyptr):void
    call(heap, value)
}

anyptr g_CFBinaryHeapRemoveMinimumValue = null

pub fn cf_binary_heap_remove_minimum_value(cf_binary_heap_t heap) {
    objc.cached_symbol(&g_CFBinaryHeapRemoveMinimumValue, LIBRARY, 'CFBinaryHeapRemoveMinimumValue')
    var call = (&g_CFBinaryHeapRemoveMinimumValue as anyptr) as fn(cf_binary_heap_t):void
    call(heap)
}

anyptr g_CFBinaryHeapRemoveAllValues = null

pub fn cf_binary_heap_remove_all_values(cf_binary_heap_t heap) {
    objc.cached_symbol(&g_CFBinaryHeapRemoveAllValues, LIBRARY, 'CFBinaryHeapRemoveAllValues')
    var call = (&g_CFBinaryHeapRemoveAllValues as anyptr) as fn(cf_binary_heap_t):void
    call(heap)
}

anyptr g_CFBitVectorGetTypeID = null

pub fn cf_bit_vector_get_type_id():u64 {
    objc.cached_symbol(&g_CFBitVectorGetTypeID, LIBRARY, 'CFBitVectorGetTypeID')
    var call = (&g_CFBitVectorGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFBitVectorCreate = null

pub fn cf_bit_vector_create(cf_allocator_t allocator, ptr<u8> bytes, int num_bits):cf_bit_vector_t {
    objc.cached_symbol(&g_CFBitVectorCreate, LIBRARY, 'CFBitVectorCreate')
    var call = (&g_CFBitVectorCreate as anyptr) as fn(cf_allocator_t, ptr<u8>, int):cf_bit_vector_t
    return call(allocator, bytes, num_bits)
}

anyptr g_CFBitVectorCreateCopy = null

pub fn cf_bit_vector_create_copy(cf_allocator_t allocator, cf_bit_vector_t bv):cf_bit_vector_t {
    objc.cached_symbol(&g_CFBitVectorCreateCopy, LIBRARY, 'CFBitVectorCreateCopy')
    var call = (&g_CFBitVectorCreateCopy as anyptr) as fn(cf_allocator_t, cf_bit_vector_t):cf_bit_vector_t
    return call(allocator, bv)
}

anyptr g_CFBitVectorCreateMutable = null

pub fn cf_bit_vector_create_mutable(cf_allocator_t allocator, int capacity):cf_mutable_bit_vector_t {
    objc.cached_symbol(&g_CFBitVectorCreateMutable, LIBRARY, 'CFBitVectorCreateMutable')
    var call = (&g_CFBitVectorCreateMutable as anyptr) as fn(cf_allocator_t, int):cf_mutable_bit_vector_t
    return call(allocator, capacity)
}

anyptr g_CFBitVectorCreateMutableCopy = null

pub fn cf_bit_vector_create_mutable_copy(cf_allocator_t allocator, int capacity, cf_bit_vector_t bv):cf_mutable_bit_vector_t {
    objc.cached_symbol(&g_CFBitVectorCreateMutableCopy, LIBRARY, 'CFBitVectorCreateMutableCopy')
    var call = (&g_CFBitVectorCreateMutableCopy as anyptr) as fn(cf_allocator_t, int, cf_bit_vector_t):cf_mutable_bit_vector_t
    return call(allocator, capacity, bv)
}

anyptr g_CFBitVectorGetCount = null

pub fn cf_bit_vector_get_count(cf_bit_vector_t bv):int {
    objc.cached_symbol(&g_CFBitVectorGetCount, LIBRARY, 'CFBitVectorGetCount')
    var call = (&g_CFBitVectorGetCount as anyptr) as fn(cf_bit_vector_t):int
    return call(bv)
}

anyptr g_CFBitVectorGetCountOfBit = null

pub fn cf_bit_vector_get_count_of_bit(cf_bit_vector_t bv, cf_range_t range, u32 value):int {
    objc.cached_symbol(&g_CFBitVectorGetCountOfBit, LIBRARY, 'CFBitVectorGetCountOfBit')
    var call = (&g_CFBitVectorGetCountOfBit as anyptr) as fn(cf_bit_vector_t, cf_range_t, u32):int
    return call(bv, range, value)
}

anyptr g_CFBitVectorContainsBit = null

pub fn cf_bit_vector_contains_bit(cf_bit_vector_t bv, cf_range_t range, u32 value):bool {
    objc.cached_symbol(&g_CFBitVectorContainsBit, LIBRARY, 'CFBitVectorContainsBit')
    var call = (&g_CFBitVectorContainsBit as anyptr) as fn(cf_bit_vector_t, cf_range_t, u32):bool
    return call(bv, range, value)
}

anyptr g_CFBitVectorGetBitAtIndex = null

pub fn cf_bit_vector_get_bit_at_index(cf_bit_vector_t bv, int idx):u32 {
    objc.cached_symbol(&g_CFBitVectorGetBitAtIndex, LIBRARY, 'CFBitVectorGetBitAtIndex')
    var call = (&g_CFBitVectorGetBitAtIndex as anyptr) as fn(cf_bit_vector_t, int):u32
    return call(bv, idx)
}

anyptr g_CFBitVectorGetBits = null

pub fn cf_bit_vector_get_bits(cf_bit_vector_t bv, cf_range_t range, ptr<u8> bytes) {
    objc.cached_symbol(&g_CFBitVectorGetBits, LIBRARY, 'CFBitVectorGetBits')
    var call = (&g_CFBitVectorGetBits as anyptr) as fn(cf_bit_vector_t, cf_range_t, ptr<u8>):void
    call(bv, range, bytes)
}

anyptr g_CFBitVectorGetFirstIndexOfBit = null

pub fn cf_bit_vector_get_first_index_of_bit(cf_bit_vector_t bv, cf_range_t range, u32 value):int {
    objc.cached_symbol(&g_CFBitVectorGetFirstIndexOfBit, LIBRARY, 'CFBitVectorGetFirstIndexOfBit')
    var call = (&g_CFBitVectorGetFirstIndexOfBit as anyptr) as fn(cf_bit_vector_t, cf_range_t, u32):int
    return call(bv, range, value)
}

anyptr g_CFBitVectorGetLastIndexOfBit = null

pub fn cf_bit_vector_get_last_index_of_bit(cf_bit_vector_t bv, cf_range_t range, u32 value):int {
    objc.cached_symbol(&g_CFBitVectorGetLastIndexOfBit, LIBRARY, 'CFBitVectorGetLastIndexOfBit')
    var call = (&g_CFBitVectorGetLastIndexOfBit as anyptr) as fn(cf_bit_vector_t, cf_range_t, u32):int
    return call(bv, range, value)
}

anyptr g_CFBitVectorSetCount = null

pub fn cf_bit_vector_set_count(cf_mutable_bit_vector_t bv, int count) {
    objc.cached_symbol(&g_CFBitVectorSetCount, LIBRARY, 'CFBitVectorSetCount')
    var call = (&g_CFBitVectorSetCount as anyptr) as fn(cf_mutable_bit_vector_t, int):void
    call(bv, count)
}

anyptr g_CFBitVectorFlipBitAtIndex = null

pub fn cf_bit_vector_flip_bit_at_index(cf_mutable_bit_vector_t bv, int idx) {
    objc.cached_symbol(&g_CFBitVectorFlipBitAtIndex, LIBRARY, 'CFBitVectorFlipBitAtIndex')
    var call = (&g_CFBitVectorFlipBitAtIndex as anyptr) as fn(cf_mutable_bit_vector_t, int):void
    call(bv, idx)
}

anyptr g_CFBitVectorFlipBits = null

pub fn cf_bit_vector_flip_bits(cf_mutable_bit_vector_t bv, cf_range_t range) {
    objc.cached_symbol(&g_CFBitVectorFlipBits, LIBRARY, 'CFBitVectorFlipBits')
    var call = (&g_CFBitVectorFlipBits as anyptr) as fn(cf_mutable_bit_vector_t, cf_range_t):void
    call(bv, range)
}

anyptr g_CFBitVectorSetBitAtIndex = null

pub fn cf_bit_vector_set_bit_at_index(cf_mutable_bit_vector_t bv, int idx, u32 value) {
    objc.cached_symbol(&g_CFBitVectorSetBitAtIndex, LIBRARY, 'CFBitVectorSetBitAtIndex')
    var call = (&g_CFBitVectorSetBitAtIndex as anyptr) as fn(cf_mutable_bit_vector_t, int, u32):void
    call(bv, idx, value)
}

anyptr g_CFBitVectorSetBits = null

pub fn cf_bit_vector_set_bits(cf_mutable_bit_vector_t bv, cf_range_t range, u32 value) {
    objc.cached_symbol(&g_CFBitVectorSetBits, LIBRARY, 'CFBitVectorSetBits')
    var call = (&g_CFBitVectorSetBits as anyptr) as fn(cf_mutable_bit_vector_t, cf_range_t, u32):void
    call(bv, range, value)
}

anyptr g_CFBitVectorSetAllBits = null

pub fn cf_bit_vector_set_all_bits(cf_mutable_bit_vector_t bv, u32 value) {
    objc.cached_symbol(&g_CFBitVectorSetAllBits, LIBRARY, 'CFBitVectorSetAllBits')
    var call = (&g_CFBitVectorSetAllBits as anyptr) as fn(cf_mutable_bit_vector_t, u32):void
    call(bv, value)
}

anyptr g_kCFTypeDictionaryKeyCallBacks = null

pub fn cf_type_dictionary_key_call_backs():cf_dictionary_key_call_backs_t {
    return *(objc.cached_symbol(&g_kCFTypeDictionaryKeyCallBacks, LIBRARY, 'kCFTypeDictionaryKeyCallBacks') as ptr<cf_dictionary_key_call_backs_t>)
}

anyptr g_kCFCopyStringDictionaryKeyCallBacks = null

pub fn cf_copy_string_dictionary_key_call_backs():cf_dictionary_key_call_backs_t {
    return *(objc.cached_symbol(&g_kCFCopyStringDictionaryKeyCallBacks, LIBRARY, 'kCFCopyStringDictionaryKeyCallBacks') as ptr<cf_dictionary_key_call_backs_t>)
}

anyptr g_kCFTypeDictionaryValueCallBacks = null

pub fn cf_type_dictionary_value_call_backs():cf_dictionary_value_call_backs_t {
    return *(objc.cached_symbol(&g_kCFTypeDictionaryValueCallBacks, LIBRARY, 'kCFTypeDictionaryValueCallBacks') as ptr<cf_dictionary_value_call_backs_t>)
}

anyptr g_CFDictionaryGetTypeID = null

pub fn cf_dictionary_get_type_id():u64 {
    objc.cached_symbol(&g_CFDictionaryGetTypeID, LIBRARY, 'CFDictionaryGetTypeID')
    var call = (&g_CFDictionaryGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFDictionaryCreate = null

pub fn cf_dictionary_create(cf_allocator_t allocator, ptr<anyptr> keys, ptr<anyptr> values, int num_values, ptr<cf_dictionary_key_call_backs_t> key_call_backs, ptr<cf_dictionary_value_call_backs_t> value_call_backs):cf_dictionary_t {
    objc.cached_symbol(&g_CFDictionaryCreate, LIBRARY, 'CFDictionaryCreate')
    var call = (&g_CFDictionaryCreate as anyptr) as fn(cf_allocator_t, ptr<anyptr>, ptr<anyptr>, int, ptr<cf_dictionary_key_call_backs_t>, ptr<cf_dictionary_value_call_backs_t>):cf_dictionary_t
    return call(allocator, keys, values, num_values, key_call_backs, value_call_backs)
}

anyptr g_CFDictionaryCreateCopy = null

pub fn cf_dictionary_create_copy(cf_allocator_t allocator, cf_dictionary_t the_dict):cf_dictionary_t {
    objc.cached_symbol(&g_CFDictionaryCreateCopy, LIBRARY, 'CFDictionaryCreateCopy')
    var call = (&g_CFDictionaryCreateCopy as anyptr) as fn(cf_allocator_t, cf_dictionary_t):cf_dictionary_t
    return call(allocator, the_dict)
}

anyptr g_CFDictionaryCreateMutable = null

pub fn cf_dictionary_create_mutable(cf_allocator_t allocator, int capacity, ptr<cf_dictionary_key_call_backs_t> key_call_backs, ptr<cf_dictionary_value_call_backs_t> value_call_backs):cf_mutable_dictionary_t {
    objc.cached_symbol(&g_CFDictionaryCreateMutable, LIBRARY, 'CFDictionaryCreateMutable')
    var call = (&g_CFDictionaryCreateMutable as anyptr) as fn(cf_allocator_t, int, ptr<cf_dictionary_key_call_backs_t>, ptr<cf_dictionary_value_call_backs_t>):cf_mutable_dictionary_t
    return call(allocator, capacity, key_call_backs, value_call_backs)
}

anyptr g_CFDictionaryCreateMutableCopy = null

pub fn cf_dictionary_create_mutable_copy(cf_allocator_t allocator, int capacity, cf_dictionary_t the_dict):cf_mutable_dictionary_t {
    objc.cached_symbol(&g_CFDictionaryCreateMutableCopy, LIBRARY, 'CFDictionaryCreateMutableCopy')
    var call = (&g_CFDictionaryCreateMutableCopy as anyptr) as fn(cf_allocator_t, int, cf_dictionary_t):cf_mutable_dictionary_t
    return call(allocator, capacity, the_dict)
}

anyptr g_CFDictionaryGetCount = null

pub fn cf_dictionary_get_count(cf_dictionary_t the_dict):int {
    objc.cached_symbol(&g_CFDictionaryGetCount, LIBRARY, 'CFDictionaryGetCount')
    var call = (&g_CFDictionaryGetCount as anyptr) as fn(cf_dictionary_t):int
    return call(the_dict)
}

anyptr g_CFDictionaryGetCountOfKey = null

pub fn cf_dictionary_get_count_of_key(cf_dictionary_t the_dict, anyptr key):int {
    objc.cached_symbol(&g_CFDictionaryGetCountOfKey, LIBRARY, 'CFDictionaryGetCountOfKey')
    var call = (&g_CFDictionaryGetCountOfKey as anyptr) as fn(cf_dictionary_t, anyptr):int
    return call(the_dict, key)
}

anyptr g_CFDictionaryGetCountOfValue = null

pub fn cf_dictionary_get_count_of_value(cf_dictionary_t the_dict, anyptr value):int {
    objc.cached_symbol(&g_CFDictionaryGetCountOfValue, LIBRARY, 'CFDictionaryGetCountOfValue')
    var call = (&g_CFDictionaryGetCountOfValue as anyptr) as fn(cf_dictionary_t, anyptr):int
    return call(the_dict, value)
}

anyptr g_CFDictionaryContainsKey = null

pub fn cf_dictionary_contains_key(cf_dictionary_t the_dict, anyptr key):bool {
    objc.cached_symbol(&g_CFDictionaryContainsKey, LIBRARY, 'CFDictionaryContainsKey')
    var call = (&g_CFDictionaryContainsKey as anyptr) as fn(cf_dictionary_t, anyptr):bool
    return call(the_dict, key)
}

anyptr g_CFDictionaryContainsValue = null

pub fn cf_dictionary_contains_value(cf_dictionary_t the_dict, anyptr value):bool {
    objc.cached_symbol(&g_CFDictionaryContainsValue, LIBRARY, 'CFDictionaryContainsValue')
    var call = (&g_CFDictionaryContainsValue as anyptr) as fn(cf_dictionary_t, anyptr):bool
    return call(the_dict, value)
}

anyptr g_CFDictionaryGetValue = null

pub fn cf_dictionary_get_value(cf_dictionary_t the_dict, anyptr key):anyptr {
    objc.cached_symbol(&g_CFDictionaryGetValue, LIBRARY, 'CFDictionaryGetValue')
    var call = (&g_CFDictionaryGetValue as anyptr) as fn(cf_dictionary_t, anyptr):anyptr
    return call(the_dict, key)
}

anyptr g_CFDictionaryGetValueIfPresent = null

pub fn cf_dictionary_get_value_if_present(cf_dictionary_t the_dict, anyptr key, ptr<anyptr> value):bool {
    objc.cached_symbol(&g_CFDictionaryGetValueIfPresent, LIBRARY, 'CFDictionaryGetValueIfPresent')
    var call = (&g_CFDictionaryGetValueIfPresent as anyptr) as fn(cf_dictionary_t, anyptr, ptr<anyptr>):bool
    return call(the_dict, key, value)
}

anyptr g_CFDictionaryGetKeysAndValues = null

pub fn cf_dictionary_get_keys_and_values(cf_dictionary_t the_dict, ptr<anyptr> keys, ptr<anyptr> values) {
    objc.cached_symbol(&g_CFDictionaryGetKeysAndValues, LIBRARY, 'CFDictionaryGetKeysAndValues')
    var call = (&g_CFDictionaryGetKeysAndValues as anyptr) as fn(cf_dictionary_t, ptr<anyptr>, ptr<anyptr>):void
    call(the_dict, keys, values)
}

anyptr g_CFDictionaryApplyFunction = null

pub fn cf_dictionary_apply_function(cf_dictionary_t the_dict, anyptr applier, anyptr context) {
    objc.cached_symbol(&g_CFDictionaryApplyFunction, LIBRARY, 'CFDictionaryApplyFunction')
    var call = (&g_CFDictionaryApplyFunction as anyptr) as fn(cf_dictionary_t, anyptr, anyptr):void
    call(the_dict, applier, context)
}

anyptr g_CFDictionaryAddValue = null

pub fn cf_dictionary_add_value(cf_mutable_dictionary_t the_dict, anyptr key, anyptr value) {
    objc.cached_symbol(&g_CFDictionaryAddValue, LIBRARY, 'CFDictionaryAddValue')
    var call = (&g_CFDictionaryAddValue as anyptr) as fn(cf_mutable_dictionary_t, anyptr, anyptr):void
    call(the_dict, key, value)
}

anyptr g_CFDictionarySetValue = null

pub fn cf_dictionary_set_value(cf_mutable_dictionary_t the_dict, anyptr key, anyptr value) {
    objc.cached_symbol(&g_CFDictionarySetValue, LIBRARY, 'CFDictionarySetValue')
    var call = (&g_CFDictionarySetValue as anyptr) as fn(cf_mutable_dictionary_t, anyptr, anyptr):void
    call(the_dict, key, value)
}

anyptr g_CFDictionaryReplaceValue = null

pub fn cf_dictionary_replace_value(cf_mutable_dictionary_t the_dict, anyptr key, anyptr value) {
    objc.cached_symbol(&g_CFDictionaryReplaceValue, LIBRARY, 'CFDictionaryReplaceValue')
    var call = (&g_CFDictionaryReplaceValue as anyptr) as fn(cf_mutable_dictionary_t, anyptr, anyptr):void
    call(the_dict, key, value)
}

anyptr g_CFDictionaryRemoveValue = null

pub fn cf_dictionary_remove_value(cf_mutable_dictionary_t the_dict, anyptr key) {
    objc.cached_symbol(&g_CFDictionaryRemoveValue, LIBRARY, 'CFDictionaryRemoveValue')
    var call = (&g_CFDictionaryRemoveValue as anyptr) as fn(cf_mutable_dictionary_t, anyptr):void
    call(the_dict, key)
}

anyptr g_CFDictionaryRemoveAllValues = null

pub fn cf_dictionary_remove_all_values(cf_mutable_dictionary_t the_dict) {
    objc.cached_symbol(&g_CFDictionaryRemoveAllValues, LIBRARY, 'CFDictionaryRemoveAllValues')
    var call = (&g_CFDictionaryRemoveAllValues as anyptr) as fn(cf_mutable_dictionary_t):void
    call(the_dict)
}

anyptr g_CFNotificationCenterGetTypeID = null

pub fn cf_notification_center_get_type_id():u64 {
    objc.cached_symbol(&g_CFNotificationCenterGetTypeID, LIBRARY, 'CFNotificationCenterGetTypeID')
    var call = (&g_CFNotificationCenterGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFNotificationCenterGetLocalCenter = null

pub fn cf_notification_center_get_local_center():cf_notification_center_t {
    objc.cached_symbol(&g_CFNotificationCenterGetLocalCenter, LIBRARY, 'CFNotificationCenterGetLocalCenter')
    var call = (&g_CFNotificationCenterGetLocalCenter as anyptr) as fn():cf_notification_center_t
    return call()
}

anyptr g_CFNotificationCenterGetDistributedCenter = null

pub fn cf_notification_center_get_distributed_center():cf_notification_center_t {
    objc.cached_symbol(&g_CFNotificationCenterGetDistributedCenter, LIBRARY, 'CFNotificationCenterGetDistributedCenter')
    var call = (&g_CFNotificationCenterGetDistributedCenter as anyptr) as fn():cf_notification_center_t
    return call()
}

anyptr g_CFNotificationCenterGetDarwinNotifyCenter = null

pub fn cf_notification_center_get_darwin_notify_center():cf_notification_center_t {
    objc.cached_symbol(&g_CFNotificationCenterGetDarwinNotifyCenter, LIBRARY, 'CFNotificationCenterGetDarwinNotifyCenter')
    var call = (&g_CFNotificationCenterGetDarwinNotifyCenter as anyptr) as fn():cf_notification_center_t
    return call()
}

anyptr g_CFNotificationCenterAddObserver = null

pub fn cf_notification_center_add_observer(cf_notification_center_t center, anyptr observer, anyptr call_back, cf_string_t name, anyptr object, cf_notification_suspension_behavior_t suspension_behavior) {
    objc.cached_symbol(&g_CFNotificationCenterAddObserver, LIBRARY, 'CFNotificationCenterAddObserver')
    var call = (&g_CFNotificationCenterAddObserver as anyptr) as fn(cf_notification_center_t, anyptr, anyptr, cf_string_t, anyptr, cf_notification_suspension_behavior_t):void
    call(center, observer, call_back, name, object, suspension_behavior)
}

anyptr g_CFNotificationCenterRemoveObserver = null

pub fn cf_notification_center_remove_observer(cf_notification_center_t center, anyptr observer, cf_notification_name_t name, anyptr object) {
    objc.cached_symbol(&g_CFNotificationCenterRemoveObserver, LIBRARY, 'CFNotificationCenterRemoveObserver')
    var call = (&g_CFNotificationCenterRemoveObserver as anyptr) as fn(cf_notification_center_t, anyptr, cf_notification_name_t, anyptr):void
    call(center, observer, name, object)
}

anyptr g_CFNotificationCenterRemoveEveryObserver = null

pub fn cf_notification_center_remove_every_observer(cf_notification_center_t center, anyptr observer) {
    objc.cached_symbol(&g_CFNotificationCenterRemoveEveryObserver, LIBRARY, 'CFNotificationCenterRemoveEveryObserver')
    var call = (&g_CFNotificationCenterRemoveEveryObserver as anyptr) as fn(cf_notification_center_t, anyptr):void
    call(center, observer)
}

anyptr g_CFNotificationCenterPostNotification = null

pub fn cf_notification_center_post_notification(cf_notification_center_t center, cf_notification_name_t name, anyptr object, cf_dictionary_t user_info, bool deliver_immediately) {
    objc.cached_symbol(&g_CFNotificationCenterPostNotification, LIBRARY, 'CFNotificationCenterPostNotification')
    var call = (&g_CFNotificationCenterPostNotification as anyptr) as fn(cf_notification_center_t, cf_notification_name_t, anyptr, cf_dictionary_t, bool):void
    call(center, name, object, user_info, deliver_immediately)
}

anyptr g_CFNotificationCenterPostNotificationWithOptions = null

pub fn cf_notification_center_post_notification_with_options(cf_notification_center_t center, cf_notification_name_t name, anyptr object, cf_dictionary_t user_info, u64 options) {
    objc.cached_symbol(&g_CFNotificationCenterPostNotificationWithOptions, LIBRARY, 'CFNotificationCenterPostNotificationWithOptions')
    var call = (&g_CFNotificationCenterPostNotificationWithOptions as anyptr) as fn(cf_notification_center_t, cf_notification_name_t, anyptr, cf_dictionary_t, u64):void
    call(center, name, object, user_info, options)
}

anyptr g_CFLocaleGetTypeID = null

pub fn cf_locale_get_type_id():u64 {
    objc.cached_symbol(&g_CFLocaleGetTypeID, LIBRARY, 'CFLocaleGetTypeID')
    var call = (&g_CFLocaleGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFLocaleGetSystem = null

pub fn cf_locale_get_system():cf_locale_t {
    objc.cached_symbol(&g_CFLocaleGetSystem, LIBRARY, 'CFLocaleGetSystem')
    var call = (&g_CFLocaleGetSystem as anyptr) as fn():cf_locale_t
    return call()
}

anyptr g_CFLocaleCopyCurrent = null

pub fn cf_locale_copy_current():cf_locale_t {
    objc.cached_symbol(&g_CFLocaleCopyCurrent, LIBRARY, 'CFLocaleCopyCurrent')
    var call = (&g_CFLocaleCopyCurrent as anyptr) as fn():cf_locale_t
    return call()
}

anyptr g_CFLocaleCopyAvailableLocaleIdentifiers = null

pub fn cf_locale_copy_available_locale_identifiers():cf_array_t {
    objc.cached_symbol(&g_CFLocaleCopyAvailableLocaleIdentifiers, LIBRARY, 'CFLocaleCopyAvailableLocaleIdentifiers')
    var call = (&g_CFLocaleCopyAvailableLocaleIdentifiers as anyptr) as fn():cf_array_t
    return call()
}

anyptr g_CFLocaleCopyISOLanguageCodes = null

pub fn cf_locale_copy_iso_language_codes():cf_array_t {
    objc.cached_symbol(&g_CFLocaleCopyISOLanguageCodes, LIBRARY, 'CFLocaleCopyISOLanguageCodes')
    var call = (&g_CFLocaleCopyISOLanguageCodes as anyptr) as fn():cf_array_t
    return call()
}

anyptr g_CFLocaleCopyISOCountryCodes = null

pub fn cf_locale_copy_iso_country_codes():cf_array_t {
    objc.cached_symbol(&g_CFLocaleCopyISOCountryCodes, LIBRARY, 'CFLocaleCopyISOCountryCodes')
    var call = (&g_CFLocaleCopyISOCountryCodes as anyptr) as fn():cf_array_t
    return call()
}

anyptr g_CFLocaleCopyISOCurrencyCodes = null

pub fn cf_locale_copy_iso_currency_codes():cf_array_t {
    objc.cached_symbol(&g_CFLocaleCopyISOCurrencyCodes, LIBRARY, 'CFLocaleCopyISOCurrencyCodes')
    var call = (&g_CFLocaleCopyISOCurrencyCodes as anyptr) as fn():cf_array_t
    return call()
}

anyptr g_CFLocaleCopyCommonISOCurrencyCodes = null

pub fn cf_locale_copy_common_iso_currency_codes():cf_array_t {
    objc.cached_symbol(&g_CFLocaleCopyCommonISOCurrencyCodes, LIBRARY, 'CFLocaleCopyCommonISOCurrencyCodes')
    var call = (&g_CFLocaleCopyCommonISOCurrencyCodes as anyptr) as fn():cf_array_t
    return call()
}

anyptr g_CFLocaleCopyPreferredLanguages = null

pub fn cf_locale_copy_preferred_languages():cf_array_t {
    objc.cached_symbol(&g_CFLocaleCopyPreferredLanguages, LIBRARY, 'CFLocaleCopyPreferredLanguages')
    var call = (&g_CFLocaleCopyPreferredLanguages as anyptr) as fn():cf_array_t
    return call()
}

anyptr g_CFLocaleCreateCanonicalLanguageIdentifierFromString = null

pub fn cf_locale_create_canonical_language_identifier_from_string(cf_allocator_t allocator, cf_string_t locale_identifier):cf_locale_identifier_t {
    objc.cached_symbol(&g_CFLocaleCreateCanonicalLanguageIdentifierFromString, LIBRARY, 'CFLocaleCreateCanonicalLanguageIdentifierFromString')
    var call = (&g_CFLocaleCreateCanonicalLanguageIdentifierFromString as anyptr) as fn(cf_allocator_t, cf_string_t):cf_locale_identifier_t
    return call(allocator, locale_identifier)
}

anyptr g_CFLocaleCreateCanonicalLocaleIdentifierFromString = null

pub fn cf_locale_create_canonical_locale_identifier_from_string(cf_allocator_t allocator, cf_string_t locale_identifier):cf_locale_identifier_t {
    objc.cached_symbol(&g_CFLocaleCreateCanonicalLocaleIdentifierFromString, LIBRARY, 'CFLocaleCreateCanonicalLocaleIdentifierFromString')
    var call = (&g_CFLocaleCreateCanonicalLocaleIdentifierFromString as anyptr) as fn(cf_allocator_t, cf_string_t):cf_locale_identifier_t
    return call(allocator, locale_identifier)
}

anyptr g_CFLocaleCreateCanonicalLocaleIdentifierFromScriptManagerCodes = null

pub fn cf_locale_create_canonical_locale_identifier_from_script_manager_codes(cf_allocator_t allocator, i16 lcode, i16 rcode):cf_locale_identifier_t {
    objc.cached_symbol(&g_CFLocaleCreateCanonicalLocaleIdentifierFromScriptManagerCodes, LIBRARY, 'CFLocaleCreateCanonicalLocaleIdentifierFromScriptManagerCodes')
    var call = (&g_CFLocaleCreateCanonicalLocaleIdentifierFromScriptManagerCodes as anyptr) as fn(cf_allocator_t, i16, i16):cf_locale_identifier_t
    return call(allocator, lcode, rcode)
}

anyptr g_CFLocaleCreateLocaleIdentifierFromWindowsLocaleCode = null

pub fn cf_locale_create_locale_identifier_from_windows_locale_code(cf_allocator_t allocator, u32 lcid):cf_locale_identifier_t {
    objc.cached_symbol(&g_CFLocaleCreateLocaleIdentifierFromWindowsLocaleCode, LIBRARY, 'CFLocaleCreateLocaleIdentifierFromWindowsLocaleCode')
    var call = (&g_CFLocaleCreateLocaleIdentifierFromWindowsLocaleCode as anyptr) as fn(cf_allocator_t, u32):cf_locale_identifier_t
    return call(allocator, lcid)
}

anyptr g_CFLocaleGetWindowsLocaleCodeFromLocaleIdentifier = null

pub fn cf_locale_get_windows_locale_code_from_locale_identifier(cf_locale_identifier_t locale_identifier):u32 {
    objc.cached_symbol(&g_CFLocaleGetWindowsLocaleCodeFromLocaleIdentifier, LIBRARY, 'CFLocaleGetWindowsLocaleCodeFromLocaleIdentifier')
    var call = (&g_CFLocaleGetWindowsLocaleCodeFromLocaleIdentifier as anyptr) as fn(cf_locale_identifier_t):u32
    return call(locale_identifier)
}

anyptr g_CFLocaleGetLanguageCharacterDirection = null

pub fn cf_locale_get_language_character_direction(cf_string_t iso_lang_code):cf_locale_language_direction_t {
    objc.cached_symbol(&g_CFLocaleGetLanguageCharacterDirection, LIBRARY, 'CFLocaleGetLanguageCharacterDirection')
    var call = (&g_CFLocaleGetLanguageCharacterDirection as anyptr) as fn(cf_string_t):cf_locale_language_direction_t
    return call(iso_lang_code)
}

anyptr g_CFLocaleGetLanguageLineDirection = null

pub fn cf_locale_get_language_line_direction(cf_string_t iso_lang_code):cf_locale_language_direction_t {
    objc.cached_symbol(&g_CFLocaleGetLanguageLineDirection, LIBRARY, 'CFLocaleGetLanguageLineDirection')
    var call = (&g_CFLocaleGetLanguageLineDirection as anyptr) as fn(cf_string_t):cf_locale_language_direction_t
    return call(iso_lang_code)
}

anyptr g_CFLocaleCreateComponentsFromLocaleIdentifier = null

pub fn cf_locale_create_components_from_locale_identifier(cf_allocator_t allocator, cf_locale_identifier_t locale_id):cf_dictionary_t {
    objc.cached_symbol(&g_CFLocaleCreateComponentsFromLocaleIdentifier, LIBRARY, 'CFLocaleCreateComponentsFromLocaleIdentifier')
    var call = (&g_CFLocaleCreateComponentsFromLocaleIdentifier as anyptr) as fn(cf_allocator_t, cf_locale_identifier_t):cf_dictionary_t
    return call(allocator, locale_id)
}

anyptr g_CFLocaleCreateLocaleIdentifierFromComponents = null

pub fn cf_locale_create_locale_identifier_from_components(cf_allocator_t allocator, cf_dictionary_t dictionary):cf_locale_identifier_t {
    objc.cached_symbol(&g_CFLocaleCreateLocaleIdentifierFromComponents, LIBRARY, 'CFLocaleCreateLocaleIdentifierFromComponents')
    var call = (&g_CFLocaleCreateLocaleIdentifierFromComponents as anyptr) as fn(cf_allocator_t, cf_dictionary_t):cf_locale_identifier_t
    return call(allocator, dictionary)
}

anyptr g_CFLocaleCreate = null

pub fn cf_locale_create(cf_allocator_t allocator, cf_locale_identifier_t locale_identifier):cf_locale_t {
    objc.cached_symbol(&g_CFLocaleCreate, LIBRARY, 'CFLocaleCreate')
    var call = (&g_CFLocaleCreate as anyptr) as fn(cf_allocator_t, cf_locale_identifier_t):cf_locale_t
    return call(allocator, locale_identifier)
}

anyptr g_CFLocaleCreateCopy = null

pub fn cf_locale_create_copy(cf_allocator_t allocator, cf_locale_t locale):cf_locale_t {
    objc.cached_symbol(&g_CFLocaleCreateCopy, LIBRARY, 'CFLocaleCreateCopy')
    var call = (&g_CFLocaleCreateCopy as anyptr) as fn(cf_allocator_t, cf_locale_t):cf_locale_t
    return call(allocator, locale)
}

anyptr g_CFLocaleGetIdentifier = null

pub fn cf_locale_get_identifier(cf_locale_t locale):cf_locale_identifier_t {
    objc.cached_symbol(&g_CFLocaleGetIdentifier, LIBRARY, 'CFLocaleGetIdentifier')
    var call = (&g_CFLocaleGetIdentifier as anyptr) as fn(cf_locale_t):cf_locale_identifier_t
    return call(locale)
}

anyptr g_CFLocaleGetValue = null

pub fn cf_locale_get_value(cf_locale_t locale, cf_locale_key_t key):anyptr {
    objc.cached_symbol(&g_CFLocaleGetValue, LIBRARY, 'CFLocaleGetValue')
    var call = (&g_CFLocaleGetValue as anyptr) as fn(cf_locale_t, cf_locale_key_t):anyptr
    return call(locale, key)
}

anyptr g_CFLocaleCopyDisplayNameForPropertyValue = null

pub fn cf_locale_copy_display_name_for_property_value(cf_locale_t display_locale, cf_locale_key_t key, cf_string_t value):cf_string_t {
    objc.cached_symbol(&g_CFLocaleCopyDisplayNameForPropertyValue, LIBRARY, 'CFLocaleCopyDisplayNameForPropertyValue')
    var call = (&g_CFLocaleCopyDisplayNameForPropertyValue as anyptr) as fn(cf_locale_t, cf_locale_key_t, cf_string_t):cf_string_t
    return call(display_locale, key, value)
}

anyptr g_kCFLocaleCurrentLocaleDidChangeNotification = null

pub fn cf_locale_current_locale_did_change_notification():cf_notification_name_t {
    return *(objc.cached_symbol(&g_kCFLocaleCurrentLocaleDidChangeNotification, LIBRARY, 'kCFLocaleCurrentLocaleDidChangeNotification') as ptr<cf_notification_name_t>)
}

anyptr g_kCFLocaleIdentifier = null

pub fn cf_locale_identifier():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleIdentifier, LIBRARY, 'kCFLocaleIdentifier') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleLanguageCode = null

pub fn cf_locale_language_code():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleLanguageCode, LIBRARY, 'kCFLocaleLanguageCode') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleCountryCode = null

pub fn cf_locale_country_code():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleCountryCode, LIBRARY, 'kCFLocaleCountryCode') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleScriptCode = null

pub fn cf_locale_script_code():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleScriptCode, LIBRARY, 'kCFLocaleScriptCode') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleVariantCode = null

pub fn cf_locale_variant_code():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleVariantCode, LIBRARY, 'kCFLocaleVariantCode') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleExemplarCharacterSet = null

pub fn cf_locale_exemplar_character_set():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleExemplarCharacterSet, LIBRARY, 'kCFLocaleExemplarCharacterSet') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleCalendarIdentifier = null

pub fn cf_locale_calendar_identifier():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleCalendarIdentifier, LIBRARY, 'kCFLocaleCalendarIdentifier') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleCalendar = null

pub fn cf_locale_calendar():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleCalendar, LIBRARY, 'kCFLocaleCalendar') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleCollationIdentifier = null

pub fn cf_locale_collation_identifier():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleCollationIdentifier, LIBRARY, 'kCFLocaleCollationIdentifier') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleUsesMetricSystem = null

pub fn cf_locale_uses_metric_system():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleUsesMetricSystem, LIBRARY, 'kCFLocaleUsesMetricSystem') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleMeasurementSystem = null

pub fn cf_locale_measurement_system():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleMeasurementSystem, LIBRARY, 'kCFLocaleMeasurementSystem') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleDecimalSeparator = null

pub fn cf_locale_decimal_separator():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleDecimalSeparator, LIBRARY, 'kCFLocaleDecimalSeparator') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleGroupingSeparator = null

pub fn cf_locale_grouping_separator():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleGroupingSeparator, LIBRARY, 'kCFLocaleGroupingSeparator') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleCurrencySymbol = null

pub fn cf_locale_currency_symbol():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleCurrencySymbol, LIBRARY, 'kCFLocaleCurrencySymbol') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleCurrencyCode = null

pub fn cf_locale_currency_code():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleCurrencyCode, LIBRARY, 'kCFLocaleCurrencyCode') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleCollatorIdentifier = null

pub fn cf_locale_collator_identifier():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleCollatorIdentifier, LIBRARY, 'kCFLocaleCollatorIdentifier') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleQuotationBeginDelimiterKey = null

pub fn cf_locale_quotation_begin_delimiter_key():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleQuotationBeginDelimiterKey, LIBRARY, 'kCFLocaleQuotationBeginDelimiterKey') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleQuotationEndDelimiterKey = null

pub fn cf_locale_quotation_end_delimiter_key():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleQuotationEndDelimiterKey, LIBRARY, 'kCFLocaleQuotationEndDelimiterKey') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleAlternateQuotationBeginDelimiterKey = null

pub fn cf_locale_alternate_quotation_begin_delimiter_key():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleAlternateQuotationBeginDelimiterKey, LIBRARY, 'kCFLocaleAlternateQuotationBeginDelimiterKey') as ptr<cf_locale_key_t>)
}

anyptr g_kCFLocaleAlternateQuotationEndDelimiterKey = null

pub fn cf_locale_alternate_quotation_end_delimiter_key():cf_locale_key_t {
    return *(objc.cached_symbol(&g_kCFLocaleAlternateQuotationEndDelimiterKey, LIBRARY, 'kCFLocaleAlternateQuotationEndDelimiterKey') as ptr<cf_locale_key_t>)
}

anyptr g_kCFGregorianCalendar = null

pub fn cf_gregorian_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFGregorianCalendar, LIBRARY, 'kCFGregorianCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFBuddhistCalendar = null

pub fn cf_buddhist_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFBuddhistCalendar, LIBRARY, 'kCFBuddhistCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFChineseCalendar = null

pub fn cf_chinese_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFChineseCalendar, LIBRARY, 'kCFChineseCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFHebrewCalendar = null

pub fn cf_hebrew_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFHebrewCalendar, LIBRARY, 'kCFHebrewCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFIslamicCalendar = null

pub fn cf_islamic_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFIslamicCalendar, LIBRARY, 'kCFIslamicCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFIslamicCivilCalendar = null

pub fn cf_islamic_civil_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFIslamicCivilCalendar, LIBRARY, 'kCFIslamicCivilCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFJapaneseCalendar = null

pub fn cf_japanese_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFJapaneseCalendar, LIBRARY, 'kCFJapaneseCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFRepublicOfChinaCalendar = null

pub fn cf_republic_of_china_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFRepublicOfChinaCalendar, LIBRARY, 'kCFRepublicOfChinaCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFPersianCalendar = null

pub fn cf_persian_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFPersianCalendar, LIBRARY, 'kCFPersianCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFIndianCalendar = null

pub fn cf_indian_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFIndianCalendar, LIBRARY, 'kCFIndianCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFISO8601Calendar = null

pub fn cf_iso8601_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFISO8601Calendar, LIBRARY, 'kCFISO8601Calendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFIslamicTabularCalendar = null

pub fn cf_islamic_tabular_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFIslamicTabularCalendar, LIBRARY, 'kCFIslamicTabularCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFIslamicUmmAlQuraCalendar = null

pub fn cf_islamic_umm_al_qura_calendar():cf_calendar_identifier_t {
    return *(objc.cached_symbol(&g_kCFIslamicUmmAlQuraCalendar, LIBRARY, 'kCFIslamicUmmAlQuraCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFBanglaCalendar = null

pub fn cf_bangla_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFBanglaCalendar, LIBRARY, 'kCFBanglaCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFGujaratiCalendar = null

pub fn cf_gujarati_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFGujaratiCalendar, LIBRARY, 'kCFGujaratiCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFKannadaCalendar = null

pub fn cf_kannada_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFKannadaCalendar, LIBRARY, 'kCFKannadaCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFMalayalamCalendar = null

pub fn cf_malayalam_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFMalayalamCalendar, LIBRARY, 'kCFMalayalamCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFMarathiCalendar = null

pub fn cf_marathi_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFMarathiCalendar, LIBRARY, 'kCFMarathiCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFOdiaCalendar = null

pub fn cf_odia_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFOdiaCalendar, LIBRARY, 'kCFOdiaCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFTamilCalendar = null

pub fn cf_tamil_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFTamilCalendar, LIBRARY, 'kCFTamilCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFTeluguCalendar = null

pub fn cf_telugu_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFTeluguCalendar, LIBRARY, 'kCFTeluguCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFVikramCalendar = null

pub fn cf_vikram_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFVikramCalendar, LIBRARY, 'kCFVikramCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFDangiCalendar = null

pub fn cf_dangi_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFDangiCalendar, LIBRARY, 'kCFDangiCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_kCFVietnameseCalendar = null

pub fn cf_vietnamese_calendar():cf_calendar_identifier_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFVietnameseCalendar, LIBRARY, 'kCFVietnameseCalendar') as ptr<cf_calendar_identifier_t>)
}

anyptr g_CFAbsoluteTimeGetCurrent = null

pub fn cf_absolute_time_get_current():f64 {
    objc.cached_symbol(&g_CFAbsoluteTimeGetCurrent, LIBRARY, 'CFAbsoluteTimeGetCurrent')
    var call = (&g_CFAbsoluteTimeGetCurrent as anyptr) as fn():f64
    return call()
}

anyptr g_kCFAbsoluteTimeIntervalSince1970 = null

pub fn cf_absolute_time_interval_since1970():f64 {
    return *(objc.cached_symbol(&g_kCFAbsoluteTimeIntervalSince1970, LIBRARY, 'kCFAbsoluteTimeIntervalSince1970') as ptr<f64>)
}

anyptr g_kCFAbsoluteTimeIntervalSince1904 = null

pub fn cf_absolute_time_interval_since1904():f64 {
    return *(objc.cached_symbol(&g_kCFAbsoluteTimeIntervalSince1904, LIBRARY, 'kCFAbsoluteTimeIntervalSince1904') as ptr<f64>)
}

anyptr g_CFDateGetTypeID = null

pub fn cf_date_get_type_id():u64 {
    objc.cached_symbol(&g_CFDateGetTypeID, LIBRARY, 'CFDateGetTypeID')
    var call = (&g_CFDateGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFDateCreate = null

pub fn cf_date_create(cf_allocator_t allocator, f64 at):cf_date_t {
    objc.cached_symbol(&g_CFDateCreate, LIBRARY, 'CFDateCreate')
    var call = (&g_CFDateCreate as anyptr) as fn(cf_allocator_t, f64):cf_date_t
    return call(allocator, at)
}

anyptr g_CFDateGetAbsoluteTime = null

pub fn cf_date_get_absolute_time(cf_date_t the_date):f64 {
    objc.cached_symbol(&g_CFDateGetAbsoluteTime, LIBRARY, 'CFDateGetAbsoluteTime')
    var call = (&g_CFDateGetAbsoluteTime as anyptr) as fn(cf_date_t):f64
    return call(the_date)
}

anyptr g_CFDateGetTimeIntervalSinceDate = null

pub fn cf_date_get_time_interval_since_date(cf_date_t the_date, cf_date_t other_date):f64 {
    objc.cached_symbol(&g_CFDateGetTimeIntervalSinceDate, LIBRARY, 'CFDateGetTimeIntervalSinceDate')
    var call = (&g_CFDateGetTimeIntervalSinceDate as anyptr) as fn(cf_date_t, cf_date_t):f64
    return call(the_date, other_date)
}

anyptr g_CFDateCompare = null

pub fn cf_date_compare(cf_date_t the_date, cf_date_t other_date, anyptr context):cf_comparison_result_t {
    objc.cached_symbol(&g_CFDateCompare, LIBRARY, 'CFDateCompare')
    var call = (&g_CFDateCompare as anyptr) as fn(cf_date_t, cf_date_t, anyptr):cf_comparison_result_t
    return call(the_date, other_date, context)
}

anyptr g_CFDataGetTypeID = null

pub fn cf_data_get_type_id():u64 {
    objc.cached_symbol(&g_CFDataGetTypeID, LIBRARY, 'CFDataGetTypeID')
    var call = (&g_CFDataGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFDataCreate = null

pub fn cf_data_create(cf_allocator_t allocator, ptr<u8> bytes, int length):cf_data_t {
    objc.cached_symbol(&g_CFDataCreate, LIBRARY, 'CFDataCreate')
    var call = (&g_CFDataCreate as anyptr) as fn(cf_allocator_t, ptr<u8>, int):cf_data_t
    return call(allocator, bytes, length)
}

anyptr g_CFDataCreateWithBytesNoCopy = null

pub fn cf_data_create_with_bytes_no_copy(cf_allocator_t allocator, ptr<u8> bytes, int length, cf_allocator_t bytes_deallocator):cf_data_t {
    objc.cached_symbol(&g_CFDataCreateWithBytesNoCopy, LIBRARY, 'CFDataCreateWithBytesNoCopy')
    var call = (&g_CFDataCreateWithBytesNoCopy as anyptr) as fn(cf_allocator_t, ptr<u8>, int, cf_allocator_t):cf_data_t
    return call(allocator, bytes, length, bytes_deallocator)
}

anyptr g_CFDataCreateCopy = null

pub fn cf_data_create_copy(cf_allocator_t allocator, cf_data_t the_data):cf_data_t {
    objc.cached_symbol(&g_CFDataCreateCopy, LIBRARY, 'CFDataCreateCopy')
    var call = (&g_CFDataCreateCopy as anyptr) as fn(cf_allocator_t, cf_data_t):cf_data_t
    return call(allocator, the_data)
}

anyptr g_CFDataCreateMutable = null

pub fn cf_data_create_mutable(cf_allocator_t allocator, int capacity):cf_mutable_data_t {
    objc.cached_symbol(&g_CFDataCreateMutable, LIBRARY, 'CFDataCreateMutable')
    var call = (&g_CFDataCreateMutable as anyptr) as fn(cf_allocator_t, int):cf_mutable_data_t
    return call(allocator, capacity)
}

anyptr g_CFDataCreateMutableCopy = null

pub fn cf_data_create_mutable_copy(cf_allocator_t allocator, int capacity, cf_data_t the_data):cf_mutable_data_t {
    objc.cached_symbol(&g_CFDataCreateMutableCopy, LIBRARY, 'CFDataCreateMutableCopy')
    var call = (&g_CFDataCreateMutableCopy as anyptr) as fn(cf_allocator_t, int, cf_data_t):cf_mutable_data_t
    return call(allocator, capacity, the_data)
}

anyptr g_CFDataGetLength = null

pub fn cf_data_get_length(cf_data_t the_data):int {
    objc.cached_symbol(&g_CFDataGetLength, LIBRARY, 'CFDataGetLength')
    var call = (&g_CFDataGetLength as anyptr) as fn(cf_data_t):int
    return call(the_data)
}

anyptr g_CFDataGetBytePtr = null

pub fn cf_data_get_byte_ptr(cf_data_t the_data):ptr<u8> {
    objc.cached_symbol(&g_CFDataGetBytePtr, LIBRARY, 'CFDataGetBytePtr')
    var call = (&g_CFDataGetBytePtr as anyptr) as fn(cf_data_t):ptr<u8>
    return call(the_data)
}

anyptr g_CFDataGetMutableBytePtr = null

pub fn cf_data_get_mutable_byte_ptr(cf_mutable_data_t the_data):ptr<u8> {
    objc.cached_symbol(&g_CFDataGetMutableBytePtr, LIBRARY, 'CFDataGetMutableBytePtr')
    var call = (&g_CFDataGetMutableBytePtr as anyptr) as fn(cf_mutable_data_t):ptr<u8>
    return call(the_data)
}

anyptr g_CFDataGetBytes = null

pub fn cf_data_get_bytes(cf_data_t the_data, cf_range_t range, ptr<u8> buffer) {
    objc.cached_symbol(&g_CFDataGetBytes, LIBRARY, 'CFDataGetBytes')
    var call = (&g_CFDataGetBytes as anyptr) as fn(cf_data_t, cf_range_t, ptr<u8>):void
    call(the_data, range, buffer)
}

anyptr g_CFDataSetLength = null

pub fn cf_data_set_length(cf_mutable_data_t the_data, int length) {
    objc.cached_symbol(&g_CFDataSetLength, LIBRARY, 'CFDataSetLength')
    var call = (&g_CFDataSetLength as anyptr) as fn(cf_mutable_data_t, int):void
    call(the_data, length)
}

anyptr g_CFDataIncreaseLength = null

pub fn cf_data_increase_length(cf_mutable_data_t the_data, int extra_length) {
    objc.cached_symbol(&g_CFDataIncreaseLength, LIBRARY, 'CFDataIncreaseLength')
    var call = (&g_CFDataIncreaseLength as anyptr) as fn(cf_mutable_data_t, int):void
    call(the_data, extra_length)
}

anyptr g_CFDataAppendBytes = null

pub fn cf_data_append_bytes(cf_mutable_data_t the_data, ptr<u8> bytes, int length) {
    objc.cached_symbol(&g_CFDataAppendBytes, LIBRARY, 'CFDataAppendBytes')
    var call = (&g_CFDataAppendBytes as anyptr) as fn(cf_mutable_data_t, ptr<u8>, int):void
    call(the_data, bytes, length)
}

anyptr g_CFDataReplaceBytes = null

pub fn cf_data_replace_bytes(cf_mutable_data_t the_data, cf_range_t range, ptr<u8> new_bytes, int new_length) {
    objc.cached_symbol(&g_CFDataReplaceBytes, LIBRARY, 'CFDataReplaceBytes')
    var call = (&g_CFDataReplaceBytes as anyptr) as fn(cf_mutable_data_t, cf_range_t, ptr<u8>, int):void
    call(the_data, range, new_bytes, new_length)
}

anyptr g_CFDataDeleteBytes = null

pub fn cf_data_delete_bytes(cf_mutable_data_t the_data, cf_range_t range) {
    objc.cached_symbol(&g_CFDataDeleteBytes, LIBRARY, 'CFDataDeleteBytes')
    var call = (&g_CFDataDeleteBytes as anyptr) as fn(cf_mutable_data_t, cf_range_t):void
    call(the_data, range)
}

anyptr g_CFDataFind = null

pub fn cf_data_find(cf_data_t the_data, cf_data_t data_to_find, cf_range_t search_range, cf_data_search_flags_t compare_options):cf_range_t {
    objc.cached_symbol(&g_CFDataFind, LIBRARY, 'CFDataFind')
    var call = (&g_CFDataFind as anyptr) as fn(cf_data_t, cf_data_t, cf_range_t, cf_data_search_flags_t):cf_range_t
    return call(the_data, data_to_find, search_range, compare_options)
}

anyptr g_CFCharacterSetGetTypeID = null

pub fn cf_character_set_get_type_id():u64 {
    objc.cached_symbol(&g_CFCharacterSetGetTypeID, LIBRARY, 'CFCharacterSetGetTypeID')
    var call = (&g_CFCharacterSetGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFCharacterSetGetPredefined = null

pub fn cf_character_set_get_predefined(cf_character_set_predefined_set_t the_set_identifier):cf_character_set_t {
    objc.cached_symbol(&g_CFCharacterSetGetPredefined, LIBRARY, 'CFCharacterSetGetPredefined')
    var call = (&g_CFCharacterSetGetPredefined as anyptr) as fn(cf_character_set_predefined_set_t):cf_character_set_t
    return call(the_set_identifier)
}

anyptr g_CFCharacterSetCreateWithCharactersInRange = null

pub fn cf_character_set_create_with_characters_in_range(cf_allocator_t alloc, cf_range_t the_range):cf_character_set_t {
    objc.cached_symbol(&g_CFCharacterSetCreateWithCharactersInRange, LIBRARY, 'CFCharacterSetCreateWithCharactersInRange')
    var call = (&g_CFCharacterSetCreateWithCharactersInRange as anyptr) as fn(cf_allocator_t, cf_range_t):cf_character_set_t
    return call(alloc, the_range)
}

anyptr g_CFCharacterSetCreateWithCharactersInString = null

pub fn cf_character_set_create_with_characters_in_string(cf_allocator_t alloc, cf_string_t the_string):cf_character_set_t {
    objc.cached_symbol(&g_CFCharacterSetCreateWithCharactersInString, LIBRARY, 'CFCharacterSetCreateWithCharactersInString')
    var call = (&g_CFCharacterSetCreateWithCharactersInString as anyptr) as fn(cf_allocator_t, cf_string_t):cf_character_set_t
    return call(alloc, the_string)
}

anyptr g_CFCharacterSetCreateWithBitmapRepresentation = null

pub fn cf_character_set_create_with_bitmap_representation(cf_allocator_t alloc, cf_data_t the_data):cf_character_set_t {
    objc.cached_symbol(&g_CFCharacterSetCreateWithBitmapRepresentation, LIBRARY, 'CFCharacterSetCreateWithBitmapRepresentation')
    var call = (&g_CFCharacterSetCreateWithBitmapRepresentation as anyptr) as fn(cf_allocator_t, cf_data_t):cf_character_set_t
    return call(alloc, the_data)
}

anyptr g_CFCharacterSetCreateInvertedSet = null

pub fn cf_character_set_create_inverted_set(cf_allocator_t alloc, cf_character_set_t the_set):cf_character_set_t {
    objc.cached_symbol(&g_CFCharacterSetCreateInvertedSet, LIBRARY, 'CFCharacterSetCreateInvertedSet')
    var call = (&g_CFCharacterSetCreateInvertedSet as anyptr) as fn(cf_allocator_t, cf_character_set_t):cf_character_set_t
    return call(alloc, the_set)
}

anyptr g_CFCharacterSetIsSupersetOfSet = null

pub fn cf_character_set_is_superset_of_set(cf_character_set_t the_set, cf_character_set_t the_otherset):bool {
    objc.cached_symbol(&g_CFCharacterSetIsSupersetOfSet, LIBRARY, 'CFCharacterSetIsSupersetOfSet')
    var call = (&g_CFCharacterSetIsSupersetOfSet as anyptr) as fn(cf_character_set_t, cf_character_set_t):bool
    return call(the_set, the_otherset)
}

anyptr g_CFCharacterSetHasMemberInPlane = null

pub fn cf_character_set_has_member_in_plane(cf_character_set_t the_set, int the_plane):bool {
    objc.cached_symbol(&g_CFCharacterSetHasMemberInPlane, LIBRARY, 'CFCharacterSetHasMemberInPlane')
    var call = (&g_CFCharacterSetHasMemberInPlane as anyptr) as fn(cf_character_set_t, int):bool
    return call(the_set, the_plane)
}

anyptr g_CFCharacterSetCreateMutable = null

pub fn cf_character_set_create_mutable(cf_allocator_t alloc):cf_mutable_character_set_t {
    objc.cached_symbol(&g_CFCharacterSetCreateMutable, LIBRARY, 'CFCharacterSetCreateMutable')
    var call = (&g_CFCharacterSetCreateMutable as anyptr) as fn(cf_allocator_t):cf_mutable_character_set_t
    return call(alloc)
}

anyptr g_CFCharacterSetCreateCopy = null

pub fn cf_character_set_create_copy(cf_allocator_t alloc, cf_character_set_t the_set):cf_character_set_t {
    objc.cached_symbol(&g_CFCharacterSetCreateCopy, LIBRARY, 'CFCharacterSetCreateCopy')
    var call = (&g_CFCharacterSetCreateCopy as anyptr) as fn(cf_allocator_t, cf_character_set_t):cf_character_set_t
    return call(alloc, the_set)
}

anyptr g_CFCharacterSetCreateMutableCopy = null

pub fn cf_character_set_create_mutable_copy(cf_allocator_t alloc, cf_character_set_t the_set):cf_mutable_character_set_t {
    objc.cached_symbol(&g_CFCharacterSetCreateMutableCopy, LIBRARY, 'CFCharacterSetCreateMutableCopy')
    var call = (&g_CFCharacterSetCreateMutableCopy as anyptr) as fn(cf_allocator_t, cf_character_set_t):cf_mutable_character_set_t
    return call(alloc, the_set)
}

anyptr g_CFCharacterSetIsCharacterMember = null

pub fn cf_character_set_is_character_member(cf_character_set_t the_set, u16 the_char):bool {
    objc.cached_symbol(&g_CFCharacterSetIsCharacterMember, LIBRARY, 'CFCharacterSetIsCharacterMember')
    var call = (&g_CFCharacterSetIsCharacterMember as anyptr) as fn(cf_character_set_t, u16):bool
    return call(the_set, the_char)
}

anyptr g_CFCharacterSetIsLongCharacterMember = null

pub fn cf_character_set_is_long_character_member(cf_character_set_t the_set, u32 the_char):bool {
    objc.cached_symbol(&g_CFCharacterSetIsLongCharacterMember, LIBRARY, 'CFCharacterSetIsLongCharacterMember')
    var call = (&g_CFCharacterSetIsLongCharacterMember as anyptr) as fn(cf_character_set_t, u32):bool
    return call(the_set, the_char)
}

anyptr g_CFCharacterSetCreateBitmapRepresentation = null

pub fn cf_character_set_create_bitmap_representation(cf_allocator_t alloc, cf_character_set_t the_set):cf_data_t {
    objc.cached_symbol(&g_CFCharacterSetCreateBitmapRepresentation, LIBRARY, 'CFCharacterSetCreateBitmapRepresentation')
    var call = (&g_CFCharacterSetCreateBitmapRepresentation as anyptr) as fn(cf_allocator_t, cf_character_set_t):cf_data_t
    return call(alloc, the_set)
}

anyptr g_CFCharacterSetAddCharactersInRange = null

pub fn cf_character_set_add_characters_in_range(cf_mutable_character_set_t the_set, cf_range_t the_range) {
    objc.cached_symbol(&g_CFCharacterSetAddCharactersInRange, LIBRARY, 'CFCharacterSetAddCharactersInRange')
    var call = (&g_CFCharacterSetAddCharactersInRange as anyptr) as fn(cf_mutable_character_set_t, cf_range_t):void
    call(the_set, the_range)
}

anyptr g_CFCharacterSetRemoveCharactersInRange = null

pub fn cf_character_set_remove_characters_in_range(cf_mutable_character_set_t the_set, cf_range_t the_range) {
    objc.cached_symbol(&g_CFCharacterSetRemoveCharactersInRange, LIBRARY, 'CFCharacterSetRemoveCharactersInRange')
    var call = (&g_CFCharacterSetRemoveCharactersInRange as anyptr) as fn(cf_mutable_character_set_t, cf_range_t):void
    call(the_set, the_range)
}

anyptr g_CFCharacterSetAddCharactersInString = null

pub fn cf_character_set_add_characters_in_string(cf_mutable_character_set_t the_set, cf_string_t the_string) {
    objc.cached_symbol(&g_CFCharacterSetAddCharactersInString, LIBRARY, 'CFCharacterSetAddCharactersInString')
    var call = (&g_CFCharacterSetAddCharactersInString as anyptr) as fn(cf_mutable_character_set_t, cf_string_t):void
    call(the_set, the_string)
}

anyptr g_CFCharacterSetRemoveCharactersInString = null

pub fn cf_character_set_remove_characters_in_string(cf_mutable_character_set_t the_set, cf_string_t the_string) {
    objc.cached_symbol(&g_CFCharacterSetRemoveCharactersInString, LIBRARY, 'CFCharacterSetRemoveCharactersInString')
    var call = (&g_CFCharacterSetRemoveCharactersInString as anyptr) as fn(cf_mutable_character_set_t, cf_string_t):void
    call(the_set, the_string)
}

anyptr g_CFCharacterSetUnion = null

pub fn cf_character_set_union(cf_mutable_character_set_t the_set, cf_character_set_t the_other_set) {
    objc.cached_symbol(&g_CFCharacterSetUnion, LIBRARY, 'CFCharacterSetUnion')
    var call = (&g_CFCharacterSetUnion as anyptr) as fn(cf_mutable_character_set_t, cf_character_set_t):void
    call(the_set, the_other_set)
}

anyptr g_CFCharacterSetIntersect = null

pub fn cf_character_set_intersect(cf_mutable_character_set_t the_set, cf_character_set_t the_other_set) {
    objc.cached_symbol(&g_CFCharacterSetIntersect, LIBRARY, 'CFCharacterSetIntersect')
    var call = (&g_CFCharacterSetIntersect as anyptr) as fn(cf_mutable_character_set_t, cf_character_set_t):void
    call(the_set, the_other_set)
}

anyptr g_CFCharacterSetInvert = null

pub fn cf_character_set_invert(cf_mutable_character_set_t the_set) {
    objc.cached_symbol(&g_CFCharacterSetInvert, LIBRARY, 'CFCharacterSetInvert')
    var call = (&g_CFCharacterSetInvert as anyptr) as fn(cf_mutable_character_set_t):void
    call(the_set)
}

anyptr g_CFErrorGetTypeID = null

pub fn cf_error_get_type_id():u64 {
    objc.cached_symbol(&g_CFErrorGetTypeID, LIBRARY, 'CFErrorGetTypeID')
    var call = (&g_CFErrorGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCFErrorDomainPOSIX = null

pub fn cf_error_domain_posix():cf_error_domain_t {
    return *(objc.cached_symbol(&g_kCFErrorDomainPOSIX, LIBRARY, 'kCFErrorDomainPOSIX') as ptr<cf_error_domain_t>)
}

anyptr g_kCFErrorDomainOSStatus = null

pub fn cf_error_domain_os_status():cf_error_domain_t {
    return *(objc.cached_symbol(&g_kCFErrorDomainOSStatus, LIBRARY, 'kCFErrorDomainOSStatus') as ptr<cf_error_domain_t>)
}

anyptr g_kCFErrorDomainMach = null

pub fn cf_error_domain_mach():cf_error_domain_t {
    return *(objc.cached_symbol(&g_kCFErrorDomainMach, LIBRARY, 'kCFErrorDomainMach') as ptr<cf_error_domain_t>)
}

anyptr g_kCFErrorDomainCocoa = null

pub fn cf_error_domain_cocoa():cf_error_domain_t {
    return *(objc.cached_symbol(&g_kCFErrorDomainCocoa, LIBRARY, 'kCFErrorDomainCocoa') as ptr<cf_error_domain_t>)
}

anyptr g_kCFErrorLocalizedDescriptionKey = null

pub fn cf_error_localized_description_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorLocalizedDescriptionKey, LIBRARY, 'kCFErrorLocalizedDescriptionKey') as ptr<cf_string_t>)
}

anyptr g_kCFErrorLocalizedFailureKey = null

pub fn cf_error_localized_failure_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorLocalizedFailureKey, LIBRARY, 'kCFErrorLocalizedFailureKey') as ptr<cf_string_t>)
}

anyptr g_kCFErrorLocalizedFailureReasonKey = null

pub fn cf_error_localized_failure_reason_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorLocalizedFailureReasonKey, LIBRARY, 'kCFErrorLocalizedFailureReasonKey') as ptr<cf_string_t>)
}

anyptr g_kCFErrorLocalizedRecoverySuggestionKey = null

pub fn cf_error_localized_recovery_suggestion_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorLocalizedRecoverySuggestionKey, LIBRARY, 'kCFErrorLocalizedRecoverySuggestionKey') as ptr<cf_string_t>)
}

anyptr g_kCFErrorDescriptionKey = null

pub fn cf_error_description_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorDescriptionKey, LIBRARY, 'kCFErrorDescriptionKey') as ptr<cf_string_t>)
}

anyptr g_kCFErrorUnderlyingErrorKey = null

pub fn cf_error_underlying_error_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorUnderlyingErrorKey, LIBRARY, 'kCFErrorUnderlyingErrorKey') as ptr<cf_string_t>)
}

anyptr g_kCFErrorURLKey = null

pub fn cf_error_url_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorURLKey, LIBRARY, 'kCFErrorURLKey') as ptr<cf_string_t>)
}

anyptr g_kCFErrorFilePathKey = null

pub fn cf_error_file_path_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFErrorFilePathKey, LIBRARY, 'kCFErrorFilePathKey') as ptr<cf_string_t>)
}

anyptr g_CFErrorCreate = null

pub fn cf_error_create(cf_allocator_t allocator, cf_error_domain_t domain, int code, cf_dictionary_t user_info):cf_error_t {
    objc.cached_symbol(&g_CFErrorCreate, LIBRARY, 'CFErrorCreate')
    var call = (&g_CFErrorCreate as anyptr) as fn(cf_allocator_t, cf_error_domain_t, int, cf_dictionary_t):cf_error_t
    return call(allocator, domain, code, user_info)
}

anyptr g_CFErrorCreateWithUserInfoKeysAndValues = null

pub fn cf_error_create_with_user_info_keys_and_values(cf_allocator_t allocator, cf_error_domain_t domain, int code, ptr<anyptr> user_info_keys, ptr<anyptr> user_info_values, int num_user_info_values):cf_error_t {
    objc.cached_symbol(&g_CFErrorCreateWithUserInfoKeysAndValues, LIBRARY, 'CFErrorCreateWithUserInfoKeysAndValues')
    var call = (&g_CFErrorCreateWithUserInfoKeysAndValues as anyptr) as fn(cf_allocator_t, cf_error_domain_t, int, ptr<anyptr>, ptr<anyptr>, int):cf_error_t
    return call(allocator, domain, code, user_info_keys, user_info_values, num_user_info_values)
}

anyptr g_CFErrorGetDomain = null

pub fn cf_error_get_domain(cf_error_t err):cf_error_domain_t {
    objc.cached_symbol(&g_CFErrorGetDomain, LIBRARY, 'CFErrorGetDomain')
    var call = (&g_CFErrorGetDomain as anyptr) as fn(cf_error_t):cf_error_domain_t
    return call(err)
}

anyptr g_CFErrorGetCode = null

pub fn cf_error_get_code(cf_error_t err):int {
    objc.cached_symbol(&g_CFErrorGetCode, LIBRARY, 'CFErrorGetCode')
    var call = (&g_CFErrorGetCode as anyptr) as fn(cf_error_t):int
    return call(err)
}

anyptr g_CFErrorCopyUserInfo = null

pub fn cf_error_copy_user_info(cf_error_t err):cf_dictionary_t {
    objc.cached_symbol(&g_CFErrorCopyUserInfo, LIBRARY, 'CFErrorCopyUserInfo')
    var call = (&g_CFErrorCopyUserInfo as anyptr) as fn(cf_error_t):cf_dictionary_t
    return call(err)
}

anyptr g_CFErrorCopyDescription = null

pub fn cf_error_copy_description(cf_error_t err):cf_string_t {
    objc.cached_symbol(&g_CFErrorCopyDescription, LIBRARY, 'CFErrorCopyDescription')
    var call = (&g_CFErrorCopyDescription as anyptr) as fn(cf_error_t):cf_string_t
    return call(err)
}

anyptr g_CFErrorCopyFailureReason = null

pub fn cf_error_copy_failure_reason(cf_error_t err):cf_string_t {
    objc.cached_symbol(&g_CFErrorCopyFailureReason, LIBRARY, 'CFErrorCopyFailureReason')
    var call = (&g_CFErrorCopyFailureReason as anyptr) as fn(cf_error_t):cf_string_t
    return call(err)
}

anyptr g_CFErrorCopyRecoverySuggestion = null

pub fn cf_error_copy_recovery_suggestion(cf_error_t err):cf_string_t {
    objc.cached_symbol(&g_CFErrorCopyRecoverySuggestion, LIBRARY, 'CFErrorCopyRecoverySuggestion')
    var call = (&g_CFErrorCopyRecoverySuggestion as anyptr) as fn(cf_error_t):cf_string_t
    return call(err)
}

anyptr g_CFStringGetTypeID = null

pub fn cf_string_get_type_id():u64 {
    objc.cached_symbol(&g_CFStringGetTypeID, LIBRARY, 'CFStringGetTypeID')
    var call = (&g_CFStringGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFStringCreateWithPascalString = null

pub fn cf_string_create_with_pascal_string(cf_allocator_t alloc, ptr<u8> p_str, u32 encoding):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithPascalString, LIBRARY, 'CFStringCreateWithPascalString')
    var call = (&g_CFStringCreateWithPascalString as anyptr) as fn(cf_allocator_t, ptr<u8>, u32):cf_string_t
    return call(alloc, p_str, encoding)
}

anyptr g_CFStringCreateWithCString = null

pub fn cf_string_create_with_c_string(cf_allocator_t alloc, libc.cstr c_str, u32 encoding):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithCString, LIBRARY, 'CFStringCreateWithCString')
    var call = (&g_CFStringCreateWithCString as anyptr) as fn(cf_allocator_t, libc.cstr, u32):cf_string_t
    return call(alloc, c_str, encoding)
}

anyptr g_CFStringCreateWithBytes = null

pub fn cf_string_create_with_bytes(cf_allocator_t alloc, ptr<u8> bytes, int num_bytes, u32 encoding, bool is_external_representation):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithBytes, LIBRARY, 'CFStringCreateWithBytes')
    var call = (&g_CFStringCreateWithBytes as anyptr) as fn(cf_allocator_t, ptr<u8>, int, u32, bool):cf_string_t
    return call(alloc, bytes, num_bytes, encoding, is_external_representation)
}

anyptr g_CFStringCreateWithCharacters = null

pub fn cf_string_create_with_characters(cf_allocator_t alloc, ptr<u16> chars, int num_chars):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithCharacters, LIBRARY, 'CFStringCreateWithCharacters')
    var call = (&g_CFStringCreateWithCharacters as anyptr) as fn(cf_allocator_t, ptr<u16>, int):cf_string_t
    return call(alloc, chars, num_chars)
}

anyptr g_CFStringCreateWithPascalStringNoCopy = null

pub fn cf_string_create_with_pascal_string_no_copy(cf_allocator_t alloc, ptr<u8> p_str, u32 encoding, cf_allocator_t contents_deallocator):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithPascalStringNoCopy, LIBRARY, 'CFStringCreateWithPascalStringNoCopy')
    var call = (&g_CFStringCreateWithPascalStringNoCopy as anyptr) as fn(cf_allocator_t, ptr<u8>, u32, cf_allocator_t):cf_string_t
    return call(alloc, p_str, encoding, contents_deallocator)
}

anyptr g_CFStringCreateWithCStringNoCopy = null

pub fn cf_string_create_with_c_string_no_copy(cf_allocator_t alloc, libc.cstr c_str, u32 encoding, cf_allocator_t contents_deallocator):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithCStringNoCopy, LIBRARY, 'CFStringCreateWithCStringNoCopy')
    var call = (&g_CFStringCreateWithCStringNoCopy as anyptr) as fn(cf_allocator_t, libc.cstr, u32, cf_allocator_t):cf_string_t
    return call(alloc, c_str, encoding, contents_deallocator)
}

anyptr g_CFStringCreateWithBytesNoCopy = null

pub fn cf_string_create_with_bytes_no_copy(cf_allocator_t alloc, ptr<u8> bytes, int num_bytes, u32 encoding, bool is_external_representation, cf_allocator_t contents_deallocator):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithBytesNoCopy, LIBRARY, 'CFStringCreateWithBytesNoCopy')
    var call = (&g_CFStringCreateWithBytesNoCopy as anyptr) as fn(cf_allocator_t, ptr<u8>, int, u32, bool, cf_allocator_t):cf_string_t
    return call(alloc, bytes, num_bytes, encoding, is_external_representation, contents_deallocator)
}

anyptr g_CFStringCreateWithCharactersNoCopy = null

pub fn cf_string_create_with_characters_no_copy(cf_allocator_t alloc, ptr<u16> chars, int num_chars, cf_allocator_t contents_deallocator):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithCharactersNoCopy, LIBRARY, 'CFStringCreateWithCharactersNoCopy')
    var call = (&g_CFStringCreateWithCharactersNoCopy as anyptr) as fn(cf_allocator_t, ptr<u16>, int, cf_allocator_t):cf_string_t
    return call(alloc, chars, num_chars, contents_deallocator)
}

anyptr g_CFStringCreateWithSubstring = null

pub fn cf_string_create_with_substring(cf_allocator_t alloc, cf_string_t str, cf_range_t range):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithSubstring, LIBRARY, 'CFStringCreateWithSubstring')
    var call = (&g_CFStringCreateWithSubstring as anyptr) as fn(cf_allocator_t, cf_string_t, cf_range_t):cf_string_t
    return call(alloc, str, range)
}

anyptr g_CFStringCreateCopy = null

pub fn cf_string_create_copy(cf_allocator_t alloc, cf_string_t the_string):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateCopy, LIBRARY, 'CFStringCreateCopy')
    var call = (&g_CFStringCreateCopy as anyptr) as fn(cf_allocator_t, cf_string_t):cf_string_t
    return call(alloc, the_string)
}

anyptr g_CFStringCreateMutable = null

pub fn cf_string_create_mutable(cf_allocator_t alloc, int max_length):cf_mutable_string_t {
    objc.cached_symbol(&g_CFStringCreateMutable, LIBRARY, 'CFStringCreateMutable')
    var call = (&g_CFStringCreateMutable as anyptr) as fn(cf_allocator_t, int):cf_mutable_string_t
    return call(alloc, max_length)
}

anyptr g_CFStringCreateMutableCopy = null

pub fn cf_string_create_mutable_copy(cf_allocator_t alloc, int max_length, cf_string_t the_string):cf_mutable_string_t {
    objc.cached_symbol(&g_CFStringCreateMutableCopy, LIBRARY, 'CFStringCreateMutableCopy')
    var call = (&g_CFStringCreateMutableCopy as anyptr) as fn(cf_allocator_t, int, cf_string_t):cf_mutable_string_t
    return call(alloc, max_length, the_string)
}

anyptr g_CFStringCreateMutableWithExternalCharactersNoCopy = null

pub fn cf_string_create_mutable_with_external_characters_no_copy(cf_allocator_t alloc, ptr<u16> chars, int num_chars, int capacity, cf_allocator_t external_characters_allocator):cf_mutable_string_t {
    objc.cached_symbol(&g_CFStringCreateMutableWithExternalCharactersNoCopy, LIBRARY, 'CFStringCreateMutableWithExternalCharactersNoCopy')
    var call = (&g_CFStringCreateMutableWithExternalCharactersNoCopy as anyptr) as fn(cf_allocator_t, ptr<u16>, int, int, cf_allocator_t):cf_mutable_string_t
    return call(alloc, chars, num_chars, capacity, external_characters_allocator)
}

anyptr g_CFStringGetLength = null

pub fn cf_string_get_length(cf_string_t the_string):int {
    objc.cached_symbol(&g_CFStringGetLength, LIBRARY, 'CFStringGetLength')
    var call = (&g_CFStringGetLength as anyptr) as fn(cf_string_t):int
    return call(the_string)
}

anyptr g_CFStringGetCharacterAtIndex = null

pub fn cf_string_get_character_at_index(cf_string_t the_string, int idx):u16 {
    objc.cached_symbol(&g_CFStringGetCharacterAtIndex, LIBRARY, 'CFStringGetCharacterAtIndex')
    var call = (&g_CFStringGetCharacterAtIndex as anyptr) as fn(cf_string_t, int):u16
    return call(the_string, idx)
}

anyptr g_CFStringGetCharacters = null

pub fn cf_string_get_characters(cf_string_t the_string, cf_range_t range, ptr<u16> buffer) {
    objc.cached_symbol(&g_CFStringGetCharacters, LIBRARY, 'CFStringGetCharacters')
    var call = (&g_CFStringGetCharacters as anyptr) as fn(cf_string_t, cf_range_t, ptr<u16>):void
    call(the_string, range, buffer)
}

anyptr g_CFStringGetPascalString = null

pub fn cf_string_get_pascal_string(cf_string_t the_string, ptr<u8> buffer, int buffer_size, u32 encoding):bool {
    objc.cached_symbol(&g_CFStringGetPascalString, LIBRARY, 'CFStringGetPascalString')
    var call = (&g_CFStringGetPascalString as anyptr) as fn(cf_string_t, ptr<u8>, int, u32):bool
    return call(the_string, buffer, buffer_size, encoding)
}

anyptr g_CFStringGetCString = null

pub fn cf_string_get_c_string(cf_string_t the_string, libc.cstr buffer, int buffer_size, u32 encoding):bool {
    objc.cached_symbol(&g_CFStringGetCString, LIBRARY, 'CFStringGetCString')
    var call = (&g_CFStringGetCString as anyptr) as fn(cf_string_t, libc.cstr, int, u32):bool
    return call(the_string, buffer, buffer_size, encoding)
}

anyptr g_CFStringGetPascalStringPtr = null

pub fn cf_string_get_pascal_string_ptr(cf_string_t the_string, u32 encoding):ptr<u8> {
    objc.cached_symbol(&g_CFStringGetPascalStringPtr, LIBRARY, 'CFStringGetPascalStringPtr')
    var call = (&g_CFStringGetPascalStringPtr as anyptr) as fn(cf_string_t, u32):ptr<u8>
    return call(the_string, encoding)
}

anyptr g_CFStringGetCStringPtr = null

pub fn cf_string_get_c_string_ptr(cf_string_t the_string, u32 encoding):libc.cstr {
    objc.cached_symbol(&g_CFStringGetCStringPtr, LIBRARY, 'CFStringGetCStringPtr')
    var call = (&g_CFStringGetCStringPtr as anyptr) as fn(cf_string_t, u32):libc.cstr
    return call(the_string, encoding)
}

anyptr g_CFStringGetCharactersPtr = null

pub fn cf_string_get_characters_ptr(cf_string_t the_string):ptr<u16> {
    objc.cached_symbol(&g_CFStringGetCharactersPtr, LIBRARY, 'CFStringGetCharactersPtr')
    var call = (&g_CFStringGetCharactersPtr as anyptr) as fn(cf_string_t):ptr<u16>
    return call(the_string)
}

anyptr g_CFStringGetBytes = null

pub fn cf_string_get_bytes(cf_string_t the_string, cf_range_t range, u32 encoding, u8 loss_byte, bool is_external_representation, ptr<u8> buffer, int max_buf_len, ptr<int> used_buf_len):int {
    objc.cached_symbol(&g_CFStringGetBytes, LIBRARY, 'CFStringGetBytes')
    var call = (&g_CFStringGetBytes as anyptr) as fn(cf_string_t, cf_range_t, u32, u8, bool, ptr<u8>, int, ptr<int>):int
    return call(the_string, range, encoding, loss_byte, is_external_representation, buffer, max_buf_len, used_buf_len)
}

anyptr g_CFStringCreateFromExternalRepresentation = null

pub fn cf_string_create_from_external_representation(cf_allocator_t alloc, cf_data_t data, u32 encoding):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateFromExternalRepresentation, LIBRARY, 'CFStringCreateFromExternalRepresentation')
    var call = (&g_CFStringCreateFromExternalRepresentation as anyptr) as fn(cf_allocator_t, cf_data_t, u32):cf_string_t
    return call(alloc, data, encoding)
}

anyptr g_CFStringCreateExternalRepresentation = null

pub fn cf_string_create_external_representation(cf_allocator_t alloc, cf_string_t the_string, u32 encoding, u8 loss_byte):cf_data_t {
    objc.cached_symbol(&g_CFStringCreateExternalRepresentation, LIBRARY, 'CFStringCreateExternalRepresentation')
    var call = (&g_CFStringCreateExternalRepresentation as anyptr) as fn(cf_allocator_t, cf_string_t, u32, u8):cf_data_t
    return call(alloc, the_string, encoding, loss_byte)
}

anyptr g_CFStringGetSmallestEncoding = null

pub fn cf_string_get_smallest_encoding(cf_string_t the_string):u32 {
    objc.cached_symbol(&g_CFStringGetSmallestEncoding, LIBRARY, 'CFStringGetSmallestEncoding')
    var call = (&g_CFStringGetSmallestEncoding as anyptr) as fn(cf_string_t):u32
    return call(the_string)
}

anyptr g_CFStringGetFastestEncoding = null

pub fn cf_string_get_fastest_encoding(cf_string_t the_string):u32 {
    objc.cached_symbol(&g_CFStringGetFastestEncoding, LIBRARY, 'CFStringGetFastestEncoding')
    var call = (&g_CFStringGetFastestEncoding as anyptr) as fn(cf_string_t):u32
    return call(the_string)
}

anyptr g_CFStringGetSystemEncoding = null

pub fn cf_string_get_system_encoding():u32 {
    objc.cached_symbol(&g_CFStringGetSystemEncoding, LIBRARY, 'CFStringGetSystemEncoding')
    var call = (&g_CFStringGetSystemEncoding as anyptr) as fn():u32
    return call()
}

anyptr g_CFStringGetMaximumSizeForEncoding = null

pub fn cf_string_get_maximum_size_for_encoding(int length, u32 encoding):int {
    objc.cached_symbol(&g_CFStringGetMaximumSizeForEncoding, LIBRARY, 'CFStringGetMaximumSizeForEncoding')
    var call = (&g_CFStringGetMaximumSizeForEncoding as anyptr) as fn(int, u32):int
    return call(length, encoding)
}

anyptr g_CFStringGetFileSystemRepresentation = null

pub fn cf_string_get_file_system_representation(cf_string_t string_, libc.cstr buffer, int max_buf_len):bool {
    objc.cached_symbol(&g_CFStringGetFileSystemRepresentation, LIBRARY, 'CFStringGetFileSystemRepresentation')
    var call = (&g_CFStringGetFileSystemRepresentation as anyptr) as fn(cf_string_t, libc.cstr, int):bool
    return call(string_, buffer, max_buf_len)
}

anyptr g_CFStringGetMaximumSizeOfFileSystemRepresentation = null

pub fn cf_string_get_maximum_size_of_file_system_representation(cf_string_t string_):int {
    objc.cached_symbol(&g_CFStringGetMaximumSizeOfFileSystemRepresentation, LIBRARY, 'CFStringGetMaximumSizeOfFileSystemRepresentation')
    var call = (&g_CFStringGetMaximumSizeOfFileSystemRepresentation as anyptr) as fn(cf_string_t):int
    return call(string_)
}

anyptr g_CFStringCreateWithFileSystemRepresentation = null

pub fn cf_string_create_with_file_system_representation(cf_allocator_t alloc, libc.cstr buffer):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateWithFileSystemRepresentation, LIBRARY, 'CFStringCreateWithFileSystemRepresentation')
    var call = (&g_CFStringCreateWithFileSystemRepresentation as anyptr) as fn(cf_allocator_t, libc.cstr):cf_string_t
    return call(alloc, buffer)
}

anyptr g_CFStringCompareWithOptionsAndLocale = null

pub fn cf_string_compare_with_options_and_locale(cf_string_t the_string1, cf_string_t the_string2, cf_range_t range_to_compare, cf_string_compare_flags_t compare_options, cf_locale_t locale):cf_comparison_result_t {
    objc.cached_symbol(&g_CFStringCompareWithOptionsAndLocale, LIBRARY, 'CFStringCompareWithOptionsAndLocale')
    var call = (&g_CFStringCompareWithOptionsAndLocale as anyptr) as fn(cf_string_t, cf_string_t, cf_range_t, cf_string_compare_flags_t, cf_locale_t):cf_comparison_result_t
    return call(the_string1, the_string2, range_to_compare, compare_options, locale)
}

anyptr g_CFStringCompareWithOptions = null

pub fn cf_string_compare_with_options(cf_string_t the_string1, cf_string_t the_string2, cf_range_t range_to_compare, cf_string_compare_flags_t compare_options):cf_comparison_result_t {
    objc.cached_symbol(&g_CFStringCompareWithOptions, LIBRARY, 'CFStringCompareWithOptions')
    var call = (&g_CFStringCompareWithOptions as anyptr) as fn(cf_string_t, cf_string_t, cf_range_t, cf_string_compare_flags_t):cf_comparison_result_t
    return call(the_string1, the_string2, range_to_compare, compare_options)
}

anyptr g_CFStringCompare = null

pub fn cf_string_compare(cf_string_t the_string1, cf_string_t the_string2, cf_string_compare_flags_t compare_options):cf_comparison_result_t {
    objc.cached_symbol(&g_CFStringCompare, LIBRARY, 'CFStringCompare')
    var call = (&g_CFStringCompare as anyptr) as fn(cf_string_t, cf_string_t, cf_string_compare_flags_t):cf_comparison_result_t
    return call(the_string1, the_string2, compare_options)
}

anyptr g_CFStringFindWithOptionsAndLocale = null

pub fn cf_string_find_with_options_and_locale(cf_string_t the_string, cf_string_t string_to_find, cf_range_t range_to_search, cf_string_compare_flags_t search_options, cf_locale_t locale, ptr<cf_range_t> result):bool {
    objc.cached_symbol(&g_CFStringFindWithOptionsAndLocale, LIBRARY, 'CFStringFindWithOptionsAndLocale')
    var call = (&g_CFStringFindWithOptionsAndLocale as anyptr) as fn(cf_string_t, cf_string_t, cf_range_t, cf_string_compare_flags_t, cf_locale_t, ptr<cf_range_t>):bool
    return call(the_string, string_to_find, range_to_search, search_options, locale, result)
}

anyptr g_CFStringFindWithOptions = null

pub fn cf_string_find_with_options(cf_string_t the_string, cf_string_t string_to_find, cf_range_t range_to_search, cf_string_compare_flags_t search_options, ptr<cf_range_t> result):bool {
    objc.cached_symbol(&g_CFStringFindWithOptions, LIBRARY, 'CFStringFindWithOptions')
    var call = (&g_CFStringFindWithOptions as anyptr) as fn(cf_string_t, cf_string_t, cf_range_t, cf_string_compare_flags_t, ptr<cf_range_t>):bool
    return call(the_string, string_to_find, range_to_search, search_options, result)
}

anyptr g_CFStringCreateArrayWithFindResults = null

pub fn cf_string_create_array_with_find_results(cf_allocator_t alloc, cf_string_t the_string, cf_string_t string_to_find, cf_range_t range_to_search, cf_string_compare_flags_t compare_options):cf_array_t {
    objc.cached_symbol(&g_CFStringCreateArrayWithFindResults, LIBRARY, 'CFStringCreateArrayWithFindResults')
    var call = (&g_CFStringCreateArrayWithFindResults as anyptr) as fn(cf_allocator_t, cf_string_t, cf_string_t, cf_range_t, cf_string_compare_flags_t):cf_array_t
    return call(alloc, the_string, string_to_find, range_to_search, compare_options)
}

anyptr g_CFStringFind = null

pub fn cf_string_find(cf_string_t the_string, cf_string_t string_to_find, cf_string_compare_flags_t compare_options):cf_range_t {
    objc.cached_symbol(&g_CFStringFind, LIBRARY, 'CFStringFind')
    var call = (&g_CFStringFind as anyptr) as fn(cf_string_t, cf_string_t, cf_string_compare_flags_t):cf_range_t
    return call(the_string, string_to_find, compare_options)
}

anyptr g_CFStringHasPrefix = null

pub fn cf_string_has_prefix(cf_string_t the_string, cf_string_t prefix):bool {
    objc.cached_symbol(&g_CFStringHasPrefix, LIBRARY, 'CFStringHasPrefix')
    var call = (&g_CFStringHasPrefix as anyptr) as fn(cf_string_t, cf_string_t):bool
    return call(the_string, prefix)
}

anyptr g_CFStringHasSuffix = null

pub fn cf_string_has_suffix(cf_string_t the_string, cf_string_t suffix):bool {
    objc.cached_symbol(&g_CFStringHasSuffix, LIBRARY, 'CFStringHasSuffix')
    var call = (&g_CFStringHasSuffix as anyptr) as fn(cf_string_t, cf_string_t):bool
    return call(the_string, suffix)
}

anyptr g_CFStringGetRangeOfComposedCharactersAtIndex = null

pub fn cf_string_get_range_of_composed_characters_at_index(cf_string_t the_string, int the_index):cf_range_t {
    objc.cached_symbol(&g_CFStringGetRangeOfComposedCharactersAtIndex, LIBRARY, 'CFStringGetRangeOfComposedCharactersAtIndex')
    var call = (&g_CFStringGetRangeOfComposedCharactersAtIndex as anyptr) as fn(cf_string_t, int):cf_range_t
    return call(the_string, the_index)
}

anyptr g_CFStringFindCharacterFromSet = null

pub fn cf_string_find_character_from_set(cf_string_t the_string, cf_character_set_t the_set, cf_range_t range_to_search, cf_string_compare_flags_t search_options, ptr<cf_range_t> result):bool {
    objc.cached_symbol(&g_CFStringFindCharacterFromSet, LIBRARY, 'CFStringFindCharacterFromSet')
    var call = (&g_CFStringFindCharacterFromSet as anyptr) as fn(cf_string_t, cf_character_set_t, cf_range_t, cf_string_compare_flags_t, ptr<cf_range_t>):bool
    return call(the_string, the_set, range_to_search, search_options, result)
}

anyptr g_CFStringGetLineBounds = null

pub fn cf_string_get_line_bounds(cf_string_t the_string, cf_range_t range, ptr<int> line_begin_index, ptr<int> line_end_index, ptr<int> contents_end_index) {
    objc.cached_symbol(&g_CFStringGetLineBounds, LIBRARY, 'CFStringGetLineBounds')
    var call = (&g_CFStringGetLineBounds as anyptr) as fn(cf_string_t, cf_range_t, ptr<int>, ptr<int>, ptr<int>):void
    call(the_string, range, line_begin_index, line_end_index, contents_end_index)
}

anyptr g_CFStringGetParagraphBounds = null

pub fn cf_string_get_paragraph_bounds(cf_string_t string_, cf_range_t range, ptr<int> par_begin_index, ptr<int> par_end_index, ptr<int> contents_end_index) {
    objc.cached_symbol(&g_CFStringGetParagraphBounds, LIBRARY, 'CFStringGetParagraphBounds')
    var call = (&g_CFStringGetParagraphBounds as anyptr) as fn(cf_string_t, cf_range_t, ptr<int>, ptr<int>, ptr<int>):void
    call(string_, range, par_begin_index, par_end_index, contents_end_index)
}

anyptr g_CFStringGetHyphenationLocationBeforeIndex = null

pub fn cf_string_get_hyphenation_location_before_index(cf_string_t string_, int location, cf_range_t limit_range, u64 options, cf_locale_t locale, ptr<u32> character):int {
    objc.cached_symbol(&g_CFStringGetHyphenationLocationBeforeIndex, LIBRARY, 'CFStringGetHyphenationLocationBeforeIndex')
    var call = (&g_CFStringGetHyphenationLocationBeforeIndex as anyptr) as fn(cf_string_t, int, cf_range_t, u64, cf_locale_t, ptr<u32>):int
    return call(string_, location, limit_range, options, locale, character)
}

anyptr g_CFStringIsHyphenationAvailableForLocale = null

pub fn cf_string_is_hyphenation_available_for_locale(cf_locale_t locale):bool {
    objc.cached_symbol(&g_CFStringIsHyphenationAvailableForLocale, LIBRARY, 'CFStringIsHyphenationAvailableForLocale')
    var call = (&g_CFStringIsHyphenationAvailableForLocale as anyptr) as fn(cf_locale_t):bool
    return call(locale)
}

anyptr g_CFStringCreateByCombiningStrings = null

pub fn cf_string_create_by_combining_strings(cf_allocator_t alloc, cf_array_t the_array, cf_string_t separator_string):cf_string_t {
    objc.cached_symbol(&g_CFStringCreateByCombiningStrings, LIBRARY, 'CFStringCreateByCombiningStrings')
    var call = (&g_CFStringCreateByCombiningStrings as anyptr) as fn(cf_allocator_t, cf_array_t, cf_string_t):cf_string_t
    return call(alloc, the_array, separator_string)
}

anyptr g_CFStringCreateArrayBySeparatingStrings = null

pub fn cf_string_create_array_by_separating_strings(cf_allocator_t alloc, cf_string_t the_string, cf_string_t separator_string):cf_array_t {
    objc.cached_symbol(&g_CFStringCreateArrayBySeparatingStrings, LIBRARY, 'CFStringCreateArrayBySeparatingStrings')
    var call = (&g_CFStringCreateArrayBySeparatingStrings as anyptr) as fn(cf_allocator_t, cf_string_t, cf_string_t):cf_array_t
    return call(alloc, the_string, separator_string)
}

anyptr g_CFStringGetIntValue = null

pub fn cf_string_get_int_value(cf_string_t str):i32 {
    objc.cached_symbol(&g_CFStringGetIntValue, LIBRARY, 'CFStringGetIntValue')
    var call = (&g_CFStringGetIntValue as anyptr) as fn(cf_string_t):i32
    return call(str)
}

anyptr g_CFStringGetDoubleValue = null

pub fn cf_string_get_double_value(cf_string_t str):f64 {
    objc.cached_symbol(&g_CFStringGetDoubleValue, LIBRARY, 'CFStringGetDoubleValue')
    var call = (&g_CFStringGetDoubleValue as anyptr) as fn(cf_string_t):f64
    return call(str)
}

anyptr g_CFStringAppend = null

pub fn cf_string_append(cf_mutable_string_t the_string, cf_string_t appended_string) {
    objc.cached_symbol(&g_CFStringAppend, LIBRARY, 'CFStringAppend')
    var call = (&g_CFStringAppend as anyptr) as fn(cf_mutable_string_t, cf_string_t):void
    call(the_string, appended_string)
}

anyptr g_CFStringAppendCharacters = null

pub fn cf_string_append_characters(cf_mutable_string_t the_string, ptr<u16> chars, int num_chars) {
    objc.cached_symbol(&g_CFStringAppendCharacters, LIBRARY, 'CFStringAppendCharacters')
    var call = (&g_CFStringAppendCharacters as anyptr) as fn(cf_mutable_string_t, ptr<u16>, int):void
    call(the_string, chars, num_chars)
}

anyptr g_CFStringAppendPascalString = null

pub fn cf_string_append_pascal_string(cf_mutable_string_t the_string, ptr<u8> p_str, u32 encoding) {
    objc.cached_symbol(&g_CFStringAppendPascalString, LIBRARY, 'CFStringAppendPascalString')
    var call = (&g_CFStringAppendPascalString as anyptr) as fn(cf_mutable_string_t, ptr<u8>, u32):void
    call(the_string, p_str, encoding)
}

anyptr g_CFStringAppendCString = null

pub fn cf_string_append_c_string(cf_mutable_string_t the_string, libc.cstr c_str, u32 encoding) {
    objc.cached_symbol(&g_CFStringAppendCString, LIBRARY, 'CFStringAppendCString')
    var call = (&g_CFStringAppendCString as anyptr) as fn(cf_mutable_string_t, libc.cstr, u32):void
    call(the_string, c_str, encoding)
}

anyptr g_CFStringInsert = null

pub fn cf_string_insert(cf_mutable_string_t str, int idx, cf_string_t inserted_str) {
    objc.cached_symbol(&g_CFStringInsert, LIBRARY, 'CFStringInsert')
    var call = (&g_CFStringInsert as anyptr) as fn(cf_mutable_string_t, int, cf_string_t):void
    call(str, idx, inserted_str)
}

anyptr g_CFStringDelete = null

pub fn cf_string_delete(cf_mutable_string_t the_string, cf_range_t range) {
    objc.cached_symbol(&g_CFStringDelete, LIBRARY, 'CFStringDelete')
    var call = (&g_CFStringDelete as anyptr) as fn(cf_mutable_string_t, cf_range_t):void
    call(the_string, range)
}

anyptr g_CFStringReplace = null

pub fn cf_string_replace(cf_mutable_string_t the_string, cf_range_t range, cf_string_t replacement) {
    objc.cached_symbol(&g_CFStringReplace, LIBRARY, 'CFStringReplace')
    var call = (&g_CFStringReplace as anyptr) as fn(cf_mutable_string_t, cf_range_t, cf_string_t):void
    call(the_string, range, replacement)
}

anyptr g_CFStringReplaceAll = null

pub fn cf_string_replace_all(cf_mutable_string_t the_string, cf_string_t replacement) {
    objc.cached_symbol(&g_CFStringReplaceAll, LIBRARY, 'CFStringReplaceAll')
    var call = (&g_CFStringReplaceAll as anyptr) as fn(cf_mutable_string_t, cf_string_t):void
    call(the_string, replacement)
}

anyptr g_CFStringFindAndReplace = null

pub fn cf_string_find_and_replace(cf_mutable_string_t the_string, cf_string_t string_to_find, cf_string_t replacement_string, cf_range_t range_to_search, cf_string_compare_flags_t compare_options):int {
    objc.cached_symbol(&g_CFStringFindAndReplace, LIBRARY, 'CFStringFindAndReplace')
    var call = (&g_CFStringFindAndReplace as anyptr) as fn(cf_mutable_string_t, cf_string_t, cf_string_t, cf_range_t, cf_string_compare_flags_t):int
    return call(the_string, string_to_find, replacement_string, range_to_search, compare_options)
}

anyptr g_CFStringSetExternalCharactersNoCopy = null

pub fn cf_string_set_external_characters_no_copy(cf_mutable_string_t the_string, ptr<u16> chars, int length, int capacity) {
    objc.cached_symbol(&g_CFStringSetExternalCharactersNoCopy, LIBRARY, 'CFStringSetExternalCharactersNoCopy')
    var call = (&g_CFStringSetExternalCharactersNoCopy as anyptr) as fn(cf_mutable_string_t, ptr<u16>, int, int):void
    call(the_string, chars, length, capacity)
}

anyptr g_CFStringPad = null

pub fn cf_string_pad(cf_mutable_string_t the_string, cf_string_t pad_string, int length, int index_into_pad) {
    objc.cached_symbol(&g_CFStringPad, LIBRARY, 'CFStringPad')
    var call = (&g_CFStringPad as anyptr) as fn(cf_mutable_string_t, cf_string_t, int, int):void
    call(the_string, pad_string, length, index_into_pad)
}

anyptr g_CFStringTrim = null

pub fn cf_string_trim(cf_mutable_string_t the_string, cf_string_t trim_string) {
    objc.cached_symbol(&g_CFStringTrim, LIBRARY, 'CFStringTrim')
    var call = (&g_CFStringTrim as anyptr) as fn(cf_mutable_string_t, cf_string_t):void
    call(the_string, trim_string)
}

anyptr g_CFStringTrimWhitespace = null

pub fn cf_string_trim_whitespace(cf_mutable_string_t the_string) {
    objc.cached_symbol(&g_CFStringTrimWhitespace, LIBRARY, 'CFStringTrimWhitespace')
    var call = (&g_CFStringTrimWhitespace as anyptr) as fn(cf_mutable_string_t):void
    call(the_string)
}

anyptr g_CFStringLowercase = null

pub fn cf_string_lowercase(cf_mutable_string_t the_string, cf_locale_t locale) {
    objc.cached_symbol(&g_CFStringLowercase, LIBRARY, 'CFStringLowercase')
    var call = (&g_CFStringLowercase as anyptr) as fn(cf_mutable_string_t, cf_locale_t):void
    call(the_string, locale)
}

anyptr g_CFStringUppercase = null

pub fn cf_string_uppercase(cf_mutable_string_t the_string, cf_locale_t locale) {
    objc.cached_symbol(&g_CFStringUppercase, LIBRARY, 'CFStringUppercase')
    var call = (&g_CFStringUppercase as anyptr) as fn(cf_mutable_string_t, cf_locale_t):void
    call(the_string, locale)
}

anyptr g_CFStringCapitalize = null

pub fn cf_string_capitalize(cf_mutable_string_t the_string, cf_locale_t locale) {
    objc.cached_symbol(&g_CFStringCapitalize, LIBRARY, 'CFStringCapitalize')
    var call = (&g_CFStringCapitalize as anyptr) as fn(cf_mutable_string_t, cf_locale_t):void
    call(the_string, locale)
}

anyptr g_CFStringNormalize = null

pub fn cf_string_normalize(cf_mutable_string_t the_string, cf_string_normalization_form_t the_form) {
    objc.cached_symbol(&g_CFStringNormalize, LIBRARY, 'CFStringNormalize')
    var call = (&g_CFStringNormalize as anyptr) as fn(cf_mutable_string_t, cf_string_normalization_form_t):void
    call(the_string, the_form)
}

anyptr g_CFStringFold = null

pub fn cf_string_fold(cf_mutable_string_t the_string, cf_string_compare_flags_t the_flags, cf_locale_t the_locale) {
    objc.cached_symbol(&g_CFStringFold, LIBRARY, 'CFStringFold')
    var call = (&g_CFStringFold as anyptr) as fn(cf_mutable_string_t, cf_string_compare_flags_t, cf_locale_t):void
    call(the_string, the_flags, the_locale)
}

anyptr g_CFStringTransform = null

pub fn cf_string_transform(cf_mutable_string_t string_, ptr<cf_range_t> range, cf_string_t transform, bool reverse):bool {
    objc.cached_symbol(&g_CFStringTransform, LIBRARY, 'CFStringTransform')
    var call = (&g_CFStringTransform as anyptr) as fn(cf_mutable_string_t, ptr<cf_range_t>, cf_string_t, bool):bool
    return call(string_, range, transform, reverse)
}

anyptr g_kCFStringTransformStripCombiningMarks = null

pub fn cf_string_transform_strip_combining_marks():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformStripCombiningMarks, LIBRARY, 'kCFStringTransformStripCombiningMarks') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformToLatin = null

pub fn cf_string_transform_to_latin():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformToLatin, LIBRARY, 'kCFStringTransformToLatin') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformFullwidthHalfwidth = null

pub fn cf_string_transform_fullwidth_halfwidth():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformFullwidthHalfwidth, LIBRARY, 'kCFStringTransformFullwidthHalfwidth') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformLatinKatakana = null

pub fn cf_string_transform_latin_katakana():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformLatinKatakana, LIBRARY, 'kCFStringTransformLatinKatakana') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformLatinHiragana = null

pub fn cf_string_transform_latin_hiragana():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformLatinHiragana, LIBRARY, 'kCFStringTransformLatinHiragana') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformHiraganaKatakana = null

pub fn cf_string_transform_hiragana_katakana():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformHiraganaKatakana, LIBRARY, 'kCFStringTransformHiraganaKatakana') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformMandarinLatin = null

pub fn cf_string_transform_mandarin_latin():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformMandarinLatin, LIBRARY, 'kCFStringTransformMandarinLatin') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformLatinHangul = null

pub fn cf_string_transform_latin_hangul():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformLatinHangul, LIBRARY, 'kCFStringTransformLatinHangul') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformLatinArabic = null

pub fn cf_string_transform_latin_arabic():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformLatinArabic, LIBRARY, 'kCFStringTransformLatinArabic') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformLatinHebrew = null

pub fn cf_string_transform_latin_hebrew():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformLatinHebrew, LIBRARY, 'kCFStringTransformLatinHebrew') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformLatinThai = null

pub fn cf_string_transform_latin_thai():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformLatinThai, LIBRARY, 'kCFStringTransformLatinThai') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformLatinCyrillic = null

pub fn cf_string_transform_latin_cyrillic():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformLatinCyrillic, LIBRARY, 'kCFStringTransformLatinCyrillic') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformLatinGreek = null

pub fn cf_string_transform_latin_greek():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformLatinGreek, LIBRARY, 'kCFStringTransformLatinGreek') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformToXMLHex = null

pub fn cf_string_transform_to_xml_hex():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformToXMLHex, LIBRARY, 'kCFStringTransformToXMLHex') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformToUnicodeName = null

pub fn cf_string_transform_to_unicode_name():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformToUnicodeName, LIBRARY, 'kCFStringTransformToUnicodeName') as ptr<cf_string_t>)
}

anyptr g_kCFStringTransformStripDiacritics = null

pub fn cf_string_transform_strip_diacritics():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStringTransformStripDiacritics, LIBRARY, 'kCFStringTransformStripDiacritics') as ptr<cf_string_t>)
}

anyptr g_CFStringIsEncodingAvailable = null

pub fn cf_string_is_encoding_available(u32 encoding):bool {
    objc.cached_symbol(&g_CFStringIsEncodingAvailable, LIBRARY, 'CFStringIsEncodingAvailable')
    var call = (&g_CFStringIsEncodingAvailable as anyptr) as fn(u32):bool
    return call(encoding)
}

anyptr g_CFStringGetListOfAvailableEncodings = null

pub fn cf_string_get_list_of_available_encodings():ptr<u32> {
    objc.cached_symbol(&g_CFStringGetListOfAvailableEncodings, LIBRARY, 'CFStringGetListOfAvailableEncodings')
    var call = (&g_CFStringGetListOfAvailableEncodings as anyptr) as fn():ptr<u32>
    return call()
}

anyptr g_CFStringGetNameOfEncoding = null

pub fn cf_string_get_name_of_encoding(u32 encoding):cf_string_t {
    objc.cached_symbol(&g_CFStringGetNameOfEncoding, LIBRARY, 'CFStringGetNameOfEncoding')
    var call = (&g_CFStringGetNameOfEncoding as anyptr) as fn(u32):cf_string_t
    return call(encoding)
}

anyptr g_CFStringConvertEncodingToNSStringEncoding = null

pub fn cf_string_convert_encoding_to_ns_string_encoding(u32 encoding):u64 {
    objc.cached_symbol(&g_CFStringConvertEncodingToNSStringEncoding, LIBRARY, 'CFStringConvertEncodingToNSStringEncoding')
    var call = (&g_CFStringConvertEncodingToNSStringEncoding as anyptr) as fn(u32):u64
    return call(encoding)
}

anyptr g_CFStringConvertNSStringEncodingToEncoding = null

pub fn cf_string_convert_ns_string_encoding_to_encoding(u64 encoding):u32 {
    objc.cached_symbol(&g_CFStringConvertNSStringEncodingToEncoding, LIBRARY, 'CFStringConvertNSStringEncodingToEncoding')
    var call = (&g_CFStringConvertNSStringEncodingToEncoding as anyptr) as fn(u64):u32
    return call(encoding)
}

anyptr g_CFStringConvertEncodingToWindowsCodepage = null

pub fn cf_string_convert_encoding_to_windows_codepage(u32 encoding):u32 {
    objc.cached_symbol(&g_CFStringConvertEncodingToWindowsCodepage, LIBRARY, 'CFStringConvertEncodingToWindowsCodepage')
    var call = (&g_CFStringConvertEncodingToWindowsCodepage as anyptr) as fn(u32):u32
    return call(encoding)
}

anyptr g_CFStringConvertWindowsCodepageToEncoding = null

pub fn cf_string_convert_windows_codepage_to_encoding(u32 codepage):u32 {
    objc.cached_symbol(&g_CFStringConvertWindowsCodepageToEncoding, LIBRARY, 'CFStringConvertWindowsCodepageToEncoding')
    var call = (&g_CFStringConvertWindowsCodepageToEncoding as anyptr) as fn(u32):u32
    return call(codepage)
}

anyptr g_CFStringConvertIANACharSetNameToEncoding = null

pub fn cf_string_convert_iana_char_set_name_to_encoding(cf_string_t the_string):u32 {
    objc.cached_symbol(&g_CFStringConvertIANACharSetNameToEncoding, LIBRARY, 'CFStringConvertIANACharSetNameToEncoding')
    var call = (&g_CFStringConvertIANACharSetNameToEncoding as anyptr) as fn(cf_string_t):u32
    return call(the_string)
}

anyptr g_CFStringConvertEncodingToIANACharSetName = null

pub fn cf_string_convert_encoding_to_iana_char_set_name(u32 encoding):cf_string_t {
    objc.cached_symbol(&g_CFStringConvertEncodingToIANACharSetName, LIBRARY, 'CFStringConvertEncodingToIANACharSetName')
    var call = (&g_CFStringConvertEncodingToIANACharSetName as anyptr) as fn(u32):cf_string_t
    return call(encoding)
}

anyptr g_CFStringGetMostCompatibleMacStringEncoding = null

pub fn cf_string_get_most_compatible_mac_string_encoding(u32 encoding):u32 {
    objc.cached_symbol(&g_CFStringGetMostCompatibleMacStringEncoding, LIBRARY, 'CFStringGetMostCompatibleMacStringEncoding')
    var call = (&g_CFStringGetMostCompatibleMacStringEncoding as anyptr) as fn(u32):u32
    return call(encoding)
}

anyptr g_CFShow = null

pub fn cf_show(anyptr obj) {
    objc.cached_symbol(&g_CFShow, LIBRARY, 'CFShow')
    var call = (&g_CFShow as anyptr) as fn(anyptr):void
    call(obj)
}

anyptr g_CFShowStr = null

pub fn cf_show_str(cf_string_t str) {
    objc.cached_symbol(&g_CFShowStr, LIBRARY, 'CFShowStr')
    var call = (&g_CFShowStr as anyptr) as fn(cf_string_t):void
    call(str)
}

anyptr g___CFStringMakeConstantString = null

pub fn cf_string_make_constant_string(libc.cstr c_str):cf_string_t {
    objc.cached_symbol(&g___CFStringMakeConstantString, LIBRARY, '__CFStringMakeConstantString')
    var call = (&g___CFStringMakeConstantString as anyptr) as fn(libc.cstr):cf_string_t
    return call(c_str)
}

anyptr g_CFTimeZoneGetTypeID = null

pub fn cf_time_zone_get_type_id():u64 {
    objc.cached_symbol(&g_CFTimeZoneGetTypeID, LIBRARY, 'CFTimeZoneGetTypeID')
    var call = (&g_CFTimeZoneGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFTimeZoneCopySystem = null

pub fn cf_time_zone_copy_system():cf_time_zone_t {
    objc.cached_symbol(&g_CFTimeZoneCopySystem, LIBRARY, 'CFTimeZoneCopySystem')
    var call = (&g_CFTimeZoneCopySystem as anyptr) as fn():cf_time_zone_t
    return call()
}

anyptr g_CFTimeZoneResetSystem = null

pub fn cf_time_zone_reset_system() {
    objc.cached_symbol(&g_CFTimeZoneResetSystem, LIBRARY, 'CFTimeZoneResetSystem')
    var call = (&g_CFTimeZoneResetSystem as anyptr) as fn():void
    call()
}

anyptr g_CFTimeZoneCopyDefault = null

pub fn cf_time_zone_copy_default():cf_time_zone_t {
    objc.cached_symbol(&g_CFTimeZoneCopyDefault, LIBRARY, 'CFTimeZoneCopyDefault')
    var call = (&g_CFTimeZoneCopyDefault as anyptr) as fn():cf_time_zone_t
    return call()
}

anyptr g_CFTimeZoneSetDefault = null

pub fn cf_time_zone_set_default(cf_time_zone_t tz) {
    objc.cached_symbol(&g_CFTimeZoneSetDefault, LIBRARY, 'CFTimeZoneSetDefault')
    var call = (&g_CFTimeZoneSetDefault as anyptr) as fn(cf_time_zone_t):void
    call(tz)
}

anyptr g_CFTimeZoneCopyKnownNames = null

pub fn cf_time_zone_copy_known_names():cf_array_t {
    objc.cached_symbol(&g_CFTimeZoneCopyKnownNames, LIBRARY, 'CFTimeZoneCopyKnownNames')
    var call = (&g_CFTimeZoneCopyKnownNames as anyptr) as fn():cf_array_t
    return call()
}

anyptr g_CFTimeZoneCopyAbbreviationDictionary = null

pub fn cf_time_zone_copy_abbreviation_dictionary():cf_dictionary_t {
    objc.cached_symbol(&g_CFTimeZoneCopyAbbreviationDictionary, LIBRARY, 'CFTimeZoneCopyAbbreviationDictionary')
    var call = (&g_CFTimeZoneCopyAbbreviationDictionary as anyptr) as fn():cf_dictionary_t
    return call()
}

anyptr g_CFTimeZoneSetAbbreviationDictionary = null

pub fn cf_time_zone_set_abbreviation_dictionary(cf_dictionary_t dict) {
    objc.cached_symbol(&g_CFTimeZoneSetAbbreviationDictionary, LIBRARY, 'CFTimeZoneSetAbbreviationDictionary')
    var call = (&g_CFTimeZoneSetAbbreviationDictionary as anyptr) as fn(cf_dictionary_t):void
    call(dict)
}

anyptr g_CFTimeZoneCreate = null

pub fn cf_time_zone_create(cf_allocator_t allocator, cf_string_t name, cf_data_t data):cf_time_zone_t {
    objc.cached_symbol(&g_CFTimeZoneCreate, LIBRARY, 'CFTimeZoneCreate')
    var call = (&g_CFTimeZoneCreate as anyptr) as fn(cf_allocator_t, cf_string_t, cf_data_t):cf_time_zone_t
    return call(allocator, name, data)
}

anyptr g_CFTimeZoneCreateWithTimeIntervalFromGMT = null

pub fn cf_time_zone_create_with_time_interval_from_gmt(cf_allocator_t allocator, f64 ti):cf_time_zone_t {
    objc.cached_symbol(&g_CFTimeZoneCreateWithTimeIntervalFromGMT, LIBRARY, 'CFTimeZoneCreateWithTimeIntervalFromGMT')
    var call = (&g_CFTimeZoneCreateWithTimeIntervalFromGMT as anyptr) as fn(cf_allocator_t, f64):cf_time_zone_t
    return call(allocator, ti)
}

anyptr g_CFTimeZoneCreateWithName = null

pub fn cf_time_zone_create_with_name(cf_allocator_t allocator, cf_string_t name, bool try_abbrev):cf_time_zone_t {
    objc.cached_symbol(&g_CFTimeZoneCreateWithName, LIBRARY, 'CFTimeZoneCreateWithName')
    var call = (&g_CFTimeZoneCreateWithName as anyptr) as fn(cf_allocator_t, cf_string_t, bool):cf_time_zone_t
    return call(allocator, name, try_abbrev)
}

anyptr g_CFTimeZoneGetName = null

pub fn cf_time_zone_get_name(cf_time_zone_t tz):cf_string_t {
    objc.cached_symbol(&g_CFTimeZoneGetName, LIBRARY, 'CFTimeZoneGetName')
    var call = (&g_CFTimeZoneGetName as anyptr) as fn(cf_time_zone_t):cf_string_t
    return call(tz)
}

anyptr g_CFTimeZoneGetData = null

pub fn cf_time_zone_get_data(cf_time_zone_t tz):cf_data_t {
    objc.cached_symbol(&g_CFTimeZoneGetData, LIBRARY, 'CFTimeZoneGetData')
    var call = (&g_CFTimeZoneGetData as anyptr) as fn(cf_time_zone_t):cf_data_t
    return call(tz)
}

anyptr g_CFTimeZoneGetSecondsFromGMT = null

pub fn cf_time_zone_get_seconds_from_gmt(cf_time_zone_t tz, f64 at):f64 {
    objc.cached_symbol(&g_CFTimeZoneGetSecondsFromGMT, LIBRARY, 'CFTimeZoneGetSecondsFromGMT')
    var call = (&g_CFTimeZoneGetSecondsFromGMT as anyptr) as fn(cf_time_zone_t, f64):f64
    return call(tz, at)
}

anyptr g_CFTimeZoneCopyAbbreviation = null

pub fn cf_time_zone_copy_abbreviation(cf_time_zone_t tz, f64 at):cf_string_t {
    objc.cached_symbol(&g_CFTimeZoneCopyAbbreviation, LIBRARY, 'CFTimeZoneCopyAbbreviation')
    var call = (&g_CFTimeZoneCopyAbbreviation as anyptr) as fn(cf_time_zone_t, f64):cf_string_t
    return call(tz, at)
}

anyptr g_CFTimeZoneIsDaylightSavingTime = null

pub fn cf_time_zone_is_daylight_saving_time(cf_time_zone_t tz, f64 at):bool {
    objc.cached_symbol(&g_CFTimeZoneIsDaylightSavingTime, LIBRARY, 'CFTimeZoneIsDaylightSavingTime')
    var call = (&g_CFTimeZoneIsDaylightSavingTime as anyptr) as fn(cf_time_zone_t, f64):bool
    return call(tz, at)
}

anyptr g_CFTimeZoneGetDaylightSavingTimeOffset = null

pub fn cf_time_zone_get_daylight_saving_time_offset(cf_time_zone_t tz, f64 at):f64 {
    objc.cached_symbol(&g_CFTimeZoneGetDaylightSavingTimeOffset, LIBRARY, 'CFTimeZoneGetDaylightSavingTimeOffset')
    var call = (&g_CFTimeZoneGetDaylightSavingTimeOffset as anyptr) as fn(cf_time_zone_t, f64):f64
    return call(tz, at)
}

anyptr g_CFTimeZoneGetNextDaylightSavingTimeTransition = null

pub fn cf_time_zone_get_next_daylight_saving_time_transition(cf_time_zone_t tz, f64 at):f64 {
    objc.cached_symbol(&g_CFTimeZoneGetNextDaylightSavingTimeTransition, LIBRARY, 'CFTimeZoneGetNextDaylightSavingTimeTransition')
    var call = (&g_CFTimeZoneGetNextDaylightSavingTimeTransition as anyptr) as fn(cf_time_zone_t, f64):f64
    return call(tz, at)
}

anyptr g_CFTimeZoneCopyLocalizedName = null

pub fn cf_time_zone_copy_localized_name(cf_time_zone_t tz, cf_time_zone_name_style_t style, cf_locale_t locale):cf_string_t {
    objc.cached_symbol(&g_CFTimeZoneCopyLocalizedName, LIBRARY, 'CFTimeZoneCopyLocalizedName')
    var call = (&g_CFTimeZoneCopyLocalizedName as anyptr) as fn(cf_time_zone_t, cf_time_zone_name_style_t, cf_locale_t):cf_string_t
    return call(tz, style, locale)
}

anyptr g_kCFTimeZoneSystemTimeZoneDidChangeNotification = null

pub fn cf_time_zone_system_time_zone_did_change_notification():cf_notification_name_t {
    return *(objc.cached_symbol(&g_kCFTimeZoneSystemTimeZoneDidChangeNotification, LIBRARY, 'kCFTimeZoneSystemTimeZoneDidChangeNotification') as ptr<cf_notification_name_t>)
}

anyptr g_CFCalendarGetTypeID = null

pub fn cf_calendar_get_type_id():u64 {
    objc.cached_symbol(&g_CFCalendarGetTypeID, LIBRARY, 'CFCalendarGetTypeID')
    var call = (&g_CFCalendarGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFCalendarCopyCurrent = null

pub fn cf_calendar_copy_current():cf_calendar_t {
    objc.cached_symbol(&g_CFCalendarCopyCurrent, LIBRARY, 'CFCalendarCopyCurrent')
    var call = (&g_CFCalendarCopyCurrent as anyptr) as fn():cf_calendar_t
    return call()
}

anyptr g_CFCalendarCreateWithIdentifier = null

pub fn cf_calendar_create_with_identifier(cf_allocator_t allocator, cf_calendar_identifier_t identifier):cf_calendar_t {
    objc.cached_symbol(&g_CFCalendarCreateWithIdentifier, LIBRARY, 'CFCalendarCreateWithIdentifier')
    var call = (&g_CFCalendarCreateWithIdentifier as anyptr) as fn(cf_allocator_t, cf_calendar_identifier_t):cf_calendar_t
    return call(allocator, identifier)
}

anyptr g_CFCalendarGetIdentifier = null

pub fn cf_calendar_get_identifier(cf_calendar_t calendar):cf_calendar_identifier_t {
    objc.cached_symbol(&g_CFCalendarGetIdentifier, LIBRARY, 'CFCalendarGetIdentifier')
    var call = (&g_CFCalendarGetIdentifier as anyptr) as fn(cf_calendar_t):cf_calendar_identifier_t
    return call(calendar)
}

anyptr g_CFCalendarCopyLocale = null

pub fn cf_calendar_copy_locale(cf_calendar_t calendar):cf_locale_t {
    objc.cached_symbol(&g_CFCalendarCopyLocale, LIBRARY, 'CFCalendarCopyLocale')
    var call = (&g_CFCalendarCopyLocale as anyptr) as fn(cf_calendar_t):cf_locale_t
    return call(calendar)
}

anyptr g_CFCalendarSetLocale = null

pub fn cf_calendar_set_locale(cf_calendar_t calendar, cf_locale_t locale) {
    objc.cached_symbol(&g_CFCalendarSetLocale, LIBRARY, 'CFCalendarSetLocale')
    var call = (&g_CFCalendarSetLocale as anyptr) as fn(cf_calendar_t, cf_locale_t):void
    call(calendar, locale)
}

anyptr g_CFCalendarCopyTimeZone = null

pub fn cf_calendar_copy_time_zone(cf_calendar_t calendar):cf_time_zone_t {
    objc.cached_symbol(&g_CFCalendarCopyTimeZone, LIBRARY, 'CFCalendarCopyTimeZone')
    var call = (&g_CFCalendarCopyTimeZone as anyptr) as fn(cf_calendar_t):cf_time_zone_t
    return call(calendar)
}

anyptr g_CFCalendarSetTimeZone = null

pub fn cf_calendar_set_time_zone(cf_calendar_t calendar, cf_time_zone_t tz) {
    objc.cached_symbol(&g_CFCalendarSetTimeZone, LIBRARY, 'CFCalendarSetTimeZone')
    var call = (&g_CFCalendarSetTimeZone as anyptr) as fn(cf_calendar_t, cf_time_zone_t):void
    call(calendar, tz)
}

anyptr g_CFCalendarGetFirstWeekday = null

pub fn cf_calendar_get_first_weekday(cf_calendar_t calendar):int {
    objc.cached_symbol(&g_CFCalendarGetFirstWeekday, LIBRARY, 'CFCalendarGetFirstWeekday')
    var call = (&g_CFCalendarGetFirstWeekday as anyptr) as fn(cf_calendar_t):int
    return call(calendar)
}

anyptr g_CFCalendarSetFirstWeekday = null

pub fn cf_calendar_set_first_weekday(cf_calendar_t calendar, int wkdy) {
    objc.cached_symbol(&g_CFCalendarSetFirstWeekday, LIBRARY, 'CFCalendarSetFirstWeekday')
    var call = (&g_CFCalendarSetFirstWeekday as anyptr) as fn(cf_calendar_t, int):void
    call(calendar, wkdy)
}

anyptr g_CFCalendarGetMinimumDaysInFirstWeek = null

pub fn cf_calendar_get_minimum_days_in_first_week(cf_calendar_t calendar):int {
    objc.cached_symbol(&g_CFCalendarGetMinimumDaysInFirstWeek, LIBRARY, 'CFCalendarGetMinimumDaysInFirstWeek')
    var call = (&g_CFCalendarGetMinimumDaysInFirstWeek as anyptr) as fn(cf_calendar_t):int
    return call(calendar)
}

anyptr g_CFCalendarSetMinimumDaysInFirstWeek = null

pub fn cf_calendar_set_minimum_days_in_first_week(cf_calendar_t calendar, int mwd) {
    objc.cached_symbol(&g_CFCalendarSetMinimumDaysInFirstWeek, LIBRARY, 'CFCalendarSetMinimumDaysInFirstWeek')
    var call = (&g_CFCalendarSetMinimumDaysInFirstWeek as anyptr) as fn(cf_calendar_t, int):void
    call(calendar, mwd)
}

anyptr g_CFCalendarGetMinimumRangeOfUnit = null

pub fn cf_calendar_get_minimum_range_of_unit(cf_calendar_t calendar, cf_calendar_unit_t unit):cf_range_t {
    objc.cached_symbol(&g_CFCalendarGetMinimumRangeOfUnit, LIBRARY, 'CFCalendarGetMinimumRangeOfUnit')
    var call = (&g_CFCalendarGetMinimumRangeOfUnit as anyptr) as fn(cf_calendar_t, cf_calendar_unit_t):cf_range_t
    return call(calendar, unit)
}

anyptr g_CFCalendarGetMaximumRangeOfUnit = null

pub fn cf_calendar_get_maximum_range_of_unit(cf_calendar_t calendar, cf_calendar_unit_t unit):cf_range_t {
    objc.cached_symbol(&g_CFCalendarGetMaximumRangeOfUnit, LIBRARY, 'CFCalendarGetMaximumRangeOfUnit')
    var call = (&g_CFCalendarGetMaximumRangeOfUnit as anyptr) as fn(cf_calendar_t, cf_calendar_unit_t):cf_range_t
    return call(calendar, unit)
}

anyptr g_CFCalendarGetRangeOfUnit = null

pub fn cf_calendar_get_range_of_unit(cf_calendar_t calendar, cf_calendar_unit_t smaller_unit, cf_calendar_unit_t bigger_unit, f64 at):cf_range_t {
    objc.cached_symbol(&g_CFCalendarGetRangeOfUnit, LIBRARY, 'CFCalendarGetRangeOfUnit')
    var call = (&g_CFCalendarGetRangeOfUnit as anyptr) as fn(cf_calendar_t, cf_calendar_unit_t, cf_calendar_unit_t, f64):cf_range_t
    return call(calendar, smaller_unit, bigger_unit, at)
}

anyptr g_CFCalendarGetOrdinalityOfUnit = null

pub fn cf_calendar_get_ordinality_of_unit(cf_calendar_t calendar, cf_calendar_unit_t smaller_unit, cf_calendar_unit_t bigger_unit, f64 at):int {
    objc.cached_symbol(&g_CFCalendarGetOrdinalityOfUnit, LIBRARY, 'CFCalendarGetOrdinalityOfUnit')
    var call = (&g_CFCalendarGetOrdinalityOfUnit as anyptr) as fn(cf_calendar_t, cf_calendar_unit_t, cf_calendar_unit_t, f64):int
    return call(calendar, smaller_unit, bigger_unit, at)
}

anyptr g_CFCalendarGetTimeRangeOfUnit = null

pub fn cf_calendar_get_time_range_of_unit(cf_calendar_t calendar, cf_calendar_unit_t unit, f64 at, ptr<f64> startp, ptr<f64> tip):bool {
    objc.cached_symbol(&g_CFCalendarGetTimeRangeOfUnit, LIBRARY, 'CFCalendarGetTimeRangeOfUnit')
    var call = (&g_CFCalendarGetTimeRangeOfUnit as anyptr) as fn(cf_calendar_t, cf_calendar_unit_t, f64, ptr<f64>, ptr<f64>):bool
    return call(calendar, unit, at, startp, tip)
}

anyptr g_CFDateFormatterCreateDateFormatFromTemplate = null

pub fn cf_date_formatter_create_date_format_from_template(cf_allocator_t allocator, cf_string_t tmplate, u64 options, cf_locale_t locale):cf_string_t {
    objc.cached_symbol(&g_CFDateFormatterCreateDateFormatFromTemplate, LIBRARY, 'CFDateFormatterCreateDateFormatFromTemplate')
    var call = (&g_CFDateFormatterCreateDateFormatFromTemplate as anyptr) as fn(cf_allocator_t, cf_string_t, u64, cf_locale_t):cf_string_t
    return call(allocator, tmplate, options, locale)
}

anyptr g_CFDateFormatterGetTypeID = null

pub fn cf_date_formatter_get_type_id():u64 {
    objc.cached_symbol(&g_CFDateFormatterGetTypeID, LIBRARY, 'CFDateFormatterGetTypeID')
    var call = (&g_CFDateFormatterGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFDateFormatterCreateISO8601Formatter = null

pub fn cf_date_formatter_create_iso8601_formatter(cf_allocator_t allocator, cf_iso8601_date_format_options_t format_options):cf_date_formatter_t {
    objc.cached_symbol(&g_CFDateFormatterCreateISO8601Formatter, LIBRARY, 'CFDateFormatterCreateISO8601Formatter')
    var call = (&g_CFDateFormatterCreateISO8601Formatter as anyptr) as fn(cf_allocator_t, cf_iso8601_date_format_options_t):cf_date_formatter_t
    return call(allocator, format_options)
}

anyptr g_CFDateFormatterCreate = null

pub fn cf_date_formatter_create(cf_allocator_t allocator, cf_locale_t locale, cf_date_formatter_style_t date_style, cf_date_formatter_style_t time_style):cf_date_formatter_t {
    objc.cached_symbol(&g_CFDateFormatterCreate, LIBRARY, 'CFDateFormatterCreate')
    var call = (&g_CFDateFormatterCreate as anyptr) as fn(cf_allocator_t, cf_locale_t, cf_date_formatter_style_t, cf_date_formatter_style_t):cf_date_formatter_t
    return call(allocator, locale, date_style, time_style)
}

anyptr g_CFDateFormatterGetLocale = null

pub fn cf_date_formatter_get_locale(cf_date_formatter_t formatter):cf_locale_t {
    objc.cached_symbol(&g_CFDateFormatterGetLocale, LIBRARY, 'CFDateFormatterGetLocale')
    var call = (&g_CFDateFormatterGetLocale as anyptr) as fn(cf_date_formatter_t):cf_locale_t
    return call(formatter)
}

anyptr g_CFDateFormatterGetDateStyle = null

pub fn cf_date_formatter_get_date_style(cf_date_formatter_t formatter):cf_date_formatter_style_t {
    objc.cached_symbol(&g_CFDateFormatterGetDateStyle, LIBRARY, 'CFDateFormatterGetDateStyle')
    var call = (&g_CFDateFormatterGetDateStyle as anyptr) as fn(cf_date_formatter_t):cf_date_formatter_style_t
    return call(formatter)
}

anyptr g_CFDateFormatterGetTimeStyle = null

pub fn cf_date_formatter_get_time_style(cf_date_formatter_t formatter):cf_date_formatter_style_t {
    objc.cached_symbol(&g_CFDateFormatterGetTimeStyle, LIBRARY, 'CFDateFormatterGetTimeStyle')
    var call = (&g_CFDateFormatterGetTimeStyle as anyptr) as fn(cf_date_formatter_t):cf_date_formatter_style_t
    return call(formatter)
}

anyptr g_CFDateFormatterGetFormat = null

pub fn cf_date_formatter_get_format(cf_date_formatter_t formatter):cf_string_t {
    objc.cached_symbol(&g_CFDateFormatterGetFormat, LIBRARY, 'CFDateFormatterGetFormat')
    var call = (&g_CFDateFormatterGetFormat as anyptr) as fn(cf_date_formatter_t):cf_string_t
    return call(formatter)
}

anyptr g_CFDateFormatterSetFormat = null

pub fn cf_date_formatter_set_format(cf_date_formatter_t formatter, cf_string_t format_string) {
    objc.cached_symbol(&g_CFDateFormatterSetFormat, LIBRARY, 'CFDateFormatterSetFormat')
    var call = (&g_CFDateFormatterSetFormat as anyptr) as fn(cf_date_formatter_t, cf_string_t):void
    call(formatter, format_string)
}

anyptr g_CFDateFormatterCreateStringWithDate = null

pub fn cf_date_formatter_create_string_with_date(cf_allocator_t allocator, cf_date_formatter_t formatter, cf_date_t date):cf_string_t {
    objc.cached_symbol(&g_CFDateFormatterCreateStringWithDate, LIBRARY, 'CFDateFormatterCreateStringWithDate')
    var call = (&g_CFDateFormatterCreateStringWithDate as anyptr) as fn(cf_allocator_t, cf_date_formatter_t, cf_date_t):cf_string_t
    return call(allocator, formatter, date)
}

anyptr g_CFDateFormatterCreateStringWithAbsoluteTime = null

pub fn cf_date_formatter_create_string_with_absolute_time(cf_allocator_t allocator, cf_date_formatter_t formatter, f64 at):cf_string_t {
    objc.cached_symbol(&g_CFDateFormatterCreateStringWithAbsoluteTime, LIBRARY, 'CFDateFormatterCreateStringWithAbsoluteTime')
    var call = (&g_CFDateFormatterCreateStringWithAbsoluteTime as anyptr) as fn(cf_allocator_t, cf_date_formatter_t, f64):cf_string_t
    return call(allocator, formatter, at)
}

anyptr g_CFDateFormatterCreateDateFromString = null

pub fn cf_date_formatter_create_date_from_string(cf_allocator_t allocator, cf_date_formatter_t formatter, cf_string_t string_, ptr<cf_range_t> rangep):cf_date_t {
    objc.cached_symbol(&g_CFDateFormatterCreateDateFromString, LIBRARY, 'CFDateFormatterCreateDateFromString')
    var call = (&g_CFDateFormatterCreateDateFromString as anyptr) as fn(cf_allocator_t, cf_date_formatter_t, cf_string_t, ptr<cf_range_t>):cf_date_t
    return call(allocator, formatter, string_, rangep)
}

anyptr g_CFDateFormatterGetAbsoluteTimeFromString = null

pub fn cf_date_formatter_get_absolute_time_from_string(cf_date_formatter_t formatter, cf_string_t string_, ptr<cf_range_t> rangep, ptr<f64> atp):bool {
    objc.cached_symbol(&g_CFDateFormatterGetAbsoluteTimeFromString, LIBRARY, 'CFDateFormatterGetAbsoluteTimeFromString')
    var call = (&g_CFDateFormatterGetAbsoluteTimeFromString as anyptr) as fn(cf_date_formatter_t, cf_string_t, ptr<cf_range_t>, ptr<f64>):bool
    return call(formatter, string_, rangep, atp)
}

anyptr g_CFDateFormatterSetProperty = null

pub fn cf_date_formatter_set_property(cf_date_formatter_t formatter, cf_string_t key, anyptr value) {
    objc.cached_symbol(&g_CFDateFormatterSetProperty, LIBRARY, 'CFDateFormatterSetProperty')
    var call = (&g_CFDateFormatterSetProperty as anyptr) as fn(cf_date_formatter_t, cf_string_t, anyptr):void
    call(formatter, key, value)
}

anyptr g_CFDateFormatterCopyProperty = null

pub fn cf_date_formatter_copy_property(cf_date_formatter_t formatter, cf_date_formatter_key_t key):anyptr {
    objc.cached_symbol(&g_CFDateFormatterCopyProperty, LIBRARY, 'CFDateFormatterCopyProperty')
    var call = (&g_CFDateFormatterCopyProperty as anyptr) as fn(cf_date_formatter_t, cf_date_formatter_key_t):anyptr
    return call(formatter, key)
}

anyptr g_kCFDateFormatterIsLenient = null

pub fn cf_date_formatter_is_lenient():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterIsLenient, LIBRARY, 'kCFDateFormatterIsLenient') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterTimeZone = null

pub fn cf_date_formatter_time_zone():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterTimeZone, LIBRARY, 'kCFDateFormatterTimeZone') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterCalendarName = null

pub fn cf_date_formatter_calendar_name():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterCalendarName, LIBRARY, 'kCFDateFormatterCalendarName') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterDefaultFormat = null

pub fn cf_date_formatter_default_format():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterDefaultFormat, LIBRARY, 'kCFDateFormatterDefaultFormat') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterTwoDigitStartDate = null

pub fn cf_date_formatter_two_digit_start_date():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterTwoDigitStartDate, LIBRARY, 'kCFDateFormatterTwoDigitStartDate') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterDefaultDate = null

pub fn cf_date_formatter_default_date():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterDefaultDate, LIBRARY, 'kCFDateFormatterDefaultDate') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterCalendar = null

pub fn cf_date_formatter_calendar():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterCalendar, LIBRARY, 'kCFDateFormatterCalendar') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterEraSymbols = null

pub fn cf_date_formatter_era_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterEraSymbols, LIBRARY, 'kCFDateFormatterEraSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterMonthSymbols = null

pub fn cf_date_formatter_month_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterMonthSymbols, LIBRARY, 'kCFDateFormatterMonthSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterShortMonthSymbols = null

pub fn cf_date_formatter_short_month_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterShortMonthSymbols, LIBRARY, 'kCFDateFormatterShortMonthSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterWeekdaySymbols = null

pub fn cf_date_formatter_weekday_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterWeekdaySymbols, LIBRARY, 'kCFDateFormatterWeekdaySymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterShortWeekdaySymbols = null

pub fn cf_date_formatter_short_weekday_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterShortWeekdaySymbols, LIBRARY, 'kCFDateFormatterShortWeekdaySymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterAMSymbol = null

pub fn cf_date_formatter_am_symbol():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterAMSymbol, LIBRARY, 'kCFDateFormatterAMSymbol') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterPMSymbol = null

pub fn cf_date_formatter_pm_symbol():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterPMSymbol, LIBRARY, 'kCFDateFormatterPMSymbol') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterLongEraSymbols = null

pub fn cf_date_formatter_long_era_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterLongEraSymbols, LIBRARY, 'kCFDateFormatterLongEraSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterVeryShortMonthSymbols = null

pub fn cf_date_formatter_very_short_month_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterVeryShortMonthSymbols, LIBRARY, 'kCFDateFormatterVeryShortMonthSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterStandaloneMonthSymbols = null

pub fn cf_date_formatter_standalone_month_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterStandaloneMonthSymbols, LIBRARY, 'kCFDateFormatterStandaloneMonthSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterShortStandaloneMonthSymbols = null

pub fn cf_date_formatter_short_standalone_month_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterShortStandaloneMonthSymbols, LIBRARY, 'kCFDateFormatterShortStandaloneMonthSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterVeryShortStandaloneMonthSymbols = null

pub fn cf_date_formatter_very_short_standalone_month_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterVeryShortStandaloneMonthSymbols, LIBRARY, 'kCFDateFormatterVeryShortStandaloneMonthSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterVeryShortWeekdaySymbols = null

pub fn cf_date_formatter_very_short_weekday_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterVeryShortWeekdaySymbols, LIBRARY, 'kCFDateFormatterVeryShortWeekdaySymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterStandaloneWeekdaySymbols = null

pub fn cf_date_formatter_standalone_weekday_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterStandaloneWeekdaySymbols, LIBRARY, 'kCFDateFormatterStandaloneWeekdaySymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterShortStandaloneWeekdaySymbols = null

pub fn cf_date_formatter_short_standalone_weekday_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterShortStandaloneWeekdaySymbols, LIBRARY, 'kCFDateFormatterShortStandaloneWeekdaySymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterVeryShortStandaloneWeekdaySymbols = null

pub fn cf_date_formatter_very_short_standalone_weekday_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterVeryShortStandaloneWeekdaySymbols, LIBRARY, 'kCFDateFormatterVeryShortStandaloneWeekdaySymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterQuarterSymbols = null

pub fn cf_date_formatter_quarter_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterQuarterSymbols, LIBRARY, 'kCFDateFormatterQuarterSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterShortQuarterSymbols = null

pub fn cf_date_formatter_short_quarter_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterShortQuarterSymbols, LIBRARY, 'kCFDateFormatterShortQuarterSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterStandaloneQuarterSymbols = null

pub fn cf_date_formatter_standalone_quarter_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterStandaloneQuarterSymbols, LIBRARY, 'kCFDateFormatterStandaloneQuarterSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterShortStandaloneQuarterSymbols = null

pub fn cf_date_formatter_short_standalone_quarter_symbols():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterShortStandaloneQuarterSymbols, LIBRARY, 'kCFDateFormatterShortStandaloneQuarterSymbols') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterGregorianStartDate = null

pub fn cf_date_formatter_gregorian_start_date():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterGregorianStartDate, LIBRARY, 'kCFDateFormatterGregorianStartDate') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFDateFormatterDoesRelativeDateFormattingKey = null

pub fn cf_date_formatter_does_relative_date_formatting_key():cf_date_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFDateFormatterDoesRelativeDateFormattingKey, LIBRARY, 'kCFDateFormatterDoesRelativeDateFormattingKey') as ptr<cf_date_formatter_key_t>)
}

anyptr g_kCFBooleanTrue = null

pub fn cf_boolean_true():cf_boolean_t {
    return *(objc.cached_symbol(&g_kCFBooleanTrue, LIBRARY, 'kCFBooleanTrue') as ptr<cf_boolean_t>)
}

anyptr g_kCFBooleanFalse = null

pub fn cf_boolean_false():cf_boolean_t {
    return *(objc.cached_symbol(&g_kCFBooleanFalse, LIBRARY, 'kCFBooleanFalse') as ptr<cf_boolean_t>)
}

anyptr g_CFBooleanGetTypeID = null

pub fn cf_boolean_get_type_id():u64 {
    objc.cached_symbol(&g_CFBooleanGetTypeID, LIBRARY, 'CFBooleanGetTypeID')
    var call = (&g_CFBooleanGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFBooleanGetValue = null

pub fn cf_boolean_get_value(cf_boolean_t boolean):bool {
    objc.cached_symbol(&g_CFBooleanGetValue, LIBRARY, 'CFBooleanGetValue')
    var call = (&g_CFBooleanGetValue as anyptr) as fn(cf_boolean_t):bool
    return call(boolean)
}

anyptr g_kCFNumberPositiveInfinity = null

pub fn cf_number_positive_infinity():cf_number_t {
    return *(objc.cached_symbol(&g_kCFNumberPositiveInfinity, LIBRARY, 'kCFNumberPositiveInfinity') as ptr<cf_number_t>)
}

anyptr g_kCFNumberNegativeInfinity = null

pub fn cf_number_negative_infinity():cf_number_t {
    return *(objc.cached_symbol(&g_kCFNumberNegativeInfinity, LIBRARY, 'kCFNumberNegativeInfinity') as ptr<cf_number_t>)
}

anyptr g_kCFNumberNaN = null

pub fn cf_number_na_n():cf_number_t {
    return *(objc.cached_symbol(&g_kCFNumberNaN, LIBRARY, 'kCFNumberNaN') as ptr<cf_number_t>)
}

anyptr g_CFNumberGetTypeID = null

pub fn cf_number_get_type_id():u64 {
    objc.cached_symbol(&g_CFNumberGetTypeID, LIBRARY, 'CFNumberGetTypeID')
    var call = (&g_CFNumberGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFNumberCreate = null

pub fn cf_number_create(cf_allocator_t allocator, cf_number_type_t the_type, anyptr value_ptr):cf_number_t {
    objc.cached_symbol(&g_CFNumberCreate, LIBRARY, 'CFNumberCreate')
    var call = (&g_CFNumberCreate as anyptr) as fn(cf_allocator_t, cf_number_type_t, anyptr):cf_number_t
    return call(allocator, the_type, value_ptr)
}

anyptr g_CFNumberGetType = null

pub fn cf_number_get_type(cf_number_t number):cf_number_type_t {
    objc.cached_symbol(&g_CFNumberGetType, LIBRARY, 'CFNumberGetType')
    var call = (&g_CFNumberGetType as anyptr) as fn(cf_number_t):cf_number_type_t
    return call(number)
}

anyptr g_CFNumberGetByteSize = null

pub fn cf_number_get_byte_size(cf_number_t number):int {
    objc.cached_symbol(&g_CFNumberGetByteSize, LIBRARY, 'CFNumberGetByteSize')
    var call = (&g_CFNumberGetByteSize as anyptr) as fn(cf_number_t):int
    return call(number)
}

anyptr g_CFNumberIsFloatType = null

pub fn cf_number_is_float_type(cf_number_t number):bool {
    objc.cached_symbol(&g_CFNumberIsFloatType, LIBRARY, 'CFNumberIsFloatType')
    var call = (&g_CFNumberIsFloatType as anyptr) as fn(cf_number_t):bool
    return call(number)
}

anyptr g_CFNumberGetValue = null

pub fn cf_number_get_value(cf_number_t number, cf_number_type_t the_type, anyptr value_ptr):bool {
    objc.cached_symbol(&g_CFNumberGetValue, LIBRARY, 'CFNumberGetValue')
    var call = (&g_CFNumberGetValue as anyptr) as fn(cf_number_t, cf_number_type_t, anyptr):bool
    return call(number, the_type, value_ptr)
}

anyptr g_CFNumberCompare = null

pub fn cf_number_compare(cf_number_t number, cf_number_t other_number, anyptr context):cf_comparison_result_t {
    objc.cached_symbol(&g_CFNumberCompare, LIBRARY, 'CFNumberCompare')
    var call = (&g_CFNumberCompare as anyptr) as fn(cf_number_t, cf_number_t, anyptr):cf_comparison_result_t
    return call(number, other_number, context)
}

anyptr g_CFNumberFormatterGetTypeID = null

pub fn cf_number_formatter_get_type_id():u64 {
    objc.cached_symbol(&g_CFNumberFormatterGetTypeID, LIBRARY, 'CFNumberFormatterGetTypeID')
    var call = (&g_CFNumberFormatterGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFNumberFormatterCreate = null

pub fn cf_number_formatter_create(cf_allocator_t allocator, cf_locale_t locale, cf_number_formatter_style_t style):cf_number_formatter_t {
    objc.cached_symbol(&g_CFNumberFormatterCreate, LIBRARY, 'CFNumberFormatterCreate')
    var call = (&g_CFNumberFormatterCreate as anyptr) as fn(cf_allocator_t, cf_locale_t, cf_number_formatter_style_t):cf_number_formatter_t
    return call(allocator, locale, style)
}

anyptr g_CFNumberFormatterGetLocale = null

pub fn cf_number_formatter_get_locale(cf_number_formatter_t formatter):cf_locale_t {
    objc.cached_symbol(&g_CFNumberFormatterGetLocale, LIBRARY, 'CFNumberFormatterGetLocale')
    var call = (&g_CFNumberFormatterGetLocale as anyptr) as fn(cf_number_formatter_t):cf_locale_t
    return call(formatter)
}

anyptr g_CFNumberFormatterGetStyle = null

pub fn cf_number_formatter_get_style(cf_number_formatter_t formatter):cf_number_formatter_style_t {
    objc.cached_symbol(&g_CFNumberFormatterGetStyle, LIBRARY, 'CFNumberFormatterGetStyle')
    var call = (&g_CFNumberFormatterGetStyle as anyptr) as fn(cf_number_formatter_t):cf_number_formatter_style_t
    return call(formatter)
}

anyptr g_CFNumberFormatterGetFormat = null

pub fn cf_number_formatter_get_format(cf_number_formatter_t formatter):cf_string_t {
    objc.cached_symbol(&g_CFNumberFormatterGetFormat, LIBRARY, 'CFNumberFormatterGetFormat')
    var call = (&g_CFNumberFormatterGetFormat as anyptr) as fn(cf_number_formatter_t):cf_string_t
    return call(formatter)
}

anyptr g_CFNumberFormatterSetFormat = null

pub fn cf_number_formatter_set_format(cf_number_formatter_t formatter, cf_string_t format_string) {
    objc.cached_symbol(&g_CFNumberFormatterSetFormat, LIBRARY, 'CFNumberFormatterSetFormat')
    var call = (&g_CFNumberFormatterSetFormat as anyptr) as fn(cf_number_formatter_t, cf_string_t):void
    call(formatter, format_string)
}

anyptr g_CFNumberFormatterCreateStringWithNumber = null

pub fn cf_number_formatter_create_string_with_number(cf_allocator_t allocator, cf_number_formatter_t formatter, cf_number_t number):cf_string_t {
    objc.cached_symbol(&g_CFNumberFormatterCreateStringWithNumber, LIBRARY, 'CFNumberFormatterCreateStringWithNumber')
    var call = (&g_CFNumberFormatterCreateStringWithNumber as anyptr) as fn(cf_allocator_t, cf_number_formatter_t, cf_number_t):cf_string_t
    return call(allocator, formatter, number)
}

anyptr g_CFNumberFormatterCreateStringWithValue = null

pub fn cf_number_formatter_create_string_with_value(cf_allocator_t allocator, cf_number_formatter_t formatter, cf_number_type_t number_type, anyptr value_ptr):cf_string_t {
    objc.cached_symbol(&g_CFNumberFormatterCreateStringWithValue, LIBRARY, 'CFNumberFormatterCreateStringWithValue')
    var call = (&g_CFNumberFormatterCreateStringWithValue as anyptr) as fn(cf_allocator_t, cf_number_formatter_t, cf_number_type_t, anyptr):cf_string_t
    return call(allocator, formatter, number_type, value_ptr)
}

anyptr g_CFNumberFormatterCreateNumberFromString = null

pub fn cf_number_formatter_create_number_from_string(cf_allocator_t allocator, cf_number_formatter_t formatter, cf_string_t string_, ptr<cf_range_t> rangep, u64 options):cf_number_t {
    objc.cached_symbol(&g_CFNumberFormatterCreateNumberFromString, LIBRARY, 'CFNumberFormatterCreateNumberFromString')
    var call = (&g_CFNumberFormatterCreateNumberFromString as anyptr) as fn(cf_allocator_t, cf_number_formatter_t, cf_string_t, ptr<cf_range_t>, u64):cf_number_t
    return call(allocator, formatter, string_, rangep, options)
}

anyptr g_CFNumberFormatterGetValueFromString = null

pub fn cf_number_formatter_get_value_from_string(cf_number_formatter_t formatter, cf_string_t string_, ptr<cf_range_t> rangep, cf_number_type_t number_type, anyptr value_ptr):bool {
    objc.cached_symbol(&g_CFNumberFormatterGetValueFromString, LIBRARY, 'CFNumberFormatterGetValueFromString')
    var call = (&g_CFNumberFormatterGetValueFromString as anyptr) as fn(cf_number_formatter_t, cf_string_t, ptr<cf_range_t>, cf_number_type_t, anyptr):bool
    return call(formatter, string_, rangep, number_type, value_ptr)
}

anyptr g_CFNumberFormatterSetProperty = null

pub fn cf_number_formatter_set_property(cf_number_formatter_t formatter, cf_number_formatter_key_t key, anyptr value) {
    objc.cached_symbol(&g_CFNumberFormatterSetProperty, LIBRARY, 'CFNumberFormatterSetProperty')
    var call = (&g_CFNumberFormatterSetProperty as anyptr) as fn(cf_number_formatter_t, cf_number_formatter_key_t, anyptr):void
    call(formatter, key, value)
}

anyptr g_CFNumberFormatterCopyProperty = null

pub fn cf_number_formatter_copy_property(cf_number_formatter_t formatter, cf_number_formatter_key_t key):anyptr {
    objc.cached_symbol(&g_CFNumberFormatterCopyProperty, LIBRARY, 'CFNumberFormatterCopyProperty')
    var call = (&g_CFNumberFormatterCopyProperty as anyptr) as fn(cf_number_formatter_t, cf_number_formatter_key_t):anyptr
    return call(formatter, key)
}

anyptr g_kCFNumberFormatterCurrencyCode = null

pub fn cf_number_formatter_currency_code():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterCurrencyCode, LIBRARY, 'kCFNumberFormatterCurrencyCode') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterDecimalSeparator = null

pub fn cf_number_formatter_decimal_separator():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterDecimalSeparator, LIBRARY, 'kCFNumberFormatterDecimalSeparator') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterCurrencyDecimalSeparator = null

pub fn cf_number_formatter_currency_decimal_separator():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterCurrencyDecimalSeparator, LIBRARY, 'kCFNumberFormatterCurrencyDecimalSeparator') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterAlwaysShowDecimalSeparator = null

pub fn cf_number_formatter_always_show_decimal_separator():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterAlwaysShowDecimalSeparator, LIBRARY, 'kCFNumberFormatterAlwaysShowDecimalSeparator') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterGroupingSeparator = null

pub fn cf_number_formatter_grouping_separator():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterGroupingSeparator, LIBRARY, 'kCFNumberFormatterGroupingSeparator') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterUseGroupingSeparator = null

pub fn cf_number_formatter_use_grouping_separator():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterUseGroupingSeparator, LIBRARY, 'kCFNumberFormatterUseGroupingSeparator') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterPercentSymbol = null

pub fn cf_number_formatter_percent_symbol():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterPercentSymbol, LIBRARY, 'kCFNumberFormatterPercentSymbol') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterZeroSymbol = null

pub fn cf_number_formatter_zero_symbol():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterZeroSymbol, LIBRARY, 'kCFNumberFormatterZeroSymbol') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterNaNSymbol = null

pub fn cf_number_formatter_na_n_symbol():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterNaNSymbol, LIBRARY, 'kCFNumberFormatterNaNSymbol') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterInfinitySymbol = null

pub fn cf_number_formatter_infinity_symbol():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterInfinitySymbol, LIBRARY, 'kCFNumberFormatterInfinitySymbol') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMinusSign = null

pub fn cf_number_formatter_minus_sign():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterMinusSign, LIBRARY, 'kCFNumberFormatterMinusSign') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterPlusSign = null

pub fn cf_number_formatter_plus_sign():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterPlusSign, LIBRARY, 'kCFNumberFormatterPlusSign') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterCurrencySymbol = null

pub fn cf_number_formatter_currency_symbol():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterCurrencySymbol, LIBRARY, 'kCFNumberFormatterCurrencySymbol') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterExponentSymbol = null

pub fn cf_number_formatter_exponent_symbol():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterExponentSymbol, LIBRARY, 'kCFNumberFormatterExponentSymbol') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMinIntegerDigits = null

pub fn cf_number_formatter_min_integer_digits():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterMinIntegerDigits, LIBRARY, 'kCFNumberFormatterMinIntegerDigits') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMaxIntegerDigits = null

pub fn cf_number_formatter_max_integer_digits():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterMaxIntegerDigits, LIBRARY, 'kCFNumberFormatterMaxIntegerDigits') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMinFractionDigits = null

pub fn cf_number_formatter_min_fraction_digits():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterMinFractionDigits, LIBRARY, 'kCFNumberFormatterMinFractionDigits') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMaxFractionDigits = null

pub fn cf_number_formatter_max_fraction_digits():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterMaxFractionDigits, LIBRARY, 'kCFNumberFormatterMaxFractionDigits') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterGroupingSize = null

pub fn cf_number_formatter_grouping_size():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterGroupingSize, LIBRARY, 'kCFNumberFormatterGroupingSize') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterSecondaryGroupingSize = null

pub fn cf_number_formatter_secondary_grouping_size():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterSecondaryGroupingSize, LIBRARY, 'kCFNumberFormatterSecondaryGroupingSize') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterRoundingMode = null

pub fn cf_number_formatter_rounding_mode():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterRoundingMode, LIBRARY, 'kCFNumberFormatterRoundingMode') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterRoundingIncrement = null

pub fn cf_number_formatter_rounding_increment():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterRoundingIncrement, LIBRARY, 'kCFNumberFormatterRoundingIncrement') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterFormatWidth = null

pub fn cf_number_formatter_format_width():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterFormatWidth, LIBRARY, 'kCFNumberFormatterFormatWidth') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterPaddingPosition = null

pub fn cf_number_formatter_padding_position():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterPaddingPosition, LIBRARY, 'kCFNumberFormatterPaddingPosition') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterPaddingCharacter = null

pub fn cf_number_formatter_padding_character():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterPaddingCharacter, LIBRARY, 'kCFNumberFormatterPaddingCharacter') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterDefaultFormat = null

pub fn cf_number_formatter_default_format():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterDefaultFormat, LIBRARY, 'kCFNumberFormatterDefaultFormat') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMultiplier = null

pub fn cf_number_formatter_multiplier():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterMultiplier, LIBRARY, 'kCFNumberFormatterMultiplier') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterPositivePrefix = null

pub fn cf_number_formatter_positive_prefix():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterPositivePrefix, LIBRARY, 'kCFNumberFormatterPositivePrefix') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterPositiveSuffix = null

pub fn cf_number_formatter_positive_suffix():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterPositiveSuffix, LIBRARY, 'kCFNumberFormatterPositiveSuffix') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterNegativePrefix = null

pub fn cf_number_formatter_negative_prefix():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterNegativePrefix, LIBRARY, 'kCFNumberFormatterNegativePrefix') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterNegativeSuffix = null

pub fn cf_number_formatter_negative_suffix():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterNegativeSuffix, LIBRARY, 'kCFNumberFormatterNegativeSuffix') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterPerMillSymbol = null

pub fn cf_number_formatter_per_mill_symbol():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterPerMillSymbol, LIBRARY, 'kCFNumberFormatterPerMillSymbol') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterInternationalCurrencySymbol = null

pub fn cf_number_formatter_international_currency_symbol():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterInternationalCurrencySymbol, LIBRARY, 'kCFNumberFormatterInternationalCurrencySymbol') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterCurrencyGroupingSeparator = null

pub fn cf_number_formatter_currency_grouping_separator():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterCurrencyGroupingSeparator, LIBRARY, 'kCFNumberFormatterCurrencyGroupingSeparator') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterIsLenient = null

pub fn cf_number_formatter_is_lenient():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterIsLenient, LIBRARY, 'kCFNumberFormatterIsLenient') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterUseSignificantDigits = null

pub fn cf_number_formatter_use_significant_digits():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterUseSignificantDigits, LIBRARY, 'kCFNumberFormatterUseSignificantDigits') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMinSignificantDigits = null

pub fn cf_number_formatter_min_significant_digits():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterMinSignificantDigits, LIBRARY, 'kCFNumberFormatterMinSignificantDigits') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMaxSignificantDigits = null

pub fn cf_number_formatter_max_significant_digits():cf_number_formatter_key_t {
    return *(objc.cached_symbol(&g_kCFNumberFormatterMaxSignificantDigits, LIBRARY, 'kCFNumberFormatterMaxSignificantDigits') as ptr<cf_number_formatter_key_t>)
}

anyptr g_kCFNumberFormatterMinGroupingDigits = null

pub fn cf_number_formatter_min_grouping_digits():cf_number_formatter_key_t { // macOS 15
    return *(objc.cached_symbol(&g_kCFNumberFormatterMinGroupingDigits, LIBRARY, 'kCFNumberFormatterMinGroupingDigits') as ptr<cf_number_formatter_key_t>)
}

anyptr g_CFNumberFormatterGetDecimalInfoForCurrencyCode = null

pub fn cf_number_formatter_get_decimal_info_for_currency_code(cf_string_t currency_code, ptr<i32> default_fraction_digits, ptr<f64> rounding_increment):bool {
    objc.cached_symbol(&g_CFNumberFormatterGetDecimalInfoForCurrencyCode, LIBRARY, 'CFNumberFormatterGetDecimalInfoForCurrencyCode')
    var call = (&g_CFNumberFormatterGetDecimalInfoForCurrencyCode as anyptr) as fn(cf_string_t, ptr<i32>, ptr<f64>):bool
    return call(currency_code, default_fraction_digits, rounding_increment)
}

anyptr g_kCFPreferencesAnyApplication = null

pub fn cf_preferences_any_application():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPreferencesAnyApplication, LIBRARY, 'kCFPreferencesAnyApplication') as ptr<cf_string_t>)
}

anyptr g_kCFPreferencesCurrentApplication = null

pub fn cf_preferences_current_application():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPreferencesCurrentApplication, LIBRARY, 'kCFPreferencesCurrentApplication') as ptr<cf_string_t>)
}

anyptr g_kCFPreferencesAnyHost = null

pub fn cf_preferences_any_host():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPreferencesAnyHost, LIBRARY, 'kCFPreferencesAnyHost') as ptr<cf_string_t>)
}

anyptr g_kCFPreferencesCurrentHost = null

pub fn cf_preferences_current_host():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPreferencesCurrentHost, LIBRARY, 'kCFPreferencesCurrentHost') as ptr<cf_string_t>)
}

anyptr g_kCFPreferencesAnyUser = null

pub fn cf_preferences_any_user():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPreferencesAnyUser, LIBRARY, 'kCFPreferencesAnyUser') as ptr<cf_string_t>)
}

anyptr g_kCFPreferencesCurrentUser = null

pub fn cf_preferences_current_user():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPreferencesCurrentUser, LIBRARY, 'kCFPreferencesCurrentUser') as ptr<cf_string_t>)
}

anyptr g_CFPreferencesCopyAppValue = null

pub fn cf_preferences_copy_app_value(cf_string_t key, cf_string_t application_id):cf_property_list_t {
    objc.cached_symbol(&g_CFPreferencesCopyAppValue, LIBRARY, 'CFPreferencesCopyAppValue')
    var call = (&g_CFPreferencesCopyAppValue as anyptr) as fn(cf_string_t, cf_string_t):cf_property_list_t
    return call(key, application_id)
}

anyptr g_CFPreferencesGetAppBooleanValue = null

pub fn cf_preferences_get_app_boolean_value(cf_string_t key, cf_string_t application_id, ptr<bool> key_exists_and_has_valid_format):bool {
    objc.cached_symbol(&g_CFPreferencesGetAppBooleanValue, LIBRARY, 'CFPreferencesGetAppBooleanValue')
    var call = (&g_CFPreferencesGetAppBooleanValue as anyptr) as fn(cf_string_t, cf_string_t, ptr<bool>):bool
    return call(key, application_id, key_exists_and_has_valid_format)
}

anyptr g_CFPreferencesGetAppIntegerValue = null

pub fn cf_preferences_get_app_integer_value(cf_string_t key, cf_string_t application_id, ptr<bool> key_exists_and_has_valid_format):int {
    objc.cached_symbol(&g_CFPreferencesGetAppIntegerValue, LIBRARY, 'CFPreferencesGetAppIntegerValue')
    var call = (&g_CFPreferencesGetAppIntegerValue as anyptr) as fn(cf_string_t, cf_string_t, ptr<bool>):int
    return call(key, application_id, key_exists_and_has_valid_format)
}

anyptr g_CFPreferencesSetAppValue = null

pub fn cf_preferences_set_app_value(cf_string_t key, cf_property_list_t value, cf_string_t application_id) {
    objc.cached_symbol(&g_CFPreferencesSetAppValue, LIBRARY, 'CFPreferencesSetAppValue')
    var call = (&g_CFPreferencesSetAppValue as anyptr) as fn(cf_string_t, cf_property_list_t, cf_string_t):void
    call(key, value, application_id)
}

anyptr g_CFPreferencesAddSuitePreferencesToApp = null

pub fn cf_preferences_add_suite_preferences_to_app(cf_string_t application_id, cf_string_t suite_id) {
    objc.cached_symbol(&g_CFPreferencesAddSuitePreferencesToApp, LIBRARY, 'CFPreferencesAddSuitePreferencesToApp')
    var call = (&g_CFPreferencesAddSuitePreferencesToApp as anyptr) as fn(cf_string_t, cf_string_t):void
    call(application_id, suite_id)
}

anyptr g_CFPreferencesRemoveSuitePreferencesFromApp = null

pub fn cf_preferences_remove_suite_preferences_from_app(cf_string_t application_id, cf_string_t suite_id) {
    objc.cached_symbol(&g_CFPreferencesRemoveSuitePreferencesFromApp, LIBRARY, 'CFPreferencesRemoveSuitePreferencesFromApp')
    var call = (&g_CFPreferencesRemoveSuitePreferencesFromApp as anyptr) as fn(cf_string_t, cf_string_t):void
    call(application_id, suite_id)
}

anyptr g_CFPreferencesAppSynchronize = null

pub fn cf_preferences_app_synchronize(cf_string_t application_id):bool {
    objc.cached_symbol(&g_CFPreferencesAppSynchronize, LIBRARY, 'CFPreferencesAppSynchronize')
    var call = (&g_CFPreferencesAppSynchronize as anyptr) as fn(cf_string_t):bool
    return call(application_id)
}

anyptr g_CFPreferencesCopyValue = null

pub fn cf_preferences_copy_value(cf_string_t key, cf_string_t application_id, cf_string_t user_name, cf_string_t host_name):cf_property_list_t {
    objc.cached_symbol(&g_CFPreferencesCopyValue, LIBRARY, 'CFPreferencesCopyValue')
    var call = (&g_CFPreferencesCopyValue as anyptr) as fn(cf_string_t, cf_string_t, cf_string_t, cf_string_t):cf_property_list_t
    return call(key, application_id, user_name, host_name)
}

anyptr g_CFPreferencesCopyMultiple = null

pub fn cf_preferences_copy_multiple(cf_array_t keys_to_fetch, cf_string_t application_id, cf_string_t user_name, cf_string_t host_name):cf_dictionary_t {
    objc.cached_symbol(&g_CFPreferencesCopyMultiple, LIBRARY, 'CFPreferencesCopyMultiple')
    var call = (&g_CFPreferencesCopyMultiple as anyptr) as fn(cf_array_t, cf_string_t, cf_string_t, cf_string_t):cf_dictionary_t
    return call(keys_to_fetch, application_id, user_name, host_name)
}

anyptr g_CFPreferencesSetValue = null

pub fn cf_preferences_set_value(cf_string_t key, cf_property_list_t value, cf_string_t application_id, cf_string_t user_name, cf_string_t host_name) {
    objc.cached_symbol(&g_CFPreferencesSetValue, LIBRARY, 'CFPreferencesSetValue')
    var call = (&g_CFPreferencesSetValue as anyptr) as fn(cf_string_t, cf_property_list_t, cf_string_t, cf_string_t, cf_string_t):void
    call(key, value, application_id, user_name, host_name)
}

anyptr g_CFPreferencesSetMultiple = null

pub fn cf_preferences_set_multiple(cf_dictionary_t keys_to_set, cf_array_t keys_to_remove, cf_string_t application_id, cf_string_t user_name, cf_string_t host_name) {
    objc.cached_symbol(&g_CFPreferencesSetMultiple, LIBRARY, 'CFPreferencesSetMultiple')
    var call = (&g_CFPreferencesSetMultiple as anyptr) as fn(cf_dictionary_t, cf_array_t, cf_string_t, cf_string_t, cf_string_t):void
    call(keys_to_set, keys_to_remove, application_id, user_name, host_name)
}

anyptr g_CFPreferencesSynchronize = null

pub fn cf_preferences_synchronize(cf_string_t application_id, cf_string_t user_name, cf_string_t host_name):bool {
    objc.cached_symbol(&g_CFPreferencesSynchronize, LIBRARY, 'CFPreferencesSynchronize')
    var call = (&g_CFPreferencesSynchronize as anyptr) as fn(cf_string_t, cf_string_t, cf_string_t):bool
    return call(application_id, user_name, host_name)
}

anyptr g_CFPreferencesCopyKeyList = null

pub fn cf_preferences_copy_key_list(cf_string_t application_id, cf_string_t user_name, cf_string_t host_name):cf_array_t {
    objc.cached_symbol(&g_CFPreferencesCopyKeyList, LIBRARY, 'CFPreferencesCopyKeyList')
    var call = (&g_CFPreferencesCopyKeyList as anyptr) as fn(cf_string_t, cf_string_t, cf_string_t):cf_array_t
    return call(application_id, user_name, host_name)
}

anyptr g_CFPreferencesAppValueIsForced = null

pub fn cf_preferences_app_value_is_forced(cf_string_t key, cf_string_t application_id):bool {
    objc.cached_symbol(&g_CFPreferencesAppValueIsForced, LIBRARY, 'CFPreferencesAppValueIsForced')
    var call = (&g_CFPreferencesAppValueIsForced as anyptr) as fn(cf_string_t, cf_string_t):bool
    return call(key, application_id)
}

anyptr g_CFURLGetTypeID = null

pub fn cf_url_get_type_id():u64 {
    objc.cached_symbol(&g_CFURLGetTypeID, LIBRARY, 'CFURLGetTypeID')
    var call = (&g_CFURLGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFURLCreateWithBytes = null

pub fn cf_url_create_with_bytes(cf_allocator_t allocator, ptr<u8> url_bytes, int length, u32 encoding, cf_url_t base_url):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateWithBytes, LIBRARY, 'CFURLCreateWithBytes')
    var call = (&g_CFURLCreateWithBytes as anyptr) as fn(cf_allocator_t, ptr<u8>, int, u32, cf_url_t):cf_url_t
    return call(allocator, url_bytes, length, encoding, base_url)
}

anyptr g_CFURLCreateData = null

pub fn cf_url_create_data(cf_allocator_t allocator, cf_url_t url, u32 encoding, bool escape_whitespace):cf_data_t {
    objc.cached_symbol(&g_CFURLCreateData, LIBRARY, 'CFURLCreateData')
    var call = (&g_CFURLCreateData as anyptr) as fn(cf_allocator_t, cf_url_t, u32, bool):cf_data_t
    return call(allocator, url, encoding, escape_whitespace)
}

anyptr g_CFURLCreateWithString = null

pub fn cf_url_create_with_string(cf_allocator_t allocator, cf_string_t url_string, cf_url_t base_url):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateWithString, LIBRARY, 'CFURLCreateWithString')
    var call = (&g_CFURLCreateWithString as anyptr) as fn(cf_allocator_t, cf_string_t, cf_url_t):cf_url_t
    return call(allocator, url_string, base_url)
}

anyptr g_CFURLCreateAbsoluteURLWithBytes = null

pub fn cf_url_create_absolute_url_with_bytes(cf_allocator_t alloc, ptr<u8> relative_url_bytes, int length, u32 encoding, cf_url_t base_url, bool use_compatibility_mode):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateAbsoluteURLWithBytes, LIBRARY, 'CFURLCreateAbsoluteURLWithBytes')
    var call = (&g_CFURLCreateAbsoluteURLWithBytes as anyptr) as fn(cf_allocator_t, ptr<u8>, int, u32, cf_url_t, bool):cf_url_t
    return call(alloc, relative_url_bytes, length, encoding, base_url, use_compatibility_mode)
}

anyptr g_CFURLCreateWithFileSystemPath = null

pub fn cf_url_create_with_file_system_path(cf_allocator_t allocator, cf_string_t file_path, cf_url_path_style_t path_style, bool is_directory):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateWithFileSystemPath, LIBRARY, 'CFURLCreateWithFileSystemPath')
    var call = (&g_CFURLCreateWithFileSystemPath as anyptr) as fn(cf_allocator_t, cf_string_t, cf_url_path_style_t, bool):cf_url_t
    return call(allocator, file_path, path_style, is_directory)
}

anyptr g_CFURLCreateFromFileSystemRepresentation = null

pub fn cf_url_create_from_file_system_representation(cf_allocator_t allocator, ptr<u8> buffer, int buf_len, bool is_directory):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateFromFileSystemRepresentation, LIBRARY, 'CFURLCreateFromFileSystemRepresentation')
    var call = (&g_CFURLCreateFromFileSystemRepresentation as anyptr) as fn(cf_allocator_t, ptr<u8>, int, bool):cf_url_t
    return call(allocator, buffer, buf_len, is_directory)
}

anyptr g_CFURLCreateWithFileSystemPathRelativeToBase = null

pub fn cf_url_create_with_file_system_path_relative_to_base(cf_allocator_t allocator, cf_string_t file_path, cf_url_path_style_t path_style, bool is_directory, cf_url_t base_url):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateWithFileSystemPathRelativeToBase, LIBRARY, 'CFURLCreateWithFileSystemPathRelativeToBase')
    var call = (&g_CFURLCreateWithFileSystemPathRelativeToBase as anyptr) as fn(cf_allocator_t, cf_string_t, cf_url_path_style_t, bool, cf_url_t):cf_url_t
    return call(allocator, file_path, path_style, is_directory, base_url)
}

anyptr g_CFURLCreateFromFileSystemRepresentationRelativeToBase = null

pub fn cf_url_create_from_file_system_representation_relative_to_base(cf_allocator_t allocator, ptr<u8> buffer, int buf_len, bool is_directory, cf_url_t base_url):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateFromFileSystemRepresentationRelativeToBase, LIBRARY, 'CFURLCreateFromFileSystemRepresentationRelativeToBase')
    var call = (&g_CFURLCreateFromFileSystemRepresentationRelativeToBase as anyptr) as fn(cf_allocator_t, ptr<u8>, int, bool, cf_url_t):cf_url_t
    return call(allocator, buffer, buf_len, is_directory, base_url)
}

anyptr g_CFURLGetFileSystemRepresentation = null

pub fn cf_url_get_file_system_representation(cf_url_t url, bool resolve_against_base, ptr<u8> buffer, int max_buf_len):bool {
    objc.cached_symbol(&g_CFURLGetFileSystemRepresentation, LIBRARY, 'CFURLGetFileSystemRepresentation')
    var call = (&g_CFURLGetFileSystemRepresentation as anyptr) as fn(cf_url_t, bool, ptr<u8>, int):bool
    return call(url, resolve_against_base, buffer, max_buf_len)
}

anyptr g_CFURLCopyAbsoluteURL = null

pub fn cf_url_copy_absolute_url(cf_url_t relative_url):cf_url_t {
    objc.cached_symbol(&g_CFURLCopyAbsoluteURL, LIBRARY, 'CFURLCopyAbsoluteURL')
    var call = (&g_CFURLCopyAbsoluteURL as anyptr) as fn(cf_url_t):cf_url_t
    return call(relative_url)
}

anyptr g_CFURLGetString = null

pub fn cf_url_get_string(cf_url_t an_url):cf_string_t {
    objc.cached_symbol(&g_CFURLGetString, LIBRARY, 'CFURLGetString')
    var call = (&g_CFURLGetString as anyptr) as fn(cf_url_t):cf_string_t
    return call(an_url)
}

anyptr g_CFURLGetBaseURL = null

pub fn cf_url_get_base_url(cf_url_t an_url):cf_url_t {
    objc.cached_symbol(&g_CFURLGetBaseURL, LIBRARY, 'CFURLGetBaseURL')
    var call = (&g_CFURLGetBaseURL as anyptr) as fn(cf_url_t):cf_url_t
    return call(an_url)
}

anyptr g_CFURLCanBeDecomposed = null

pub fn cf_url_can_be_decomposed(cf_url_t an_url):bool {
    objc.cached_symbol(&g_CFURLCanBeDecomposed, LIBRARY, 'CFURLCanBeDecomposed')
    var call = (&g_CFURLCanBeDecomposed as anyptr) as fn(cf_url_t):bool
    return call(an_url)
}

anyptr g_CFURLCopyScheme = null

pub fn cf_url_copy_scheme(cf_url_t an_url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyScheme, LIBRARY, 'CFURLCopyScheme')
    var call = (&g_CFURLCopyScheme as anyptr) as fn(cf_url_t):cf_string_t
    return call(an_url)
}

anyptr g_CFURLCopyNetLocation = null

pub fn cf_url_copy_net_location(cf_url_t an_url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyNetLocation, LIBRARY, 'CFURLCopyNetLocation')
    var call = (&g_CFURLCopyNetLocation as anyptr) as fn(cf_url_t):cf_string_t
    return call(an_url)
}

anyptr g_CFURLCopyPath = null

pub fn cf_url_copy_path(cf_url_t an_url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyPath, LIBRARY, 'CFURLCopyPath')
    var call = (&g_CFURLCopyPath as anyptr) as fn(cf_url_t):cf_string_t
    return call(an_url)
}

anyptr g_CFURLCopyStrictPath = null

pub fn cf_url_copy_strict_path(cf_url_t an_url, ptr<bool> is_absolute):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyStrictPath, LIBRARY, 'CFURLCopyStrictPath')
    var call = (&g_CFURLCopyStrictPath as anyptr) as fn(cf_url_t, ptr<bool>):cf_string_t
    return call(an_url, is_absolute)
}

anyptr g_CFURLCopyFileSystemPath = null

pub fn cf_url_copy_file_system_path(cf_url_t an_url, cf_url_path_style_t path_style):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyFileSystemPath, LIBRARY, 'CFURLCopyFileSystemPath')
    var call = (&g_CFURLCopyFileSystemPath as anyptr) as fn(cf_url_t, cf_url_path_style_t):cf_string_t
    return call(an_url, path_style)
}

anyptr g_CFURLHasDirectoryPath = null

pub fn cf_url_has_directory_path(cf_url_t an_url):bool {
    objc.cached_symbol(&g_CFURLHasDirectoryPath, LIBRARY, 'CFURLHasDirectoryPath')
    var call = (&g_CFURLHasDirectoryPath as anyptr) as fn(cf_url_t):bool
    return call(an_url)
}

anyptr g_CFURLCopyResourceSpecifier = null

pub fn cf_url_copy_resource_specifier(cf_url_t an_url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyResourceSpecifier, LIBRARY, 'CFURLCopyResourceSpecifier')
    var call = (&g_CFURLCopyResourceSpecifier as anyptr) as fn(cf_url_t):cf_string_t
    return call(an_url)
}

anyptr g_CFURLCopyHostName = null

pub fn cf_url_copy_host_name(cf_url_t an_url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyHostName, LIBRARY, 'CFURLCopyHostName')
    var call = (&g_CFURLCopyHostName as anyptr) as fn(cf_url_t):cf_string_t
    return call(an_url)
}

anyptr g_CFURLGetPortNumber = null

pub fn cf_url_get_port_number(cf_url_t an_url):i32 {
    objc.cached_symbol(&g_CFURLGetPortNumber, LIBRARY, 'CFURLGetPortNumber')
    var call = (&g_CFURLGetPortNumber as anyptr) as fn(cf_url_t):i32
    return call(an_url)
}

anyptr g_CFURLCopyUserName = null

pub fn cf_url_copy_user_name(cf_url_t an_url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyUserName, LIBRARY, 'CFURLCopyUserName')
    var call = (&g_CFURLCopyUserName as anyptr) as fn(cf_url_t):cf_string_t
    return call(an_url)
}

anyptr g_CFURLCopyPassword = null

pub fn cf_url_copy_password(cf_url_t an_url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyPassword, LIBRARY, 'CFURLCopyPassword')
    var call = (&g_CFURLCopyPassword as anyptr) as fn(cf_url_t):cf_string_t
    return call(an_url)
}

anyptr g_CFURLCopyQueryString = null

pub fn cf_url_copy_query_string(cf_url_t an_url, cf_string_t characters_to_leave_escaped):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyQueryString, LIBRARY, 'CFURLCopyQueryString')
    var call = (&g_CFURLCopyQueryString as anyptr) as fn(cf_url_t, cf_string_t):cf_string_t
    return call(an_url, characters_to_leave_escaped)
}

anyptr g_CFURLCopyFragment = null

pub fn cf_url_copy_fragment(cf_url_t an_url, cf_string_t characters_to_leave_escaped):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyFragment, LIBRARY, 'CFURLCopyFragment')
    var call = (&g_CFURLCopyFragment as anyptr) as fn(cf_url_t, cf_string_t):cf_string_t
    return call(an_url, characters_to_leave_escaped)
}

anyptr g_CFURLCopyLastPathComponent = null

pub fn cf_url_copy_last_path_component(cf_url_t url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyLastPathComponent, LIBRARY, 'CFURLCopyLastPathComponent')
    var call = (&g_CFURLCopyLastPathComponent as anyptr) as fn(cf_url_t):cf_string_t
    return call(url)
}

anyptr g_CFURLCopyPathExtension = null

pub fn cf_url_copy_path_extension(cf_url_t url):cf_string_t {
    objc.cached_symbol(&g_CFURLCopyPathExtension, LIBRARY, 'CFURLCopyPathExtension')
    var call = (&g_CFURLCopyPathExtension as anyptr) as fn(cf_url_t):cf_string_t
    return call(url)
}

anyptr g_CFURLCreateCopyAppendingPathComponent = null

pub fn cf_url_create_copy_appending_path_component(cf_allocator_t allocator, cf_url_t url, cf_string_t path_component, bool is_directory):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateCopyAppendingPathComponent, LIBRARY, 'CFURLCreateCopyAppendingPathComponent')
    var call = (&g_CFURLCreateCopyAppendingPathComponent as anyptr) as fn(cf_allocator_t, cf_url_t, cf_string_t, bool):cf_url_t
    return call(allocator, url, path_component, is_directory)
}

anyptr g_CFURLCreateCopyDeletingLastPathComponent = null

pub fn cf_url_create_copy_deleting_last_path_component(cf_allocator_t allocator, cf_url_t url):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateCopyDeletingLastPathComponent, LIBRARY, 'CFURLCreateCopyDeletingLastPathComponent')
    var call = (&g_CFURLCreateCopyDeletingLastPathComponent as anyptr) as fn(cf_allocator_t, cf_url_t):cf_url_t
    return call(allocator, url)
}

anyptr g_CFURLCreateCopyAppendingPathExtension = null

pub fn cf_url_create_copy_appending_path_extension(cf_allocator_t allocator, cf_url_t url, cf_string_t extension):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateCopyAppendingPathExtension, LIBRARY, 'CFURLCreateCopyAppendingPathExtension')
    var call = (&g_CFURLCreateCopyAppendingPathExtension as anyptr) as fn(cf_allocator_t, cf_url_t, cf_string_t):cf_url_t
    return call(allocator, url, extension)
}

anyptr g_CFURLCreateCopyDeletingPathExtension = null

pub fn cf_url_create_copy_deleting_path_extension(cf_allocator_t allocator, cf_url_t url):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateCopyDeletingPathExtension, LIBRARY, 'CFURLCreateCopyDeletingPathExtension')
    var call = (&g_CFURLCreateCopyDeletingPathExtension as anyptr) as fn(cf_allocator_t, cf_url_t):cf_url_t
    return call(allocator, url)
}

anyptr g_CFURLGetBytes = null

pub fn cf_url_get_bytes(cf_url_t url, ptr<u8> buffer, int buffer_length):int {
    objc.cached_symbol(&g_CFURLGetBytes, LIBRARY, 'CFURLGetBytes')
    var call = (&g_CFURLGetBytes as anyptr) as fn(cf_url_t, ptr<u8>, int):int
    return call(url, buffer, buffer_length)
}

anyptr g_CFURLGetByteRangeForComponent = null

pub fn cf_url_get_byte_range_for_component(cf_url_t url, cf_url_component_type_t component, ptr<cf_range_t> range_including_separators):cf_range_t {
    objc.cached_symbol(&g_CFURLGetByteRangeForComponent, LIBRARY, 'CFURLGetByteRangeForComponent')
    var call = (&g_CFURLGetByteRangeForComponent as anyptr) as fn(cf_url_t, cf_url_component_type_t, ptr<cf_range_t>):cf_range_t
    return call(url, component, range_including_separators)
}

anyptr g_CFURLCreateStringByReplacingPercentEscapes = null

pub fn cf_url_create_string_by_replacing_percent_escapes(cf_allocator_t allocator, cf_string_t original_string, cf_string_t characters_to_leave_escaped):cf_string_t {
    objc.cached_symbol(&g_CFURLCreateStringByReplacingPercentEscapes, LIBRARY, 'CFURLCreateStringByReplacingPercentEscapes')
    var call = (&g_CFURLCreateStringByReplacingPercentEscapes as anyptr) as fn(cf_allocator_t, cf_string_t, cf_string_t):cf_string_t
    return call(allocator, original_string, characters_to_leave_escaped)
}

anyptr g_CFURLIsFileReferenceURL = null

pub fn cf_urlis_file_reference_url(cf_url_t url):bool {
    objc.cached_symbol(&g_CFURLIsFileReferenceURL, LIBRARY, 'CFURLIsFileReferenceURL')
    var call = (&g_CFURLIsFileReferenceURL as anyptr) as fn(cf_url_t):bool
    return call(url)
}

anyptr g_CFURLCreateFileReferenceURL = null

pub fn cf_url_create_file_reference_url(cf_allocator_t allocator, cf_url_t url, ptr<cf_error_t> error):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateFileReferenceURL, LIBRARY, 'CFURLCreateFileReferenceURL')
    var call = (&g_CFURLCreateFileReferenceURL as anyptr) as fn(cf_allocator_t, cf_url_t, ptr<cf_error_t>):cf_url_t
    return call(allocator, url, error)
}

anyptr g_CFURLCreateFilePathURL = null

pub fn cf_url_create_file_path_url(cf_allocator_t allocator, cf_url_t url, ptr<cf_error_t> error):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateFilePathURL, LIBRARY, 'CFURLCreateFilePathURL')
    var call = (&g_CFURLCreateFilePathURL as anyptr) as fn(cf_allocator_t, cf_url_t, ptr<cf_error_t>):cf_url_t
    return call(allocator, url, error)
}

anyptr g_CFURLCopyResourcePropertyForKey = null

pub fn cf_url_copy_resource_property_for_key(cf_url_t url, cf_string_t key, anyptr property_value_type_ref_ptr, ptr<cf_error_t> error):bool {
    objc.cached_symbol(&g_CFURLCopyResourcePropertyForKey, LIBRARY, 'CFURLCopyResourcePropertyForKey')
    var call = (&g_CFURLCopyResourcePropertyForKey as anyptr) as fn(cf_url_t, cf_string_t, anyptr, ptr<cf_error_t>):bool
    return call(url, key, property_value_type_ref_ptr, error)
}

anyptr g_CFURLCopyResourcePropertiesForKeys = null

pub fn cf_url_copy_resource_properties_for_keys(cf_url_t url, cf_array_t keys, ptr<cf_error_t> error):cf_dictionary_t {
    objc.cached_symbol(&g_CFURLCopyResourcePropertiesForKeys, LIBRARY, 'CFURLCopyResourcePropertiesForKeys')
    var call = (&g_CFURLCopyResourcePropertiesForKeys as anyptr) as fn(cf_url_t, cf_array_t, ptr<cf_error_t>):cf_dictionary_t
    return call(url, keys, error)
}

anyptr g_CFURLSetResourcePropertyForKey = null

pub fn cf_url_set_resource_property_for_key(cf_url_t url, cf_string_t key, anyptr property_value, ptr<cf_error_t> error):bool {
    objc.cached_symbol(&g_CFURLSetResourcePropertyForKey, LIBRARY, 'CFURLSetResourcePropertyForKey')
    var call = (&g_CFURLSetResourcePropertyForKey as anyptr) as fn(cf_url_t, cf_string_t, anyptr, ptr<cf_error_t>):bool
    return call(url, key, property_value, error)
}

anyptr g_CFURLSetResourcePropertiesForKeys = null

pub fn cf_url_set_resource_properties_for_keys(cf_url_t url, cf_dictionary_t keyed_property_values, ptr<cf_error_t> error):bool {
    objc.cached_symbol(&g_CFURLSetResourcePropertiesForKeys, LIBRARY, 'CFURLSetResourcePropertiesForKeys')
    var call = (&g_CFURLSetResourcePropertiesForKeys as anyptr) as fn(cf_url_t, cf_dictionary_t, ptr<cf_error_t>):bool
    return call(url, keyed_property_values, error)
}

anyptr g_kCFURLKeysOfUnsetValuesKey = null

pub fn cf_url_keys_of_unset_values_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLKeysOfUnsetValuesKey, LIBRARY, 'kCFURLKeysOfUnsetValuesKey') as ptr<cf_string_t>)
}

anyptr g_CFURLClearResourcePropertyCacheForKey = null

pub fn cf_url_clear_resource_property_cache_for_key(cf_url_t url, cf_string_t key) {
    objc.cached_symbol(&g_CFURLClearResourcePropertyCacheForKey, LIBRARY, 'CFURLClearResourcePropertyCacheForKey')
    var call = (&g_CFURLClearResourcePropertyCacheForKey as anyptr) as fn(cf_url_t, cf_string_t):void
    call(url, key)
}

anyptr g_CFURLClearResourcePropertyCache = null

pub fn cf_url_clear_resource_property_cache(cf_url_t url) {
    objc.cached_symbol(&g_CFURLClearResourcePropertyCache, LIBRARY, 'CFURLClearResourcePropertyCache')
    var call = (&g_CFURLClearResourcePropertyCache as anyptr) as fn(cf_url_t):void
    call(url)
}

anyptr g_CFURLSetTemporaryResourcePropertyForKey = null

pub fn cf_url_set_temporary_resource_property_for_key(cf_url_t url, cf_string_t key, anyptr property_value) {
    objc.cached_symbol(&g_CFURLSetTemporaryResourcePropertyForKey, LIBRARY, 'CFURLSetTemporaryResourcePropertyForKey')
    var call = (&g_CFURLSetTemporaryResourcePropertyForKey as anyptr) as fn(cf_url_t, cf_string_t, anyptr):void
    call(url, key, property_value)
}

anyptr g_CFURLResourceIsReachable = null

pub fn cf_url_resource_is_reachable(cf_url_t url, ptr<cf_error_t> error):bool {
    objc.cached_symbol(&g_CFURLResourceIsReachable, LIBRARY, 'CFURLResourceIsReachable')
    var call = (&g_CFURLResourceIsReachable as anyptr) as fn(cf_url_t, ptr<cf_error_t>):bool
    return call(url, error)
}

anyptr g_kCFURLNameKey = null

pub fn cf_url_name_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLNameKey, LIBRARY, 'kCFURLNameKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLLocalizedNameKey = null

pub fn cf_url_localized_name_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLLocalizedNameKey, LIBRARY, 'kCFURLLocalizedNameKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsRegularFileKey = null

pub fn cf_urlis_regular_file_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsRegularFileKey, LIBRARY, 'kCFURLIsRegularFileKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsDirectoryKey = null

pub fn cf_urlis_directory_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsDirectoryKey, LIBRARY, 'kCFURLIsDirectoryKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsSymbolicLinkKey = null

pub fn cf_urlis_symbolic_link_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsSymbolicLinkKey, LIBRARY, 'kCFURLIsSymbolicLinkKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsVolumeKey = null

pub fn cf_urlis_volume_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsVolumeKey, LIBRARY, 'kCFURLIsVolumeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsPackageKey = null

pub fn cf_urlis_package_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsPackageKey, LIBRARY, 'kCFURLIsPackageKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsApplicationKey = null

pub fn cf_urlis_application_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsApplicationKey, LIBRARY, 'kCFURLIsApplicationKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLApplicationIsScriptableKey = null

pub fn cf_url_application_is_scriptable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLApplicationIsScriptableKey, LIBRARY, 'kCFURLApplicationIsScriptableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsSystemImmutableKey = null

pub fn cf_urlis_system_immutable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsSystemImmutableKey, LIBRARY, 'kCFURLIsSystemImmutableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsUserImmutableKey = null

pub fn cf_urlis_user_immutable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsUserImmutableKey, LIBRARY, 'kCFURLIsUserImmutableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsHiddenKey = null

pub fn cf_urlis_hidden_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsHiddenKey, LIBRARY, 'kCFURLIsHiddenKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLHasHiddenExtensionKey = null

pub fn cf_url_has_hidden_extension_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLHasHiddenExtensionKey, LIBRARY, 'kCFURLHasHiddenExtensionKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLCreationDateKey = null

pub fn cf_url_creation_date_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLCreationDateKey, LIBRARY, 'kCFURLCreationDateKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLContentAccessDateKey = null

pub fn cf_url_content_access_date_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLContentAccessDateKey, LIBRARY, 'kCFURLContentAccessDateKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLContentModificationDateKey = null

pub fn cf_url_content_modification_date_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLContentModificationDateKey, LIBRARY, 'kCFURLContentModificationDateKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLAttributeModificationDateKey = null

pub fn cf_url_attribute_modification_date_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLAttributeModificationDateKey, LIBRARY, 'kCFURLAttributeModificationDateKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileIdentifierKey = null

pub fn cf_url_file_identifier_key():cf_string_t { // macOS 13.3
    return *(objc.cached_symbol(&g_kCFURLFileIdentifierKey, LIBRARY, 'kCFURLFileIdentifierKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileContentIdentifierKey = null

pub fn cf_url_file_content_identifier_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileContentIdentifierKey, LIBRARY, 'kCFURLFileContentIdentifierKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLMayShareFileContentKey = null

pub fn cf_url_may_share_file_content_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLMayShareFileContentKey, LIBRARY, 'kCFURLMayShareFileContentKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLMayHaveExtendedAttributesKey = null

pub fn cf_url_may_have_extended_attributes_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLMayHaveExtendedAttributesKey, LIBRARY, 'kCFURLMayHaveExtendedAttributesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsPurgeableKey = null

pub fn cf_urlis_purgeable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsPurgeableKey, LIBRARY, 'kCFURLIsPurgeableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsSparseKey = null

pub fn cf_urlis_sparse_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsSparseKey, LIBRARY, 'kCFURLIsSparseKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLLinkCountKey = null

pub fn cf_url_link_count_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLLinkCountKey, LIBRARY, 'kCFURLLinkCountKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLParentDirectoryURLKey = null

pub fn cf_url_parent_directory_url_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLParentDirectoryURLKey, LIBRARY, 'kCFURLParentDirectoryURLKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeURLKey = null

pub fn cf_url_volume_url_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeURLKey, LIBRARY, 'kCFURLVolumeURLKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLTypeIdentifierKey = null

pub fn cf_url_type_identifier_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLTypeIdentifierKey, LIBRARY, 'kCFURLTypeIdentifierKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLLocalizedTypeDescriptionKey = null

pub fn cf_url_localized_type_description_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLLocalizedTypeDescriptionKey, LIBRARY, 'kCFURLLocalizedTypeDescriptionKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLLabelNumberKey = null

pub fn cf_url_label_number_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLLabelNumberKey, LIBRARY, 'kCFURLLabelNumberKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLLocalizedLabelKey = null

pub fn cf_url_localized_label_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLLocalizedLabelKey, LIBRARY, 'kCFURLLocalizedLabelKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceIdentifierKey = null

pub fn cf_url_file_resource_identifier_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceIdentifierKey, LIBRARY, 'kCFURLFileResourceIdentifierKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIdentifierKey = null

pub fn cf_url_volume_identifier_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIdentifierKey, LIBRARY, 'kCFURLVolumeIdentifierKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLPreferredIOBlockSizeKey = null

pub fn cf_url_preferred_io_block_size_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLPreferredIOBlockSizeKey, LIBRARY, 'kCFURLPreferredIOBlockSizeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsReadableKey = null

pub fn cf_urlis_readable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsReadableKey, LIBRARY, 'kCFURLIsReadableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsWritableKey = null

pub fn cf_urlis_writable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsWritableKey, LIBRARY, 'kCFURLIsWritableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsExecutableKey = null

pub fn cf_urlis_executable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsExecutableKey, LIBRARY, 'kCFURLIsExecutableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileSecurityKey = null

pub fn cf_url_file_security_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileSecurityKey, LIBRARY, 'kCFURLFileSecurityKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsExcludedFromBackupKey = null

pub fn cf_urlis_excluded_from_backup_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsExcludedFromBackupKey, LIBRARY, 'kCFURLIsExcludedFromBackupKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLTagNamesKey = null

pub fn cf_url_tag_names_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLTagNamesKey, LIBRARY, 'kCFURLTagNamesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLPathKey = null

pub fn cf_url_path_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLPathKey, LIBRARY, 'kCFURLPathKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLCanonicalPathKey = null

pub fn cf_url_canonical_path_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLCanonicalPathKey, LIBRARY, 'kCFURLCanonicalPathKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsMountTriggerKey = null

pub fn cf_urlis_mount_trigger_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsMountTriggerKey, LIBRARY, 'kCFURLIsMountTriggerKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLGenerationIdentifierKey = null

pub fn cf_url_generation_identifier_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLGenerationIdentifierKey, LIBRARY, 'kCFURLGenerationIdentifierKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLDocumentIdentifierKey = null

pub fn cf_url_document_identifier_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLDocumentIdentifierKey, LIBRARY, 'kCFURLDocumentIdentifierKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLAddedToDirectoryDateKey = null

pub fn cf_url_added_to_directory_date_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLAddedToDirectoryDateKey, LIBRARY, 'kCFURLAddedToDirectoryDateKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLQuarantinePropertiesKey = null

pub fn cf_url_quarantine_properties_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLQuarantinePropertiesKey, LIBRARY, 'kCFURLQuarantinePropertiesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeKey = null

pub fn cf_url_file_resource_type_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeKey, LIBRARY, 'kCFURLFileResourceTypeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeNamedPipe = null

pub fn cf_url_file_resource_type_named_pipe():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeNamedPipe, LIBRARY, 'kCFURLFileResourceTypeNamedPipe') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeCharacterSpecial = null

pub fn cf_url_file_resource_type_character_special():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeCharacterSpecial, LIBRARY, 'kCFURLFileResourceTypeCharacterSpecial') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeDirectory = null

pub fn cf_url_file_resource_type_directory():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeDirectory, LIBRARY, 'kCFURLFileResourceTypeDirectory') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeBlockSpecial = null

pub fn cf_url_file_resource_type_block_special():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeBlockSpecial, LIBRARY, 'kCFURLFileResourceTypeBlockSpecial') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeRegular = null

pub fn cf_url_file_resource_type_regular():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeRegular, LIBRARY, 'kCFURLFileResourceTypeRegular') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeSymbolicLink = null

pub fn cf_url_file_resource_type_symbolic_link():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeSymbolicLink, LIBRARY, 'kCFURLFileResourceTypeSymbolicLink') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeSocket = null

pub fn cf_url_file_resource_type_socket():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeSocket, LIBRARY, 'kCFURLFileResourceTypeSocket') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileResourceTypeUnknown = null

pub fn cf_url_file_resource_type_unknown():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileResourceTypeUnknown, LIBRARY, 'kCFURLFileResourceTypeUnknown') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileSizeKey = null

pub fn cf_url_file_size_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileSizeKey, LIBRARY, 'kCFURLFileSizeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLFileAllocatedSizeKey = null

pub fn cf_url_file_allocated_size_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLFileAllocatedSizeKey, LIBRARY, 'kCFURLFileAllocatedSizeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLTotalFileSizeKey = null

pub fn cf_url_total_file_size_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLTotalFileSizeKey, LIBRARY, 'kCFURLTotalFileSizeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLTotalFileAllocatedSizeKey = null

pub fn cf_url_total_file_allocated_size_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLTotalFileAllocatedSizeKey, LIBRARY, 'kCFURLTotalFileAllocatedSizeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsAliasFileKey = null

pub fn cf_urlis_alias_file_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsAliasFileKey, LIBRARY, 'kCFURLIsAliasFileKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLDirectoryEntryCountKey = null

pub fn cf_url_directory_entry_count_key():cf_string_t { // macOS 14
    return *(objc.cached_symbol(&g_kCFURLDirectoryEntryCountKey, LIBRARY, 'kCFURLDirectoryEntryCountKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeLocalizedFormatDescriptionKey = null

pub fn cf_url_volume_localized_format_description_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeLocalizedFormatDescriptionKey, LIBRARY, 'kCFURLVolumeLocalizedFormatDescriptionKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeTotalCapacityKey = null

pub fn cf_url_volume_total_capacity_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeTotalCapacityKey, LIBRARY, 'kCFURLVolumeTotalCapacityKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeAvailableCapacityKey = null

pub fn cf_url_volume_available_capacity_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeAvailableCapacityKey, LIBRARY, 'kCFURLVolumeAvailableCapacityKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeAvailableCapacityForImportantUsageKey = null

pub fn cf_url_volume_available_capacity_for_important_usage_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeAvailableCapacityForImportantUsageKey, LIBRARY, 'kCFURLVolumeAvailableCapacityForImportantUsageKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeAvailableCapacityForOpportunisticUsageKey = null

pub fn cf_url_volume_available_capacity_for_opportunistic_usage_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeAvailableCapacityForOpportunisticUsageKey, LIBRARY, 'kCFURLVolumeAvailableCapacityForOpportunisticUsageKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeResourceCountKey = null

pub fn cf_url_volume_resource_count_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeResourceCountKey, LIBRARY, 'kCFURLVolumeResourceCountKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsPersistentIDsKey = null

pub fn cf_url_volume_supports_persistent_ids_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsPersistentIDsKey, LIBRARY, 'kCFURLVolumeSupportsPersistentIDsKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsSymbolicLinksKey = null

pub fn cf_url_volume_supports_symbolic_links_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsSymbolicLinksKey, LIBRARY, 'kCFURLVolumeSupportsSymbolicLinksKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsHardLinksKey = null

pub fn cf_url_volume_supports_hard_links_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsHardLinksKey, LIBRARY, 'kCFURLVolumeSupportsHardLinksKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsJournalingKey = null

pub fn cf_url_volume_supports_journaling_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsJournalingKey, LIBRARY, 'kCFURLVolumeSupportsJournalingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsJournalingKey = null

pub fn cf_url_volume_is_journaling_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsJournalingKey, LIBRARY, 'kCFURLVolumeIsJournalingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsSparseFilesKey = null

pub fn cf_url_volume_supports_sparse_files_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsSparseFilesKey, LIBRARY, 'kCFURLVolumeSupportsSparseFilesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsZeroRunsKey = null

pub fn cf_url_volume_supports_zero_runs_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsZeroRunsKey, LIBRARY, 'kCFURLVolumeSupportsZeroRunsKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsCaseSensitiveNamesKey = null

pub fn cf_url_volume_supports_case_sensitive_names_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsCaseSensitiveNamesKey, LIBRARY, 'kCFURLVolumeSupportsCaseSensitiveNamesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsCasePreservedNamesKey = null

pub fn cf_url_volume_supports_case_preserved_names_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsCasePreservedNamesKey, LIBRARY, 'kCFURLVolumeSupportsCasePreservedNamesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsRootDirectoryDatesKey = null

pub fn cf_url_volume_supports_root_directory_dates_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsRootDirectoryDatesKey, LIBRARY, 'kCFURLVolumeSupportsRootDirectoryDatesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsVolumeSizesKey = null

pub fn cf_url_volume_supports_volume_sizes_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsVolumeSizesKey, LIBRARY, 'kCFURLVolumeSupportsVolumeSizesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsRenamingKey = null

pub fn cf_url_volume_supports_renaming_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsRenamingKey, LIBRARY, 'kCFURLVolumeSupportsRenamingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsAdvisoryFileLockingKey = null

pub fn cf_url_volume_supports_advisory_file_locking_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsAdvisoryFileLockingKey, LIBRARY, 'kCFURLVolumeSupportsAdvisoryFileLockingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsExtendedSecurityKey = null

pub fn cf_url_volume_supports_extended_security_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsExtendedSecurityKey, LIBRARY, 'kCFURLVolumeSupportsExtendedSecurityKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsBrowsableKey = null

pub fn cf_url_volume_is_browsable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsBrowsableKey, LIBRARY, 'kCFURLVolumeIsBrowsableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeMaximumFileSizeKey = null

pub fn cf_url_volume_maximum_file_size_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeMaximumFileSizeKey, LIBRARY, 'kCFURLVolumeMaximumFileSizeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsEjectableKey = null

pub fn cf_url_volume_is_ejectable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsEjectableKey, LIBRARY, 'kCFURLVolumeIsEjectableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsRemovableKey = null

pub fn cf_url_volume_is_removable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsRemovableKey, LIBRARY, 'kCFURLVolumeIsRemovableKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsInternalKey = null

pub fn cf_url_volume_is_internal_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsInternalKey, LIBRARY, 'kCFURLVolumeIsInternalKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsAutomountedKey = null

pub fn cf_url_volume_is_automounted_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsAutomountedKey, LIBRARY, 'kCFURLVolumeIsAutomountedKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsLocalKey = null

pub fn cf_url_volume_is_local_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsLocalKey, LIBRARY, 'kCFURLVolumeIsLocalKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsReadOnlyKey = null

pub fn cf_url_volume_is_read_only_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsReadOnlyKey, LIBRARY, 'kCFURLVolumeIsReadOnlyKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeCreationDateKey = null

pub fn cf_url_volume_creation_date_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeCreationDateKey, LIBRARY, 'kCFURLVolumeCreationDateKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeURLForRemountingKey = null

pub fn cf_url_volume_url_for_remounting_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeURLForRemountingKey, LIBRARY, 'kCFURLVolumeURLForRemountingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeUUIDStringKey = null

pub fn cf_url_volume_uuid_string_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeUUIDStringKey, LIBRARY, 'kCFURLVolumeUUIDStringKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeNameKey = null

pub fn cf_url_volume_name_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeNameKey, LIBRARY, 'kCFURLVolumeNameKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeLocalizedNameKey = null

pub fn cf_url_volume_localized_name_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeLocalizedNameKey, LIBRARY, 'kCFURLVolumeLocalizedNameKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsEncryptedKey = null

pub fn cf_url_volume_is_encrypted_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsEncryptedKey, LIBRARY, 'kCFURLVolumeIsEncryptedKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeIsRootFileSystemKey = null

pub fn cf_url_volume_is_root_file_system_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeIsRootFileSystemKey, LIBRARY, 'kCFURLVolumeIsRootFileSystemKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsCompressionKey = null

pub fn cf_url_volume_supports_compression_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsCompressionKey, LIBRARY, 'kCFURLVolumeSupportsCompressionKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsFileCloningKey = null

pub fn cf_url_volume_supports_file_cloning_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsFileCloningKey, LIBRARY, 'kCFURLVolumeSupportsFileCloningKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsSwapRenamingKey = null

pub fn cf_url_volume_supports_swap_renaming_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsSwapRenamingKey, LIBRARY, 'kCFURLVolumeSupportsSwapRenamingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsExclusiveRenamingKey = null

pub fn cf_url_volume_supports_exclusive_renaming_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsExclusiveRenamingKey, LIBRARY, 'kCFURLVolumeSupportsExclusiveRenamingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsImmutableFilesKey = null

pub fn cf_url_volume_supports_immutable_files_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsImmutableFilesKey, LIBRARY, 'kCFURLVolumeSupportsImmutableFilesKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsAccessPermissionsKey = null

pub fn cf_url_volume_supports_access_permissions_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsAccessPermissionsKey, LIBRARY, 'kCFURLVolumeSupportsAccessPermissionsKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSupportsFileProtectionKey = null

pub fn cf_url_volume_supports_file_protection_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLVolumeSupportsFileProtectionKey, LIBRARY, 'kCFURLVolumeSupportsFileProtectionKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeTypeNameKey = null

pub fn cf_url_volume_type_name_key():cf_string_t { // macOS 13.3
    return *(objc.cached_symbol(&g_kCFURLVolumeTypeNameKey, LIBRARY, 'kCFURLVolumeTypeNameKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeSubtypeKey = null

pub fn cf_url_volume_subtype_key():cf_string_t { // macOS 13.3
    return *(objc.cached_symbol(&g_kCFURLVolumeSubtypeKey, LIBRARY, 'kCFURLVolumeSubtypeKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLVolumeMountFromLocationKey = null

pub fn cf_url_volume_mount_from_location_key():cf_string_t { // macOS 13.3
    return *(objc.cached_symbol(&g_kCFURLVolumeMountFromLocationKey, LIBRARY, 'kCFURLVolumeMountFromLocationKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLIsUbiquitousItemKey = null

pub fn cf_urlis_ubiquitous_item_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLIsUbiquitousItemKey, LIBRARY, 'kCFURLIsUbiquitousItemKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemHasUnresolvedConflictsKey = null

pub fn cf_url_ubiquitous_item_has_unresolved_conflicts_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemHasUnresolvedConflictsKey, LIBRARY, 'kCFURLUbiquitousItemHasUnresolvedConflictsKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemIsDownloadingKey = null

pub fn cf_url_ubiquitous_item_is_downloading_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemIsDownloadingKey, LIBRARY, 'kCFURLUbiquitousItemIsDownloadingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemIsUploadedKey = null

pub fn cf_url_ubiquitous_item_is_uploaded_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemIsUploadedKey, LIBRARY, 'kCFURLUbiquitousItemIsUploadedKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemIsUploadingKey = null

pub fn cf_url_ubiquitous_item_is_uploading_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemIsUploadingKey, LIBRARY, 'kCFURLUbiquitousItemIsUploadingKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemDownloadingStatusKey = null

pub fn cf_url_ubiquitous_item_downloading_status_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemDownloadingStatusKey, LIBRARY, 'kCFURLUbiquitousItemDownloadingStatusKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemDownloadingErrorKey = null

pub fn cf_url_ubiquitous_item_downloading_error_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemDownloadingErrorKey, LIBRARY, 'kCFURLUbiquitousItemDownloadingErrorKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemUploadingErrorKey = null

pub fn cf_url_ubiquitous_item_uploading_error_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemUploadingErrorKey, LIBRARY, 'kCFURLUbiquitousItemUploadingErrorKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemIsExcludedFromSyncKey = null

pub fn cf_url_ubiquitous_item_is_excluded_from_sync_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemIsExcludedFromSyncKey, LIBRARY, 'kCFURLUbiquitousItemIsExcludedFromSyncKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemDownloadingStatusNotDownloaded = null

pub fn cf_url_ubiquitous_item_downloading_status_not_downloaded():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemDownloadingStatusNotDownloaded, LIBRARY, 'kCFURLUbiquitousItemDownloadingStatusNotDownloaded') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemDownloadingStatusDownloaded = null

pub fn cf_url_ubiquitous_item_downloading_status_downloaded():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemDownloadingStatusDownloaded, LIBRARY, 'kCFURLUbiquitousItemDownloadingStatusDownloaded') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemDownloadingStatusCurrent = null

pub fn cf_url_ubiquitous_item_downloading_status_current():cf_string_t {
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemDownloadingStatusCurrent, LIBRARY, 'kCFURLUbiquitousItemDownloadingStatusCurrent') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemSupportedSyncControlsKey = null

pub fn cf_url_ubiquitous_item_supported_sync_controls_key():cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemSupportedSyncControlsKey, LIBRARY, 'kCFURLUbiquitousItemSupportedSyncControlsKey') as ptr<cf_string_t>)
}

anyptr g_kCFURLUbiquitousItemIsSyncPausedKey = null

pub fn cf_url_ubiquitous_item_is_sync_paused_key():cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCFURLUbiquitousItemIsSyncPausedKey, LIBRARY, 'kCFURLUbiquitousItemIsSyncPausedKey') as ptr<cf_string_t>)
}

anyptr g_CFURLCreateBookmarkData = null

pub fn cf_url_create_bookmark_data(cf_allocator_t allocator, cf_url_t url, cf_url_bookmark_creation_options_t options, cf_array_t resource_properties_to_include, cf_url_t relative_to_url, ptr<cf_error_t> error):cf_data_t {
    objc.cached_symbol(&g_CFURLCreateBookmarkData, LIBRARY, 'CFURLCreateBookmarkData')
    var call = (&g_CFURLCreateBookmarkData as anyptr) as fn(cf_allocator_t, cf_url_t, cf_url_bookmark_creation_options_t, cf_array_t, cf_url_t, ptr<cf_error_t>):cf_data_t
    return call(allocator, url, options, resource_properties_to_include, relative_to_url, error)
}

anyptr g_CFURLCreateByResolvingBookmarkData = null

pub fn cf_url_create_by_resolving_bookmark_data(cf_allocator_t allocator, cf_data_t bookmark, cf_url_bookmark_resolution_options_t options, cf_url_t relative_to_url, cf_array_t resource_properties_to_include, ptr<bool> is_stale, ptr<cf_error_t> error):cf_url_t {
    objc.cached_symbol(&g_CFURLCreateByResolvingBookmarkData, LIBRARY, 'CFURLCreateByResolvingBookmarkData')
    var call = (&g_CFURLCreateByResolvingBookmarkData as anyptr) as fn(cf_allocator_t, cf_data_t, cf_url_bookmark_resolution_options_t, cf_url_t, cf_array_t, ptr<bool>, ptr<cf_error_t>):cf_url_t
    return call(allocator, bookmark, options, relative_to_url, resource_properties_to_include, is_stale, error)
}

anyptr g_CFURLCreateResourcePropertiesForKeysFromBookmarkData = null

pub fn cf_url_create_resource_properties_for_keys_from_bookmark_data(cf_allocator_t allocator, cf_array_t resource_properties_to_return, cf_data_t bookmark):cf_dictionary_t {
    objc.cached_symbol(&g_CFURLCreateResourcePropertiesForKeysFromBookmarkData, LIBRARY, 'CFURLCreateResourcePropertiesForKeysFromBookmarkData')
    var call = (&g_CFURLCreateResourcePropertiesForKeysFromBookmarkData as anyptr) as fn(cf_allocator_t, cf_array_t, cf_data_t):cf_dictionary_t
    return call(allocator, resource_properties_to_return, bookmark)
}

anyptr g_CFURLCreateResourcePropertyForKeyFromBookmarkData = null

pub fn cf_url_create_resource_property_for_key_from_bookmark_data(cf_allocator_t allocator, cf_string_t resource_property_key, cf_data_t bookmark):anyptr {
    objc.cached_symbol(&g_CFURLCreateResourcePropertyForKeyFromBookmarkData, LIBRARY, 'CFURLCreateResourcePropertyForKeyFromBookmarkData')
    var call = (&g_CFURLCreateResourcePropertyForKeyFromBookmarkData as anyptr) as fn(cf_allocator_t, cf_string_t, cf_data_t):anyptr
    return call(allocator, resource_property_key, bookmark)
}

anyptr g_CFURLCreateBookmarkDataFromFile = null

pub fn cf_url_create_bookmark_data_from_file(cf_allocator_t allocator, cf_url_t file_url, ptr<cf_error_t> error_ref):cf_data_t {
    objc.cached_symbol(&g_CFURLCreateBookmarkDataFromFile, LIBRARY, 'CFURLCreateBookmarkDataFromFile')
    var call = (&g_CFURLCreateBookmarkDataFromFile as anyptr) as fn(cf_allocator_t, cf_url_t, ptr<cf_error_t>):cf_data_t
    return call(allocator, file_url, error_ref)
}

anyptr g_CFURLWriteBookmarkDataToFile = null

pub fn cf_url_write_bookmark_data_to_file(cf_data_t bookmark_ref, cf_url_t file_url, u64 options, ptr<cf_error_t> error_ref):bool {
    objc.cached_symbol(&g_CFURLWriteBookmarkDataToFile, LIBRARY, 'CFURLWriteBookmarkDataToFile')
    var call = (&g_CFURLWriteBookmarkDataToFile as anyptr) as fn(cf_data_t, cf_url_t, u64, ptr<cf_error_t>):bool
    return call(bookmark_ref, file_url, options, error_ref)
}

anyptr g_CFURLStartAccessingSecurityScopedResource = null

pub fn cf_url_start_accessing_security_scoped_resource(cf_url_t url):bool {
    objc.cached_symbol(&g_CFURLStartAccessingSecurityScopedResource, LIBRARY, 'CFURLStartAccessingSecurityScopedResource')
    var call = (&g_CFURLStartAccessingSecurityScopedResource as anyptr) as fn(cf_url_t):bool
    return call(url)
}

anyptr g_CFURLStopAccessingSecurityScopedResource = null

pub fn cf_url_stop_accessing_security_scoped_resource(cf_url_t url) {
    objc.cached_symbol(&g_CFURLStopAccessingSecurityScopedResource, LIBRARY, 'CFURLStopAccessingSecurityScopedResource')
    var call = (&g_CFURLStopAccessingSecurityScopedResource as anyptr) as fn(cf_url_t):void
    call(url)
}

anyptr g_kCFRunLoopDefaultMode = null

pub fn cf_run_loop_default_mode():cf_run_loop_mode_t {
    return *(objc.cached_symbol(&g_kCFRunLoopDefaultMode, LIBRARY, 'kCFRunLoopDefaultMode') as ptr<cf_run_loop_mode_t>)
}

anyptr g_kCFRunLoopCommonModes = null

pub fn cf_run_loop_common_modes():cf_run_loop_mode_t {
    return *(objc.cached_symbol(&g_kCFRunLoopCommonModes, LIBRARY, 'kCFRunLoopCommonModes') as ptr<cf_run_loop_mode_t>)
}

anyptr g_CFRunLoopGetTypeID = null

pub fn cf_run_loop_get_type_id():u64 {
    objc.cached_symbol(&g_CFRunLoopGetTypeID, LIBRARY, 'CFRunLoopGetTypeID')
    var call = (&g_CFRunLoopGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFRunLoopGetCurrent = null

pub fn cf_run_loop_get_current():cf_run_loop_t {
    objc.cached_symbol(&g_CFRunLoopGetCurrent, LIBRARY, 'CFRunLoopGetCurrent')
    var call = (&g_CFRunLoopGetCurrent as anyptr) as fn():cf_run_loop_t
    return call()
}

anyptr g_CFRunLoopGetMain = null

pub fn cf_run_loop_get_main():cf_run_loop_t {
    objc.cached_symbol(&g_CFRunLoopGetMain, LIBRARY, 'CFRunLoopGetMain')
    var call = (&g_CFRunLoopGetMain as anyptr) as fn():cf_run_loop_t
    return call()
}

anyptr g_CFRunLoopCopyCurrentMode = null

pub fn cf_run_loop_copy_current_mode(cf_run_loop_t rl):cf_run_loop_mode_t {
    objc.cached_symbol(&g_CFRunLoopCopyCurrentMode, LIBRARY, 'CFRunLoopCopyCurrentMode')
    var call = (&g_CFRunLoopCopyCurrentMode as anyptr) as fn(cf_run_loop_t):cf_run_loop_mode_t
    return call(rl)
}

anyptr g_CFRunLoopCopyAllModes = null

pub fn cf_run_loop_copy_all_modes(cf_run_loop_t rl):cf_array_t {
    objc.cached_symbol(&g_CFRunLoopCopyAllModes, LIBRARY, 'CFRunLoopCopyAllModes')
    var call = (&g_CFRunLoopCopyAllModes as anyptr) as fn(cf_run_loop_t):cf_array_t
    return call(rl)
}

anyptr g_CFRunLoopAddCommonMode = null

pub fn cf_run_loop_add_common_mode(cf_run_loop_t rl, cf_run_loop_mode_t mode) {
    objc.cached_symbol(&g_CFRunLoopAddCommonMode, LIBRARY, 'CFRunLoopAddCommonMode')
    var call = (&g_CFRunLoopAddCommonMode as anyptr) as fn(cf_run_loop_t, cf_run_loop_mode_t):void
    call(rl, mode)
}

anyptr g_CFRunLoopGetNextTimerFireDate = null

pub fn cf_run_loop_get_next_timer_fire_date(cf_run_loop_t rl, cf_run_loop_mode_t mode):f64 {
    objc.cached_symbol(&g_CFRunLoopGetNextTimerFireDate, LIBRARY, 'CFRunLoopGetNextTimerFireDate')
    var call = (&g_CFRunLoopGetNextTimerFireDate as anyptr) as fn(cf_run_loop_t, cf_run_loop_mode_t):f64
    return call(rl, mode)
}

anyptr g_CFRunLoopRun = null

pub fn cf_run_loop_run() {
    objc.cached_symbol(&g_CFRunLoopRun, LIBRARY, 'CFRunLoopRun')
    var call = (&g_CFRunLoopRun as anyptr) as fn():void
    call()
}

anyptr g_CFRunLoopRunInMode = null

pub fn cf_run_loop_run_in_mode(cf_run_loop_mode_t mode, f64 seconds, bool return_after_source_handled):cf_run_loop_run_result_t {
    objc.cached_symbol(&g_CFRunLoopRunInMode, LIBRARY, 'CFRunLoopRunInMode')
    var call = (&g_CFRunLoopRunInMode as anyptr) as fn(cf_run_loop_mode_t, f64, bool):cf_run_loop_run_result_t
    return call(mode, seconds, return_after_source_handled)
}

anyptr g_CFRunLoopIsWaiting = null

pub fn cf_run_loop_is_waiting(cf_run_loop_t rl):bool {
    objc.cached_symbol(&g_CFRunLoopIsWaiting, LIBRARY, 'CFRunLoopIsWaiting')
    var call = (&g_CFRunLoopIsWaiting as anyptr) as fn(cf_run_loop_t):bool
    return call(rl)
}

anyptr g_CFRunLoopWakeUp = null

pub fn cf_run_loop_wake_up(cf_run_loop_t rl) {
    objc.cached_symbol(&g_CFRunLoopWakeUp, LIBRARY, 'CFRunLoopWakeUp')
    var call = (&g_CFRunLoopWakeUp as anyptr) as fn(cf_run_loop_t):void
    call(rl)
}

anyptr g_CFRunLoopStop = null

pub fn cf_run_loop_stop(cf_run_loop_t rl) {
    objc.cached_symbol(&g_CFRunLoopStop, LIBRARY, 'CFRunLoopStop')
    var call = (&g_CFRunLoopStop as anyptr) as fn(cf_run_loop_t):void
    call(rl)
}

anyptr g_CFRunLoopPerformBlock = null

pub fn cf_run_loop_perform_block(cf_run_loop_t rl, anyptr mode, fn():void block) {
    objc.cached_symbol(&g_CFRunLoopPerformBlock, LIBRARY, 'CFRunLoopPerformBlock')
    var call = (&g_CFRunLoopPerformBlock as anyptr) as fn(cf_run_loop_t, anyptr, anyptr):void
    var block_block = objc.block0(block, block)
    call(rl, mode, &block_block as anyptr)
}

anyptr g_CFRunLoopContainsSource = null

pub fn cf_run_loop_contains_source(cf_run_loop_t rl, cf_run_loop_source_t source, cf_run_loop_mode_t mode):bool {
    objc.cached_symbol(&g_CFRunLoopContainsSource, LIBRARY, 'CFRunLoopContainsSource')
    var call = (&g_CFRunLoopContainsSource as anyptr) as fn(cf_run_loop_t, cf_run_loop_source_t, cf_run_loop_mode_t):bool
    return call(rl, source, mode)
}

anyptr g_CFRunLoopAddSource = null

pub fn cf_run_loop_add_source(cf_run_loop_t rl, cf_run_loop_source_t source, cf_run_loop_mode_t mode) {
    objc.cached_symbol(&g_CFRunLoopAddSource, LIBRARY, 'CFRunLoopAddSource')
    var call = (&g_CFRunLoopAddSource as anyptr) as fn(cf_run_loop_t, cf_run_loop_source_t, cf_run_loop_mode_t):void
    call(rl, source, mode)
}

anyptr g_CFRunLoopRemoveSource = null

pub fn cf_run_loop_remove_source(cf_run_loop_t rl, cf_run_loop_source_t source, cf_run_loop_mode_t mode) {
    objc.cached_symbol(&g_CFRunLoopRemoveSource, LIBRARY, 'CFRunLoopRemoveSource')
    var call = (&g_CFRunLoopRemoveSource as anyptr) as fn(cf_run_loop_t, cf_run_loop_source_t, cf_run_loop_mode_t):void
    call(rl, source, mode)
}

anyptr g_CFRunLoopContainsObserver = null

pub fn cf_run_loop_contains_observer(cf_run_loop_t rl, cf_run_loop_observer_t observer, cf_run_loop_mode_t mode):bool {
    objc.cached_symbol(&g_CFRunLoopContainsObserver, LIBRARY, 'CFRunLoopContainsObserver')
    var call = (&g_CFRunLoopContainsObserver as anyptr) as fn(cf_run_loop_t, cf_run_loop_observer_t, cf_run_loop_mode_t):bool
    return call(rl, observer, mode)
}

anyptr g_CFRunLoopAddObserver = null

pub fn cf_run_loop_add_observer(cf_run_loop_t rl, cf_run_loop_observer_t observer, cf_run_loop_mode_t mode) {
    objc.cached_symbol(&g_CFRunLoopAddObserver, LIBRARY, 'CFRunLoopAddObserver')
    var call = (&g_CFRunLoopAddObserver as anyptr) as fn(cf_run_loop_t, cf_run_loop_observer_t, cf_run_loop_mode_t):void
    call(rl, observer, mode)
}

anyptr g_CFRunLoopRemoveObserver = null

pub fn cf_run_loop_remove_observer(cf_run_loop_t rl, cf_run_loop_observer_t observer, cf_run_loop_mode_t mode) {
    objc.cached_symbol(&g_CFRunLoopRemoveObserver, LIBRARY, 'CFRunLoopRemoveObserver')
    var call = (&g_CFRunLoopRemoveObserver as anyptr) as fn(cf_run_loop_t, cf_run_loop_observer_t, cf_run_loop_mode_t):void
    call(rl, observer, mode)
}

anyptr g_CFRunLoopContainsTimer = null

pub fn cf_run_loop_contains_timer(cf_run_loop_t rl, cf_run_loop_timer_t timer, cf_run_loop_mode_t mode):bool {
    objc.cached_symbol(&g_CFRunLoopContainsTimer, LIBRARY, 'CFRunLoopContainsTimer')
    var call = (&g_CFRunLoopContainsTimer as anyptr) as fn(cf_run_loop_t, cf_run_loop_timer_t, cf_run_loop_mode_t):bool
    return call(rl, timer, mode)
}

anyptr g_CFRunLoopAddTimer = null

pub fn cf_run_loop_add_timer(cf_run_loop_t rl, cf_run_loop_timer_t timer, cf_run_loop_mode_t mode) {
    objc.cached_symbol(&g_CFRunLoopAddTimer, LIBRARY, 'CFRunLoopAddTimer')
    var call = (&g_CFRunLoopAddTimer as anyptr) as fn(cf_run_loop_t, cf_run_loop_timer_t, cf_run_loop_mode_t):void
    call(rl, timer, mode)
}

anyptr g_CFRunLoopRemoveTimer = null

pub fn cf_run_loop_remove_timer(cf_run_loop_t rl, cf_run_loop_timer_t timer, cf_run_loop_mode_t mode) {
    objc.cached_symbol(&g_CFRunLoopRemoveTimer, LIBRARY, 'CFRunLoopRemoveTimer')
    var call = (&g_CFRunLoopRemoveTimer as anyptr) as fn(cf_run_loop_t, cf_run_loop_timer_t, cf_run_loop_mode_t):void
    call(rl, timer, mode)
}

anyptr g_CFRunLoopSourceGetTypeID = null

pub fn cf_run_loop_source_get_type_id():u64 {
    objc.cached_symbol(&g_CFRunLoopSourceGetTypeID, LIBRARY, 'CFRunLoopSourceGetTypeID')
    var call = (&g_CFRunLoopSourceGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFRunLoopSourceCreate = null

pub fn cf_run_loop_source_create(cf_allocator_t allocator, int order, ptr<cf_run_loop_source_context_t> context):cf_run_loop_source_t {
    objc.cached_symbol(&g_CFRunLoopSourceCreate, LIBRARY, 'CFRunLoopSourceCreate')
    var call = (&g_CFRunLoopSourceCreate as anyptr) as fn(cf_allocator_t, int, ptr<cf_run_loop_source_context_t>):cf_run_loop_source_t
    return call(allocator, order, context)
}

anyptr g_CFRunLoopSourceGetOrder = null

pub fn cf_run_loop_source_get_order(cf_run_loop_source_t source):int {
    objc.cached_symbol(&g_CFRunLoopSourceGetOrder, LIBRARY, 'CFRunLoopSourceGetOrder')
    var call = (&g_CFRunLoopSourceGetOrder as anyptr) as fn(cf_run_loop_source_t):int
    return call(source)
}

anyptr g_CFRunLoopSourceInvalidate = null

pub fn cf_run_loop_source_invalidate(cf_run_loop_source_t source) {
    objc.cached_symbol(&g_CFRunLoopSourceInvalidate, LIBRARY, 'CFRunLoopSourceInvalidate')
    var call = (&g_CFRunLoopSourceInvalidate as anyptr) as fn(cf_run_loop_source_t):void
    call(source)
}

anyptr g_CFRunLoopSourceIsValid = null

pub fn cf_run_loop_source_is_valid(cf_run_loop_source_t source):bool {
    objc.cached_symbol(&g_CFRunLoopSourceIsValid, LIBRARY, 'CFRunLoopSourceIsValid')
    var call = (&g_CFRunLoopSourceIsValid as anyptr) as fn(cf_run_loop_source_t):bool
    return call(source)
}

anyptr g_CFRunLoopSourceGetContext = null

pub fn cf_run_loop_source_get_context(cf_run_loop_source_t source, ptr<cf_run_loop_source_context_t> context) {
    objc.cached_symbol(&g_CFRunLoopSourceGetContext, LIBRARY, 'CFRunLoopSourceGetContext')
    var call = (&g_CFRunLoopSourceGetContext as anyptr) as fn(cf_run_loop_source_t, ptr<cf_run_loop_source_context_t>):void
    call(source, context)
}

anyptr g_CFRunLoopSourceSignal = null

pub fn cf_run_loop_source_signal(cf_run_loop_source_t source) {
    objc.cached_symbol(&g_CFRunLoopSourceSignal, LIBRARY, 'CFRunLoopSourceSignal')
    var call = (&g_CFRunLoopSourceSignal as anyptr) as fn(cf_run_loop_source_t):void
    call(source)
}

anyptr g_CFRunLoopObserverGetTypeID = null

pub fn cf_run_loop_observer_get_type_id():u64 {
    objc.cached_symbol(&g_CFRunLoopObserverGetTypeID, LIBRARY, 'CFRunLoopObserverGetTypeID')
    var call = (&g_CFRunLoopObserverGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFRunLoopObserverCreate = null

pub fn cf_run_loop_observer_create(cf_allocator_t allocator, u64 activities, bool repeats, int order, anyptr callout, ptr<cf_run_loop_observer_context_t> context):cf_run_loop_observer_t {
    objc.cached_symbol(&g_CFRunLoopObserverCreate, LIBRARY, 'CFRunLoopObserverCreate')
    var call = (&g_CFRunLoopObserverCreate as anyptr) as fn(cf_allocator_t, u64, bool, int, anyptr, ptr<cf_run_loop_observer_context_t>):cf_run_loop_observer_t
    return call(allocator, activities, repeats, order, callout, context)
}

anyptr g_CFRunLoopObserverCreateWithHandler = null

pub fn cf_run_loop_observer_create_with_handler(cf_allocator_t allocator, u64 activities, bool repeats, int order, fn(cf_run_loop_observer_t, cf_run_loop_activity_t):void block):cf_run_loop_observer_t {
    objc.cached_symbol(&g_CFRunLoopObserverCreateWithHandler, LIBRARY, 'CFRunLoopObserverCreateWithHandler')
    var call = (&g_CFRunLoopObserverCreateWithHandler as anyptr) as fn(cf_allocator_t, u64, bool, int, anyptr):cf_run_loop_observer_t
    var block_block = objc.block2(block, block)
    return call(allocator, activities, repeats, order, &block_block as anyptr)
}

anyptr g_CFRunLoopObserverGetActivities = null

pub fn cf_run_loop_observer_get_activities(cf_run_loop_observer_t observer):u64 {
    objc.cached_symbol(&g_CFRunLoopObserverGetActivities, LIBRARY, 'CFRunLoopObserverGetActivities')
    var call = (&g_CFRunLoopObserverGetActivities as anyptr) as fn(cf_run_loop_observer_t):u64
    return call(observer)
}

anyptr g_CFRunLoopObserverDoesRepeat = null

pub fn cf_run_loop_observer_does_repeat(cf_run_loop_observer_t observer):bool {
    objc.cached_symbol(&g_CFRunLoopObserverDoesRepeat, LIBRARY, 'CFRunLoopObserverDoesRepeat')
    var call = (&g_CFRunLoopObserverDoesRepeat as anyptr) as fn(cf_run_loop_observer_t):bool
    return call(observer)
}

anyptr g_CFRunLoopObserverGetOrder = null

pub fn cf_run_loop_observer_get_order(cf_run_loop_observer_t observer):int {
    objc.cached_symbol(&g_CFRunLoopObserverGetOrder, LIBRARY, 'CFRunLoopObserverGetOrder')
    var call = (&g_CFRunLoopObserverGetOrder as anyptr) as fn(cf_run_loop_observer_t):int
    return call(observer)
}

anyptr g_CFRunLoopObserverInvalidate = null

pub fn cf_run_loop_observer_invalidate(cf_run_loop_observer_t observer) {
    objc.cached_symbol(&g_CFRunLoopObserverInvalidate, LIBRARY, 'CFRunLoopObserverInvalidate')
    var call = (&g_CFRunLoopObserverInvalidate as anyptr) as fn(cf_run_loop_observer_t):void
    call(observer)
}

anyptr g_CFRunLoopObserverIsValid = null

pub fn cf_run_loop_observer_is_valid(cf_run_loop_observer_t observer):bool {
    objc.cached_symbol(&g_CFRunLoopObserverIsValid, LIBRARY, 'CFRunLoopObserverIsValid')
    var call = (&g_CFRunLoopObserverIsValid as anyptr) as fn(cf_run_loop_observer_t):bool
    return call(observer)
}

anyptr g_CFRunLoopObserverGetContext = null

pub fn cf_run_loop_observer_get_context(cf_run_loop_observer_t observer, ptr<cf_run_loop_observer_context_t> context) {
    objc.cached_symbol(&g_CFRunLoopObserverGetContext, LIBRARY, 'CFRunLoopObserverGetContext')
    var call = (&g_CFRunLoopObserverGetContext as anyptr) as fn(cf_run_loop_observer_t, ptr<cf_run_loop_observer_context_t>):void
    call(observer, context)
}

anyptr g_CFRunLoopTimerGetTypeID = null

pub fn cf_run_loop_timer_get_type_id():u64 {
    objc.cached_symbol(&g_CFRunLoopTimerGetTypeID, LIBRARY, 'CFRunLoopTimerGetTypeID')
    var call = (&g_CFRunLoopTimerGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFRunLoopTimerCreate = null

pub fn cf_run_loop_timer_create(cf_allocator_t allocator, f64 fire_date, f64 interval, u64 flags, int order, anyptr callout, ptr<cf_run_loop_timer_context_t> context):cf_run_loop_timer_t {
    objc.cached_symbol(&g_CFRunLoopTimerCreate, LIBRARY, 'CFRunLoopTimerCreate')
    var call = (&g_CFRunLoopTimerCreate as anyptr) as fn(cf_allocator_t, f64, f64, u64, int, anyptr, ptr<cf_run_loop_timer_context_t>):cf_run_loop_timer_t
    return call(allocator, fire_date, interval, flags, order, callout, context)
}

anyptr g_CFRunLoopTimerCreateWithHandler = null

pub fn cf_run_loop_timer_create_with_handler(cf_allocator_t allocator, f64 fire_date, f64 interval, u64 flags, int order, fn(cf_run_loop_timer_t):void block):cf_run_loop_timer_t {
    objc.cached_symbol(&g_CFRunLoopTimerCreateWithHandler, LIBRARY, 'CFRunLoopTimerCreateWithHandler')
    var call = (&g_CFRunLoopTimerCreateWithHandler as anyptr) as fn(cf_allocator_t, f64, f64, u64, int, anyptr):cf_run_loop_timer_t
    var block_block = objc.block1(block, block)
    return call(allocator, fire_date, interval, flags, order, &block_block as anyptr)
}

anyptr g_CFRunLoopTimerGetNextFireDate = null

pub fn cf_run_loop_timer_get_next_fire_date(cf_run_loop_timer_t timer):f64 {
    objc.cached_symbol(&g_CFRunLoopTimerGetNextFireDate, LIBRARY, 'CFRunLoopTimerGetNextFireDate')
    var call = (&g_CFRunLoopTimerGetNextFireDate as anyptr) as fn(cf_run_loop_timer_t):f64
    return call(timer)
}

anyptr g_CFRunLoopTimerSetNextFireDate = null

pub fn cf_run_loop_timer_set_next_fire_date(cf_run_loop_timer_t timer, f64 fire_date) {
    objc.cached_symbol(&g_CFRunLoopTimerSetNextFireDate, LIBRARY, 'CFRunLoopTimerSetNextFireDate')
    var call = (&g_CFRunLoopTimerSetNextFireDate as anyptr) as fn(cf_run_loop_timer_t, f64):void
    call(timer, fire_date)
}

anyptr g_CFRunLoopTimerGetInterval = null

pub fn cf_run_loop_timer_get_interval(cf_run_loop_timer_t timer):f64 {
    objc.cached_symbol(&g_CFRunLoopTimerGetInterval, LIBRARY, 'CFRunLoopTimerGetInterval')
    var call = (&g_CFRunLoopTimerGetInterval as anyptr) as fn(cf_run_loop_timer_t):f64
    return call(timer)
}

anyptr g_CFRunLoopTimerDoesRepeat = null

pub fn cf_run_loop_timer_does_repeat(cf_run_loop_timer_t timer):bool {
    objc.cached_symbol(&g_CFRunLoopTimerDoesRepeat, LIBRARY, 'CFRunLoopTimerDoesRepeat')
    var call = (&g_CFRunLoopTimerDoesRepeat as anyptr) as fn(cf_run_loop_timer_t):bool
    return call(timer)
}

anyptr g_CFRunLoopTimerGetOrder = null

pub fn cf_run_loop_timer_get_order(cf_run_loop_timer_t timer):int {
    objc.cached_symbol(&g_CFRunLoopTimerGetOrder, LIBRARY, 'CFRunLoopTimerGetOrder')
    var call = (&g_CFRunLoopTimerGetOrder as anyptr) as fn(cf_run_loop_timer_t):int
    return call(timer)
}

anyptr g_CFRunLoopTimerInvalidate = null

pub fn cf_run_loop_timer_invalidate(cf_run_loop_timer_t timer) {
    objc.cached_symbol(&g_CFRunLoopTimerInvalidate, LIBRARY, 'CFRunLoopTimerInvalidate')
    var call = (&g_CFRunLoopTimerInvalidate as anyptr) as fn(cf_run_loop_timer_t):void
    call(timer)
}

anyptr g_CFRunLoopTimerIsValid = null

pub fn cf_run_loop_timer_is_valid(cf_run_loop_timer_t timer):bool {
    objc.cached_symbol(&g_CFRunLoopTimerIsValid, LIBRARY, 'CFRunLoopTimerIsValid')
    var call = (&g_CFRunLoopTimerIsValid as anyptr) as fn(cf_run_loop_timer_t):bool
    return call(timer)
}

anyptr g_CFRunLoopTimerGetContext = null

pub fn cf_run_loop_timer_get_context(cf_run_loop_timer_t timer, ptr<cf_run_loop_timer_context_t> context) {
    objc.cached_symbol(&g_CFRunLoopTimerGetContext, LIBRARY, 'CFRunLoopTimerGetContext')
    var call = (&g_CFRunLoopTimerGetContext as anyptr) as fn(cf_run_loop_timer_t, ptr<cf_run_loop_timer_context_t>):void
    call(timer, context)
}

anyptr g_CFRunLoopTimerGetTolerance = null

pub fn cf_run_loop_timer_get_tolerance(cf_run_loop_timer_t timer):f64 {
    objc.cached_symbol(&g_CFRunLoopTimerGetTolerance, LIBRARY, 'CFRunLoopTimerGetTolerance')
    var call = (&g_CFRunLoopTimerGetTolerance as anyptr) as fn(cf_run_loop_timer_t):f64
    return call(timer)
}

anyptr g_CFRunLoopTimerSetTolerance = null

pub fn cf_run_loop_timer_set_tolerance(cf_run_loop_timer_t timer, f64 tolerance) {
    objc.cached_symbol(&g_CFRunLoopTimerSetTolerance, LIBRARY, 'CFRunLoopTimerSetTolerance')
    var call = (&g_CFRunLoopTimerSetTolerance as anyptr) as fn(cf_run_loop_timer_t, f64):void
    call(timer, tolerance)
}

anyptr g_CFSocketGetTypeID = null

pub fn cf_socket_get_type_id():u64 {
    objc.cached_symbol(&g_CFSocketGetTypeID, LIBRARY, 'CFSocketGetTypeID')
    var call = (&g_CFSocketGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFSocketCreate = null

pub fn cf_socket_create(cf_allocator_t allocator, i32 protocol_family, i32 socket_type, i32 protocol, u64 call_back_types, anyptr callout, ptr<cf_socket_context_t> context):cf_socket_t {
    objc.cached_symbol(&g_CFSocketCreate, LIBRARY, 'CFSocketCreate')
    var call = (&g_CFSocketCreate as anyptr) as fn(cf_allocator_t, i32, i32, i32, u64, anyptr, ptr<cf_socket_context_t>):cf_socket_t
    return call(allocator, protocol_family, socket_type, protocol, call_back_types, callout, context)
}

anyptr g_CFSocketCreateWithNative = null

pub fn cf_socket_create_with_native(cf_allocator_t allocator, i32 sock, u64 call_back_types, anyptr callout, ptr<cf_socket_context_t> context):cf_socket_t {
    objc.cached_symbol(&g_CFSocketCreateWithNative, LIBRARY, 'CFSocketCreateWithNative')
    var call = (&g_CFSocketCreateWithNative as anyptr) as fn(cf_allocator_t, i32, u64, anyptr, ptr<cf_socket_context_t>):cf_socket_t
    return call(allocator, sock, call_back_types, callout, context)
}

anyptr g_CFSocketCreateWithSocketSignature = null

pub fn cf_socket_create_with_socket_signature(cf_allocator_t allocator, ptr<cf_socket_signature_t> signature, u64 call_back_types, anyptr callout, ptr<cf_socket_context_t> context):cf_socket_t {
    objc.cached_symbol(&g_CFSocketCreateWithSocketSignature, LIBRARY, 'CFSocketCreateWithSocketSignature')
    var call = (&g_CFSocketCreateWithSocketSignature as anyptr) as fn(cf_allocator_t, ptr<cf_socket_signature_t>, u64, anyptr, ptr<cf_socket_context_t>):cf_socket_t
    return call(allocator, signature, call_back_types, callout, context)
}

anyptr g_CFSocketCreateConnectedToSocketSignature = null

pub fn cf_socket_create_connected_to_socket_signature(cf_allocator_t allocator, ptr<cf_socket_signature_t> signature, u64 call_back_types, anyptr callout, ptr<cf_socket_context_t> context, f64 timeout):cf_socket_t {
    objc.cached_symbol(&g_CFSocketCreateConnectedToSocketSignature, LIBRARY, 'CFSocketCreateConnectedToSocketSignature')
    var call = (&g_CFSocketCreateConnectedToSocketSignature as anyptr) as fn(cf_allocator_t, ptr<cf_socket_signature_t>, u64, anyptr, ptr<cf_socket_context_t>, f64):cf_socket_t
    return call(allocator, signature, call_back_types, callout, context, timeout)
}

anyptr g_CFSocketSetAddress = null

pub fn cf_socket_set_address(cf_socket_t s, cf_data_t address):cf_socket_error_t {
    objc.cached_symbol(&g_CFSocketSetAddress, LIBRARY, 'CFSocketSetAddress')
    var call = (&g_CFSocketSetAddress as anyptr) as fn(cf_socket_t, cf_data_t):cf_socket_error_t
    return call(s, address)
}

anyptr g_CFSocketConnectToAddress = null

pub fn cf_socket_connect_to_address(cf_socket_t s, cf_data_t address, f64 timeout):cf_socket_error_t {
    objc.cached_symbol(&g_CFSocketConnectToAddress, LIBRARY, 'CFSocketConnectToAddress')
    var call = (&g_CFSocketConnectToAddress as anyptr) as fn(cf_socket_t, cf_data_t, f64):cf_socket_error_t
    return call(s, address, timeout)
}

anyptr g_CFSocketInvalidate = null

pub fn cf_socket_invalidate(cf_socket_t s) {
    objc.cached_symbol(&g_CFSocketInvalidate, LIBRARY, 'CFSocketInvalidate')
    var call = (&g_CFSocketInvalidate as anyptr) as fn(cf_socket_t):void
    call(s)
}

anyptr g_CFSocketIsValid = null

pub fn cf_socket_is_valid(cf_socket_t s):bool {
    objc.cached_symbol(&g_CFSocketIsValid, LIBRARY, 'CFSocketIsValid')
    var call = (&g_CFSocketIsValid as anyptr) as fn(cf_socket_t):bool
    return call(s)
}

anyptr g_CFSocketCopyAddress = null

pub fn cf_socket_copy_address(cf_socket_t s):cf_data_t {
    objc.cached_symbol(&g_CFSocketCopyAddress, LIBRARY, 'CFSocketCopyAddress')
    var call = (&g_CFSocketCopyAddress as anyptr) as fn(cf_socket_t):cf_data_t
    return call(s)
}

anyptr g_CFSocketCopyPeerAddress = null

pub fn cf_socket_copy_peer_address(cf_socket_t s):cf_data_t {
    objc.cached_symbol(&g_CFSocketCopyPeerAddress, LIBRARY, 'CFSocketCopyPeerAddress')
    var call = (&g_CFSocketCopyPeerAddress as anyptr) as fn(cf_socket_t):cf_data_t
    return call(s)
}

anyptr g_CFSocketGetContext = null

pub fn cf_socket_get_context(cf_socket_t s, ptr<cf_socket_context_t> context) {
    objc.cached_symbol(&g_CFSocketGetContext, LIBRARY, 'CFSocketGetContext')
    var call = (&g_CFSocketGetContext as anyptr) as fn(cf_socket_t, ptr<cf_socket_context_t>):void
    call(s, context)
}

anyptr g_CFSocketGetNative = null

pub fn cf_socket_get_native(cf_socket_t s):i32 {
    objc.cached_symbol(&g_CFSocketGetNative, LIBRARY, 'CFSocketGetNative')
    var call = (&g_CFSocketGetNative as anyptr) as fn(cf_socket_t):i32
    return call(s)
}

anyptr g_CFSocketCreateRunLoopSource = null

pub fn cf_socket_create_run_loop_source(cf_allocator_t allocator, cf_socket_t s, int order):cf_run_loop_source_t {
    objc.cached_symbol(&g_CFSocketCreateRunLoopSource, LIBRARY, 'CFSocketCreateRunLoopSource')
    var call = (&g_CFSocketCreateRunLoopSource as anyptr) as fn(cf_allocator_t, cf_socket_t, int):cf_run_loop_source_t
    return call(allocator, s, order)
}

anyptr g_CFSocketGetSocketFlags = null

pub fn cf_socket_get_socket_flags(cf_socket_t s):u64 {
    objc.cached_symbol(&g_CFSocketGetSocketFlags, LIBRARY, 'CFSocketGetSocketFlags')
    var call = (&g_CFSocketGetSocketFlags as anyptr) as fn(cf_socket_t):u64
    return call(s)
}

anyptr g_CFSocketSetSocketFlags = null

pub fn cf_socket_set_socket_flags(cf_socket_t s, u64 flags) {
    objc.cached_symbol(&g_CFSocketSetSocketFlags, LIBRARY, 'CFSocketSetSocketFlags')
    var call = (&g_CFSocketSetSocketFlags as anyptr) as fn(cf_socket_t, u64):void
    call(s, flags)
}

anyptr g_CFSocketDisableCallBacks = null

pub fn cf_socket_disable_call_backs(cf_socket_t s, u64 call_back_types) {
    objc.cached_symbol(&g_CFSocketDisableCallBacks, LIBRARY, 'CFSocketDisableCallBacks')
    var call = (&g_CFSocketDisableCallBacks as anyptr) as fn(cf_socket_t, u64):void
    call(s, call_back_types)
}

anyptr g_CFSocketEnableCallBacks = null

pub fn cf_socket_enable_call_backs(cf_socket_t s, u64 call_back_types) {
    objc.cached_symbol(&g_CFSocketEnableCallBacks, LIBRARY, 'CFSocketEnableCallBacks')
    var call = (&g_CFSocketEnableCallBacks as anyptr) as fn(cf_socket_t, u64):void
    call(s, call_back_types)
}

anyptr g_CFSocketSendData = null

pub fn cf_socket_send_data(cf_socket_t s, cf_data_t address, cf_data_t data, f64 timeout):cf_socket_error_t {
    objc.cached_symbol(&g_CFSocketSendData, LIBRARY, 'CFSocketSendData')
    var call = (&g_CFSocketSendData as anyptr) as fn(cf_socket_t, cf_data_t, cf_data_t, f64):cf_socket_error_t
    return call(s, address, data, timeout)
}

anyptr g_CFSocketRegisterValue = null

pub fn cf_socket_register_value(ptr<cf_socket_signature_t> name_server_signature, f64 timeout, cf_string_t name, cf_property_list_t value):cf_socket_error_t {
    objc.cached_symbol(&g_CFSocketRegisterValue, LIBRARY, 'CFSocketRegisterValue')
    var call = (&g_CFSocketRegisterValue as anyptr) as fn(ptr<cf_socket_signature_t>, f64, cf_string_t, cf_property_list_t):cf_socket_error_t
    return call(name_server_signature, timeout, name, value)
}

anyptr g_CFSocketCopyRegisteredValue = null

pub fn cf_socket_copy_registered_value(ptr<cf_socket_signature_t> name_server_signature, f64 timeout, cf_string_t name, ptr<cf_property_list_t> value, ptr<cf_data_t> name_server_address):cf_socket_error_t {
    objc.cached_symbol(&g_CFSocketCopyRegisteredValue, LIBRARY, 'CFSocketCopyRegisteredValue')
    var call = (&g_CFSocketCopyRegisteredValue as anyptr) as fn(ptr<cf_socket_signature_t>, f64, cf_string_t, ptr<cf_property_list_t>, ptr<cf_data_t>):cf_socket_error_t
    return call(name_server_signature, timeout, name, value, name_server_address)
}

anyptr g_CFSocketRegisterSocketSignature = null

pub fn cf_socket_register_socket_signature(ptr<cf_socket_signature_t> name_server_signature, f64 timeout, cf_string_t name, ptr<cf_socket_signature_t> signature):cf_socket_error_t {
    objc.cached_symbol(&g_CFSocketRegisterSocketSignature, LIBRARY, 'CFSocketRegisterSocketSignature')
    var call = (&g_CFSocketRegisterSocketSignature as anyptr) as fn(ptr<cf_socket_signature_t>, f64, cf_string_t, ptr<cf_socket_signature_t>):cf_socket_error_t
    return call(name_server_signature, timeout, name, signature)
}

anyptr g_CFSocketCopyRegisteredSocketSignature = null

pub fn cf_socket_copy_registered_socket_signature(ptr<cf_socket_signature_t> name_server_signature, f64 timeout, cf_string_t name, ptr<cf_socket_signature_t> signature, ptr<cf_data_t> name_server_address):cf_socket_error_t {
    objc.cached_symbol(&g_CFSocketCopyRegisteredSocketSignature, LIBRARY, 'CFSocketCopyRegisteredSocketSignature')
    var call = (&g_CFSocketCopyRegisteredSocketSignature as anyptr) as fn(ptr<cf_socket_signature_t>, f64, cf_string_t, ptr<cf_socket_signature_t>, ptr<cf_data_t>):cf_socket_error_t
    return call(name_server_signature, timeout, name, signature, name_server_address)
}

anyptr g_CFSocketUnregister = null

pub fn cf_socket_unregister(ptr<cf_socket_signature_t> name_server_signature, f64 timeout, cf_string_t name):cf_socket_error_t {
    objc.cached_symbol(&g_CFSocketUnregister, LIBRARY, 'CFSocketUnregister')
    var call = (&g_CFSocketUnregister as anyptr) as fn(ptr<cf_socket_signature_t>, f64, cf_string_t):cf_socket_error_t
    return call(name_server_signature, timeout, name)
}

anyptr g_CFSocketSetDefaultNameRegistryPortNumber = null

pub fn cf_socket_set_default_name_registry_port_number(u16 port) {
    objc.cached_symbol(&g_CFSocketSetDefaultNameRegistryPortNumber, LIBRARY, 'CFSocketSetDefaultNameRegistryPortNumber')
    var call = (&g_CFSocketSetDefaultNameRegistryPortNumber as anyptr) as fn(u16):void
    call(port)
}

anyptr g_CFSocketGetDefaultNameRegistryPortNumber = null

pub fn cf_socket_get_default_name_registry_port_number():u16 {
    objc.cached_symbol(&g_CFSocketGetDefaultNameRegistryPortNumber, LIBRARY, 'CFSocketGetDefaultNameRegistryPortNumber')
    var call = (&g_CFSocketGetDefaultNameRegistryPortNumber as anyptr) as fn():u16
    return call()
}

anyptr g_kCFSocketCommandKey = null

pub fn cf_socket_command_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFSocketCommandKey, LIBRARY, 'kCFSocketCommandKey') as ptr<cf_string_t>)
}

anyptr g_kCFSocketNameKey = null

pub fn cf_socket_name_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFSocketNameKey, LIBRARY, 'kCFSocketNameKey') as ptr<cf_string_t>)
}

anyptr g_kCFSocketValueKey = null

pub fn cf_socket_value_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFSocketValueKey, LIBRARY, 'kCFSocketValueKey') as ptr<cf_string_t>)
}

anyptr g_kCFSocketResultKey = null

pub fn cf_socket_result_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFSocketResultKey, LIBRARY, 'kCFSocketResultKey') as ptr<cf_string_t>)
}

anyptr g_kCFSocketErrorKey = null

pub fn cf_socket_error_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFSocketErrorKey, LIBRARY, 'kCFSocketErrorKey') as ptr<cf_string_t>)
}

anyptr g_kCFSocketRegisterCommand = null

pub fn cf_socket_register_command():cf_string_t {
    return *(objc.cached_symbol(&g_kCFSocketRegisterCommand, LIBRARY, 'kCFSocketRegisterCommand') as ptr<cf_string_t>)
}

anyptr g_kCFSocketRetrieveCommand = null

pub fn cf_socket_retrieve_command():cf_string_t {
    return *(objc.cached_symbol(&g_kCFSocketRetrieveCommand, LIBRARY, 'kCFSocketRetrieveCommand') as ptr<cf_string_t>)
}

anyptr g_CFReadStreamGetTypeID = null

pub fn cf_read_stream_get_type_id():u64 {
    objc.cached_symbol(&g_CFReadStreamGetTypeID, LIBRARY, 'CFReadStreamGetTypeID')
    var call = (&g_CFReadStreamGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFWriteStreamGetTypeID = null

pub fn cf_write_stream_get_type_id():u64 {
    objc.cached_symbol(&g_CFWriteStreamGetTypeID, LIBRARY, 'CFWriteStreamGetTypeID')
    var call = (&g_CFWriteStreamGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCFStreamPropertyDataWritten = null

pub fn cf_stream_property_data_written():cf_stream_property_key_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertyDataWritten, LIBRARY, 'kCFStreamPropertyDataWritten') as ptr<cf_stream_property_key_t>)
}

anyptr g_CFReadStreamCreateWithBytesNoCopy = null

pub fn cf_read_stream_create_with_bytes_no_copy(cf_allocator_t alloc, ptr<u8> bytes, int length, cf_allocator_t bytes_deallocator):cf_read_stream_t {
    objc.cached_symbol(&g_CFReadStreamCreateWithBytesNoCopy, LIBRARY, 'CFReadStreamCreateWithBytesNoCopy')
    var call = (&g_CFReadStreamCreateWithBytesNoCopy as anyptr) as fn(cf_allocator_t, ptr<u8>, int, cf_allocator_t):cf_read_stream_t
    return call(alloc, bytes, length, bytes_deallocator)
}

anyptr g_CFWriteStreamCreateWithBuffer = null

pub fn cf_write_stream_create_with_buffer(cf_allocator_t alloc, ptr<u8> buffer, int buffer_capacity):cf_write_stream_t {
    objc.cached_symbol(&g_CFWriteStreamCreateWithBuffer, LIBRARY, 'CFWriteStreamCreateWithBuffer')
    var call = (&g_CFWriteStreamCreateWithBuffer as anyptr) as fn(cf_allocator_t, ptr<u8>, int):cf_write_stream_t
    return call(alloc, buffer, buffer_capacity)
}

anyptr g_CFWriteStreamCreateWithAllocatedBuffers = null

pub fn cf_write_stream_create_with_allocated_buffers(cf_allocator_t alloc, cf_allocator_t buffer_allocator):cf_write_stream_t {
    objc.cached_symbol(&g_CFWriteStreamCreateWithAllocatedBuffers, LIBRARY, 'CFWriteStreamCreateWithAllocatedBuffers')
    var call = (&g_CFWriteStreamCreateWithAllocatedBuffers as anyptr) as fn(cf_allocator_t, cf_allocator_t):cf_write_stream_t
    return call(alloc, buffer_allocator)
}

anyptr g_CFReadStreamCreateWithFile = null

pub fn cf_read_stream_create_with_file(cf_allocator_t alloc, cf_url_t file_url):cf_read_stream_t {
    objc.cached_symbol(&g_CFReadStreamCreateWithFile, LIBRARY, 'CFReadStreamCreateWithFile')
    var call = (&g_CFReadStreamCreateWithFile as anyptr) as fn(cf_allocator_t, cf_url_t):cf_read_stream_t
    return call(alloc, file_url)
}

anyptr g_CFWriteStreamCreateWithFile = null

pub fn cf_write_stream_create_with_file(cf_allocator_t alloc, cf_url_t file_url):cf_write_stream_t {
    objc.cached_symbol(&g_CFWriteStreamCreateWithFile, LIBRARY, 'CFWriteStreamCreateWithFile')
    var call = (&g_CFWriteStreamCreateWithFile as anyptr) as fn(cf_allocator_t, cf_url_t):cf_write_stream_t
    return call(alloc, file_url)
}

anyptr g_CFStreamCreateBoundPair = null

pub fn cf_stream_create_bound_pair(cf_allocator_t alloc, ptr<cf_read_stream_t> read_stream, ptr<cf_write_stream_t> write_stream, int transfer_buffer_size) {
    objc.cached_symbol(&g_CFStreamCreateBoundPair, LIBRARY, 'CFStreamCreateBoundPair')
    var call = (&g_CFStreamCreateBoundPair as anyptr) as fn(cf_allocator_t, ptr<cf_read_stream_t>, ptr<cf_write_stream_t>, int):void
    call(alloc, read_stream, write_stream, transfer_buffer_size)
}

anyptr g_kCFStreamPropertyAppendToFile = null

pub fn cf_stream_property_append_to_file():cf_stream_property_key_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertyAppendToFile, LIBRARY, 'kCFStreamPropertyAppendToFile') as ptr<cf_stream_property_key_t>)
}

anyptr g_kCFStreamPropertyFileCurrentOffset = null

pub fn cf_stream_property_file_current_offset():cf_stream_property_key_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertyFileCurrentOffset, LIBRARY, 'kCFStreamPropertyFileCurrentOffset') as ptr<cf_stream_property_key_t>)
}

anyptr g_kCFStreamPropertySocketNativeHandle = null

pub fn cf_stream_property_socket_native_handle():cf_stream_property_key_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySocketNativeHandle, LIBRARY, 'kCFStreamPropertySocketNativeHandle') as ptr<cf_stream_property_key_t>)
}

anyptr g_kCFStreamPropertySocketRemoteHostName = null

pub fn cf_stream_property_socket_remote_host_name():cf_stream_property_key_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySocketRemoteHostName, LIBRARY, 'kCFStreamPropertySocketRemoteHostName') as ptr<cf_stream_property_key_t>)
}

anyptr g_kCFStreamPropertySocketRemotePortNumber = null

pub fn cf_stream_property_socket_remote_port_number():cf_stream_property_key_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySocketRemotePortNumber, LIBRARY, 'kCFStreamPropertySocketRemotePortNumber') as ptr<cf_stream_property_key_t>)
}

anyptr g_kCFStreamErrorDomainSOCKS = null

pub fn cf_stream_error_domain_socks():i32 {
    return *(objc.cached_symbol(&g_kCFStreamErrorDomainSOCKS, LIBRARY, 'kCFStreamErrorDomainSOCKS') as ptr<i32>)
}

anyptr g_kCFStreamPropertySOCKSProxy = null

pub fn cf_stream_property_socks_proxy():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySOCKSProxy, LIBRARY, 'kCFStreamPropertySOCKSProxy') as ptr<cf_string_t>)
}

anyptr g_kCFStreamPropertySOCKSProxyHost = null

pub fn cf_stream_property_socks_proxy_host():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySOCKSProxyHost, LIBRARY, 'kCFStreamPropertySOCKSProxyHost') as ptr<cf_string_t>)
}

anyptr g_kCFStreamPropertySOCKSProxyPort = null

pub fn cf_stream_property_socks_proxy_port():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySOCKSProxyPort, LIBRARY, 'kCFStreamPropertySOCKSProxyPort') as ptr<cf_string_t>)
}

anyptr g_kCFStreamPropertySOCKSVersion = null

pub fn cf_stream_property_socks_version():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySOCKSVersion, LIBRARY, 'kCFStreamPropertySOCKSVersion') as ptr<cf_string_t>)
}

anyptr g_kCFStreamSocketSOCKSVersion4 = null

pub fn cf_stream_socket_socks_version4():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamSocketSOCKSVersion4, LIBRARY, 'kCFStreamSocketSOCKSVersion4') as ptr<cf_string_t>)
}

anyptr g_kCFStreamSocketSOCKSVersion5 = null

pub fn cf_stream_socket_socks_version5():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamSocketSOCKSVersion5, LIBRARY, 'kCFStreamSocketSOCKSVersion5') as ptr<cf_string_t>)
}

anyptr g_kCFStreamPropertySOCKSUser = null

pub fn cf_stream_property_socks_user():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySOCKSUser, LIBRARY, 'kCFStreamPropertySOCKSUser') as ptr<cf_string_t>)
}

anyptr g_kCFStreamPropertySOCKSPassword = null

pub fn cf_stream_property_socks_password():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySOCKSPassword, LIBRARY, 'kCFStreamPropertySOCKSPassword') as ptr<cf_string_t>)
}

anyptr g_kCFStreamErrorDomainSSL = null

pub fn cf_stream_error_domain_ssl():i32 {
    return *(objc.cached_symbol(&g_kCFStreamErrorDomainSSL, LIBRARY, 'kCFStreamErrorDomainSSL') as ptr<i32>)
}

anyptr g_kCFStreamPropertySocketSecurityLevel = null

pub fn cf_stream_property_socket_security_level():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertySocketSecurityLevel, LIBRARY, 'kCFStreamPropertySocketSecurityLevel') as ptr<cf_string_t>)
}

anyptr g_kCFStreamSocketSecurityLevelNone = null

pub fn cf_stream_socket_security_level_none():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamSocketSecurityLevelNone, LIBRARY, 'kCFStreamSocketSecurityLevelNone') as ptr<cf_string_t>)
}

anyptr g_kCFStreamSocketSecurityLevelTLSv1 = null

pub fn cf_stream_socket_security_level_tl_sv1():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamSocketSecurityLevelTLSv1, LIBRARY, 'kCFStreamSocketSecurityLevelTLSv1') as ptr<cf_string_t>)
}

anyptr g_kCFStreamSocketSecurityLevelNegotiatedSSL = null

pub fn cf_stream_socket_security_level_negotiated_ssl():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamSocketSecurityLevelNegotiatedSSL, LIBRARY, 'kCFStreamSocketSecurityLevelNegotiatedSSL') as ptr<cf_string_t>)
}

anyptr g_kCFStreamPropertyShouldCloseNativeSocket = null

pub fn cf_stream_property_should_close_native_socket():cf_string_t {
    return *(objc.cached_symbol(&g_kCFStreamPropertyShouldCloseNativeSocket, LIBRARY, 'kCFStreamPropertyShouldCloseNativeSocket') as ptr<cf_string_t>)
}

anyptr g_CFStreamCreatePairWithSocket = null

pub fn cf_stream_create_pair_with_socket(cf_allocator_t alloc, i32 sock, ptr<cf_read_stream_t> read_stream, ptr<cf_write_stream_t> write_stream) {
    objc.cached_symbol(&g_CFStreamCreatePairWithSocket, LIBRARY, 'CFStreamCreatePairWithSocket')
    var call = (&g_CFStreamCreatePairWithSocket as anyptr) as fn(cf_allocator_t, i32, ptr<cf_read_stream_t>, ptr<cf_write_stream_t>):void
    call(alloc, sock, read_stream, write_stream)
}

anyptr g_CFStreamCreatePairWithSocketToHost = null

pub fn cf_stream_create_pair_with_socket_to_host(cf_allocator_t alloc, cf_string_t host, u32 port, ptr<cf_read_stream_t> read_stream, ptr<cf_write_stream_t> write_stream) {
    objc.cached_symbol(&g_CFStreamCreatePairWithSocketToHost, LIBRARY, 'CFStreamCreatePairWithSocketToHost')
    var call = (&g_CFStreamCreatePairWithSocketToHost as anyptr) as fn(cf_allocator_t, cf_string_t, u32, ptr<cf_read_stream_t>, ptr<cf_write_stream_t>):void
    call(alloc, host, port, read_stream, write_stream)
}

anyptr g_CFStreamCreatePairWithPeerSocketSignature = null

pub fn cf_stream_create_pair_with_peer_socket_signature(cf_allocator_t alloc, ptr<cf_socket_signature_t> signature, ptr<cf_read_stream_t> read_stream, ptr<cf_write_stream_t> write_stream) {
    objc.cached_symbol(&g_CFStreamCreatePairWithPeerSocketSignature, LIBRARY, 'CFStreamCreatePairWithPeerSocketSignature')
    var call = (&g_CFStreamCreatePairWithPeerSocketSignature as anyptr) as fn(cf_allocator_t, ptr<cf_socket_signature_t>, ptr<cf_read_stream_t>, ptr<cf_write_stream_t>):void
    call(alloc, signature, read_stream, write_stream)
}

anyptr g_CFReadStreamGetStatus = null

pub fn cf_read_stream_get_status(cf_read_stream_t stream):cf_stream_status_t {
    objc.cached_symbol(&g_CFReadStreamGetStatus, LIBRARY, 'CFReadStreamGetStatus')
    var call = (&g_CFReadStreamGetStatus as anyptr) as fn(cf_read_stream_t):cf_stream_status_t
    return call(stream)
}

anyptr g_CFWriteStreamGetStatus = null

pub fn cf_write_stream_get_status(cf_write_stream_t stream):cf_stream_status_t {
    objc.cached_symbol(&g_CFWriteStreamGetStatus, LIBRARY, 'CFWriteStreamGetStatus')
    var call = (&g_CFWriteStreamGetStatus as anyptr) as fn(cf_write_stream_t):cf_stream_status_t
    return call(stream)
}

anyptr g_CFReadStreamCopyError = null

pub fn cf_read_stream_copy_error(cf_read_stream_t stream):cf_error_t {
    objc.cached_symbol(&g_CFReadStreamCopyError, LIBRARY, 'CFReadStreamCopyError')
    var call = (&g_CFReadStreamCopyError as anyptr) as fn(cf_read_stream_t):cf_error_t
    return call(stream)
}

anyptr g_CFWriteStreamCopyError = null

pub fn cf_write_stream_copy_error(cf_write_stream_t stream):cf_error_t {
    objc.cached_symbol(&g_CFWriteStreamCopyError, LIBRARY, 'CFWriteStreamCopyError')
    var call = (&g_CFWriteStreamCopyError as anyptr) as fn(cf_write_stream_t):cf_error_t
    return call(stream)
}

anyptr g_CFReadStreamOpen = null

pub fn cf_read_stream_open(cf_read_stream_t stream):bool {
    objc.cached_symbol(&g_CFReadStreamOpen, LIBRARY, 'CFReadStreamOpen')
    var call = (&g_CFReadStreamOpen as anyptr) as fn(cf_read_stream_t):bool
    return call(stream)
}

anyptr g_CFWriteStreamOpen = null

pub fn cf_write_stream_open(cf_write_stream_t stream):bool {
    objc.cached_symbol(&g_CFWriteStreamOpen, LIBRARY, 'CFWriteStreamOpen')
    var call = (&g_CFWriteStreamOpen as anyptr) as fn(cf_write_stream_t):bool
    return call(stream)
}

anyptr g_CFReadStreamClose = null

pub fn cf_read_stream_close(cf_read_stream_t stream) {
    objc.cached_symbol(&g_CFReadStreamClose, LIBRARY, 'CFReadStreamClose')
    var call = (&g_CFReadStreamClose as anyptr) as fn(cf_read_stream_t):void
    call(stream)
}

anyptr g_CFWriteStreamClose = null

pub fn cf_write_stream_close(cf_write_stream_t stream) {
    objc.cached_symbol(&g_CFWriteStreamClose, LIBRARY, 'CFWriteStreamClose')
    var call = (&g_CFWriteStreamClose as anyptr) as fn(cf_write_stream_t):void
    call(stream)
}

anyptr g_CFReadStreamHasBytesAvailable = null

pub fn cf_read_stream_has_bytes_available(cf_read_stream_t stream):bool {
    objc.cached_symbol(&g_CFReadStreamHasBytesAvailable, LIBRARY, 'CFReadStreamHasBytesAvailable')
    var call = (&g_CFReadStreamHasBytesAvailable as anyptr) as fn(cf_read_stream_t):bool
    return call(stream)
}

anyptr g_CFReadStreamRead = null

pub fn cf_read_stream_read(cf_read_stream_t stream, ptr<u8> buffer, int buffer_length):int {
    objc.cached_symbol(&g_CFReadStreamRead, LIBRARY, 'CFReadStreamRead')
    var call = (&g_CFReadStreamRead as anyptr) as fn(cf_read_stream_t, ptr<u8>, int):int
    return call(stream, buffer, buffer_length)
}

anyptr g_CFReadStreamGetBuffer = null

pub fn cf_read_stream_get_buffer(cf_read_stream_t stream, int max_bytes_to_read, ptr<int> num_bytes_read):ptr<u8> {
    objc.cached_symbol(&g_CFReadStreamGetBuffer, LIBRARY, 'CFReadStreamGetBuffer')
    var call = (&g_CFReadStreamGetBuffer as anyptr) as fn(cf_read_stream_t, int, ptr<int>):ptr<u8>
    return call(stream, max_bytes_to_read, num_bytes_read)
}

anyptr g_CFWriteStreamCanAcceptBytes = null

pub fn cf_write_stream_can_accept_bytes(cf_write_stream_t stream):bool {
    objc.cached_symbol(&g_CFWriteStreamCanAcceptBytes, LIBRARY, 'CFWriteStreamCanAcceptBytes')
    var call = (&g_CFWriteStreamCanAcceptBytes as anyptr) as fn(cf_write_stream_t):bool
    return call(stream)
}

anyptr g_CFWriteStreamWrite = null

pub fn cf_write_stream_write(cf_write_stream_t stream, ptr<u8> buffer, int buffer_length):int {
    objc.cached_symbol(&g_CFWriteStreamWrite, LIBRARY, 'CFWriteStreamWrite')
    var call = (&g_CFWriteStreamWrite as anyptr) as fn(cf_write_stream_t, ptr<u8>, int):int
    return call(stream, buffer, buffer_length)
}

anyptr g_CFReadStreamCopyProperty = null

pub fn cf_read_stream_copy_property(cf_read_stream_t stream, cf_stream_property_key_t property_name):anyptr {
    objc.cached_symbol(&g_CFReadStreamCopyProperty, LIBRARY, 'CFReadStreamCopyProperty')
    var call = (&g_CFReadStreamCopyProperty as anyptr) as fn(cf_read_stream_t, cf_stream_property_key_t):anyptr
    return call(stream, property_name)
}

anyptr g_CFWriteStreamCopyProperty = null

pub fn cf_write_stream_copy_property(cf_write_stream_t stream, cf_stream_property_key_t property_name):anyptr {
    objc.cached_symbol(&g_CFWriteStreamCopyProperty, LIBRARY, 'CFWriteStreamCopyProperty')
    var call = (&g_CFWriteStreamCopyProperty as anyptr) as fn(cf_write_stream_t, cf_stream_property_key_t):anyptr
    return call(stream, property_name)
}

anyptr g_CFReadStreamSetProperty = null

pub fn cf_read_stream_set_property(cf_read_stream_t stream, cf_stream_property_key_t property_name, anyptr property_value):bool {
    objc.cached_symbol(&g_CFReadStreamSetProperty, LIBRARY, 'CFReadStreamSetProperty')
    var call = (&g_CFReadStreamSetProperty as anyptr) as fn(cf_read_stream_t, cf_stream_property_key_t, anyptr):bool
    return call(stream, property_name, property_value)
}

anyptr g_CFWriteStreamSetProperty = null

pub fn cf_write_stream_set_property(cf_write_stream_t stream, cf_stream_property_key_t property_name, anyptr property_value):bool {
    objc.cached_symbol(&g_CFWriteStreamSetProperty, LIBRARY, 'CFWriteStreamSetProperty')
    var call = (&g_CFWriteStreamSetProperty as anyptr) as fn(cf_write_stream_t, cf_stream_property_key_t, anyptr):bool
    return call(stream, property_name, property_value)
}

anyptr g_CFReadStreamSetClient = null

pub fn cf_read_stream_set_client(cf_read_stream_t stream, u64 stream_events, anyptr client_cb, ptr<cf_stream_client_context_t> client_context):bool {
    objc.cached_symbol(&g_CFReadStreamSetClient, LIBRARY, 'CFReadStreamSetClient')
    var call = (&g_CFReadStreamSetClient as anyptr) as fn(cf_read_stream_t, u64, anyptr, ptr<cf_stream_client_context_t>):bool
    return call(stream, stream_events, client_cb, client_context)
}

anyptr g_CFWriteStreamSetClient = null

pub fn cf_write_stream_set_client(cf_write_stream_t stream, u64 stream_events, anyptr client_cb, ptr<cf_stream_client_context_t> client_context):bool {
    objc.cached_symbol(&g_CFWriteStreamSetClient, LIBRARY, 'CFWriteStreamSetClient')
    var call = (&g_CFWriteStreamSetClient as anyptr) as fn(cf_write_stream_t, u64, anyptr, ptr<cf_stream_client_context_t>):bool
    return call(stream, stream_events, client_cb, client_context)
}

anyptr g_CFReadStreamScheduleWithRunLoop = null

pub fn cf_read_stream_schedule_with_run_loop(cf_read_stream_t stream, cf_run_loop_t run_loop, cf_run_loop_mode_t run_loop_mode) {
    objc.cached_symbol(&g_CFReadStreamScheduleWithRunLoop, LIBRARY, 'CFReadStreamScheduleWithRunLoop')
    var call = (&g_CFReadStreamScheduleWithRunLoop as anyptr) as fn(cf_read_stream_t, cf_run_loop_t, cf_run_loop_mode_t):void
    call(stream, run_loop, run_loop_mode)
}

anyptr g_CFWriteStreamScheduleWithRunLoop = null

pub fn cf_write_stream_schedule_with_run_loop(cf_write_stream_t stream, cf_run_loop_t run_loop, cf_run_loop_mode_t run_loop_mode) {
    objc.cached_symbol(&g_CFWriteStreamScheduleWithRunLoop, LIBRARY, 'CFWriteStreamScheduleWithRunLoop')
    var call = (&g_CFWriteStreamScheduleWithRunLoop as anyptr) as fn(cf_write_stream_t, cf_run_loop_t, cf_run_loop_mode_t):void
    call(stream, run_loop, run_loop_mode)
}

anyptr g_CFReadStreamUnscheduleFromRunLoop = null

pub fn cf_read_stream_unschedule_from_run_loop(cf_read_stream_t stream, cf_run_loop_t run_loop, cf_run_loop_mode_t run_loop_mode) {
    objc.cached_symbol(&g_CFReadStreamUnscheduleFromRunLoop, LIBRARY, 'CFReadStreamUnscheduleFromRunLoop')
    var call = (&g_CFReadStreamUnscheduleFromRunLoop as anyptr) as fn(cf_read_stream_t, cf_run_loop_t, cf_run_loop_mode_t):void
    call(stream, run_loop, run_loop_mode)
}

anyptr g_CFWriteStreamUnscheduleFromRunLoop = null

pub fn cf_write_stream_unschedule_from_run_loop(cf_write_stream_t stream, cf_run_loop_t run_loop, cf_run_loop_mode_t run_loop_mode) {
    objc.cached_symbol(&g_CFWriteStreamUnscheduleFromRunLoop, LIBRARY, 'CFWriteStreamUnscheduleFromRunLoop')
    var call = (&g_CFWriteStreamUnscheduleFromRunLoop as anyptr) as fn(cf_write_stream_t, cf_run_loop_t, cf_run_loop_mode_t):void
    call(stream, run_loop, run_loop_mode)
}

anyptr g_CFReadStreamSetDispatchQueue = null

pub fn cf_read_stream_set_dispatch_queue(cf_read_stream_t stream, anyptr q) {
    objc.cached_symbol(&g_CFReadStreamSetDispatchQueue, LIBRARY, 'CFReadStreamSetDispatchQueue')
    var call = (&g_CFReadStreamSetDispatchQueue as anyptr) as fn(cf_read_stream_t, anyptr):void
    call(stream, q)
}

anyptr g_CFWriteStreamSetDispatchQueue = null

pub fn cf_write_stream_set_dispatch_queue(cf_write_stream_t stream, anyptr q) {
    objc.cached_symbol(&g_CFWriteStreamSetDispatchQueue, LIBRARY, 'CFWriteStreamSetDispatchQueue')
    var call = (&g_CFWriteStreamSetDispatchQueue as anyptr) as fn(cf_write_stream_t, anyptr):void
    call(stream, q)
}

anyptr g_CFReadStreamCopyDispatchQueue = null

pub fn cf_read_stream_copy_dispatch_queue(cf_read_stream_t stream):anyptr {
    objc.cached_symbol(&g_CFReadStreamCopyDispatchQueue, LIBRARY, 'CFReadStreamCopyDispatchQueue')
    var call = (&g_CFReadStreamCopyDispatchQueue as anyptr) as fn(cf_read_stream_t):anyptr
    return call(stream)
}

anyptr g_CFWriteStreamCopyDispatchQueue = null

pub fn cf_write_stream_copy_dispatch_queue(cf_write_stream_t stream):anyptr {
    objc.cached_symbol(&g_CFWriteStreamCopyDispatchQueue, LIBRARY, 'CFWriteStreamCopyDispatchQueue')
    var call = (&g_CFWriteStreamCopyDispatchQueue as anyptr) as fn(cf_write_stream_t):anyptr
    return call(stream)
}

anyptr g_CFReadStreamGetError = null

pub fn cf_read_stream_get_error(cf_read_stream_t stream):cf_stream_error_t {
    objc.cached_symbol(&g_CFReadStreamGetError, LIBRARY, 'CFReadStreamGetError')
    var call = (&g_CFReadStreamGetError as anyptr) as fn(cf_read_stream_t):cf_stream_error_t
    return call(stream)
}

anyptr g_CFWriteStreamGetError = null

pub fn cf_write_stream_get_error(cf_write_stream_t stream):cf_stream_error_t {
    objc.cached_symbol(&g_CFWriteStreamGetError, LIBRARY, 'CFWriteStreamGetError')
    var call = (&g_CFWriteStreamGetError as anyptr) as fn(cf_write_stream_t):cf_stream_error_t
    return call(stream)
}

anyptr g_CFPropertyListCreateDeepCopy = null

pub fn cf_property_list_create_deep_copy(cf_allocator_t allocator, cf_property_list_t property_list, u64 mutability_option):cf_property_list_t {
    objc.cached_symbol(&g_CFPropertyListCreateDeepCopy, LIBRARY, 'CFPropertyListCreateDeepCopy')
    var call = (&g_CFPropertyListCreateDeepCopy as anyptr) as fn(cf_allocator_t, cf_property_list_t, u64):cf_property_list_t
    return call(allocator, property_list, mutability_option)
}

anyptr g_CFPropertyListIsValid = null

pub fn cf_property_list_is_valid(cf_property_list_t plist, cf_property_list_format_t format):bool {
    objc.cached_symbol(&g_CFPropertyListIsValid, LIBRARY, 'CFPropertyListIsValid')
    var call = (&g_CFPropertyListIsValid as anyptr) as fn(cf_property_list_t, cf_property_list_format_t):bool
    return call(plist, format)
}

anyptr g_CFPropertyListCreateWithData = null

pub fn cf_property_list_create_with_data(cf_allocator_t allocator, cf_data_t data, u64 options, ptr<cf_property_list_format_t> format, ptr<cf_error_t> error):cf_property_list_t {
    objc.cached_symbol(&g_CFPropertyListCreateWithData, LIBRARY, 'CFPropertyListCreateWithData')
    var call = (&g_CFPropertyListCreateWithData as anyptr) as fn(cf_allocator_t, cf_data_t, u64, ptr<cf_property_list_format_t>, ptr<cf_error_t>):cf_property_list_t
    return call(allocator, data, options, format, error)
}

anyptr g_CFPropertyListCreateWithStream = null

pub fn cf_property_list_create_with_stream(cf_allocator_t allocator, cf_read_stream_t stream, int stream_length, u64 options, ptr<cf_property_list_format_t> format, ptr<cf_error_t> error):cf_property_list_t {
    objc.cached_symbol(&g_CFPropertyListCreateWithStream, LIBRARY, 'CFPropertyListCreateWithStream')
    var call = (&g_CFPropertyListCreateWithStream as anyptr) as fn(cf_allocator_t, cf_read_stream_t, int, u64, ptr<cf_property_list_format_t>, ptr<cf_error_t>):cf_property_list_t
    return call(allocator, stream, stream_length, options, format, error)
}

anyptr g_CFPropertyListWrite = null

pub fn cf_property_list_write(cf_property_list_t property_list, cf_write_stream_t stream, cf_property_list_format_t format, u64 options, ptr<cf_error_t> error):int {
    objc.cached_symbol(&g_CFPropertyListWrite, LIBRARY, 'CFPropertyListWrite')
    var call = (&g_CFPropertyListWrite as anyptr) as fn(cf_property_list_t, cf_write_stream_t, cf_property_list_format_t, u64, ptr<cf_error_t>):int
    return call(property_list, stream, format, options, error)
}

anyptr g_CFPropertyListCreateData = null

pub fn cf_property_list_create_data(cf_allocator_t allocator, cf_property_list_t property_list, cf_property_list_format_t format, u64 options, ptr<cf_error_t> error):cf_data_t {
    objc.cached_symbol(&g_CFPropertyListCreateData, LIBRARY, 'CFPropertyListCreateData')
    var call = (&g_CFPropertyListCreateData as anyptr) as fn(cf_allocator_t, cf_property_list_t, cf_property_list_format_t, u64, ptr<cf_error_t>):cf_data_t
    return call(allocator, property_list, format, options, error)
}

anyptr g_kCFTypeSetCallBacks = null

pub fn cf_type_set_call_backs():cf_set_call_backs_t {
    return *(objc.cached_symbol(&g_kCFTypeSetCallBacks, LIBRARY, 'kCFTypeSetCallBacks') as ptr<cf_set_call_backs_t>)
}

anyptr g_kCFCopyStringSetCallBacks = null

pub fn cf_copy_string_set_call_backs():cf_set_call_backs_t {
    return *(objc.cached_symbol(&g_kCFCopyStringSetCallBacks, LIBRARY, 'kCFCopyStringSetCallBacks') as ptr<cf_set_call_backs_t>)
}

anyptr g_CFSetGetTypeID = null

pub fn cf_set_get_type_id():u64 {
    objc.cached_symbol(&g_CFSetGetTypeID, LIBRARY, 'CFSetGetTypeID')
    var call = (&g_CFSetGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFSetCreate = null

pub fn cf_set_create(cf_allocator_t allocator, ptr<anyptr> values, int num_values, ptr<cf_set_call_backs_t> call_backs):cf_set_t {
    objc.cached_symbol(&g_CFSetCreate, LIBRARY, 'CFSetCreate')
    var call = (&g_CFSetCreate as anyptr) as fn(cf_allocator_t, ptr<anyptr>, int, ptr<cf_set_call_backs_t>):cf_set_t
    return call(allocator, values, num_values, call_backs)
}

anyptr g_CFSetCreateCopy = null

pub fn cf_set_create_copy(cf_allocator_t allocator, cf_set_t the_set):cf_set_t {
    objc.cached_symbol(&g_CFSetCreateCopy, LIBRARY, 'CFSetCreateCopy')
    var call = (&g_CFSetCreateCopy as anyptr) as fn(cf_allocator_t, cf_set_t):cf_set_t
    return call(allocator, the_set)
}

anyptr g_CFSetCreateMutable = null

pub fn cf_set_create_mutable(cf_allocator_t allocator, int capacity, ptr<cf_set_call_backs_t> call_backs):cf_mutable_set_t {
    objc.cached_symbol(&g_CFSetCreateMutable, LIBRARY, 'CFSetCreateMutable')
    var call = (&g_CFSetCreateMutable as anyptr) as fn(cf_allocator_t, int, ptr<cf_set_call_backs_t>):cf_mutable_set_t
    return call(allocator, capacity, call_backs)
}

anyptr g_CFSetCreateMutableCopy = null

pub fn cf_set_create_mutable_copy(cf_allocator_t allocator, int capacity, cf_set_t the_set):cf_mutable_set_t {
    objc.cached_symbol(&g_CFSetCreateMutableCopy, LIBRARY, 'CFSetCreateMutableCopy')
    var call = (&g_CFSetCreateMutableCopy as anyptr) as fn(cf_allocator_t, int, cf_set_t):cf_mutable_set_t
    return call(allocator, capacity, the_set)
}

anyptr g_CFSetGetCount = null

pub fn cf_set_get_count(cf_set_t the_set):int {
    objc.cached_symbol(&g_CFSetGetCount, LIBRARY, 'CFSetGetCount')
    var call = (&g_CFSetGetCount as anyptr) as fn(cf_set_t):int
    return call(the_set)
}

anyptr g_CFSetGetCountOfValue = null

pub fn cf_set_get_count_of_value(cf_set_t the_set, anyptr value):int {
    objc.cached_symbol(&g_CFSetGetCountOfValue, LIBRARY, 'CFSetGetCountOfValue')
    var call = (&g_CFSetGetCountOfValue as anyptr) as fn(cf_set_t, anyptr):int
    return call(the_set, value)
}

anyptr g_CFSetContainsValue = null

pub fn cf_set_contains_value(cf_set_t the_set, anyptr value):bool {
    objc.cached_symbol(&g_CFSetContainsValue, LIBRARY, 'CFSetContainsValue')
    var call = (&g_CFSetContainsValue as anyptr) as fn(cf_set_t, anyptr):bool
    return call(the_set, value)
}

anyptr g_CFSetGetValue = null

pub fn cf_set_get_value(cf_set_t the_set, anyptr value):anyptr {
    objc.cached_symbol(&g_CFSetGetValue, LIBRARY, 'CFSetGetValue')
    var call = (&g_CFSetGetValue as anyptr) as fn(cf_set_t, anyptr):anyptr
    return call(the_set, value)
}

anyptr g_CFSetGetValueIfPresent = null

pub fn cf_set_get_value_if_present(cf_set_t the_set, anyptr candidate, ptr<anyptr> value):bool {
    objc.cached_symbol(&g_CFSetGetValueIfPresent, LIBRARY, 'CFSetGetValueIfPresent')
    var call = (&g_CFSetGetValueIfPresent as anyptr) as fn(cf_set_t, anyptr, ptr<anyptr>):bool
    return call(the_set, candidate, value)
}

anyptr g_CFSetGetValues = null

pub fn cf_set_get_values(cf_set_t the_set, ptr<anyptr> values) {
    objc.cached_symbol(&g_CFSetGetValues, LIBRARY, 'CFSetGetValues')
    var call = (&g_CFSetGetValues as anyptr) as fn(cf_set_t, ptr<anyptr>):void
    call(the_set, values)
}

anyptr g_CFSetApplyFunction = null

pub fn cf_set_apply_function(cf_set_t the_set, anyptr applier, anyptr context) {
    objc.cached_symbol(&g_CFSetApplyFunction, LIBRARY, 'CFSetApplyFunction')
    var call = (&g_CFSetApplyFunction as anyptr) as fn(cf_set_t, anyptr, anyptr):void
    call(the_set, applier, context)
}

anyptr g_CFSetAddValue = null

pub fn cf_set_add_value(cf_mutable_set_t the_set, anyptr value) {
    objc.cached_symbol(&g_CFSetAddValue, LIBRARY, 'CFSetAddValue')
    var call = (&g_CFSetAddValue as anyptr) as fn(cf_mutable_set_t, anyptr):void
    call(the_set, value)
}

anyptr g_CFSetReplaceValue = null

pub fn cf_set_replace_value(cf_mutable_set_t the_set, anyptr value) {
    objc.cached_symbol(&g_CFSetReplaceValue, LIBRARY, 'CFSetReplaceValue')
    var call = (&g_CFSetReplaceValue as anyptr) as fn(cf_mutable_set_t, anyptr):void
    call(the_set, value)
}

anyptr g_CFSetSetValue = null

pub fn cf_set_set_value(cf_mutable_set_t the_set, anyptr value) {
    objc.cached_symbol(&g_CFSetSetValue, LIBRARY, 'CFSetSetValue')
    var call = (&g_CFSetSetValue as anyptr) as fn(cf_mutable_set_t, anyptr):void
    call(the_set, value)
}

anyptr g_CFSetRemoveValue = null

pub fn cf_set_remove_value(cf_mutable_set_t the_set, anyptr value) {
    objc.cached_symbol(&g_CFSetRemoveValue, LIBRARY, 'CFSetRemoveValue')
    var call = (&g_CFSetRemoveValue as anyptr) as fn(cf_mutable_set_t, anyptr):void
    call(the_set, value)
}

anyptr g_CFSetRemoveAllValues = null

pub fn cf_set_remove_all_values(cf_mutable_set_t the_set) {
    objc.cached_symbol(&g_CFSetRemoveAllValues, LIBRARY, 'CFSetRemoveAllValues')
    var call = (&g_CFSetRemoveAllValues as anyptr) as fn(cf_mutable_set_t):void
    call(the_set)
}

anyptr g_CFTreeGetTypeID = null

pub fn cf_tree_get_type_id():u64 {
    objc.cached_symbol(&g_CFTreeGetTypeID, LIBRARY, 'CFTreeGetTypeID')
    var call = (&g_CFTreeGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFTreeCreate = null

pub fn cf_tree_create(cf_allocator_t allocator, ptr<cf_tree_context_t> context):cf_tree_t {
    objc.cached_symbol(&g_CFTreeCreate, LIBRARY, 'CFTreeCreate')
    var call = (&g_CFTreeCreate as anyptr) as fn(cf_allocator_t, ptr<cf_tree_context_t>):cf_tree_t
    return call(allocator, context)
}

anyptr g_CFTreeGetParent = null

pub fn cf_tree_get_parent(cf_tree_t tree):cf_tree_t {
    objc.cached_symbol(&g_CFTreeGetParent, LIBRARY, 'CFTreeGetParent')
    var call = (&g_CFTreeGetParent as anyptr) as fn(cf_tree_t):cf_tree_t
    return call(tree)
}

anyptr g_CFTreeGetNextSibling = null

pub fn cf_tree_get_next_sibling(cf_tree_t tree):cf_tree_t {
    objc.cached_symbol(&g_CFTreeGetNextSibling, LIBRARY, 'CFTreeGetNextSibling')
    var call = (&g_CFTreeGetNextSibling as anyptr) as fn(cf_tree_t):cf_tree_t
    return call(tree)
}

anyptr g_CFTreeGetFirstChild = null

pub fn cf_tree_get_first_child(cf_tree_t tree):cf_tree_t {
    objc.cached_symbol(&g_CFTreeGetFirstChild, LIBRARY, 'CFTreeGetFirstChild')
    var call = (&g_CFTreeGetFirstChild as anyptr) as fn(cf_tree_t):cf_tree_t
    return call(tree)
}

anyptr g_CFTreeGetContext = null

pub fn cf_tree_get_context(cf_tree_t tree, ptr<cf_tree_context_t> context) {
    objc.cached_symbol(&g_CFTreeGetContext, LIBRARY, 'CFTreeGetContext')
    var call = (&g_CFTreeGetContext as anyptr) as fn(cf_tree_t, ptr<cf_tree_context_t>):void
    call(tree, context)
}

anyptr g_CFTreeGetChildCount = null

pub fn cf_tree_get_child_count(cf_tree_t tree):int {
    objc.cached_symbol(&g_CFTreeGetChildCount, LIBRARY, 'CFTreeGetChildCount')
    var call = (&g_CFTreeGetChildCount as anyptr) as fn(cf_tree_t):int
    return call(tree)
}

anyptr g_CFTreeGetChildAtIndex = null

pub fn cf_tree_get_child_at_index(cf_tree_t tree, int idx):cf_tree_t {
    objc.cached_symbol(&g_CFTreeGetChildAtIndex, LIBRARY, 'CFTreeGetChildAtIndex')
    var call = (&g_CFTreeGetChildAtIndex as anyptr) as fn(cf_tree_t, int):cf_tree_t
    return call(tree, idx)
}

anyptr g_CFTreeGetChildren = null

pub fn cf_tree_get_children(cf_tree_t tree, ptr<cf_tree_t> children) {
    objc.cached_symbol(&g_CFTreeGetChildren, LIBRARY, 'CFTreeGetChildren')
    var call = (&g_CFTreeGetChildren as anyptr) as fn(cf_tree_t, ptr<cf_tree_t>):void
    call(tree, children)
}

anyptr g_CFTreeApplyFunctionToChildren = null

pub fn cf_tree_apply_function_to_children(cf_tree_t tree, anyptr applier, anyptr context) {
    objc.cached_symbol(&g_CFTreeApplyFunctionToChildren, LIBRARY, 'CFTreeApplyFunctionToChildren')
    var call = (&g_CFTreeApplyFunctionToChildren as anyptr) as fn(cf_tree_t, anyptr, anyptr):void
    call(tree, applier, context)
}

anyptr g_CFTreeFindRoot = null

pub fn cf_tree_find_root(cf_tree_t tree):cf_tree_t {
    objc.cached_symbol(&g_CFTreeFindRoot, LIBRARY, 'CFTreeFindRoot')
    var call = (&g_CFTreeFindRoot as anyptr) as fn(cf_tree_t):cf_tree_t
    return call(tree)
}

anyptr g_CFTreeSetContext = null

pub fn cf_tree_set_context(cf_tree_t tree, ptr<cf_tree_context_t> context) {
    objc.cached_symbol(&g_CFTreeSetContext, LIBRARY, 'CFTreeSetContext')
    var call = (&g_CFTreeSetContext as anyptr) as fn(cf_tree_t, ptr<cf_tree_context_t>):void
    call(tree, context)
}

anyptr g_CFTreePrependChild = null

pub fn cf_tree_prepend_child(cf_tree_t tree, cf_tree_t new_child) {
    objc.cached_symbol(&g_CFTreePrependChild, LIBRARY, 'CFTreePrependChild')
    var call = (&g_CFTreePrependChild as anyptr) as fn(cf_tree_t, cf_tree_t):void
    call(tree, new_child)
}

anyptr g_CFTreeAppendChild = null

pub fn cf_tree_append_child(cf_tree_t tree, cf_tree_t new_child) {
    objc.cached_symbol(&g_CFTreeAppendChild, LIBRARY, 'CFTreeAppendChild')
    var call = (&g_CFTreeAppendChild as anyptr) as fn(cf_tree_t, cf_tree_t):void
    call(tree, new_child)
}

anyptr g_CFTreeInsertSibling = null

pub fn cf_tree_insert_sibling(cf_tree_t tree, cf_tree_t new_sibling) {
    objc.cached_symbol(&g_CFTreeInsertSibling, LIBRARY, 'CFTreeInsertSibling')
    var call = (&g_CFTreeInsertSibling as anyptr) as fn(cf_tree_t, cf_tree_t):void
    call(tree, new_sibling)
}

anyptr g_CFTreeRemove = null

pub fn cf_tree_remove(cf_tree_t tree) {
    objc.cached_symbol(&g_CFTreeRemove, LIBRARY, 'CFTreeRemove')
    var call = (&g_CFTreeRemove as anyptr) as fn(cf_tree_t):void
    call(tree)
}

anyptr g_CFTreeRemoveAllChildren = null

pub fn cf_tree_remove_all_children(cf_tree_t tree) {
    objc.cached_symbol(&g_CFTreeRemoveAllChildren, LIBRARY, 'CFTreeRemoveAllChildren')
    var call = (&g_CFTreeRemoveAllChildren as anyptr) as fn(cf_tree_t):void
    call(tree)
}

anyptr g_CFTreeSortChildren = null

pub fn cf_tree_sort_children(cf_tree_t tree, anyptr comparator, anyptr context) {
    objc.cached_symbol(&g_CFTreeSortChildren, LIBRARY, 'CFTreeSortChildren')
    var call = (&g_CFTreeSortChildren as anyptr) as fn(cf_tree_t, anyptr, anyptr):void
    call(tree, comparator, context)
}

anyptr g_CFUUIDGetTypeID = null

pub fn cf_uuid_get_type_id():u64 {
    objc.cached_symbol(&g_CFUUIDGetTypeID, LIBRARY, 'CFUUIDGetTypeID')
    var call = (&g_CFUUIDGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFUUIDCreate = null

pub fn cf_uuid_create(cf_allocator_t alloc):cf_uuid_t {
    objc.cached_symbol(&g_CFUUIDCreate, LIBRARY, 'CFUUIDCreate')
    var call = (&g_CFUUIDCreate as anyptr) as fn(cf_allocator_t):cf_uuid_t
    return call(alloc)
}

anyptr g_CFUUIDCreateWithBytes = null

pub fn cf_uuid_create_with_bytes(cf_allocator_t alloc, u8 byte0, u8 byte1, u8 byte2, u8 byte3, u8 byte4, u8 byte5, u8 byte6, u8 byte7, u8 byte8, u8 byte9, u8 byte10, u8 byte11, u8 byte12, u8 byte13, u8 byte14, u8 byte15):cf_uuid_t {
    objc.cached_symbol(&g_CFUUIDCreateWithBytes, LIBRARY, 'CFUUIDCreateWithBytes')
    var call = (&g_CFUUIDCreateWithBytes as anyptr) as fn(cf_allocator_t, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8):cf_uuid_t
    return call(alloc, byte0, byte1, byte2, byte3, byte4, byte5, byte6, byte7, byte8, byte9, byte10, byte11, byte12, byte13, byte14, byte15)
}

anyptr g_CFUUIDCreateFromString = null

pub fn cf_uuid_create_from_string(cf_allocator_t alloc, cf_string_t uuid_str):cf_uuid_t {
    objc.cached_symbol(&g_CFUUIDCreateFromString, LIBRARY, 'CFUUIDCreateFromString')
    var call = (&g_CFUUIDCreateFromString as anyptr) as fn(cf_allocator_t, cf_string_t):cf_uuid_t
    return call(alloc, uuid_str)
}

anyptr g_CFUUIDCreateString = null

pub fn cf_uuid_create_string(cf_allocator_t alloc, cf_uuid_t uuid):cf_string_t {
    objc.cached_symbol(&g_CFUUIDCreateString, LIBRARY, 'CFUUIDCreateString')
    var call = (&g_CFUUIDCreateString as anyptr) as fn(cf_allocator_t, cf_uuid_t):cf_string_t
    return call(alloc, uuid)
}

anyptr g_CFUUIDGetConstantUUIDWithBytes = null

pub fn cf_uuid_get_constant_uuid_with_bytes(cf_allocator_t alloc, u8 byte0, u8 byte1, u8 byte2, u8 byte3, u8 byte4, u8 byte5, u8 byte6, u8 byte7, u8 byte8, u8 byte9, u8 byte10, u8 byte11, u8 byte12, u8 byte13, u8 byte14, u8 byte15):cf_uuid_t {
    objc.cached_symbol(&g_CFUUIDGetConstantUUIDWithBytes, LIBRARY, 'CFUUIDGetConstantUUIDWithBytes')
    var call = (&g_CFUUIDGetConstantUUIDWithBytes as anyptr) as fn(cf_allocator_t, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8, u8):cf_uuid_t
    return call(alloc, byte0, byte1, byte2, byte3, byte4, byte5, byte6, byte7, byte8, byte9, byte10, byte11, byte12, byte13, byte14, byte15)
}

anyptr g_CFUUIDGetUUIDBytes = null

pub fn cf_uuid_get_uuid_bytes(cf_uuid_t uuid):cf_uuid_bytes_t {
    objc.cached_symbol(&g_CFUUIDGetUUIDBytes, LIBRARY, 'CFUUIDGetUUIDBytes')
    var call = (&g_CFUUIDGetUUIDBytes as anyptr) as fn(cf_uuid_t):cf_uuid_bytes_t
    return call(uuid)
}

anyptr g_CFUUIDCreateFromUUIDBytes = null

pub fn cf_uuid_create_from_uuid_bytes(cf_allocator_t alloc, cf_uuid_bytes_t bytes):cf_uuid_t {
    objc.cached_symbol(&g_CFUUIDCreateFromUUIDBytes, LIBRARY, 'CFUUIDCreateFromUUIDBytes')
    var call = (&g_CFUUIDCreateFromUUIDBytes as anyptr) as fn(cf_allocator_t, cf_uuid_bytes_t):cf_uuid_t
    return call(alloc, bytes)
}

anyptr g_kCFBundleInfoDictionaryVersionKey = null

pub fn cf_bundle_info_dictionary_version_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFBundleInfoDictionaryVersionKey, LIBRARY, 'kCFBundleInfoDictionaryVersionKey') as ptr<cf_string_t>)
}

anyptr g_kCFBundleExecutableKey = null

pub fn cf_bundle_executable_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFBundleExecutableKey, LIBRARY, 'kCFBundleExecutableKey') as ptr<cf_string_t>)
}

anyptr g_kCFBundleIdentifierKey = null

pub fn cf_bundle_identifier_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFBundleIdentifierKey, LIBRARY, 'kCFBundleIdentifierKey') as ptr<cf_string_t>)
}

anyptr g_kCFBundleVersionKey = null

pub fn cf_bundle_version_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFBundleVersionKey, LIBRARY, 'kCFBundleVersionKey') as ptr<cf_string_t>)
}

anyptr g_kCFBundleDevelopmentRegionKey = null

pub fn cf_bundle_development_region_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFBundleDevelopmentRegionKey, LIBRARY, 'kCFBundleDevelopmentRegionKey') as ptr<cf_string_t>)
}

anyptr g_kCFBundleNameKey = null

pub fn cf_bundle_name_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFBundleNameKey, LIBRARY, 'kCFBundleNameKey') as ptr<cf_string_t>)
}

anyptr g_kCFBundleLocalizationsKey = null

pub fn cf_bundle_localizations_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFBundleLocalizationsKey, LIBRARY, 'kCFBundleLocalizationsKey') as ptr<cf_string_t>)
}

anyptr g_CFBundleGetMainBundle = null

pub fn cf_bundle_get_main_bundle():cf_bundle_t {
    objc.cached_symbol(&g_CFBundleGetMainBundle, LIBRARY, 'CFBundleGetMainBundle')
    var call = (&g_CFBundleGetMainBundle as anyptr) as fn():cf_bundle_t
    return call()
}

anyptr g_CFBundleGetBundleWithIdentifier = null

pub fn cf_bundle_get_bundle_with_identifier(cf_string_t bundle_id):cf_bundle_t {
    objc.cached_symbol(&g_CFBundleGetBundleWithIdentifier, LIBRARY, 'CFBundleGetBundleWithIdentifier')
    var call = (&g_CFBundleGetBundleWithIdentifier as anyptr) as fn(cf_string_t):cf_bundle_t
    return call(bundle_id)
}

anyptr g_CFBundleGetAllBundles = null

pub fn cf_bundle_get_all_bundles():cf_array_t {
    objc.cached_symbol(&g_CFBundleGetAllBundles, LIBRARY, 'CFBundleGetAllBundles')
    var call = (&g_CFBundleGetAllBundles as anyptr) as fn():cf_array_t
    return call()
}

anyptr g_CFBundleGetTypeID = null

pub fn cf_bundle_get_type_id():u64 {
    objc.cached_symbol(&g_CFBundleGetTypeID, LIBRARY, 'CFBundleGetTypeID')
    var call = (&g_CFBundleGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFBundleCreate = null

pub fn cf_bundle_create(cf_allocator_t allocator, cf_url_t bundle_url):cf_bundle_t {
    objc.cached_symbol(&g_CFBundleCreate, LIBRARY, 'CFBundleCreate')
    var call = (&g_CFBundleCreate as anyptr) as fn(cf_allocator_t, cf_url_t):cf_bundle_t
    return call(allocator, bundle_url)
}

anyptr g_CFBundleCreateBundlesFromDirectory = null

pub fn cf_bundle_create_bundles_from_directory(cf_allocator_t allocator, cf_url_t directory_url, cf_string_t bundle_type):cf_array_t {
    objc.cached_symbol(&g_CFBundleCreateBundlesFromDirectory, LIBRARY, 'CFBundleCreateBundlesFromDirectory')
    var call = (&g_CFBundleCreateBundlesFromDirectory as anyptr) as fn(cf_allocator_t, cf_url_t, cf_string_t):cf_array_t
    return call(allocator, directory_url, bundle_type)
}

anyptr g_CFBundleCopyBundleURL = null

pub fn cf_bundle_copy_bundle_url(cf_bundle_t bundle):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyBundleURL, LIBRARY, 'CFBundleCopyBundleURL')
    var call = (&g_CFBundleCopyBundleURL as anyptr) as fn(cf_bundle_t):cf_url_t
    return call(bundle)
}

anyptr g_CFBundleGetValueForInfoDictionaryKey = null

pub fn cf_bundle_get_value_for_info_dictionary_key(cf_bundle_t bundle, cf_string_t key):anyptr {
    objc.cached_symbol(&g_CFBundleGetValueForInfoDictionaryKey, LIBRARY, 'CFBundleGetValueForInfoDictionaryKey')
    var call = (&g_CFBundleGetValueForInfoDictionaryKey as anyptr) as fn(cf_bundle_t, cf_string_t):anyptr
    return call(bundle, key)
}

anyptr g_CFBundleGetInfoDictionary = null

pub fn cf_bundle_get_info_dictionary(cf_bundle_t bundle):cf_dictionary_t {
    objc.cached_symbol(&g_CFBundleGetInfoDictionary, LIBRARY, 'CFBundleGetInfoDictionary')
    var call = (&g_CFBundleGetInfoDictionary as anyptr) as fn(cf_bundle_t):cf_dictionary_t
    return call(bundle)
}

anyptr g_CFBundleGetLocalInfoDictionary = null

pub fn cf_bundle_get_local_info_dictionary(cf_bundle_t bundle):cf_dictionary_t {
    objc.cached_symbol(&g_CFBundleGetLocalInfoDictionary, LIBRARY, 'CFBundleGetLocalInfoDictionary')
    var call = (&g_CFBundleGetLocalInfoDictionary as anyptr) as fn(cf_bundle_t):cf_dictionary_t
    return call(bundle)
}

anyptr g_CFBundleGetPackageInfo = null

pub fn cf_bundle_get_package_info(cf_bundle_t bundle, ptr<u32> package_type, ptr<u32> package_creator) {
    objc.cached_symbol(&g_CFBundleGetPackageInfo, LIBRARY, 'CFBundleGetPackageInfo')
    var call = (&g_CFBundleGetPackageInfo as anyptr) as fn(cf_bundle_t, ptr<u32>, ptr<u32>):void
    call(bundle, package_type, package_creator)
}

anyptr g_CFBundleGetIdentifier = null

pub fn cf_bundle_get_identifier(cf_bundle_t bundle):cf_string_t {
    objc.cached_symbol(&g_CFBundleGetIdentifier, LIBRARY, 'CFBundleGetIdentifier')
    var call = (&g_CFBundleGetIdentifier as anyptr) as fn(cf_bundle_t):cf_string_t
    return call(bundle)
}

anyptr g_CFBundleGetVersionNumber = null

pub fn cf_bundle_get_version_number(cf_bundle_t bundle):u32 {
    objc.cached_symbol(&g_CFBundleGetVersionNumber, LIBRARY, 'CFBundleGetVersionNumber')
    var call = (&g_CFBundleGetVersionNumber as anyptr) as fn(cf_bundle_t):u32
    return call(bundle)
}

anyptr g_CFBundleGetDevelopmentRegion = null

pub fn cf_bundle_get_development_region(cf_bundle_t bundle):cf_string_t {
    objc.cached_symbol(&g_CFBundleGetDevelopmentRegion, LIBRARY, 'CFBundleGetDevelopmentRegion')
    var call = (&g_CFBundleGetDevelopmentRegion as anyptr) as fn(cf_bundle_t):cf_string_t
    return call(bundle)
}

anyptr g_CFBundleCopySupportFilesDirectoryURL = null

pub fn cf_bundle_copy_support_files_directory_url(cf_bundle_t bundle):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopySupportFilesDirectoryURL, LIBRARY, 'CFBundleCopySupportFilesDirectoryURL')
    var call = (&g_CFBundleCopySupportFilesDirectoryURL as anyptr) as fn(cf_bundle_t):cf_url_t
    return call(bundle)
}

anyptr g_CFBundleCopyResourcesDirectoryURL = null

pub fn cf_bundle_copy_resources_directory_url(cf_bundle_t bundle):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyResourcesDirectoryURL, LIBRARY, 'CFBundleCopyResourcesDirectoryURL')
    var call = (&g_CFBundleCopyResourcesDirectoryURL as anyptr) as fn(cf_bundle_t):cf_url_t
    return call(bundle)
}

anyptr g_CFBundleCopyPrivateFrameworksURL = null

pub fn cf_bundle_copy_private_frameworks_url(cf_bundle_t bundle):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyPrivateFrameworksURL, LIBRARY, 'CFBundleCopyPrivateFrameworksURL')
    var call = (&g_CFBundleCopyPrivateFrameworksURL as anyptr) as fn(cf_bundle_t):cf_url_t
    return call(bundle)
}

anyptr g_CFBundleCopySharedFrameworksURL = null

pub fn cf_bundle_copy_shared_frameworks_url(cf_bundle_t bundle):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopySharedFrameworksURL, LIBRARY, 'CFBundleCopySharedFrameworksURL')
    var call = (&g_CFBundleCopySharedFrameworksURL as anyptr) as fn(cf_bundle_t):cf_url_t
    return call(bundle)
}

anyptr g_CFBundleCopySharedSupportURL = null

pub fn cf_bundle_copy_shared_support_url(cf_bundle_t bundle):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopySharedSupportURL, LIBRARY, 'CFBundleCopySharedSupportURL')
    var call = (&g_CFBundleCopySharedSupportURL as anyptr) as fn(cf_bundle_t):cf_url_t
    return call(bundle)
}

anyptr g_CFBundleCopyBuiltInPlugInsURL = null

pub fn cf_bundle_copy_built_in_plug_ins_url(cf_bundle_t bundle):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyBuiltInPlugInsURL, LIBRARY, 'CFBundleCopyBuiltInPlugInsURL')
    var call = (&g_CFBundleCopyBuiltInPlugInsURL as anyptr) as fn(cf_bundle_t):cf_url_t
    return call(bundle)
}

anyptr g_CFBundleCopyInfoDictionaryInDirectory = null

pub fn cf_bundle_copy_info_dictionary_in_directory(cf_url_t bundle_url):cf_dictionary_t {
    objc.cached_symbol(&g_CFBundleCopyInfoDictionaryInDirectory, LIBRARY, 'CFBundleCopyInfoDictionaryInDirectory')
    var call = (&g_CFBundleCopyInfoDictionaryInDirectory as anyptr) as fn(cf_url_t):cf_dictionary_t
    return call(bundle_url)
}

anyptr g_CFBundleGetPackageInfoInDirectory = null

pub fn cf_bundle_get_package_info_in_directory(cf_url_t url, ptr<u32> package_type, ptr<u32> package_creator):bool {
    objc.cached_symbol(&g_CFBundleGetPackageInfoInDirectory, LIBRARY, 'CFBundleGetPackageInfoInDirectory')
    var call = (&g_CFBundleGetPackageInfoInDirectory as anyptr) as fn(cf_url_t, ptr<u32>, ptr<u32>):bool
    return call(url, package_type, package_creator)
}

anyptr g_CFBundleCopyResourceURL = null

pub fn cf_bundle_copy_resource_url(cf_bundle_t bundle, cf_string_t resource_name, cf_string_t resource_type, cf_string_t sub_dir_name):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyResourceURL, LIBRARY, 'CFBundleCopyResourceURL')
    var call = (&g_CFBundleCopyResourceURL as anyptr) as fn(cf_bundle_t, cf_string_t, cf_string_t, cf_string_t):cf_url_t
    return call(bundle, resource_name, resource_type, sub_dir_name)
}

anyptr g_CFBundleCopyResourceURLsOfType = null

pub fn cf_bundle_copy_resource_urls_of_type(cf_bundle_t bundle, cf_string_t resource_type, cf_string_t sub_dir_name):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyResourceURLsOfType, LIBRARY, 'CFBundleCopyResourceURLsOfType')
    var call = (&g_CFBundleCopyResourceURLsOfType as anyptr) as fn(cf_bundle_t, cf_string_t, cf_string_t):cf_array_t
    return call(bundle, resource_type, sub_dir_name)
}

anyptr g_CFBundleCopyLocalizedString = null

pub fn cf_bundle_copy_localized_string(cf_bundle_t bundle, cf_string_t key, cf_string_t value, cf_string_t table_name):cf_string_t {
    objc.cached_symbol(&g_CFBundleCopyLocalizedString, LIBRARY, 'CFBundleCopyLocalizedString')
    var call = (&g_CFBundleCopyLocalizedString as anyptr) as fn(cf_bundle_t, cf_string_t, cf_string_t, cf_string_t):cf_string_t
    return call(bundle, key, value, table_name)
}

anyptr g_CFBundleCopyLocalizedStringForLocalizations = null

pub fn cf_bundle_copy_localized_string_for_localizations(cf_bundle_t bundle, cf_string_t key, cf_string_t value, cf_string_t table_name, cf_array_t localizations):cf_string_t { // macOS 15.4
    objc.cached_symbol(&g_CFBundleCopyLocalizedStringForLocalizations, LIBRARY, 'CFBundleCopyLocalizedStringForLocalizations')
    var call = (&g_CFBundleCopyLocalizedStringForLocalizations as anyptr) as fn(cf_bundle_t, cf_string_t, cf_string_t, cf_string_t, cf_array_t):cf_string_t
    return call(bundle, key, value, table_name, localizations)
}

anyptr g_CFBundleCopyResourceURLInDirectory = null

pub fn cf_bundle_copy_resource_url_in_directory(cf_url_t bundle_url, cf_string_t resource_name, cf_string_t resource_type, cf_string_t sub_dir_name):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyResourceURLInDirectory, LIBRARY, 'CFBundleCopyResourceURLInDirectory')
    var call = (&g_CFBundleCopyResourceURLInDirectory as anyptr) as fn(cf_url_t, cf_string_t, cf_string_t, cf_string_t):cf_url_t
    return call(bundle_url, resource_name, resource_type, sub_dir_name)
}

anyptr g_CFBundleCopyResourceURLsOfTypeInDirectory = null

pub fn cf_bundle_copy_resource_urls_of_type_in_directory(cf_url_t bundle_url, cf_string_t resource_type, cf_string_t sub_dir_name):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyResourceURLsOfTypeInDirectory, LIBRARY, 'CFBundleCopyResourceURLsOfTypeInDirectory')
    var call = (&g_CFBundleCopyResourceURLsOfTypeInDirectory as anyptr) as fn(cf_url_t, cf_string_t, cf_string_t):cf_array_t
    return call(bundle_url, resource_type, sub_dir_name)
}

anyptr g_CFBundleCopyBundleLocalizations = null

pub fn cf_bundle_copy_bundle_localizations(cf_bundle_t bundle):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyBundleLocalizations, LIBRARY, 'CFBundleCopyBundleLocalizations')
    var call = (&g_CFBundleCopyBundleLocalizations as anyptr) as fn(cf_bundle_t):cf_array_t
    return call(bundle)
}

anyptr g_CFBundleCopyPreferredLocalizationsFromArray = null

pub fn cf_bundle_copy_preferred_localizations_from_array(cf_array_t loc_array):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyPreferredLocalizationsFromArray, LIBRARY, 'CFBundleCopyPreferredLocalizationsFromArray')
    var call = (&g_CFBundleCopyPreferredLocalizationsFromArray as anyptr) as fn(cf_array_t):cf_array_t
    return call(loc_array)
}

anyptr g_CFBundleCopyLocalizationsForPreferences = null

pub fn cf_bundle_copy_localizations_for_preferences(cf_array_t loc_array, cf_array_t pref_array):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyLocalizationsForPreferences, LIBRARY, 'CFBundleCopyLocalizationsForPreferences')
    var call = (&g_CFBundleCopyLocalizationsForPreferences as anyptr) as fn(cf_array_t, cf_array_t):cf_array_t
    return call(loc_array, pref_array)
}

anyptr g_CFBundleCopyResourceURLForLocalization = null

pub fn cf_bundle_copy_resource_url_for_localization(cf_bundle_t bundle, cf_string_t resource_name, cf_string_t resource_type, cf_string_t sub_dir_name, cf_string_t localization_name):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyResourceURLForLocalization, LIBRARY, 'CFBundleCopyResourceURLForLocalization')
    var call = (&g_CFBundleCopyResourceURLForLocalization as anyptr) as fn(cf_bundle_t, cf_string_t, cf_string_t, cf_string_t, cf_string_t):cf_url_t
    return call(bundle, resource_name, resource_type, sub_dir_name, localization_name)
}

anyptr g_CFBundleCopyResourceURLsOfTypeForLocalization = null

pub fn cf_bundle_copy_resource_urls_of_type_for_localization(cf_bundle_t bundle, cf_string_t resource_type, cf_string_t sub_dir_name, cf_string_t localization_name):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyResourceURLsOfTypeForLocalization, LIBRARY, 'CFBundleCopyResourceURLsOfTypeForLocalization')
    var call = (&g_CFBundleCopyResourceURLsOfTypeForLocalization as anyptr) as fn(cf_bundle_t, cf_string_t, cf_string_t, cf_string_t):cf_array_t
    return call(bundle, resource_type, sub_dir_name, localization_name)
}

anyptr g_CFBundleCopyInfoDictionaryForURL = null

pub fn cf_bundle_copy_info_dictionary_for_url(cf_url_t url):cf_dictionary_t {
    objc.cached_symbol(&g_CFBundleCopyInfoDictionaryForURL, LIBRARY, 'CFBundleCopyInfoDictionaryForURL')
    var call = (&g_CFBundleCopyInfoDictionaryForURL as anyptr) as fn(cf_url_t):cf_dictionary_t
    return call(url)
}

anyptr g_CFBundleCopyLocalizationsForURL = null

pub fn cf_bundle_copy_localizations_for_url(cf_url_t url):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyLocalizationsForURL, LIBRARY, 'CFBundleCopyLocalizationsForURL')
    var call = (&g_CFBundleCopyLocalizationsForURL as anyptr) as fn(cf_url_t):cf_array_t
    return call(url)
}

anyptr g_CFBundleCopyExecutableArchitecturesForURL = null

pub fn cf_bundle_copy_executable_architectures_for_url(cf_url_t url):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyExecutableArchitecturesForURL, LIBRARY, 'CFBundleCopyExecutableArchitecturesForURL')
    var call = (&g_CFBundleCopyExecutableArchitecturesForURL as anyptr) as fn(cf_url_t):cf_array_t
    return call(url)
}

anyptr g_CFBundleCopyExecutableURL = null

pub fn cf_bundle_copy_executable_url(cf_bundle_t bundle):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyExecutableURL, LIBRARY, 'CFBundleCopyExecutableURL')
    var call = (&g_CFBundleCopyExecutableURL as anyptr) as fn(cf_bundle_t):cf_url_t
    return call(bundle)
}

anyptr g_CFBundleCopyExecutableArchitectures = null

pub fn cf_bundle_copy_executable_architectures(cf_bundle_t bundle):cf_array_t {
    objc.cached_symbol(&g_CFBundleCopyExecutableArchitectures, LIBRARY, 'CFBundleCopyExecutableArchitectures')
    var call = (&g_CFBundleCopyExecutableArchitectures as anyptr) as fn(cf_bundle_t):cf_array_t
    return call(bundle)
}

anyptr g_CFBundlePreflightExecutable = null

pub fn cf_bundle_preflight_executable(cf_bundle_t bundle, ptr<cf_error_t> error):bool {
    objc.cached_symbol(&g_CFBundlePreflightExecutable, LIBRARY, 'CFBundlePreflightExecutable')
    var call = (&g_CFBundlePreflightExecutable as anyptr) as fn(cf_bundle_t, ptr<cf_error_t>):bool
    return call(bundle, error)
}

anyptr g_CFBundleLoadExecutableAndReturnError = null

pub fn cf_bundle_load_executable_and_return_error(cf_bundle_t bundle, ptr<cf_error_t> error):bool {
    objc.cached_symbol(&g_CFBundleLoadExecutableAndReturnError, LIBRARY, 'CFBundleLoadExecutableAndReturnError')
    var call = (&g_CFBundleLoadExecutableAndReturnError as anyptr) as fn(cf_bundle_t, ptr<cf_error_t>):bool
    return call(bundle, error)
}

anyptr g_CFBundleLoadExecutable = null

pub fn cf_bundle_load_executable(cf_bundle_t bundle):bool {
    objc.cached_symbol(&g_CFBundleLoadExecutable, LIBRARY, 'CFBundleLoadExecutable')
    var call = (&g_CFBundleLoadExecutable as anyptr) as fn(cf_bundle_t):bool
    return call(bundle)
}

anyptr g_CFBundleIsExecutableLoaded = null

pub fn cf_bundle_is_executable_loaded(cf_bundle_t bundle):bool {
    objc.cached_symbol(&g_CFBundleIsExecutableLoaded, LIBRARY, 'CFBundleIsExecutableLoaded')
    var call = (&g_CFBundleIsExecutableLoaded as anyptr) as fn(cf_bundle_t):bool
    return call(bundle)
}

anyptr g_CFBundleUnloadExecutable = null

pub fn cf_bundle_unload_executable(cf_bundle_t bundle) {
    objc.cached_symbol(&g_CFBundleUnloadExecutable, LIBRARY, 'CFBundleUnloadExecutable')
    var call = (&g_CFBundleUnloadExecutable as anyptr) as fn(cf_bundle_t):void
    call(bundle)
}

anyptr g_CFBundleGetFunctionPointerForName = null

pub fn cf_bundle_get_function_pointer_for_name(cf_bundle_t bundle, cf_string_t function_name):anyptr {
    objc.cached_symbol(&g_CFBundleGetFunctionPointerForName, LIBRARY, 'CFBundleGetFunctionPointerForName')
    var call = (&g_CFBundleGetFunctionPointerForName as anyptr) as fn(cf_bundle_t, cf_string_t):anyptr
    return call(bundle, function_name)
}

anyptr g_CFBundleGetFunctionPointersForNames = null

pub fn cf_bundle_get_function_pointers_for_names(cf_bundle_t bundle, cf_array_t function_names, ptr<anyptr> ftbl) {
    objc.cached_symbol(&g_CFBundleGetFunctionPointersForNames, LIBRARY, 'CFBundleGetFunctionPointersForNames')
    var call = (&g_CFBundleGetFunctionPointersForNames as anyptr) as fn(cf_bundle_t, cf_array_t, ptr<anyptr>):void
    call(bundle, function_names, ftbl)
}

anyptr g_CFBundleGetDataPointerForName = null

pub fn cf_bundle_get_data_pointer_for_name(cf_bundle_t bundle, cf_string_t symbol_name):anyptr {
    objc.cached_symbol(&g_CFBundleGetDataPointerForName, LIBRARY, 'CFBundleGetDataPointerForName')
    var call = (&g_CFBundleGetDataPointerForName as anyptr) as fn(cf_bundle_t, cf_string_t):anyptr
    return call(bundle, symbol_name)
}

anyptr g_CFBundleGetDataPointersForNames = null

pub fn cf_bundle_get_data_pointers_for_names(cf_bundle_t bundle, cf_array_t symbol_names, ptr<anyptr> stbl) {
    objc.cached_symbol(&g_CFBundleGetDataPointersForNames, LIBRARY, 'CFBundleGetDataPointersForNames')
    var call = (&g_CFBundleGetDataPointersForNames as anyptr) as fn(cf_bundle_t, cf_array_t, ptr<anyptr>):void
    call(bundle, symbol_names, stbl)
}

anyptr g_CFBundleCopyAuxiliaryExecutableURL = null

pub fn cf_bundle_copy_auxiliary_executable_url(cf_bundle_t bundle, cf_string_t executable_name):cf_url_t {
    objc.cached_symbol(&g_CFBundleCopyAuxiliaryExecutableURL, LIBRARY, 'CFBundleCopyAuxiliaryExecutableURL')
    var call = (&g_CFBundleCopyAuxiliaryExecutableURL as anyptr) as fn(cf_bundle_t, cf_string_t):cf_url_t
    return call(bundle, executable_name)
}

anyptr g_CFBundleIsExecutableLoadable = null

pub fn cf_bundle_is_executable_loadable(cf_bundle_t bundle):bool {
    objc.cached_symbol(&g_CFBundleIsExecutableLoadable, LIBRARY, 'CFBundleIsExecutableLoadable')
    var call = (&g_CFBundleIsExecutableLoadable as anyptr) as fn(cf_bundle_t):bool
    return call(bundle)
}

anyptr g_CFBundleIsExecutableLoadableForURL = null

pub fn cf_bundle_is_executable_loadable_for_url(cf_url_t url):bool {
    objc.cached_symbol(&g_CFBundleIsExecutableLoadableForURL, LIBRARY, 'CFBundleIsExecutableLoadableForURL')
    var call = (&g_CFBundleIsExecutableLoadableForURL as anyptr) as fn(cf_url_t):bool
    return call(url)
}

anyptr g_CFBundleIsArchitectureLoadable = null

pub fn cf_bundle_is_architecture_loadable(i32 arch):bool {
    objc.cached_symbol(&g_CFBundleIsArchitectureLoadable, LIBRARY, 'CFBundleIsArchitectureLoadable')
    var call = (&g_CFBundleIsArchitectureLoadable as anyptr) as fn(i32):bool
    return call(arch)
}

anyptr g_CFBundleGetPlugIn = null

pub fn cf_bundle_get_plug_in(cf_bundle_t bundle):cf_plug_in_t {
    objc.cached_symbol(&g_CFBundleGetPlugIn, LIBRARY, 'CFBundleGetPlugIn')
    var call = (&g_CFBundleGetPlugIn as anyptr) as fn(cf_bundle_t):cf_plug_in_t
    return call(bundle)
}

anyptr g_CFMessagePortGetTypeID = null

pub fn cf_message_port_get_type_id():u64 {
    objc.cached_symbol(&g_CFMessagePortGetTypeID, LIBRARY, 'CFMessagePortGetTypeID')
    var call = (&g_CFMessagePortGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFMessagePortCreateLocal = null

pub fn cf_message_port_create_local(cf_allocator_t allocator, cf_string_t name, anyptr callout, ptr<cf_message_port_context_t> context, ptr<bool> should_free_info):cf_message_port_t {
    objc.cached_symbol(&g_CFMessagePortCreateLocal, LIBRARY, 'CFMessagePortCreateLocal')
    var call = (&g_CFMessagePortCreateLocal as anyptr) as fn(cf_allocator_t, cf_string_t, anyptr, ptr<cf_message_port_context_t>, ptr<bool>):cf_message_port_t
    return call(allocator, name, callout, context, should_free_info)
}

anyptr g_CFMessagePortCreateRemote = null

pub fn cf_message_port_create_remote(cf_allocator_t allocator, cf_string_t name):cf_message_port_t {
    objc.cached_symbol(&g_CFMessagePortCreateRemote, LIBRARY, 'CFMessagePortCreateRemote')
    var call = (&g_CFMessagePortCreateRemote as anyptr) as fn(cf_allocator_t, cf_string_t):cf_message_port_t
    return call(allocator, name)
}

anyptr g_CFMessagePortIsRemote = null

pub fn cf_message_port_is_remote(cf_message_port_t ms):bool {
    objc.cached_symbol(&g_CFMessagePortIsRemote, LIBRARY, 'CFMessagePortIsRemote')
    var call = (&g_CFMessagePortIsRemote as anyptr) as fn(cf_message_port_t):bool
    return call(ms)
}

anyptr g_CFMessagePortGetName = null

pub fn cf_message_port_get_name(cf_message_port_t ms):cf_string_t {
    objc.cached_symbol(&g_CFMessagePortGetName, LIBRARY, 'CFMessagePortGetName')
    var call = (&g_CFMessagePortGetName as anyptr) as fn(cf_message_port_t):cf_string_t
    return call(ms)
}

anyptr g_CFMessagePortSetName = null

pub fn cf_message_port_set_name(cf_message_port_t ms, cf_string_t new_name):bool {
    objc.cached_symbol(&g_CFMessagePortSetName, LIBRARY, 'CFMessagePortSetName')
    var call = (&g_CFMessagePortSetName as anyptr) as fn(cf_message_port_t, cf_string_t):bool
    return call(ms, new_name)
}

anyptr g_CFMessagePortGetContext = null

pub fn cf_message_port_get_context(cf_message_port_t ms, ptr<cf_message_port_context_t> context) {
    objc.cached_symbol(&g_CFMessagePortGetContext, LIBRARY, 'CFMessagePortGetContext')
    var call = (&g_CFMessagePortGetContext as anyptr) as fn(cf_message_port_t, ptr<cf_message_port_context_t>):void
    call(ms, context)
}

anyptr g_CFMessagePortInvalidate = null

pub fn cf_message_port_invalidate(cf_message_port_t ms) {
    objc.cached_symbol(&g_CFMessagePortInvalidate, LIBRARY, 'CFMessagePortInvalidate')
    var call = (&g_CFMessagePortInvalidate as anyptr) as fn(cf_message_port_t):void
    call(ms)
}

anyptr g_CFMessagePortIsValid = null

pub fn cf_message_port_is_valid(cf_message_port_t ms):bool {
    objc.cached_symbol(&g_CFMessagePortIsValid, LIBRARY, 'CFMessagePortIsValid')
    var call = (&g_CFMessagePortIsValid as anyptr) as fn(cf_message_port_t):bool
    return call(ms)
}

anyptr g_CFMessagePortGetInvalidationCallBack = null

pub fn cf_message_port_get_invalidation_call_back(cf_message_port_t ms):anyptr {
    objc.cached_symbol(&g_CFMessagePortGetInvalidationCallBack, LIBRARY, 'CFMessagePortGetInvalidationCallBack')
    var call = (&g_CFMessagePortGetInvalidationCallBack as anyptr) as fn(cf_message_port_t):anyptr
    return call(ms)
}

anyptr g_CFMessagePortSetInvalidationCallBack = null

pub fn cf_message_port_set_invalidation_call_back(cf_message_port_t ms, anyptr callout) {
    objc.cached_symbol(&g_CFMessagePortSetInvalidationCallBack, LIBRARY, 'CFMessagePortSetInvalidationCallBack')
    var call = (&g_CFMessagePortSetInvalidationCallBack as anyptr) as fn(cf_message_port_t, anyptr):void
    call(ms, callout)
}

anyptr g_CFMessagePortSendRequest = null

pub fn cf_message_port_send_request(cf_message_port_t remote, i32 msgid, cf_data_t data, f64 send_timeout, f64 rcv_timeout, cf_string_t reply_mode, ptr<cf_data_t> return_data):i32 {
    objc.cached_symbol(&g_CFMessagePortSendRequest, LIBRARY, 'CFMessagePortSendRequest')
    var call = (&g_CFMessagePortSendRequest as anyptr) as fn(cf_message_port_t, i32, cf_data_t, f64, f64, cf_string_t, ptr<cf_data_t>):i32
    return call(remote, msgid, data, send_timeout, rcv_timeout, reply_mode, return_data)
}

anyptr g_CFMessagePortCreateRunLoopSource = null

pub fn cf_message_port_create_run_loop_source(cf_allocator_t allocator, cf_message_port_t local, int order):cf_run_loop_source_t {
    objc.cached_symbol(&g_CFMessagePortCreateRunLoopSource, LIBRARY, 'CFMessagePortCreateRunLoopSource')
    var call = (&g_CFMessagePortCreateRunLoopSource as anyptr) as fn(cf_allocator_t, cf_message_port_t, int):cf_run_loop_source_t
    return call(allocator, local, order)
}

anyptr g_CFMessagePortSetDispatchQueue = null

pub fn cf_message_port_set_dispatch_queue(cf_message_port_t ms, anyptr queue) {
    objc.cached_symbol(&g_CFMessagePortSetDispatchQueue, LIBRARY, 'CFMessagePortSetDispatchQueue')
    var call = (&g_CFMessagePortSetDispatchQueue as anyptr) as fn(cf_message_port_t, anyptr):void
    call(ms, queue)
}

anyptr g_kCFPlugInDynamicRegistrationKey = null

pub fn cf_plug_in_dynamic_registration_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPlugInDynamicRegistrationKey, LIBRARY, 'kCFPlugInDynamicRegistrationKey') as ptr<cf_string_t>)
}

anyptr g_kCFPlugInDynamicRegisterFunctionKey = null

pub fn cf_plug_in_dynamic_register_function_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPlugInDynamicRegisterFunctionKey, LIBRARY, 'kCFPlugInDynamicRegisterFunctionKey') as ptr<cf_string_t>)
}

anyptr g_kCFPlugInUnloadFunctionKey = null

pub fn cf_plug_in_unload_function_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPlugInUnloadFunctionKey, LIBRARY, 'kCFPlugInUnloadFunctionKey') as ptr<cf_string_t>)
}

anyptr g_kCFPlugInFactoriesKey = null

pub fn cf_plug_in_factories_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPlugInFactoriesKey, LIBRARY, 'kCFPlugInFactoriesKey') as ptr<cf_string_t>)
}

anyptr g_kCFPlugInTypesKey = null

pub fn cf_plug_in_types_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFPlugInTypesKey, LIBRARY, 'kCFPlugInTypesKey') as ptr<cf_string_t>)
}

anyptr g_CFPlugInGetTypeID = null

pub fn cf_plug_in_get_type_id():u64 {
    objc.cached_symbol(&g_CFPlugInGetTypeID, LIBRARY, 'CFPlugInGetTypeID')
    var call = (&g_CFPlugInGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFPlugInCreate = null

pub fn cf_plug_in_create(cf_allocator_t allocator, cf_url_t plug_in_url):cf_plug_in_t {
    objc.cached_symbol(&g_CFPlugInCreate, LIBRARY, 'CFPlugInCreate')
    var call = (&g_CFPlugInCreate as anyptr) as fn(cf_allocator_t, cf_url_t):cf_plug_in_t
    return call(allocator, plug_in_url)
}

anyptr g_CFPlugInGetBundle = null

pub fn cf_plug_in_get_bundle(cf_plug_in_t plug_in):cf_bundle_t {
    objc.cached_symbol(&g_CFPlugInGetBundle, LIBRARY, 'CFPlugInGetBundle')
    var call = (&g_CFPlugInGetBundle as anyptr) as fn(cf_plug_in_t):cf_bundle_t
    return call(plug_in)
}

anyptr g_CFPlugInSetLoadOnDemand = null

pub fn cf_plug_in_set_load_on_demand(cf_plug_in_t plug_in, bool flag) {
    objc.cached_symbol(&g_CFPlugInSetLoadOnDemand, LIBRARY, 'CFPlugInSetLoadOnDemand')
    var call = (&g_CFPlugInSetLoadOnDemand as anyptr) as fn(cf_plug_in_t, bool):void
    call(plug_in, flag)
}

anyptr g_CFPlugInIsLoadOnDemand = null

pub fn cf_plug_in_is_load_on_demand(cf_plug_in_t plug_in):bool {
    objc.cached_symbol(&g_CFPlugInIsLoadOnDemand, LIBRARY, 'CFPlugInIsLoadOnDemand')
    var call = (&g_CFPlugInIsLoadOnDemand as anyptr) as fn(cf_plug_in_t):bool
    return call(plug_in)
}

anyptr g_CFPlugInFindFactoriesForPlugInType = null

pub fn cf_plug_in_find_factories_for_plug_in_type(cf_uuid_t type_uuid):cf_array_t {
    objc.cached_symbol(&g_CFPlugInFindFactoriesForPlugInType, LIBRARY, 'CFPlugInFindFactoriesForPlugInType')
    var call = (&g_CFPlugInFindFactoriesForPlugInType as anyptr) as fn(cf_uuid_t):cf_array_t
    return call(type_uuid)
}

anyptr g_CFPlugInFindFactoriesForPlugInTypeInPlugIn = null

pub fn cf_plug_in_find_factories_for_plug_in_type_in_plug_in(cf_uuid_t type_uuid, cf_plug_in_t plug_in):cf_array_t {
    objc.cached_symbol(&g_CFPlugInFindFactoriesForPlugInTypeInPlugIn, LIBRARY, 'CFPlugInFindFactoriesForPlugInTypeInPlugIn')
    var call = (&g_CFPlugInFindFactoriesForPlugInTypeInPlugIn as anyptr) as fn(cf_uuid_t, cf_plug_in_t):cf_array_t
    return call(type_uuid, plug_in)
}

anyptr g_CFPlugInInstanceCreate = null

pub fn cf_plug_in_instance_create(cf_allocator_t allocator, cf_uuid_t factory_uuid, cf_uuid_t type_uuid):anyptr {
    objc.cached_symbol(&g_CFPlugInInstanceCreate, LIBRARY, 'CFPlugInInstanceCreate')
    var call = (&g_CFPlugInInstanceCreate as anyptr) as fn(cf_allocator_t, cf_uuid_t, cf_uuid_t):anyptr
    return call(allocator, factory_uuid, type_uuid)
}

anyptr g_CFPlugInRegisterFactoryFunction = null

pub fn cf_plug_in_register_factory_function(cf_uuid_t factory_uuid, anyptr func):bool {
    objc.cached_symbol(&g_CFPlugInRegisterFactoryFunction, LIBRARY, 'CFPlugInRegisterFactoryFunction')
    var call = (&g_CFPlugInRegisterFactoryFunction as anyptr) as fn(cf_uuid_t, anyptr):bool
    return call(factory_uuid, func)
}

anyptr g_CFPlugInRegisterFactoryFunctionByName = null

pub fn cf_plug_in_register_factory_function_by_name(cf_uuid_t factory_uuid, cf_plug_in_t plug_in, cf_string_t function_name):bool {
    objc.cached_symbol(&g_CFPlugInRegisterFactoryFunctionByName, LIBRARY, 'CFPlugInRegisterFactoryFunctionByName')
    var call = (&g_CFPlugInRegisterFactoryFunctionByName as anyptr) as fn(cf_uuid_t, cf_plug_in_t, cf_string_t):bool
    return call(factory_uuid, plug_in, function_name)
}

anyptr g_CFPlugInUnregisterFactory = null

pub fn cf_plug_in_unregister_factory(cf_uuid_t factory_uuid):bool {
    objc.cached_symbol(&g_CFPlugInUnregisterFactory, LIBRARY, 'CFPlugInUnregisterFactory')
    var call = (&g_CFPlugInUnregisterFactory as anyptr) as fn(cf_uuid_t):bool
    return call(factory_uuid)
}

anyptr g_CFPlugInRegisterPlugInType = null

pub fn cf_plug_in_register_plug_in_type(cf_uuid_t factory_uuid, cf_uuid_t type_uuid):bool {
    objc.cached_symbol(&g_CFPlugInRegisterPlugInType, LIBRARY, 'CFPlugInRegisterPlugInType')
    var call = (&g_CFPlugInRegisterPlugInType as anyptr) as fn(cf_uuid_t, cf_uuid_t):bool
    return call(factory_uuid, type_uuid)
}

anyptr g_CFPlugInUnregisterPlugInType = null

pub fn cf_plug_in_unregister_plug_in_type(cf_uuid_t factory_uuid, cf_uuid_t type_uuid):bool {
    objc.cached_symbol(&g_CFPlugInUnregisterPlugInType, LIBRARY, 'CFPlugInUnregisterPlugInType')
    var call = (&g_CFPlugInUnregisterPlugInType as anyptr) as fn(cf_uuid_t, cf_uuid_t):bool
    return call(factory_uuid, type_uuid)
}

anyptr g_CFPlugInAddInstanceForFactory = null

pub fn cf_plug_in_add_instance_for_factory(cf_uuid_t factory_id) {
    objc.cached_symbol(&g_CFPlugInAddInstanceForFactory, LIBRARY, 'CFPlugInAddInstanceForFactory')
    var call = (&g_CFPlugInAddInstanceForFactory as anyptr) as fn(cf_uuid_t):void
    call(factory_id)
}

anyptr g_CFPlugInRemoveInstanceForFactory = null

pub fn cf_plug_in_remove_instance_for_factory(cf_uuid_t factory_id) {
    objc.cached_symbol(&g_CFPlugInRemoveInstanceForFactory, LIBRARY, 'CFPlugInRemoveInstanceForFactory')
    var call = (&g_CFPlugInRemoveInstanceForFactory as anyptr) as fn(cf_uuid_t):void
    call(factory_id)
}

anyptr g_CFPlugInInstanceGetInterfaceFunctionTable = null

pub fn cf_plug_in_instance_get_interface_function_table(cf_plug_in_instance_t instance, cf_string_t interface_name, ptr<anyptr> ftbl):bool {
    objc.cached_symbol(&g_CFPlugInInstanceGetInterfaceFunctionTable, LIBRARY, 'CFPlugInInstanceGetInterfaceFunctionTable')
    var call = (&g_CFPlugInInstanceGetInterfaceFunctionTable as anyptr) as fn(cf_plug_in_instance_t, cf_string_t, ptr<anyptr>):bool
    return call(instance, interface_name, ftbl)
}

anyptr g_CFPlugInInstanceGetFactoryName = null

pub fn cf_plug_in_instance_get_factory_name(cf_plug_in_instance_t instance):cf_string_t {
    objc.cached_symbol(&g_CFPlugInInstanceGetFactoryName, LIBRARY, 'CFPlugInInstanceGetFactoryName')
    var call = (&g_CFPlugInInstanceGetFactoryName as anyptr) as fn(cf_plug_in_instance_t):cf_string_t
    return call(instance)
}

anyptr g_CFPlugInInstanceGetInstanceData = null

pub fn cf_plug_in_instance_get_instance_data(cf_plug_in_instance_t instance):anyptr {
    objc.cached_symbol(&g_CFPlugInInstanceGetInstanceData, LIBRARY, 'CFPlugInInstanceGetInstanceData')
    var call = (&g_CFPlugInInstanceGetInstanceData as anyptr) as fn(cf_plug_in_instance_t):anyptr
    return call(instance)
}

anyptr g_CFPlugInInstanceGetTypeID = null

pub fn cf_plug_in_instance_get_type_id():u64 {
    objc.cached_symbol(&g_CFPlugInInstanceGetTypeID, LIBRARY, 'CFPlugInInstanceGetTypeID')
    var call = (&g_CFPlugInInstanceGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFPlugInInstanceCreateWithInstanceDataSize = null

pub fn cf_plug_in_instance_create_with_instance_data_size(cf_allocator_t allocator, int instance_data_size, anyptr deallocate_instance_function, cf_string_t factory_name, anyptr get_interface_function):cf_plug_in_instance_t {
    objc.cached_symbol(&g_CFPlugInInstanceCreateWithInstanceDataSize, LIBRARY, 'CFPlugInInstanceCreateWithInstanceDataSize')
    var call = (&g_CFPlugInInstanceCreateWithInstanceDataSize as anyptr) as fn(cf_allocator_t, int, anyptr, cf_string_t, anyptr):cf_plug_in_instance_t
    return call(allocator, instance_data_size, deallocate_instance_function, factory_name, get_interface_function)
}

anyptr g_CFMachPortGetTypeID = null

pub fn cf_mach_port_get_type_id():u64 {
    objc.cached_symbol(&g_CFMachPortGetTypeID, LIBRARY, 'CFMachPortGetTypeID')
    var call = (&g_CFMachPortGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFMachPortCreate = null

pub fn cf_mach_port_create(cf_allocator_t allocator, anyptr callout, ptr<cf_mach_port_context_t> context, ptr<bool> should_free_info):cf_mach_port_t {
    objc.cached_symbol(&g_CFMachPortCreate, LIBRARY, 'CFMachPortCreate')
    var call = (&g_CFMachPortCreate as anyptr) as fn(cf_allocator_t, anyptr, ptr<cf_mach_port_context_t>, ptr<bool>):cf_mach_port_t
    return call(allocator, callout, context, should_free_info)
}

anyptr g_CFMachPortCreateWithPort = null

pub fn cf_mach_port_create_with_port(cf_allocator_t allocator, u32 port_num, anyptr callout, ptr<cf_mach_port_context_t> context, ptr<bool> should_free_info):cf_mach_port_t {
    objc.cached_symbol(&g_CFMachPortCreateWithPort, LIBRARY, 'CFMachPortCreateWithPort')
    var call = (&g_CFMachPortCreateWithPort as anyptr) as fn(cf_allocator_t, u32, anyptr, ptr<cf_mach_port_context_t>, ptr<bool>):cf_mach_port_t
    return call(allocator, port_num, callout, context, should_free_info)
}

anyptr g_CFMachPortGetPort = null

pub fn cf_mach_port_get_port(cf_mach_port_t port):u32 {
    objc.cached_symbol(&g_CFMachPortGetPort, LIBRARY, 'CFMachPortGetPort')
    var call = (&g_CFMachPortGetPort as anyptr) as fn(cf_mach_port_t):u32
    return call(port)
}

anyptr g_CFMachPortGetContext = null

pub fn cf_mach_port_get_context(cf_mach_port_t port, ptr<cf_mach_port_context_t> context) {
    objc.cached_symbol(&g_CFMachPortGetContext, LIBRARY, 'CFMachPortGetContext')
    var call = (&g_CFMachPortGetContext as anyptr) as fn(cf_mach_port_t, ptr<cf_mach_port_context_t>):void
    call(port, context)
}

anyptr g_CFMachPortInvalidate = null

pub fn cf_mach_port_invalidate(cf_mach_port_t port) {
    objc.cached_symbol(&g_CFMachPortInvalidate, LIBRARY, 'CFMachPortInvalidate')
    var call = (&g_CFMachPortInvalidate as anyptr) as fn(cf_mach_port_t):void
    call(port)
}

anyptr g_CFMachPortIsValid = null

pub fn cf_mach_port_is_valid(cf_mach_port_t port):bool {
    objc.cached_symbol(&g_CFMachPortIsValid, LIBRARY, 'CFMachPortIsValid')
    var call = (&g_CFMachPortIsValid as anyptr) as fn(cf_mach_port_t):bool
    return call(port)
}

anyptr g_CFMachPortGetInvalidationCallBack = null

pub fn cf_mach_port_get_invalidation_call_back(cf_mach_port_t port):anyptr {
    objc.cached_symbol(&g_CFMachPortGetInvalidationCallBack, LIBRARY, 'CFMachPortGetInvalidationCallBack')
    var call = (&g_CFMachPortGetInvalidationCallBack as anyptr) as fn(cf_mach_port_t):anyptr
    return call(port)
}

anyptr g_CFMachPortSetInvalidationCallBack = null

pub fn cf_mach_port_set_invalidation_call_back(cf_mach_port_t port, anyptr callout) {
    objc.cached_symbol(&g_CFMachPortSetInvalidationCallBack, LIBRARY, 'CFMachPortSetInvalidationCallBack')
    var call = (&g_CFMachPortSetInvalidationCallBack as anyptr) as fn(cf_mach_port_t, anyptr):void
    call(port, callout)
}

anyptr g_CFMachPortCreateRunLoopSource = null

pub fn cf_mach_port_create_run_loop_source(cf_allocator_t allocator, cf_mach_port_t port, int order):cf_run_loop_source_t {
    objc.cached_symbol(&g_CFMachPortCreateRunLoopSource, LIBRARY, 'CFMachPortCreateRunLoopSource')
    var call = (&g_CFMachPortCreateRunLoopSource as anyptr) as fn(cf_allocator_t, cf_mach_port_t, int):cf_run_loop_source_t
    return call(allocator, port, order)
}

anyptr g_CFAttributedStringGetTypeID = null

pub fn cf_attributed_string_get_type_id():u64 {
    objc.cached_symbol(&g_CFAttributedStringGetTypeID, LIBRARY, 'CFAttributedStringGetTypeID')
    var call = (&g_CFAttributedStringGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFAttributedStringCreate = null

pub fn cf_attributed_string_create(cf_allocator_t alloc, cf_string_t str, cf_dictionary_t attributes):cf_attributed_string_t {
    objc.cached_symbol(&g_CFAttributedStringCreate, LIBRARY, 'CFAttributedStringCreate')
    var call = (&g_CFAttributedStringCreate as anyptr) as fn(cf_allocator_t, cf_string_t, cf_dictionary_t):cf_attributed_string_t
    return call(alloc, str, attributes)
}

anyptr g_CFAttributedStringCreateWithSubstring = null

pub fn cf_attributed_string_create_with_substring(cf_allocator_t alloc, cf_attributed_string_t a_str, cf_range_t range):cf_attributed_string_t {
    objc.cached_symbol(&g_CFAttributedStringCreateWithSubstring, LIBRARY, 'CFAttributedStringCreateWithSubstring')
    var call = (&g_CFAttributedStringCreateWithSubstring as anyptr) as fn(cf_allocator_t, cf_attributed_string_t, cf_range_t):cf_attributed_string_t
    return call(alloc, a_str, range)
}

anyptr g_CFAttributedStringCreateCopy = null

pub fn cf_attributed_string_create_copy(cf_allocator_t alloc, cf_attributed_string_t a_str):cf_attributed_string_t {
    objc.cached_symbol(&g_CFAttributedStringCreateCopy, LIBRARY, 'CFAttributedStringCreateCopy')
    var call = (&g_CFAttributedStringCreateCopy as anyptr) as fn(cf_allocator_t, cf_attributed_string_t):cf_attributed_string_t
    return call(alloc, a_str)
}

anyptr g_CFAttributedStringGetString = null

pub fn cf_attributed_string_get_string(cf_attributed_string_t a_str):cf_string_t {
    objc.cached_symbol(&g_CFAttributedStringGetString, LIBRARY, 'CFAttributedStringGetString')
    var call = (&g_CFAttributedStringGetString as anyptr) as fn(cf_attributed_string_t):cf_string_t
    return call(a_str)
}

anyptr g_CFAttributedStringGetLength = null

pub fn cf_attributed_string_get_length(cf_attributed_string_t a_str):int {
    objc.cached_symbol(&g_CFAttributedStringGetLength, LIBRARY, 'CFAttributedStringGetLength')
    var call = (&g_CFAttributedStringGetLength as anyptr) as fn(cf_attributed_string_t):int
    return call(a_str)
}

anyptr g_CFAttributedStringGetAttributes = null

pub fn cf_attributed_string_get_attributes(cf_attributed_string_t a_str, int loc, ptr<cf_range_t> effective_range):cf_dictionary_t {
    objc.cached_symbol(&g_CFAttributedStringGetAttributes, LIBRARY, 'CFAttributedStringGetAttributes')
    var call = (&g_CFAttributedStringGetAttributes as anyptr) as fn(cf_attributed_string_t, int, ptr<cf_range_t>):cf_dictionary_t
    return call(a_str, loc, effective_range)
}

anyptr g_CFAttributedStringGetAttribute = null

pub fn cf_attributed_string_get_attribute(cf_attributed_string_t a_str, int loc, cf_string_t attr_name, ptr<cf_range_t> effective_range):anyptr {
    objc.cached_symbol(&g_CFAttributedStringGetAttribute, LIBRARY, 'CFAttributedStringGetAttribute')
    var call = (&g_CFAttributedStringGetAttribute as anyptr) as fn(cf_attributed_string_t, int, cf_string_t, ptr<cf_range_t>):anyptr
    return call(a_str, loc, attr_name, effective_range)
}

anyptr g_CFAttributedStringGetAttributesAndLongestEffectiveRange = null

pub fn cf_attributed_string_get_attributes_and_longest_effective_range(cf_attributed_string_t a_str, int loc, cf_range_t in_range, ptr<cf_range_t> longest_effective_range):cf_dictionary_t {
    objc.cached_symbol(&g_CFAttributedStringGetAttributesAndLongestEffectiveRange, LIBRARY, 'CFAttributedStringGetAttributesAndLongestEffectiveRange')
    var call = (&g_CFAttributedStringGetAttributesAndLongestEffectiveRange as anyptr) as fn(cf_attributed_string_t, int, cf_range_t, ptr<cf_range_t>):cf_dictionary_t
    return call(a_str, loc, in_range, longest_effective_range)
}

anyptr g_CFAttributedStringGetAttributeAndLongestEffectiveRange = null

pub fn cf_attributed_string_get_attribute_and_longest_effective_range(cf_attributed_string_t a_str, int loc, cf_string_t attr_name, cf_range_t in_range, ptr<cf_range_t> longest_effective_range):anyptr {
    objc.cached_symbol(&g_CFAttributedStringGetAttributeAndLongestEffectiveRange, LIBRARY, 'CFAttributedStringGetAttributeAndLongestEffectiveRange')
    var call = (&g_CFAttributedStringGetAttributeAndLongestEffectiveRange as anyptr) as fn(cf_attributed_string_t, int, cf_string_t, cf_range_t, ptr<cf_range_t>):anyptr
    return call(a_str, loc, attr_name, in_range, longest_effective_range)
}

anyptr g_CFAttributedStringCreateMutableCopy = null

pub fn cf_attributed_string_create_mutable_copy(cf_allocator_t alloc, int max_length, cf_attributed_string_t a_str):cf_mutable_attributed_string_t {
    objc.cached_symbol(&g_CFAttributedStringCreateMutableCopy, LIBRARY, 'CFAttributedStringCreateMutableCopy')
    var call = (&g_CFAttributedStringCreateMutableCopy as anyptr) as fn(cf_allocator_t, int, cf_attributed_string_t):cf_mutable_attributed_string_t
    return call(alloc, max_length, a_str)
}

anyptr g_CFAttributedStringCreateMutable = null

pub fn cf_attributed_string_create_mutable(cf_allocator_t alloc, int max_length):cf_mutable_attributed_string_t {
    objc.cached_symbol(&g_CFAttributedStringCreateMutable, LIBRARY, 'CFAttributedStringCreateMutable')
    var call = (&g_CFAttributedStringCreateMutable as anyptr) as fn(cf_allocator_t, int):cf_mutable_attributed_string_t
    return call(alloc, max_length)
}

anyptr g_CFAttributedStringReplaceString = null

pub fn cf_attributed_string_replace_string(cf_mutable_attributed_string_t a_str, cf_range_t range, cf_string_t replacement) {
    objc.cached_symbol(&g_CFAttributedStringReplaceString, LIBRARY, 'CFAttributedStringReplaceString')
    var call = (&g_CFAttributedStringReplaceString as anyptr) as fn(cf_mutable_attributed_string_t, cf_range_t, cf_string_t):void
    call(a_str, range, replacement)
}

anyptr g_CFAttributedStringGetMutableString = null

pub fn cf_attributed_string_get_mutable_string(cf_mutable_attributed_string_t a_str):cf_mutable_string_t {
    objc.cached_symbol(&g_CFAttributedStringGetMutableString, LIBRARY, 'CFAttributedStringGetMutableString')
    var call = (&g_CFAttributedStringGetMutableString as anyptr) as fn(cf_mutable_attributed_string_t):cf_mutable_string_t
    return call(a_str)
}

anyptr g_CFAttributedStringSetAttributes = null

pub fn cf_attributed_string_set_attributes(cf_mutable_attributed_string_t a_str, cf_range_t range, cf_dictionary_t replacement, bool clear_other_attributes) {
    objc.cached_symbol(&g_CFAttributedStringSetAttributes, LIBRARY, 'CFAttributedStringSetAttributes')
    var call = (&g_CFAttributedStringSetAttributes as anyptr) as fn(cf_mutable_attributed_string_t, cf_range_t, cf_dictionary_t, bool):void
    call(a_str, range, replacement, clear_other_attributes)
}

anyptr g_CFAttributedStringSetAttribute = null

pub fn cf_attributed_string_set_attribute(cf_mutable_attributed_string_t a_str, cf_range_t range, cf_string_t attr_name, anyptr value) {
    objc.cached_symbol(&g_CFAttributedStringSetAttribute, LIBRARY, 'CFAttributedStringSetAttribute')
    var call = (&g_CFAttributedStringSetAttribute as anyptr) as fn(cf_mutable_attributed_string_t, cf_range_t, cf_string_t, anyptr):void
    call(a_str, range, attr_name, value)
}

anyptr g_CFAttributedStringRemoveAttribute = null

pub fn cf_attributed_string_remove_attribute(cf_mutable_attributed_string_t a_str, cf_range_t range, cf_string_t attr_name) {
    objc.cached_symbol(&g_CFAttributedStringRemoveAttribute, LIBRARY, 'CFAttributedStringRemoveAttribute')
    var call = (&g_CFAttributedStringRemoveAttribute as anyptr) as fn(cf_mutable_attributed_string_t, cf_range_t, cf_string_t):void
    call(a_str, range, attr_name)
}

anyptr g_CFAttributedStringReplaceAttributedString = null

pub fn cf_attributed_string_replace_attributed_string(cf_mutable_attributed_string_t a_str, cf_range_t range, cf_attributed_string_t replacement) {
    objc.cached_symbol(&g_CFAttributedStringReplaceAttributedString, LIBRARY, 'CFAttributedStringReplaceAttributedString')
    var call = (&g_CFAttributedStringReplaceAttributedString as anyptr) as fn(cf_mutable_attributed_string_t, cf_range_t, cf_attributed_string_t):void
    call(a_str, range, replacement)
}

anyptr g_CFAttributedStringBeginEditing = null

pub fn cf_attributed_string_begin_editing(cf_mutable_attributed_string_t a_str) {
    objc.cached_symbol(&g_CFAttributedStringBeginEditing, LIBRARY, 'CFAttributedStringBeginEditing')
    var call = (&g_CFAttributedStringBeginEditing as anyptr) as fn(cf_mutable_attributed_string_t):void
    call(a_str)
}

anyptr g_CFAttributedStringEndEditing = null

pub fn cf_attributed_string_end_editing(cf_mutable_attributed_string_t a_str) {
    objc.cached_symbol(&g_CFAttributedStringEndEditing, LIBRARY, 'CFAttributedStringEndEditing')
    var call = (&g_CFAttributedStringEndEditing as anyptr) as fn(cf_mutable_attributed_string_t):void
    call(a_str)
}

anyptr g_CFAttributedStringGetBidiLevelsAndResolvedDirections = null

pub fn cf_attributed_string_get_bidi_levels_and_resolved_directions(cf_attributed_string_t attributed_string, cf_range_t range, i8 base_direction, ptr<u8> bidi_levels, ptr<u8> base_directions):bool {
    objc.cached_symbol(&g_CFAttributedStringGetBidiLevelsAndResolvedDirections, LIBRARY, 'CFAttributedStringGetBidiLevelsAndResolvedDirections')
    var call = (&g_CFAttributedStringGetBidiLevelsAndResolvedDirections as anyptr) as fn(cf_attributed_string_t, cf_range_t, i8, ptr<u8>, ptr<u8>):bool
    return call(attributed_string, range, base_direction, bidi_levels, base_directions)
}

anyptr g_CFAttributedStringGetStatisticalWritingDirections = null

pub fn cf_attributed_string_get_statistical_writing_directions(cf_attributed_string_t attributed_string, cf_range_t range, i8 base_direction, ptr<u8> bidi_levels, ptr<u8> base_directions):bool { // macOS 26
    objc.cached_symbol(&g_CFAttributedStringGetStatisticalWritingDirections, LIBRARY, 'CFAttributedStringGetStatisticalWritingDirections')
    var call = (&g_CFAttributedStringGetStatisticalWritingDirections as anyptr) as fn(cf_attributed_string_t, cf_range_t, i8, ptr<u8>, ptr<u8>):bool
    return call(attributed_string, range, base_direction, bidi_levels, base_directions)
}

anyptr g_CFURLEnumeratorGetTypeID = null

pub fn cf_url_enumerator_get_type_id():u64 {
    objc.cached_symbol(&g_CFURLEnumeratorGetTypeID, LIBRARY, 'CFURLEnumeratorGetTypeID')
    var call = (&g_CFURLEnumeratorGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFURLEnumeratorCreateForDirectoryURL = null

pub fn cf_url_enumerator_create_for_directory_url(cf_allocator_t alloc, cf_url_t directory_url, cf_url_enumerator_options_t option, cf_array_t property_keys):cf_url_enumerator_t {
    objc.cached_symbol(&g_CFURLEnumeratorCreateForDirectoryURL, LIBRARY, 'CFURLEnumeratorCreateForDirectoryURL')
    var call = (&g_CFURLEnumeratorCreateForDirectoryURL as anyptr) as fn(cf_allocator_t, cf_url_t, cf_url_enumerator_options_t, cf_array_t):cf_url_enumerator_t
    return call(alloc, directory_url, option, property_keys)
}

anyptr g_CFURLEnumeratorCreateForMountedVolumes = null

pub fn cf_url_enumerator_create_for_mounted_volumes(cf_allocator_t alloc, cf_url_enumerator_options_t option, cf_array_t property_keys):cf_url_enumerator_t {
    objc.cached_symbol(&g_CFURLEnumeratorCreateForMountedVolumes, LIBRARY, 'CFURLEnumeratorCreateForMountedVolumes')
    var call = (&g_CFURLEnumeratorCreateForMountedVolumes as anyptr) as fn(cf_allocator_t, cf_url_enumerator_options_t, cf_array_t):cf_url_enumerator_t
    return call(alloc, option, property_keys)
}

anyptr g_CFURLEnumeratorGetNextURL = null

pub fn cf_url_enumerator_get_next_url(cf_url_enumerator_t enumerator, ptr<cf_url_t> url, ptr<cf_error_t> error):cf_url_enumerator_result_t {
    objc.cached_symbol(&g_CFURLEnumeratorGetNextURL, LIBRARY, 'CFURLEnumeratorGetNextURL')
    var call = (&g_CFURLEnumeratorGetNextURL as anyptr) as fn(cf_url_enumerator_t, ptr<cf_url_t>, ptr<cf_error_t>):cf_url_enumerator_result_t
    return call(enumerator, url, error)
}

anyptr g_CFURLEnumeratorSkipDescendents = null

pub fn cf_url_enumerator_skip_descendents(cf_url_enumerator_t enumerator) {
    objc.cached_symbol(&g_CFURLEnumeratorSkipDescendents, LIBRARY, 'CFURLEnumeratorSkipDescendents')
    var call = (&g_CFURLEnumeratorSkipDescendents as anyptr) as fn(cf_url_enumerator_t):void
    call(enumerator)
}

anyptr g_CFURLEnumeratorGetDescendentLevel = null

pub fn cf_url_enumerator_get_descendent_level(cf_url_enumerator_t enumerator):int {
    objc.cached_symbol(&g_CFURLEnumeratorGetDescendentLevel, LIBRARY, 'CFURLEnumeratorGetDescendentLevel')
    var call = (&g_CFURLEnumeratorGetDescendentLevel as anyptr) as fn(cf_url_enumerator_t):int
    return call(enumerator)
}

anyptr g_CFFileSecurityGetTypeID = null

pub fn cf_file_security_get_type_id():u64 {
    objc.cached_symbol(&g_CFFileSecurityGetTypeID, LIBRARY, 'CFFileSecurityGetTypeID')
    var call = (&g_CFFileSecurityGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFFileSecurityCreate = null

pub fn cf_file_security_create(cf_allocator_t allocator):cf_file_security_t {
    objc.cached_symbol(&g_CFFileSecurityCreate, LIBRARY, 'CFFileSecurityCreate')
    var call = (&g_CFFileSecurityCreate as anyptr) as fn(cf_allocator_t):cf_file_security_t
    return call(allocator)
}

anyptr g_CFFileSecurityCreateCopy = null

pub fn cf_file_security_create_copy(cf_allocator_t allocator, cf_file_security_t file_sec):cf_file_security_t {
    objc.cached_symbol(&g_CFFileSecurityCreateCopy, LIBRARY, 'CFFileSecurityCreateCopy')
    var call = (&g_CFFileSecurityCreateCopy as anyptr) as fn(cf_allocator_t, cf_file_security_t):cf_file_security_t
    return call(allocator, file_sec)
}

anyptr g_CFFileSecurityCopyOwnerUUID = null

pub fn cf_file_security_copy_owner_uuid(cf_file_security_t file_sec, ptr<cf_uuid_t> owner_uuid):bool {
    objc.cached_symbol(&g_CFFileSecurityCopyOwnerUUID, LIBRARY, 'CFFileSecurityCopyOwnerUUID')
    var call = (&g_CFFileSecurityCopyOwnerUUID as anyptr) as fn(cf_file_security_t, ptr<cf_uuid_t>):bool
    return call(file_sec, owner_uuid)
}

anyptr g_CFFileSecuritySetOwnerUUID = null

pub fn cf_file_security_set_owner_uuid(cf_file_security_t file_sec, cf_uuid_t owner_uuid):bool {
    objc.cached_symbol(&g_CFFileSecuritySetOwnerUUID, LIBRARY, 'CFFileSecuritySetOwnerUUID')
    var call = (&g_CFFileSecuritySetOwnerUUID as anyptr) as fn(cf_file_security_t, cf_uuid_t):bool
    return call(file_sec, owner_uuid)
}

anyptr g_CFFileSecurityCopyGroupUUID = null

pub fn cf_file_security_copy_group_uuid(cf_file_security_t file_sec, ptr<cf_uuid_t> group_uuid):bool {
    objc.cached_symbol(&g_CFFileSecurityCopyGroupUUID, LIBRARY, 'CFFileSecurityCopyGroupUUID')
    var call = (&g_CFFileSecurityCopyGroupUUID as anyptr) as fn(cf_file_security_t, ptr<cf_uuid_t>):bool
    return call(file_sec, group_uuid)
}

anyptr g_CFFileSecuritySetGroupUUID = null

pub fn cf_file_security_set_group_uuid(cf_file_security_t file_sec, cf_uuid_t group_uuid):bool {
    objc.cached_symbol(&g_CFFileSecuritySetGroupUUID, LIBRARY, 'CFFileSecuritySetGroupUUID')
    var call = (&g_CFFileSecuritySetGroupUUID as anyptr) as fn(cf_file_security_t, cf_uuid_t):bool
    return call(file_sec, group_uuid)
}

anyptr g_CFFileSecurityCopyAccessControlList = null

pub fn cf_file_security_copy_access_control_list(cf_file_security_t file_sec, ptr<anyptr> access_control_list):bool {
    objc.cached_symbol(&g_CFFileSecurityCopyAccessControlList, LIBRARY, 'CFFileSecurityCopyAccessControlList')
    var call = (&g_CFFileSecurityCopyAccessControlList as anyptr) as fn(cf_file_security_t, ptr<anyptr>):bool
    return call(file_sec, access_control_list)
}

anyptr g_CFFileSecuritySetAccessControlList = null

pub fn cf_file_security_set_access_control_list(cf_file_security_t file_sec, anyptr access_control_list):bool {
    objc.cached_symbol(&g_CFFileSecuritySetAccessControlList, LIBRARY, 'CFFileSecuritySetAccessControlList')
    var call = (&g_CFFileSecuritySetAccessControlList as anyptr) as fn(cf_file_security_t, anyptr):bool
    return call(file_sec, access_control_list)
}

anyptr g_CFFileSecurityGetOwner = null

pub fn cf_file_security_get_owner(cf_file_security_t file_sec, ptr<u32> owner):bool {
    objc.cached_symbol(&g_CFFileSecurityGetOwner, LIBRARY, 'CFFileSecurityGetOwner')
    var call = (&g_CFFileSecurityGetOwner as anyptr) as fn(cf_file_security_t, ptr<u32>):bool
    return call(file_sec, owner)
}

anyptr g_CFFileSecuritySetOwner = null

pub fn cf_file_security_set_owner(cf_file_security_t file_sec, u32 owner):bool {
    objc.cached_symbol(&g_CFFileSecuritySetOwner, LIBRARY, 'CFFileSecuritySetOwner')
    var call = (&g_CFFileSecuritySetOwner as anyptr) as fn(cf_file_security_t, u32):bool
    return call(file_sec, owner)
}

anyptr g_CFFileSecurityGetGroup = null

pub fn cf_file_security_get_group(cf_file_security_t file_sec, ptr<u32> group):bool {
    objc.cached_symbol(&g_CFFileSecurityGetGroup, LIBRARY, 'CFFileSecurityGetGroup')
    var call = (&g_CFFileSecurityGetGroup as anyptr) as fn(cf_file_security_t, ptr<u32>):bool
    return call(file_sec, group)
}

anyptr g_CFFileSecuritySetGroup = null

pub fn cf_file_security_set_group(cf_file_security_t file_sec, u32 group):bool {
    objc.cached_symbol(&g_CFFileSecuritySetGroup, LIBRARY, 'CFFileSecuritySetGroup')
    var call = (&g_CFFileSecuritySetGroup as anyptr) as fn(cf_file_security_t, u32):bool
    return call(file_sec, group)
}

anyptr g_CFFileSecurityGetMode = null

pub fn cf_file_security_get_mode(cf_file_security_t file_sec, ptr<u16> mode):bool {
    objc.cached_symbol(&g_CFFileSecurityGetMode, LIBRARY, 'CFFileSecurityGetMode')
    var call = (&g_CFFileSecurityGetMode as anyptr) as fn(cf_file_security_t, ptr<u16>):bool
    return call(file_sec, mode)
}

anyptr g_CFFileSecuritySetMode = null

pub fn cf_file_security_set_mode(cf_file_security_t file_sec, u16 mode):bool {
    objc.cached_symbol(&g_CFFileSecuritySetMode, LIBRARY, 'CFFileSecuritySetMode')
    var call = (&g_CFFileSecuritySetMode as anyptr) as fn(cf_file_security_t, u16):bool
    return call(file_sec, mode)
}

anyptr g_CFFileSecurityClearProperties = null

pub fn cf_file_security_clear_properties(cf_file_security_t file_sec, cf_file_security_clear_options_t clear_property_mask):bool {
    objc.cached_symbol(&g_CFFileSecurityClearProperties, LIBRARY, 'CFFileSecurityClearProperties')
    var call = (&g_CFFileSecurityClearProperties as anyptr) as fn(cf_file_security_t, cf_file_security_clear_options_t):bool
    return call(file_sec, clear_property_mask)
}

anyptr g_CFStringTokenizerCopyBestStringLanguage = null

pub fn cf_string_tokenizer_copy_best_string_language(cf_string_t string_, cf_range_t range):cf_string_t {
    objc.cached_symbol(&g_CFStringTokenizerCopyBestStringLanguage, LIBRARY, 'CFStringTokenizerCopyBestStringLanguage')
    var call = (&g_CFStringTokenizerCopyBestStringLanguage as anyptr) as fn(cf_string_t, cf_range_t):cf_string_t
    return call(string_, range)
}

anyptr g_CFStringTokenizerGetTypeID = null

pub fn cf_string_tokenizer_get_type_id():u64 {
    objc.cached_symbol(&g_CFStringTokenizerGetTypeID, LIBRARY, 'CFStringTokenizerGetTypeID')
    var call = (&g_CFStringTokenizerGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFStringTokenizerCreate = null

pub fn cf_string_tokenizer_create(cf_allocator_t alloc, cf_string_t string_, cf_range_t range, u64 options, cf_locale_t locale):cf_string_tokenizer_t {
    objc.cached_symbol(&g_CFStringTokenizerCreate, LIBRARY, 'CFStringTokenizerCreate')
    var call = (&g_CFStringTokenizerCreate as anyptr) as fn(cf_allocator_t, cf_string_t, cf_range_t, u64, cf_locale_t):cf_string_tokenizer_t
    return call(alloc, string_, range, options, locale)
}

anyptr g_CFStringTokenizerSetString = null

pub fn cf_string_tokenizer_set_string(cf_string_tokenizer_t tokenizer, cf_string_t string_, cf_range_t range) {
    objc.cached_symbol(&g_CFStringTokenizerSetString, LIBRARY, 'CFStringTokenizerSetString')
    var call = (&g_CFStringTokenizerSetString as anyptr) as fn(cf_string_tokenizer_t, cf_string_t, cf_range_t):void
    call(tokenizer, string_, range)
}

anyptr g_CFStringTokenizerGoToTokenAtIndex = null

pub fn cf_string_tokenizer_go_to_token_at_index(cf_string_tokenizer_t tokenizer, int index):cf_string_tokenizer_token_type_t {
    objc.cached_symbol(&g_CFStringTokenizerGoToTokenAtIndex, LIBRARY, 'CFStringTokenizerGoToTokenAtIndex')
    var call = (&g_CFStringTokenizerGoToTokenAtIndex as anyptr) as fn(cf_string_tokenizer_t, int):cf_string_tokenizer_token_type_t
    return call(tokenizer, index)
}

anyptr g_CFStringTokenizerAdvanceToNextToken = null

pub fn cf_string_tokenizer_advance_to_next_token(cf_string_tokenizer_t tokenizer):cf_string_tokenizer_token_type_t {
    objc.cached_symbol(&g_CFStringTokenizerAdvanceToNextToken, LIBRARY, 'CFStringTokenizerAdvanceToNextToken')
    var call = (&g_CFStringTokenizerAdvanceToNextToken as anyptr) as fn(cf_string_tokenizer_t):cf_string_tokenizer_token_type_t
    return call(tokenizer)
}

anyptr g_CFStringTokenizerGetCurrentTokenRange = null

pub fn cf_string_tokenizer_get_current_token_range(cf_string_tokenizer_t tokenizer):cf_range_t {
    objc.cached_symbol(&g_CFStringTokenizerGetCurrentTokenRange, LIBRARY, 'CFStringTokenizerGetCurrentTokenRange')
    var call = (&g_CFStringTokenizerGetCurrentTokenRange as anyptr) as fn(cf_string_tokenizer_t):cf_range_t
    return call(tokenizer)
}

anyptr g_CFStringTokenizerCopyCurrentTokenAttribute = null

pub fn cf_string_tokenizer_copy_current_token_attribute(cf_string_tokenizer_t tokenizer, u64 attribute):anyptr {
    objc.cached_symbol(&g_CFStringTokenizerCopyCurrentTokenAttribute, LIBRARY, 'CFStringTokenizerCopyCurrentTokenAttribute')
    var call = (&g_CFStringTokenizerCopyCurrentTokenAttribute as anyptr) as fn(cf_string_tokenizer_t, u64):anyptr
    return call(tokenizer, attribute)
}

anyptr g_CFStringTokenizerGetCurrentSubTokens = null

pub fn cf_string_tokenizer_get_current_sub_tokens(cf_string_tokenizer_t tokenizer, ptr<cf_range_t> ranges, int max_range_length, cf_mutable_array_t derived_sub_tokens):int {
    objc.cached_symbol(&g_CFStringTokenizerGetCurrentSubTokens, LIBRARY, 'CFStringTokenizerGetCurrentSubTokens')
    var call = (&g_CFStringTokenizerGetCurrentSubTokens as anyptr) as fn(cf_string_tokenizer_t, ptr<cf_range_t>, int, cf_mutable_array_t):int
    return call(tokenizer, ranges, max_range_length, derived_sub_tokens)
}

anyptr g_CFFileDescriptorGetTypeID = null

pub fn cf_file_descriptor_get_type_id():u64 {
    objc.cached_symbol(&g_CFFileDescriptorGetTypeID, LIBRARY, 'CFFileDescriptorGetTypeID')
    var call = (&g_CFFileDescriptorGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFFileDescriptorCreate = null

pub fn cf_file_descriptor_create(cf_allocator_t allocator, i32 fd, bool close_on_invalidate, anyptr callout, ptr<cf_file_descriptor_context_t> context):cf_file_descriptor_t {
    objc.cached_symbol(&g_CFFileDescriptorCreate, LIBRARY, 'CFFileDescriptorCreate')
    var call = (&g_CFFileDescriptorCreate as anyptr) as fn(cf_allocator_t, i32, bool, anyptr, ptr<cf_file_descriptor_context_t>):cf_file_descriptor_t
    return call(allocator, fd, close_on_invalidate, callout, context)
}

anyptr g_CFFileDescriptorGetNativeDescriptor = null

pub fn cf_file_descriptor_get_native_descriptor(cf_file_descriptor_t f):i32 {
    objc.cached_symbol(&g_CFFileDescriptorGetNativeDescriptor, LIBRARY, 'CFFileDescriptorGetNativeDescriptor')
    var call = (&g_CFFileDescriptorGetNativeDescriptor as anyptr) as fn(cf_file_descriptor_t):i32
    return call(f)
}

anyptr g_CFFileDescriptorGetContext = null

pub fn cf_file_descriptor_get_context(cf_file_descriptor_t f, ptr<cf_file_descriptor_context_t> context) {
    objc.cached_symbol(&g_CFFileDescriptorGetContext, LIBRARY, 'CFFileDescriptorGetContext')
    var call = (&g_CFFileDescriptorGetContext as anyptr) as fn(cf_file_descriptor_t, ptr<cf_file_descriptor_context_t>):void
    call(f, context)
}

anyptr g_CFFileDescriptorEnableCallBacks = null

pub fn cf_file_descriptor_enable_call_backs(cf_file_descriptor_t f, u64 call_back_types) {
    objc.cached_symbol(&g_CFFileDescriptorEnableCallBacks, LIBRARY, 'CFFileDescriptorEnableCallBacks')
    var call = (&g_CFFileDescriptorEnableCallBacks as anyptr) as fn(cf_file_descriptor_t, u64):void
    call(f, call_back_types)
}

anyptr g_CFFileDescriptorDisableCallBacks = null

pub fn cf_file_descriptor_disable_call_backs(cf_file_descriptor_t f, u64 call_back_types) {
    objc.cached_symbol(&g_CFFileDescriptorDisableCallBacks, LIBRARY, 'CFFileDescriptorDisableCallBacks')
    var call = (&g_CFFileDescriptorDisableCallBacks as anyptr) as fn(cf_file_descriptor_t, u64):void
    call(f, call_back_types)
}

anyptr g_CFFileDescriptorInvalidate = null

pub fn cf_file_descriptor_invalidate(cf_file_descriptor_t f) {
    objc.cached_symbol(&g_CFFileDescriptorInvalidate, LIBRARY, 'CFFileDescriptorInvalidate')
    var call = (&g_CFFileDescriptorInvalidate as anyptr) as fn(cf_file_descriptor_t):void
    call(f)
}

anyptr g_CFFileDescriptorIsValid = null

pub fn cf_file_descriptor_is_valid(cf_file_descriptor_t f):bool {
    objc.cached_symbol(&g_CFFileDescriptorIsValid, LIBRARY, 'CFFileDescriptorIsValid')
    var call = (&g_CFFileDescriptorIsValid as anyptr) as fn(cf_file_descriptor_t):bool
    return call(f)
}

anyptr g_CFFileDescriptorCreateRunLoopSource = null

pub fn cf_file_descriptor_create_run_loop_source(cf_allocator_t allocator, cf_file_descriptor_t f, int order):cf_run_loop_source_t {
    objc.cached_symbol(&g_CFFileDescriptorCreateRunLoopSource, LIBRARY, 'CFFileDescriptorCreateRunLoopSource')
    var call = (&g_CFFileDescriptorCreateRunLoopSource as anyptr) as fn(cf_allocator_t, cf_file_descriptor_t, int):cf_run_loop_source_t
    return call(allocator, f, order)
}

anyptr g_CFUserNotificationGetTypeID = null

pub fn cf_user_notification_get_type_id():u64 {
    objc.cached_symbol(&g_CFUserNotificationGetTypeID, LIBRARY, 'CFUserNotificationGetTypeID')
    var call = (&g_CFUserNotificationGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CFUserNotificationCreate = null

pub fn cf_user_notification_create(cf_allocator_t allocator, f64 timeout, u64 flags, ptr<i32> error, cf_dictionary_t dictionary):cf_user_notification_t {
    objc.cached_symbol(&g_CFUserNotificationCreate, LIBRARY, 'CFUserNotificationCreate')
    var call = (&g_CFUserNotificationCreate as anyptr) as fn(cf_allocator_t, f64, u64, ptr<i32>, cf_dictionary_t):cf_user_notification_t
    return call(allocator, timeout, flags, error, dictionary)
}

anyptr g_CFUserNotificationReceiveResponse = null

pub fn cf_user_notification_receive_response(cf_user_notification_t user_notification, f64 timeout, ptr<u64> response_flags):i32 {
    objc.cached_symbol(&g_CFUserNotificationReceiveResponse, LIBRARY, 'CFUserNotificationReceiveResponse')
    var call = (&g_CFUserNotificationReceiveResponse as anyptr) as fn(cf_user_notification_t, f64, ptr<u64>):i32
    return call(user_notification, timeout, response_flags)
}

anyptr g_CFUserNotificationGetResponseValue = null

pub fn cf_user_notification_get_response_value(cf_user_notification_t user_notification, cf_string_t key, int idx):cf_string_t {
    objc.cached_symbol(&g_CFUserNotificationGetResponseValue, LIBRARY, 'CFUserNotificationGetResponseValue')
    var call = (&g_CFUserNotificationGetResponseValue as anyptr) as fn(cf_user_notification_t, cf_string_t, int):cf_string_t
    return call(user_notification, key, idx)
}

anyptr g_CFUserNotificationGetResponseDictionary = null

pub fn cf_user_notification_get_response_dictionary(cf_user_notification_t user_notification):cf_dictionary_t {
    objc.cached_symbol(&g_CFUserNotificationGetResponseDictionary, LIBRARY, 'CFUserNotificationGetResponseDictionary')
    var call = (&g_CFUserNotificationGetResponseDictionary as anyptr) as fn(cf_user_notification_t):cf_dictionary_t
    return call(user_notification)
}

anyptr g_CFUserNotificationUpdate = null

pub fn cf_user_notification_update(cf_user_notification_t user_notification, f64 timeout, u64 flags, cf_dictionary_t dictionary):i32 {
    objc.cached_symbol(&g_CFUserNotificationUpdate, LIBRARY, 'CFUserNotificationUpdate')
    var call = (&g_CFUserNotificationUpdate as anyptr) as fn(cf_user_notification_t, f64, u64, cf_dictionary_t):i32
    return call(user_notification, timeout, flags, dictionary)
}

anyptr g_CFUserNotificationCancel = null

pub fn cf_user_notification_cancel(cf_user_notification_t user_notification):i32 {
    objc.cached_symbol(&g_CFUserNotificationCancel, LIBRARY, 'CFUserNotificationCancel')
    var call = (&g_CFUserNotificationCancel as anyptr) as fn(cf_user_notification_t):i32
    return call(user_notification)
}

anyptr g_CFUserNotificationCreateRunLoopSource = null

pub fn cf_user_notification_create_run_loop_source(cf_allocator_t allocator, cf_user_notification_t user_notification, anyptr callout, int order):cf_run_loop_source_t {
    objc.cached_symbol(&g_CFUserNotificationCreateRunLoopSource, LIBRARY, 'CFUserNotificationCreateRunLoopSource')
    var call = (&g_CFUserNotificationCreateRunLoopSource as anyptr) as fn(cf_allocator_t, cf_user_notification_t, anyptr, int):cf_run_loop_source_t
    return call(allocator, user_notification, callout, order)
}

anyptr g_CFUserNotificationDisplayNotice = null

pub fn cf_user_notification_display_notice(f64 timeout, u64 flags, cf_url_t icon_url, cf_url_t sound_url, cf_url_t localization_url, cf_string_t alert_header, cf_string_t alert_message, cf_string_t default_button_title):i32 {
    objc.cached_symbol(&g_CFUserNotificationDisplayNotice, LIBRARY, 'CFUserNotificationDisplayNotice')
    var call = (&g_CFUserNotificationDisplayNotice as anyptr) as fn(f64, u64, cf_url_t, cf_url_t, cf_url_t, cf_string_t, cf_string_t, cf_string_t):i32
    return call(timeout, flags, icon_url, sound_url, localization_url, alert_header, alert_message, default_button_title)
}

anyptr g_CFUserNotificationDisplayAlert = null

pub fn cf_user_notification_display_alert(f64 timeout, u64 flags, cf_url_t icon_url, cf_url_t sound_url, cf_url_t localization_url, cf_string_t alert_header, cf_string_t alert_message, cf_string_t default_button_title, cf_string_t alternate_button_title, cf_string_t other_button_title, ptr<u64> response_flags):i32 {
    objc.cached_symbol(&g_CFUserNotificationDisplayAlert, LIBRARY, 'CFUserNotificationDisplayAlert')
    var call = (&g_CFUserNotificationDisplayAlert as anyptr) as fn(f64, u64, cf_url_t, cf_url_t, cf_url_t, cf_string_t, cf_string_t, cf_string_t, cf_string_t, cf_string_t, ptr<u64>):i32
    return call(timeout, flags, icon_url, sound_url, localization_url, alert_header, alert_message, default_button_title, alternate_button_title, other_button_title, response_flags)
}

anyptr g_kCFUserNotificationIconURLKey = null

pub fn cf_user_notification_icon_url_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationIconURLKey, LIBRARY, 'kCFUserNotificationIconURLKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationSoundURLKey = null

pub fn cf_user_notification_sound_url_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationSoundURLKey, LIBRARY, 'kCFUserNotificationSoundURLKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationLocalizationURLKey = null

pub fn cf_user_notification_localization_url_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationLocalizationURLKey, LIBRARY, 'kCFUserNotificationLocalizationURLKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationAlertHeaderKey = null

pub fn cf_user_notification_alert_header_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationAlertHeaderKey, LIBRARY, 'kCFUserNotificationAlertHeaderKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationAlertMessageKey = null

pub fn cf_user_notification_alert_message_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationAlertMessageKey, LIBRARY, 'kCFUserNotificationAlertMessageKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationDefaultButtonTitleKey = null

pub fn cf_user_notification_default_button_title_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationDefaultButtonTitleKey, LIBRARY, 'kCFUserNotificationDefaultButtonTitleKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationAlternateButtonTitleKey = null

pub fn cf_user_notification_alternate_button_title_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationAlternateButtonTitleKey, LIBRARY, 'kCFUserNotificationAlternateButtonTitleKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationOtherButtonTitleKey = null

pub fn cf_user_notification_other_button_title_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationOtherButtonTitleKey, LIBRARY, 'kCFUserNotificationOtherButtonTitleKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationProgressIndicatorValueKey = null

pub fn cf_user_notification_progress_indicator_value_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationProgressIndicatorValueKey, LIBRARY, 'kCFUserNotificationProgressIndicatorValueKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationPopUpTitlesKey = null

pub fn cf_user_notification_pop_up_titles_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationPopUpTitlesKey, LIBRARY, 'kCFUserNotificationPopUpTitlesKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationTextFieldTitlesKey = null

pub fn cf_user_notification_text_field_titles_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationTextFieldTitlesKey, LIBRARY, 'kCFUserNotificationTextFieldTitlesKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationCheckBoxTitlesKey = null

pub fn cf_user_notification_check_box_titles_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationCheckBoxTitlesKey, LIBRARY, 'kCFUserNotificationCheckBoxTitlesKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationTextFieldValuesKey = null

pub fn cf_user_notification_text_field_values_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationTextFieldValuesKey, LIBRARY, 'kCFUserNotificationTextFieldValuesKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationPopUpSelectionKey = null

pub fn cf_user_notification_pop_up_selection_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationPopUpSelectionKey, LIBRARY, 'kCFUserNotificationPopUpSelectionKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationAlertTopMostKey = null

pub fn cf_user_notification_alert_top_most_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationAlertTopMostKey, LIBRARY, 'kCFUserNotificationAlertTopMostKey') as ptr<cf_string_t>)
}

anyptr g_kCFUserNotificationKeyboardTypesKey = null

pub fn cf_user_notification_keyboard_types_key():cf_string_t {
    return *(objc.cached_symbol(&g_kCFUserNotificationKeyboardTypesKey, LIBRARY, 'kCFUserNotificationKeyboardTypesKey') as ptr<cf_string_t>)
}

anyptr g_CFXMLCreateStringByEscapingEntities = null

pub fn cf_xml_create_string_by_escaping_entities(cf_allocator_t allocator, cf_string_t string_, cf_dictionary_t entities_dictionary):cf_string_t {
    objc.cached_symbol(&g_CFXMLCreateStringByEscapingEntities, LIBRARY, 'CFXMLCreateStringByEscapingEntities')
    var call = (&g_CFXMLCreateStringByEscapingEntities as anyptr) as fn(cf_allocator_t, cf_string_t, cf_dictionary_t):cf_string_t
    return call(allocator, string_, entities_dictionary)
}

anyptr g_CFXMLCreateStringByUnescapingEntities = null

pub fn cf_xml_create_string_by_unescaping_entities(cf_allocator_t allocator, cf_string_t string_, cf_dictionary_t entities_dictionary):cf_string_t {
    objc.cached_symbol(&g_CFXMLCreateStringByUnescapingEntities, LIBRARY, 'CFXMLCreateStringByUnescapingEntities')
    var call = (&g_CFXMLCreateStringByUnescapingEntities as anyptr) as fn(cf_allocator_t, cf_string_t, cf_dictionary_t):cf_string_t
    return call(allocator, string_, entities_dictionary)
}

anyptr g_kCFXMLTreeErrorDescription = null

pub fn cf_xml_tree_error_description():cf_string_t {
    return *(objc.cached_symbol(&g_kCFXMLTreeErrorDescription, LIBRARY, 'kCFXMLTreeErrorDescription') as ptr<cf_string_t>)
}

anyptr g_kCFXMLTreeErrorLineNumber = null

pub fn cf_xml_tree_error_line_number():cf_string_t {
    return *(objc.cached_symbol(&g_kCFXMLTreeErrorLineNumber, LIBRARY, 'kCFXMLTreeErrorLineNumber') as ptr<cf_string_t>)
}

anyptr g_kCFXMLTreeErrorLocation = null

pub fn cf_xml_tree_error_location():cf_string_t {
    return *(objc.cached_symbol(&g_kCFXMLTreeErrorLocation, LIBRARY, 'kCFXMLTreeErrorLocation') as ptr<cf_string_t>)
}

anyptr g_kCFXMLTreeErrorStatusCode = null

pub fn cf_xml_tree_error_status_code():cf_string_t {
    return *(objc.cached_symbol(&g_kCFXMLTreeErrorStatusCode, LIBRARY, 'kCFXMLTreeErrorStatusCode') as ptr<cf_string_t>)
}
