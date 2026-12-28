mod core_graphics
import libc
import objc
import objc.core_foundation

// Written by tools/gen.py from the headers of CoreGraphics. Do not edit.

const LIBRARY = '/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics'

// --- types

pub type cg_color_t = anyptr
pub type cg_path_t = anyptr
pub type cg_context_t = anyptr
pub type cg_color_space_t = anyptr
pub type cg_event_t = anyptr
pub type cg_image_t = anyptr
pub type io_surface_t = anyptr
pub type cg_data_provider_t = anyptr
pub type cg_data_provider_sequential_callbacks_t = struct {
    u32 version
    anyptr get_bytes
    anyptr skip_forward
    anyptr rewind
    anyptr release_info
}
pub type cg_data_provider_direct_callbacks_t = struct {
    u32 version
    anyptr get_byte_pointer
    anyptr release_byte_pointer
    anyptr get_bytes_at_position
    anyptr release_info
}
pub type cg_color_rendering_intent_t = i32
pub type cg_color_space_model_t = i32
pub type color_sync_profile_t = anyptr
pub type cg_pattern_t = anyptr
pub type cg_pattern_tiling_t = i32
pub type cg_pattern_callbacks_t = struct {
    u32 version
    anyptr draw_pattern
    anyptr release_info
}
pub type cg_font_t = anyptr
pub type cg_font_post_script_format_t = i32
pub type cg_glyph_deprecated_enum_t = i32
pub type cg_gradient_t = anyptr
pub type cg_gradient_drawing_options_t = u32
pub type cg_image_alpha_info_t = u32
pub type cg_image_component_info_t = u32
pub type cg_image_byte_order_info_t = u32
pub type cg_image_pixel_format_info_t = u32
pub type cg_bitmap_info_t = u32
pub type cg_mutable_path_t = anyptr
pub type cg_line_join_t = i32
pub type cg_line_cap_t = i32
pub type cg_path_element_type_t = i32
pub type cg_path_element_t = struct {
    cg_path_element_type_t type_
    ptr<objc.point_t> points
}
pub type cg_pdf_document_t = anyptr
pub type cg_pdf_page_t = anyptr
pub type cg_pdf_dictionary_t = anyptr
pub type cg_pdf_array_t = anyptr
pub type cg_pdf_object_t = anyptr
pub type cg_pdf_object_type_t = i32
pub type cg_pdf_stream_t = anyptr
pub type cg_pdf_data_format_t = i32
pub type cg_pdf_string_t = anyptr
pub type cg_pdf_box_t = i32
pub type cg_pdf_access_permissions_t = u32
pub type cg_shading_t = anyptr
pub type cg_function_t = anyptr
pub type cg_function_callbacks_t = struct {
    u32 version
    anyptr evaluate
    anyptr release_info
}
pub type cg_tone_mapping_t = u32
pub type cg_content_tone_mapping_info_t = struct {
    cg_tone_mapping_t method
    core_foundation.cf_dictionary_t options
}
pub type cg_path_drawing_mode_t = i32
pub type cg_text_drawing_mode_t = i32
pub type cg_text_encoding_t = i32
pub type cg_interpolation_quality_t = i32
pub type cg_blend_mode_t = i32
pub type cg_rendering_buffer_provider_t = anyptr
pub type cg_color_model_t = u32
pub type cg_component_t = u32
pub type cg_content_info_t = struct {
    cg_component_t deepest_image_component
    cg_color_model_t content_color_models
    bool has_wide_gamut
    bool has_transparency
    f32 largest_content_headroom
}
pub type cg_bitmap_layout_t = u32
pub type cg_bitmap_parameters_t = struct {
    u64 width
    u64 height
    u64 bytes_per_pixel
    u64 aligned_bytes_per_row
    cg_component_t component
    cg_bitmap_layout_t layout
    cg_image_pixel_format_info_t format
    cg_color_space_t color_space
    bool has_premultiplied_alpha
    int byte_order
    f32 edr_target_headroom
}
pub type cg_color_conversion_info_t = anyptr
pub type cg_color_conversion_info_transform_type_t = u32
pub type cg_color_buffer_format_t = struct {
    u32 version
    cg_bitmap_info_t bitmap_info
    u64 bits_per_component
    u64 bits_per_pixel
    u64 bytes_per_row
}
pub type cg_color_data_format_t = struct {
    u32 version
    anyptr colorspace_info
    cg_bitmap_info_t bitmap_info
    u64 bits_per_component
    u64 bytes_per_row
    cg_color_rendering_intent_t intent
    ptr<f64> decode
}
pub type cg_data_consumer_t = anyptr
pub type cg_data_consumer_callbacks_t = struct {
    anyptr put_bytes
    anyptr release_consumer
}
pub type cg_error_t = i32
pub type cg_layer_t = anyptr
pub type cg_pdf_content_stream_t = anyptr
pub type cg_pdf_marked_content_item_t = anyptr
pub type cg_pdf_structure_element_t = anyptr
pub type cg_pdf_tag_type_t = i32
pub type cg_pdf_tag_property_t = anyptr
pub type cg_pdf_operator_table_t = anyptr
pub type cg_pdf_scanner_t = anyptr
pub type cg_window_sharing_type_t = u32
pub type cg_window_backing_type_t = u32
pub type cg_window_list_option_t = u32
pub type cg_window_image_option_t = u32
pub type cg_window_level_key_t = i32
pub type cg_display_mode_t = anyptr
pub type cg_capture_options_t = u32
pub type cg_display_err_t = i32
pub type cg_device_color_t = struct {
    f32 red
    f32 green
    f32 blue
}
pub type cg_display_config_t = anyptr
pub type cg_configure_option_t = u32
pub type cg_display_change_summary_flags_t = u32
pub type cg_display_stream_t = anyptr
pub type cg_display_stream_update_t = anyptr
pub type cg_display_stream_update_rect_type_t = i32
pub type cg_display_stream_frame_status_t = i32
pub type cg_event_err_t = i32
pub type cg_screen_update_operation_t = u32
pub type cg_screen_update_move_delta_t = struct {
    i32 d_x
    i32 d_y
}
pub type cg_event_filter_mask_t = u32
pub type cg_event_suppression_state_t = u32
pub type cg_mouse_button_t = u32
pub type cg_scroll_event_unit_t = u32
pub type cg_momentum_scroll_phase_t = u32
pub type cg_scroll_phase_t = u32
pub type cg_gesture_phase_t = u32
pub type cg_event_flags_t = u64
pub type cg_event_type_t = u32
pub type cg_event_field_t = u32
pub type cg_event_mouse_subtype_t = u32
pub type cg_event_tap_location_t = u32
pub type cg_event_tap_placement_t = u32
pub type cg_event_tap_options_t = u32
pub type cg_event_tap_proxy_t = anyptr
pub type cg_event_tap_information_t = struct {
    u32 event_tap_id
    cg_event_tap_location_t tap_point
    cg_event_tap_options_t options
    u64 events_of_interest
    i32 tapping_process
    i32 process_being_tapped
    bool enabled
    f32 min_usec_latency
    f32 avg_usec_latency
    f32 max_usec_latency
}
pub type cg_event_source_t = anyptr
pub type cg_event_source_state_id_t = i32
pub type cg_ps_converter_t = anyptr
pub type cg_ps_converter_callbacks_t = struct {
    u32 version
    anyptr begin_document
    anyptr end_document
    anyptr begin_page
    anyptr end_page
    anyptr note_progress
    anyptr note_message
    anyptr release_info
}

// --- constants

pub const CG_RENDERING_INTENT_DEFAULT = 0
pub const CG_RENDERING_INTENT_ABSOLUTE_COLORIMETRIC = 1
pub const CG_RENDERING_INTENT_RELATIVE_COLORIMETRIC = 2
pub const CG_RENDERING_INTENT_PERCEPTUAL = 3
pub const CG_RENDERING_INTENT_SATURATION = 4
pub const CG_COLOR_SPACE_MODEL_UNKNOWN = -1
pub const CG_COLOR_SPACE_MODEL_MONOCHROME = 0
pub const CG_COLOR_SPACE_MODEL_RGB = 1
pub const CG_COLOR_SPACE_MODEL_CMYK = 2
pub const CG_COLOR_SPACE_MODEL_LAB = 3
pub const CG_COLOR_SPACE_MODEL_DEVICE_N = 4
pub const CG_COLOR_SPACE_MODEL_INDEXED = 5
pub const CG_COLOR_SPACE_MODEL_PATTERN = 6
pub const CG_COLOR_SPACE_MODEL_XYZ = 7
pub const CG_PATTERN_TILING_NO_DISTORTION = 0
pub const CG_PATTERN_TILING_CONSTANT_SPACING_MINIMAL_DISTORTION = 1
pub const CG_PATTERN_TILING_CONSTANT_SPACING = 2
pub const CG_FONT_POST_SCRIPT_FORMAT_TYPE1 = 1
pub const CG_FONT_POST_SCRIPT_FORMAT_TYPE3 = 3
pub const CG_FONT_POST_SCRIPT_FORMAT_TYPE42 = 42
pub const CG_FONT_INDEX_MAX = 65534
pub const CG_FONT_INDEX_INVALID = 65535
pub const CG_GLYPH_MAX = 65534
pub const CG_GRADIENT_DRAWS_BEFORE_START_LOCATION = 1
pub const CG_GRADIENT_DRAWS_AFTER_END_LOCATION = 2
pub const CG_IMAGE_ALPHA_NONE = 0
pub const CG_IMAGE_ALPHA_PREMULTIPLIED_LAST = 1
pub const CG_IMAGE_ALPHA_PREMULTIPLIED_FIRST = 2
pub const CG_IMAGE_ALPHA_LAST = 3
pub const CG_IMAGE_ALPHA_FIRST = 4
pub const CG_IMAGE_ALPHA_NONE_SKIP_LAST = 5
pub const CG_IMAGE_ALPHA_NONE_SKIP_FIRST = 6
pub const CG_IMAGE_ALPHA_ONLY = 7
pub const CG_IMAGE_COMPONENT_INTEGER = 0
pub const CG_IMAGE_COMPONENT_FLOAT = 256
pub const CG_IMAGE_BYTE_ORDER_MASK = 28672
pub const CG_IMAGE_BYTE_ORDER_DEFAULT = 0
pub const CG_IMAGE_BYTE_ORDER16_LITTLE = 4096
pub const CG_IMAGE_BYTE_ORDER32_LITTLE = 8192
pub const CG_IMAGE_BYTE_ORDER16_BIG = 12288
pub const CG_IMAGE_BYTE_ORDER32_BIG = 16384
pub const CG_IMAGE_BYTE_ORDER16_HOST = 4096
pub const CG_IMAGE_BYTE_ORDER32_HOST = 8192
pub const CG_IMAGE_PIXEL_FORMAT_MASK = 983040
pub const CG_IMAGE_PIXEL_FORMAT_PACKED = 0
pub const CG_IMAGE_PIXEL_FORMAT_RGB555 = 65536
pub const CG_IMAGE_PIXEL_FORMAT_RGB565 = 131072
pub const CG_IMAGE_PIXEL_FORMAT_RGB101010 = 196608
pub const CG_IMAGE_PIXEL_FORMAT_RGBCIF10 = 262144
pub const CG_BITMAP_ALPHA_INFO_MASK = 31
pub const CG_BITMAP_COMPONENT_INFO_MASK = 3840
pub const CG_BITMAP_BYTE_ORDER_INFO_MASK = 28672
pub const CG_BITMAP_PIXEL_FORMAT_INFO_MASK = 983040
pub const CG_BITMAP_FLOAT_INFO_MASK = 3840
pub const CG_BITMAP_BYTE_ORDER_MASK = 28672
pub const CG_BITMAP_FLOAT_COMPONENTS = 256
pub const CG_BITMAP_BYTE_ORDER_DEFAULT = 0
pub const CG_BITMAP_BYTE_ORDER16_LITTLE = 4096
pub const CG_BITMAP_BYTE_ORDER32_LITTLE = 8192
pub const CG_BITMAP_BYTE_ORDER16_BIG = 12288
pub const CG_BITMAP_BYTE_ORDER32_BIG = 16384
pub const CG_BITMAP_BYTE_ORDER16_HOST = 4096
pub const CG_BITMAP_BYTE_ORDER32_HOST = 8192
pub const CG_LINE_JOIN_MITER = 0
pub const CG_LINE_JOIN_ROUND = 1
pub const CG_LINE_JOIN_BEVEL = 2
pub const CG_LINE_CAP_BUTT = 0
pub const CG_LINE_CAP_ROUND = 1
pub const CG_LINE_CAP_SQUARE = 2
pub const CG_PATH_ELEMENT_MOVE_TO_POINT = 0
pub const CG_PATH_ELEMENT_ADD_LINE_TO_POINT = 1
pub const CG_PATH_ELEMENT_ADD_QUAD_CURVE_TO_POINT = 2
pub const CG_PATH_ELEMENT_ADD_CURVE_TO_POINT = 3
pub const CG_PATH_ELEMENT_CLOSE_SUBPATH = 4
pub const CG_PDF_OBJECT_TYPE_NULL = 1
pub const CG_PDF_OBJECT_TYPE_BOOLEAN = 2
pub const CG_PDF_OBJECT_TYPE_INTEGER = 3
pub const CG_PDF_OBJECT_TYPE_REAL = 4
pub const CG_PDF_OBJECT_TYPE_NAME = 5
pub const CG_PDF_OBJECT_TYPE_STRING = 6
pub const CG_PDF_OBJECT_TYPE_ARRAY = 7
pub const CG_PDF_OBJECT_TYPE_DICTIONARY = 8
pub const CG_PDF_OBJECT_TYPE_STREAM = 9
pub const CG_PDF_DATA_FORMAT_RAW = 0
pub const CG_PDF_DATA_FORMAT_JPEG_ENCODED = 1
pub const CG_PDF_DATA_FORMAT_JPEG2000 = 2
pub const CG_PDF_MEDIA_BOX = 0
pub const CG_PDF_CROP_BOX = 1
pub const CG_PDF_BLEED_BOX = 2
pub const CG_PDF_TRIM_BOX = 3
pub const CG_PDF_ART_BOX = 4
pub const CG_PDF_ALLOWS_LOW_QUALITY_PRINTING = 1
pub const CG_PDF_ALLOWS_HIGH_QUALITY_PRINTING = 2
pub const CG_PDF_ALLOWS_DOCUMENT_CHANGES = 4
pub const CG_PDF_ALLOWS_DOCUMENT_ASSEMBLY = 8
pub const CG_PDF_ALLOWS_CONTENT_COPYING = 16
pub const CG_PDF_ALLOWS_CONTENT_ACCESSIBILITY = 32
pub const CG_PDF_ALLOWS_COMMENTING = 64
pub const CG_PDF_ALLOWS_FORM_FIELD_ENTRY = 128
pub const CG_TONE_MAPPING_DEFAULT = 0
pub const CG_TONE_MAPPING_IMAGE_SPECIFIC_LUMA_SCALING = 1
pub const CG_TONE_MAPPING_HEADROOM_ADAPTIVE_GAIN_CURVE = 6
pub const CG_TONE_MAPPING_REFERENCE_WHITE_BASED = 2
pub const CG_TONE_MAPPING_ITU_RECOMMENDED = 3
pub const CG_TONE_MAPPING_EXR_GAMMA = 4
pub const CG_TONE_MAPPING_NONE = 5
pub const CG_PATH_FILL = 0
pub const CG_PATH_EO_FILL = 1
pub const CG_PATH_STROKE = 2
pub const CG_PATH_FILL_STROKE = 3
pub const CG_PATH_EO_FILL_STROKE = 4
pub const CG_TEXT_FILL = 0
pub const CG_TEXT_STROKE = 1
pub const CG_TEXT_FILL_STROKE = 2
pub const CG_TEXT_INVISIBLE = 3
pub const CG_TEXT_FILL_CLIP = 4
pub const CG_TEXT_STROKE_CLIP = 5
pub const CG_TEXT_FILL_STROKE_CLIP = 6
pub const CG_TEXT_CLIP = 7
pub const CG_INTERPOLATION_DEFAULT = 0
pub const CG_INTERPOLATION_NONE = 1
pub const CG_INTERPOLATION_LOW = 2
pub const CG_INTERPOLATION_MEDIUM = 4
pub const CG_INTERPOLATION_HIGH = 3
pub const CG_BLEND_MODE_NORMAL = 0
pub const CG_BLEND_MODE_MULTIPLY = 1
pub const CG_BLEND_MODE_SCREEN = 2
pub const CG_BLEND_MODE_OVERLAY = 3
pub const CG_BLEND_MODE_DARKEN = 4
pub const CG_BLEND_MODE_LIGHTEN = 5
pub const CG_BLEND_MODE_COLOR_DODGE = 6
pub const CG_BLEND_MODE_COLOR_BURN = 7
pub const CG_BLEND_MODE_SOFT_LIGHT = 8
pub const CG_BLEND_MODE_HARD_LIGHT = 9
pub const CG_BLEND_MODE_DIFFERENCE = 10
pub const CG_BLEND_MODE_EXCLUSION = 11
pub const CG_BLEND_MODE_HUE = 12
pub const CG_BLEND_MODE_SATURATION = 13
pub const CG_BLEND_MODE_COLOR = 14
pub const CG_BLEND_MODE_LUMINOSITY = 15
pub const CG_BLEND_MODE_CLEAR = 16
pub const CG_BLEND_MODE_COPY = 17
pub const CG_BLEND_MODE_SOURCE_IN = 18
pub const CG_BLEND_MODE_SOURCE_OUT = 19
pub const CG_BLEND_MODE_SOURCE_ATOP = 20
pub const CG_BLEND_MODE_DESTINATION_OVER = 21
pub const CG_BLEND_MODE_DESTINATION_IN = 22
pub const CG_BLEND_MODE_DESTINATION_OUT = 23
pub const CG_BLEND_MODE_DESTINATION_ATOP = 24
pub const CG_BLEND_MODE_XOR = 25
pub const CG_BLEND_MODE_PLUS_DARKER = 26
pub const CG_BLEND_MODE_PLUS_LIGHTER = 27
pub const CG_COLOR_MODEL_NO_COLORANT = 0
pub const CG_COLOR_MODEL_GRAY = 1
pub const CG_COLOR_MODEL_RGB = 2
pub const CG_COLOR_MODEL_CMYK = 4
pub const CG_COLOR_MODEL_LAB = 8
pub const CG_COLOR_MODEL_DEVICE_N = 16
pub const CG_COMPONENT_UNKNOWN = 0
pub const CG_COMPONENT_INTEGER8_BIT = 1
pub const CG_COMPONENT_INTEGER10_BIT = 6
pub const CG_COMPONENT_INTEGER16_BIT = 2
pub const CG_COMPONENT_INTEGER32_BIT = 3
pub const CG_COMPONENT_FLOAT16_BIT = 5
pub const CG_COMPONENT_FLOAT32_BIT = 4
pub const CG_BITMAP_LAYOUT_ALPHA_ONLY = 0
pub const CG_BITMAP_LAYOUT_GRAY = 1
pub const CG_BITMAP_LAYOUT_GRAY_ALPHA = 2
pub const CG_BITMAP_LAYOUT_RGBA = 3
pub const CG_BITMAP_LAYOUT_ARGB = 4
pub const CG_BITMAP_LAYOUT_RGBX = 5
pub const CG_BITMAP_LAYOUT_XRGB = 6
pub const CG_BITMAP_LAYOUT_BGRA = 7
pub const CG_BITMAP_LAYOUT_BGRX = 8
pub const CG_BITMAP_LAYOUT_ABGR = 9
pub const CG_BITMAP_LAYOUT_XBGR = 10
pub const CG_BITMAP_LAYOUT_CMYK = 11
pub const CG_COLOR_CONVERSION_TRANSFORM_FROM_SPACE = 0
pub const CG_COLOR_CONVERSION_TRANSFORM_TO_SPACE = 1
pub const CG_COLOR_CONVERSION_TRANSFORM_APPLY_SPACE = 2
pub const CG_ERROR_SUCCESS = 0
pub const CG_ERROR_FAILURE = 1000
pub const CG_ERROR_ILLEGAL_ARGUMENT = 1001
pub const CG_ERROR_INVALID_CONNECTION = 1002
pub const CG_ERROR_INVALID_CONTEXT = 1003
pub const CG_ERROR_CANNOT_COMPLETE = 1004
pub const CG_ERROR_NOT_IMPLEMENTED = 1006
pub const CG_ERROR_RANGE_CHECK = 1007
pub const CG_ERROR_TYPE_CHECK = 1008
pub const CG_ERROR_INVALID_OPERATION = 1010
pub const CG_ERROR_NONE_AVAILABLE = 1011
pub const CG_PDF_TAG_TYPE_DOCUMENT = 100
pub const CG_PDF_TAG_TYPE_PART = 101
pub const CG_PDF_TAG_TYPE_ART = 102
pub const CG_PDF_TAG_TYPE_SECTION = 103
pub const CG_PDF_TAG_TYPE_DIV = 104
pub const CG_PDF_TAG_TYPE_BLOCK_QUOTE = 105
pub const CG_PDF_TAG_TYPE_CAPTION = 106
pub const CG_PDF_TAG_TYPE_TOC = 107
pub const CG_PDF_TAG_TYPE_TOCI = 108
pub const CG_PDF_TAG_TYPE_INDEX = 109
pub const CG_PDF_TAG_TYPE_NON_STRUCTURE = 110
pub const CG_PDF_TAG_TYPE_PRIVATE = 111
pub const CG_PDF_TAG_TYPE_PARAGRAPH = 200
pub const CG_PDF_TAG_TYPE_HEADER = 201
pub const CG_PDF_TAG_TYPE_HEADER1 = 202
pub const CG_PDF_TAG_TYPE_HEADER2 = 203
pub const CG_PDF_TAG_TYPE_HEADER3 = 204
pub const CG_PDF_TAG_TYPE_HEADER4 = 205
pub const CG_PDF_TAG_TYPE_HEADER5 = 206
pub const CG_PDF_TAG_TYPE_HEADER6 = 207
pub const CG_PDF_TAG_TYPE_LIST = 300
pub const CG_PDF_TAG_TYPE_LIST_ITEM = 301
pub const CG_PDF_TAG_TYPE_LABEL = 302
pub const CG_PDF_TAG_TYPE_LIST_BODY = 303
pub const CG_PDF_TAG_TYPE_TABLE = 400
pub const CG_PDF_TAG_TYPE_TABLE_ROW = 401
pub const CG_PDF_TAG_TYPE_TABLE_HEADER_CELL = 402
pub const CG_PDF_TAG_TYPE_TABLE_DATA_CELL = 403
pub const CG_PDF_TAG_TYPE_TABLE_HEADER = 404
pub const CG_PDF_TAG_TYPE_TABLE_BODY = 405
pub const CG_PDF_TAG_TYPE_TABLE_FOOTER = 406
pub const CG_PDF_TAG_TYPE_SPAN = 500
pub const CG_PDF_TAG_TYPE_QUOTE = 501
pub const CG_PDF_TAG_TYPE_NOTE = 502
pub const CG_PDF_TAG_TYPE_REFERENCE = 503
pub const CG_PDF_TAG_TYPE_BIBLIOGRAPHY = 504
pub const CG_PDF_TAG_TYPE_CODE = 505
pub const CG_PDF_TAG_TYPE_LINK = 506
pub const CG_PDF_TAG_TYPE_ANNOTATION = 507
pub const CG_PDF_TAG_TYPE_RUBY = 600
pub const CG_PDF_TAG_TYPE_RUBY_BASE_TEXT = 601
pub const CG_PDF_TAG_TYPE_RUBY_ANNOTATION_TEXT = 602
pub const CG_PDF_TAG_TYPE_RUBY_PUNCTUATION = 603
pub const CG_PDF_TAG_TYPE_WARICHU = 604
pub const CG_PDF_TAG_TYPE_WARICHU_TEXT = 605
pub const CG_PDF_TAG_TYPE_WARICHU_PUNCTIATION = 606
pub const CG_PDF_TAG_TYPE_FIGURE = 700
pub const CG_PDF_TAG_TYPE_FORMULA = 701
pub const CG_PDF_TAG_TYPE_FORM = 702
pub const CG_PDF_TAG_TYPE_OBJECT = 800
pub const CG_PDF_TAG_TYPE_ARTIFACT = 900
pub const CG_WINDOW_SHARING_NONE = 0
pub const CG_WINDOW_SHARING_READ_ONLY = 1
pub const CG_WINDOW_SHARING_READ_WRITE = 2
pub const CG_BACKING_STORE_RETAINED = 0
pub const CG_BACKING_STORE_NONRETAINED = 1
pub const CG_BACKING_STORE_BUFFERED = 2
pub const CG_WINDOW_LIST_OPTION_ALL = 0
pub const CG_WINDOW_LIST_OPTION_ON_SCREEN_ONLY = 1
pub const CG_WINDOW_LIST_OPTION_ON_SCREEN_ABOVE_WINDOW = 2
pub const CG_WINDOW_LIST_OPTION_ON_SCREEN_BELOW_WINDOW = 4
pub const CG_WINDOW_LIST_OPTION_INCLUDING_WINDOW = 8
pub const CG_WINDOW_LIST_EXCLUDE_DESKTOP_ELEMENTS = 16
pub const CG_WINDOW_IMAGE_DEFAULT = 0
pub const CG_WINDOW_IMAGE_BOUNDS_IGNORE_FRAMING = 1
pub const CG_WINDOW_IMAGE_SHOULD_BE_OPAQUE = 2
pub const CG_WINDOW_IMAGE_ONLY_SHADOWS = 4
pub const CG_WINDOW_IMAGE_BEST_RESOLUTION = 8
pub const CG_WINDOW_IMAGE_NOMINAL_RESOLUTION = 16
pub const CG_BASE_WINDOW_LEVEL_KEY = 0
pub const CG_MINIMUM_WINDOW_LEVEL_KEY = 1
pub const CG_DESKTOP_WINDOW_LEVEL_KEY = 2
pub const CG_BACKSTOP_MENU_LEVEL_KEY = 3
pub const CG_NORMAL_WINDOW_LEVEL_KEY = 4
pub const CG_FLOATING_WINDOW_LEVEL_KEY = 5
pub const CG_TORN_OFF_MENU_WINDOW_LEVEL_KEY = 6
pub const CG_DOCK_WINDOW_LEVEL_KEY = 7
pub const CG_MAIN_MENU_WINDOW_LEVEL_KEY = 8
pub const CG_STATUS_WINDOW_LEVEL_KEY = 9
pub const CG_MODAL_PANEL_WINDOW_LEVEL_KEY = 10
pub const CG_POP_UP_MENU_WINDOW_LEVEL_KEY = 11
pub const CG_DRAGGING_WINDOW_LEVEL_KEY = 12
pub const CG_SCREEN_SAVER_WINDOW_LEVEL_KEY = 13
pub const CG_MAXIMUM_WINDOW_LEVEL_KEY = 14
pub const CG_OVERLAY_WINDOW_LEVEL_KEY = 15
pub const CG_HELP_WINDOW_LEVEL_KEY = 16
pub const CG_UTILITY_WINDOW_LEVEL_KEY = 17
pub const CG_DESKTOP_ICON_WINDOW_LEVEL_KEY = 18
pub const CG_CURSOR_WINDOW_LEVEL_KEY = 19
pub const CG_ASSISTIVE_TECH_HIGH_WINDOW_LEVEL_KEY = 20
pub const CG_NUMBER_OF_WINDOW_LEVEL_KEYS = 21
pub const CG_CAPTURE_NO_OPTIONS = 0
pub const CG_CONFIGURE_FOR_APP_ONLY = 0
pub const CG_CONFIGURE_FOR_SESSION = 1
pub const CG_CONFIGURE_PERMANENTLY = 2
pub const CG_DISPLAY_BEGIN_CONFIGURATION_FLAG = 1
pub const CG_DISPLAY_MOVED_FLAG = 2
pub const CG_DISPLAY_SET_MAIN_FLAG = 4
pub const CG_DISPLAY_SET_MODE_FLAG = 8
pub const CG_DISPLAY_ADD_FLAG = 16
pub const CG_DISPLAY_REMOVE_FLAG = 32
pub const CG_DISPLAY_ENABLED_FLAG = 256
pub const CG_DISPLAY_DISABLED_FLAG = 512
pub const CG_DISPLAY_MIRROR_FLAG = 1024
pub const CG_DISPLAY_UN_MIRROR_FLAG = 2048
pub const CG_DISPLAY_DESKTOP_SHAPE_CHANGED_FLAG = 4096
pub const CG_DISPLAY_STREAM_UPDATE_REFRESHED_RECTS = 0
pub const CG_DISPLAY_STREAM_UPDATE_MOVED_RECTS = 1
pub const CG_DISPLAY_STREAM_UPDATE_DIRTY_RECTS = 2
pub const CG_DISPLAY_STREAM_UPDATE_REDUCED_DIRTY_RECTS = 3
pub const CG_DISPLAY_STREAM_FRAME_STATUS_FRAME_COMPLETE = 0
pub const CG_DISPLAY_STREAM_FRAME_STATUS_FRAME_IDLE = 1
pub const CG_DISPLAY_STREAM_FRAME_STATUS_FRAME_BLANK = 2
pub const CG_DISPLAY_STREAM_FRAME_STATUS_STOPPED = 3
pub const CG_SCREEN_UPDATE_OPERATION_REFRESH = 0
pub const CG_SCREEN_UPDATE_OPERATION_MOVE = 1
pub const CG_SCREEN_UPDATE_OPERATION_REDUCED_DIRTY_RECTANGLE_COUNT = -2147483648
pub const CG_EVENT_FILTER_MASK_PERMIT_LOCAL_MOUSE_EVENTS = 1
pub const CG_EVENT_FILTER_MASK_PERMIT_LOCAL_KEYBOARD_EVENTS = 2
pub const CG_EVENT_FILTER_MASK_PERMIT_SYSTEM_DEFINED_EVENTS = 4
pub const CG_EVENT_SUPPRESSION_STATE_SUPPRESSION_INTERVAL = 0
pub const CG_EVENT_SUPPRESSION_STATE_REMOTE_MOUSE_DRAG = 1
pub const CG_NUMBER_OF_EVENT_SUPPRESSION_STATES = 2
pub const CG_MOUSE_BUTTON_LEFT = 0
pub const CG_MOUSE_BUTTON_RIGHT = 1
pub const CG_MOUSE_BUTTON_CENTER = 2
pub const CG_SCROLL_EVENT_UNIT_PIXEL = 0
pub const CG_SCROLL_EVENT_UNIT_LINE = 1
pub const CG_MOMENTUM_SCROLL_PHASE_NONE = 0
pub const CG_MOMENTUM_SCROLL_PHASE_BEGIN = 1
pub const CG_MOMENTUM_SCROLL_PHASE_CONTINUE = 2
pub const CG_MOMENTUM_SCROLL_PHASE_END = 3
pub const CG_SCROLL_PHASE_BEGAN = 1
pub const CG_SCROLL_PHASE_CHANGED = 2
pub const CG_SCROLL_PHASE_ENDED = 4
pub const CG_SCROLL_PHASE_CANCELLED = 8
pub const CG_SCROLL_PHASE_MAY_BEGIN = 128
pub const CG_GESTURE_PHASE_NONE = 0
pub const CG_GESTURE_PHASE_BEGAN = 1
pub const CG_GESTURE_PHASE_CHANGED = 2
pub const CG_GESTURE_PHASE_ENDED = 4
pub const CG_GESTURE_PHASE_CANCELLED = 8
pub const CG_GESTURE_PHASE_MAY_BEGIN = 128
pub const CG_EVENT_FLAG_MASK_ALPHA_SHIFT = 65536
pub const CG_EVENT_FLAG_MASK_SHIFT = 131072
pub const CG_EVENT_FLAG_MASK_CONTROL = 262144
pub const CG_EVENT_FLAG_MASK_ALTERNATE = 524288
pub const CG_EVENT_FLAG_MASK_COMMAND = 1048576
pub const CG_EVENT_FLAG_MASK_HELP = 4194304
pub const CG_EVENT_FLAG_MASK_SECONDARY_FN = 8388608
pub const CG_EVENT_FLAG_MASK_NUMERIC_PAD = 2097152
pub const CG_EVENT_FLAG_MASK_NON_COALESCED = 256
pub const CG_EVENT_NULL = 0
pub const CG_EVENT_LEFT_MOUSE_DOWN = 1
pub const CG_EVENT_LEFT_MOUSE_UP = 2
pub const CG_EVENT_RIGHT_MOUSE_DOWN = 3
pub const CG_EVENT_RIGHT_MOUSE_UP = 4
pub const CG_EVENT_MOUSE_MOVED = 5
pub const CG_EVENT_LEFT_MOUSE_DRAGGED = 6
pub const CG_EVENT_RIGHT_MOUSE_DRAGGED = 7
pub const CG_EVENT_KEY_DOWN = 10
pub const CG_EVENT_KEY_UP = 11
pub const CG_EVENT_FLAGS_CHANGED = 12
pub const CG_EVENT_SCROLL_WHEEL = 22
pub const CG_EVENT_TABLET_POINTER = 23
pub const CG_EVENT_TABLET_PROXIMITY = 24
pub const CG_EVENT_OTHER_MOUSE_DOWN = 25
pub const CG_EVENT_OTHER_MOUSE_UP = 26
pub const CG_EVENT_OTHER_MOUSE_DRAGGED = 27
pub const CG_EVENT_TAP_DISABLED_BY_TIMEOUT = -2
pub const CG_EVENT_TAP_DISABLED_BY_USER_INPUT = -1
pub const CG_MOUSE_EVENT_NUMBER = 0
pub const CG_MOUSE_EVENT_CLICK_STATE = 1
pub const CG_MOUSE_EVENT_PRESSURE = 2
pub const CG_MOUSE_EVENT_BUTTON_NUMBER = 3
pub const CG_MOUSE_EVENT_DELTA_X = 4
pub const CG_MOUSE_EVENT_DELTA_Y = 5
pub const CG_MOUSE_EVENT_INSTANT_MOUSER = 6
pub const CG_MOUSE_EVENT_SUBTYPE = 7
pub const CG_KEYBOARD_EVENT_AUTOREPEAT = 8
pub const CG_KEYBOARD_EVENT_KEYCODE = 9
pub const CG_KEYBOARD_EVENT_KEYBOARD_TYPE = 10
pub const CG_SCROLL_WHEEL_EVENT_DELTA_AXIS1 = 11
pub const CG_SCROLL_WHEEL_EVENT_DELTA_AXIS2 = 12
pub const CG_SCROLL_WHEEL_EVENT_DELTA_AXIS3 = 13
pub const CG_SCROLL_WHEEL_EVENT_FIXED_PT_DELTA_AXIS1 = 93
pub const CG_SCROLL_WHEEL_EVENT_FIXED_PT_DELTA_AXIS2 = 94
pub const CG_SCROLL_WHEEL_EVENT_FIXED_PT_DELTA_AXIS3 = 95
pub const CG_SCROLL_WHEEL_EVENT_POINT_DELTA_AXIS1 = 96
pub const CG_SCROLL_WHEEL_EVENT_POINT_DELTA_AXIS2 = 97
pub const CG_SCROLL_WHEEL_EVENT_POINT_DELTA_AXIS3 = 98
pub const CG_SCROLL_WHEEL_EVENT_SCROLL_PHASE = 99
pub const CG_SCROLL_WHEEL_EVENT_SCROLL_COUNT = 100
pub const CG_SCROLL_WHEEL_EVENT_MOMENTUM_PHASE = 123
pub const CG_SCROLL_WHEEL_EVENT_INSTANT_MOUSER = 14
pub const CG_TABLET_EVENT_POINT_X = 15
pub const CG_TABLET_EVENT_POINT_Y = 16
pub const CG_TABLET_EVENT_POINT_Z = 17
pub const CG_TABLET_EVENT_POINT_BUTTONS = 18
pub const CG_TABLET_EVENT_POINT_PRESSURE = 19
pub const CG_TABLET_EVENT_TILT_X = 20
pub const CG_TABLET_EVENT_TILT_Y = 21
pub const CG_TABLET_EVENT_ROTATION = 22
pub const CG_TABLET_EVENT_TANGENTIAL_PRESSURE = 23
pub const CG_TABLET_EVENT_DEVICE_ID = 24
pub const CG_TABLET_EVENT_VENDOR1 = 25
pub const CG_TABLET_EVENT_VENDOR2 = 26
pub const CG_TABLET_EVENT_VENDOR3 = 27
pub const CG_TABLET_PROXIMITY_EVENT_VENDOR_ID = 28
pub const CG_TABLET_PROXIMITY_EVENT_TABLET_ID = 29
pub const CG_TABLET_PROXIMITY_EVENT_POINTER_ID = 30
pub const CG_TABLET_PROXIMITY_EVENT_DEVICE_ID = 31
pub const CG_TABLET_PROXIMITY_EVENT_SYSTEM_TABLET_ID = 32
pub const CG_TABLET_PROXIMITY_EVENT_VENDOR_POINTER_TYPE = 33
pub const CG_TABLET_PROXIMITY_EVENT_VENDOR_POINTER_SERIAL_NUMBER = 34
pub const CG_TABLET_PROXIMITY_EVENT_VENDOR_UNIQUE_ID = 35
pub const CG_TABLET_PROXIMITY_EVENT_CAPABILITY_MASK = 36
pub const CG_TABLET_PROXIMITY_EVENT_POINTER_TYPE = 37
pub const CG_TABLET_PROXIMITY_EVENT_ENTER_PROXIMITY = 38
pub const CG_EVENT_TARGET_PROCESS_SERIAL_NUMBER = 39
pub const CG_EVENT_TARGET_UNIX_PROCESS_ID = 40
pub const CG_EVENT_SOURCE_UNIX_PROCESS_ID = 41
pub const CG_EVENT_SOURCE_USER_DATA = 42
pub const CG_EVENT_SOURCE_USER_ID = 43
pub const CG_EVENT_SOURCE_GROUP_ID = 44
pub const CG_EVENT_SOURCE_STATE_ID = 45
pub const CG_SCROLL_WHEEL_EVENT_IS_CONTINUOUS = 88
pub const CG_MOUSE_EVENT_WINDOW_UNDER_MOUSE_POINTER = 91
pub const CG_MOUSE_EVENT_WINDOW_UNDER_MOUSE_POINTER_THAT_CAN_HANDLE_THIS_EVENT = 92
pub const CG_EVENT_UNACCELERATED_POINTER_MOVEMENT_X = 170
pub const CG_EVENT_UNACCELERATED_POINTER_MOVEMENT_Y = 171
pub const CG_SCROLL_WHEEL_EVENT_MOMENTUM_OPTION_PHASE = 173
pub const CG_SCROLL_WHEEL_EVENT_ACCELERATED_DELTA_AXIS1 = 176
pub const CG_SCROLL_WHEEL_EVENT_ACCELERATED_DELTA_AXIS2 = 175
pub const CG_SCROLL_WHEEL_EVENT_RAW_DELTA_AXIS1 = 178
pub const CG_SCROLL_WHEEL_EVENT_RAW_DELTA_AXIS2 = 177
pub const CG_EVENT_MOUSE_SUBTYPE_DEFAULT = 0
pub const CG_EVENT_MOUSE_SUBTYPE_TABLET_POINT = 1
pub const CG_EVENT_MOUSE_SUBTYPE_TABLET_PROXIMITY = 2
pub const CG_HID_EVENT_TAP = 0
pub const CG_SESSION_EVENT_TAP = 1
pub const CG_ANNOTATED_SESSION_EVENT_TAP = 2
pub const CG_HEAD_INSERT_EVENT_TAP = 0
pub const CG_TAIL_APPEND_EVENT_TAP = 1
pub const CG_EVENT_TAP_OPTION_DEFAULT = 0
pub const CG_EVENT_TAP_OPTION_LISTEN_ONLY = 1
pub const CG_EVENT_SOURCE_STATE_PRIVATE = -1
pub const CG_EVENT_SOURCE_STATE_COMBINED_SESSION_STATE = 0
pub const CG_EVENT_SOURCE_STATE_HID_SYSTEM_STATE = 1

// --- classes, protocols and functions

anyptr g_CGPointZero = null

pub fn cg_point_zero():objc.point_t {
    return *(objc.cached_symbol(&g_CGPointZero, LIBRARY, 'CGPointZero') as ptr<objc.point_t>)
}

anyptr g_CGSizeZero = null

pub fn cg_size_zero():objc.size_t {
    return *(objc.cached_symbol(&g_CGSizeZero, LIBRARY, 'CGSizeZero') as ptr<objc.size_t>)
}

anyptr g_CGRectZero = null

pub fn cg_rect_zero():objc.rect_t {
    return *(objc.cached_symbol(&g_CGRectZero, LIBRARY, 'CGRectZero') as ptr<objc.rect_t>)
}

anyptr g_CGRectNull = null

pub fn cg_rect_null():objc.rect_t {
    return *(objc.cached_symbol(&g_CGRectNull, LIBRARY, 'CGRectNull') as ptr<objc.rect_t>)
}

anyptr g_CGRectInfinite = null

pub fn cg_rect_infinite():objc.rect_t {
    return *(objc.cached_symbol(&g_CGRectInfinite, LIBRARY, 'CGRectInfinite') as ptr<objc.rect_t>)
}

anyptr g_CGRectGetMinX = null

pub fn cg_rect_get_min_x(objc.rect_t rect):f64 {
    objc.cached_symbol(&g_CGRectGetMinX, LIBRARY, 'CGRectGetMinX')
    var call = (&g_CGRectGetMinX as anyptr) as fn(objc.rect_t):f64
    return call(rect)
}

anyptr g_CGRectGetMidX = null

pub fn cg_rect_get_mid_x(objc.rect_t rect):f64 {
    objc.cached_symbol(&g_CGRectGetMidX, LIBRARY, 'CGRectGetMidX')
    var call = (&g_CGRectGetMidX as anyptr) as fn(objc.rect_t):f64
    return call(rect)
}

anyptr g_CGRectGetMaxX = null

pub fn cg_rect_get_max_x(objc.rect_t rect):f64 {
    objc.cached_symbol(&g_CGRectGetMaxX, LIBRARY, 'CGRectGetMaxX')
    var call = (&g_CGRectGetMaxX as anyptr) as fn(objc.rect_t):f64
    return call(rect)
}

anyptr g_CGRectGetMinY = null

pub fn cg_rect_get_min_y(objc.rect_t rect):f64 {
    objc.cached_symbol(&g_CGRectGetMinY, LIBRARY, 'CGRectGetMinY')
    var call = (&g_CGRectGetMinY as anyptr) as fn(objc.rect_t):f64
    return call(rect)
}

anyptr g_CGRectGetMidY = null

pub fn cg_rect_get_mid_y(objc.rect_t rect):f64 {
    objc.cached_symbol(&g_CGRectGetMidY, LIBRARY, 'CGRectGetMidY')
    var call = (&g_CGRectGetMidY as anyptr) as fn(objc.rect_t):f64
    return call(rect)
}

anyptr g_CGRectGetMaxY = null

pub fn cg_rect_get_max_y(objc.rect_t rect):f64 {
    objc.cached_symbol(&g_CGRectGetMaxY, LIBRARY, 'CGRectGetMaxY')
    var call = (&g_CGRectGetMaxY as anyptr) as fn(objc.rect_t):f64
    return call(rect)
}

anyptr g_CGRectGetWidth = null

pub fn cg_rect_get_width(objc.rect_t rect):f64 {
    objc.cached_symbol(&g_CGRectGetWidth, LIBRARY, 'CGRectGetWidth')
    var call = (&g_CGRectGetWidth as anyptr) as fn(objc.rect_t):f64
    return call(rect)
}

anyptr g_CGRectGetHeight = null

pub fn cg_rect_get_height(objc.rect_t rect):f64 {
    objc.cached_symbol(&g_CGRectGetHeight, LIBRARY, 'CGRectGetHeight')
    var call = (&g_CGRectGetHeight as anyptr) as fn(objc.rect_t):f64
    return call(rect)
}

anyptr g_CGPointEqualToPoint = null

pub fn cg_point_equal_to_point(objc.point_t point1, objc.point_t point2):bool {
    objc.cached_symbol(&g_CGPointEqualToPoint, LIBRARY, 'CGPointEqualToPoint')
    var call = (&g_CGPointEqualToPoint as anyptr) as fn(objc.point_t, objc.point_t):bool
    return call(point1, point2)
}

anyptr g_CGSizeEqualToSize = null

pub fn cg_size_equal_to_size(objc.size_t size1, objc.size_t size2):bool {
    objc.cached_symbol(&g_CGSizeEqualToSize, LIBRARY, 'CGSizeEqualToSize')
    var call = (&g_CGSizeEqualToSize as anyptr) as fn(objc.size_t, objc.size_t):bool
    return call(size1, size2)
}

anyptr g_CGRectEqualToRect = null

pub fn cg_rect_equal_to_rect(objc.rect_t rect1, objc.rect_t rect2):bool {
    objc.cached_symbol(&g_CGRectEqualToRect, LIBRARY, 'CGRectEqualToRect')
    var call = (&g_CGRectEqualToRect as anyptr) as fn(objc.rect_t, objc.rect_t):bool
    return call(rect1, rect2)
}

anyptr g_CGRectStandardize = null

pub fn cg_rect_standardize(objc.rect_t rect):objc.rect_t {
    objc.cached_symbol(&g_CGRectStandardize, LIBRARY, 'CGRectStandardize')
    var call = (&g_CGRectStandardize as anyptr) as fn(objc.rect_t):objc.rect_t
    return call(rect)
}

anyptr g_CGRectIsEmpty = null

pub fn cg_rect_is_empty(objc.rect_t rect):bool {
    objc.cached_symbol(&g_CGRectIsEmpty, LIBRARY, 'CGRectIsEmpty')
    var call = (&g_CGRectIsEmpty as anyptr) as fn(objc.rect_t):bool
    return call(rect)
}

anyptr g_CGRectIsNull = null

pub fn cg_rect_is_null(objc.rect_t rect):bool {
    objc.cached_symbol(&g_CGRectIsNull, LIBRARY, 'CGRectIsNull')
    var call = (&g_CGRectIsNull as anyptr) as fn(objc.rect_t):bool
    return call(rect)
}

anyptr g_CGRectIsInfinite = null

pub fn cg_rect_is_infinite(objc.rect_t rect):bool {
    objc.cached_symbol(&g_CGRectIsInfinite, LIBRARY, 'CGRectIsInfinite')
    var call = (&g_CGRectIsInfinite as anyptr) as fn(objc.rect_t):bool
    return call(rect)
}

anyptr g_CGRectInset = null

pub fn cg_rect_inset(objc.rect_t rect, f64 dx, f64 dy):objc.rect_t {
    objc.cached_symbol(&g_CGRectInset, LIBRARY, 'CGRectInset')
    var call = (&g_CGRectInset as anyptr) as fn(objc.rect_t, f64, f64):objc.rect_t
    return call(rect, dx, dy)
}

anyptr g_CGRectIntegral = null

pub fn cg_rect_integral(objc.rect_t rect):objc.rect_t {
    objc.cached_symbol(&g_CGRectIntegral, LIBRARY, 'CGRectIntegral')
    var call = (&g_CGRectIntegral as anyptr) as fn(objc.rect_t):objc.rect_t
    return call(rect)
}

anyptr g_CGRectUnion = null

pub fn cg_rect_union(objc.rect_t r1, objc.rect_t r2):objc.rect_t {
    objc.cached_symbol(&g_CGRectUnion, LIBRARY, 'CGRectUnion')
    var call = (&g_CGRectUnion as anyptr) as fn(objc.rect_t, objc.rect_t):objc.rect_t
    return call(r1, r2)
}

anyptr g_CGRectIntersection = null

pub fn cg_rect_intersection(objc.rect_t r1, objc.rect_t r2):objc.rect_t {
    objc.cached_symbol(&g_CGRectIntersection, LIBRARY, 'CGRectIntersection')
    var call = (&g_CGRectIntersection as anyptr) as fn(objc.rect_t, objc.rect_t):objc.rect_t
    return call(r1, r2)
}

anyptr g_CGRectOffset = null

pub fn cg_rect_offset(objc.rect_t rect, f64 dx, f64 dy):objc.rect_t {
    objc.cached_symbol(&g_CGRectOffset, LIBRARY, 'CGRectOffset')
    var call = (&g_CGRectOffset as anyptr) as fn(objc.rect_t, f64, f64):objc.rect_t
    return call(rect, dx, dy)
}

anyptr g_CGRectDivide = null

pub fn cg_rect_divide(objc.rect_t rect, ptr<objc.rect_t> slice, ptr<objc.rect_t> remainder, f64 amount, core_foundation.cg_rect_edge_t edge) {
    objc.cached_symbol(&g_CGRectDivide, LIBRARY, 'CGRectDivide')
    var call = (&g_CGRectDivide as anyptr) as fn(objc.rect_t, ptr<objc.rect_t>, ptr<objc.rect_t>, f64, core_foundation.cg_rect_edge_t):void
    call(rect, slice, remainder, amount, edge)
}

anyptr g_CGRectContainsPoint = null

pub fn cg_rect_contains_point(objc.rect_t rect, objc.point_t point):bool {
    objc.cached_symbol(&g_CGRectContainsPoint, LIBRARY, 'CGRectContainsPoint')
    var call = (&g_CGRectContainsPoint as anyptr) as fn(objc.rect_t, objc.point_t):bool
    return call(rect, point)
}

anyptr g_CGRectContainsRect = null

pub fn cg_rect_contains_rect(objc.rect_t rect1, objc.rect_t rect2):bool {
    objc.cached_symbol(&g_CGRectContainsRect, LIBRARY, 'CGRectContainsRect')
    var call = (&g_CGRectContainsRect as anyptr) as fn(objc.rect_t, objc.rect_t):bool
    return call(rect1, rect2)
}

anyptr g_CGRectIntersectsRect = null

pub fn cg_rect_intersects_rect(objc.rect_t rect1, objc.rect_t rect2):bool {
    objc.cached_symbol(&g_CGRectIntersectsRect, LIBRARY, 'CGRectIntersectsRect')
    var call = (&g_CGRectIntersectsRect as anyptr) as fn(objc.rect_t, objc.rect_t):bool
    return call(rect1, rect2)
}

anyptr g_CGPointCreateDictionaryRepresentation = null

pub fn cg_point_create_dictionary_representation(objc.point_t point):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGPointCreateDictionaryRepresentation, LIBRARY, 'CGPointCreateDictionaryRepresentation')
    var call = (&g_CGPointCreateDictionaryRepresentation as anyptr) as fn(objc.point_t):core_foundation.cf_dictionary_t
    return call(point)
}

anyptr g_CGPointMakeWithDictionaryRepresentation = null

pub fn cg_point_make_with_dictionary_representation(core_foundation.cf_dictionary_t dict, ptr<objc.point_t> point):bool {
    objc.cached_symbol(&g_CGPointMakeWithDictionaryRepresentation, LIBRARY, 'CGPointMakeWithDictionaryRepresentation')
    var call = (&g_CGPointMakeWithDictionaryRepresentation as anyptr) as fn(core_foundation.cf_dictionary_t, ptr<objc.point_t>):bool
    return call(dict, point)
}

anyptr g_CGSizeCreateDictionaryRepresentation = null

pub fn cg_size_create_dictionary_representation(objc.size_t size):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGSizeCreateDictionaryRepresentation, LIBRARY, 'CGSizeCreateDictionaryRepresentation')
    var call = (&g_CGSizeCreateDictionaryRepresentation as anyptr) as fn(objc.size_t):core_foundation.cf_dictionary_t
    return call(size)
}

anyptr g_CGSizeMakeWithDictionaryRepresentation = null

pub fn cg_size_make_with_dictionary_representation(core_foundation.cf_dictionary_t dict, ptr<objc.size_t> size):bool {
    objc.cached_symbol(&g_CGSizeMakeWithDictionaryRepresentation, LIBRARY, 'CGSizeMakeWithDictionaryRepresentation')
    var call = (&g_CGSizeMakeWithDictionaryRepresentation as anyptr) as fn(core_foundation.cf_dictionary_t, ptr<objc.size_t>):bool
    return call(dict, size)
}

anyptr g_CGRectCreateDictionaryRepresentation = null

pub fn cg_rect_create_dictionary_representation(objc.rect_t a0):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGRectCreateDictionaryRepresentation, LIBRARY, 'CGRectCreateDictionaryRepresentation')
    var call = (&g_CGRectCreateDictionaryRepresentation as anyptr) as fn(objc.rect_t):core_foundation.cf_dictionary_t
    return call(a0)
}

anyptr g_CGRectMakeWithDictionaryRepresentation = null

pub fn cg_rect_make_with_dictionary_representation(core_foundation.cf_dictionary_t dict, ptr<objc.rect_t> rect):bool {
    objc.cached_symbol(&g_CGRectMakeWithDictionaryRepresentation, LIBRARY, 'CGRectMakeWithDictionaryRepresentation')
    var call = (&g_CGRectMakeWithDictionaryRepresentation as anyptr) as fn(core_foundation.cf_dictionary_t, ptr<objc.rect_t>):bool
    return call(dict, rect)
}

anyptr g_CGAffineTransformIdentity = null

pub fn cg_affine_transform_identity():core_foundation.cg_affine_transform_t {
    return *(objc.cached_symbol(&g_CGAffineTransformIdentity, LIBRARY, 'CGAffineTransformIdentity') as ptr<core_foundation.cg_affine_transform_t>)
}

anyptr g_CGAffineTransformMake = null

pub fn cg_affine_transform_make(f64 a, f64 b, f64 c, f64 d, f64 tx, f64 ty):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformMake, LIBRARY, 'CGAffineTransformMake')
    var call = (&g_CGAffineTransformMake as anyptr) as fn(f64, f64, f64, f64, f64, f64):core_foundation.cg_affine_transform_t
    return call(a, b, c, d, tx, ty)
}

anyptr g_CGAffineTransformMakeTranslation = null

pub fn cg_affine_transform_make_translation(f64 tx, f64 ty):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformMakeTranslation, LIBRARY, 'CGAffineTransformMakeTranslation')
    var call = (&g_CGAffineTransformMakeTranslation as anyptr) as fn(f64, f64):core_foundation.cg_affine_transform_t
    return call(tx, ty)
}

anyptr g_CGAffineTransformMakeScale = null

pub fn cg_affine_transform_make_scale(f64 sx, f64 sy):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformMakeScale, LIBRARY, 'CGAffineTransformMakeScale')
    var call = (&g_CGAffineTransformMakeScale as anyptr) as fn(f64, f64):core_foundation.cg_affine_transform_t
    return call(sx, sy)
}

anyptr g_CGAffineTransformMakeRotation = null

pub fn cg_affine_transform_make_rotation(f64 angle):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformMakeRotation, LIBRARY, 'CGAffineTransformMakeRotation')
    var call = (&g_CGAffineTransformMakeRotation as anyptr) as fn(f64):core_foundation.cg_affine_transform_t
    return call(angle)
}

anyptr g_CGAffineTransformIsIdentity = null

pub fn cg_affine_transform_is_identity(core_foundation.cg_affine_transform_t t):bool {
    objc.cached_symbol(&g_CGAffineTransformIsIdentity, LIBRARY, 'CGAffineTransformIsIdentity')
    var call = (&g_CGAffineTransformIsIdentity as anyptr) as fn(core_foundation.cg_affine_transform_t):bool
    return call(t)
}

anyptr g_CGAffineTransformTranslate = null

pub fn cg_affine_transform_translate(core_foundation.cg_affine_transform_t t, f64 tx, f64 ty):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformTranslate, LIBRARY, 'CGAffineTransformTranslate')
    var call = (&g_CGAffineTransformTranslate as anyptr) as fn(core_foundation.cg_affine_transform_t, f64, f64):core_foundation.cg_affine_transform_t
    return call(t, tx, ty)
}

anyptr g_CGAffineTransformScale = null

pub fn cg_affine_transform_scale(core_foundation.cg_affine_transform_t t, f64 sx, f64 sy):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformScale, LIBRARY, 'CGAffineTransformScale')
    var call = (&g_CGAffineTransformScale as anyptr) as fn(core_foundation.cg_affine_transform_t, f64, f64):core_foundation.cg_affine_transform_t
    return call(t, sx, sy)
}

anyptr g_CGAffineTransformRotate = null

pub fn cg_affine_transform_rotate(core_foundation.cg_affine_transform_t t, f64 angle):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformRotate, LIBRARY, 'CGAffineTransformRotate')
    var call = (&g_CGAffineTransformRotate as anyptr) as fn(core_foundation.cg_affine_transform_t, f64):core_foundation.cg_affine_transform_t
    return call(t, angle)
}

anyptr g_CGAffineTransformInvert = null

pub fn cg_affine_transform_invert(core_foundation.cg_affine_transform_t t):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformInvert, LIBRARY, 'CGAffineTransformInvert')
    var call = (&g_CGAffineTransformInvert as anyptr) as fn(core_foundation.cg_affine_transform_t):core_foundation.cg_affine_transform_t
    return call(t)
}

anyptr g_CGAffineTransformConcat = null

pub fn cg_affine_transform_concat(core_foundation.cg_affine_transform_t t1, core_foundation.cg_affine_transform_t t2):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGAffineTransformConcat, LIBRARY, 'CGAffineTransformConcat')
    var call = (&g_CGAffineTransformConcat as anyptr) as fn(core_foundation.cg_affine_transform_t, core_foundation.cg_affine_transform_t):core_foundation.cg_affine_transform_t
    return call(t1, t2)
}

anyptr g_CGAffineTransformEqualToTransform = null

pub fn cg_affine_transform_equal_to_transform(core_foundation.cg_affine_transform_t t1, core_foundation.cg_affine_transform_t t2):bool {
    objc.cached_symbol(&g_CGAffineTransformEqualToTransform, LIBRARY, 'CGAffineTransformEqualToTransform')
    var call = (&g_CGAffineTransformEqualToTransform as anyptr) as fn(core_foundation.cg_affine_transform_t, core_foundation.cg_affine_transform_t):bool
    return call(t1, t2)
}

anyptr g_CGPointApplyAffineTransform = null

pub fn cg_point_apply_affine_transform(objc.point_t point, core_foundation.cg_affine_transform_t t):objc.point_t {
    objc.cached_symbol(&g_CGPointApplyAffineTransform, LIBRARY, 'CGPointApplyAffineTransform')
    var call = (&g_CGPointApplyAffineTransform as anyptr) as fn(objc.point_t, core_foundation.cg_affine_transform_t):objc.point_t
    return call(point, t)
}

anyptr g_CGSizeApplyAffineTransform = null

pub fn cg_size_apply_affine_transform(objc.size_t size, core_foundation.cg_affine_transform_t t):objc.size_t {
    objc.cached_symbol(&g_CGSizeApplyAffineTransform, LIBRARY, 'CGSizeApplyAffineTransform')
    var call = (&g_CGSizeApplyAffineTransform as anyptr) as fn(objc.size_t, core_foundation.cg_affine_transform_t):objc.size_t
    return call(size, t)
}

anyptr g_CGRectApplyAffineTransform = null

pub fn cg_rect_apply_affine_transform(objc.rect_t rect, core_foundation.cg_affine_transform_t t):objc.rect_t {
    objc.cached_symbol(&g_CGRectApplyAffineTransform, LIBRARY, 'CGRectApplyAffineTransform')
    var call = (&g_CGRectApplyAffineTransform as anyptr) as fn(objc.rect_t, core_foundation.cg_affine_transform_t):objc.rect_t
    return call(rect, t)
}

anyptr g_CGAffineTransformDecompose = null

pub fn cg_affine_transform_decompose(core_foundation.cg_affine_transform_t transform):core_foundation.cg_affine_transform_components_t { // macOS 13
    objc.cached_symbol(&g_CGAffineTransformDecompose, LIBRARY, 'CGAffineTransformDecompose')
    var call = (&g_CGAffineTransformDecompose as anyptr) as fn(core_foundation.cg_affine_transform_t):core_foundation.cg_affine_transform_components_t
    return call(transform)
}

anyptr g_CGAffineTransformMakeWithComponents = null

pub fn cg_affine_transform_make_with_components(core_foundation.cg_affine_transform_components_t components):core_foundation.cg_affine_transform_t { // macOS 13
    objc.cached_symbol(&g_CGAffineTransformMakeWithComponents, LIBRARY, 'CGAffineTransformMakeWithComponents')
    var call = (&g_CGAffineTransformMakeWithComponents as anyptr) as fn(core_foundation.cg_affine_transform_components_t):core_foundation.cg_affine_transform_t
    return call(components)
}

anyptr g_CGDataProviderGetTypeID = null

pub fn cg_data_provider_get_type_id():u64 {
    objc.cached_symbol(&g_CGDataProviderGetTypeID, LIBRARY, 'CGDataProviderGetTypeID')
    var call = (&g_CGDataProviderGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGDataProviderCreateSequential = null

pub fn cg_data_provider_create_sequential(anyptr info, ptr<cg_data_provider_sequential_callbacks_t> callbacks):cg_data_provider_t {
    objc.cached_symbol(&g_CGDataProviderCreateSequential, LIBRARY, 'CGDataProviderCreateSequential')
    var call = (&g_CGDataProviderCreateSequential as anyptr) as fn(anyptr, ptr<cg_data_provider_sequential_callbacks_t>):cg_data_provider_t
    return call(info, callbacks)
}

anyptr g_CGDataProviderCreateDirect = null

pub fn cg_data_provider_create_direct(anyptr info, i64 size, ptr<cg_data_provider_direct_callbacks_t> callbacks):cg_data_provider_t {
    objc.cached_symbol(&g_CGDataProviderCreateDirect, LIBRARY, 'CGDataProviderCreateDirect')
    var call = (&g_CGDataProviderCreateDirect as anyptr) as fn(anyptr, i64, ptr<cg_data_provider_direct_callbacks_t>):cg_data_provider_t
    return call(info, size, callbacks)
}

anyptr g_CGDataProviderCreateWithData = null

pub fn cg_data_provider_create_with_data(anyptr info, anyptr data, u64 size, anyptr release_data):cg_data_provider_t {
    objc.cached_symbol(&g_CGDataProviderCreateWithData, LIBRARY, 'CGDataProviderCreateWithData')
    var call = (&g_CGDataProviderCreateWithData as anyptr) as fn(anyptr, anyptr, u64, anyptr):cg_data_provider_t
    return call(info, data, size, release_data)
}

anyptr g_CGDataProviderCreateWithCFData = null

pub fn cg_data_provider_create_with_cf_data(core_foundation.cf_data_t data):cg_data_provider_t {
    objc.cached_symbol(&g_CGDataProviderCreateWithCFData, LIBRARY, 'CGDataProviderCreateWithCFData')
    var call = (&g_CGDataProviderCreateWithCFData as anyptr) as fn(core_foundation.cf_data_t):cg_data_provider_t
    return call(data)
}

anyptr g_CGDataProviderCreateWithURL = null

pub fn cg_data_provider_create_with_url(core_foundation.cf_url_t url):cg_data_provider_t {
    objc.cached_symbol(&g_CGDataProviderCreateWithURL, LIBRARY, 'CGDataProviderCreateWithURL')
    var call = (&g_CGDataProviderCreateWithURL as anyptr) as fn(core_foundation.cf_url_t):cg_data_provider_t
    return call(url)
}

anyptr g_CGDataProviderCreateWithFilename = null

pub fn cg_data_provider_create_with_filename(libc.cstr filename):cg_data_provider_t {
    objc.cached_symbol(&g_CGDataProviderCreateWithFilename, LIBRARY, 'CGDataProviderCreateWithFilename')
    var call = (&g_CGDataProviderCreateWithFilename as anyptr) as fn(libc.cstr):cg_data_provider_t
    return call(filename)
}

anyptr g_CGDataProviderRetain = null

pub fn cg_data_provider_retain(cg_data_provider_t provider):cg_data_provider_t {
    objc.cached_symbol(&g_CGDataProviderRetain, LIBRARY, 'CGDataProviderRetain')
    var call = (&g_CGDataProviderRetain as anyptr) as fn(cg_data_provider_t):cg_data_provider_t
    return call(provider)
}

anyptr g_CGDataProviderRelease = null

pub fn cg_data_provider_release(cg_data_provider_t provider) {
    objc.cached_symbol(&g_CGDataProviderRelease, LIBRARY, 'CGDataProviderRelease')
    var call = (&g_CGDataProviderRelease as anyptr) as fn(cg_data_provider_t):void
    call(provider)
}

anyptr g_CGDataProviderCopyData = null

pub fn cg_data_provider_copy_data(cg_data_provider_t provider):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CGDataProviderCopyData, LIBRARY, 'CGDataProviderCopyData')
    var call = (&g_CGDataProviderCopyData as anyptr) as fn(cg_data_provider_t):core_foundation.cf_data_t
    return call(provider)
}

anyptr g_CGDataProviderGetInfo = null

pub fn cg_data_provider_get_info(cg_data_provider_t provider):anyptr {
    objc.cached_symbol(&g_CGDataProviderGetInfo, LIBRARY, 'CGDataProviderGetInfo')
    var call = (&g_CGDataProviderGetInfo as anyptr) as fn(cg_data_provider_t):anyptr
    return call(provider)
}

anyptr g_kCGColorSpaceGenericGray = null

pub fn cg_color_space_generic_gray():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceGenericGray, LIBRARY, 'kCGColorSpaceGenericGray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceGenericRGB = null

pub fn cg_color_space_generic_rgb():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceGenericRGB, LIBRARY, 'kCGColorSpaceGenericRGB') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceGenericCMYK = null

pub fn cg_color_space_generic_cmyk():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceGenericCMYK, LIBRARY, 'kCGColorSpaceGenericCMYK') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceDisplayP3 = null

pub fn cg_color_space_display_p3():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceDisplayP3, LIBRARY, 'kCGColorSpaceDisplayP3') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceGenericRGBLinear = null

pub fn cg_color_space_generic_rgb_linear():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceGenericRGBLinear, LIBRARY, 'kCGColorSpaceGenericRGBLinear') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceAdobeRGB1998 = null

pub fn cg_color_space_adobe_rgb1998():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceAdobeRGB1998, LIBRARY, 'kCGColorSpaceAdobeRGB1998') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceSRGB = null

pub fn cg_color_space_srgb():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceSRGB, LIBRARY, 'kCGColorSpaceSRGB') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceGenericGrayGamma2_2 = null

pub fn cg_color_space_generic_gray_gamma2_2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceGenericGrayGamma2_2, LIBRARY, 'kCGColorSpaceGenericGrayGamma2_2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceGenericXYZ = null

pub fn cg_color_space_generic_xyz():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceGenericXYZ, LIBRARY, 'kCGColorSpaceGenericXYZ') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceGenericLab = null

pub fn cg_color_space_generic_lab():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceGenericLab, LIBRARY, 'kCGColorSpaceGenericLab') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceACESCGLinear = null

pub fn cg_color_space_acescg_linear():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceACESCGLinear, LIBRARY, 'kCGColorSpaceACESCGLinear') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceITUR_709 = null

pub fn cg_color_space_itur_709():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceITUR_709, LIBRARY, 'kCGColorSpaceITUR_709') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceITUR_709_PQ = null

pub fn cg_color_space_itur_709_pq():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGColorSpaceITUR_709_PQ, LIBRARY, 'kCGColorSpaceITUR_709_PQ') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceITUR_709_HLG = null

pub fn cg_color_space_itur_709_hlg():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGColorSpaceITUR_709_HLG, LIBRARY, 'kCGColorSpaceITUR_709_HLG') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceITUR_2020 = null

pub fn cg_color_space_itur_2020():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceITUR_2020, LIBRARY, 'kCGColorSpaceITUR_2020') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceITUR_2020_sRGBGamma = null

pub fn cg_color_space_itur_2020_s_rgb_gamma():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGColorSpaceITUR_2020_sRGBGamma, LIBRARY, 'kCGColorSpaceITUR_2020_sRGBGamma') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceROMMRGB = null

pub fn cg_color_space_rommrgb():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceROMMRGB, LIBRARY, 'kCGColorSpaceROMMRGB') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceDCIP3 = null

pub fn cg_color_space_dcip3():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceDCIP3, LIBRARY, 'kCGColorSpaceDCIP3') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceLinearITUR_2020 = null

pub fn cg_color_space_linear_itur_2020():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGColorSpaceLinearITUR_2020, LIBRARY, 'kCGColorSpaceLinearITUR_2020') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceExtendedITUR_2020 = null

pub fn cg_color_space_extended_itur_2020():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedITUR_2020, LIBRARY, 'kCGColorSpaceExtendedITUR_2020') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceExtendedLinearITUR_2020 = null

pub fn cg_color_space_extended_linear_itur_2020():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedLinearITUR_2020, LIBRARY, 'kCGColorSpaceExtendedLinearITUR_2020') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceLinearDisplayP3 = null

pub fn cg_color_space_linear_display_p3():core_foundation.cf_string_t { // macOS 12
    return *(objc.cached_symbol(&g_kCGColorSpaceLinearDisplayP3, LIBRARY, 'kCGColorSpaceLinearDisplayP3') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceExtendedDisplayP3 = null

pub fn cg_color_space_extended_display_p3():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedDisplayP3, LIBRARY, 'kCGColorSpaceExtendedDisplayP3') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceExtendedLinearDisplayP3 = null

pub fn cg_color_space_extended_linear_display_p3():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedLinearDisplayP3, LIBRARY, 'kCGColorSpaceExtendedLinearDisplayP3') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceITUR_2100_PQ = null

pub fn cg_color_space_itur_2100_pq():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceITUR_2100_PQ, LIBRARY, 'kCGColorSpaceITUR_2100_PQ') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceITUR_2100_HLG = null

pub fn cg_color_space_itur_2100_hlg():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceITUR_2100_HLG, LIBRARY, 'kCGColorSpaceITUR_2100_HLG') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceDisplayP3_PQ = null

pub fn cg_color_space_display_p3_pq():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceDisplayP3_PQ, LIBRARY, 'kCGColorSpaceDisplayP3_PQ') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceDisplayP3_HLG = null

pub fn cg_color_space_display_p3_hlg():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceDisplayP3_HLG, LIBRARY, 'kCGColorSpaceDisplayP3_HLG') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceExtendedSRGB = null

pub fn cg_color_space_extended_srgb():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedSRGB, LIBRARY, 'kCGColorSpaceExtendedSRGB') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceLinearSRGB = null

pub fn cg_color_space_linear_srgb():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceLinearSRGB, LIBRARY, 'kCGColorSpaceLinearSRGB') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceExtendedLinearSRGB = null

pub fn cg_color_space_extended_linear_srgb():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedLinearSRGB, LIBRARY, 'kCGColorSpaceExtendedLinearSRGB') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceExtendedGray = null

pub fn cg_color_space_extended_gray():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedGray, LIBRARY, 'kCGColorSpaceExtendedGray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceLinearGray = null

pub fn cg_color_space_linear_gray():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceLinearGray, LIBRARY, 'kCGColorSpaceLinearGray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceExtendedLinearGray = null

pub fn cg_color_space_extended_linear_gray():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedLinearGray, LIBRARY, 'kCGColorSpaceExtendedLinearGray') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorSpaceCoreMedia709 = null

pub fn cg_color_space_core_media709():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGColorSpaceCoreMedia709, LIBRARY, 'kCGColorSpaceCoreMedia709') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGColorSpaceCreateDeviceGray = null

pub fn cg_color_space_create_device_gray():cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateDeviceGray, LIBRARY, 'CGColorSpaceCreateDeviceGray')
    var call = (&g_CGColorSpaceCreateDeviceGray as anyptr) as fn():cg_color_space_t
    return call()
}

anyptr g_CGColorSpaceCreateDeviceRGB = null

pub fn cg_color_space_create_device_rgb():cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateDeviceRGB, LIBRARY, 'CGColorSpaceCreateDeviceRGB')
    var call = (&g_CGColorSpaceCreateDeviceRGB as anyptr) as fn():cg_color_space_t
    return call()
}

anyptr g_CGColorSpaceCreateDeviceCMYK = null

pub fn cg_color_space_create_device_cmyk():cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateDeviceCMYK, LIBRARY, 'CGColorSpaceCreateDeviceCMYK')
    var call = (&g_CGColorSpaceCreateDeviceCMYK as anyptr) as fn():cg_color_space_t
    return call()
}

anyptr g_CGColorSpaceCreateCalibratedGray = null

pub fn cg_color_space_create_calibrated_gray(ptr<f64> white_point, ptr<f64> black_point, f64 gamma):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateCalibratedGray, LIBRARY, 'CGColorSpaceCreateCalibratedGray')
    var call = (&g_CGColorSpaceCreateCalibratedGray as anyptr) as fn(ptr<f64>, ptr<f64>, f64):cg_color_space_t
    return call(white_point, black_point, gamma)
}

anyptr g_CGColorSpaceCreateCalibratedRGB = null

pub fn cg_color_space_create_calibrated_rgb(ptr<f64> white_point, ptr<f64> black_point, ptr<f64> gamma, ptr<f64> matrix):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateCalibratedRGB, LIBRARY, 'CGColorSpaceCreateCalibratedRGB')
    var call = (&g_CGColorSpaceCreateCalibratedRGB as anyptr) as fn(ptr<f64>, ptr<f64>, ptr<f64>, ptr<f64>):cg_color_space_t
    return call(white_point, black_point, gamma, matrix)
}

anyptr g_CGColorSpaceCreateLab = null

pub fn cg_color_space_create_lab(ptr<f64> white_point, ptr<f64> black_point, ptr<f64> range):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateLab, LIBRARY, 'CGColorSpaceCreateLab')
    var call = (&g_CGColorSpaceCreateLab as anyptr) as fn(ptr<f64>, ptr<f64>, ptr<f64>):cg_color_space_t
    return call(white_point, black_point, range)
}

anyptr g_CGColorSpaceCreateWithICCData = null

pub fn cg_color_space_create_with_icc_data(anyptr data):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateWithICCData, LIBRARY, 'CGColorSpaceCreateWithICCData')
    var call = (&g_CGColorSpaceCreateWithICCData as anyptr) as fn(anyptr):cg_color_space_t
    return call(data)
}

anyptr g_CGColorSpaceCreateICCBased = null

pub fn cg_color_space_create_icc_based(u64 n_components, ptr<f64> range, cg_data_provider_t profile, cg_color_space_t alternate):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateICCBased, LIBRARY, 'CGColorSpaceCreateICCBased')
    var call = (&g_CGColorSpaceCreateICCBased as anyptr) as fn(u64, ptr<f64>, cg_data_provider_t, cg_color_space_t):cg_color_space_t
    return call(n_components, range, profile, alternate)
}

anyptr g_CGColorSpaceCreateIndexed = null

pub fn cg_color_space_create_indexed(cg_color_space_t base_space, u64 last_index, ptr<u8> color_table):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateIndexed, LIBRARY, 'CGColorSpaceCreateIndexed')
    var call = (&g_CGColorSpaceCreateIndexed as anyptr) as fn(cg_color_space_t, u64, ptr<u8>):cg_color_space_t
    return call(base_space, last_index, color_table)
}

anyptr g_CGColorSpaceCreatePattern = null

pub fn cg_color_space_create_pattern(cg_color_space_t base_space):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreatePattern, LIBRARY, 'CGColorSpaceCreatePattern')
    var call = (&g_CGColorSpaceCreatePattern as anyptr) as fn(cg_color_space_t):cg_color_space_t
    return call(base_space)
}

anyptr g_kCGColorSpaceExtendedRange = null

pub fn cg_color_space_extended_range():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorSpaceExtendedRange, LIBRARY, 'kCGColorSpaceExtendedRange') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGColorSpaceCreateWithColorSyncProfile = null

pub fn cg_color_space_create_with_color_sync_profile(color_sync_profile_t a0, core_foundation.cf_dictionary_t options):cg_color_space_t { // macOS 12
    objc.cached_symbol(&g_CGColorSpaceCreateWithColorSyncProfile, LIBRARY, 'CGColorSpaceCreateWithColorSyncProfile')
    var call = (&g_CGColorSpaceCreateWithColorSyncProfile as anyptr) as fn(color_sync_profile_t, core_foundation.cf_dictionary_t):cg_color_space_t
    return call(a0, options)
}

anyptr g_CGColorSpaceCreateWithName = null

pub fn cg_color_space_create_with_name(core_foundation.cf_string_t name):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateWithName, LIBRARY, 'CGColorSpaceCreateWithName')
    var call = (&g_CGColorSpaceCreateWithName as anyptr) as fn(core_foundation.cf_string_t):cg_color_space_t
    return call(name)
}

anyptr g_CGColorSpaceRetain = null

pub fn cg_color_space_retain(cg_color_space_t space):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceRetain, LIBRARY, 'CGColorSpaceRetain')
    var call = (&g_CGColorSpaceRetain as anyptr) as fn(cg_color_space_t):cg_color_space_t
    return call(space)
}

anyptr g_CGColorSpaceRelease = null

pub fn cg_color_space_release(cg_color_space_t space) {
    objc.cached_symbol(&g_CGColorSpaceRelease, LIBRARY, 'CGColorSpaceRelease')
    var call = (&g_CGColorSpaceRelease as anyptr) as fn(cg_color_space_t):void
    call(space)
}

anyptr g_CGColorSpaceGetName = null

pub fn cg_color_space_get_name(cg_color_space_t space):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGColorSpaceGetName, LIBRARY, 'CGColorSpaceGetName')
    var call = (&g_CGColorSpaceGetName as anyptr) as fn(cg_color_space_t):core_foundation.cf_string_t
    return call(space)
}

anyptr g_CGColorSpaceCopyName = null

pub fn cg_color_space_copy_name(cg_color_space_t space):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGColorSpaceCopyName, LIBRARY, 'CGColorSpaceCopyName')
    var call = (&g_CGColorSpaceCopyName as anyptr) as fn(cg_color_space_t):core_foundation.cf_string_t
    return call(space)
}

anyptr g_CGColorSpaceGetTypeID = null

pub fn cg_color_space_get_type_id():u64 {
    objc.cached_symbol(&g_CGColorSpaceGetTypeID, LIBRARY, 'CGColorSpaceGetTypeID')
    var call = (&g_CGColorSpaceGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGColorSpaceGetNumberOfComponents = null

pub fn cg_color_space_get_number_of_components(cg_color_space_t space):u64 {
    objc.cached_symbol(&g_CGColorSpaceGetNumberOfComponents, LIBRARY, 'CGColorSpaceGetNumberOfComponents')
    var call = (&g_CGColorSpaceGetNumberOfComponents as anyptr) as fn(cg_color_space_t):u64
    return call(space)
}

anyptr g_CGColorSpaceGetModel = null

pub fn cg_color_space_get_model(cg_color_space_t space):cg_color_space_model_t {
    objc.cached_symbol(&g_CGColorSpaceGetModel, LIBRARY, 'CGColorSpaceGetModel')
    var call = (&g_CGColorSpaceGetModel as anyptr) as fn(cg_color_space_t):cg_color_space_model_t
    return call(space)
}

anyptr g_CGColorSpaceGetBaseColorSpace = null

pub fn cg_color_space_get_base_color_space(cg_color_space_t space):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceGetBaseColorSpace, LIBRARY, 'CGColorSpaceGetBaseColorSpace')
    var call = (&g_CGColorSpaceGetBaseColorSpace as anyptr) as fn(cg_color_space_t):cg_color_space_t
    return call(space)
}

anyptr g_CGColorSpaceCopyBaseColorSpace = null

pub fn cg_color_space_copy_base_color_space(cg_color_space_t space):cg_color_space_t { // macOS 15
    objc.cached_symbol(&g_CGColorSpaceCopyBaseColorSpace, LIBRARY, 'CGColorSpaceCopyBaseColorSpace')
    var call = (&g_CGColorSpaceCopyBaseColorSpace as anyptr) as fn(cg_color_space_t):cg_color_space_t
    return call(space)
}

anyptr g_CGColorSpaceGetColorTableCount = null

pub fn cg_color_space_get_color_table_count(cg_color_space_t space):u64 {
    objc.cached_symbol(&g_CGColorSpaceGetColorTableCount, LIBRARY, 'CGColorSpaceGetColorTableCount')
    var call = (&g_CGColorSpaceGetColorTableCount as anyptr) as fn(cg_color_space_t):u64
    return call(space)
}

anyptr g_CGColorSpaceGetColorTable = null

pub fn cg_color_space_get_color_table(cg_color_space_t space, ptr<u8> table) {
    objc.cached_symbol(&g_CGColorSpaceGetColorTable, LIBRARY, 'CGColorSpaceGetColorTable')
    var call = (&g_CGColorSpaceGetColorTable as anyptr) as fn(cg_color_space_t, ptr<u8>):void
    call(space, table)
}

anyptr g_CGColorSpaceCopyICCData = null

pub fn cg_color_space_copy_icc_data(cg_color_space_t space):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CGColorSpaceCopyICCData, LIBRARY, 'CGColorSpaceCopyICCData')
    var call = (&g_CGColorSpaceCopyICCData as anyptr) as fn(cg_color_space_t):core_foundation.cf_data_t
    return call(space)
}

anyptr g_CGColorSpaceIsWideGamutRGB = null

pub fn cg_color_space_is_wide_gamut_rgb(cg_color_space_t a0):bool {
    objc.cached_symbol(&g_CGColorSpaceIsWideGamutRGB, LIBRARY, 'CGColorSpaceIsWideGamutRGB')
    var call = (&g_CGColorSpaceIsWideGamutRGB as anyptr) as fn(cg_color_space_t):bool
    return call(a0)
}

anyptr g_CGColorSpaceIsHDR = null

pub fn cg_color_space_is_hdr(cg_color_space_t a0):bool {
    objc.cached_symbol(&g_CGColorSpaceIsHDR, LIBRARY, 'CGColorSpaceIsHDR')
    var call = (&g_CGColorSpaceIsHDR as anyptr) as fn(cg_color_space_t):bool
    return call(a0)
}

anyptr g_CGColorSpaceUsesITUR_2100TF = null

pub fn cg_color_space_uses_itur_2100_tf(cg_color_space_t a0):bool {
    objc.cached_symbol(&g_CGColorSpaceUsesITUR_2100TF, LIBRARY, 'CGColorSpaceUsesITUR_2100TF')
    var call = (&g_CGColorSpaceUsesITUR_2100TF as anyptr) as fn(cg_color_space_t):bool
    return call(a0)
}

anyptr g_CGColorSpaceIsPQBased = null

pub fn cg_color_space_is_pq_based(cg_color_space_t s):bool { // macOS 12
    objc.cached_symbol(&g_CGColorSpaceIsPQBased, LIBRARY, 'CGColorSpaceIsPQBased')
    var call = (&g_CGColorSpaceIsPQBased as anyptr) as fn(cg_color_space_t):bool
    return call(s)
}

anyptr g_CGColorSpaceIsHLGBased = null

pub fn cg_color_space_is_hlg_based(cg_color_space_t s):bool { // macOS 12
    objc.cached_symbol(&g_CGColorSpaceIsHLGBased, LIBRARY, 'CGColorSpaceIsHLGBased')
    var call = (&g_CGColorSpaceIsHLGBased as anyptr) as fn(cg_color_space_t):bool
    return call(s)
}

anyptr g_CGColorSpaceSupportsOutput = null

pub fn cg_color_space_supports_output(cg_color_space_t space):bool {
    objc.cached_symbol(&g_CGColorSpaceSupportsOutput, LIBRARY, 'CGColorSpaceSupportsOutput')
    var call = (&g_CGColorSpaceSupportsOutput as anyptr) as fn(cg_color_space_t):bool
    return call(space)
}

anyptr g_CGColorSpaceCopyPropertyList = null

pub fn cg_color_space_copy_property_list(cg_color_space_t space):core_foundation.cf_property_list_t {
    objc.cached_symbol(&g_CGColorSpaceCopyPropertyList, LIBRARY, 'CGColorSpaceCopyPropertyList')
    var call = (&g_CGColorSpaceCopyPropertyList as anyptr) as fn(cg_color_space_t):core_foundation.cf_property_list_t
    return call(space)
}

anyptr g_CGColorSpaceCreateWithPropertyList = null

pub fn cg_color_space_create_with_property_list(core_foundation.cf_property_list_t plist):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateWithPropertyList, LIBRARY, 'CGColorSpaceCreateWithPropertyList')
    var call = (&g_CGColorSpaceCreateWithPropertyList as anyptr) as fn(core_foundation.cf_property_list_t):cg_color_space_t
    return call(plist)
}

anyptr g_CGColorSpaceUsesExtendedRange = null

pub fn cg_color_space_uses_extended_range(cg_color_space_t space):bool {
    objc.cached_symbol(&g_CGColorSpaceUsesExtendedRange, LIBRARY, 'CGColorSpaceUsesExtendedRange')
    var call = (&g_CGColorSpaceUsesExtendedRange as anyptr) as fn(cg_color_space_t):bool
    return call(space)
}

anyptr g_CGColorSpaceCreateLinearized = null

pub fn cg_color_space_create_linearized(cg_color_space_t space):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateLinearized, LIBRARY, 'CGColorSpaceCreateLinearized')
    var call = (&g_CGColorSpaceCreateLinearized as anyptr) as fn(cg_color_space_t):cg_color_space_t
    return call(space)
}

anyptr g_CGColorSpaceCreateExtended = null

pub fn cg_color_space_create_extended(cg_color_space_t space):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateExtended, LIBRARY, 'CGColorSpaceCreateExtended')
    var call = (&g_CGColorSpaceCreateExtended as anyptr) as fn(cg_color_space_t):cg_color_space_t
    return call(space)
}

anyptr g_CGColorSpaceCreateExtendedLinearized = null

pub fn cg_color_space_create_extended_linearized(cg_color_space_t space):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateExtendedLinearized, LIBRARY, 'CGColorSpaceCreateExtendedLinearized')
    var call = (&g_CGColorSpaceCreateExtendedLinearized as anyptr) as fn(cg_color_space_t):cg_color_space_t
    return call(space)
}

anyptr g_CGColorSpaceCreateCopyWithStandardRange = null

pub fn cg_color_space_create_copy_with_standard_range(cg_color_space_t space):cg_color_space_t { // macOS 13
    objc.cached_symbol(&g_CGColorSpaceCreateCopyWithStandardRange, LIBRARY, 'CGColorSpaceCreateCopyWithStandardRange')
    var call = (&g_CGColorSpaceCreateCopyWithStandardRange as anyptr) as fn(cg_color_space_t):cg_color_space_t
    return call(space)
}

anyptr g_CGColorSpaceCreateWithPlatformColorSpace = null

pub fn cg_color_space_create_with_platform_color_space(anyptr ref_):cg_color_space_t {
    objc.cached_symbol(&g_CGColorSpaceCreateWithPlatformColorSpace, LIBRARY, 'CGColorSpaceCreateWithPlatformColorSpace')
    var call = (&g_CGColorSpaceCreateWithPlatformColorSpace as anyptr) as fn(anyptr):cg_color_space_t
    return call(ref_)
}

anyptr g_CGPatternGetTypeID = null

pub fn cg_pattern_get_type_id():u64 {
    objc.cached_symbol(&g_CGPatternGetTypeID, LIBRARY, 'CGPatternGetTypeID')
    var call = (&g_CGPatternGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGPatternCreate = null

pub fn cg_pattern_create(anyptr info, objc.rect_t bounds, core_foundation.cg_affine_transform_t matrix, f64 x_step, f64 y_step, cg_pattern_tiling_t tiling, bool is_colored, ptr<cg_pattern_callbacks_t> callbacks):cg_pattern_t {
    objc.cached_symbol(&g_CGPatternCreate, LIBRARY, 'CGPatternCreate')
    var call = (&g_CGPatternCreate as anyptr) as fn(anyptr, objc.rect_t, core_foundation.cg_affine_transform_t, f64, f64, cg_pattern_tiling_t, bool, ptr<cg_pattern_callbacks_t>):cg_pattern_t
    return call(info, bounds, matrix, x_step, y_step, tiling, is_colored, callbacks)
}

anyptr g_CGPatternRetain = null

pub fn cg_pattern_retain(cg_pattern_t pattern):cg_pattern_t {
    objc.cached_symbol(&g_CGPatternRetain, LIBRARY, 'CGPatternRetain')
    var call = (&g_CGPatternRetain as anyptr) as fn(cg_pattern_t):cg_pattern_t
    return call(pattern)
}

anyptr g_CGPatternRelease = null

pub fn cg_pattern_release(cg_pattern_t pattern) {
    objc.cached_symbol(&g_CGPatternRelease, LIBRARY, 'CGPatternRelease')
    var call = (&g_CGPatternRelease as anyptr) as fn(cg_pattern_t):void
    call(pattern)
}

anyptr g_CGColorCreate = null

pub fn cg_color_create(cg_color_space_t space, ptr<f64> components):cg_color_t {
    objc.cached_symbol(&g_CGColorCreate, LIBRARY, 'CGColorCreate')
    var call = (&g_CGColorCreate as anyptr) as fn(cg_color_space_t, ptr<f64>):cg_color_t
    return call(space, components)
}

anyptr g_CGColorCreateGenericGray = null

pub fn cg_color_create_generic_gray(f64 gray, f64 alpha):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateGenericGray, LIBRARY, 'CGColorCreateGenericGray')
    var call = (&g_CGColorCreateGenericGray as anyptr) as fn(f64, f64):cg_color_t
    return call(gray, alpha)
}

anyptr g_CGColorCreateGenericRGB = null

pub fn cg_color_create_generic_rgb(f64 red, f64 green, f64 blue, f64 alpha):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateGenericRGB, LIBRARY, 'CGColorCreateGenericRGB')
    var call = (&g_CGColorCreateGenericRGB as anyptr) as fn(f64, f64, f64, f64):cg_color_t
    return call(red, green, blue, alpha)
}

anyptr g_CGColorCreateGenericCMYK = null

pub fn cg_color_create_generic_cmyk(f64 cyan, f64 magenta, f64 yellow, f64 black, f64 alpha):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateGenericCMYK, LIBRARY, 'CGColorCreateGenericCMYK')
    var call = (&g_CGColorCreateGenericCMYK as anyptr) as fn(f64, f64, f64, f64, f64):cg_color_t
    return call(cyan, magenta, yellow, black, alpha)
}

anyptr g_CGColorCreateGenericGrayGamma2_2 = null

pub fn cg_color_create_generic_gray_gamma2_2(f64 gray, f64 alpha):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateGenericGrayGamma2_2, LIBRARY, 'CGColorCreateGenericGrayGamma2_2')
    var call = (&g_CGColorCreateGenericGrayGamma2_2 as anyptr) as fn(f64, f64):cg_color_t
    return call(gray, alpha)
}

anyptr g_CGColorCreateSRGB = null

pub fn cg_color_create_srgb(f64 red, f64 green, f64 blue, f64 alpha):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateSRGB, LIBRARY, 'CGColorCreateSRGB')
    var call = (&g_CGColorCreateSRGB as anyptr) as fn(f64, f64, f64, f64):cg_color_t
    return call(red, green, blue, alpha)
}

anyptr g_CGColorCreateWithContentHeadroom = null

pub fn cg_color_create_with_content_headroom(f32 headroom, cg_color_space_t space, f64 red, f64 green, f64 blue, f64 alpha):cg_color_t { // macOS 26
    objc.cached_symbol(&g_CGColorCreateWithContentHeadroom, LIBRARY, 'CGColorCreateWithContentHeadroom')
    var call = (&g_CGColorCreateWithContentHeadroom as anyptr) as fn(f32, cg_color_space_t, f64, f64, f64, f64):cg_color_t
    return call(headroom, space, red, green, blue, alpha)
}

anyptr g_CGColorGetContentHeadroom = null

pub fn cg_color_get_content_headroom(cg_color_t color):f32 { // macOS 26
    objc.cached_symbol(&g_CGColorGetContentHeadroom, LIBRARY, 'CGColorGetContentHeadroom')
    var call = (&g_CGColorGetContentHeadroom as anyptr) as fn(cg_color_t):f32
    return call(color)
}

anyptr g_CGColorGetConstantColor = null

pub fn cg_color_get_constant_color(core_foundation.cf_string_t color_name):cg_color_t {
    objc.cached_symbol(&g_CGColorGetConstantColor, LIBRARY, 'CGColorGetConstantColor')
    var call = (&g_CGColorGetConstantColor as anyptr) as fn(core_foundation.cf_string_t):cg_color_t
    return call(color_name)
}

anyptr g_CGColorCreateWithPattern = null

pub fn cg_color_create_with_pattern(cg_color_space_t space, cg_pattern_t pattern, ptr<f64> components):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateWithPattern, LIBRARY, 'CGColorCreateWithPattern')
    var call = (&g_CGColorCreateWithPattern as anyptr) as fn(cg_color_space_t, cg_pattern_t, ptr<f64>):cg_color_t
    return call(space, pattern, components)
}

anyptr g_CGColorCreateCopy = null

pub fn cg_color_create_copy(cg_color_t color):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateCopy, LIBRARY, 'CGColorCreateCopy')
    var call = (&g_CGColorCreateCopy as anyptr) as fn(cg_color_t):cg_color_t
    return call(color)
}

anyptr g_CGColorCreateCopyWithAlpha = null

pub fn cg_color_create_copy_with_alpha(cg_color_t color, f64 alpha):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateCopyWithAlpha, LIBRARY, 'CGColorCreateCopyWithAlpha')
    var call = (&g_CGColorCreateCopyWithAlpha as anyptr) as fn(cg_color_t, f64):cg_color_t
    return call(color, alpha)
}

anyptr g_CGColorCreateCopyByMatchingToColorSpace = null

pub fn cg_color_create_copy_by_matching_to_color_space(cg_color_space_t a0, cg_color_rendering_intent_t intent, cg_color_t color, core_foundation.cf_dictionary_t options):cg_color_t {
    objc.cached_symbol(&g_CGColorCreateCopyByMatchingToColorSpace, LIBRARY, 'CGColorCreateCopyByMatchingToColorSpace')
    var call = (&g_CGColorCreateCopyByMatchingToColorSpace as anyptr) as fn(cg_color_space_t, cg_color_rendering_intent_t, cg_color_t, core_foundation.cf_dictionary_t):cg_color_t
    return call(a0, intent, color, options)
}

anyptr g_CGColorRetain = null

pub fn cg_color_retain(cg_color_t color):cg_color_t {
    objc.cached_symbol(&g_CGColorRetain, LIBRARY, 'CGColorRetain')
    var call = (&g_CGColorRetain as anyptr) as fn(cg_color_t):cg_color_t
    return call(color)
}

anyptr g_CGColorRelease = null

pub fn cg_color_release(cg_color_t color) {
    objc.cached_symbol(&g_CGColorRelease, LIBRARY, 'CGColorRelease')
    var call = (&g_CGColorRelease as anyptr) as fn(cg_color_t):void
    call(color)
}

anyptr g_CGColorEqualToColor = null

pub fn cg_color_equal_to_color(cg_color_t color1, cg_color_t color2):bool {
    objc.cached_symbol(&g_CGColorEqualToColor, LIBRARY, 'CGColorEqualToColor')
    var call = (&g_CGColorEqualToColor as anyptr) as fn(cg_color_t, cg_color_t):bool
    return call(color1, color2)
}

anyptr g_CGColorGetNumberOfComponents = null

pub fn cg_color_get_number_of_components(cg_color_t color):u64 {
    objc.cached_symbol(&g_CGColorGetNumberOfComponents, LIBRARY, 'CGColorGetNumberOfComponents')
    var call = (&g_CGColorGetNumberOfComponents as anyptr) as fn(cg_color_t):u64
    return call(color)
}

anyptr g_CGColorGetComponents = null

pub fn cg_color_get_components(cg_color_t color):ptr<f64> {
    objc.cached_symbol(&g_CGColorGetComponents, LIBRARY, 'CGColorGetComponents')
    var call = (&g_CGColorGetComponents as anyptr) as fn(cg_color_t):ptr<f64>
    return call(color)
}

anyptr g_CGColorGetAlpha = null

pub fn cg_color_get_alpha(cg_color_t color):f64 {
    objc.cached_symbol(&g_CGColorGetAlpha, LIBRARY, 'CGColorGetAlpha')
    var call = (&g_CGColorGetAlpha as anyptr) as fn(cg_color_t):f64
    return call(color)
}

anyptr g_CGColorGetColorSpace = null

pub fn cg_color_get_color_space(cg_color_t color):cg_color_space_t {
    objc.cached_symbol(&g_CGColorGetColorSpace, LIBRARY, 'CGColorGetColorSpace')
    var call = (&g_CGColorGetColorSpace as anyptr) as fn(cg_color_t):cg_color_space_t
    return call(color)
}

anyptr g_CGColorGetPattern = null

pub fn cg_color_get_pattern(cg_color_t color):cg_pattern_t {
    objc.cached_symbol(&g_CGColorGetPattern, LIBRARY, 'CGColorGetPattern')
    var call = (&g_CGColorGetPattern as anyptr) as fn(cg_color_t):cg_pattern_t
    return call(color)
}

anyptr g_CGColorGetTypeID = null

pub fn cg_color_get_type_id():u64 {
    objc.cached_symbol(&g_CGColorGetTypeID, LIBRARY, 'CGColorGetTypeID')
    var call = (&g_CGColorGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCGColorWhite = null

pub fn cg_color_white():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorWhite, LIBRARY, 'kCGColorWhite') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorBlack = null

pub fn cg_color_black():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorBlack, LIBRARY, 'kCGColorBlack') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorClear = null

pub fn cg_color_clear():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorClear, LIBRARY, 'kCGColorClear') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGFontGetTypeID = null

pub fn cg_font_get_type_id():u64 {
    objc.cached_symbol(&g_CGFontGetTypeID, LIBRARY, 'CGFontGetTypeID')
    var call = (&g_CGFontGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGFontCreateWithDataProvider = null

pub fn cg_font_create_with_data_provider(cg_data_provider_t provider):cg_font_t {
    objc.cached_symbol(&g_CGFontCreateWithDataProvider, LIBRARY, 'CGFontCreateWithDataProvider')
    var call = (&g_CGFontCreateWithDataProvider as anyptr) as fn(cg_data_provider_t):cg_font_t
    return call(provider)
}

anyptr g_CGFontCreateWithFontName = null

pub fn cg_font_create_with_font_name(core_foundation.cf_string_t name):cg_font_t {
    objc.cached_symbol(&g_CGFontCreateWithFontName, LIBRARY, 'CGFontCreateWithFontName')
    var call = (&g_CGFontCreateWithFontName as anyptr) as fn(core_foundation.cf_string_t):cg_font_t
    return call(name)
}

anyptr g_CGFontCreateCopyWithVariations = null

pub fn cg_font_create_copy_with_variations(cg_font_t font, core_foundation.cf_dictionary_t variations):cg_font_t {
    objc.cached_symbol(&g_CGFontCreateCopyWithVariations, LIBRARY, 'CGFontCreateCopyWithVariations')
    var call = (&g_CGFontCreateCopyWithVariations as anyptr) as fn(cg_font_t, core_foundation.cf_dictionary_t):cg_font_t
    return call(font, variations)
}

anyptr g_CGFontRetain = null

pub fn cg_font_retain(cg_font_t font):cg_font_t {
    objc.cached_symbol(&g_CGFontRetain, LIBRARY, 'CGFontRetain')
    var call = (&g_CGFontRetain as anyptr) as fn(cg_font_t):cg_font_t
    return call(font)
}

anyptr g_CGFontRelease = null

pub fn cg_font_release(cg_font_t font) {
    objc.cached_symbol(&g_CGFontRelease, LIBRARY, 'CGFontRelease')
    var call = (&g_CGFontRelease as anyptr) as fn(cg_font_t):void
    call(font)
}

anyptr g_CGFontGetNumberOfGlyphs = null

pub fn cg_font_get_number_of_glyphs(cg_font_t font):u64 {
    objc.cached_symbol(&g_CGFontGetNumberOfGlyphs, LIBRARY, 'CGFontGetNumberOfGlyphs')
    var call = (&g_CGFontGetNumberOfGlyphs as anyptr) as fn(cg_font_t):u64
    return call(font)
}

anyptr g_CGFontGetUnitsPerEm = null

pub fn cg_font_get_units_per_em(cg_font_t font):i32 {
    objc.cached_symbol(&g_CGFontGetUnitsPerEm, LIBRARY, 'CGFontGetUnitsPerEm')
    var call = (&g_CGFontGetUnitsPerEm as anyptr) as fn(cg_font_t):i32
    return call(font)
}

anyptr g_CGFontCopyPostScriptName = null

pub fn cg_font_copy_post_script_name(cg_font_t font):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGFontCopyPostScriptName, LIBRARY, 'CGFontCopyPostScriptName')
    var call = (&g_CGFontCopyPostScriptName as anyptr) as fn(cg_font_t):core_foundation.cf_string_t
    return call(font)
}

anyptr g_CGFontCopyFullName = null

pub fn cg_font_copy_full_name(cg_font_t font):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGFontCopyFullName, LIBRARY, 'CGFontCopyFullName')
    var call = (&g_CGFontCopyFullName as anyptr) as fn(cg_font_t):core_foundation.cf_string_t
    return call(font)
}

anyptr g_CGFontGetAscent = null

pub fn cg_font_get_ascent(cg_font_t font):i32 {
    objc.cached_symbol(&g_CGFontGetAscent, LIBRARY, 'CGFontGetAscent')
    var call = (&g_CGFontGetAscent as anyptr) as fn(cg_font_t):i32
    return call(font)
}

anyptr g_CGFontGetDescent = null

pub fn cg_font_get_descent(cg_font_t font):i32 {
    objc.cached_symbol(&g_CGFontGetDescent, LIBRARY, 'CGFontGetDescent')
    var call = (&g_CGFontGetDescent as anyptr) as fn(cg_font_t):i32
    return call(font)
}

anyptr g_CGFontGetLeading = null

pub fn cg_font_get_leading(cg_font_t font):i32 {
    objc.cached_symbol(&g_CGFontGetLeading, LIBRARY, 'CGFontGetLeading')
    var call = (&g_CGFontGetLeading as anyptr) as fn(cg_font_t):i32
    return call(font)
}

anyptr g_CGFontGetCapHeight = null

pub fn cg_font_get_cap_height(cg_font_t font):i32 {
    objc.cached_symbol(&g_CGFontGetCapHeight, LIBRARY, 'CGFontGetCapHeight')
    var call = (&g_CGFontGetCapHeight as anyptr) as fn(cg_font_t):i32
    return call(font)
}

anyptr g_CGFontGetXHeight = null

pub fn cg_font_get_x_height(cg_font_t font):i32 {
    objc.cached_symbol(&g_CGFontGetXHeight, LIBRARY, 'CGFontGetXHeight')
    var call = (&g_CGFontGetXHeight as anyptr) as fn(cg_font_t):i32
    return call(font)
}

anyptr g_CGFontGetFontBBox = null

pub fn cg_font_get_font_b_box(cg_font_t font):objc.rect_t {
    objc.cached_symbol(&g_CGFontGetFontBBox, LIBRARY, 'CGFontGetFontBBox')
    var call = (&g_CGFontGetFontBBox as anyptr) as fn(cg_font_t):objc.rect_t
    return call(font)
}

anyptr g_CGFontGetItalicAngle = null

pub fn cg_font_get_italic_angle(cg_font_t font):f64 {
    objc.cached_symbol(&g_CGFontGetItalicAngle, LIBRARY, 'CGFontGetItalicAngle')
    var call = (&g_CGFontGetItalicAngle as anyptr) as fn(cg_font_t):f64
    return call(font)
}

anyptr g_CGFontGetStemV = null

pub fn cg_font_get_stem_v(cg_font_t font):f64 {
    objc.cached_symbol(&g_CGFontGetStemV, LIBRARY, 'CGFontGetStemV')
    var call = (&g_CGFontGetStemV as anyptr) as fn(cg_font_t):f64
    return call(font)
}

anyptr g_CGFontCopyVariationAxes = null

pub fn cg_font_copy_variation_axes(cg_font_t font):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGFontCopyVariationAxes, LIBRARY, 'CGFontCopyVariationAxes')
    var call = (&g_CGFontCopyVariationAxes as anyptr) as fn(cg_font_t):core_foundation.cf_array_t
    return call(font)
}

anyptr g_CGFontCopyVariations = null

pub fn cg_font_copy_variations(cg_font_t font):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGFontCopyVariations, LIBRARY, 'CGFontCopyVariations')
    var call = (&g_CGFontCopyVariations as anyptr) as fn(cg_font_t):core_foundation.cf_dictionary_t
    return call(font)
}

anyptr g_CGFontGetGlyphAdvances = null

pub fn cg_font_get_glyph_advances(cg_font_t font, ptr<u16> glyphs, u64 count, ptr<i32> advances):bool {
    objc.cached_symbol(&g_CGFontGetGlyphAdvances, LIBRARY, 'CGFontGetGlyphAdvances')
    var call = (&g_CGFontGetGlyphAdvances as anyptr) as fn(cg_font_t, ptr<u16>, u64, ptr<i32>):bool
    return call(font, glyphs, count, advances)
}

anyptr g_CGFontGetGlyphBBoxes = null

pub fn cg_font_get_glyph_b_boxes(cg_font_t font, ptr<u16> glyphs, u64 count, ptr<objc.rect_t> bboxes):bool {
    objc.cached_symbol(&g_CGFontGetGlyphBBoxes, LIBRARY, 'CGFontGetGlyphBBoxes')
    var call = (&g_CGFontGetGlyphBBoxes as anyptr) as fn(cg_font_t, ptr<u16>, u64, ptr<objc.rect_t>):bool
    return call(font, glyphs, count, bboxes)
}

anyptr g_CGFontGetGlyphWithGlyphName = null

pub fn cg_font_get_glyph_with_glyph_name(cg_font_t font, core_foundation.cf_string_t name):u16 {
    objc.cached_symbol(&g_CGFontGetGlyphWithGlyphName, LIBRARY, 'CGFontGetGlyphWithGlyphName')
    var call = (&g_CGFontGetGlyphWithGlyphName as anyptr) as fn(cg_font_t, core_foundation.cf_string_t):u16
    return call(font, name)
}

anyptr g_CGFontCopyGlyphNameForGlyph = null

pub fn cg_font_copy_glyph_name_for_glyph(cg_font_t font, u16 glyph):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGFontCopyGlyphNameForGlyph, LIBRARY, 'CGFontCopyGlyphNameForGlyph')
    var call = (&g_CGFontCopyGlyphNameForGlyph as anyptr) as fn(cg_font_t, u16):core_foundation.cf_string_t
    return call(font, glyph)
}

anyptr g_CGFontCanCreatePostScriptSubset = null

pub fn cg_font_can_create_post_script_subset(cg_font_t font, cg_font_post_script_format_t format):bool {
    objc.cached_symbol(&g_CGFontCanCreatePostScriptSubset, LIBRARY, 'CGFontCanCreatePostScriptSubset')
    var call = (&g_CGFontCanCreatePostScriptSubset as anyptr) as fn(cg_font_t, cg_font_post_script_format_t):bool
    return call(font, format)
}

anyptr g_CGFontCreatePostScriptSubset = null

pub fn cg_font_create_post_script_subset(cg_font_t font, core_foundation.cf_string_t subset_name, cg_font_post_script_format_t format, ptr<u16> glyphs, u64 count, ptr<u16> encoding):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CGFontCreatePostScriptSubset, LIBRARY, 'CGFontCreatePostScriptSubset')
    var call = (&g_CGFontCreatePostScriptSubset as anyptr) as fn(cg_font_t, core_foundation.cf_string_t, cg_font_post_script_format_t, ptr<u16>, u64, ptr<u16>):core_foundation.cf_data_t
    return call(font, subset_name, format, glyphs, count, encoding)
}

anyptr g_CGFontCreatePostScriptEncoding = null

pub fn cg_font_create_post_script_encoding(cg_font_t font, ptr<u16> encoding):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CGFontCreatePostScriptEncoding, LIBRARY, 'CGFontCreatePostScriptEncoding')
    var call = (&g_CGFontCreatePostScriptEncoding as anyptr) as fn(cg_font_t, ptr<u16>):core_foundation.cf_data_t
    return call(font, encoding)
}

anyptr g_CGFontCopyTableTags = null

pub fn cg_font_copy_table_tags(cg_font_t font):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGFontCopyTableTags, LIBRARY, 'CGFontCopyTableTags')
    var call = (&g_CGFontCopyTableTags as anyptr) as fn(cg_font_t):core_foundation.cf_array_t
    return call(font)
}

anyptr g_CGFontCopyTableForTag = null

pub fn cg_font_copy_table_for_tag(cg_font_t font, u32 tag):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CGFontCopyTableForTag, LIBRARY, 'CGFontCopyTableForTag')
    var call = (&g_CGFontCopyTableForTag as anyptr) as fn(cg_font_t, u32):core_foundation.cf_data_t
    return call(font, tag)
}

anyptr g_kCGFontVariationAxisName = null

pub fn cg_font_variation_axis_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGFontVariationAxisName, LIBRARY, 'kCGFontVariationAxisName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGFontVariationAxisMinValue = null

pub fn cg_font_variation_axis_min_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGFontVariationAxisMinValue, LIBRARY, 'kCGFontVariationAxisMinValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGFontVariationAxisMaxValue = null

pub fn cg_font_variation_axis_max_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGFontVariationAxisMaxValue, LIBRARY, 'kCGFontVariationAxisMaxValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGFontVariationAxisDefaultValue = null

pub fn cg_font_variation_axis_default_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGFontVariationAxisDefaultValue, LIBRARY, 'kCGFontVariationAxisDefaultValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGGradientGetTypeID = null

pub fn cg_gradient_get_type_id():u64 {
    objc.cached_symbol(&g_CGGradientGetTypeID, LIBRARY, 'CGGradientGetTypeID')
    var call = (&g_CGGradientGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGGradientCreateWithColorComponents = null

pub fn cg_gradient_create_with_color_components(cg_color_space_t space, ptr<f64> components, ptr<f64> locations, u64 count):cg_gradient_t {
    objc.cached_symbol(&g_CGGradientCreateWithColorComponents, LIBRARY, 'CGGradientCreateWithColorComponents')
    var call = (&g_CGGradientCreateWithColorComponents as anyptr) as fn(cg_color_space_t, ptr<f64>, ptr<f64>, u64):cg_gradient_t
    return call(space, components, locations, count)
}

anyptr g_CGGradientCreateWithContentHeadroom = null

pub fn cg_gradient_create_with_content_headroom(f32 headroom, cg_color_space_t space, ptr<f64> components, ptr<f64> locations, u64 count):cg_gradient_t { // macOS 26
    objc.cached_symbol(&g_CGGradientCreateWithContentHeadroom, LIBRARY, 'CGGradientCreateWithContentHeadroom')
    var call = (&g_CGGradientCreateWithContentHeadroom as anyptr) as fn(f32, cg_color_space_t, ptr<f64>, ptr<f64>, u64):cg_gradient_t
    return call(headroom, space, components, locations, count)
}

anyptr g_CGGradientCreateWithColors = null

pub fn cg_gradient_create_with_colors(cg_color_space_t space, core_foundation.cf_array_t colors, ptr<f64> locations):cg_gradient_t {
    objc.cached_symbol(&g_CGGradientCreateWithColors, LIBRARY, 'CGGradientCreateWithColors')
    var call = (&g_CGGradientCreateWithColors as anyptr) as fn(cg_color_space_t, core_foundation.cf_array_t, ptr<f64>):cg_gradient_t
    return call(space, colors, locations)
}

anyptr g_CGGradientRetain = null

pub fn cg_gradient_retain(cg_gradient_t gradient):cg_gradient_t {
    objc.cached_symbol(&g_CGGradientRetain, LIBRARY, 'CGGradientRetain')
    var call = (&g_CGGradientRetain as anyptr) as fn(cg_gradient_t):cg_gradient_t
    return call(gradient)
}

anyptr g_CGGradientRelease = null

pub fn cg_gradient_release(cg_gradient_t gradient) {
    objc.cached_symbol(&g_CGGradientRelease, LIBRARY, 'CGGradientRelease')
    var call = (&g_CGGradientRelease as anyptr) as fn(cg_gradient_t):void
    call(gradient)
}

anyptr g_CGGradientGetContentHeadroom = null

pub fn cg_gradient_get_content_headroom(cg_gradient_t gradient):f32 { // macOS 26
    objc.cached_symbol(&g_CGGradientGetContentHeadroom, LIBRARY, 'CGGradientGetContentHeadroom')
    var call = (&g_CGGradientGetContentHeadroom as anyptr) as fn(cg_gradient_t):f32
    return call(gradient)
}

anyptr g_CGImageGetTypeID = null

pub fn cg_image_get_type_id():u64 {
    objc.cached_symbol(&g_CGImageGetTypeID, LIBRARY, 'CGImageGetTypeID')
    var call = (&g_CGImageGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGImageCreate = null

pub fn cg_image_create(u64 width, u64 height, u64 bits_per_component, u64 bits_per_pixel, u64 bytes_per_row, cg_color_space_t space, cg_bitmap_info_t bitmap_info, cg_data_provider_t provider, ptr<f64> decode, bool should_interpolate, cg_color_rendering_intent_t intent):cg_image_t {
    objc.cached_symbol(&g_CGImageCreate, LIBRARY, 'CGImageCreate')
    var call = (&g_CGImageCreate as anyptr) as fn(u64, u64, u64, u64, u64, cg_color_space_t, cg_bitmap_info_t, cg_data_provider_t, ptr<f64>, bool, cg_color_rendering_intent_t):cg_image_t
    return call(width, height, bits_per_component, bits_per_pixel, bytes_per_row, space, bitmap_info, provider, decode, should_interpolate, intent)
}

anyptr g_CGImageMaskCreate = null

pub fn cg_image_mask_create(u64 width, u64 height, u64 bits_per_component, u64 bits_per_pixel, u64 bytes_per_row, cg_data_provider_t provider, ptr<f64> decode, bool should_interpolate):cg_image_t {
    objc.cached_symbol(&g_CGImageMaskCreate, LIBRARY, 'CGImageMaskCreate')
    var call = (&g_CGImageMaskCreate as anyptr) as fn(u64, u64, u64, u64, u64, cg_data_provider_t, ptr<f64>, bool):cg_image_t
    return call(width, height, bits_per_component, bits_per_pixel, bytes_per_row, provider, decode, should_interpolate)
}

anyptr g_CGImageCreateCopy = null

pub fn cg_image_create_copy(cg_image_t image):cg_image_t {
    objc.cached_symbol(&g_CGImageCreateCopy, LIBRARY, 'CGImageCreateCopy')
    var call = (&g_CGImageCreateCopy as anyptr) as fn(cg_image_t):cg_image_t
    return call(image)
}

anyptr g_CGImageCreateWithJPEGDataProvider = null

pub fn cg_image_create_with_jpeg_data_provider(cg_data_provider_t source, ptr<f64> decode, bool should_interpolate, cg_color_rendering_intent_t intent):cg_image_t {
    objc.cached_symbol(&g_CGImageCreateWithJPEGDataProvider, LIBRARY, 'CGImageCreateWithJPEGDataProvider')
    var call = (&g_CGImageCreateWithJPEGDataProvider as anyptr) as fn(cg_data_provider_t, ptr<f64>, bool, cg_color_rendering_intent_t):cg_image_t
    return call(source, decode, should_interpolate, intent)
}

anyptr g_CGImageCreateWithPNGDataProvider = null

pub fn cg_image_create_with_png_data_provider(cg_data_provider_t source, ptr<f64> decode, bool should_interpolate, cg_color_rendering_intent_t intent):cg_image_t {
    objc.cached_symbol(&g_CGImageCreateWithPNGDataProvider, LIBRARY, 'CGImageCreateWithPNGDataProvider')
    var call = (&g_CGImageCreateWithPNGDataProvider as anyptr) as fn(cg_data_provider_t, ptr<f64>, bool, cg_color_rendering_intent_t):cg_image_t
    return call(source, decode, should_interpolate, intent)
}

anyptr g_CGImageCreateWithImageInRect = null

pub fn cg_image_create_with_image_in_rect(cg_image_t image, objc.rect_t rect):cg_image_t {
    objc.cached_symbol(&g_CGImageCreateWithImageInRect, LIBRARY, 'CGImageCreateWithImageInRect')
    var call = (&g_CGImageCreateWithImageInRect as anyptr) as fn(cg_image_t, objc.rect_t):cg_image_t
    return call(image, rect)
}

anyptr g_CGImageCreateWithMask = null

pub fn cg_image_create_with_mask(cg_image_t image, cg_image_t mask):cg_image_t {
    objc.cached_symbol(&g_CGImageCreateWithMask, LIBRARY, 'CGImageCreateWithMask')
    var call = (&g_CGImageCreateWithMask as anyptr) as fn(cg_image_t, cg_image_t):cg_image_t
    return call(image, mask)
}

anyptr g_CGImageCreateWithMaskingColors = null

pub fn cg_image_create_with_masking_colors(cg_image_t image, ptr<f64> components):cg_image_t {
    objc.cached_symbol(&g_CGImageCreateWithMaskingColors, LIBRARY, 'CGImageCreateWithMaskingColors')
    var call = (&g_CGImageCreateWithMaskingColors as anyptr) as fn(cg_image_t, ptr<f64>):cg_image_t
    return call(image, components)
}

anyptr g_CGImageCreateCopyWithColorSpace = null

pub fn cg_image_create_copy_with_color_space(cg_image_t image, cg_color_space_t space):cg_image_t {
    objc.cached_symbol(&g_CGImageCreateCopyWithColorSpace, LIBRARY, 'CGImageCreateCopyWithColorSpace')
    var call = (&g_CGImageCreateCopyWithColorSpace as anyptr) as fn(cg_image_t, cg_color_space_t):cg_image_t
    return call(image, space)
}

anyptr g_CGImageCreateWithContentHeadroom = null

pub fn cg_image_create_with_content_headroom(f32 headroom, u64 width, u64 height, u64 bits_per_component, u64 bits_per_pixel, u64 bytes_per_row, cg_color_space_t space, cg_bitmap_info_t bitmap_info, cg_data_provider_t provider, ptr<f64> decode, bool should_interpolate, cg_color_rendering_intent_t intent):cg_image_t { // macOS 15
    objc.cached_symbol(&g_CGImageCreateWithContentHeadroom, LIBRARY, 'CGImageCreateWithContentHeadroom')
    var call = (&g_CGImageCreateWithContentHeadroom as anyptr) as fn(f32, u64, u64, u64, u64, u64, cg_color_space_t, cg_bitmap_info_t, cg_data_provider_t, ptr<f64>, bool, cg_color_rendering_intent_t):cg_image_t
    return call(headroom, width, height, bits_per_component, bits_per_pixel, bytes_per_row, space, bitmap_info, provider, decode, should_interpolate, intent)
}

anyptr g_CGImageCreateCopyWithContentHeadroom = null

pub fn cg_image_create_copy_with_content_headroom(f32 headroom, cg_image_t image):cg_image_t { // macOS 15
    objc.cached_symbol(&g_CGImageCreateCopyWithContentHeadroom, LIBRARY, 'CGImageCreateCopyWithContentHeadroom')
    var call = (&g_CGImageCreateCopyWithContentHeadroom as anyptr) as fn(f32, cg_image_t):cg_image_t
    return call(headroom, image)
}

anyptr g_kCGDefaultHDRImageContentHeadroom = null

pub fn cg_default_hdr_image_content_headroom():f32 { // macOS 15
    return *(objc.cached_symbol(&g_kCGDefaultHDRImageContentHeadroom, LIBRARY, 'kCGDefaultHDRImageContentHeadroom') as ptr<f32>)
}

anyptr g_CGImageGetContentHeadroom = null

pub fn cg_image_get_content_headroom(cg_image_t image):f32 { // macOS 15
    objc.cached_symbol(&g_CGImageGetContentHeadroom, LIBRARY, 'CGImageGetContentHeadroom')
    var call = (&g_CGImageGetContentHeadroom as anyptr) as fn(cg_image_t):f32
    return call(image)
}

anyptr g_CGImageCalculateContentHeadroom = null

pub fn cg_image_calculate_content_headroom(cg_image_t image):f32 { // macOS 26
    objc.cached_symbol(&g_CGImageCalculateContentHeadroom, LIBRARY, 'CGImageCalculateContentHeadroom')
    var call = (&g_CGImageCalculateContentHeadroom as anyptr) as fn(cg_image_t):f32
    return call(image)
}

anyptr g_CGImageGetContentAverageLightLevel = null

pub fn cg_image_get_content_average_light_level(cg_image_t image):f32 { // macOS 26
    objc.cached_symbol(&g_CGImageGetContentAverageLightLevel, LIBRARY, 'CGImageGetContentAverageLightLevel')
    var call = (&g_CGImageGetContentAverageLightLevel as anyptr) as fn(cg_image_t):f32
    return call(image)
}

anyptr g_CGImageCalculateContentAverageLightLevel = null

pub fn cg_image_calculate_content_average_light_level(cg_image_t image):f32 { // macOS 26
    objc.cached_symbol(&g_CGImageCalculateContentAverageLightLevel, LIBRARY, 'CGImageCalculateContentAverageLightLevel')
    var call = (&g_CGImageCalculateContentAverageLightLevel as anyptr) as fn(cg_image_t):f32
    return call(image)
}

anyptr g_CGImageCreateCopyWithContentAverageLightLevel = null

pub fn cg_image_create_copy_with_content_average_light_level(cg_image_t image, f32 avll):cg_image_t { // macOS 26
    objc.cached_symbol(&g_CGImageCreateCopyWithContentAverageLightLevel, LIBRARY, 'CGImageCreateCopyWithContentAverageLightLevel')
    var call = (&g_CGImageCreateCopyWithContentAverageLightLevel as anyptr) as fn(cg_image_t, f32):cg_image_t
    return call(image, avll)
}

anyptr g_CGImageCreateCopyWithCalculatedHDRStats = null

pub fn cg_image_create_copy_with_calculated_hdr_stats(cg_image_t image):cg_image_t { // macOS 26
    objc.cached_symbol(&g_CGImageCreateCopyWithCalculatedHDRStats, LIBRARY, 'CGImageCreateCopyWithCalculatedHDRStats')
    var call = (&g_CGImageCreateCopyWithCalculatedHDRStats as anyptr) as fn(cg_image_t):cg_image_t
    return call(image)
}

anyptr g_CGImageRetain = null

pub fn cg_image_retain(cg_image_t image):cg_image_t {
    objc.cached_symbol(&g_CGImageRetain, LIBRARY, 'CGImageRetain')
    var call = (&g_CGImageRetain as anyptr) as fn(cg_image_t):cg_image_t
    return call(image)
}

anyptr g_CGImageRelease = null

pub fn cg_image_release(cg_image_t image) {
    objc.cached_symbol(&g_CGImageRelease, LIBRARY, 'CGImageRelease')
    var call = (&g_CGImageRelease as anyptr) as fn(cg_image_t):void
    call(image)
}

anyptr g_CGImageIsMask = null

pub fn cg_image_is_mask(cg_image_t image):bool {
    objc.cached_symbol(&g_CGImageIsMask, LIBRARY, 'CGImageIsMask')
    var call = (&g_CGImageIsMask as anyptr) as fn(cg_image_t):bool
    return call(image)
}

anyptr g_CGImageGetWidth = null

pub fn cg_image_get_width(cg_image_t image):u64 {
    objc.cached_symbol(&g_CGImageGetWidth, LIBRARY, 'CGImageGetWidth')
    var call = (&g_CGImageGetWidth as anyptr) as fn(cg_image_t):u64
    return call(image)
}

anyptr g_CGImageGetHeight = null

pub fn cg_image_get_height(cg_image_t image):u64 {
    objc.cached_symbol(&g_CGImageGetHeight, LIBRARY, 'CGImageGetHeight')
    var call = (&g_CGImageGetHeight as anyptr) as fn(cg_image_t):u64
    return call(image)
}

anyptr g_CGImageGetBitsPerComponent = null

pub fn cg_image_get_bits_per_component(cg_image_t image):u64 {
    objc.cached_symbol(&g_CGImageGetBitsPerComponent, LIBRARY, 'CGImageGetBitsPerComponent')
    var call = (&g_CGImageGetBitsPerComponent as anyptr) as fn(cg_image_t):u64
    return call(image)
}

anyptr g_CGImageGetBitsPerPixel = null

pub fn cg_image_get_bits_per_pixel(cg_image_t image):u64 {
    objc.cached_symbol(&g_CGImageGetBitsPerPixel, LIBRARY, 'CGImageGetBitsPerPixel')
    var call = (&g_CGImageGetBitsPerPixel as anyptr) as fn(cg_image_t):u64
    return call(image)
}

anyptr g_CGImageGetBytesPerRow = null

pub fn cg_image_get_bytes_per_row(cg_image_t image):u64 {
    objc.cached_symbol(&g_CGImageGetBytesPerRow, LIBRARY, 'CGImageGetBytesPerRow')
    var call = (&g_CGImageGetBytesPerRow as anyptr) as fn(cg_image_t):u64
    return call(image)
}

anyptr g_CGImageGetColorSpace = null

pub fn cg_image_get_color_space(cg_image_t image):cg_color_space_t {
    objc.cached_symbol(&g_CGImageGetColorSpace, LIBRARY, 'CGImageGetColorSpace')
    var call = (&g_CGImageGetColorSpace as anyptr) as fn(cg_image_t):cg_color_space_t
    return call(image)
}

anyptr g_CGImageGetAlphaInfo = null

pub fn cg_image_get_alpha_info(cg_image_t image):cg_image_alpha_info_t {
    objc.cached_symbol(&g_CGImageGetAlphaInfo, LIBRARY, 'CGImageGetAlphaInfo')
    var call = (&g_CGImageGetAlphaInfo as anyptr) as fn(cg_image_t):cg_image_alpha_info_t
    return call(image)
}

anyptr g_CGImageGetDataProvider = null

pub fn cg_image_get_data_provider(cg_image_t image):cg_data_provider_t {
    objc.cached_symbol(&g_CGImageGetDataProvider, LIBRARY, 'CGImageGetDataProvider')
    var call = (&g_CGImageGetDataProvider as anyptr) as fn(cg_image_t):cg_data_provider_t
    return call(image)
}

anyptr g_CGImageGetDecode = null

pub fn cg_image_get_decode(cg_image_t image):ptr<f64> {
    objc.cached_symbol(&g_CGImageGetDecode, LIBRARY, 'CGImageGetDecode')
    var call = (&g_CGImageGetDecode as anyptr) as fn(cg_image_t):ptr<f64>
    return call(image)
}

anyptr g_CGImageGetShouldInterpolate = null

pub fn cg_image_get_should_interpolate(cg_image_t image):bool {
    objc.cached_symbol(&g_CGImageGetShouldInterpolate, LIBRARY, 'CGImageGetShouldInterpolate')
    var call = (&g_CGImageGetShouldInterpolate as anyptr) as fn(cg_image_t):bool
    return call(image)
}

anyptr g_CGImageGetRenderingIntent = null

pub fn cg_image_get_rendering_intent(cg_image_t image):cg_color_rendering_intent_t {
    objc.cached_symbol(&g_CGImageGetRenderingIntent, LIBRARY, 'CGImageGetRenderingIntent')
    var call = (&g_CGImageGetRenderingIntent as anyptr) as fn(cg_image_t):cg_color_rendering_intent_t
    return call(image)
}

anyptr g_CGImageGetBitmapInfo = null

pub fn cg_image_get_bitmap_info(cg_image_t image):cg_bitmap_info_t {
    objc.cached_symbol(&g_CGImageGetBitmapInfo, LIBRARY, 'CGImageGetBitmapInfo')
    var call = (&g_CGImageGetBitmapInfo as anyptr) as fn(cg_image_t):cg_bitmap_info_t
    return call(image)
}

anyptr g_CGImageGetByteOrderInfo = null

pub fn cg_image_get_byte_order_info(cg_image_t image):cg_image_byte_order_info_t {
    objc.cached_symbol(&g_CGImageGetByteOrderInfo, LIBRARY, 'CGImageGetByteOrderInfo')
    var call = (&g_CGImageGetByteOrderInfo as anyptr) as fn(cg_image_t):cg_image_byte_order_info_t
    return call(image)
}

anyptr g_CGImageGetPixelFormatInfo = null

pub fn cg_image_get_pixel_format_info(cg_image_t image):cg_image_pixel_format_info_t {
    objc.cached_symbol(&g_CGImageGetPixelFormatInfo, LIBRARY, 'CGImageGetPixelFormatInfo')
    var call = (&g_CGImageGetPixelFormatInfo as anyptr) as fn(cg_image_t):cg_image_pixel_format_info_t
    return call(image)
}

anyptr g_CGImageShouldToneMap = null

pub fn cg_image_should_tone_map(cg_image_t image):bool { // macOS 15
    objc.cached_symbol(&g_CGImageShouldToneMap, LIBRARY, 'CGImageShouldToneMap')
    var call = (&g_CGImageShouldToneMap as anyptr) as fn(cg_image_t):bool
    return call(image)
}

anyptr g_CGImageContainsImageSpecificToneMappingMetadata = null

pub fn cg_image_contains_image_specific_tone_mapping_metadata(cg_image_t image):bool { // macOS 15
    objc.cached_symbol(&g_CGImageContainsImageSpecificToneMappingMetadata, LIBRARY, 'CGImageContainsImageSpecificToneMappingMetadata')
    var call = (&g_CGImageContainsImageSpecificToneMappingMetadata as anyptr) as fn(cg_image_t):bool
    return call(image)
}

anyptr g_CGImageGetUTType = null

pub fn cg_image_get_ut_type(cg_image_t image):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGImageGetUTType, LIBRARY, 'CGImageGetUTType')
    var call = (&g_CGImageGetUTType as anyptr) as fn(cg_image_t):core_foundation.cf_string_t
    return call(image)
}

anyptr g_CGPathGetTypeID = null

pub fn cg_path_get_type_id():u64 {
    objc.cached_symbol(&g_CGPathGetTypeID, LIBRARY, 'CGPathGetTypeID')
    var call = (&g_CGPathGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGPathCreateMutable = null

pub fn cg_path_create_mutable():cg_mutable_path_t {
    objc.cached_symbol(&g_CGPathCreateMutable, LIBRARY, 'CGPathCreateMutable')
    var call = (&g_CGPathCreateMutable as anyptr) as fn():cg_mutable_path_t
    return call()
}

anyptr g_CGPathCreateCopy = null

pub fn cg_path_create_copy(cg_path_t path):cg_path_t {
    objc.cached_symbol(&g_CGPathCreateCopy, LIBRARY, 'CGPathCreateCopy')
    var call = (&g_CGPathCreateCopy as anyptr) as fn(cg_path_t):cg_path_t
    return call(path)
}

anyptr g_CGPathCreateCopyByTransformingPath = null

pub fn cg_path_create_copy_by_transforming_path(cg_path_t path, ptr<core_foundation.cg_affine_transform_t> transform):cg_path_t {
    objc.cached_symbol(&g_CGPathCreateCopyByTransformingPath, LIBRARY, 'CGPathCreateCopyByTransformingPath')
    var call = (&g_CGPathCreateCopyByTransformingPath as anyptr) as fn(cg_path_t, ptr<core_foundation.cg_affine_transform_t>):cg_path_t
    return call(path, transform)
}

anyptr g_CGPathCreateMutableCopy = null

pub fn cg_path_create_mutable_copy(cg_path_t path):cg_mutable_path_t {
    objc.cached_symbol(&g_CGPathCreateMutableCopy, LIBRARY, 'CGPathCreateMutableCopy')
    var call = (&g_CGPathCreateMutableCopy as anyptr) as fn(cg_path_t):cg_mutable_path_t
    return call(path)
}

anyptr g_CGPathCreateMutableCopyByTransformingPath = null

pub fn cg_path_create_mutable_copy_by_transforming_path(cg_path_t path, ptr<core_foundation.cg_affine_transform_t> transform):cg_mutable_path_t {
    objc.cached_symbol(&g_CGPathCreateMutableCopyByTransformingPath, LIBRARY, 'CGPathCreateMutableCopyByTransformingPath')
    var call = (&g_CGPathCreateMutableCopyByTransformingPath as anyptr) as fn(cg_path_t, ptr<core_foundation.cg_affine_transform_t>):cg_mutable_path_t
    return call(path, transform)
}

anyptr g_CGPathCreateWithRect = null

pub fn cg_path_create_with_rect(objc.rect_t rect, ptr<core_foundation.cg_affine_transform_t> transform):cg_path_t {
    objc.cached_symbol(&g_CGPathCreateWithRect, LIBRARY, 'CGPathCreateWithRect')
    var call = (&g_CGPathCreateWithRect as anyptr) as fn(objc.rect_t, ptr<core_foundation.cg_affine_transform_t>):cg_path_t
    return call(rect, transform)
}

anyptr g_CGPathCreateWithEllipseInRect = null

pub fn cg_path_create_with_ellipse_in_rect(objc.rect_t rect, ptr<core_foundation.cg_affine_transform_t> transform):cg_path_t {
    objc.cached_symbol(&g_CGPathCreateWithEllipseInRect, LIBRARY, 'CGPathCreateWithEllipseInRect')
    var call = (&g_CGPathCreateWithEllipseInRect as anyptr) as fn(objc.rect_t, ptr<core_foundation.cg_affine_transform_t>):cg_path_t
    return call(rect, transform)
}

anyptr g_CGPathCreateWithRoundedRect = null

pub fn cg_path_create_with_rounded_rect(objc.rect_t rect, f64 corner_width, f64 corner_height, ptr<core_foundation.cg_affine_transform_t> transform):cg_path_t {
    objc.cached_symbol(&g_CGPathCreateWithRoundedRect, LIBRARY, 'CGPathCreateWithRoundedRect')
    var call = (&g_CGPathCreateWithRoundedRect as anyptr) as fn(objc.rect_t, f64, f64, ptr<core_foundation.cg_affine_transform_t>):cg_path_t
    return call(rect, corner_width, corner_height, transform)
}

anyptr g_CGPathAddRoundedRect = null

pub fn cg_path_add_rounded_rect(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> transform, objc.rect_t rect, f64 corner_width, f64 corner_height) {
    objc.cached_symbol(&g_CGPathAddRoundedRect, LIBRARY, 'CGPathAddRoundedRect')
    var call = (&g_CGPathAddRoundedRect as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, objc.rect_t, f64, f64):void
    call(path, transform, rect, corner_width, corner_height)
}

anyptr g_CGPathCreateCopyByDashingPath = null

pub fn cg_path_create_copy_by_dashing_path(cg_path_t path, ptr<core_foundation.cg_affine_transform_t> transform, f64 phase, ptr<f64> lengths, u64 count):cg_path_t {
    objc.cached_symbol(&g_CGPathCreateCopyByDashingPath, LIBRARY, 'CGPathCreateCopyByDashingPath')
    var call = (&g_CGPathCreateCopyByDashingPath as anyptr) as fn(cg_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, ptr<f64>, u64):cg_path_t
    return call(path, transform, phase, lengths, count)
}

anyptr g_CGPathCreateCopyByStrokingPath = null

pub fn cg_path_create_copy_by_stroking_path(cg_path_t path, ptr<core_foundation.cg_affine_transform_t> transform, f64 line_width, cg_line_cap_t line_cap, cg_line_join_t line_join, f64 miter_limit):cg_path_t {
    objc.cached_symbol(&g_CGPathCreateCopyByStrokingPath, LIBRARY, 'CGPathCreateCopyByStrokingPath')
    var call = (&g_CGPathCreateCopyByStrokingPath as anyptr) as fn(cg_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, cg_line_cap_t, cg_line_join_t, f64):cg_path_t
    return call(path, transform, line_width, line_cap, line_join, miter_limit)
}

anyptr g_CGPathRetain = null

pub fn cg_path_retain(cg_path_t path):cg_path_t {
    objc.cached_symbol(&g_CGPathRetain, LIBRARY, 'CGPathRetain')
    var call = (&g_CGPathRetain as anyptr) as fn(cg_path_t):cg_path_t
    return call(path)
}

anyptr g_CGPathRelease = null

pub fn cg_path_release(cg_path_t path) {
    objc.cached_symbol(&g_CGPathRelease, LIBRARY, 'CGPathRelease')
    var call = (&g_CGPathRelease as anyptr) as fn(cg_path_t):void
    call(path)
}

anyptr g_CGPathEqualToPath = null

pub fn cg_path_equal_to_path(cg_path_t path1, cg_path_t path2):bool {
    objc.cached_symbol(&g_CGPathEqualToPath, LIBRARY, 'CGPathEqualToPath')
    var call = (&g_CGPathEqualToPath as anyptr) as fn(cg_path_t, cg_path_t):bool
    return call(path1, path2)
}

anyptr g_CGPathMoveToPoint = null

pub fn cg_path_move_to_point(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, f64 x, f64 y) {
    objc.cached_symbol(&g_CGPathMoveToPoint, LIBRARY, 'CGPathMoveToPoint')
    var call = (&g_CGPathMoveToPoint as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, f64):void
    call(path, m, x, y)
}

anyptr g_CGPathAddLineToPoint = null

pub fn cg_path_add_line_to_point(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, f64 x, f64 y) {
    objc.cached_symbol(&g_CGPathAddLineToPoint, LIBRARY, 'CGPathAddLineToPoint')
    var call = (&g_CGPathAddLineToPoint as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, f64):void
    call(path, m, x, y)
}

anyptr g_CGPathAddQuadCurveToPoint = null

pub fn cg_path_add_quad_curve_to_point(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, f64 cpx, f64 cpy, f64 x, f64 y) {
    objc.cached_symbol(&g_CGPathAddQuadCurveToPoint, LIBRARY, 'CGPathAddQuadCurveToPoint')
    var call = (&g_CGPathAddQuadCurveToPoint as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, f64, f64, f64):void
    call(path, m, cpx, cpy, x, y)
}

anyptr g_CGPathAddCurveToPoint = null

pub fn cg_path_add_curve_to_point(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, f64 cp1x, f64 cp1y, f64 cp2x, f64 cp2y, f64 x, f64 y) {
    objc.cached_symbol(&g_CGPathAddCurveToPoint, LIBRARY, 'CGPathAddCurveToPoint')
    var call = (&g_CGPathAddCurveToPoint as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, f64, f64, f64, f64, f64):void
    call(path, m, cp1x, cp1y, cp2x, cp2y, x, y)
}

anyptr g_CGPathCloseSubpath = null

pub fn cg_path_close_subpath(cg_mutable_path_t path) {
    objc.cached_symbol(&g_CGPathCloseSubpath, LIBRARY, 'CGPathCloseSubpath')
    var call = (&g_CGPathCloseSubpath as anyptr) as fn(cg_mutable_path_t):void
    call(path)
}

anyptr g_CGPathAddRect = null

pub fn cg_path_add_rect(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, objc.rect_t rect) {
    objc.cached_symbol(&g_CGPathAddRect, LIBRARY, 'CGPathAddRect')
    var call = (&g_CGPathAddRect as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, objc.rect_t):void
    call(path, m, rect)
}

anyptr g_CGPathAddRects = null

pub fn cg_path_add_rects(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, ptr<objc.rect_t> rects, u64 count) {
    objc.cached_symbol(&g_CGPathAddRects, LIBRARY, 'CGPathAddRects')
    var call = (&g_CGPathAddRects as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, ptr<objc.rect_t>, u64):void
    call(path, m, rects, count)
}

anyptr g_CGPathAddLines = null

pub fn cg_path_add_lines(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, ptr<objc.point_t> points, u64 count) {
    objc.cached_symbol(&g_CGPathAddLines, LIBRARY, 'CGPathAddLines')
    var call = (&g_CGPathAddLines as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, ptr<objc.point_t>, u64):void
    call(path, m, points, count)
}

anyptr g_CGPathAddEllipseInRect = null

pub fn cg_path_add_ellipse_in_rect(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, objc.rect_t rect) {
    objc.cached_symbol(&g_CGPathAddEllipseInRect, LIBRARY, 'CGPathAddEllipseInRect')
    var call = (&g_CGPathAddEllipseInRect as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, objc.rect_t):void
    call(path, m, rect)
}

anyptr g_CGPathAddRelativeArc = null

pub fn cg_path_add_relative_arc(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> matrix, f64 x, f64 y, f64 radius, f64 start_angle, f64 delta) {
    objc.cached_symbol(&g_CGPathAddRelativeArc, LIBRARY, 'CGPathAddRelativeArc')
    var call = (&g_CGPathAddRelativeArc as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, f64, f64, f64, f64):void
    call(path, matrix, x, y, radius, start_angle, delta)
}

anyptr g_CGPathAddArc = null

pub fn cg_path_add_arc(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, f64 x, f64 y, f64 radius, f64 start_angle, f64 end_angle, bool clockwise) {
    objc.cached_symbol(&g_CGPathAddArc, LIBRARY, 'CGPathAddArc')
    var call = (&g_CGPathAddArc as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, f64, f64, f64, f64, bool):void
    call(path, m, x, y, radius, start_angle, end_angle, clockwise)
}

anyptr g_CGPathAddArcToPoint = null

pub fn cg_path_add_arc_to_point(cg_mutable_path_t path, ptr<core_foundation.cg_affine_transform_t> m, f64 x1, f64 y1, f64 x2, f64 y2, f64 radius) {
    objc.cached_symbol(&g_CGPathAddArcToPoint, LIBRARY, 'CGPathAddArcToPoint')
    var call = (&g_CGPathAddArcToPoint as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, f64, f64, f64, f64, f64):void
    call(path, m, x1, y1, x2, y2, radius)
}

anyptr g_CGPathAddPath = null

pub fn cg_path_add_path(cg_mutable_path_t path1, ptr<core_foundation.cg_affine_transform_t> m, cg_path_t path2) {
    objc.cached_symbol(&g_CGPathAddPath, LIBRARY, 'CGPathAddPath')
    var call = (&g_CGPathAddPath as anyptr) as fn(cg_mutable_path_t, ptr<core_foundation.cg_affine_transform_t>, cg_path_t):void
    call(path1, m, path2)
}

anyptr g_CGPathIsEmpty = null

pub fn cg_path_is_empty(cg_path_t path):bool {
    objc.cached_symbol(&g_CGPathIsEmpty, LIBRARY, 'CGPathIsEmpty')
    var call = (&g_CGPathIsEmpty as anyptr) as fn(cg_path_t):bool
    return call(path)
}

anyptr g_CGPathIsRect = null

pub fn cg_path_is_rect(cg_path_t path, ptr<objc.rect_t> rect):bool {
    objc.cached_symbol(&g_CGPathIsRect, LIBRARY, 'CGPathIsRect')
    var call = (&g_CGPathIsRect as anyptr) as fn(cg_path_t, ptr<objc.rect_t>):bool
    return call(path, rect)
}

anyptr g_CGPathGetCurrentPoint = null

pub fn cg_path_get_current_point(cg_path_t path):objc.point_t {
    objc.cached_symbol(&g_CGPathGetCurrentPoint, LIBRARY, 'CGPathGetCurrentPoint')
    var call = (&g_CGPathGetCurrentPoint as anyptr) as fn(cg_path_t):objc.point_t
    return call(path)
}

anyptr g_CGPathGetBoundingBox = null

pub fn cg_path_get_bounding_box(cg_path_t path):objc.rect_t {
    objc.cached_symbol(&g_CGPathGetBoundingBox, LIBRARY, 'CGPathGetBoundingBox')
    var call = (&g_CGPathGetBoundingBox as anyptr) as fn(cg_path_t):objc.rect_t
    return call(path)
}

anyptr g_CGPathGetPathBoundingBox = null

pub fn cg_path_get_path_bounding_box(cg_path_t path):objc.rect_t {
    objc.cached_symbol(&g_CGPathGetPathBoundingBox, LIBRARY, 'CGPathGetPathBoundingBox')
    var call = (&g_CGPathGetPathBoundingBox as anyptr) as fn(cg_path_t):objc.rect_t
    return call(path)
}

anyptr g_CGPathContainsPoint = null

pub fn cg_path_contains_point(cg_path_t path, ptr<core_foundation.cg_affine_transform_t> m, objc.point_t point, bool eo_fill):bool {
    objc.cached_symbol(&g_CGPathContainsPoint, LIBRARY, 'CGPathContainsPoint')
    var call = (&g_CGPathContainsPoint as anyptr) as fn(cg_path_t, ptr<core_foundation.cg_affine_transform_t>, objc.point_t, bool):bool
    return call(path, m, point, eo_fill)
}

anyptr g_CGPathApply = null

pub fn cg_path_apply(cg_path_t path, anyptr info, anyptr function) {
    objc.cached_symbol(&g_CGPathApply, LIBRARY, 'CGPathApply')
    var call = (&g_CGPathApply as anyptr) as fn(cg_path_t, anyptr, anyptr):void
    call(path, info, function)
}

anyptr g_CGPathApplyWithBlock = null

pub fn cg_path_apply_with_block(cg_path_t path, fn(ptr<cg_path_element_t>):void block) {
    objc.cached_symbol(&g_CGPathApplyWithBlock, LIBRARY, 'CGPathApplyWithBlock')
    var call = (&g_CGPathApplyWithBlock as anyptr) as fn(cg_path_t, anyptr):void
    var block_block = objc.block1(block, block)
    call(path, &block_block as anyptr)
}

anyptr g_CGPathCreateCopyByNormalizing = null

pub fn cg_path_create_copy_by_normalizing(cg_path_t path, bool even_odd_fill_rule):cg_path_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateCopyByNormalizing, LIBRARY, 'CGPathCreateCopyByNormalizing')
    var call = (&g_CGPathCreateCopyByNormalizing as anyptr) as fn(cg_path_t, bool):cg_path_t
    return call(path, even_odd_fill_rule)
}

anyptr g_CGPathCreateCopyByUnioningPath = null

pub fn cg_path_create_copy_by_unioning_path(cg_path_t path, cg_path_t mask_path, bool even_odd_fill_rule):cg_path_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateCopyByUnioningPath, LIBRARY, 'CGPathCreateCopyByUnioningPath')
    var call = (&g_CGPathCreateCopyByUnioningPath as anyptr) as fn(cg_path_t, cg_path_t, bool):cg_path_t
    return call(path, mask_path, even_odd_fill_rule)
}

anyptr g_CGPathCreateCopyByIntersectingPath = null

pub fn cg_path_create_copy_by_intersecting_path(cg_path_t path, cg_path_t mask_path, bool even_odd_fill_rule):cg_path_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateCopyByIntersectingPath, LIBRARY, 'CGPathCreateCopyByIntersectingPath')
    var call = (&g_CGPathCreateCopyByIntersectingPath as anyptr) as fn(cg_path_t, cg_path_t, bool):cg_path_t
    return call(path, mask_path, even_odd_fill_rule)
}

anyptr g_CGPathCreateCopyBySubtractingPath = null

pub fn cg_path_create_copy_by_subtracting_path(cg_path_t path, cg_path_t mask_path, bool even_odd_fill_rule):cg_path_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateCopyBySubtractingPath, LIBRARY, 'CGPathCreateCopyBySubtractingPath')
    var call = (&g_CGPathCreateCopyBySubtractingPath as anyptr) as fn(cg_path_t, cg_path_t, bool):cg_path_t
    return call(path, mask_path, even_odd_fill_rule)
}

anyptr g_CGPathCreateCopyBySymmetricDifferenceOfPath = null

pub fn cg_path_create_copy_by_symmetric_difference_of_path(cg_path_t path, cg_path_t mask_path, bool even_odd_fill_rule):cg_path_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateCopyBySymmetricDifferenceOfPath, LIBRARY, 'CGPathCreateCopyBySymmetricDifferenceOfPath')
    var call = (&g_CGPathCreateCopyBySymmetricDifferenceOfPath as anyptr) as fn(cg_path_t, cg_path_t, bool):cg_path_t
    return call(path, mask_path, even_odd_fill_rule)
}

anyptr g_CGPathCreateCopyOfLineBySubtractingPath = null

pub fn cg_path_create_copy_of_line_by_subtracting_path(cg_path_t path, cg_path_t mask_path, bool even_odd_fill_rule):cg_path_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateCopyOfLineBySubtractingPath, LIBRARY, 'CGPathCreateCopyOfLineBySubtractingPath')
    var call = (&g_CGPathCreateCopyOfLineBySubtractingPath as anyptr) as fn(cg_path_t, cg_path_t, bool):cg_path_t
    return call(path, mask_path, even_odd_fill_rule)
}

anyptr g_CGPathCreateCopyOfLineByIntersectingPath = null

pub fn cg_path_create_copy_of_line_by_intersecting_path(cg_path_t path, cg_path_t mask_path, bool even_odd_fill_rule):cg_path_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateCopyOfLineByIntersectingPath, LIBRARY, 'CGPathCreateCopyOfLineByIntersectingPath')
    var call = (&g_CGPathCreateCopyOfLineByIntersectingPath as anyptr) as fn(cg_path_t, cg_path_t, bool):cg_path_t
    return call(path, mask_path, even_odd_fill_rule)
}

anyptr g_CGPathCreateSeparateComponents = null

pub fn cg_path_create_separate_components(cg_path_t path, bool even_odd_fill_rule):core_foundation.cf_array_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateSeparateComponents, LIBRARY, 'CGPathCreateSeparateComponents')
    var call = (&g_CGPathCreateSeparateComponents as anyptr) as fn(cg_path_t, bool):core_foundation.cf_array_t
    return call(path, even_odd_fill_rule)
}

anyptr g_CGPathCreateCopyByFlattening = null

pub fn cg_path_create_copy_by_flattening(cg_path_t path, f64 flattening_threshold):cg_path_t { // macOS 13
    objc.cached_symbol(&g_CGPathCreateCopyByFlattening, LIBRARY, 'CGPathCreateCopyByFlattening')
    var call = (&g_CGPathCreateCopyByFlattening as anyptr) as fn(cg_path_t, f64):cg_path_t
    return call(path, flattening_threshold)
}

anyptr g_CGPathIntersectsPath = null

pub fn cg_path_intersects_path(cg_path_t path1, cg_path_t path2, bool even_odd_fill_rule):bool { // macOS 13
    objc.cached_symbol(&g_CGPathIntersectsPath, LIBRARY, 'CGPathIntersectsPath')
    var call = (&g_CGPathIntersectsPath as anyptr) as fn(cg_path_t, cg_path_t, bool):bool
    return call(path1, path2, even_odd_fill_rule)
}

anyptr g_CGPDFObjectGetType = null

pub fn cg_pdf_object_get_type(cg_pdf_object_t object):cg_pdf_object_type_t {
    objc.cached_symbol(&g_CGPDFObjectGetType, LIBRARY, 'CGPDFObjectGetType')
    var call = (&g_CGPDFObjectGetType as anyptr) as fn(cg_pdf_object_t):cg_pdf_object_type_t
    return call(object)
}

anyptr g_CGPDFObjectGetValue = null

pub fn cg_pdf_object_get_value(cg_pdf_object_t object, cg_pdf_object_type_t type_, anyptr value):bool {
    objc.cached_symbol(&g_CGPDFObjectGetValue, LIBRARY, 'CGPDFObjectGetValue')
    var call = (&g_CGPDFObjectGetValue as anyptr) as fn(cg_pdf_object_t, cg_pdf_object_type_t, anyptr):bool
    return call(object, type_, value)
}

anyptr g_CGPDFStreamGetDictionary = null

pub fn cg_pdf_stream_get_dictionary(cg_pdf_stream_t stream):cg_pdf_dictionary_t {
    objc.cached_symbol(&g_CGPDFStreamGetDictionary, LIBRARY, 'CGPDFStreamGetDictionary')
    var call = (&g_CGPDFStreamGetDictionary as anyptr) as fn(cg_pdf_stream_t):cg_pdf_dictionary_t
    return call(stream)
}

anyptr g_CGPDFStreamCopyData = null

pub fn cg_pdf_stream_copy_data(cg_pdf_stream_t stream, ptr<cg_pdf_data_format_t> format):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CGPDFStreamCopyData, LIBRARY, 'CGPDFStreamCopyData')
    var call = (&g_CGPDFStreamCopyData as anyptr) as fn(cg_pdf_stream_t, ptr<cg_pdf_data_format_t>):core_foundation.cf_data_t
    return call(stream, format)
}

anyptr g_CGPDFStringGetLength = null

pub fn cg_pdf_string_get_length(cg_pdf_string_t string_):u64 {
    objc.cached_symbol(&g_CGPDFStringGetLength, LIBRARY, 'CGPDFStringGetLength')
    var call = (&g_CGPDFStringGetLength as anyptr) as fn(cg_pdf_string_t):u64
    return call(string_)
}

anyptr g_CGPDFStringGetBytePtr = null

pub fn cg_pdf_string_get_byte_ptr(cg_pdf_string_t string_):ptr<u8> {
    objc.cached_symbol(&g_CGPDFStringGetBytePtr, LIBRARY, 'CGPDFStringGetBytePtr')
    var call = (&g_CGPDFStringGetBytePtr as anyptr) as fn(cg_pdf_string_t):ptr<u8>
    return call(string_)
}

anyptr g_CGPDFStringCopyTextString = null

pub fn cg_pdf_string_copy_text_string(cg_pdf_string_t string_):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CGPDFStringCopyTextString, LIBRARY, 'CGPDFStringCopyTextString')
    var call = (&g_CGPDFStringCopyTextString as anyptr) as fn(cg_pdf_string_t):core_foundation.cf_string_t
    return call(string_)
}

anyptr g_CGPDFStringCopyDate = null

pub fn cg_pdf_string_copy_date(cg_pdf_string_t string_):core_foundation.cf_date_t {
    objc.cached_symbol(&g_CGPDFStringCopyDate, LIBRARY, 'CGPDFStringCopyDate')
    var call = (&g_CGPDFStringCopyDate as anyptr) as fn(cg_pdf_string_t):core_foundation.cf_date_t
    return call(string_)
}

anyptr g_CGPDFArrayGetCount = null

pub fn cg_pdf_array_get_count(cg_pdf_array_t array):u64 {
    objc.cached_symbol(&g_CGPDFArrayGetCount, LIBRARY, 'CGPDFArrayGetCount')
    var call = (&g_CGPDFArrayGetCount as anyptr) as fn(cg_pdf_array_t):u64
    return call(array)
}

anyptr g_CGPDFArrayGetObject = null

pub fn cg_pdf_array_get_object(cg_pdf_array_t array, u64 index, ptr<cg_pdf_object_t> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetObject, LIBRARY, 'CGPDFArrayGetObject')
    var call = (&g_CGPDFArrayGetObject as anyptr) as fn(cg_pdf_array_t, u64, ptr<cg_pdf_object_t>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayGetNull = null

pub fn cg_pdf_array_get_null(cg_pdf_array_t array, u64 index):bool {
    objc.cached_symbol(&g_CGPDFArrayGetNull, LIBRARY, 'CGPDFArrayGetNull')
    var call = (&g_CGPDFArrayGetNull as anyptr) as fn(cg_pdf_array_t, u64):bool
    return call(array, index)
}

anyptr g_CGPDFArrayGetBoolean = null

pub fn cg_pdf_array_get_boolean(cg_pdf_array_t array, u64 index, ptr<u8> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetBoolean, LIBRARY, 'CGPDFArrayGetBoolean')
    var call = (&g_CGPDFArrayGetBoolean as anyptr) as fn(cg_pdf_array_t, u64, ptr<u8>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayGetInteger = null

pub fn cg_pdf_array_get_integer(cg_pdf_array_t array, u64 index, ptr<i64> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetInteger, LIBRARY, 'CGPDFArrayGetInteger')
    var call = (&g_CGPDFArrayGetInteger as anyptr) as fn(cg_pdf_array_t, u64, ptr<i64>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayGetNumber = null

pub fn cg_pdf_array_get_number(cg_pdf_array_t array, u64 index, ptr<f64> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetNumber, LIBRARY, 'CGPDFArrayGetNumber')
    var call = (&g_CGPDFArrayGetNumber as anyptr) as fn(cg_pdf_array_t, u64, ptr<f64>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayGetName = null

pub fn cg_pdf_array_get_name(cg_pdf_array_t array, u64 index, ptr<libc.cstr> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetName, LIBRARY, 'CGPDFArrayGetName')
    var call = (&g_CGPDFArrayGetName as anyptr) as fn(cg_pdf_array_t, u64, ptr<libc.cstr>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayGetString = null

pub fn cg_pdf_array_get_string(cg_pdf_array_t array, u64 index, ptr<cg_pdf_string_t> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetString, LIBRARY, 'CGPDFArrayGetString')
    var call = (&g_CGPDFArrayGetString as anyptr) as fn(cg_pdf_array_t, u64, ptr<cg_pdf_string_t>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayGetArray = null

pub fn cg_pdf_array_get_array(cg_pdf_array_t array, u64 index, ptr<cg_pdf_array_t> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetArray, LIBRARY, 'CGPDFArrayGetArray')
    var call = (&g_CGPDFArrayGetArray as anyptr) as fn(cg_pdf_array_t, u64, ptr<cg_pdf_array_t>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayGetDictionary = null

pub fn cg_pdf_array_get_dictionary(cg_pdf_array_t array, u64 index, ptr<cg_pdf_dictionary_t> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetDictionary, LIBRARY, 'CGPDFArrayGetDictionary')
    var call = (&g_CGPDFArrayGetDictionary as anyptr) as fn(cg_pdf_array_t, u64, ptr<cg_pdf_dictionary_t>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayGetStream = null

pub fn cg_pdf_array_get_stream(cg_pdf_array_t array, u64 index, ptr<cg_pdf_stream_t> value):bool {
    objc.cached_symbol(&g_CGPDFArrayGetStream, LIBRARY, 'CGPDFArrayGetStream')
    var call = (&g_CGPDFArrayGetStream as anyptr) as fn(cg_pdf_array_t, u64, ptr<cg_pdf_stream_t>):bool
    return call(array, index, value)
}

anyptr g_CGPDFArrayApplyBlock = null

pub fn cg_pdf_array_apply_block(cg_pdf_array_t array, fn(u64, cg_pdf_object_t, anyptr):bool block, anyptr info) {
    objc.cached_symbol(&g_CGPDFArrayApplyBlock, LIBRARY, 'CGPDFArrayApplyBlock')
    var call = (&g_CGPDFArrayApplyBlock as anyptr) as fn(cg_pdf_array_t, anyptr, anyptr):void
    var block_block = objc.block3(block, block)
    call(array, &block_block as anyptr, info)
}

anyptr g_CGPDFDictionaryGetCount = null

pub fn cg_pdf_dictionary_get_count(cg_pdf_dictionary_t dict):u64 {
    objc.cached_symbol(&g_CGPDFDictionaryGetCount, LIBRARY, 'CGPDFDictionaryGetCount')
    var call = (&g_CGPDFDictionaryGetCount as anyptr) as fn(cg_pdf_dictionary_t):u64
    return call(dict)
}

anyptr g_CGPDFDictionaryGetObject = null

pub fn cg_pdf_dictionary_get_object(cg_pdf_dictionary_t dict, libc.cstr key, ptr<cg_pdf_object_t> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetObject, LIBRARY, 'CGPDFDictionaryGetObject')
    var call = (&g_CGPDFDictionaryGetObject as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<cg_pdf_object_t>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryGetBoolean = null

pub fn cg_pdf_dictionary_get_boolean(cg_pdf_dictionary_t dict, libc.cstr key, ptr<u8> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetBoolean, LIBRARY, 'CGPDFDictionaryGetBoolean')
    var call = (&g_CGPDFDictionaryGetBoolean as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<u8>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryGetInteger = null

pub fn cg_pdf_dictionary_get_integer(cg_pdf_dictionary_t dict, libc.cstr key, ptr<i64> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetInteger, LIBRARY, 'CGPDFDictionaryGetInteger')
    var call = (&g_CGPDFDictionaryGetInteger as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<i64>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryGetNumber = null

pub fn cg_pdf_dictionary_get_number(cg_pdf_dictionary_t dict, libc.cstr key, ptr<f64> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetNumber, LIBRARY, 'CGPDFDictionaryGetNumber')
    var call = (&g_CGPDFDictionaryGetNumber as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<f64>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryGetName = null

pub fn cg_pdf_dictionary_get_name(cg_pdf_dictionary_t dict, libc.cstr key, ptr<libc.cstr> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetName, LIBRARY, 'CGPDFDictionaryGetName')
    var call = (&g_CGPDFDictionaryGetName as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<libc.cstr>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryGetString = null

pub fn cg_pdf_dictionary_get_string(cg_pdf_dictionary_t dict, libc.cstr key, ptr<cg_pdf_string_t> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetString, LIBRARY, 'CGPDFDictionaryGetString')
    var call = (&g_CGPDFDictionaryGetString as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<cg_pdf_string_t>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryGetArray = null

pub fn cg_pdf_dictionary_get_array(cg_pdf_dictionary_t dict, libc.cstr key, ptr<cg_pdf_array_t> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetArray, LIBRARY, 'CGPDFDictionaryGetArray')
    var call = (&g_CGPDFDictionaryGetArray as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<cg_pdf_array_t>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryGetDictionary = null

pub fn cg_pdf_dictionary_get_dictionary(cg_pdf_dictionary_t dict, libc.cstr key, ptr<cg_pdf_dictionary_t> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetDictionary, LIBRARY, 'CGPDFDictionaryGetDictionary')
    var call = (&g_CGPDFDictionaryGetDictionary as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<cg_pdf_dictionary_t>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryGetStream = null

pub fn cg_pdf_dictionary_get_stream(cg_pdf_dictionary_t dict, libc.cstr key, ptr<cg_pdf_stream_t> value):bool {
    objc.cached_symbol(&g_CGPDFDictionaryGetStream, LIBRARY, 'CGPDFDictionaryGetStream')
    var call = (&g_CGPDFDictionaryGetStream as anyptr) as fn(cg_pdf_dictionary_t, libc.cstr, ptr<cg_pdf_stream_t>):bool
    return call(dict, key, value)
}

anyptr g_CGPDFDictionaryApplyFunction = null

pub fn cg_pdf_dictionary_apply_function(cg_pdf_dictionary_t dict, anyptr function, anyptr info) {
    objc.cached_symbol(&g_CGPDFDictionaryApplyFunction, LIBRARY, 'CGPDFDictionaryApplyFunction')
    var call = (&g_CGPDFDictionaryApplyFunction as anyptr) as fn(cg_pdf_dictionary_t, anyptr, anyptr):void
    call(dict, function, info)
}

anyptr g_CGPDFDictionaryApplyBlock = null

pub fn cg_pdf_dictionary_apply_block(cg_pdf_dictionary_t dict, fn(libc.cstr, cg_pdf_object_t, anyptr):bool block, anyptr info) {
    objc.cached_symbol(&g_CGPDFDictionaryApplyBlock, LIBRARY, 'CGPDFDictionaryApplyBlock')
    var call = (&g_CGPDFDictionaryApplyBlock as anyptr) as fn(cg_pdf_dictionary_t, anyptr, anyptr):void
    var block_block = objc.block3(block, block)
    call(dict, &block_block as anyptr, info)
}

anyptr g_CGPDFPageRetain = null

pub fn cg_pdf_page_retain(cg_pdf_page_t page):cg_pdf_page_t {
    objc.cached_symbol(&g_CGPDFPageRetain, LIBRARY, 'CGPDFPageRetain')
    var call = (&g_CGPDFPageRetain as anyptr) as fn(cg_pdf_page_t):cg_pdf_page_t
    return call(page)
}

anyptr g_CGPDFPageRelease = null

pub fn cg_pdf_page_release(cg_pdf_page_t page) {
    objc.cached_symbol(&g_CGPDFPageRelease, LIBRARY, 'CGPDFPageRelease')
    var call = (&g_CGPDFPageRelease as anyptr) as fn(cg_pdf_page_t):void
    call(page)
}

anyptr g_CGPDFPageGetDocument = null

pub fn cg_pdf_page_get_document(cg_pdf_page_t page):cg_pdf_document_t {
    objc.cached_symbol(&g_CGPDFPageGetDocument, LIBRARY, 'CGPDFPageGetDocument')
    var call = (&g_CGPDFPageGetDocument as anyptr) as fn(cg_pdf_page_t):cg_pdf_document_t
    return call(page)
}

anyptr g_CGPDFPageGetPageNumber = null

pub fn cg_pdf_page_get_page_number(cg_pdf_page_t page):u64 {
    objc.cached_symbol(&g_CGPDFPageGetPageNumber, LIBRARY, 'CGPDFPageGetPageNumber')
    var call = (&g_CGPDFPageGetPageNumber as anyptr) as fn(cg_pdf_page_t):u64
    return call(page)
}

anyptr g_CGPDFPageGetBoxRect = null

pub fn cg_pdf_page_get_box_rect(cg_pdf_page_t page, cg_pdf_box_t box):objc.rect_t {
    objc.cached_symbol(&g_CGPDFPageGetBoxRect, LIBRARY, 'CGPDFPageGetBoxRect')
    var call = (&g_CGPDFPageGetBoxRect as anyptr) as fn(cg_pdf_page_t, cg_pdf_box_t):objc.rect_t
    return call(page, box)
}

anyptr g_CGPDFPageGetRotationAngle = null

pub fn cg_pdf_page_get_rotation_angle(cg_pdf_page_t page):i32 {
    objc.cached_symbol(&g_CGPDFPageGetRotationAngle, LIBRARY, 'CGPDFPageGetRotationAngle')
    var call = (&g_CGPDFPageGetRotationAngle as anyptr) as fn(cg_pdf_page_t):i32
    return call(page)
}

anyptr g_CGPDFPageGetDrawingTransform = null

pub fn cg_pdf_page_get_drawing_transform(cg_pdf_page_t page, cg_pdf_box_t box, objc.rect_t rect, i32 rotate, bool preserve_aspect_ratio):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGPDFPageGetDrawingTransform, LIBRARY, 'CGPDFPageGetDrawingTransform')
    var call = (&g_CGPDFPageGetDrawingTransform as anyptr) as fn(cg_pdf_page_t, cg_pdf_box_t, objc.rect_t, i32, bool):core_foundation.cg_affine_transform_t
    return call(page, box, rect, rotate, preserve_aspect_ratio)
}

anyptr g_CGPDFPageGetDictionary = null

pub fn cg_pdf_page_get_dictionary(cg_pdf_page_t page):cg_pdf_dictionary_t {
    objc.cached_symbol(&g_CGPDFPageGetDictionary, LIBRARY, 'CGPDFPageGetDictionary')
    var call = (&g_CGPDFPageGetDictionary as anyptr) as fn(cg_pdf_page_t):cg_pdf_dictionary_t
    return call(page)
}

anyptr g_CGPDFPageGetTypeID = null

pub fn cg_pdf_page_get_type_id():u64 {
    objc.cached_symbol(&g_CGPDFPageGetTypeID, LIBRARY, 'CGPDFPageGetTypeID')
    var call = (&g_CGPDFPageGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCGPDFOutlineTitle = null

pub fn cg_pdf_outline_title():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFOutlineTitle, LIBRARY, 'kCGPDFOutlineTitle') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFOutlineChildren = null

pub fn cg_pdf_outline_children():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFOutlineChildren, LIBRARY, 'kCGPDFOutlineChildren') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFOutlineDestination = null

pub fn cg_pdf_outline_destination():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFOutlineDestination, LIBRARY, 'kCGPDFOutlineDestination') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFOutlineDestinationRect = null

pub fn cg_pdf_outline_destination_rect():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFOutlineDestinationRect, LIBRARY, 'kCGPDFOutlineDestinationRect') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGPDFDocumentCreateWithProvider = null

pub fn cg_pdf_document_create_with_provider(cg_data_provider_t provider):cg_pdf_document_t {
    objc.cached_symbol(&g_CGPDFDocumentCreateWithProvider, LIBRARY, 'CGPDFDocumentCreateWithProvider')
    var call = (&g_CGPDFDocumentCreateWithProvider as anyptr) as fn(cg_data_provider_t):cg_pdf_document_t
    return call(provider)
}

anyptr g_CGPDFDocumentCreateWithURL = null

pub fn cg_pdf_document_create_with_url(core_foundation.cf_url_t url):cg_pdf_document_t {
    objc.cached_symbol(&g_CGPDFDocumentCreateWithURL, LIBRARY, 'CGPDFDocumentCreateWithURL')
    var call = (&g_CGPDFDocumentCreateWithURL as anyptr) as fn(core_foundation.cf_url_t):cg_pdf_document_t
    return call(url)
}

anyptr g_CGPDFDocumentRetain = null

pub fn cg_pdf_document_retain(cg_pdf_document_t document):cg_pdf_document_t {
    objc.cached_symbol(&g_CGPDFDocumentRetain, LIBRARY, 'CGPDFDocumentRetain')
    var call = (&g_CGPDFDocumentRetain as anyptr) as fn(cg_pdf_document_t):cg_pdf_document_t
    return call(document)
}

anyptr g_CGPDFDocumentRelease = null

pub fn cg_pdf_document_release(cg_pdf_document_t document) {
    objc.cached_symbol(&g_CGPDFDocumentRelease, LIBRARY, 'CGPDFDocumentRelease')
    var call = (&g_CGPDFDocumentRelease as anyptr) as fn(cg_pdf_document_t):void
    call(document)
}

anyptr g_CGPDFDocumentGetVersion = null

pub fn cg_pdf_document_get_version(cg_pdf_document_t document, ptr<i32> major_version, ptr<i32> minor_version) {
    objc.cached_symbol(&g_CGPDFDocumentGetVersion, LIBRARY, 'CGPDFDocumentGetVersion')
    var call = (&g_CGPDFDocumentGetVersion as anyptr) as fn(cg_pdf_document_t, ptr<i32>, ptr<i32>):void
    call(document, major_version, minor_version)
}

anyptr g_CGPDFDocumentIsEncrypted = null

pub fn cg_pdf_document_is_encrypted(cg_pdf_document_t document):bool {
    objc.cached_symbol(&g_CGPDFDocumentIsEncrypted, LIBRARY, 'CGPDFDocumentIsEncrypted')
    var call = (&g_CGPDFDocumentIsEncrypted as anyptr) as fn(cg_pdf_document_t):bool
    return call(document)
}

anyptr g_CGPDFDocumentUnlockWithPassword = null

pub fn cg_pdf_document_unlock_with_password(cg_pdf_document_t document, libc.cstr password):bool {
    objc.cached_symbol(&g_CGPDFDocumentUnlockWithPassword, LIBRARY, 'CGPDFDocumentUnlockWithPassword')
    var call = (&g_CGPDFDocumentUnlockWithPassword as anyptr) as fn(cg_pdf_document_t, libc.cstr):bool
    return call(document, password)
}

anyptr g_CGPDFDocumentIsUnlocked = null

pub fn cg_pdf_document_is_unlocked(cg_pdf_document_t document):bool {
    objc.cached_symbol(&g_CGPDFDocumentIsUnlocked, LIBRARY, 'CGPDFDocumentIsUnlocked')
    var call = (&g_CGPDFDocumentIsUnlocked as anyptr) as fn(cg_pdf_document_t):bool
    return call(document)
}

anyptr g_CGPDFDocumentAllowsPrinting = null

pub fn cg_pdf_document_allows_printing(cg_pdf_document_t document):bool {
    objc.cached_symbol(&g_CGPDFDocumentAllowsPrinting, LIBRARY, 'CGPDFDocumentAllowsPrinting')
    var call = (&g_CGPDFDocumentAllowsPrinting as anyptr) as fn(cg_pdf_document_t):bool
    return call(document)
}

anyptr g_CGPDFDocumentAllowsCopying = null

pub fn cg_pdf_document_allows_copying(cg_pdf_document_t document):bool {
    objc.cached_symbol(&g_CGPDFDocumentAllowsCopying, LIBRARY, 'CGPDFDocumentAllowsCopying')
    var call = (&g_CGPDFDocumentAllowsCopying as anyptr) as fn(cg_pdf_document_t):bool
    return call(document)
}

anyptr g_CGPDFDocumentGetNumberOfPages = null

pub fn cg_pdf_document_get_number_of_pages(cg_pdf_document_t document):u64 {
    objc.cached_symbol(&g_CGPDFDocumentGetNumberOfPages, LIBRARY, 'CGPDFDocumentGetNumberOfPages')
    var call = (&g_CGPDFDocumentGetNumberOfPages as anyptr) as fn(cg_pdf_document_t):u64
    return call(document)
}

anyptr g_CGPDFDocumentGetPage = null

pub fn cg_pdf_document_get_page(cg_pdf_document_t document, u64 page_number):cg_pdf_page_t {
    objc.cached_symbol(&g_CGPDFDocumentGetPage, LIBRARY, 'CGPDFDocumentGetPage')
    var call = (&g_CGPDFDocumentGetPage as anyptr) as fn(cg_pdf_document_t, u64):cg_pdf_page_t
    return call(document, page_number)
}

anyptr g_CGPDFDocumentGetCatalog = null

pub fn cg_pdf_document_get_catalog(cg_pdf_document_t document):cg_pdf_dictionary_t {
    objc.cached_symbol(&g_CGPDFDocumentGetCatalog, LIBRARY, 'CGPDFDocumentGetCatalog')
    var call = (&g_CGPDFDocumentGetCatalog as anyptr) as fn(cg_pdf_document_t):cg_pdf_dictionary_t
    return call(document)
}

anyptr g_CGPDFDocumentGetInfo = null

pub fn cg_pdf_document_get_info(cg_pdf_document_t document):cg_pdf_dictionary_t {
    objc.cached_symbol(&g_CGPDFDocumentGetInfo, LIBRARY, 'CGPDFDocumentGetInfo')
    var call = (&g_CGPDFDocumentGetInfo as anyptr) as fn(cg_pdf_document_t):cg_pdf_dictionary_t
    return call(document)
}

anyptr g_CGPDFDocumentGetID = null

pub fn cg_pdf_document_get_id(cg_pdf_document_t document):cg_pdf_array_t {
    objc.cached_symbol(&g_CGPDFDocumentGetID, LIBRARY, 'CGPDFDocumentGetID')
    var call = (&g_CGPDFDocumentGetID as anyptr) as fn(cg_pdf_document_t):cg_pdf_array_t
    return call(document)
}

anyptr g_CGPDFDocumentGetTypeID = null

pub fn cg_pdf_document_get_type_id():u64 {
    objc.cached_symbol(&g_CGPDFDocumentGetTypeID, LIBRARY, 'CGPDFDocumentGetTypeID')
    var call = (&g_CGPDFDocumentGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGPDFDocumentGetOutline = null

pub fn cg_pdf_document_get_outline(cg_pdf_document_t document):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGPDFDocumentGetOutline, LIBRARY, 'CGPDFDocumentGetOutline')
    var call = (&g_CGPDFDocumentGetOutline as anyptr) as fn(cg_pdf_document_t):core_foundation.cf_dictionary_t
    return call(document)
}

anyptr g_CGPDFDocumentGetAccessPermissions = null

pub fn cg_pdf_document_get_access_permissions(cg_pdf_document_t document):cg_pdf_access_permissions_t {
    objc.cached_symbol(&g_CGPDFDocumentGetAccessPermissions, LIBRARY, 'CGPDFDocumentGetAccessPermissions')
    var call = (&g_CGPDFDocumentGetAccessPermissions as anyptr) as fn(cg_pdf_document_t):cg_pdf_access_permissions_t
    return call(document)
}

anyptr g_CGFunctionGetTypeID = null

pub fn cg_function_get_type_id():u64 {
    objc.cached_symbol(&g_CGFunctionGetTypeID, LIBRARY, 'CGFunctionGetTypeID')
    var call = (&g_CGFunctionGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGFunctionCreate = null

pub fn cg_function_create(anyptr info, u64 domain_dimension, ptr<f64> domain, u64 range_dimension, ptr<f64> range, ptr<cg_function_callbacks_t> callbacks):cg_function_t {
    objc.cached_symbol(&g_CGFunctionCreate, LIBRARY, 'CGFunctionCreate')
    var call = (&g_CGFunctionCreate as anyptr) as fn(anyptr, u64, ptr<f64>, u64, ptr<f64>, ptr<cg_function_callbacks_t>):cg_function_t
    return call(info, domain_dimension, domain, range_dimension, range, callbacks)
}

anyptr g_CGFunctionRetain = null

pub fn cg_function_retain(cg_function_t function):cg_function_t {
    objc.cached_symbol(&g_CGFunctionRetain, LIBRARY, 'CGFunctionRetain')
    var call = (&g_CGFunctionRetain as anyptr) as fn(cg_function_t):cg_function_t
    return call(function)
}

anyptr g_CGFunctionRelease = null

pub fn cg_function_release(cg_function_t function) {
    objc.cached_symbol(&g_CGFunctionRelease, LIBRARY, 'CGFunctionRelease')
    var call = (&g_CGFunctionRelease as anyptr) as fn(cg_function_t):void
    call(function)
}

anyptr g_CGShadingGetTypeID = null

pub fn cg_shading_get_type_id():u64 {
    objc.cached_symbol(&g_CGShadingGetTypeID, LIBRARY, 'CGShadingGetTypeID')
    var call = (&g_CGShadingGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGShadingCreateAxial = null

pub fn cg_shading_create_axial(cg_color_space_t space, objc.point_t start, objc.point_t end, cg_function_t function, bool extend_start, bool extend_end):cg_shading_t {
    objc.cached_symbol(&g_CGShadingCreateAxial, LIBRARY, 'CGShadingCreateAxial')
    var call = (&g_CGShadingCreateAxial as anyptr) as fn(cg_color_space_t, objc.point_t, objc.point_t, cg_function_t, bool, bool):cg_shading_t
    return call(space, start, end, function, extend_start, extend_end)
}

anyptr g_CGShadingCreateAxialWithContentHeadroom = null

pub fn cg_shading_create_axial_with_content_headroom(f32 headroom, cg_color_space_t space, objc.point_t start, objc.point_t end, cg_function_t function, bool extend_start, bool extend_end):cg_shading_t { // macOS 26
    objc.cached_symbol(&g_CGShadingCreateAxialWithContentHeadroom, LIBRARY, 'CGShadingCreateAxialWithContentHeadroom')
    var call = (&g_CGShadingCreateAxialWithContentHeadroom as anyptr) as fn(f32, cg_color_space_t, objc.point_t, objc.point_t, cg_function_t, bool, bool):cg_shading_t
    return call(headroom, space, start, end, function, extend_start, extend_end)
}

anyptr g_CGShadingCreateRadial = null

pub fn cg_shading_create_radial(cg_color_space_t space, objc.point_t start, f64 start_radius, objc.point_t end, f64 end_radius, cg_function_t function, bool extend_start, bool extend_end):cg_shading_t {
    objc.cached_symbol(&g_CGShadingCreateRadial, LIBRARY, 'CGShadingCreateRadial')
    var call = (&g_CGShadingCreateRadial as anyptr) as fn(cg_color_space_t, objc.point_t, f64, objc.point_t, f64, cg_function_t, bool, bool):cg_shading_t
    return call(space, start, start_radius, end, end_radius, function, extend_start, extend_end)
}

anyptr g_CGShadingCreateRadialWithContentHeadroom = null

pub fn cg_shading_create_radial_with_content_headroom(f32 headroom, cg_color_space_t space, objc.point_t start, f64 start_radius, objc.point_t end, f64 end_radius, cg_function_t function, bool extend_start, bool extend_end):cg_shading_t { // macOS 26
    objc.cached_symbol(&g_CGShadingCreateRadialWithContentHeadroom, LIBRARY, 'CGShadingCreateRadialWithContentHeadroom')
    var call = (&g_CGShadingCreateRadialWithContentHeadroom as anyptr) as fn(f32, cg_color_space_t, objc.point_t, f64, objc.point_t, f64, cg_function_t, bool, bool):cg_shading_t
    return call(headroom, space, start, start_radius, end, end_radius, function, extend_start, extend_end)
}

anyptr g_CGShadingRetain = null

pub fn cg_shading_retain(cg_shading_t shading):cg_shading_t {
    objc.cached_symbol(&g_CGShadingRetain, LIBRARY, 'CGShadingRetain')
    var call = (&g_CGShadingRetain as anyptr) as fn(cg_shading_t):cg_shading_t
    return call(shading)
}

anyptr g_CGShadingRelease = null

pub fn cg_shading_release(cg_shading_t shading) {
    objc.cached_symbol(&g_CGShadingRelease, LIBRARY, 'CGShadingRelease')
    var call = (&g_CGShadingRelease as anyptr) as fn(cg_shading_t):void
    call(shading)
}

anyptr g_CGShadingGetContentHeadroom = null

pub fn cg_shading_get_content_headroom(cg_shading_t shading):f32 { // macOS 26
    objc.cached_symbol(&g_CGShadingGetContentHeadroom, LIBRARY, 'CGShadingGetContentHeadroom')
    var call = (&g_CGShadingGetContentHeadroom as anyptr) as fn(cg_shading_t):f32
    return call(shading)
}

anyptr g_kCGEXRToneMappingGammaDefog = null

pub fn cg_exr_tone_mapping_gamma_defog():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGEXRToneMappingGammaDefog, LIBRARY, 'kCGEXRToneMappingGammaDefog') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGEXRToneMappingGammaExposure = null

pub fn cg_exr_tone_mapping_gamma_exposure():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGEXRToneMappingGammaExposure, LIBRARY, 'kCGEXRToneMappingGammaExposure') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGEXRToneMappingGammaKneeLow = null

pub fn cg_exr_tone_mapping_gamma_knee_low():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGEXRToneMappingGammaKneeLow, LIBRARY, 'kCGEXRToneMappingGammaKneeLow') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGEXRToneMappingGammaKneeHigh = null

pub fn cg_exr_tone_mapping_gamma_knee_high():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGEXRToneMappingGammaKneeHigh, LIBRARY, 'kCGEXRToneMappingGammaKneeHigh') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGEXRToneMappingGammaGetDefaultOptions = null

pub fn cg_exr_tone_mapping_gamma_get_default_options():core_foundation.cf_dictionary_t { // macOS 26
    objc.cached_symbol(&g_CGEXRToneMappingGammaGetDefaultOptions, LIBRARY, 'CGEXRToneMappingGammaGetDefaultOptions')
    var call = (&g_CGEXRToneMappingGammaGetDefaultOptions as anyptr) as fn():core_foundation.cf_dictionary_t
    return call()
}

anyptr g_kCGUse100nitsHLGOOTF = null

pub fn cg_use100nits_hlgootf():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGUse100nitsHLGOOTF, LIBRARY, 'kCGUse100nitsHLGOOTF') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGUseBT1886ForCoreVideoGamma = null

pub fn cg_use_bt1886_for_core_video_gamma():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGUseBT1886ForCoreVideoGamma, LIBRARY, 'kCGUseBT1886ForCoreVideoGamma') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGSkipBoostToHDR = null

pub fn cg_skip_boost_to_hdr():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCGSkipBoostToHDR, LIBRARY, 'kCGSkipBoostToHDR') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGUseLegacyHDREcosystem = null

pub fn cg_use_legacy_hdr_ecosystem():core_foundation.cf_string_t { // macOS 15.1
    return *(objc.cached_symbol(&g_kCGUseLegacyHDREcosystem, LIBRARY, 'kCGUseLegacyHDREcosystem') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPreferredDynamicRange = null

pub fn cg_preferred_dynamic_range():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGPreferredDynamicRange, LIBRARY, 'kCGPreferredDynamicRange') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDynamicRangeHigh = null

pub fn cg_dynamic_range_high():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGDynamicRangeHigh, LIBRARY, 'kCGDynamicRangeHigh') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDynamicRangeConstrained = null

pub fn cg_dynamic_range_constrained():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGDynamicRangeConstrained, LIBRARY, 'kCGDynamicRangeConstrained') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDynamicRangeStandard = null

pub fn cg_dynamic_range_standard():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGDynamicRangeStandard, LIBRARY, 'kCGDynamicRangeStandard') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGContentAverageLightLevel = null

pub fn cg_content_average_light_level():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGContentAverageLightLevel, LIBRARY, 'kCGContentAverageLightLevel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGContentAverageLightLevelNits = null

pub fn cg_content_average_light_level_nits():core_foundation.cf_string_t { // macOS 26
    return *(objc.cached_symbol(&g_kCGContentAverageLightLevelNits, LIBRARY, 'kCGContentAverageLightLevelNits') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGContextGetTypeID = null

pub fn cg_context_get_type_id():u64 {
    objc.cached_symbol(&g_CGContextGetTypeID, LIBRARY, 'CGContextGetTypeID')
    var call = (&g_CGContextGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGContextSaveGState = null

pub fn cg_context_save_g_state(cg_context_t c) {
    objc.cached_symbol(&g_CGContextSaveGState, LIBRARY, 'CGContextSaveGState')
    var call = (&g_CGContextSaveGState as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextRestoreGState = null

pub fn cg_context_restore_g_state(cg_context_t c) {
    objc.cached_symbol(&g_CGContextRestoreGState, LIBRARY, 'CGContextRestoreGState')
    var call = (&g_CGContextRestoreGState as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextScaleCTM = null

pub fn cg_context_scale_ctm(cg_context_t c, f64 sx, f64 sy) {
    objc.cached_symbol(&g_CGContextScaleCTM, LIBRARY, 'CGContextScaleCTM')
    var call = (&g_CGContextScaleCTM as anyptr) as fn(cg_context_t, f64, f64):void
    call(c, sx, sy)
}

anyptr g_CGContextTranslateCTM = null

pub fn cg_context_translate_ctm(cg_context_t c, f64 tx, f64 ty) {
    objc.cached_symbol(&g_CGContextTranslateCTM, LIBRARY, 'CGContextTranslateCTM')
    var call = (&g_CGContextTranslateCTM as anyptr) as fn(cg_context_t, f64, f64):void
    call(c, tx, ty)
}

anyptr g_CGContextRotateCTM = null

pub fn cg_context_rotate_ctm(cg_context_t c, f64 angle) {
    objc.cached_symbol(&g_CGContextRotateCTM, LIBRARY, 'CGContextRotateCTM')
    var call = (&g_CGContextRotateCTM as anyptr) as fn(cg_context_t, f64):void
    call(c, angle)
}

anyptr g_CGContextConcatCTM = null

pub fn cg_context_concat_ctm(cg_context_t c, core_foundation.cg_affine_transform_t transform) {
    objc.cached_symbol(&g_CGContextConcatCTM, LIBRARY, 'CGContextConcatCTM')
    var call = (&g_CGContextConcatCTM as anyptr) as fn(cg_context_t, core_foundation.cg_affine_transform_t):void
    call(c, transform)
}

anyptr g_CGContextGetCTM = null

pub fn cg_context_get_ctm(cg_context_t c):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGContextGetCTM, LIBRARY, 'CGContextGetCTM')
    var call = (&g_CGContextGetCTM as anyptr) as fn(cg_context_t):core_foundation.cg_affine_transform_t
    return call(c)
}

anyptr g_CGContextSetLineWidth = null

pub fn cg_context_set_line_width(cg_context_t c, f64 width) {
    objc.cached_symbol(&g_CGContextSetLineWidth, LIBRARY, 'CGContextSetLineWidth')
    var call = (&g_CGContextSetLineWidth as anyptr) as fn(cg_context_t, f64):void
    call(c, width)
}

anyptr g_CGContextSetLineCap = null

pub fn cg_context_set_line_cap(cg_context_t c, cg_line_cap_t cap) {
    objc.cached_symbol(&g_CGContextSetLineCap, LIBRARY, 'CGContextSetLineCap')
    var call = (&g_CGContextSetLineCap as anyptr) as fn(cg_context_t, cg_line_cap_t):void
    call(c, cap)
}

anyptr g_CGContextSetLineJoin = null

pub fn cg_context_set_line_join(cg_context_t c, cg_line_join_t join) {
    objc.cached_symbol(&g_CGContextSetLineJoin, LIBRARY, 'CGContextSetLineJoin')
    var call = (&g_CGContextSetLineJoin as anyptr) as fn(cg_context_t, cg_line_join_t):void
    call(c, join)
}

anyptr g_CGContextSetMiterLimit = null

pub fn cg_context_set_miter_limit(cg_context_t c, f64 limit) {
    objc.cached_symbol(&g_CGContextSetMiterLimit, LIBRARY, 'CGContextSetMiterLimit')
    var call = (&g_CGContextSetMiterLimit as anyptr) as fn(cg_context_t, f64):void
    call(c, limit)
}

anyptr g_CGContextSetLineDash = null

pub fn cg_context_set_line_dash(cg_context_t c, f64 phase, ptr<f64> lengths, u64 count) {
    objc.cached_symbol(&g_CGContextSetLineDash, LIBRARY, 'CGContextSetLineDash')
    var call = (&g_CGContextSetLineDash as anyptr) as fn(cg_context_t, f64, ptr<f64>, u64):void
    call(c, phase, lengths, count)
}

anyptr g_CGContextSetFlatness = null

pub fn cg_context_set_flatness(cg_context_t c, f64 flatness) {
    objc.cached_symbol(&g_CGContextSetFlatness, LIBRARY, 'CGContextSetFlatness')
    var call = (&g_CGContextSetFlatness as anyptr) as fn(cg_context_t, f64):void
    call(c, flatness)
}

anyptr g_CGContextSetAlpha = null

pub fn cg_context_set_alpha(cg_context_t c, f64 alpha) {
    objc.cached_symbol(&g_CGContextSetAlpha, LIBRARY, 'CGContextSetAlpha')
    var call = (&g_CGContextSetAlpha as anyptr) as fn(cg_context_t, f64):void
    call(c, alpha)
}

anyptr g_CGContextSetBlendMode = null

pub fn cg_context_set_blend_mode(cg_context_t c, cg_blend_mode_t mode) {
    objc.cached_symbol(&g_CGContextSetBlendMode, LIBRARY, 'CGContextSetBlendMode')
    var call = (&g_CGContextSetBlendMode as anyptr) as fn(cg_context_t, cg_blend_mode_t):void
    call(c, mode)
}

anyptr g_CGContextBeginPath = null

pub fn cg_context_begin_path(cg_context_t c) {
    objc.cached_symbol(&g_CGContextBeginPath, LIBRARY, 'CGContextBeginPath')
    var call = (&g_CGContextBeginPath as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextMoveToPoint = null

pub fn cg_context_move_to_point(cg_context_t c, f64 x, f64 y) {
    objc.cached_symbol(&g_CGContextMoveToPoint, LIBRARY, 'CGContextMoveToPoint')
    var call = (&g_CGContextMoveToPoint as anyptr) as fn(cg_context_t, f64, f64):void
    call(c, x, y)
}

anyptr g_CGContextAddLineToPoint = null

pub fn cg_context_add_line_to_point(cg_context_t c, f64 x, f64 y) {
    objc.cached_symbol(&g_CGContextAddLineToPoint, LIBRARY, 'CGContextAddLineToPoint')
    var call = (&g_CGContextAddLineToPoint as anyptr) as fn(cg_context_t, f64, f64):void
    call(c, x, y)
}

anyptr g_CGContextAddCurveToPoint = null

pub fn cg_context_add_curve_to_point(cg_context_t c, f64 cp1x, f64 cp1y, f64 cp2x, f64 cp2y, f64 x, f64 y) {
    objc.cached_symbol(&g_CGContextAddCurveToPoint, LIBRARY, 'CGContextAddCurveToPoint')
    var call = (&g_CGContextAddCurveToPoint as anyptr) as fn(cg_context_t, f64, f64, f64, f64, f64, f64):void
    call(c, cp1x, cp1y, cp2x, cp2y, x, y)
}

anyptr g_CGContextAddQuadCurveToPoint = null

pub fn cg_context_add_quad_curve_to_point(cg_context_t c, f64 cpx, f64 cpy, f64 x, f64 y) {
    objc.cached_symbol(&g_CGContextAddQuadCurveToPoint, LIBRARY, 'CGContextAddQuadCurveToPoint')
    var call = (&g_CGContextAddQuadCurveToPoint as anyptr) as fn(cg_context_t, f64, f64, f64, f64):void
    call(c, cpx, cpy, x, y)
}

anyptr g_CGContextClosePath = null

pub fn cg_context_close_path(cg_context_t c) {
    objc.cached_symbol(&g_CGContextClosePath, LIBRARY, 'CGContextClosePath')
    var call = (&g_CGContextClosePath as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextAddRect = null

pub fn cg_context_add_rect(cg_context_t c, objc.rect_t rect) {
    objc.cached_symbol(&g_CGContextAddRect, LIBRARY, 'CGContextAddRect')
    var call = (&g_CGContextAddRect as anyptr) as fn(cg_context_t, objc.rect_t):void
    call(c, rect)
}

anyptr g_CGContextAddRects = null

pub fn cg_context_add_rects(cg_context_t c, ptr<objc.rect_t> rects, u64 count) {
    objc.cached_symbol(&g_CGContextAddRects, LIBRARY, 'CGContextAddRects')
    var call = (&g_CGContextAddRects as anyptr) as fn(cg_context_t, ptr<objc.rect_t>, u64):void
    call(c, rects, count)
}

anyptr g_CGContextAddLines = null

pub fn cg_context_add_lines(cg_context_t c, ptr<objc.point_t> points, u64 count) {
    objc.cached_symbol(&g_CGContextAddLines, LIBRARY, 'CGContextAddLines')
    var call = (&g_CGContextAddLines as anyptr) as fn(cg_context_t, ptr<objc.point_t>, u64):void
    call(c, points, count)
}

anyptr g_CGContextAddEllipseInRect = null

pub fn cg_context_add_ellipse_in_rect(cg_context_t c, objc.rect_t rect) {
    objc.cached_symbol(&g_CGContextAddEllipseInRect, LIBRARY, 'CGContextAddEllipseInRect')
    var call = (&g_CGContextAddEllipseInRect as anyptr) as fn(cg_context_t, objc.rect_t):void
    call(c, rect)
}

anyptr g_CGContextAddArc = null

pub fn cg_context_add_arc(cg_context_t c, f64 x, f64 y, f64 radius, f64 start_angle, f64 end_angle, i32 clockwise) {
    objc.cached_symbol(&g_CGContextAddArc, LIBRARY, 'CGContextAddArc')
    var call = (&g_CGContextAddArc as anyptr) as fn(cg_context_t, f64, f64, f64, f64, f64, i32):void
    call(c, x, y, radius, start_angle, end_angle, clockwise)
}

anyptr g_CGContextAddArcToPoint = null

pub fn cg_context_add_arc_to_point(cg_context_t c, f64 x1, f64 y1, f64 x2, f64 y2, f64 radius) {
    objc.cached_symbol(&g_CGContextAddArcToPoint, LIBRARY, 'CGContextAddArcToPoint')
    var call = (&g_CGContextAddArcToPoint as anyptr) as fn(cg_context_t, f64, f64, f64, f64, f64):void
    call(c, x1, y1, x2, y2, radius)
}

anyptr g_CGContextAddPath = null

pub fn cg_context_add_path(cg_context_t c, cg_path_t path) {
    objc.cached_symbol(&g_CGContextAddPath, LIBRARY, 'CGContextAddPath')
    var call = (&g_CGContextAddPath as anyptr) as fn(cg_context_t, cg_path_t):void
    call(c, path)
}

anyptr g_CGContextReplacePathWithStrokedPath = null

pub fn cg_context_replace_path_with_stroked_path(cg_context_t c) {
    objc.cached_symbol(&g_CGContextReplacePathWithStrokedPath, LIBRARY, 'CGContextReplacePathWithStrokedPath')
    var call = (&g_CGContextReplacePathWithStrokedPath as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextIsPathEmpty = null

pub fn cg_context_is_path_empty(cg_context_t c):bool {
    objc.cached_symbol(&g_CGContextIsPathEmpty, LIBRARY, 'CGContextIsPathEmpty')
    var call = (&g_CGContextIsPathEmpty as anyptr) as fn(cg_context_t):bool
    return call(c)
}

anyptr g_CGContextGetPathCurrentPoint = null

pub fn cg_context_get_path_current_point(cg_context_t c):objc.point_t {
    objc.cached_symbol(&g_CGContextGetPathCurrentPoint, LIBRARY, 'CGContextGetPathCurrentPoint')
    var call = (&g_CGContextGetPathCurrentPoint as anyptr) as fn(cg_context_t):objc.point_t
    return call(c)
}

anyptr g_CGContextGetPathBoundingBox = null

pub fn cg_context_get_path_bounding_box(cg_context_t c):objc.rect_t {
    objc.cached_symbol(&g_CGContextGetPathBoundingBox, LIBRARY, 'CGContextGetPathBoundingBox')
    var call = (&g_CGContextGetPathBoundingBox as anyptr) as fn(cg_context_t):objc.rect_t
    return call(c)
}

anyptr g_CGContextCopyPath = null

pub fn cg_context_copy_path(cg_context_t c):cg_path_t {
    objc.cached_symbol(&g_CGContextCopyPath, LIBRARY, 'CGContextCopyPath')
    var call = (&g_CGContextCopyPath as anyptr) as fn(cg_context_t):cg_path_t
    return call(c)
}

anyptr g_CGContextPathContainsPoint = null

pub fn cg_context_path_contains_point(cg_context_t c, objc.point_t point, cg_path_drawing_mode_t mode):bool {
    objc.cached_symbol(&g_CGContextPathContainsPoint, LIBRARY, 'CGContextPathContainsPoint')
    var call = (&g_CGContextPathContainsPoint as anyptr) as fn(cg_context_t, objc.point_t, cg_path_drawing_mode_t):bool
    return call(c, point, mode)
}

anyptr g_CGContextDrawPath = null

pub fn cg_context_draw_path(cg_context_t c, cg_path_drawing_mode_t mode) {
    objc.cached_symbol(&g_CGContextDrawPath, LIBRARY, 'CGContextDrawPath')
    var call = (&g_CGContextDrawPath as anyptr) as fn(cg_context_t, cg_path_drawing_mode_t):void
    call(c, mode)
}

anyptr g_CGContextFillPath = null

pub fn cg_context_fill_path(cg_context_t c) {
    objc.cached_symbol(&g_CGContextFillPath, LIBRARY, 'CGContextFillPath')
    var call = (&g_CGContextFillPath as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextEOFillPath = null

pub fn cg_context_eo_fill_path(cg_context_t c) {
    objc.cached_symbol(&g_CGContextEOFillPath, LIBRARY, 'CGContextEOFillPath')
    var call = (&g_CGContextEOFillPath as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextStrokePath = null

pub fn cg_context_stroke_path(cg_context_t c) {
    objc.cached_symbol(&g_CGContextStrokePath, LIBRARY, 'CGContextStrokePath')
    var call = (&g_CGContextStrokePath as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextFillRect = null

pub fn cg_context_fill_rect(cg_context_t c, objc.rect_t rect) {
    objc.cached_symbol(&g_CGContextFillRect, LIBRARY, 'CGContextFillRect')
    var call = (&g_CGContextFillRect as anyptr) as fn(cg_context_t, objc.rect_t):void
    call(c, rect)
}

anyptr g_CGContextFillRects = null

pub fn cg_context_fill_rects(cg_context_t c, ptr<objc.rect_t> rects, u64 count) {
    objc.cached_symbol(&g_CGContextFillRects, LIBRARY, 'CGContextFillRects')
    var call = (&g_CGContextFillRects as anyptr) as fn(cg_context_t, ptr<objc.rect_t>, u64):void
    call(c, rects, count)
}

anyptr g_CGContextStrokeRect = null

pub fn cg_context_stroke_rect(cg_context_t c, objc.rect_t rect) {
    objc.cached_symbol(&g_CGContextStrokeRect, LIBRARY, 'CGContextStrokeRect')
    var call = (&g_CGContextStrokeRect as anyptr) as fn(cg_context_t, objc.rect_t):void
    call(c, rect)
}

anyptr g_CGContextStrokeRectWithWidth = null

pub fn cg_context_stroke_rect_with_width(cg_context_t c, objc.rect_t rect, f64 width) {
    objc.cached_symbol(&g_CGContextStrokeRectWithWidth, LIBRARY, 'CGContextStrokeRectWithWidth')
    var call = (&g_CGContextStrokeRectWithWidth as anyptr) as fn(cg_context_t, objc.rect_t, f64):void
    call(c, rect, width)
}

anyptr g_CGContextClearRect = null

pub fn cg_context_clear_rect(cg_context_t c, objc.rect_t rect) {
    objc.cached_symbol(&g_CGContextClearRect, LIBRARY, 'CGContextClearRect')
    var call = (&g_CGContextClearRect as anyptr) as fn(cg_context_t, objc.rect_t):void
    call(c, rect)
}

anyptr g_CGContextFillEllipseInRect = null

pub fn cg_context_fill_ellipse_in_rect(cg_context_t c, objc.rect_t rect) {
    objc.cached_symbol(&g_CGContextFillEllipseInRect, LIBRARY, 'CGContextFillEllipseInRect')
    var call = (&g_CGContextFillEllipseInRect as anyptr) as fn(cg_context_t, objc.rect_t):void
    call(c, rect)
}

anyptr g_CGContextStrokeEllipseInRect = null

pub fn cg_context_stroke_ellipse_in_rect(cg_context_t c, objc.rect_t rect) {
    objc.cached_symbol(&g_CGContextStrokeEllipseInRect, LIBRARY, 'CGContextStrokeEllipseInRect')
    var call = (&g_CGContextStrokeEllipseInRect as anyptr) as fn(cg_context_t, objc.rect_t):void
    call(c, rect)
}

anyptr g_CGContextStrokeLineSegments = null

pub fn cg_context_stroke_line_segments(cg_context_t c, ptr<objc.point_t> points, u64 count) {
    objc.cached_symbol(&g_CGContextStrokeLineSegments, LIBRARY, 'CGContextStrokeLineSegments')
    var call = (&g_CGContextStrokeLineSegments as anyptr) as fn(cg_context_t, ptr<objc.point_t>, u64):void
    call(c, points, count)
}

anyptr g_CGContextClip = null

pub fn cg_context_clip(cg_context_t c) {
    objc.cached_symbol(&g_CGContextClip, LIBRARY, 'CGContextClip')
    var call = (&g_CGContextClip as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextEOClip = null

pub fn cg_context_eo_clip(cg_context_t c) {
    objc.cached_symbol(&g_CGContextEOClip, LIBRARY, 'CGContextEOClip')
    var call = (&g_CGContextEOClip as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextResetClip = null

pub fn cg_context_reset_clip(cg_context_t c) {
    objc.cached_symbol(&g_CGContextResetClip, LIBRARY, 'CGContextResetClip')
    var call = (&g_CGContextResetClip as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextClipToMask = null

pub fn cg_context_clip_to_mask(cg_context_t c, objc.rect_t rect, cg_image_t mask) {
    objc.cached_symbol(&g_CGContextClipToMask, LIBRARY, 'CGContextClipToMask')
    var call = (&g_CGContextClipToMask as anyptr) as fn(cg_context_t, objc.rect_t, cg_image_t):void
    call(c, rect, mask)
}

anyptr g_CGContextGetClipBoundingBox = null

pub fn cg_context_get_clip_bounding_box(cg_context_t c):objc.rect_t {
    objc.cached_symbol(&g_CGContextGetClipBoundingBox, LIBRARY, 'CGContextGetClipBoundingBox')
    var call = (&g_CGContextGetClipBoundingBox as anyptr) as fn(cg_context_t):objc.rect_t
    return call(c)
}

anyptr g_CGContextClipToRect = null

pub fn cg_context_clip_to_rect(cg_context_t c, objc.rect_t rect) {
    objc.cached_symbol(&g_CGContextClipToRect, LIBRARY, 'CGContextClipToRect')
    var call = (&g_CGContextClipToRect as anyptr) as fn(cg_context_t, objc.rect_t):void
    call(c, rect)
}

anyptr g_CGContextClipToRects = null

pub fn cg_context_clip_to_rects(cg_context_t c, ptr<objc.rect_t> rects, u64 count) {
    objc.cached_symbol(&g_CGContextClipToRects, LIBRARY, 'CGContextClipToRects')
    var call = (&g_CGContextClipToRects as anyptr) as fn(cg_context_t, ptr<objc.rect_t>, u64):void
    call(c, rects, count)
}

anyptr g_CGContextSetFillColorWithColor = null

pub fn cg_context_set_fill_color_with_color(cg_context_t c, cg_color_t color) {
    objc.cached_symbol(&g_CGContextSetFillColorWithColor, LIBRARY, 'CGContextSetFillColorWithColor')
    var call = (&g_CGContextSetFillColorWithColor as anyptr) as fn(cg_context_t, cg_color_t):void
    call(c, color)
}

anyptr g_CGContextSetStrokeColorWithColor = null

pub fn cg_context_set_stroke_color_with_color(cg_context_t c, cg_color_t color) {
    objc.cached_symbol(&g_CGContextSetStrokeColorWithColor, LIBRARY, 'CGContextSetStrokeColorWithColor')
    var call = (&g_CGContextSetStrokeColorWithColor as anyptr) as fn(cg_context_t, cg_color_t):void
    call(c, color)
}

anyptr g_CGContextSetFillColorSpace = null

pub fn cg_context_set_fill_color_space(cg_context_t c, cg_color_space_t space) {
    objc.cached_symbol(&g_CGContextSetFillColorSpace, LIBRARY, 'CGContextSetFillColorSpace')
    var call = (&g_CGContextSetFillColorSpace as anyptr) as fn(cg_context_t, cg_color_space_t):void
    call(c, space)
}

anyptr g_CGContextSetStrokeColorSpace = null

pub fn cg_context_set_stroke_color_space(cg_context_t c, cg_color_space_t space) {
    objc.cached_symbol(&g_CGContextSetStrokeColorSpace, LIBRARY, 'CGContextSetStrokeColorSpace')
    var call = (&g_CGContextSetStrokeColorSpace as anyptr) as fn(cg_context_t, cg_color_space_t):void
    call(c, space)
}

anyptr g_CGContextSetFillColor = null

pub fn cg_context_set_fill_color(cg_context_t c, ptr<f64> components) {
    objc.cached_symbol(&g_CGContextSetFillColor, LIBRARY, 'CGContextSetFillColor')
    var call = (&g_CGContextSetFillColor as anyptr) as fn(cg_context_t, ptr<f64>):void
    call(c, components)
}

anyptr g_CGContextSetStrokeColor = null

pub fn cg_context_set_stroke_color(cg_context_t c, ptr<f64> components) {
    objc.cached_symbol(&g_CGContextSetStrokeColor, LIBRARY, 'CGContextSetStrokeColor')
    var call = (&g_CGContextSetStrokeColor as anyptr) as fn(cg_context_t, ptr<f64>):void
    call(c, components)
}

anyptr g_CGContextSetFillPattern = null

pub fn cg_context_set_fill_pattern(cg_context_t c, cg_pattern_t pattern, ptr<f64> components) {
    objc.cached_symbol(&g_CGContextSetFillPattern, LIBRARY, 'CGContextSetFillPattern')
    var call = (&g_CGContextSetFillPattern as anyptr) as fn(cg_context_t, cg_pattern_t, ptr<f64>):void
    call(c, pattern, components)
}

anyptr g_CGContextSetStrokePattern = null

pub fn cg_context_set_stroke_pattern(cg_context_t c, cg_pattern_t pattern, ptr<f64> components) {
    objc.cached_symbol(&g_CGContextSetStrokePattern, LIBRARY, 'CGContextSetStrokePattern')
    var call = (&g_CGContextSetStrokePattern as anyptr) as fn(cg_context_t, cg_pattern_t, ptr<f64>):void
    call(c, pattern, components)
}

anyptr g_CGContextSetPatternPhase = null

pub fn cg_context_set_pattern_phase(cg_context_t c, objc.size_t phase) {
    objc.cached_symbol(&g_CGContextSetPatternPhase, LIBRARY, 'CGContextSetPatternPhase')
    var call = (&g_CGContextSetPatternPhase as anyptr) as fn(cg_context_t, objc.size_t):void
    call(c, phase)
}

anyptr g_CGContextSetGrayFillColor = null

pub fn cg_context_set_gray_fill_color(cg_context_t c, f64 gray, f64 alpha) {
    objc.cached_symbol(&g_CGContextSetGrayFillColor, LIBRARY, 'CGContextSetGrayFillColor')
    var call = (&g_CGContextSetGrayFillColor as anyptr) as fn(cg_context_t, f64, f64):void
    call(c, gray, alpha)
}

anyptr g_CGContextSetGrayStrokeColor = null

pub fn cg_context_set_gray_stroke_color(cg_context_t c, f64 gray, f64 alpha) {
    objc.cached_symbol(&g_CGContextSetGrayStrokeColor, LIBRARY, 'CGContextSetGrayStrokeColor')
    var call = (&g_CGContextSetGrayStrokeColor as anyptr) as fn(cg_context_t, f64, f64):void
    call(c, gray, alpha)
}

anyptr g_CGContextSetRGBFillColor = null

pub fn cg_context_set_rgb_fill_color(cg_context_t c, f64 red, f64 green, f64 blue, f64 alpha) {
    objc.cached_symbol(&g_CGContextSetRGBFillColor, LIBRARY, 'CGContextSetRGBFillColor')
    var call = (&g_CGContextSetRGBFillColor as anyptr) as fn(cg_context_t, f64, f64, f64, f64):void
    call(c, red, green, blue, alpha)
}

anyptr g_CGContextSetRGBStrokeColor = null

pub fn cg_context_set_rgb_stroke_color(cg_context_t c, f64 red, f64 green, f64 blue, f64 alpha) {
    objc.cached_symbol(&g_CGContextSetRGBStrokeColor, LIBRARY, 'CGContextSetRGBStrokeColor')
    var call = (&g_CGContextSetRGBStrokeColor as anyptr) as fn(cg_context_t, f64, f64, f64, f64):void
    call(c, red, green, blue, alpha)
}

anyptr g_CGContextSetCMYKFillColor = null

pub fn cg_context_set_cmyk_fill_color(cg_context_t c, f64 cyan, f64 magenta, f64 yellow, f64 black, f64 alpha) {
    objc.cached_symbol(&g_CGContextSetCMYKFillColor, LIBRARY, 'CGContextSetCMYKFillColor')
    var call = (&g_CGContextSetCMYKFillColor as anyptr) as fn(cg_context_t, f64, f64, f64, f64, f64):void
    call(c, cyan, magenta, yellow, black, alpha)
}

anyptr g_CGContextSetCMYKStrokeColor = null

pub fn cg_context_set_cmyk_stroke_color(cg_context_t c, f64 cyan, f64 magenta, f64 yellow, f64 black, f64 alpha) {
    objc.cached_symbol(&g_CGContextSetCMYKStrokeColor, LIBRARY, 'CGContextSetCMYKStrokeColor')
    var call = (&g_CGContextSetCMYKStrokeColor as anyptr) as fn(cg_context_t, f64, f64, f64, f64, f64):void
    call(c, cyan, magenta, yellow, black, alpha)
}

anyptr g_CGContextSetRenderingIntent = null

pub fn cg_context_set_rendering_intent(cg_context_t c, cg_color_rendering_intent_t intent) {
    objc.cached_symbol(&g_CGContextSetRenderingIntent, LIBRARY, 'CGContextSetRenderingIntent')
    var call = (&g_CGContextSetRenderingIntent as anyptr) as fn(cg_context_t, cg_color_rendering_intent_t):void
    call(c, intent)
}

anyptr g_CGContextSetEDRTargetHeadroom = null

pub fn cg_context_set_edr_target_headroom(cg_context_t c, f32 headroom):bool { // macOS 15
    objc.cached_symbol(&g_CGContextSetEDRTargetHeadroom, LIBRARY, 'CGContextSetEDRTargetHeadroom')
    var call = (&g_CGContextSetEDRTargetHeadroom as anyptr) as fn(cg_context_t, f32):bool
    return call(c, headroom)
}

anyptr g_CGContextGetEDRTargetHeadroom = null

pub fn cg_context_get_edr_target_headroom(cg_context_t c):f32 { // macOS 15
    objc.cached_symbol(&g_CGContextGetEDRTargetHeadroom, LIBRARY, 'CGContextGetEDRTargetHeadroom')
    var call = (&g_CGContextGetEDRTargetHeadroom as anyptr) as fn(cg_context_t):f32
    return call(c)
}

anyptr g_CGContextDrawImage = null

pub fn cg_context_draw_image(cg_context_t c, objc.rect_t rect, cg_image_t image) {
    objc.cached_symbol(&g_CGContextDrawImage, LIBRARY, 'CGContextDrawImage')
    var call = (&g_CGContextDrawImage as anyptr) as fn(cg_context_t, objc.rect_t, cg_image_t):void
    call(c, rect, image)
}

anyptr g_CGContextDrawTiledImage = null

pub fn cg_context_draw_tiled_image(cg_context_t c, objc.rect_t rect, cg_image_t image) {
    objc.cached_symbol(&g_CGContextDrawTiledImage, LIBRARY, 'CGContextDrawTiledImage')
    var call = (&g_CGContextDrawTiledImage as anyptr) as fn(cg_context_t, objc.rect_t, cg_image_t):void
    call(c, rect, image)
}

anyptr g_CGContextDrawImageApplyingToneMapping = null

pub fn cg_context_draw_image_applying_tone_mapping(cg_context_t c, objc.rect_t r, cg_image_t image, cg_tone_mapping_t method, core_foundation.cf_dictionary_t options):bool { // macOS 15
    objc.cached_symbol(&g_CGContextDrawImageApplyingToneMapping, LIBRARY, 'CGContextDrawImageApplyingToneMapping')
    var call = (&g_CGContextDrawImageApplyingToneMapping as anyptr) as fn(cg_context_t, objc.rect_t, cg_image_t, cg_tone_mapping_t, core_foundation.cf_dictionary_t):bool
    return call(c, r, image, method, options)
}

anyptr g_CGContextGetContentToneMappingInfo = null

pub fn cg_context_get_content_tone_mapping_info(cg_context_t c):cg_content_tone_mapping_info_t { // macOS 26
    objc.cached_symbol(&g_CGContextGetContentToneMappingInfo, LIBRARY, 'CGContextGetContentToneMappingInfo')
    var call = (&g_CGContextGetContentToneMappingInfo as anyptr) as fn(cg_context_t):cg_content_tone_mapping_info_t
    return call(c)
}

anyptr g_CGContextSetContentToneMappingInfo = null

pub fn cg_context_set_content_tone_mapping_info(cg_context_t c, cg_content_tone_mapping_info_t info) { // macOS 26
    objc.cached_symbol(&g_CGContextSetContentToneMappingInfo, LIBRARY, 'CGContextSetContentToneMappingInfo')
    var call = (&g_CGContextSetContentToneMappingInfo as anyptr) as fn(cg_context_t, cg_content_tone_mapping_info_t):void
    call(c, info)
}

anyptr g_CGContextGetInterpolationQuality = null

pub fn cg_context_get_interpolation_quality(cg_context_t c):cg_interpolation_quality_t {
    objc.cached_symbol(&g_CGContextGetInterpolationQuality, LIBRARY, 'CGContextGetInterpolationQuality')
    var call = (&g_CGContextGetInterpolationQuality as anyptr) as fn(cg_context_t):cg_interpolation_quality_t
    return call(c)
}

anyptr g_CGContextSetInterpolationQuality = null

pub fn cg_context_set_interpolation_quality(cg_context_t c, cg_interpolation_quality_t quality) {
    objc.cached_symbol(&g_CGContextSetInterpolationQuality, LIBRARY, 'CGContextSetInterpolationQuality')
    var call = (&g_CGContextSetInterpolationQuality as anyptr) as fn(cg_context_t, cg_interpolation_quality_t):void
    call(c, quality)
}

anyptr g_CGContextSetShadowWithColor = null

pub fn cg_context_set_shadow_with_color(cg_context_t c, objc.size_t offset, f64 blur, cg_color_t color) {
    objc.cached_symbol(&g_CGContextSetShadowWithColor, LIBRARY, 'CGContextSetShadowWithColor')
    var call = (&g_CGContextSetShadowWithColor as anyptr) as fn(cg_context_t, objc.size_t, f64, cg_color_t):void
    call(c, offset, blur, color)
}

anyptr g_CGContextSetShadow = null

pub fn cg_context_set_shadow(cg_context_t c, objc.size_t offset, f64 blur) {
    objc.cached_symbol(&g_CGContextSetShadow, LIBRARY, 'CGContextSetShadow')
    var call = (&g_CGContextSetShadow as anyptr) as fn(cg_context_t, objc.size_t, f64):void
    call(c, offset, blur)
}

anyptr g_CGContextDrawLinearGradient = null

pub fn cg_context_draw_linear_gradient(cg_context_t c, cg_gradient_t gradient, objc.point_t start_point, objc.point_t end_point, cg_gradient_drawing_options_t options) {
    objc.cached_symbol(&g_CGContextDrawLinearGradient, LIBRARY, 'CGContextDrawLinearGradient')
    var call = (&g_CGContextDrawLinearGradient as anyptr) as fn(cg_context_t, cg_gradient_t, objc.point_t, objc.point_t, cg_gradient_drawing_options_t):void
    call(c, gradient, start_point, end_point, options)
}

anyptr g_CGContextDrawRadialGradient = null

pub fn cg_context_draw_radial_gradient(cg_context_t c, cg_gradient_t gradient, objc.point_t start_center, f64 start_radius, objc.point_t end_center, f64 end_radius, cg_gradient_drawing_options_t options) {
    objc.cached_symbol(&g_CGContextDrawRadialGradient, LIBRARY, 'CGContextDrawRadialGradient')
    var call = (&g_CGContextDrawRadialGradient as anyptr) as fn(cg_context_t, cg_gradient_t, objc.point_t, f64, objc.point_t, f64, cg_gradient_drawing_options_t):void
    call(c, gradient, start_center, start_radius, end_center, end_radius, options)
}

anyptr g_CGContextDrawConicGradient = null

pub fn cg_context_draw_conic_gradient(cg_context_t c, cg_gradient_t gradient, objc.point_t center, f64 angle) { // macOS 14
    objc.cached_symbol(&g_CGContextDrawConicGradient, LIBRARY, 'CGContextDrawConicGradient')
    var call = (&g_CGContextDrawConicGradient as anyptr) as fn(cg_context_t, cg_gradient_t, objc.point_t, f64):void
    call(c, gradient, center, angle)
}

anyptr g_CGContextDrawShading = null

pub fn cg_context_draw_shading(cg_context_t c, cg_shading_t shading) {
    objc.cached_symbol(&g_CGContextDrawShading, LIBRARY, 'CGContextDrawShading')
    var call = (&g_CGContextDrawShading as anyptr) as fn(cg_context_t, cg_shading_t):void
    call(c, shading)
}

anyptr g_CGContextSetCharacterSpacing = null

pub fn cg_context_set_character_spacing(cg_context_t c, f64 spacing) {
    objc.cached_symbol(&g_CGContextSetCharacterSpacing, LIBRARY, 'CGContextSetCharacterSpacing')
    var call = (&g_CGContextSetCharacterSpacing as anyptr) as fn(cg_context_t, f64):void
    call(c, spacing)
}

anyptr g_CGContextSetTextPosition = null

pub fn cg_context_set_text_position(cg_context_t c, f64 x, f64 y) {
    objc.cached_symbol(&g_CGContextSetTextPosition, LIBRARY, 'CGContextSetTextPosition')
    var call = (&g_CGContextSetTextPosition as anyptr) as fn(cg_context_t, f64, f64):void
    call(c, x, y)
}

anyptr g_CGContextGetTextPosition = null

pub fn cg_context_get_text_position(cg_context_t c):objc.point_t {
    objc.cached_symbol(&g_CGContextGetTextPosition, LIBRARY, 'CGContextGetTextPosition')
    var call = (&g_CGContextGetTextPosition as anyptr) as fn(cg_context_t):objc.point_t
    return call(c)
}

anyptr g_CGContextSetTextMatrix = null

pub fn cg_context_set_text_matrix(cg_context_t c, core_foundation.cg_affine_transform_t t) {
    objc.cached_symbol(&g_CGContextSetTextMatrix, LIBRARY, 'CGContextSetTextMatrix')
    var call = (&g_CGContextSetTextMatrix as anyptr) as fn(cg_context_t, core_foundation.cg_affine_transform_t):void
    call(c, t)
}

anyptr g_CGContextGetTextMatrix = null

pub fn cg_context_get_text_matrix(cg_context_t c):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGContextGetTextMatrix, LIBRARY, 'CGContextGetTextMatrix')
    var call = (&g_CGContextGetTextMatrix as anyptr) as fn(cg_context_t):core_foundation.cg_affine_transform_t
    return call(c)
}

anyptr g_CGContextSetTextDrawingMode = null

pub fn cg_context_set_text_drawing_mode(cg_context_t c, cg_text_drawing_mode_t mode) {
    objc.cached_symbol(&g_CGContextSetTextDrawingMode, LIBRARY, 'CGContextSetTextDrawingMode')
    var call = (&g_CGContextSetTextDrawingMode as anyptr) as fn(cg_context_t, cg_text_drawing_mode_t):void
    call(c, mode)
}

anyptr g_CGContextSetFont = null

pub fn cg_context_set_font(cg_context_t c, cg_font_t font) {
    objc.cached_symbol(&g_CGContextSetFont, LIBRARY, 'CGContextSetFont')
    var call = (&g_CGContextSetFont as anyptr) as fn(cg_context_t, cg_font_t):void
    call(c, font)
}

anyptr g_CGContextSetFontSize = null

pub fn cg_context_set_font_size(cg_context_t c, f64 size) {
    objc.cached_symbol(&g_CGContextSetFontSize, LIBRARY, 'CGContextSetFontSize')
    var call = (&g_CGContextSetFontSize as anyptr) as fn(cg_context_t, f64):void
    call(c, size)
}

anyptr g_CGContextShowGlyphsAtPositions = null

pub fn cg_context_show_glyphs_at_positions(cg_context_t c, ptr<u16> glyphs, ptr<objc.point_t> lpositions, u64 count) {
    objc.cached_symbol(&g_CGContextShowGlyphsAtPositions, LIBRARY, 'CGContextShowGlyphsAtPositions')
    var call = (&g_CGContextShowGlyphsAtPositions as anyptr) as fn(cg_context_t, ptr<u16>, ptr<objc.point_t>, u64):void
    call(c, glyphs, lpositions, count)
}

anyptr g_CGContextDrawPDFPage = null

pub fn cg_context_draw_pdf_page(cg_context_t c, cg_pdf_page_t page) {
    objc.cached_symbol(&g_CGContextDrawPDFPage, LIBRARY, 'CGContextDrawPDFPage')
    var call = (&g_CGContextDrawPDFPage as anyptr) as fn(cg_context_t, cg_pdf_page_t):void
    call(c, page)
}

anyptr g_CGContextBeginPage = null

pub fn cg_context_begin_page(cg_context_t c, ptr<objc.rect_t> media_box) {
    objc.cached_symbol(&g_CGContextBeginPage, LIBRARY, 'CGContextBeginPage')
    var call = (&g_CGContextBeginPage as anyptr) as fn(cg_context_t, ptr<objc.rect_t>):void
    call(c, media_box)
}

anyptr g_CGContextEndPage = null

pub fn cg_context_end_page(cg_context_t c) {
    objc.cached_symbol(&g_CGContextEndPage, LIBRARY, 'CGContextEndPage')
    var call = (&g_CGContextEndPage as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextRetain = null

pub fn cg_context_retain(cg_context_t c):cg_context_t {
    objc.cached_symbol(&g_CGContextRetain, LIBRARY, 'CGContextRetain')
    var call = (&g_CGContextRetain as anyptr) as fn(cg_context_t):cg_context_t
    return call(c)
}

anyptr g_CGContextRelease = null

pub fn cg_context_release(cg_context_t c) {
    objc.cached_symbol(&g_CGContextRelease, LIBRARY, 'CGContextRelease')
    var call = (&g_CGContextRelease as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextFlush = null

pub fn cg_context_flush(cg_context_t c) {
    objc.cached_symbol(&g_CGContextFlush, LIBRARY, 'CGContextFlush')
    var call = (&g_CGContextFlush as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextSynchronize = null

pub fn cg_context_synchronize(cg_context_t c) {
    objc.cached_symbol(&g_CGContextSynchronize, LIBRARY, 'CGContextSynchronize')
    var call = (&g_CGContextSynchronize as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextSynchronizeAttributes = null

pub fn cg_context_synchronize_attributes(cg_context_t c) { // macOS 26
    objc.cached_symbol(&g_CGContextSynchronizeAttributes, LIBRARY, 'CGContextSynchronizeAttributes')
    var call = (&g_CGContextSynchronizeAttributes as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextSetShouldAntialias = null

pub fn cg_context_set_should_antialias(cg_context_t c, bool should_antialias) {
    objc.cached_symbol(&g_CGContextSetShouldAntialias, LIBRARY, 'CGContextSetShouldAntialias')
    var call = (&g_CGContextSetShouldAntialias as anyptr) as fn(cg_context_t, bool):void
    call(c, should_antialias)
}

anyptr g_CGContextSetAllowsAntialiasing = null

pub fn cg_context_set_allows_antialiasing(cg_context_t c, bool allows_antialiasing) {
    objc.cached_symbol(&g_CGContextSetAllowsAntialiasing, LIBRARY, 'CGContextSetAllowsAntialiasing')
    var call = (&g_CGContextSetAllowsAntialiasing as anyptr) as fn(cg_context_t, bool):void
    call(c, allows_antialiasing)
}

anyptr g_CGContextSetShouldSmoothFonts = null

pub fn cg_context_set_should_smooth_fonts(cg_context_t c, bool should_smooth_fonts) {
    objc.cached_symbol(&g_CGContextSetShouldSmoothFonts, LIBRARY, 'CGContextSetShouldSmoothFonts')
    var call = (&g_CGContextSetShouldSmoothFonts as anyptr) as fn(cg_context_t, bool):void
    call(c, should_smooth_fonts)
}

anyptr g_CGContextSetAllowsFontSmoothing = null

pub fn cg_context_set_allows_font_smoothing(cg_context_t c, bool allows_font_smoothing) {
    objc.cached_symbol(&g_CGContextSetAllowsFontSmoothing, LIBRARY, 'CGContextSetAllowsFontSmoothing')
    var call = (&g_CGContextSetAllowsFontSmoothing as anyptr) as fn(cg_context_t, bool):void
    call(c, allows_font_smoothing)
}

anyptr g_CGContextSetShouldSubpixelPositionFonts = null

pub fn cg_context_set_should_subpixel_position_fonts(cg_context_t c, bool should_subpixel_position_fonts) {
    objc.cached_symbol(&g_CGContextSetShouldSubpixelPositionFonts, LIBRARY, 'CGContextSetShouldSubpixelPositionFonts')
    var call = (&g_CGContextSetShouldSubpixelPositionFonts as anyptr) as fn(cg_context_t, bool):void
    call(c, should_subpixel_position_fonts)
}

anyptr g_CGContextSetAllowsFontSubpixelPositioning = null

pub fn cg_context_set_allows_font_subpixel_positioning(cg_context_t c, bool allows_font_subpixel_positioning) {
    objc.cached_symbol(&g_CGContextSetAllowsFontSubpixelPositioning, LIBRARY, 'CGContextSetAllowsFontSubpixelPositioning')
    var call = (&g_CGContextSetAllowsFontSubpixelPositioning as anyptr) as fn(cg_context_t, bool):void
    call(c, allows_font_subpixel_positioning)
}

anyptr g_CGContextSetShouldSubpixelQuantizeFonts = null

pub fn cg_context_set_should_subpixel_quantize_fonts(cg_context_t c, bool should_subpixel_quantize_fonts) {
    objc.cached_symbol(&g_CGContextSetShouldSubpixelQuantizeFonts, LIBRARY, 'CGContextSetShouldSubpixelQuantizeFonts')
    var call = (&g_CGContextSetShouldSubpixelQuantizeFonts as anyptr) as fn(cg_context_t, bool):void
    call(c, should_subpixel_quantize_fonts)
}

anyptr g_CGContextSetAllowsFontSubpixelQuantization = null

pub fn cg_context_set_allows_font_subpixel_quantization(cg_context_t c, bool allows_font_subpixel_quantization) {
    objc.cached_symbol(&g_CGContextSetAllowsFontSubpixelQuantization, LIBRARY, 'CGContextSetAllowsFontSubpixelQuantization')
    var call = (&g_CGContextSetAllowsFontSubpixelQuantization as anyptr) as fn(cg_context_t, bool):void
    call(c, allows_font_subpixel_quantization)
}

anyptr g_CGContextBeginTransparencyLayer = null

pub fn cg_context_begin_transparency_layer(cg_context_t c, core_foundation.cf_dictionary_t auxiliary_info) {
    objc.cached_symbol(&g_CGContextBeginTransparencyLayer, LIBRARY, 'CGContextBeginTransparencyLayer')
    var call = (&g_CGContextBeginTransparencyLayer as anyptr) as fn(cg_context_t, core_foundation.cf_dictionary_t):void
    call(c, auxiliary_info)
}

anyptr g_CGContextBeginTransparencyLayerWithRect = null

pub fn cg_context_begin_transparency_layer_with_rect(cg_context_t c, objc.rect_t rect, core_foundation.cf_dictionary_t aux_info) {
    objc.cached_symbol(&g_CGContextBeginTransparencyLayerWithRect, LIBRARY, 'CGContextBeginTransparencyLayerWithRect')
    var call = (&g_CGContextBeginTransparencyLayerWithRect as anyptr) as fn(cg_context_t, objc.rect_t, core_foundation.cf_dictionary_t):void
    call(c, rect, aux_info)
}

anyptr g_CGContextEndTransparencyLayer = null

pub fn cg_context_end_transparency_layer(cg_context_t c) {
    objc.cached_symbol(&g_CGContextEndTransparencyLayer, LIBRARY, 'CGContextEndTransparencyLayer')
    var call = (&g_CGContextEndTransparencyLayer as anyptr) as fn(cg_context_t):void
    call(c)
}

anyptr g_CGContextGetUserSpaceToDeviceSpaceTransform = null

pub fn cg_context_get_user_space_to_device_space_transform(cg_context_t c):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CGContextGetUserSpaceToDeviceSpaceTransform, LIBRARY, 'CGContextGetUserSpaceToDeviceSpaceTransform')
    var call = (&g_CGContextGetUserSpaceToDeviceSpaceTransform as anyptr) as fn(cg_context_t):core_foundation.cg_affine_transform_t
    return call(c)
}

anyptr g_CGContextConvertPointToDeviceSpace = null

pub fn cg_context_convert_point_to_device_space(cg_context_t c, objc.point_t point):objc.point_t {
    objc.cached_symbol(&g_CGContextConvertPointToDeviceSpace, LIBRARY, 'CGContextConvertPointToDeviceSpace')
    var call = (&g_CGContextConvertPointToDeviceSpace as anyptr) as fn(cg_context_t, objc.point_t):objc.point_t
    return call(c, point)
}

anyptr g_CGContextConvertPointToUserSpace = null

pub fn cg_context_convert_point_to_user_space(cg_context_t c, objc.point_t point):objc.point_t {
    objc.cached_symbol(&g_CGContextConvertPointToUserSpace, LIBRARY, 'CGContextConvertPointToUserSpace')
    var call = (&g_CGContextConvertPointToUserSpace as anyptr) as fn(cg_context_t, objc.point_t):objc.point_t
    return call(c, point)
}

anyptr g_CGContextConvertSizeToDeviceSpace = null

pub fn cg_context_convert_size_to_device_space(cg_context_t c, objc.size_t size):objc.size_t {
    objc.cached_symbol(&g_CGContextConvertSizeToDeviceSpace, LIBRARY, 'CGContextConvertSizeToDeviceSpace')
    var call = (&g_CGContextConvertSizeToDeviceSpace as anyptr) as fn(cg_context_t, objc.size_t):objc.size_t
    return call(c, size)
}

anyptr g_CGContextConvertSizeToUserSpace = null

pub fn cg_context_convert_size_to_user_space(cg_context_t c, objc.size_t size):objc.size_t {
    objc.cached_symbol(&g_CGContextConvertSizeToUserSpace, LIBRARY, 'CGContextConvertSizeToUserSpace')
    var call = (&g_CGContextConvertSizeToUserSpace as anyptr) as fn(cg_context_t, objc.size_t):objc.size_t
    return call(c, size)
}

anyptr g_CGContextConvertRectToDeviceSpace = null

pub fn cg_context_convert_rect_to_device_space(cg_context_t c, objc.rect_t rect):objc.rect_t {
    objc.cached_symbol(&g_CGContextConvertRectToDeviceSpace, LIBRARY, 'CGContextConvertRectToDeviceSpace')
    var call = (&g_CGContextConvertRectToDeviceSpace as anyptr) as fn(cg_context_t, objc.rect_t):objc.rect_t
    return call(c, rect)
}

anyptr g_CGContextConvertRectToUserSpace = null

pub fn cg_context_convert_rect_to_user_space(cg_context_t c, objc.rect_t rect):objc.rect_t {
    objc.cached_symbol(&g_CGContextConvertRectToUserSpace, LIBRARY, 'CGContextConvertRectToUserSpace')
    var call = (&g_CGContextConvertRectToUserSpace as anyptr) as fn(cg_context_t, objc.rect_t):objc.rect_t
    return call(c, rect)
}

anyptr g_CGRenderingBufferProviderCreate = null

pub fn cg_rendering_buffer_provider_create(anyptr info, u64 size, fn(anyptr):anyptr lock_pointer, fn(anyptr, anyptr):void unlock_pointer, fn(anyptr):void release_info):cg_rendering_buffer_provider_t { // macOS 26
    objc.cached_symbol(&g_CGRenderingBufferProviderCreate, LIBRARY, 'CGRenderingBufferProviderCreate')
    var call = (&g_CGRenderingBufferProviderCreate as anyptr) as fn(anyptr, u64, anyptr, anyptr, anyptr):cg_rendering_buffer_provider_t
    var lock_pointer_block = objc.block1(lock_pointer, lock_pointer)
    var unlock_pointer_block = objc.block2(unlock_pointer, unlock_pointer)
    var release_info_block = objc.block1(release_info, release_info)
    return call(info, size, &lock_pointer_block as anyptr, &unlock_pointer_block as anyptr, &release_info_block as anyptr)
}

anyptr g_CGRenderingBufferProviderCreateWithCFData = null

pub fn cg_rendering_buffer_provider_create_with_cf_data(core_foundation.cf_mutable_data_t data):cg_rendering_buffer_provider_t { // macOS 26
    objc.cached_symbol(&g_CGRenderingBufferProviderCreateWithCFData, LIBRARY, 'CGRenderingBufferProviderCreateWithCFData')
    var call = (&g_CGRenderingBufferProviderCreateWithCFData as anyptr) as fn(core_foundation.cf_mutable_data_t):cg_rendering_buffer_provider_t
    return call(data)
}

anyptr g_CGRenderingBufferProviderGetSize = null

pub fn cg_rendering_buffer_provider_get_size(cg_rendering_buffer_provider_t provider):u64 { // macOS 26
    objc.cached_symbol(&g_CGRenderingBufferProviderGetSize, LIBRARY, 'CGRenderingBufferProviderGetSize')
    var call = (&g_CGRenderingBufferProviderGetSize as anyptr) as fn(cg_rendering_buffer_provider_t):u64
    return call(provider)
}

anyptr g_CGRenderingBufferLockBytePtr = null

pub fn cg_rendering_buffer_lock_byte_ptr(cg_rendering_buffer_provider_t provider):anyptr { // macOS 26
    objc.cached_symbol(&g_CGRenderingBufferLockBytePtr, LIBRARY, 'CGRenderingBufferLockBytePtr')
    var call = (&g_CGRenderingBufferLockBytePtr as anyptr) as fn(cg_rendering_buffer_provider_t):anyptr
    return call(provider)
}

anyptr g_CGRenderingBufferUnlockBytePtr = null

pub fn cg_rendering_buffer_unlock_byte_ptr(cg_rendering_buffer_provider_t provider) { // macOS 26
    objc.cached_symbol(&g_CGRenderingBufferUnlockBytePtr, LIBRARY, 'CGRenderingBufferUnlockBytePtr')
    var call = (&g_CGRenderingBufferUnlockBytePtr as anyptr) as fn(cg_rendering_buffer_provider_t):void
    call(provider)
}

anyptr g_CGRenderingBufferProviderGetTypeID = null

pub fn cg_rendering_buffer_provider_get_type_id():u64 { // macOS 26
    objc.cached_symbol(&g_CGRenderingBufferProviderGetTypeID, LIBRARY, 'CGRenderingBufferProviderGetTypeID')
    var call = (&g_CGRenderingBufferProviderGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGBitmapContextCreateWithData = null

pub fn cg_bitmap_context_create_with_data(anyptr data, u64 width, u64 height, u64 bits_per_component, u64 bytes_per_row, cg_color_space_t space, cg_bitmap_info_t bitmap_info, anyptr release_callback, anyptr release_info):cg_context_t {
    objc.cached_symbol(&g_CGBitmapContextCreateWithData, LIBRARY, 'CGBitmapContextCreateWithData')
    var call = (&g_CGBitmapContextCreateWithData as anyptr) as fn(anyptr, u64, u64, u64, u64, cg_color_space_t, cg_bitmap_info_t, anyptr, anyptr):cg_context_t
    return call(data, width, height, bits_per_component, bytes_per_row, space, bitmap_info, release_callback, release_info)
}

anyptr g_CGBitmapContextCreate = null

pub fn cg_bitmap_context_create(anyptr data, u64 width, u64 height, u64 bits_per_component, u64 bytes_per_row, cg_color_space_t space, cg_bitmap_info_t bitmap_info):cg_context_t {
    objc.cached_symbol(&g_CGBitmapContextCreate, LIBRARY, 'CGBitmapContextCreate')
    var call = (&g_CGBitmapContextCreate as anyptr) as fn(anyptr, u64, u64, u64, u64, cg_color_space_t, cg_bitmap_info_t):cg_context_t
    return call(data, width, height, bits_per_component, bytes_per_row, space, bitmap_info)
}

anyptr g_CGBitmapContextCreateAdaptive = null

pub fn cg_bitmap_context_create_adaptive(u64 width, u64 height, core_foundation.cf_dictionary_t auxiliary_info, fn(ptr<cg_content_info_t>, ptr<cg_bitmap_parameters_t>):bool on_resolve, fn(ptr<cg_content_info_t>, ptr<cg_bitmap_parameters_t>):cg_rendering_buffer_provider_t on_allocate, fn(cg_rendering_buffer_provider_t, ptr<cg_content_info_t>, ptr<cg_bitmap_parameters_t>):void on_free, fn(core_foundation.cf_error_t, ptr<cg_content_info_t>, ptr<cg_bitmap_parameters_t>):void on_error):cg_context_t { // macOS 26
    objc.cached_symbol(&g_CGBitmapContextCreateAdaptive, LIBRARY, 'CGBitmapContextCreateAdaptive')
    var call = (&g_CGBitmapContextCreateAdaptive as anyptr) as fn(u64, u64, core_foundation.cf_dictionary_t, anyptr, anyptr, anyptr, anyptr):cg_context_t
    var on_resolve_block = objc.block2(on_resolve, on_resolve)
    var on_allocate_block = objc.block2(on_allocate, on_allocate)
    var on_free_block = objc.block3(on_free, on_free)
    var on_error_block = objc.block3(on_error, on_error)
    return call(width, height, auxiliary_info, &on_resolve_block as anyptr, &on_allocate_block as anyptr, &on_free_block as anyptr, &on_error_block as anyptr)
}

anyptr g_kCGAdaptiveMaximumBitDepth = null

pub fn cg_adaptive_maximum_bit_depth():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGAdaptiveMaximumBitDepth, LIBRARY, 'kCGAdaptiveMaximumBitDepth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGBitmapContextGetData = null

pub fn cg_bitmap_context_get_data(cg_context_t context):anyptr {
    objc.cached_symbol(&g_CGBitmapContextGetData, LIBRARY, 'CGBitmapContextGetData')
    var call = (&g_CGBitmapContextGetData as anyptr) as fn(cg_context_t):anyptr
    return call(context)
}

anyptr g_CGBitmapContextGetWidth = null

pub fn cg_bitmap_context_get_width(cg_context_t context):u64 {
    objc.cached_symbol(&g_CGBitmapContextGetWidth, LIBRARY, 'CGBitmapContextGetWidth')
    var call = (&g_CGBitmapContextGetWidth as anyptr) as fn(cg_context_t):u64
    return call(context)
}

anyptr g_CGBitmapContextGetHeight = null

pub fn cg_bitmap_context_get_height(cg_context_t context):u64 {
    objc.cached_symbol(&g_CGBitmapContextGetHeight, LIBRARY, 'CGBitmapContextGetHeight')
    var call = (&g_CGBitmapContextGetHeight as anyptr) as fn(cg_context_t):u64
    return call(context)
}

anyptr g_CGBitmapContextGetBitsPerComponent = null

pub fn cg_bitmap_context_get_bits_per_component(cg_context_t context):u64 {
    objc.cached_symbol(&g_CGBitmapContextGetBitsPerComponent, LIBRARY, 'CGBitmapContextGetBitsPerComponent')
    var call = (&g_CGBitmapContextGetBitsPerComponent as anyptr) as fn(cg_context_t):u64
    return call(context)
}

anyptr g_CGBitmapContextGetBitsPerPixel = null

pub fn cg_bitmap_context_get_bits_per_pixel(cg_context_t context):u64 {
    objc.cached_symbol(&g_CGBitmapContextGetBitsPerPixel, LIBRARY, 'CGBitmapContextGetBitsPerPixel')
    var call = (&g_CGBitmapContextGetBitsPerPixel as anyptr) as fn(cg_context_t):u64
    return call(context)
}

anyptr g_CGBitmapContextGetBytesPerRow = null

pub fn cg_bitmap_context_get_bytes_per_row(cg_context_t context):u64 {
    objc.cached_symbol(&g_CGBitmapContextGetBytesPerRow, LIBRARY, 'CGBitmapContextGetBytesPerRow')
    var call = (&g_CGBitmapContextGetBytesPerRow as anyptr) as fn(cg_context_t):u64
    return call(context)
}

anyptr g_CGBitmapContextGetColorSpace = null

pub fn cg_bitmap_context_get_color_space(cg_context_t context):cg_color_space_t {
    objc.cached_symbol(&g_CGBitmapContextGetColorSpace, LIBRARY, 'CGBitmapContextGetColorSpace')
    var call = (&g_CGBitmapContextGetColorSpace as anyptr) as fn(cg_context_t):cg_color_space_t
    return call(context)
}

anyptr g_CGBitmapContextGetAlphaInfo = null

pub fn cg_bitmap_context_get_alpha_info(cg_context_t context):cg_image_alpha_info_t {
    objc.cached_symbol(&g_CGBitmapContextGetAlphaInfo, LIBRARY, 'CGBitmapContextGetAlphaInfo')
    var call = (&g_CGBitmapContextGetAlphaInfo as anyptr) as fn(cg_context_t):cg_image_alpha_info_t
    return call(context)
}

anyptr g_CGBitmapContextGetBitmapInfo = null

pub fn cg_bitmap_context_get_bitmap_info(cg_context_t context):cg_bitmap_info_t {
    objc.cached_symbol(&g_CGBitmapContextGetBitmapInfo, LIBRARY, 'CGBitmapContextGetBitmapInfo')
    var call = (&g_CGBitmapContextGetBitmapInfo as anyptr) as fn(cg_context_t):cg_bitmap_info_t
    return call(context)
}

anyptr g_CGBitmapContextCreateImage = null

pub fn cg_bitmap_context_create_image(cg_context_t context):cg_image_t {
    objc.cached_symbol(&g_CGBitmapContextCreateImage, LIBRARY, 'CGBitmapContextCreateImage')
    var call = (&g_CGBitmapContextCreateImage as anyptr) as fn(cg_context_t):cg_image_t
    return call(context)
}

anyptr g_CGColorConversionInfoGetTypeID = null

pub fn cg_color_conversion_info_get_type_id():u64 {
    objc.cached_symbol(&g_CGColorConversionInfoGetTypeID, LIBRARY, 'CGColorConversionInfoGetTypeID')
    var call = (&g_CGColorConversionInfoGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGColorConversionInfoCreate = null

pub fn cg_color_conversion_info_create(cg_color_space_t src, cg_color_space_t dst):cg_color_conversion_info_t {
    objc.cached_symbol(&g_CGColorConversionInfoCreate, LIBRARY, 'CGColorConversionInfoCreate')
    var call = (&g_CGColorConversionInfoCreate as anyptr) as fn(cg_color_space_t, cg_color_space_t):cg_color_conversion_info_t
    return call(src, dst)
}

anyptr g_CGColorConversionInfoCreateWithOptions = null

pub fn cg_color_conversion_info_create_with_options(cg_color_space_t src, cg_color_space_t dst, core_foundation.cf_dictionary_t options):cg_color_conversion_info_t {
    objc.cached_symbol(&g_CGColorConversionInfoCreateWithOptions, LIBRARY, 'CGColorConversionInfoCreateWithOptions')
    var call = (&g_CGColorConversionInfoCreateWithOptions as anyptr) as fn(cg_color_space_t, cg_color_space_t, core_foundation.cf_dictionary_t):cg_color_conversion_info_t
    return call(src, dst, options)
}

anyptr g_CGColorConversionInfoCreateForToneMapping = null

pub fn cg_color_conversion_info_create_for_tone_mapping(cg_color_space_t source, f32 source_headroom, cg_color_space_t target, f32 target_headroom, cg_tone_mapping_t method, core_foundation.cf_dictionary_t options, ptr<core_foundation.cf_error_t> error):cg_color_conversion_info_t { // macOS 15
    objc.cached_symbol(&g_CGColorConversionInfoCreateForToneMapping, LIBRARY, 'CGColorConversionInfoCreateForToneMapping')
    var call = (&g_CGColorConversionInfoCreateForToneMapping as anyptr) as fn(cg_color_space_t, f32, cg_color_space_t, f32, cg_tone_mapping_t, core_foundation.cf_dictionary_t, ptr<core_foundation.cf_error_t>):cg_color_conversion_info_t
    return call(source, source_headroom, target, target_headroom, method, options, error)
}

anyptr g_CGColorConversionInfoConvertData = null

pub fn cg_color_conversion_info_convert_data(cg_color_conversion_info_t info, u64 width, u64 height, anyptr dst_data, cg_color_buffer_format_t dst_format, anyptr src_data, cg_color_buffer_format_t src_format, core_foundation.cf_dictionary_t options):bool { // macOS 15
    objc.cached_symbol(&g_CGColorConversionInfoConvertData, LIBRARY, 'CGColorConversionInfoConvertData')
    var call = (&g_CGColorConversionInfoConvertData as anyptr) as fn(cg_color_conversion_info_t, u64, u64, anyptr, cg_color_buffer_format_t, anyptr, cg_color_buffer_format_t, core_foundation.cf_dictionary_t):bool
    return call(info, width, height, dst_data, dst_format, src_data, src_format, options)
}

anyptr g_kCGColorConversionBlackPointCompensation = null

pub fn cg_color_conversion_black_point_compensation():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorConversionBlackPointCompensation, LIBRARY, 'kCGColorConversionBlackPointCompensation') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGColorConversionTRCSize = null

pub fn cg_color_conversion_trc_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGColorConversionTRCSize, LIBRARY, 'kCGColorConversionTRCSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGConvertColorDataWithFormat = null

pub fn cg_convert_color_data_with_format(u64 width, u64 height, anyptr dst_data, cg_color_data_format_t dst_format, anyptr src_data, cg_color_data_format_t src_format, core_foundation.cf_dictionary_t options):bool {
    objc.cached_symbol(&g_CGConvertColorDataWithFormat, LIBRARY, 'CGConvertColorDataWithFormat')
    var call = (&g_CGConvertColorDataWithFormat as anyptr) as fn(u64, u64, anyptr, cg_color_data_format_t, anyptr, cg_color_data_format_t, core_foundation.cf_dictionary_t):bool
    return call(width, height, dst_data, dst_format, src_data, src_format, options)
}

anyptr g_CGDataConsumerGetTypeID = null

pub fn cg_data_consumer_get_type_id():u64 {
    objc.cached_symbol(&g_CGDataConsumerGetTypeID, LIBRARY, 'CGDataConsumerGetTypeID')
    var call = (&g_CGDataConsumerGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGDataConsumerCreate = null

pub fn cg_data_consumer_create(anyptr info, ptr<cg_data_consumer_callbacks_t> cbks):cg_data_consumer_t {
    objc.cached_symbol(&g_CGDataConsumerCreate, LIBRARY, 'CGDataConsumerCreate')
    var call = (&g_CGDataConsumerCreate as anyptr) as fn(anyptr, ptr<cg_data_consumer_callbacks_t>):cg_data_consumer_t
    return call(info, cbks)
}

anyptr g_CGDataConsumerCreateWithURL = null

pub fn cg_data_consumer_create_with_url(core_foundation.cf_url_t url):cg_data_consumer_t {
    objc.cached_symbol(&g_CGDataConsumerCreateWithURL, LIBRARY, 'CGDataConsumerCreateWithURL')
    var call = (&g_CGDataConsumerCreateWithURL as anyptr) as fn(core_foundation.cf_url_t):cg_data_consumer_t
    return call(url)
}

anyptr g_CGDataConsumerCreateWithCFData = null

pub fn cg_data_consumer_create_with_cf_data(core_foundation.cf_mutable_data_t data):cg_data_consumer_t {
    objc.cached_symbol(&g_CGDataConsumerCreateWithCFData, LIBRARY, 'CGDataConsumerCreateWithCFData')
    var call = (&g_CGDataConsumerCreateWithCFData as anyptr) as fn(core_foundation.cf_mutable_data_t):cg_data_consumer_t
    return call(data)
}

anyptr g_CGDataConsumerRetain = null

pub fn cg_data_consumer_retain(cg_data_consumer_t consumer):cg_data_consumer_t {
    objc.cached_symbol(&g_CGDataConsumerRetain, LIBRARY, 'CGDataConsumerRetain')
    var call = (&g_CGDataConsumerRetain as anyptr) as fn(cg_data_consumer_t):cg_data_consumer_t
    return call(consumer)
}

anyptr g_CGDataConsumerRelease = null

pub fn cg_data_consumer_release(cg_data_consumer_t consumer) {
    objc.cached_symbol(&g_CGDataConsumerRelease, LIBRARY, 'CGDataConsumerRelease')
    var call = (&g_CGDataConsumerRelease as anyptr) as fn(cg_data_consumer_t):void
    call(consumer)
}

anyptr g_CGErrorSetCallback = null

pub fn cg_error_set_callback(anyptr callback) {
    objc.cached_symbol(&g_CGErrorSetCallback, LIBRARY, 'CGErrorSetCallback')
    var call = (&g_CGErrorSetCallback as anyptr) as fn(anyptr):void
    call(callback)
}

anyptr g_CGLayerCreateWithContext = null

pub fn cg_layer_create_with_context(cg_context_t context, objc.size_t size, core_foundation.cf_dictionary_t auxiliary_info):cg_layer_t {
    objc.cached_symbol(&g_CGLayerCreateWithContext, LIBRARY, 'CGLayerCreateWithContext')
    var call = (&g_CGLayerCreateWithContext as anyptr) as fn(cg_context_t, objc.size_t, core_foundation.cf_dictionary_t):cg_layer_t
    return call(context, size, auxiliary_info)
}

anyptr g_CGLayerRetain = null

pub fn cg_layer_retain(cg_layer_t layer):cg_layer_t {
    objc.cached_symbol(&g_CGLayerRetain, LIBRARY, 'CGLayerRetain')
    var call = (&g_CGLayerRetain as anyptr) as fn(cg_layer_t):cg_layer_t
    return call(layer)
}

anyptr g_CGLayerRelease = null

pub fn cg_layer_release(cg_layer_t layer) {
    objc.cached_symbol(&g_CGLayerRelease, LIBRARY, 'CGLayerRelease')
    var call = (&g_CGLayerRelease as anyptr) as fn(cg_layer_t):void
    call(layer)
}

anyptr g_CGLayerGetSize = null

pub fn cg_layer_get_size(cg_layer_t layer):objc.size_t {
    objc.cached_symbol(&g_CGLayerGetSize, LIBRARY, 'CGLayerGetSize')
    var call = (&g_CGLayerGetSize as anyptr) as fn(cg_layer_t):objc.size_t
    return call(layer)
}

anyptr g_CGLayerGetContext = null

pub fn cg_layer_get_context(cg_layer_t layer):cg_context_t {
    objc.cached_symbol(&g_CGLayerGetContext, LIBRARY, 'CGLayerGetContext')
    var call = (&g_CGLayerGetContext as anyptr) as fn(cg_layer_t):cg_context_t
    return call(layer)
}

anyptr g_CGContextDrawLayerInRect = null

pub fn cg_context_draw_layer_in_rect(cg_context_t context, objc.rect_t rect, cg_layer_t layer) {
    objc.cached_symbol(&g_CGContextDrawLayerInRect, LIBRARY, 'CGContextDrawLayerInRect')
    var call = (&g_CGContextDrawLayerInRect as anyptr) as fn(cg_context_t, objc.rect_t, cg_layer_t):void
    call(context, rect, layer)
}

anyptr g_CGContextDrawLayerAtPoint = null

pub fn cg_context_draw_layer_at_point(cg_context_t context, objc.point_t point, cg_layer_t layer) {
    objc.cached_symbol(&g_CGContextDrawLayerAtPoint, LIBRARY, 'CGContextDrawLayerAtPoint')
    var call = (&g_CGContextDrawLayerAtPoint as anyptr) as fn(cg_context_t, objc.point_t, cg_layer_t):void
    call(context, point, layer)
}

anyptr g_CGLayerGetTypeID = null

pub fn cg_layer_get_type_id():u64 {
    objc.cached_symbol(&g_CGLayerGetTypeID, LIBRARY, 'CGLayerGetTypeID')
    var call = (&g_CGLayerGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGPDFContentStreamCreateWithPage = null

pub fn cg_pdf_content_stream_create_with_page(cg_pdf_page_t page):cg_pdf_content_stream_t {
    objc.cached_symbol(&g_CGPDFContentStreamCreateWithPage, LIBRARY, 'CGPDFContentStreamCreateWithPage')
    var call = (&g_CGPDFContentStreamCreateWithPage as anyptr) as fn(cg_pdf_page_t):cg_pdf_content_stream_t
    return call(page)
}

anyptr g_CGPDFContentStreamCreateWithStream = null

pub fn cg_pdf_content_stream_create_with_stream(cg_pdf_stream_t stream, cg_pdf_dictionary_t stream_resources, cg_pdf_content_stream_t parent):cg_pdf_content_stream_t {
    objc.cached_symbol(&g_CGPDFContentStreamCreateWithStream, LIBRARY, 'CGPDFContentStreamCreateWithStream')
    var call = (&g_CGPDFContentStreamCreateWithStream as anyptr) as fn(cg_pdf_stream_t, cg_pdf_dictionary_t, cg_pdf_content_stream_t):cg_pdf_content_stream_t
    return call(stream, stream_resources, parent)
}

anyptr g_CGPDFContentStreamRetain = null

pub fn cg_pdf_content_stream_retain(cg_pdf_content_stream_t cs):cg_pdf_content_stream_t {
    objc.cached_symbol(&g_CGPDFContentStreamRetain, LIBRARY, 'CGPDFContentStreamRetain')
    var call = (&g_CGPDFContentStreamRetain as anyptr) as fn(cg_pdf_content_stream_t):cg_pdf_content_stream_t
    return call(cs)
}

anyptr g_CGPDFContentStreamRelease = null

pub fn cg_pdf_content_stream_release(cg_pdf_content_stream_t cs) {
    objc.cached_symbol(&g_CGPDFContentStreamRelease, LIBRARY, 'CGPDFContentStreamRelease')
    var call = (&g_CGPDFContentStreamRelease as anyptr) as fn(cg_pdf_content_stream_t):void
    call(cs)
}

anyptr g_CGPDFContentStreamGetStreams = null

pub fn cg_pdf_content_stream_get_streams(cg_pdf_content_stream_t cs):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGPDFContentStreamGetStreams, LIBRARY, 'CGPDFContentStreamGetStreams')
    var call = (&g_CGPDFContentStreamGetStreams as anyptr) as fn(cg_pdf_content_stream_t):core_foundation.cf_array_t
    return call(cs)
}

anyptr g_CGPDFContentStreamGetResource = null

pub fn cg_pdf_content_stream_get_resource(cg_pdf_content_stream_t cs, libc.cstr category, libc.cstr name):cg_pdf_object_t {
    objc.cached_symbol(&g_CGPDFContentStreamGetResource, LIBRARY, 'CGPDFContentStreamGetResource')
    var call = (&g_CGPDFContentStreamGetResource as anyptr) as fn(cg_pdf_content_stream_t, libc.cstr, libc.cstr):cg_pdf_object_t
    return call(cs, category, name)
}

anyptr g_CGPDFMarkedContentItemRetain = null

pub fn cg_pdf_marked_content_item_retain(cg_pdf_marked_content_item_t marked_content_item):cg_pdf_marked_content_item_t { // macOS 27
    objc.cached_symbol(&g_CGPDFMarkedContentItemRetain, LIBRARY, 'CGPDFMarkedContentItemRetain')
    var call = (&g_CGPDFMarkedContentItemRetain as anyptr) as fn(cg_pdf_marked_content_item_t):cg_pdf_marked_content_item_t
    return call(marked_content_item)
}

anyptr g_CGPDFMarkedContentItemRelease = null

pub fn cg_pdf_marked_content_item_release(cg_pdf_marked_content_item_t marked_content_item) { // macOS 27
    objc.cached_symbol(&g_CGPDFMarkedContentItemRelease, LIBRARY, 'CGPDFMarkedContentItemRelease')
    var call = (&g_CGPDFMarkedContentItemRelease as anyptr) as fn(cg_pdf_marked_content_item_t):void
    call(marked_content_item)
}

anyptr g_CGPDFContextCreate = null

pub fn cg_pdf_context_create(cg_data_consumer_t consumer, ptr<objc.rect_t> media_box, core_foundation.cf_dictionary_t auxiliary_info):cg_context_t {
    objc.cached_symbol(&g_CGPDFContextCreate, LIBRARY, 'CGPDFContextCreate')
    var call = (&g_CGPDFContextCreate as anyptr) as fn(cg_data_consumer_t, ptr<objc.rect_t>, core_foundation.cf_dictionary_t):cg_context_t
    return call(consumer, media_box, auxiliary_info)
}

anyptr g_CGPDFContextCreateWithURL = null

pub fn cg_pdf_context_create_with_url(core_foundation.cf_url_t url, ptr<objc.rect_t> media_box, core_foundation.cf_dictionary_t auxiliary_info):cg_context_t {
    objc.cached_symbol(&g_CGPDFContextCreateWithURL, LIBRARY, 'CGPDFContextCreateWithURL')
    var call = (&g_CGPDFContextCreateWithURL as anyptr) as fn(core_foundation.cf_url_t, ptr<objc.rect_t>, core_foundation.cf_dictionary_t):cg_context_t
    return call(url, media_box, auxiliary_info)
}

anyptr g_CGPDFContextClose = null

pub fn cg_pdf_context_close(cg_context_t context) {
    objc.cached_symbol(&g_CGPDFContextClose, LIBRARY, 'CGPDFContextClose')
    var call = (&g_CGPDFContextClose as anyptr) as fn(cg_context_t):void
    call(context)
}

anyptr g_CGPDFContextBeginPage = null

pub fn cg_pdf_context_begin_page(cg_context_t context, core_foundation.cf_dictionary_t page_info) {
    objc.cached_symbol(&g_CGPDFContextBeginPage, LIBRARY, 'CGPDFContextBeginPage')
    var call = (&g_CGPDFContextBeginPage as anyptr) as fn(cg_context_t, core_foundation.cf_dictionary_t):void
    call(context, page_info)
}

anyptr g_CGPDFContextEndPage = null

pub fn cg_pdf_context_end_page(cg_context_t context) {
    objc.cached_symbol(&g_CGPDFContextEndPage, LIBRARY, 'CGPDFContextEndPage')
    var call = (&g_CGPDFContextEndPage as anyptr) as fn(cg_context_t):void
    call(context)
}

anyptr g_CGPDFContextAddDocumentMetadata = null

pub fn cg_pdf_context_add_document_metadata(cg_context_t context, core_foundation.cf_data_t metadata) {
    objc.cached_symbol(&g_CGPDFContextAddDocumentMetadata, LIBRARY, 'CGPDFContextAddDocumentMetadata')
    var call = (&g_CGPDFContextAddDocumentMetadata as anyptr) as fn(cg_context_t, core_foundation.cf_data_t):void
    call(context, metadata)
}

anyptr g_CGPDFContextSetParentTree = null

pub fn cg_pdf_context_set_parent_tree(cg_context_t context, cg_pdf_dictionary_t parent_tree_dictionary) {
    objc.cached_symbol(&g_CGPDFContextSetParentTree, LIBRARY, 'CGPDFContextSetParentTree')
    var call = (&g_CGPDFContextSetParentTree as anyptr) as fn(cg_context_t, cg_pdf_dictionary_t):void
    call(context, parent_tree_dictionary)
}

anyptr g_CGPDFContextSetIDTree = null

pub fn cg_pdf_context_set_id_tree(cg_context_t context, cg_pdf_dictionary_t id_tree_dictionary) {
    objc.cached_symbol(&g_CGPDFContextSetIDTree, LIBRARY, 'CGPDFContextSetIDTree')
    var call = (&g_CGPDFContextSetIDTree as anyptr) as fn(cg_context_t, cg_pdf_dictionary_t):void
    call(context, id_tree_dictionary)
}

anyptr g_CGPDFContextSetPageTagStructureTree = null

pub fn cg_pdf_context_set_page_tag_structure_tree(cg_context_t context, core_foundation.cf_dictionary_t page_tag_structure_tree_dictionary) {
    objc.cached_symbol(&g_CGPDFContextSetPageTagStructureTree, LIBRARY, 'CGPDFContextSetPageTagStructureTree')
    var call = (&g_CGPDFContextSetPageTagStructureTree as anyptr) as fn(cg_context_t, core_foundation.cf_dictionary_t):void
    call(context, page_tag_structure_tree_dictionary)
}

anyptr g_CGPDFContextSetURLForRect = null

pub fn cg_pdf_context_set_url_for_rect(cg_context_t context, core_foundation.cf_url_t url, objc.rect_t rect) {
    objc.cached_symbol(&g_CGPDFContextSetURLForRect, LIBRARY, 'CGPDFContextSetURLForRect')
    var call = (&g_CGPDFContextSetURLForRect as anyptr) as fn(cg_context_t, core_foundation.cf_url_t, objc.rect_t):void
    call(context, url, rect)
}

anyptr g_CGPDFContextAddDestinationAtPoint = null

pub fn cg_pdf_context_add_destination_at_point(cg_context_t context, core_foundation.cf_string_t name, objc.point_t point) {
    objc.cached_symbol(&g_CGPDFContextAddDestinationAtPoint, LIBRARY, 'CGPDFContextAddDestinationAtPoint')
    var call = (&g_CGPDFContextAddDestinationAtPoint as anyptr) as fn(cg_context_t, core_foundation.cf_string_t, objc.point_t):void
    call(context, name, point)
}

anyptr g_CGPDFContextSetDestinationForRect = null

pub fn cg_pdf_context_set_destination_for_rect(cg_context_t context, core_foundation.cf_string_t name, objc.rect_t rect) {
    objc.cached_symbol(&g_CGPDFContextSetDestinationForRect, LIBRARY, 'CGPDFContextSetDestinationForRect')
    var call = (&g_CGPDFContextSetDestinationForRect as anyptr) as fn(cg_context_t, core_foundation.cf_string_t, objc.rect_t):void
    call(context, name, rect)
}

anyptr g_kCGPDFContextMediaBox = null

pub fn cg_pdf_context_media_box():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextMediaBox, LIBRARY, 'kCGPDFContextMediaBox') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextCropBox = null

pub fn cg_pdf_context_crop_box():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextCropBox, LIBRARY, 'kCGPDFContextCropBox') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextBleedBox = null

pub fn cg_pdf_context_bleed_box():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextBleedBox, LIBRARY, 'kCGPDFContextBleedBox') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextTrimBox = null

pub fn cg_pdf_context_trim_box():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextTrimBox, LIBRARY, 'kCGPDFContextTrimBox') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextArtBox = null

pub fn cg_pdf_context_art_box():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextArtBox, LIBRARY, 'kCGPDFContextArtBox') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextTitle = null

pub fn cg_pdf_context_title():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextTitle, LIBRARY, 'kCGPDFContextTitle') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextAuthor = null

pub fn cg_pdf_context_author():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextAuthor, LIBRARY, 'kCGPDFContextAuthor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextSubject = null

pub fn cg_pdf_context_subject():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextSubject, LIBRARY, 'kCGPDFContextSubject') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextKeywords = null

pub fn cg_pdf_context_keywords():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextKeywords, LIBRARY, 'kCGPDFContextKeywords') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextCreator = null

pub fn cg_pdf_context_creator():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextCreator, LIBRARY, 'kCGPDFContextCreator') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextOwnerPassword = null

pub fn cg_pdf_context_owner_password():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextOwnerPassword, LIBRARY, 'kCGPDFContextOwnerPassword') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextUserPassword = null

pub fn cg_pdf_context_user_password():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextUserPassword, LIBRARY, 'kCGPDFContextUserPassword') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextEncryptionKeyLength = null

pub fn cg_pdf_context_encryption_key_length():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextEncryptionKeyLength, LIBRARY, 'kCGPDFContextEncryptionKeyLength') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextAllowsPrinting = null

pub fn cg_pdf_context_allows_printing():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextAllowsPrinting, LIBRARY, 'kCGPDFContextAllowsPrinting') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextAllowsCopying = null

pub fn cg_pdf_context_allows_copying():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextAllowsCopying, LIBRARY, 'kCGPDFContextAllowsCopying') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextOutputIntent = null

pub fn cg_pdf_context_output_intent():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextOutputIntent, LIBRARY, 'kCGPDFContextOutputIntent') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFXOutputIntentSubtype = null

pub fn cg_pdfx_output_intent_subtype():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFXOutputIntentSubtype, LIBRARY, 'kCGPDFXOutputIntentSubtype') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFXOutputConditionIdentifier = null

pub fn cg_pdfx_output_condition_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFXOutputConditionIdentifier, LIBRARY, 'kCGPDFXOutputConditionIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFXOutputCondition = null

pub fn cg_pdfx_output_condition():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFXOutputCondition, LIBRARY, 'kCGPDFXOutputCondition') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFXRegistryName = null

pub fn cg_pdfx_registry_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFXRegistryName, LIBRARY, 'kCGPDFXRegistryName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFXInfo = null

pub fn cg_pdfx_info():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFXInfo, LIBRARY, 'kCGPDFXInfo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFXDestinationOutputProfile = null

pub fn cg_pdfx_destination_output_profile():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFXDestinationOutputProfile, LIBRARY, 'kCGPDFXDestinationOutputProfile') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextOutputIntents = null

pub fn cg_pdf_context_output_intents():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextOutputIntents, LIBRARY, 'kCGPDFContextOutputIntents') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextAccessPermissions = null

pub fn cg_pdf_context_access_permissions():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextAccessPermissions, LIBRARY, 'kCGPDFContextAccessPermissions') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGPDFContextSetOutline = null

pub fn cg_pdf_context_set_outline(cg_context_t context, core_foundation.cf_dictionary_t outline) {
    objc.cached_symbol(&g_CGPDFContextSetOutline, LIBRARY, 'CGPDFContextSetOutline')
    var call = (&g_CGPDFContextSetOutline as anyptr) as fn(cg_context_t, core_foundation.cf_dictionary_t):void
    call(context, outline)
}

anyptr g_kCGPDFContextCreateLinearizedPDF = null

pub fn cg_pdf_context_create_linearized_pdf():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextCreateLinearizedPDF, LIBRARY, 'kCGPDFContextCreateLinearizedPDF') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGPDFContextCreatePDFA = null

pub fn cg_pdf_context_create_pdfa():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGPDFContextCreatePDFA, LIBRARY, 'kCGPDFContextCreatePDFA') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGPDFTagTypeGetName = null

pub fn cg_pdf_tag_type_get_name(cg_pdf_tag_type_t tag_type):libc.cstr {
    objc.cached_symbol(&g_CGPDFTagTypeGetName, LIBRARY, 'CGPDFTagTypeGetName')
    var call = (&g_CGPDFTagTypeGetName as anyptr) as fn(cg_pdf_tag_type_t):libc.cstr
    return call(tag_type)
}

anyptr g_kCGPDFTagPropertyActualText = null

pub fn cg_pdf_tag_property_actual_text():cg_pdf_tag_property_t {
    return *(objc.cached_symbol(&g_kCGPDFTagPropertyActualText, LIBRARY, 'kCGPDFTagPropertyActualText') as ptr<cg_pdf_tag_property_t>)
}

anyptr g_kCGPDFTagPropertyAlternativeText = null

pub fn cg_pdf_tag_property_alternative_text():cg_pdf_tag_property_t {
    return *(objc.cached_symbol(&g_kCGPDFTagPropertyAlternativeText, LIBRARY, 'kCGPDFTagPropertyAlternativeText') as ptr<cg_pdf_tag_property_t>)
}

anyptr g_kCGPDFTagPropertyTitleText = null

pub fn cg_pdf_tag_property_title_text():cg_pdf_tag_property_t {
    return *(objc.cached_symbol(&g_kCGPDFTagPropertyTitleText, LIBRARY, 'kCGPDFTagPropertyTitleText') as ptr<cg_pdf_tag_property_t>)
}

anyptr g_kCGPDFTagPropertyLanguageText = null

pub fn cg_pdf_tag_property_language_text():cg_pdf_tag_property_t {
    return *(objc.cached_symbol(&g_kCGPDFTagPropertyLanguageText, LIBRARY, 'kCGPDFTagPropertyLanguageText') as ptr<cg_pdf_tag_property_t>)
}

anyptr g_CGPDFContextBeginTag = null

pub fn cg_pdf_context_begin_tag(cg_context_t context, cg_pdf_tag_type_t tag_type, core_foundation.cf_dictionary_t tag_properties) {
    objc.cached_symbol(&g_CGPDFContextBeginTag, LIBRARY, 'CGPDFContextBeginTag')
    var call = (&g_CGPDFContextBeginTag as anyptr) as fn(cg_context_t, cg_pdf_tag_type_t, core_foundation.cf_dictionary_t):void
    call(context, tag_type, tag_properties)
}

anyptr g_CGPDFContextEndTag = null

pub fn cg_pdf_context_end_tag(cg_context_t context) {
    objc.cached_symbol(&g_CGPDFContextEndTag, LIBRARY, 'CGPDFContextEndTag')
    var call = (&g_CGPDFContextEndTag as anyptr) as fn(cg_context_t):void
    call(context)
}

anyptr g_CGPDFContextBeginMarkedContentSequence = null

pub fn cg_pdf_context_begin_marked_content_sequence(cg_context_t context, cg_pdf_tag_type_t tag_type):cg_pdf_marked_content_item_t { // macOS 27
    objc.cached_symbol(&g_CGPDFContextBeginMarkedContentSequence, LIBRARY, 'CGPDFContextBeginMarkedContentSequence')
    var call = (&g_CGPDFContextBeginMarkedContentSequence as anyptr) as fn(cg_context_t, cg_pdf_tag_type_t):cg_pdf_marked_content_item_t
    return call(context, tag_type)
}

anyptr g_CGPDFContextBeginNonStructuralMarkedContentSequence = null

pub fn cg_pdf_context_begin_non_structural_marked_content_sequence(cg_context_t context, cg_pdf_tag_type_t tag_type) { // macOS 27
    objc.cached_symbol(&g_CGPDFContextBeginNonStructuralMarkedContentSequence, LIBRARY, 'CGPDFContextBeginNonStructuralMarkedContentSequence')
    var call = (&g_CGPDFContextBeginNonStructuralMarkedContentSequence as anyptr) as fn(cg_context_t, cg_pdf_tag_type_t):void
    call(context, tag_type)
}

anyptr g_CGPDFContextEndMarkedContentSequence = null

pub fn cg_pdf_context_end_marked_content_sequence(cg_context_t context) { // macOS 27
    objc.cached_symbol(&g_CGPDFContextEndMarkedContentSequence, LIBRARY, 'CGPDFContextEndMarkedContentSequence')
    var call = (&g_CGPDFContextEndMarkedContentSequence as anyptr) as fn(cg_context_t):void
    call(context)
}

anyptr g_CGPDFContextBeginObjectReference = null

pub fn cg_pdf_context_begin_object_reference(cg_context_t context):cg_pdf_marked_content_item_t { // macOS 27
    objc.cached_symbol(&g_CGPDFContextBeginObjectReference, LIBRARY, 'CGPDFContextBeginObjectReference')
    var call = (&g_CGPDFContextBeginObjectReference as anyptr) as fn(cg_context_t):cg_pdf_marked_content_item_t
    return call(context)
}

anyptr g_CGPDFContextEndObjectReference = null

pub fn cg_pdf_context_end_object_reference(cg_context_t context) { // macOS 27
    objc.cached_symbol(&g_CGPDFContextEndObjectReference, LIBRARY, 'CGPDFContextEndObjectReference')
    var call = (&g_CGPDFContextEndObjectReference as anyptr) as fn(cg_context_t):void
    call(context)
}

anyptr g_CGPDFContextAddStructureTreeRootChild = null

pub fn cg_pdf_context_add_structure_tree_root_child(cg_context_t context, cg_pdf_structure_element_t structure_element):i32 { // macOS 27
    objc.cached_symbol(&g_CGPDFContextAddStructureTreeRootChild, LIBRARY, 'CGPDFContextAddStructureTreeRootChild')
    var call = (&g_CGPDFContextAddStructureTreeRootChild as anyptr) as fn(cg_context_t, cg_pdf_structure_element_t):i32
    return call(context, structure_element)
}

anyptr g_CGPDFStructureElementCreate = null

pub fn cg_pdf_structure_element_create(cg_pdf_tag_type_t type_):cg_pdf_structure_element_t { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementCreate, LIBRARY, 'CGPDFStructureElementCreate')
    var call = (&g_CGPDFStructureElementCreate as anyptr) as fn(cg_pdf_tag_type_t):cg_pdf_structure_element_t
    return call(type_)
}

anyptr g_CGPDFStructureElementRetain = null

pub fn cg_pdf_structure_element_retain(cg_pdf_structure_element_t structure_elemnt):cg_pdf_structure_element_t { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementRetain, LIBRARY, 'CGPDFStructureElementRetain')
    var call = (&g_CGPDFStructureElementRetain as anyptr) as fn(cg_pdf_structure_element_t):cg_pdf_structure_element_t
    return call(structure_elemnt)
}

anyptr g_CGPDFStructureElementRelease = null

pub fn cg_pdf_structure_element_release(cg_pdf_structure_element_t structure_elemnt) { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementRelease, LIBRARY, 'CGPDFStructureElementRelease')
    var call = (&g_CGPDFStructureElementRelease as anyptr) as fn(cg_pdf_structure_element_t):void
    call(structure_elemnt)
}

anyptr g_CGPDFStructureElementSetTitle = null

pub fn cg_pdf_structure_element_set_title(cg_pdf_structure_element_t structure_element, core_foundation.cf_string_t title) { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementSetTitle, LIBRARY, 'CGPDFStructureElementSetTitle')
    var call = (&g_CGPDFStructureElementSetTitle as anyptr) as fn(cg_pdf_structure_element_t, core_foundation.cf_string_t):void
    call(structure_element, title)
}

anyptr g_CGPDFStructureElementSetLanguageIdentifier = null

pub fn cg_pdf_structure_element_set_language_identifier(cg_pdf_structure_element_t structure_element, core_foundation.cf_string_t language_id) { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementSetLanguageIdentifier, LIBRARY, 'CGPDFStructureElementSetLanguageIdentifier')
    var call = (&g_CGPDFStructureElementSetLanguageIdentifier as anyptr) as fn(cg_pdf_structure_element_t, core_foundation.cf_string_t):void
    call(structure_element, language_id)
}

anyptr g_CGPDFStructureElementSetAlternativeText = null

pub fn cg_pdf_structure_element_set_alternative_text(cg_pdf_structure_element_t structure_element, core_foundation.cf_string_t alternative_text) { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementSetAlternativeText, LIBRARY, 'CGPDFStructureElementSetAlternativeText')
    var call = (&g_CGPDFStructureElementSetAlternativeText as anyptr) as fn(cg_pdf_structure_element_t, core_foundation.cf_string_t):void
    call(structure_element, alternative_text)
}

anyptr g_CGPDFStructureElementSetExpansionText = null

pub fn cg_pdf_structure_element_set_expansion_text(cg_pdf_structure_element_t structure_element, core_foundation.cf_string_t expansion_text) { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementSetExpansionText, LIBRARY, 'CGPDFStructureElementSetExpansionText')
    var call = (&g_CGPDFStructureElementSetExpansionText as anyptr) as fn(cg_pdf_structure_element_t, core_foundation.cf_string_t):void
    call(structure_element, expansion_text)
}

anyptr g_CGPDFStructureElementSetActualText = null

pub fn cg_pdf_structure_element_set_actual_text(cg_pdf_structure_element_t structure_element, core_foundation.cf_string_t actual_text) { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementSetActualText, LIBRARY, 'CGPDFStructureElementSetActualText')
    var call = (&g_CGPDFStructureElementSetActualText as anyptr) as fn(cg_pdf_structure_element_t, core_foundation.cf_string_t):void
    call(structure_element, actual_text)
}

anyptr g_CGPDFStructureElementAddStructureElement = null

pub fn cg_pdf_structure_element_add_structure_element(cg_pdf_structure_element_t structure_element, cg_pdf_structure_element_t child_structure_element):i32 { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementAddStructureElement, LIBRARY, 'CGPDFStructureElementAddStructureElement')
    var call = (&g_CGPDFStructureElementAddStructureElement as anyptr) as fn(cg_pdf_structure_element_t, cg_pdf_structure_element_t):i32
    return call(structure_element, child_structure_element)
}

anyptr g_CGPDFStructureElementAddMarkedContentItem = null

pub fn cg_pdf_structure_element_add_marked_content_item(cg_pdf_structure_element_t structure_element, cg_pdf_marked_content_item_t marked_content_item):i32 { // macOS 27
    objc.cached_symbol(&g_CGPDFStructureElementAddMarkedContentItem, LIBRARY, 'CGPDFStructureElementAddMarkedContentItem')
    var call = (&g_CGPDFStructureElementAddMarkedContentItem as anyptr) as fn(cg_pdf_structure_element_t, cg_pdf_marked_content_item_t):i32
    return call(structure_element, marked_content_item)
}

anyptr g_CGPDFScannerCreate = null

pub fn cg_pdf_scanner_create(cg_pdf_content_stream_t cs, cg_pdf_operator_table_t table, anyptr info):cg_pdf_scanner_t {
    objc.cached_symbol(&g_CGPDFScannerCreate, LIBRARY, 'CGPDFScannerCreate')
    var call = (&g_CGPDFScannerCreate as anyptr) as fn(cg_pdf_content_stream_t, cg_pdf_operator_table_t, anyptr):cg_pdf_scanner_t
    return call(cs, table, info)
}

anyptr g_CGPDFScannerRetain = null

pub fn cg_pdf_scanner_retain(cg_pdf_scanner_t scanner):cg_pdf_scanner_t {
    objc.cached_symbol(&g_CGPDFScannerRetain, LIBRARY, 'CGPDFScannerRetain')
    var call = (&g_CGPDFScannerRetain as anyptr) as fn(cg_pdf_scanner_t):cg_pdf_scanner_t
    return call(scanner)
}

anyptr g_CGPDFScannerRelease = null

pub fn cg_pdf_scanner_release(cg_pdf_scanner_t scanner) {
    objc.cached_symbol(&g_CGPDFScannerRelease, LIBRARY, 'CGPDFScannerRelease')
    var call = (&g_CGPDFScannerRelease as anyptr) as fn(cg_pdf_scanner_t):void
    call(scanner)
}

anyptr g_CGPDFScannerScan = null

pub fn cg_pdf_scanner_scan(cg_pdf_scanner_t scanner):bool {
    objc.cached_symbol(&g_CGPDFScannerScan, LIBRARY, 'CGPDFScannerScan')
    var call = (&g_CGPDFScannerScan as anyptr) as fn(cg_pdf_scanner_t):bool
    return call(scanner)
}

anyptr g_CGPDFScannerGetContentStream = null

pub fn cg_pdf_scanner_get_content_stream(cg_pdf_scanner_t scanner):cg_pdf_content_stream_t {
    objc.cached_symbol(&g_CGPDFScannerGetContentStream, LIBRARY, 'CGPDFScannerGetContentStream')
    var call = (&g_CGPDFScannerGetContentStream as anyptr) as fn(cg_pdf_scanner_t):cg_pdf_content_stream_t
    return call(scanner)
}

anyptr g_CGPDFScannerPopObject = null

pub fn cg_pdf_scanner_pop_object(cg_pdf_scanner_t scanner, ptr<cg_pdf_object_t> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopObject, LIBRARY, 'CGPDFScannerPopObject')
    var call = (&g_CGPDFScannerPopObject as anyptr) as fn(cg_pdf_scanner_t, ptr<cg_pdf_object_t>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerPopBoolean = null

pub fn cg_pdf_scanner_pop_boolean(cg_pdf_scanner_t scanner, ptr<u8> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopBoolean, LIBRARY, 'CGPDFScannerPopBoolean')
    var call = (&g_CGPDFScannerPopBoolean as anyptr) as fn(cg_pdf_scanner_t, ptr<u8>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerPopInteger = null

pub fn cg_pdf_scanner_pop_integer(cg_pdf_scanner_t scanner, ptr<i64> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopInteger, LIBRARY, 'CGPDFScannerPopInteger')
    var call = (&g_CGPDFScannerPopInteger as anyptr) as fn(cg_pdf_scanner_t, ptr<i64>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerPopNumber = null

pub fn cg_pdf_scanner_pop_number(cg_pdf_scanner_t scanner, ptr<f64> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopNumber, LIBRARY, 'CGPDFScannerPopNumber')
    var call = (&g_CGPDFScannerPopNumber as anyptr) as fn(cg_pdf_scanner_t, ptr<f64>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerPopName = null

pub fn cg_pdf_scanner_pop_name(cg_pdf_scanner_t scanner, ptr<libc.cstr> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopName, LIBRARY, 'CGPDFScannerPopName')
    var call = (&g_CGPDFScannerPopName as anyptr) as fn(cg_pdf_scanner_t, ptr<libc.cstr>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerPopString = null

pub fn cg_pdf_scanner_pop_string(cg_pdf_scanner_t scanner, ptr<cg_pdf_string_t> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopString, LIBRARY, 'CGPDFScannerPopString')
    var call = (&g_CGPDFScannerPopString as anyptr) as fn(cg_pdf_scanner_t, ptr<cg_pdf_string_t>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerPopArray = null

pub fn cg_pdf_scanner_pop_array(cg_pdf_scanner_t scanner, ptr<cg_pdf_array_t> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopArray, LIBRARY, 'CGPDFScannerPopArray')
    var call = (&g_CGPDFScannerPopArray as anyptr) as fn(cg_pdf_scanner_t, ptr<cg_pdf_array_t>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerPopDictionary = null

pub fn cg_pdf_scanner_pop_dictionary(cg_pdf_scanner_t scanner, ptr<cg_pdf_dictionary_t> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopDictionary, LIBRARY, 'CGPDFScannerPopDictionary')
    var call = (&g_CGPDFScannerPopDictionary as anyptr) as fn(cg_pdf_scanner_t, ptr<cg_pdf_dictionary_t>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerPopStream = null

pub fn cg_pdf_scanner_pop_stream(cg_pdf_scanner_t scanner, ptr<cg_pdf_stream_t> value):bool {
    objc.cached_symbol(&g_CGPDFScannerPopStream, LIBRARY, 'CGPDFScannerPopStream')
    var call = (&g_CGPDFScannerPopStream as anyptr) as fn(cg_pdf_scanner_t, ptr<cg_pdf_stream_t>):bool
    return call(scanner, value)
}

anyptr g_CGPDFScannerStop = null

pub fn cg_pdf_scanner_stop(cg_pdf_scanner_t s) {
    objc.cached_symbol(&g_CGPDFScannerStop, LIBRARY, 'CGPDFScannerStop')
    var call = (&g_CGPDFScannerStop as anyptr) as fn(cg_pdf_scanner_t):void
    call(s)
}

anyptr g_CGPDFOperatorTableCreate = null

pub fn cg_pdf_operator_table_create():cg_pdf_operator_table_t {
    objc.cached_symbol(&g_CGPDFOperatorTableCreate, LIBRARY, 'CGPDFOperatorTableCreate')
    var call = (&g_CGPDFOperatorTableCreate as anyptr) as fn():cg_pdf_operator_table_t
    return call()
}

anyptr g_CGPDFOperatorTableRetain = null

pub fn cg_pdf_operator_table_retain(cg_pdf_operator_table_t table):cg_pdf_operator_table_t {
    objc.cached_symbol(&g_CGPDFOperatorTableRetain, LIBRARY, 'CGPDFOperatorTableRetain')
    var call = (&g_CGPDFOperatorTableRetain as anyptr) as fn(cg_pdf_operator_table_t):cg_pdf_operator_table_t
    return call(table)
}

anyptr g_CGPDFOperatorTableRelease = null

pub fn cg_pdf_operator_table_release(cg_pdf_operator_table_t table) {
    objc.cached_symbol(&g_CGPDFOperatorTableRelease, LIBRARY, 'CGPDFOperatorTableRelease')
    var call = (&g_CGPDFOperatorTableRelease as anyptr) as fn(cg_pdf_operator_table_t):void
    call(table)
}

anyptr g_CGPDFOperatorTableSetCallback = null

pub fn cg_pdf_operator_table_set_callback(cg_pdf_operator_table_t table, libc.cstr name, anyptr callback) {
    objc.cached_symbol(&g_CGPDFOperatorTableSetCallback, LIBRARY, 'CGPDFOperatorTableSetCallback')
    var call = (&g_CGPDFOperatorTableSetCallback as anyptr) as fn(cg_pdf_operator_table_t, libc.cstr, anyptr):void
    call(table, name, callback)
}

anyptr g_kCGWindowNumber = null

pub fn cg_window_number():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowNumber, LIBRARY, 'kCGWindowNumber') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowStoreType = null

pub fn cg_window_store_type():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowStoreType, LIBRARY, 'kCGWindowStoreType') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowLayer = null

pub fn cg_window_layer():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowLayer, LIBRARY, 'kCGWindowLayer') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowBounds = null

pub fn cg_window_bounds():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowBounds, LIBRARY, 'kCGWindowBounds') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowSharingState = null

pub fn cg_window_sharing_state():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowSharingState, LIBRARY, 'kCGWindowSharingState') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowAlpha = null

pub fn cg_window_alpha():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowAlpha, LIBRARY, 'kCGWindowAlpha') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowOwnerPID = null

pub fn cg_window_owner_pid():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowOwnerPID, LIBRARY, 'kCGWindowOwnerPID') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowMemoryUsage = null

pub fn cg_window_memory_usage():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowMemoryUsage, LIBRARY, 'kCGWindowMemoryUsage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowOwnerName = null

pub fn cg_window_owner_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowOwnerName, LIBRARY, 'kCGWindowOwnerName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowName = null

pub fn cg_window_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowName, LIBRARY, 'kCGWindowName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowIsOnscreen = null

pub fn cg_window_is_onscreen():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowIsOnscreen, LIBRARY, 'kCGWindowIsOnscreen') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGWindowBackingLocationVideoMemory = null

pub fn cg_window_backing_location_video_memory():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGWindowBackingLocationVideoMemory, LIBRARY, 'kCGWindowBackingLocationVideoMemory') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGWindowListCopyWindowInfo = null

pub fn cg_window_list_copy_window_info(cg_window_list_option_t option, u32 relative_to_window):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGWindowListCopyWindowInfo, LIBRARY, 'CGWindowListCopyWindowInfo')
    var call = (&g_CGWindowListCopyWindowInfo as anyptr) as fn(cg_window_list_option_t, u32):core_foundation.cf_array_t
    return call(option, relative_to_window)
}

anyptr g_CGWindowListCreate = null

pub fn cg_window_list_create(cg_window_list_option_t option, u32 relative_to_window):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGWindowListCreate, LIBRARY, 'CGWindowListCreate')
    var call = (&g_CGWindowListCreate as anyptr) as fn(cg_window_list_option_t, u32):core_foundation.cf_array_t
    return call(option, relative_to_window)
}

anyptr g_CGWindowListCreateDescriptionFromArray = null

pub fn cg_window_list_create_description_from_array(core_foundation.cf_array_t window_array):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGWindowListCreateDescriptionFromArray, LIBRARY, 'CGWindowListCreateDescriptionFromArray')
    var call = (&g_CGWindowListCreateDescriptionFromArray as anyptr) as fn(core_foundation.cf_array_t):core_foundation.cf_array_t
    return call(window_array)
}

anyptr g_CGWindowListCreateImage = null

pub fn cg_window_list_create_image(objc.rect_t screen_bounds, cg_window_list_option_t list_option, u32 window_id, cg_window_image_option_t image_option):cg_image_t {
    objc.cached_symbol(&g_CGWindowListCreateImage, LIBRARY, 'CGWindowListCreateImage')
    var call = (&g_CGWindowListCreateImage as anyptr) as fn(objc.rect_t, cg_window_list_option_t, u32, cg_window_image_option_t):cg_image_t
    return call(screen_bounds, list_option, window_id, image_option)
}

anyptr g_CGWindowListCreateImageFromArray = null

pub fn cg_window_list_create_image_from_array(objc.rect_t screen_bounds, core_foundation.cf_array_t window_array, cg_window_image_option_t image_option):cg_image_t {
    objc.cached_symbol(&g_CGWindowListCreateImageFromArray, LIBRARY, 'CGWindowListCreateImageFromArray')
    var call = (&g_CGWindowListCreateImageFromArray as anyptr) as fn(objc.rect_t, core_foundation.cf_array_t, cg_window_image_option_t):cg_image_t
    return call(screen_bounds, window_array, image_option)
}

anyptr g_CGPreflightScreenCaptureAccess = null

pub fn cg_preflight_screen_capture_access():bool {
    objc.cached_symbol(&g_CGPreflightScreenCaptureAccess, LIBRARY, 'CGPreflightScreenCaptureAccess')
    var call = (&g_CGPreflightScreenCaptureAccess as anyptr) as fn():bool
    return call()
}

anyptr g_CGRequestScreenCaptureAccess = null

pub fn cg_request_screen_capture_access():bool {
    objc.cached_symbol(&g_CGRequestScreenCaptureAccess, LIBRARY, 'CGRequestScreenCaptureAccess')
    var call = (&g_CGRequestScreenCaptureAccess as anyptr) as fn():bool
    return call()
}

anyptr g_CGWindowLevelForKey = null

pub fn cg_window_level_for_key(cg_window_level_key_t key):i32 {
    objc.cached_symbol(&g_CGWindowLevelForKey, LIBRARY, 'CGWindowLevelForKey')
    var call = (&g_CGWindowLevelForKey as anyptr) as fn(cg_window_level_key_t):i32
    return call(key)
}

anyptr g_CGMainDisplayID = null

pub fn cg_main_display_id():u32 {
    objc.cached_symbol(&g_CGMainDisplayID, LIBRARY, 'CGMainDisplayID')
    var call = (&g_CGMainDisplayID as anyptr) as fn():u32
    return call()
}

anyptr g_CGGetDisplaysWithPoint = null

pub fn cg_get_displays_with_point(objc.point_t point, u32 max_displays, ptr<u32> displays, ptr<u32> matching_display_count):cg_error_t {
    objc.cached_symbol(&g_CGGetDisplaysWithPoint, LIBRARY, 'CGGetDisplaysWithPoint')
    var call = (&g_CGGetDisplaysWithPoint as anyptr) as fn(objc.point_t, u32, ptr<u32>, ptr<u32>):cg_error_t
    return call(point, max_displays, displays, matching_display_count)
}

anyptr g_CGGetDisplaysWithRect = null

pub fn cg_get_displays_with_rect(objc.rect_t rect, u32 max_displays, ptr<u32> displays, ptr<u32> matching_display_count):cg_error_t {
    objc.cached_symbol(&g_CGGetDisplaysWithRect, LIBRARY, 'CGGetDisplaysWithRect')
    var call = (&g_CGGetDisplaysWithRect as anyptr) as fn(objc.rect_t, u32, ptr<u32>, ptr<u32>):cg_error_t
    return call(rect, max_displays, displays, matching_display_count)
}

anyptr g_CGGetDisplaysWithOpenGLDisplayMask = null

pub fn cg_get_displays_with_open_gl_display_mask(u32 mask, u32 max_displays, ptr<u32> displays, ptr<u32> matching_display_count):cg_error_t {
    objc.cached_symbol(&g_CGGetDisplaysWithOpenGLDisplayMask, LIBRARY, 'CGGetDisplaysWithOpenGLDisplayMask')
    var call = (&g_CGGetDisplaysWithOpenGLDisplayMask as anyptr) as fn(u32, u32, ptr<u32>, ptr<u32>):cg_error_t
    return call(mask, max_displays, displays, matching_display_count)
}

anyptr g_CGGetActiveDisplayList = null

pub fn cg_get_active_display_list(u32 max_displays, ptr<u32> active_displays, ptr<u32> display_count):cg_error_t {
    objc.cached_symbol(&g_CGGetActiveDisplayList, LIBRARY, 'CGGetActiveDisplayList')
    var call = (&g_CGGetActiveDisplayList as anyptr) as fn(u32, ptr<u32>, ptr<u32>):cg_error_t
    return call(max_displays, active_displays, display_count)
}

anyptr g_CGGetOnlineDisplayList = null

pub fn cg_get_online_display_list(u32 max_displays, ptr<u32> online_displays, ptr<u32> display_count):cg_error_t {
    objc.cached_symbol(&g_CGGetOnlineDisplayList, LIBRARY, 'CGGetOnlineDisplayList')
    var call = (&g_CGGetOnlineDisplayList as anyptr) as fn(u32, ptr<u32>, ptr<u32>):cg_error_t
    return call(max_displays, online_displays, display_count)
}

anyptr g_CGDisplayIDToOpenGLDisplayMask = null

pub fn cg_display_id_to_open_gl_display_mask(u32 display):u32 {
    objc.cached_symbol(&g_CGDisplayIDToOpenGLDisplayMask, LIBRARY, 'CGDisplayIDToOpenGLDisplayMask')
    var call = (&g_CGDisplayIDToOpenGLDisplayMask as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGOpenGLDisplayMaskToDisplayID = null

pub fn cg_open_gl_display_mask_to_display_id(u32 mask):u32 {
    objc.cached_symbol(&g_CGOpenGLDisplayMaskToDisplayID, LIBRARY, 'CGOpenGLDisplayMaskToDisplayID')
    var call = (&g_CGOpenGLDisplayMaskToDisplayID as anyptr) as fn(u32):u32
    return call(mask)
}

anyptr g_CGDisplayBounds = null

pub fn cg_display_bounds(u32 display):objc.rect_t {
    objc.cached_symbol(&g_CGDisplayBounds, LIBRARY, 'CGDisplayBounds')
    var call = (&g_CGDisplayBounds as anyptr) as fn(u32):objc.rect_t
    return call(display)
}

anyptr g_CGDisplayPixelsWide = null

pub fn cg_display_pixels_wide(u32 display):u64 {
    objc.cached_symbol(&g_CGDisplayPixelsWide, LIBRARY, 'CGDisplayPixelsWide')
    var call = (&g_CGDisplayPixelsWide as anyptr) as fn(u32):u64
    return call(display)
}

anyptr g_CGDisplayPixelsHigh = null

pub fn cg_display_pixels_high(u32 display):u64 {
    objc.cached_symbol(&g_CGDisplayPixelsHigh, LIBRARY, 'CGDisplayPixelsHigh')
    var call = (&g_CGDisplayPixelsHigh as anyptr) as fn(u32):u64
    return call(display)
}

anyptr g_CGDisplayCopyAllDisplayModes = null

pub fn cg_display_copy_all_display_modes(u32 display, core_foundation.cf_dictionary_t options):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CGDisplayCopyAllDisplayModes, LIBRARY, 'CGDisplayCopyAllDisplayModes')
    var call = (&g_CGDisplayCopyAllDisplayModes as anyptr) as fn(u32, core_foundation.cf_dictionary_t):core_foundation.cf_array_t
    return call(display, options)
}

anyptr g_kCGDisplayShowDuplicateLowResolutionModes = null

pub fn cg_display_show_duplicate_low_resolution_modes():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayShowDuplicateLowResolutionModes, LIBRARY, 'kCGDisplayShowDuplicateLowResolutionModes') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGDisplayCopyDisplayMode = null

pub fn cg_display_copy_display_mode(u32 display):cg_display_mode_t {
    objc.cached_symbol(&g_CGDisplayCopyDisplayMode, LIBRARY, 'CGDisplayCopyDisplayMode')
    var call = (&g_CGDisplayCopyDisplayMode as anyptr) as fn(u32):cg_display_mode_t
    return call(display)
}

anyptr g_CGDisplaySetDisplayMode = null

pub fn cg_display_set_display_mode(u32 display, cg_display_mode_t mode, core_foundation.cf_dictionary_t options):cg_error_t {
    objc.cached_symbol(&g_CGDisplaySetDisplayMode, LIBRARY, 'CGDisplaySetDisplayMode')
    var call = (&g_CGDisplaySetDisplayMode as anyptr) as fn(u32, cg_display_mode_t, core_foundation.cf_dictionary_t):cg_error_t
    return call(display, mode, options)
}

anyptr g_CGDisplayModeGetWidth = null

pub fn cg_display_mode_get_width(cg_display_mode_t mode):u64 {
    objc.cached_symbol(&g_CGDisplayModeGetWidth, LIBRARY, 'CGDisplayModeGetWidth')
    var call = (&g_CGDisplayModeGetWidth as anyptr) as fn(cg_display_mode_t):u64
    return call(mode)
}

anyptr g_CGDisplayModeGetHeight = null

pub fn cg_display_mode_get_height(cg_display_mode_t mode):u64 {
    objc.cached_symbol(&g_CGDisplayModeGetHeight, LIBRARY, 'CGDisplayModeGetHeight')
    var call = (&g_CGDisplayModeGetHeight as anyptr) as fn(cg_display_mode_t):u64
    return call(mode)
}

anyptr g_CGDisplayModeGetRefreshRate = null

pub fn cg_display_mode_get_refresh_rate(cg_display_mode_t mode):f64 {
    objc.cached_symbol(&g_CGDisplayModeGetRefreshRate, LIBRARY, 'CGDisplayModeGetRefreshRate')
    var call = (&g_CGDisplayModeGetRefreshRate as anyptr) as fn(cg_display_mode_t):f64
    return call(mode)
}

anyptr g_CGDisplayModeGetIOFlags = null

pub fn cg_display_mode_get_io_flags(cg_display_mode_t mode):u32 {
    objc.cached_symbol(&g_CGDisplayModeGetIOFlags, LIBRARY, 'CGDisplayModeGetIOFlags')
    var call = (&g_CGDisplayModeGetIOFlags as anyptr) as fn(cg_display_mode_t):u32
    return call(mode)
}

anyptr g_CGDisplayModeGetIODisplayModeID = null

pub fn cg_display_mode_get_io_display_mode_id(cg_display_mode_t mode):i32 {
    objc.cached_symbol(&g_CGDisplayModeGetIODisplayModeID, LIBRARY, 'CGDisplayModeGetIODisplayModeID')
    var call = (&g_CGDisplayModeGetIODisplayModeID as anyptr) as fn(cg_display_mode_t):i32
    return call(mode)
}

anyptr g_CGDisplayModeIsUsableForDesktopGUI = null

pub fn cg_display_mode_is_usable_for_desktop_gui(cg_display_mode_t mode):bool {
    objc.cached_symbol(&g_CGDisplayModeIsUsableForDesktopGUI, LIBRARY, 'CGDisplayModeIsUsableForDesktopGUI')
    var call = (&g_CGDisplayModeIsUsableForDesktopGUI as anyptr) as fn(cg_display_mode_t):bool
    return call(mode)
}

anyptr g_CGDisplayModeGetTypeID = null

pub fn cg_display_mode_get_type_id():u64 {
    objc.cached_symbol(&g_CGDisplayModeGetTypeID, LIBRARY, 'CGDisplayModeGetTypeID')
    var call = (&g_CGDisplayModeGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGDisplayModeRetain = null

pub fn cg_display_mode_retain(cg_display_mode_t mode):cg_display_mode_t {
    objc.cached_symbol(&g_CGDisplayModeRetain, LIBRARY, 'CGDisplayModeRetain')
    var call = (&g_CGDisplayModeRetain as anyptr) as fn(cg_display_mode_t):cg_display_mode_t
    return call(mode)
}

anyptr g_CGDisplayModeRelease = null

pub fn cg_display_mode_release(cg_display_mode_t mode) {
    objc.cached_symbol(&g_CGDisplayModeRelease, LIBRARY, 'CGDisplayModeRelease')
    var call = (&g_CGDisplayModeRelease as anyptr) as fn(cg_display_mode_t):void
    call(mode)
}

anyptr g_CGDisplayModeGetPixelWidth = null

pub fn cg_display_mode_get_pixel_width(cg_display_mode_t mode):u64 {
    objc.cached_symbol(&g_CGDisplayModeGetPixelWidth, LIBRARY, 'CGDisplayModeGetPixelWidth')
    var call = (&g_CGDisplayModeGetPixelWidth as anyptr) as fn(cg_display_mode_t):u64
    return call(mode)
}

anyptr g_CGDisplayModeGetPixelHeight = null

pub fn cg_display_mode_get_pixel_height(cg_display_mode_t mode):u64 {
    objc.cached_symbol(&g_CGDisplayModeGetPixelHeight, LIBRARY, 'CGDisplayModeGetPixelHeight')
    var call = (&g_CGDisplayModeGetPixelHeight as anyptr) as fn(cg_display_mode_t):u64
    return call(mode)
}

anyptr g_CGSetDisplayTransferByFormula = null

pub fn cg_set_display_transfer_by_formula(u32 display, f32 red_min, f32 red_max, f32 red_gamma, f32 green_min, f32 green_max, f32 green_gamma, f32 blue_min, f32 blue_max, f32 blue_gamma):cg_error_t {
    objc.cached_symbol(&g_CGSetDisplayTransferByFormula, LIBRARY, 'CGSetDisplayTransferByFormula')
    var call = (&g_CGSetDisplayTransferByFormula as anyptr) as fn(u32, f32, f32, f32, f32, f32, f32, f32, f32, f32):cg_error_t
    return call(display, red_min, red_max, red_gamma, green_min, green_max, green_gamma, blue_min, blue_max, blue_gamma)
}

anyptr g_CGGetDisplayTransferByFormula = null

pub fn cg_get_display_transfer_by_formula(u32 display, ptr<f32> red_min, ptr<f32> red_max, ptr<f32> red_gamma, ptr<f32> green_min, ptr<f32> green_max, ptr<f32> green_gamma, ptr<f32> blue_min, ptr<f32> blue_max, ptr<f32> blue_gamma):cg_error_t {
    objc.cached_symbol(&g_CGGetDisplayTransferByFormula, LIBRARY, 'CGGetDisplayTransferByFormula')
    var call = (&g_CGGetDisplayTransferByFormula as anyptr) as fn(u32, ptr<f32>, ptr<f32>, ptr<f32>, ptr<f32>, ptr<f32>, ptr<f32>, ptr<f32>, ptr<f32>, ptr<f32>):cg_error_t
    return call(display, red_min, red_max, red_gamma, green_min, green_max, green_gamma, blue_min, blue_max, blue_gamma)
}

anyptr g_CGDisplayGammaTableCapacity = null

pub fn cg_display_gamma_table_capacity(u32 display):u32 {
    objc.cached_symbol(&g_CGDisplayGammaTableCapacity, LIBRARY, 'CGDisplayGammaTableCapacity')
    var call = (&g_CGDisplayGammaTableCapacity as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGSetDisplayTransferByTable = null

pub fn cg_set_display_transfer_by_table(u32 display, u32 table_size, ptr<f32> red_table, ptr<f32> green_table, ptr<f32> blue_table):cg_error_t {
    objc.cached_symbol(&g_CGSetDisplayTransferByTable, LIBRARY, 'CGSetDisplayTransferByTable')
    var call = (&g_CGSetDisplayTransferByTable as anyptr) as fn(u32, u32, ptr<f32>, ptr<f32>, ptr<f32>):cg_error_t
    return call(display, table_size, red_table, green_table, blue_table)
}

anyptr g_CGGetDisplayTransferByTable = null

pub fn cg_get_display_transfer_by_table(u32 display, u32 capacity, ptr<f32> red_table, ptr<f32> green_table, ptr<f32> blue_table, ptr<u32> sample_count):cg_error_t {
    objc.cached_symbol(&g_CGGetDisplayTransferByTable, LIBRARY, 'CGGetDisplayTransferByTable')
    var call = (&g_CGGetDisplayTransferByTable as anyptr) as fn(u32, u32, ptr<f32>, ptr<f32>, ptr<f32>, ptr<u32>):cg_error_t
    return call(display, capacity, red_table, green_table, blue_table, sample_count)
}

anyptr g_CGSetDisplayTransferByByteTable = null

pub fn cg_set_display_transfer_by_byte_table(u32 display, u32 table_size, ptr<u8> red_table, ptr<u8> green_table, ptr<u8> blue_table):cg_error_t {
    objc.cached_symbol(&g_CGSetDisplayTransferByByteTable, LIBRARY, 'CGSetDisplayTransferByByteTable')
    var call = (&g_CGSetDisplayTransferByByteTable as anyptr) as fn(u32, u32, ptr<u8>, ptr<u8>, ptr<u8>):cg_error_t
    return call(display, table_size, red_table, green_table, blue_table)
}

anyptr g_CGDisplayRestoreColorSyncSettings = null

pub fn cg_display_restore_color_sync_settings() {
    objc.cached_symbol(&g_CGDisplayRestoreColorSyncSettings, LIBRARY, 'CGDisplayRestoreColorSyncSettings')
    var call = (&g_CGDisplayRestoreColorSyncSettings as anyptr) as fn():void
    call()
}

anyptr g_CGDisplayCapture = null

pub fn cg_display_capture(u32 display):cg_error_t {
    objc.cached_symbol(&g_CGDisplayCapture, LIBRARY, 'CGDisplayCapture')
    var call = (&g_CGDisplayCapture as anyptr) as fn(u32):cg_error_t
    return call(display)
}

anyptr g_CGDisplayCaptureWithOptions = null

pub fn cg_display_capture_with_options(u32 display, cg_capture_options_t options):cg_error_t {
    objc.cached_symbol(&g_CGDisplayCaptureWithOptions, LIBRARY, 'CGDisplayCaptureWithOptions')
    var call = (&g_CGDisplayCaptureWithOptions as anyptr) as fn(u32, cg_capture_options_t):cg_error_t
    return call(display, options)
}

anyptr g_CGDisplayRelease = null

pub fn cg_display_release(u32 display):cg_error_t {
    objc.cached_symbol(&g_CGDisplayRelease, LIBRARY, 'CGDisplayRelease')
    var call = (&g_CGDisplayRelease as anyptr) as fn(u32):cg_error_t
    return call(display)
}

anyptr g_CGCaptureAllDisplays = null

pub fn cg_capture_all_displays():cg_error_t {
    objc.cached_symbol(&g_CGCaptureAllDisplays, LIBRARY, 'CGCaptureAllDisplays')
    var call = (&g_CGCaptureAllDisplays as anyptr) as fn():cg_error_t
    return call()
}

anyptr g_CGCaptureAllDisplaysWithOptions = null

pub fn cg_capture_all_displays_with_options(cg_capture_options_t options):cg_error_t {
    objc.cached_symbol(&g_CGCaptureAllDisplaysWithOptions, LIBRARY, 'CGCaptureAllDisplaysWithOptions')
    var call = (&g_CGCaptureAllDisplaysWithOptions as anyptr) as fn(cg_capture_options_t):cg_error_t
    return call(options)
}

anyptr g_CGReleaseAllDisplays = null

pub fn cg_release_all_displays():cg_error_t {
    objc.cached_symbol(&g_CGReleaseAllDisplays, LIBRARY, 'CGReleaseAllDisplays')
    var call = (&g_CGReleaseAllDisplays as anyptr) as fn():cg_error_t
    return call()
}

anyptr g_CGShieldingWindowID = null

pub fn cg_shielding_window_id(u32 display):u32 {
    objc.cached_symbol(&g_CGShieldingWindowID, LIBRARY, 'CGShieldingWindowID')
    var call = (&g_CGShieldingWindowID as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGShieldingWindowLevel = null

pub fn cg_shielding_window_level():i32 {
    objc.cached_symbol(&g_CGShieldingWindowLevel, LIBRARY, 'CGShieldingWindowLevel')
    var call = (&g_CGShieldingWindowLevel as anyptr) as fn():i32
    return call()
}

anyptr g_CGDisplayCreateImage = null

pub fn cg_display_create_image(u32 display_id):cg_image_t {
    objc.cached_symbol(&g_CGDisplayCreateImage, LIBRARY, 'CGDisplayCreateImage')
    var call = (&g_CGDisplayCreateImage as anyptr) as fn(u32):cg_image_t
    return call(display_id)
}

anyptr g_CGDisplayCreateImageForRect = null

pub fn cg_display_create_image_for_rect(u32 display, objc.rect_t rect):cg_image_t {
    objc.cached_symbol(&g_CGDisplayCreateImageForRect, LIBRARY, 'CGDisplayCreateImageForRect')
    var call = (&g_CGDisplayCreateImageForRect as anyptr) as fn(u32, objc.rect_t):cg_image_t
    return call(display, rect)
}

anyptr g_CGDisplayHideCursor = null

pub fn cg_display_hide_cursor(u32 display):cg_error_t {
    objc.cached_symbol(&g_CGDisplayHideCursor, LIBRARY, 'CGDisplayHideCursor')
    var call = (&g_CGDisplayHideCursor as anyptr) as fn(u32):cg_error_t
    return call(display)
}

anyptr g_CGDisplayShowCursor = null

pub fn cg_display_show_cursor(u32 display):cg_error_t {
    objc.cached_symbol(&g_CGDisplayShowCursor, LIBRARY, 'CGDisplayShowCursor')
    var call = (&g_CGDisplayShowCursor as anyptr) as fn(u32):cg_error_t
    return call(display)
}

anyptr g_CGDisplayMoveCursorToPoint = null

pub fn cg_display_move_cursor_to_point(u32 display, objc.point_t point):cg_error_t {
    objc.cached_symbol(&g_CGDisplayMoveCursorToPoint, LIBRARY, 'CGDisplayMoveCursorToPoint')
    var call = (&g_CGDisplayMoveCursorToPoint as anyptr) as fn(u32, objc.point_t):cg_error_t
    return call(display, point)
}

anyptr g_CGGetLastMouseDelta = null

pub fn cg_get_last_mouse_delta(ptr<i32> delta_x, ptr<i32> delta_y) {
    objc.cached_symbol(&g_CGGetLastMouseDelta, LIBRARY, 'CGGetLastMouseDelta')
    var call = (&g_CGGetLastMouseDelta as anyptr) as fn(ptr<i32>, ptr<i32>):void
    call(delta_x, delta_y)
}

anyptr g_CGDisplayGetDrawingContext = null

pub fn cg_display_get_drawing_context(u32 display):cg_context_t {
    objc.cached_symbol(&g_CGDisplayGetDrawingContext, LIBRARY, 'CGDisplayGetDrawingContext')
    var call = (&g_CGDisplayGetDrawingContext as anyptr) as fn(u32):cg_context_t
    return call(display)
}

anyptr g_CGBeginDisplayConfiguration = null

pub fn cg_begin_display_configuration(ptr<cg_display_config_t> config):cg_error_t {
    objc.cached_symbol(&g_CGBeginDisplayConfiguration, LIBRARY, 'CGBeginDisplayConfiguration')
    var call = (&g_CGBeginDisplayConfiguration as anyptr) as fn(ptr<cg_display_config_t>):cg_error_t
    return call(config)
}

anyptr g_CGConfigureDisplayOrigin = null

pub fn cg_configure_display_origin(cg_display_config_t config, u32 display, i32 x, i32 y):cg_error_t {
    objc.cached_symbol(&g_CGConfigureDisplayOrigin, LIBRARY, 'CGConfigureDisplayOrigin')
    var call = (&g_CGConfigureDisplayOrigin as anyptr) as fn(cg_display_config_t, u32, i32, i32):cg_error_t
    return call(config, display, x, y)
}

anyptr g_CGConfigureDisplayWithDisplayMode = null

pub fn cg_configure_display_with_display_mode(cg_display_config_t config, u32 display, cg_display_mode_t mode, core_foundation.cf_dictionary_t options):cg_error_t {
    objc.cached_symbol(&g_CGConfigureDisplayWithDisplayMode, LIBRARY, 'CGConfigureDisplayWithDisplayMode')
    var call = (&g_CGConfigureDisplayWithDisplayMode as anyptr) as fn(cg_display_config_t, u32, cg_display_mode_t, core_foundation.cf_dictionary_t):cg_error_t
    return call(config, display, mode, options)
}

anyptr g_CGConfigureDisplayStereoOperation = null

pub fn cg_configure_display_stereo_operation(cg_display_config_t config, u32 display, i32 stereo, i32 force_blue_line):cg_error_t {
    objc.cached_symbol(&g_CGConfigureDisplayStereoOperation, LIBRARY, 'CGConfigureDisplayStereoOperation')
    var call = (&g_CGConfigureDisplayStereoOperation as anyptr) as fn(cg_display_config_t, u32, i32, i32):cg_error_t
    return call(config, display, stereo, force_blue_line)
}

anyptr g_CGConfigureDisplayMirrorOfDisplay = null

pub fn cg_configure_display_mirror_of_display(cg_display_config_t config, u32 display, u32 master):cg_error_t {
    objc.cached_symbol(&g_CGConfigureDisplayMirrorOfDisplay, LIBRARY, 'CGConfigureDisplayMirrorOfDisplay')
    var call = (&g_CGConfigureDisplayMirrorOfDisplay as anyptr) as fn(cg_display_config_t, u32, u32):cg_error_t
    return call(config, display, master)
}

anyptr g_CGCancelDisplayConfiguration = null

pub fn cg_cancel_display_configuration(cg_display_config_t config):cg_error_t {
    objc.cached_symbol(&g_CGCancelDisplayConfiguration, LIBRARY, 'CGCancelDisplayConfiguration')
    var call = (&g_CGCancelDisplayConfiguration as anyptr) as fn(cg_display_config_t):cg_error_t
    return call(config)
}

anyptr g_CGCompleteDisplayConfiguration = null

pub fn cg_complete_display_configuration(cg_display_config_t config, cg_configure_option_t option):cg_error_t {
    objc.cached_symbol(&g_CGCompleteDisplayConfiguration, LIBRARY, 'CGCompleteDisplayConfiguration')
    var call = (&g_CGCompleteDisplayConfiguration as anyptr) as fn(cg_display_config_t, cg_configure_option_t):cg_error_t
    return call(config, option)
}

anyptr g_CGRestorePermanentDisplayConfiguration = null

pub fn cg_restore_permanent_display_configuration() {
    objc.cached_symbol(&g_CGRestorePermanentDisplayConfiguration, LIBRARY, 'CGRestorePermanentDisplayConfiguration')
    var call = (&g_CGRestorePermanentDisplayConfiguration as anyptr) as fn():void
    call()
}

anyptr g_CGDisplayRegisterReconfigurationCallback = null

pub fn cg_display_register_reconfiguration_callback(anyptr callback, anyptr user_info):cg_error_t {
    objc.cached_symbol(&g_CGDisplayRegisterReconfigurationCallback, LIBRARY, 'CGDisplayRegisterReconfigurationCallback')
    var call = (&g_CGDisplayRegisterReconfigurationCallback as anyptr) as fn(anyptr, anyptr):cg_error_t
    return call(callback, user_info)
}

anyptr g_CGDisplayRemoveReconfigurationCallback = null

pub fn cg_display_remove_reconfiguration_callback(anyptr callback, anyptr user_info):cg_error_t {
    objc.cached_symbol(&g_CGDisplayRemoveReconfigurationCallback, LIBRARY, 'CGDisplayRemoveReconfigurationCallback')
    var call = (&g_CGDisplayRemoveReconfigurationCallback as anyptr) as fn(anyptr, anyptr):cg_error_t
    return call(callback, user_info)
}

anyptr g_CGDisplaySetStereoOperation = null

pub fn cg_display_set_stereo_operation(u32 display, i32 stereo, i32 force_blue_line, cg_configure_option_t option):cg_error_t {
    objc.cached_symbol(&g_CGDisplaySetStereoOperation, LIBRARY, 'CGDisplaySetStereoOperation')
    var call = (&g_CGDisplaySetStereoOperation as anyptr) as fn(u32, i32, i32, cg_configure_option_t):cg_error_t
    return call(display, stereo, force_blue_line, option)
}

anyptr g_CGDisplayIsActive = null

pub fn cg_display_is_active(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsActive, LIBRARY, 'CGDisplayIsActive')
    var call = (&g_CGDisplayIsActive as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayIsAsleep = null

pub fn cg_display_is_asleep(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsAsleep, LIBRARY, 'CGDisplayIsAsleep')
    var call = (&g_CGDisplayIsAsleep as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayIsOnline = null

pub fn cg_display_is_online(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsOnline, LIBRARY, 'CGDisplayIsOnline')
    var call = (&g_CGDisplayIsOnline as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayIsMain = null

pub fn cg_display_is_main(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsMain, LIBRARY, 'CGDisplayIsMain')
    var call = (&g_CGDisplayIsMain as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayIsBuiltin = null

pub fn cg_display_is_builtin(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsBuiltin, LIBRARY, 'CGDisplayIsBuiltin')
    var call = (&g_CGDisplayIsBuiltin as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayIsInMirrorSet = null

pub fn cg_display_is_in_mirror_set(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsInMirrorSet, LIBRARY, 'CGDisplayIsInMirrorSet')
    var call = (&g_CGDisplayIsInMirrorSet as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayIsAlwaysInMirrorSet = null

pub fn cg_display_is_always_in_mirror_set(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsAlwaysInMirrorSet, LIBRARY, 'CGDisplayIsAlwaysInMirrorSet')
    var call = (&g_CGDisplayIsAlwaysInMirrorSet as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayIsInHWMirrorSet = null

pub fn cg_display_is_in_hw_mirror_set(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsInHWMirrorSet, LIBRARY, 'CGDisplayIsInHWMirrorSet')
    var call = (&g_CGDisplayIsInHWMirrorSet as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayMirrorsDisplay = null

pub fn cg_display_mirrors_display(u32 display):u32 {
    objc.cached_symbol(&g_CGDisplayMirrorsDisplay, LIBRARY, 'CGDisplayMirrorsDisplay')
    var call = (&g_CGDisplayMirrorsDisplay as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGDisplayUsesOpenGLAcceleration = null

pub fn cg_display_uses_open_gl_acceleration(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayUsesOpenGLAcceleration, LIBRARY, 'CGDisplayUsesOpenGLAcceleration')
    var call = (&g_CGDisplayUsesOpenGLAcceleration as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayIsStereo = null

pub fn cg_display_is_stereo(u32 display):i32 {
    objc.cached_symbol(&g_CGDisplayIsStereo, LIBRARY, 'CGDisplayIsStereo')
    var call = (&g_CGDisplayIsStereo as anyptr) as fn(u32):i32
    return call(display)
}

anyptr g_CGDisplayPrimaryDisplay = null

pub fn cg_display_primary_display(u32 display):u32 {
    objc.cached_symbol(&g_CGDisplayPrimaryDisplay, LIBRARY, 'CGDisplayPrimaryDisplay')
    var call = (&g_CGDisplayPrimaryDisplay as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGDisplayUnitNumber = null

pub fn cg_display_unit_number(u32 display):u32 {
    objc.cached_symbol(&g_CGDisplayUnitNumber, LIBRARY, 'CGDisplayUnitNumber')
    var call = (&g_CGDisplayUnitNumber as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGDisplayVendorNumber = null

pub fn cg_display_vendor_number(u32 display):u32 {
    objc.cached_symbol(&g_CGDisplayVendorNumber, LIBRARY, 'CGDisplayVendorNumber')
    var call = (&g_CGDisplayVendorNumber as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGDisplayModelNumber = null

pub fn cg_display_model_number(u32 display):u32 {
    objc.cached_symbol(&g_CGDisplayModelNumber, LIBRARY, 'CGDisplayModelNumber')
    var call = (&g_CGDisplayModelNumber as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGDisplaySerialNumber = null

pub fn cg_display_serial_number(u32 display):u32 {
    objc.cached_symbol(&g_CGDisplaySerialNumber, LIBRARY, 'CGDisplaySerialNumber')
    var call = (&g_CGDisplaySerialNumber as anyptr) as fn(u32):u32
    return call(display)
}

anyptr g_CGDisplayScreenSize = null

pub fn cg_display_screen_size(u32 display):objc.size_t {
    objc.cached_symbol(&g_CGDisplayScreenSize, LIBRARY, 'CGDisplayScreenSize')
    var call = (&g_CGDisplayScreenSize as anyptr) as fn(u32):objc.size_t
    return call(display)
}

anyptr g_CGDisplayRotation = null

pub fn cg_display_rotation(u32 display):f64 {
    objc.cached_symbol(&g_CGDisplayRotation, LIBRARY, 'CGDisplayRotation')
    var call = (&g_CGDisplayRotation as anyptr) as fn(u32):f64
    return call(display)
}

anyptr g_CGDisplayCopyColorSpace = null

pub fn cg_display_copy_color_space(u32 display):cg_color_space_t {
    objc.cached_symbol(&g_CGDisplayCopyColorSpace, LIBRARY, 'CGDisplayCopyColorSpace')
    var call = (&g_CGDisplayCopyColorSpace as anyptr) as fn(u32):cg_color_space_t
    return call(display)
}

anyptr g_CGConfigureDisplayFadeEffect = null

pub fn cg_configure_display_fade_effect(cg_display_config_t config, f32 fade_out_seconds, f32 fade_in_seconds, f32 fade_red, f32 fade_green, f32 fade_blue):cg_error_t {
    objc.cached_symbol(&g_CGConfigureDisplayFadeEffect, LIBRARY, 'CGConfigureDisplayFadeEffect')
    var call = (&g_CGConfigureDisplayFadeEffect as anyptr) as fn(cg_display_config_t, f32, f32, f32, f32, f32):cg_error_t
    return call(config, fade_out_seconds, fade_in_seconds, fade_red, fade_green, fade_blue)
}

anyptr g_CGAcquireDisplayFadeReservation = null

pub fn cg_acquire_display_fade_reservation(f32 seconds, ptr<u32> token):cg_error_t {
    objc.cached_symbol(&g_CGAcquireDisplayFadeReservation, LIBRARY, 'CGAcquireDisplayFadeReservation')
    var call = (&g_CGAcquireDisplayFadeReservation as anyptr) as fn(f32, ptr<u32>):cg_error_t
    return call(seconds, token)
}

anyptr g_CGReleaseDisplayFadeReservation = null

pub fn cg_release_display_fade_reservation(u32 token):cg_error_t {
    objc.cached_symbol(&g_CGReleaseDisplayFadeReservation, LIBRARY, 'CGReleaseDisplayFadeReservation')
    var call = (&g_CGReleaseDisplayFadeReservation as anyptr) as fn(u32):cg_error_t
    return call(token)
}

anyptr g_CGDisplayFade = null

pub fn cg_display_fade(u32 token, f32 duration, f32 start_blend, f32 end_blend, f32 red_blend, f32 green_blend, f32 blue_blend, i32 synchronous):cg_error_t {
    objc.cached_symbol(&g_CGDisplayFade, LIBRARY, 'CGDisplayFade')
    var call = (&g_CGDisplayFade as anyptr) as fn(u32, f32, f32, f32, f32, f32, f32, i32):cg_error_t
    return call(token, duration, start_blend, end_blend, red_blend, green_blend, blue_blend, synchronous)
}

anyptr g_CGDisplayStreamUpdateGetTypeID = null

pub fn cg_display_stream_update_get_type_id():u64 {
    objc.cached_symbol(&g_CGDisplayStreamUpdateGetTypeID, LIBRARY, 'CGDisplayStreamUpdateGetTypeID')
    var call = (&g_CGDisplayStreamUpdateGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGDisplayStreamUpdateGetRects = null

pub fn cg_display_stream_update_get_rects(cg_display_stream_update_t update_ref, cg_display_stream_update_rect_type_t rect_type, ptr<u64> rect_count):ptr<objc.rect_t> {
    objc.cached_symbol(&g_CGDisplayStreamUpdateGetRects, LIBRARY, 'CGDisplayStreamUpdateGetRects')
    var call = (&g_CGDisplayStreamUpdateGetRects as anyptr) as fn(cg_display_stream_update_t, cg_display_stream_update_rect_type_t, ptr<u64>):ptr<objc.rect_t>
    return call(update_ref, rect_type, rect_count)
}

anyptr g_CGDisplayStreamUpdateCreateMergedUpdate = null

pub fn cg_display_stream_update_create_merged_update(cg_display_stream_update_t first_update, cg_display_stream_update_t second_update):cg_display_stream_update_t {
    objc.cached_symbol(&g_CGDisplayStreamUpdateCreateMergedUpdate, LIBRARY, 'CGDisplayStreamUpdateCreateMergedUpdate')
    var call = (&g_CGDisplayStreamUpdateCreateMergedUpdate as anyptr) as fn(cg_display_stream_update_t, cg_display_stream_update_t):cg_display_stream_update_t
    return call(first_update, second_update)
}

anyptr g_CGDisplayStreamUpdateGetMovedRectsDelta = null

pub fn cg_display_stream_update_get_moved_rects_delta(cg_display_stream_update_t update_ref, ptr<f64> dx, ptr<f64> dy) {
    objc.cached_symbol(&g_CGDisplayStreamUpdateGetMovedRectsDelta, LIBRARY, 'CGDisplayStreamUpdateGetMovedRectsDelta')
    var call = (&g_CGDisplayStreamUpdateGetMovedRectsDelta as anyptr) as fn(cg_display_stream_update_t, ptr<f64>, ptr<f64>):void
    call(update_ref, dx, dy)
}

anyptr g_CGDisplayStreamUpdateGetDropCount = null

pub fn cg_display_stream_update_get_drop_count(cg_display_stream_update_t update_ref):u64 {
    objc.cached_symbol(&g_CGDisplayStreamUpdateGetDropCount, LIBRARY, 'CGDisplayStreamUpdateGetDropCount')
    var call = (&g_CGDisplayStreamUpdateGetDropCount as anyptr) as fn(cg_display_stream_update_t):u64
    return call(update_ref)
}

anyptr g_kCGDisplayStreamSourceRect = null

pub fn cg_display_stream_source_rect():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamSourceRect, LIBRARY, 'kCGDisplayStreamSourceRect') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamDestinationRect = null

pub fn cg_display_stream_destination_rect():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamDestinationRect, LIBRARY, 'kCGDisplayStreamDestinationRect') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamPreserveAspectRatio = null

pub fn cg_display_stream_preserve_aspect_ratio():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamPreserveAspectRatio, LIBRARY, 'kCGDisplayStreamPreserveAspectRatio') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamColorSpace = null

pub fn cg_display_stream_color_space():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamColorSpace, LIBRARY, 'kCGDisplayStreamColorSpace') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamMinimumFrameTime = null

pub fn cg_display_stream_minimum_frame_time():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamMinimumFrameTime, LIBRARY, 'kCGDisplayStreamMinimumFrameTime') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamShowCursor = null

pub fn cg_display_stream_show_cursor():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamShowCursor, LIBRARY, 'kCGDisplayStreamShowCursor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamQueueDepth = null

pub fn cg_display_stream_queue_depth():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamQueueDepth, LIBRARY, 'kCGDisplayStreamQueueDepth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamYCbCrMatrix = null

pub fn cg_display_stream_y_cb_cr_matrix():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamYCbCrMatrix, LIBRARY, 'kCGDisplayStreamYCbCrMatrix') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamYCbCrMatrix_ITU_R_709_2 = null

pub fn cg_display_stream_y_cb_cr_matrix_itu_r_709_2():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamYCbCrMatrix_ITU_R_709_2, LIBRARY, 'kCGDisplayStreamYCbCrMatrix_ITU_R_709_2') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamYCbCrMatrix_ITU_R_601_4 = null

pub fn cg_display_stream_y_cb_cr_matrix_itu_r_601_4():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamYCbCrMatrix_ITU_R_601_4, LIBRARY, 'kCGDisplayStreamYCbCrMatrix_ITU_R_601_4') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCGDisplayStreamYCbCrMatrix_SMPTE_240M_1995 = null

pub fn cg_display_stream_y_cb_cr_matrix_smpte_240_m_1995():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCGDisplayStreamYCbCrMatrix_SMPTE_240M_1995, LIBRARY, 'kCGDisplayStreamYCbCrMatrix_SMPTE_240M_1995') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CGDisplayStreamGetTypeID = null

pub fn cg_display_stream_get_type_id():u64 {
    objc.cached_symbol(&g_CGDisplayStreamGetTypeID, LIBRARY, 'CGDisplayStreamGetTypeID')
    var call = (&g_CGDisplayStreamGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGDisplayStreamCreate = null

pub fn cg_display_stream_create(u32 display, u64 output_width, u64 output_height, i32 pixel_format, core_foundation.cf_dictionary_t properties, fn(cg_display_stream_frame_status_t, u64, io_surface_t, cg_display_stream_update_t):void handler):cg_display_stream_t {
    objc.cached_symbol(&g_CGDisplayStreamCreate, LIBRARY, 'CGDisplayStreamCreate')
    var call = (&g_CGDisplayStreamCreate as anyptr) as fn(u32, u64, u64, i32, core_foundation.cf_dictionary_t, anyptr):cg_display_stream_t
    var handler_block = objc.block4(handler, handler)
    return call(display, output_width, output_height, pixel_format, properties, &handler_block as anyptr)
}

anyptr g_CGDisplayStreamCreateWithDispatchQueue = null

pub fn cg_display_stream_create_with_dispatch_queue(u32 display, u64 output_width, u64 output_height, i32 pixel_format, core_foundation.cf_dictionary_t properties, anyptr queue, fn(cg_display_stream_frame_status_t, u64, io_surface_t, cg_display_stream_update_t):void handler):cg_display_stream_t {
    objc.cached_symbol(&g_CGDisplayStreamCreateWithDispatchQueue, LIBRARY, 'CGDisplayStreamCreateWithDispatchQueue')
    var call = (&g_CGDisplayStreamCreateWithDispatchQueue as anyptr) as fn(u32, u64, u64, i32, core_foundation.cf_dictionary_t, anyptr, anyptr):cg_display_stream_t
    var handler_block = objc.block4(handler, handler)
    return call(display, output_width, output_height, pixel_format, properties, queue, &handler_block as anyptr)
}

anyptr g_CGDisplayStreamStart = null

pub fn cg_display_stream_start(cg_display_stream_t display_stream):cg_error_t {
    objc.cached_symbol(&g_CGDisplayStreamStart, LIBRARY, 'CGDisplayStreamStart')
    var call = (&g_CGDisplayStreamStart as anyptr) as fn(cg_display_stream_t):cg_error_t
    return call(display_stream)
}

anyptr g_CGDisplayStreamStop = null

pub fn cg_display_stream_stop(cg_display_stream_t display_stream):cg_error_t {
    objc.cached_symbol(&g_CGDisplayStreamStop, LIBRARY, 'CGDisplayStreamStop')
    var call = (&g_CGDisplayStreamStop as anyptr) as fn(cg_display_stream_t):cg_error_t
    return call(display_stream)
}

anyptr g_CGDisplayStreamGetRunLoopSource = null

pub fn cg_display_stream_get_run_loop_source(cg_display_stream_t display_stream):core_foundation.cf_run_loop_source_t {
    objc.cached_symbol(&g_CGDisplayStreamGetRunLoopSource, LIBRARY, 'CGDisplayStreamGetRunLoopSource')
    var call = (&g_CGDisplayStreamGetRunLoopSource as anyptr) as fn(cg_display_stream_t):core_foundation.cf_run_loop_source_t
    return call(display_stream)
}

anyptr g_CGWarpMouseCursorPosition = null

pub fn cg_warp_mouse_cursor_position(objc.point_t new_cursor_position):cg_error_t {
    objc.cached_symbol(&g_CGWarpMouseCursorPosition, LIBRARY, 'CGWarpMouseCursorPosition')
    var call = (&g_CGWarpMouseCursorPosition as anyptr) as fn(objc.point_t):cg_error_t
    return call(new_cursor_position)
}

anyptr g_CGAssociateMouseAndMouseCursorPosition = null

pub fn cg_associate_mouse_and_mouse_cursor_position(i32 connected):cg_error_t {
    objc.cached_symbol(&g_CGAssociateMouseAndMouseCursorPosition, LIBRARY, 'CGAssociateMouseAndMouseCursorPosition')
    var call = (&g_CGAssociateMouseAndMouseCursorPosition as anyptr) as fn(i32):cg_error_t
    return call(connected)
}

anyptr g_CGWindowServerCreateServerPort = null

pub fn cg_window_server_create_server_port():core_foundation.cf_mach_port_t {
    objc.cached_symbol(&g_CGWindowServerCreateServerPort, LIBRARY, 'CGWindowServerCreateServerPort')
    var call = (&g_CGWindowServerCreateServerPort as anyptr) as fn():core_foundation.cf_mach_port_t
    return call()
}

anyptr g_CGEventGetTypeID = null

pub fn cg_event_get_type_id():u64 {
    objc.cached_symbol(&g_CGEventGetTypeID, LIBRARY, 'CGEventGetTypeID')
    var call = (&g_CGEventGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGEventCreate = null

pub fn cg_event_create(cg_event_source_t source):cg_event_t {
    objc.cached_symbol(&g_CGEventCreate, LIBRARY, 'CGEventCreate')
    var call = (&g_CGEventCreate as anyptr) as fn(cg_event_source_t):cg_event_t
    return call(source)
}

anyptr g_CGEventCreateData = null

pub fn cg_event_create_data(core_foundation.cf_allocator_t allocator, cg_event_t event):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CGEventCreateData, LIBRARY, 'CGEventCreateData')
    var call = (&g_CGEventCreateData as anyptr) as fn(core_foundation.cf_allocator_t, cg_event_t):core_foundation.cf_data_t
    return call(allocator, event)
}

anyptr g_CGEventCreateFromData = null

pub fn cg_event_create_from_data(core_foundation.cf_allocator_t allocator, core_foundation.cf_data_t data):cg_event_t {
    objc.cached_symbol(&g_CGEventCreateFromData, LIBRARY, 'CGEventCreateFromData')
    var call = (&g_CGEventCreateFromData as anyptr) as fn(core_foundation.cf_allocator_t, core_foundation.cf_data_t):cg_event_t
    return call(allocator, data)
}

anyptr g_CGEventCreateMouseEvent = null

pub fn cg_event_create_mouse_event(cg_event_source_t source, cg_event_type_t mouse_type, objc.point_t mouse_cursor_position, cg_mouse_button_t mouse_button):cg_event_t {
    objc.cached_symbol(&g_CGEventCreateMouseEvent, LIBRARY, 'CGEventCreateMouseEvent')
    var call = (&g_CGEventCreateMouseEvent as anyptr) as fn(cg_event_source_t, cg_event_type_t, objc.point_t, cg_mouse_button_t):cg_event_t
    return call(source, mouse_type, mouse_cursor_position, mouse_button)
}

anyptr g_CGEventCreateKeyboardEvent = null

pub fn cg_event_create_keyboard_event(cg_event_source_t source, u16 virtual_key, bool key_down):cg_event_t {
    objc.cached_symbol(&g_CGEventCreateKeyboardEvent, LIBRARY, 'CGEventCreateKeyboardEvent')
    var call = (&g_CGEventCreateKeyboardEvent as anyptr) as fn(cg_event_source_t, u16, bool):cg_event_t
    return call(source, virtual_key, key_down)
}

anyptr g_CGEventCreateScrollWheelEvent2 = null

pub fn cg_event_create_scroll_wheel_event2(cg_event_source_t source, cg_scroll_event_unit_t units, u32 wheel_count, i32 wheel1, i32 wheel2, i32 wheel3):cg_event_t {
    objc.cached_symbol(&g_CGEventCreateScrollWheelEvent2, LIBRARY, 'CGEventCreateScrollWheelEvent2')
    var call = (&g_CGEventCreateScrollWheelEvent2 as anyptr) as fn(cg_event_source_t, cg_scroll_event_unit_t, u32, i32, i32, i32):cg_event_t
    return call(source, units, wheel_count, wheel1, wheel2, wheel3)
}

anyptr g_CGEventCreateCopy = null

pub fn cg_event_create_copy(cg_event_t event):cg_event_t {
    objc.cached_symbol(&g_CGEventCreateCopy, LIBRARY, 'CGEventCreateCopy')
    var call = (&g_CGEventCreateCopy as anyptr) as fn(cg_event_t):cg_event_t
    return call(event)
}

anyptr g_CGEventCreateSourceFromEvent = null

pub fn cg_event_create_source_from_event(cg_event_t event):cg_event_source_t {
    objc.cached_symbol(&g_CGEventCreateSourceFromEvent, LIBRARY, 'CGEventCreateSourceFromEvent')
    var call = (&g_CGEventCreateSourceFromEvent as anyptr) as fn(cg_event_t):cg_event_source_t
    return call(event)
}

anyptr g_CGEventSetSource = null

pub fn cg_event_set_source(cg_event_t event, cg_event_source_t source) {
    objc.cached_symbol(&g_CGEventSetSource, LIBRARY, 'CGEventSetSource')
    var call = (&g_CGEventSetSource as anyptr) as fn(cg_event_t, cg_event_source_t):void
    call(event, source)
}

anyptr g_CGEventGetType = null

pub fn cg_event_get_type(cg_event_t event):cg_event_type_t {
    objc.cached_symbol(&g_CGEventGetType, LIBRARY, 'CGEventGetType')
    var call = (&g_CGEventGetType as anyptr) as fn(cg_event_t):cg_event_type_t
    return call(event)
}

anyptr g_CGEventSetType = null

pub fn cg_event_set_type(cg_event_t event, cg_event_type_t type_) {
    objc.cached_symbol(&g_CGEventSetType, LIBRARY, 'CGEventSetType')
    var call = (&g_CGEventSetType as anyptr) as fn(cg_event_t, cg_event_type_t):void
    call(event, type_)
}

anyptr g_CGEventGetTimestamp = null

pub fn cg_event_get_timestamp(cg_event_t event):u64 {
    objc.cached_symbol(&g_CGEventGetTimestamp, LIBRARY, 'CGEventGetTimestamp')
    var call = (&g_CGEventGetTimestamp as anyptr) as fn(cg_event_t):u64
    return call(event)
}

anyptr g_CGEventSetTimestamp = null

pub fn cg_event_set_timestamp(cg_event_t event, u64 timestamp) {
    objc.cached_symbol(&g_CGEventSetTimestamp, LIBRARY, 'CGEventSetTimestamp')
    var call = (&g_CGEventSetTimestamp as anyptr) as fn(cg_event_t, u64):void
    call(event, timestamp)
}

anyptr g_CGEventGetLocation = null

pub fn cg_event_get_location(cg_event_t event):objc.point_t {
    objc.cached_symbol(&g_CGEventGetLocation, LIBRARY, 'CGEventGetLocation')
    var call = (&g_CGEventGetLocation as anyptr) as fn(cg_event_t):objc.point_t
    return call(event)
}

anyptr g_CGEventGetUnflippedLocation = null

pub fn cg_event_get_unflipped_location(cg_event_t event):objc.point_t {
    objc.cached_symbol(&g_CGEventGetUnflippedLocation, LIBRARY, 'CGEventGetUnflippedLocation')
    var call = (&g_CGEventGetUnflippedLocation as anyptr) as fn(cg_event_t):objc.point_t
    return call(event)
}

anyptr g_CGEventSetLocation = null

pub fn cg_event_set_location(cg_event_t event, objc.point_t location) {
    objc.cached_symbol(&g_CGEventSetLocation, LIBRARY, 'CGEventSetLocation')
    var call = (&g_CGEventSetLocation as anyptr) as fn(cg_event_t, objc.point_t):void
    call(event, location)
}

anyptr g_CGEventGetFlags = null

pub fn cg_event_get_flags(cg_event_t event):cg_event_flags_t {
    objc.cached_symbol(&g_CGEventGetFlags, LIBRARY, 'CGEventGetFlags')
    var call = (&g_CGEventGetFlags as anyptr) as fn(cg_event_t):cg_event_flags_t
    return call(event)
}

anyptr g_CGEventSetFlags = null

pub fn cg_event_set_flags(cg_event_t event, cg_event_flags_t flags) {
    objc.cached_symbol(&g_CGEventSetFlags, LIBRARY, 'CGEventSetFlags')
    var call = (&g_CGEventSetFlags as anyptr) as fn(cg_event_t, cg_event_flags_t):void
    call(event, flags)
}

anyptr g_CGEventKeyboardGetUnicodeString = null

pub fn cg_event_keyboard_get_unicode_string(cg_event_t event, u64 max_string_length, ptr<u64> actual_string_length, ptr<u16> unicode_string) {
    objc.cached_symbol(&g_CGEventKeyboardGetUnicodeString, LIBRARY, 'CGEventKeyboardGetUnicodeString')
    var call = (&g_CGEventKeyboardGetUnicodeString as anyptr) as fn(cg_event_t, u64, ptr<u64>, ptr<u16>):void
    call(event, max_string_length, actual_string_length, unicode_string)
}

anyptr g_CGEventKeyboardSetUnicodeString = null

pub fn cg_event_keyboard_set_unicode_string(cg_event_t event, u64 string_length, ptr<u16> unicode_string) {
    objc.cached_symbol(&g_CGEventKeyboardSetUnicodeString, LIBRARY, 'CGEventKeyboardSetUnicodeString')
    var call = (&g_CGEventKeyboardSetUnicodeString as anyptr) as fn(cg_event_t, u64, ptr<u16>):void
    call(event, string_length, unicode_string)
}

anyptr g_CGEventGetIntegerValueField = null

pub fn cg_event_get_integer_value_field(cg_event_t event, cg_event_field_t field):i64 {
    objc.cached_symbol(&g_CGEventGetIntegerValueField, LIBRARY, 'CGEventGetIntegerValueField')
    var call = (&g_CGEventGetIntegerValueField as anyptr) as fn(cg_event_t, cg_event_field_t):i64
    return call(event, field)
}

anyptr g_CGEventSetIntegerValueField = null

pub fn cg_event_set_integer_value_field(cg_event_t event, cg_event_field_t field, i64 value) {
    objc.cached_symbol(&g_CGEventSetIntegerValueField, LIBRARY, 'CGEventSetIntegerValueField')
    var call = (&g_CGEventSetIntegerValueField as anyptr) as fn(cg_event_t, cg_event_field_t, i64):void
    call(event, field, value)
}

anyptr g_CGEventGetDoubleValueField = null

pub fn cg_event_get_double_value_field(cg_event_t event, cg_event_field_t field):f64 {
    objc.cached_symbol(&g_CGEventGetDoubleValueField, LIBRARY, 'CGEventGetDoubleValueField')
    var call = (&g_CGEventGetDoubleValueField as anyptr) as fn(cg_event_t, cg_event_field_t):f64
    return call(event, field)
}

anyptr g_CGEventSetDoubleValueField = null

pub fn cg_event_set_double_value_field(cg_event_t event, cg_event_field_t field, f64 value) {
    objc.cached_symbol(&g_CGEventSetDoubleValueField, LIBRARY, 'CGEventSetDoubleValueField')
    var call = (&g_CGEventSetDoubleValueField as anyptr) as fn(cg_event_t, cg_event_field_t, f64):void
    call(event, field, value)
}

anyptr g_CGEventTapCreate = null

pub fn cg_event_tap_create(cg_event_tap_location_t tap, cg_event_tap_placement_t place, cg_event_tap_options_t options, u64 events_of_interest, anyptr callback, anyptr user_info):core_foundation.cf_mach_port_t {
    objc.cached_symbol(&g_CGEventTapCreate, LIBRARY, 'CGEventTapCreate')
    var call = (&g_CGEventTapCreate as anyptr) as fn(cg_event_tap_location_t, cg_event_tap_placement_t, cg_event_tap_options_t, u64, anyptr, anyptr):core_foundation.cf_mach_port_t
    return call(tap, place, options, events_of_interest, callback, user_info)
}

anyptr g_CGEventTapCreateForPSN = null

pub fn cg_event_tap_create_for_psn(anyptr process_serial_number, cg_event_tap_placement_t place, cg_event_tap_options_t options, u64 events_of_interest, anyptr callback, anyptr user_info):core_foundation.cf_mach_port_t {
    objc.cached_symbol(&g_CGEventTapCreateForPSN, LIBRARY, 'CGEventTapCreateForPSN')
    var call = (&g_CGEventTapCreateForPSN as anyptr) as fn(anyptr, cg_event_tap_placement_t, cg_event_tap_options_t, u64, anyptr, anyptr):core_foundation.cf_mach_port_t
    return call(process_serial_number, place, options, events_of_interest, callback, user_info)
}

anyptr g_CGEventTapCreateForPid = null

pub fn cg_event_tap_create_for_pid(i32 pid, cg_event_tap_placement_t place, cg_event_tap_options_t options, u64 events_of_interest, anyptr callback, anyptr user_info):core_foundation.cf_mach_port_t {
    objc.cached_symbol(&g_CGEventTapCreateForPid, LIBRARY, 'CGEventTapCreateForPid')
    var call = (&g_CGEventTapCreateForPid as anyptr) as fn(i32, cg_event_tap_placement_t, cg_event_tap_options_t, u64, anyptr, anyptr):core_foundation.cf_mach_port_t
    return call(pid, place, options, events_of_interest, callback, user_info)
}

anyptr g_CGEventTapEnable = null

pub fn cg_event_tap_enable(core_foundation.cf_mach_port_t tap, bool enable) {
    objc.cached_symbol(&g_CGEventTapEnable, LIBRARY, 'CGEventTapEnable')
    var call = (&g_CGEventTapEnable as anyptr) as fn(core_foundation.cf_mach_port_t, bool):void
    call(tap, enable)
}

anyptr g_CGEventTapIsEnabled = null

pub fn cg_event_tap_is_enabled(core_foundation.cf_mach_port_t tap):bool {
    objc.cached_symbol(&g_CGEventTapIsEnabled, LIBRARY, 'CGEventTapIsEnabled')
    var call = (&g_CGEventTapIsEnabled as anyptr) as fn(core_foundation.cf_mach_port_t):bool
    return call(tap)
}

anyptr g_CGEventTapPostEvent = null

pub fn cg_event_tap_post_event(cg_event_tap_proxy_t proxy, cg_event_t event) {
    objc.cached_symbol(&g_CGEventTapPostEvent, LIBRARY, 'CGEventTapPostEvent')
    var call = (&g_CGEventTapPostEvent as anyptr) as fn(cg_event_tap_proxy_t, cg_event_t):void
    call(proxy, event)
}

anyptr g_CGEventPost = null

pub fn cg_event_post(cg_event_tap_location_t tap, cg_event_t event) {
    objc.cached_symbol(&g_CGEventPost, LIBRARY, 'CGEventPost')
    var call = (&g_CGEventPost as anyptr) as fn(cg_event_tap_location_t, cg_event_t):void
    call(tap, event)
}

anyptr g_CGEventPostToPSN = null

pub fn cg_event_post_to_psn(anyptr process_serial_number, cg_event_t event) {
    objc.cached_symbol(&g_CGEventPostToPSN, LIBRARY, 'CGEventPostToPSN')
    var call = (&g_CGEventPostToPSN as anyptr) as fn(anyptr, cg_event_t):void
    call(process_serial_number, event)
}

anyptr g_CGEventPostToPid = null

pub fn cg_event_post_to_pid(i32 pid, cg_event_t event) {
    objc.cached_symbol(&g_CGEventPostToPid, LIBRARY, 'CGEventPostToPid')
    var call = (&g_CGEventPostToPid as anyptr) as fn(i32, cg_event_t):void
    call(pid, event)
}

anyptr g_CGGetEventTapList = null

pub fn cg_get_event_tap_list(u32 max_number_of_taps, ptr<cg_event_tap_information_t> tap_list, ptr<u32> event_tap_count):cg_error_t {
    objc.cached_symbol(&g_CGGetEventTapList, LIBRARY, 'CGGetEventTapList')
    var call = (&g_CGGetEventTapList as anyptr) as fn(u32, ptr<cg_event_tap_information_t>, ptr<u32>):cg_error_t
    return call(max_number_of_taps, tap_list, event_tap_count)
}

anyptr g_CGPreflightListenEventAccess = null

pub fn cg_preflight_listen_event_access():bool {
    objc.cached_symbol(&g_CGPreflightListenEventAccess, LIBRARY, 'CGPreflightListenEventAccess')
    var call = (&g_CGPreflightListenEventAccess as anyptr) as fn():bool
    return call()
}

anyptr g_CGRequestListenEventAccess = null

pub fn cg_request_listen_event_access():bool {
    objc.cached_symbol(&g_CGRequestListenEventAccess, LIBRARY, 'CGRequestListenEventAccess')
    var call = (&g_CGRequestListenEventAccess as anyptr) as fn():bool
    return call()
}

anyptr g_CGPreflightPostEventAccess = null

pub fn cg_preflight_post_event_access():bool {
    objc.cached_symbol(&g_CGPreflightPostEventAccess, LIBRARY, 'CGPreflightPostEventAccess')
    var call = (&g_CGPreflightPostEventAccess as anyptr) as fn():bool
    return call()
}

anyptr g_CGRequestPostEventAccess = null

pub fn cg_request_post_event_access():bool {
    objc.cached_symbol(&g_CGRequestPostEventAccess, LIBRARY, 'CGRequestPostEventAccess')
    var call = (&g_CGRequestPostEventAccess as anyptr) as fn():bool
    return call()
}

anyptr g_CGEventSourceGetTypeID = null

pub fn cg_event_source_get_type_id():u64 {
    objc.cached_symbol(&g_CGEventSourceGetTypeID, LIBRARY, 'CGEventSourceGetTypeID')
    var call = (&g_CGEventSourceGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGEventSourceCreate = null

pub fn cg_event_source_create(cg_event_source_state_id_t state_id):cg_event_source_t {
    objc.cached_symbol(&g_CGEventSourceCreate, LIBRARY, 'CGEventSourceCreate')
    var call = (&g_CGEventSourceCreate as anyptr) as fn(cg_event_source_state_id_t):cg_event_source_t
    return call(state_id)
}

anyptr g_CGEventSourceGetKeyboardType = null

pub fn cg_event_source_get_keyboard_type(cg_event_source_t source):u32 {
    objc.cached_symbol(&g_CGEventSourceGetKeyboardType, LIBRARY, 'CGEventSourceGetKeyboardType')
    var call = (&g_CGEventSourceGetKeyboardType as anyptr) as fn(cg_event_source_t):u32
    return call(source)
}

anyptr g_CGEventSourceSetKeyboardType = null

pub fn cg_event_source_set_keyboard_type(cg_event_source_t source, u32 keyboard_type) {
    objc.cached_symbol(&g_CGEventSourceSetKeyboardType, LIBRARY, 'CGEventSourceSetKeyboardType')
    var call = (&g_CGEventSourceSetKeyboardType as anyptr) as fn(cg_event_source_t, u32):void
    call(source, keyboard_type)
}

anyptr g_CGEventSourceGetPixelsPerLine = null

pub fn cg_event_source_get_pixels_per_line(cg_event_source_t source):f64 {
    objc.cached_symbol(&g_CGEventSourceGetPixelsPerLine, LIBRARY, 'CGEventSourceGetPixelsPerLine')
    var call = (&g_CGEventSourceGetPixelsPerLine as anyptr) as fn(cg_event_source_t):f64
    return call(source)
}

anyptr g_CGEventSourceSetPixelsPerLine = null

pub fn cg_event_source_set_pixels_per_line(cg_event_source_t source, f64 pixels_per_line) {
    objc.cached_symbol(&g_CGEventSourceSetPixelsPerLine, LIBRARY, 'CGEventSourceSetPixelsPerLine')
    var call = (&g_CGEventSourceSetPixelsPerLine as anyptr) as fn(cg_event_source_t, f64):void
    call(source, pixels_per_line)
}

anyptr g_CGEventSourceGetSourceStateID = null

pub fn cg_event_source_get_source_state_id(cg_event_source_t source):cg_event_source_state_id_t {
    objc.cached_symbol(&g_CGEventSourceGetSourceStateID, LIBRARY, 'CGEventSourceGetSourceStateID')
    var call = (&g_CGEventSourceGetSourceStateID as anyptr) as fn(cg_event_source_t):cg_event_source_state_id_t
    return call(source)
}

anyptr g_CGEventSourceButtonState = null

pub fn cg_event_source_button_state(cg_event_source_state_id_t state_id, cg_mouse_button_t button):bool {
    objc.cached_symbol(&g_CGEventSourceButtonState, LIBRARY, 'CGEventSourceButtonState')
    var call = (&g_CGEventSourceButtonState as anyptr) as fn(cg_event_source_state_id_t, cg_mouse_button_t):bool
    return call(state_id, button)
}

anyptr g_CGEventSourceKeyState = null

pub fn cg_event_source_key_state(cg_event_source_state_id_t state_id, u16 key):bool {
    objc.cached_symbol(&g_CGEventSourceKeyState, LIBRARY, 'CGEventSourceKeyState')
    var call = (&g_CGEventSourceKeyState as anyptr) as fn(cg_event_source_state_id_t, u16):bool
    return call(state_id, key)
}

anyptr g_CGEventSourceFlagsState = null

pub fn cg_event_source_flags_state(cg_event_source_state_id_t state_id):cg_event_flags_t {
    objc.cached_symbol(&g_CGEventSourceFlagsState, LIBRARY, 'CGEventSourceFlagsState')
    var call = (&g_CGEventSourceFlagsState as anyptr) as fn(cg_event_source_state_id_t):cg_event_flags_t
    return call(state_id)
}

anyptr g_CGEventSourceSecondsSinceLastEventType = null

pub fn cg_event_source_seconds_since_last_event_type(cg_event_source_state_id_t state_id, cg_event_type_t event_type):f64 {
    objc.cached_symbol(&g_CGEventSourceSecondsSinceLastEventType, LIBRARY, 'CGEventSourceSecondsSinceLastEventType')
    var call = (&g_CGEventSourceSecondsSinceLastEventType as anyptr) as fn(cg_event_source_state_id_t, cg_event_type_t):f64
    return call(state_id, event_type)
}

anyptr g_CGEventSourceCounterForEventType = null

pub fn cg_event_source_counter_for_event_type(cg_event_source_state_id_t state_id, cg_event_type_t event_type):u32 {
    objc.cached_symbol(&g_CGEventSourceCounterForEventType, LIBRARY, 'CGEventSourceCounterForEventType')
    var call = (&g_CGEventSourceCounterForEventType as anyptr) as fn(cg_event_source_state_id_t, cg_event_type_t):u32
    return call(state_id, event_type)
}

anyptr g_CGEventSourceSetUserData = null

pub fn cg_event_source_set_user_data(cg_event_source_t source, i64 user_data) {
    objc.cached_symbol(&g_CGEventSourceSetUserData, LIBRARY, 'CGEventSourceSetUserData')
    var call = (&g_CGEventSourceSetUserData as anyptr) as fn(cg_event_source_t, i64):void
    call(source, user_data)
}

anyptr g_CGEventSourceGetUserData = null

pub fn cg_event_source_get_user_data(cg_event_source_t source):i64 {
    objc.cached_symbol(&g_CGEventSourceGetUserData, LIBRARY, 'CGEventSourceGetUserData')
    var call = (&g_CGEventSourceGetUserData as anyptr) as fn(cg_event_source_t):i64
    return call(source)
}

anyptr g_CGEventSourceSetLocalEventsFilterDuringSuppressionState = null

pub fn cg_event_source_set_local_events_filter_during_suppression_state(cg_event_source_t source, cg_event_filter_mask_t filter, cg_event_suppression_state_t state) {
    objc.cached_symbol(&g_CGEventSourceSetLocalEventsFilterDuringSuppressionState, LIBRARY, 'CGEventSourceSetLocalEventsFilterDuringSuppressionState')
    var call = (&g_CGEventSourceSetLocalEventsFilterDuringSuppressionState as anyptr) as fn(cg_event_source_t, cg_event_filter_mask_t, cg_event_suppression_state_t):void
    call(source, filter, state)
}

anyptr g_CGEventSourceGetLocalEventsFilterDuringSuppressionState = null

pub fn cg_event_source_get_local_events_filter_during_suppression_state(cg_event_source_t source, cg_event_suppression_state_t state):cg_event_filter_mask_t {
    objc.cached_symbol(&g_CGEventSourceGetLocalEventsFilterDuringSuppressionState, LIBRARY, 'CGEventSourceGetLocalEventsFilterDuringSuppressionState')
    var call = (&g_CGEventSourceGetLocalEventsFilterDuringSuppressionState as anyptr) as fn(cg_event_source_t, cg_event_suppression_state_t):cg_event_filter_mask_t
    return call(source, state)
}

anyptr g_CGEventSourceSetLocalEventsSuppressionInterval = null

pub fn cg_event_source_set_local_events_suppression_interval(cg_event_source_t source, f64 seconds) {
    objc.cached_symbol(&g_CGEventSourceSetLocalEventsSuppressionInterval, LIBRARY, 'CGEventSourceSetLocalEventsSuppressionInterval')
    var call = (&g_CGEventSourceSetLocalEventsSuppressionInterval as anyptr) as fn(cg_event_source_t, f64):void
    call(source, seconds)
}

anyptr g_CGEventSourceGetLocalEventsSuppressionInterval = null

pub fn cg_event_source_get_local_events_suppression_interval(cg_event_source_t source):f64 {
    objc.cached_symbol(&g_CGEventSourceGetLocalEventsSuppressionInterval, LIBRARY, 'CGEventSourceGetLocalEventsSuppressionInterval')
    var call = (&g_CGEventSourceGetLocalEventsSuppressionInterval as anyptr) as fn(cg_event_source_t):f64
    return call(source)
}

anyptr g_CGPSConverterCreate = null

pub fn cg_ps_converter_create(anyptr info, ptr<cg_ps_converter_callbacks_t> callbacks, core_foundation.cf_dictionary_t options):cg_ps_converter_t {
    objc.cached_symbol(&g_CGPSConverterCreate, LIBRARY, 'CGPSConverterCreate')
    var call = (&g_CGPSConverterCreate as anyptr) as fn(anyptr, ptr<cg_ps_converter_callbacks_t>, core_foundation.cf_dictionary_t):cg_ps_converter_t
    return call(info, callbacks, options)
}

anyptr g_CGPSConverterConvert = null

pub fn cg_ps_converter_convert(cg_ps_converter_t converter, cg_data_provider_t provider, cg_data_consumer_t consumer, core_foundation.cf_dictionary_t options):bool {
    objc.cached_symbol(&g_CGPSConverterConvert, LIBRARY, 'CGPSConverterConvert')
    var call = (&g_CGPSConverterConvert as anyptr) as fn(cg_ps_converter_t, cg_data_provider_t, cg_data_consumer_t, core_foundation.cf_dictionary_t):bool
    return call(converter, provider, consumer, options)
}

anyptr g_CGPSConverterAbort = null

pub fn cg_ps_converter_abort(cg_ps_converter_t converter):bool {
    objc.cached_symbol(&g_CGPSConverterAbort, LIBRARY, 'CGPSConverterAbort')
    var call = (&g_CGPSConverterAbort as anyptr) as fn(cg_ps_converter_t):bool
    return call(converter)
}

anyptr g_CGPSConverterIsConverting = null

pub fn cg_ps_converter_is_converting(cg_ps_converter_t converter):bool {
    objc.cached_symbol(&g_CGPSConverterIsConverting, LIBRARY, 'CGPSConverterIsConverting')
    var call = (&g_CGPSConverterIsConverting as anyptr) as fn(cg_ps_converter_t):bool
    return call(converter)
}

anyptr g_CGPSConverterGetTypeID = null

pub fn cg_ps_converter_get_type_id():u64 {
    objc.cached_symbol(&g_CGPSConverterGetTypeID, LIBRARY, 'CGPSConverterGetTypeID')
    var call = (&g_CGPSConverterGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CGSessionCopyCurrentDictionary = null

pub fn cg_session_copy_current_dictionary():core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CGSessionCopyCurrentDictionary, LIBRARY, 'CGSessionCopyCurrentDictionary')
    var call = (&g_CGSessionCopyCurrentDictionary as anyptr) as fn():core_foundation.cf_dictionary_t
    return call()
}

anyptr g_CGDirectDisplayCopyCurrentMetalDevice = null

pub fn cg_direct_display_copy_current_metal_device(u32 display):anyptr {
    objc.cached_symbol(&g_CGDirectDisplayCopyCurrentMetalDevice, LIBRARY, 'CGDirectDisplayCopyCurrentMetalDevice')
    var call = (&g_CGDirectDisplayCopyCurrentMetalDevice as anyptr) as fn(u32):anyptr
    return call(display)
}
