mod core_text
import objc
import objc.core_foundation
import objc.core_graphics

// Written by tools/gen.py from the headers of CoreText. Do not edit.

const LIBRARY = '/System/Library/Frameworks/CoreText.framework/CoreText'

// --- types

pub type ct_adaptive_image_providing_t = anyptr
pub type ct_font_symbolic_traits_t = u32
pub type ct_font_stylistic_class_t = u32
pub type ct_font_descriptor_t = anyptr
pub type ct_font_orientation_t = u32
pub type ct_font_format_t = u32
pub type ct_font_descriptor_matching_state_t = u32
pub type ct_font_t = anyptr
pub type ct_font_options_t = u64
pub type ct_font_ui_font_type_t = u32
pub type ct_font_table_options_t = u32
pub type ct_font_collection_t = anyptr
pub type ct_mutable_font_collection_t = anyptr
pub type ct_font_collection_copy_options_t = u32
pub type ct_font_manager_error_t = i64
pub type ct_font_manager_scope_t = u32
pub type ct_font_manager_auto_activation_setting_t = u32
pub type ct_frame_t = anyptr
pub type ct_frame_progression_t = u32
pub type ct_frame_path_fill_rule_t = u32
pub type ct_line_t = anyptr
pub type ct_line_bounds_options_t = u64
pub type ct_line_truncation_type_t = u32
pub type ct_typesetter_t = anyptr
pub type ct_framesetter_t = anyptr
pub type ct_glyph_info_t = anyptr
pub type ct_character_collection_t = u16
pub type ct_paragraph_style_t = anyptr
pub type ct_text_alignment_t = u8
pub type ct_line_break_mode_t = u8
pub type ct_writing_direction_t = i8
pub type ct_paragraph_style_specifier_t = u32
pub type ct_paragraph_style_setting_t = struct {
    ct_paragraph_style_specifier_t spec
    u64 value_size
    anyptr value
}
pub type ct_ruby_annotation_t = anyptr
pub type ct_ruby_alignment_t = u8
pub type ct_ruby_overhang_t = u8
pub type ct_ruby_position_t = u8
pub type ct_run_t = anyptr
pub type ct_run_status_t = u32
pub type ct_run_delegate_t = anyptr
pub type ct_run_delegate_callbacks_t = struct {
    int version
    anyptr dealloc
    anyptr get_ascent
    anyptr get_descent
    anyptr get_width
}
pub type ct_underline_style_t = i32
pub type ct_underline_style_modifiers_t = i32
pub type ct_text_tab_t = anyptr
pub type sfnt_lookup_binary_search_header_t = struct {
    u16 unit_size
    u16 n_units
    u16 search_range
    u16 entry_selector
    u16 range_shift
}
pub type sfnt_lookup_array_header_t = struct {
    [u16; 1] lookup_values
}
pub type sfnt_lookup_trimmed_array_header_t = struct {
    u16 first_glyph
    u16 count
    [u16; 1] value_array
}
pub type sfnt_lookup_vector_header_t = struct {
    u16 value_size
    u16 first_glyph
    u16 count
    [u8; 1] values
}
pub type sfnt_lookup_segment_t = struct {
    u16 last_glyph
    u16 first_glyph
    [u16; 1] value
}
pub type sfnt_lookup_segment_header_t = struct {
    sfnt_lookup_binary_search_header_t bin_search
    [sfnt_lookup_segment_t; 1] segments
}
pub type sfnt_lookup_single_t = struct {
    u16 glyph
    [u16; 1] value
}
pub type sfnt_lookup_single_header_t = struct {
    sfnt_lookup_binary_search_header_t bin_search
    [sfnt_lookup_single_t; 1] entries
}
pub type st_header_t = struct {
    u8 filler
    u8 n_classes
    u16 class_table_offset
    u16 state_array_offset
    u16 entry_table_offset
}
pub type st_class_table_t = struct {
    u16 first_glyph
    u16 n_glyphs
    [u8; 1] classes
}
pub type st_entry_zero_t = struct {
    u16 new_state
    u16 flags
}
pub type st_entry_one_t = struct {
    u16 new_state
    u16 flags
    u16 offset1
}
pub type st_entry_two_t = struct {
    u16 new_state
    u16 flags
    u16 offset1
    u16 offset2
}
pub type stx_header_t = struct {
    u32 n_classes
    u32 class_table_offset
    u32 state_array_offset
    u32 entry_table_offset
}
pub type stx_entry_zero_t = struct {
    u16 new_state
    u16 flags
}
pub type stx_entry_one_t = struct {
    u16 new_state
    u16 flags
    u16 index1
}
pub type stx_entry_two_t = struct {
    u16 new_state
    u16 flags
    u16 index1
    u16 index2
}
pub type lcar_caret_class_entry_t = struct {
    u16 count
    [u16; 1] partials
}
pub type just_pc_decomposition_action_t = struct {
    i32 lower_limit
    i32 upper_limit
    u16 order
    u16 count
    [u16; 1] glyphs
}
pub type just_pc_conditional_add_action_t = struct {
    i32 subst_threshold
    u16 add_glyph
    u16 subst_glyph
}
pub type just_pc_ductility_action_t = struct {
    u32 ductility_axis
    i32 minimum_limit
    i32 no_stretch_value
    i32 maximum_limit
}
pub type just_pc_glyph_repeat_add_action_t = struct {
    u16 flags
    u16 glyph
}
pub type just_pc_action_subrecord_t = struct {
    u16 the_class
    u16 the_type
    u32 length
    u32 data
}
pub type just_pc_action_t = struct {
    u32 action_count
    [just_pc_action_subrecord_t; 1] actions
}
pub type just_width_delta_entry_t = struct {
    u32 just_class
    i32 before_grow_limit
    i32 before_shrink_limit
    i32 after_grow_limit
    i32 after_shrink_limit
    u16 grow_flags
    u16 shrink_flags
}
pub type just_width_delta_group_t = struct {
    u32 count
    [just_width_delta_entry_t; 1] entries
}
pub type just_table_t = struct {
    i32 version
    u16 format
    u16 horiz_header_offset
    u16 vert_header_offset
}
pub type opbd_side_values_t = struct {
    i16 left_side_shift
    i16 top_side_shift
    i16 right_side_shift
    i16 bottom_side_shift
}
pub type mort_rearrangement_subtable_t = struct {
    st_header_t header
}
pub type mort_contextual_subtable_t = struct {
    st_header_t header
    u16 substitution_table_offset
}
pub type mort_ligature_subtable_t = struct {
    st_header_t header
    u16 ligature_action_table_offset
    u16 component_table_offset
    u16 ligature_table_offset
}
pub type mort_insertion_subtable_t = struct {
    st_header_t header
}
pub type mort_feature_entry_t = struct {
    u16 feature_type
    u16 feature_selector
    u32 enable_flags
    u32 disable_flags
}
pub type mort_chain_t = struct {
    u32 default_flags
    u32 length
    u16 n_features
    u16 n_subtables
    [mort_feature_entry_t; 1] feature_entries
}
pub type mort_table_t = struct {
    i32 version
    u32 n_chains
    [mort_chain_t; 1] chains
}
pub type morx_rearrangement_subtable_t = struct {
    stx_header_t header
}
pub type morx_contextual_subtable_t = struct {
    stx_header_t header
    u32 substitution_table_offset
}
pub type morx_ligature_subtable_t = struct {
    stx_header_t header
    u32 ligature_action_table_offset
    u32 component_table_offset
    u32 ligature_table_offset
}
pub type morx_insertion_subtable_t = struct {
    stx_header_t header
    u32 insertion_glyph_table_offset
}
pub type morx_chain_t = struct {
    u32 default_flags
    u32 length
    u32 n_features
    u32 n_subtables
    [mort_feature_entry_t; 1] feature_entries
}
pub type morx_table_t = struct {
    i32 version
    u32 n_chains
    [morx_chain_t; 1] chains
}
pub type prop_lookup_segment_t = struct {
    u16 last_glyph
    u16 first_glyph
    u16 value
}
pub type prop_lookup_single_t = struct {
    u16 glyph
    u16 props
}
pub type trak_table_entry_t = struct {
    i32 track
    u16 name_table_index
    u16 sizes_offset
}
pub type trak_table_data_t = struct {
    u16 n_tracks
    u16 n_sizes
    u32 size_table_offset
    [trak_table_entry_t; 1] trak_table
}
pub type trak_table_t = struct {
    i32 version
    u16 format
    u16 horiz_offset
    u16 vert_offset
}
pub type kern_version0_header_t = struct {
    u16 version
    u16 n_tables
    [u16; 1] first_subtable
}
pub type kern_table_header_t = struct {
    i32 version
    i32 n_tables
    [u16; 1] first_subtable
}
pub type kern_kerning_pair_t = struct {
    u16 left
    u16 right
}
pub type kern_ordered_list_entry_t = struct {
    kern_kerning_pair_t pair
    i16 value
}
pub type kern_ordered_list_header_t = struct {
    u16 n_pairs
    u16 search_range
    u16 entry_selector
    u16 range_shift
    [u16; 1] table
}
pub type kern_state_header_t = struct {
    st_header_t header
    u16 value_table
    [u8; 1] first_table
}
pub type kern_state_entry_t = struct {
    u16 new_state
    u16 flags
}
pub type kern_offset_table_t = struct {
    u16 first_glyph
    u16 n_glyphs
    [u16; 1] offset_table
}
pub type kern_simple_array_header_t = struct {
    u16 row_width
    u16 left_offset_table
    u16 right_offset_table
    u16 the_array
    [u16; 1] first_table
}
pub type kern_index_array_header_t = struct {
    u16 glyph_count
    u8 kern_value_count
    u8 left_class_count
    u8 right_class_count
    u8 flags
    [i16; 1] kern_value
    [u8; 1] left_class
    [u8; 1] right_class
    [u8; 1] kern_index
}
pub type kerx_table_header_t = struct {
    i32 version
    u32 n_tables
    [u32; 1] first_subtable
}
pub type kerx_kerning_pair_t = struct {
    u16 left
    u16 right
}
pub type kerx_ordered_list_entry_t = struct {
    kerx_kerning_pair_t pair
    i16 value
}
pub type kerx_ordered_list_header_t = struct {
    u32 n_pairs
    u32 search_range
    u32 entry_selector
    u32 range_shift
    [u32; 1] table
}
pub type kerx_state_header_t = struct {
    stx_header_t header
    u32 value_table
    [u8; 1] first_table
}
pub type kerx_state_entry_t = struct {
    u16 new_state
    u16 flags
    u16 value_index
}
pub type kerx_control_point_header_t = struct {
    stx_header_t header
    u32 flags
    [u8; 1] first_table
}
pub type kerx_control_point_entry_t = struct {
    u16 new_state
    u16 flags
    u16 action_index
}
pub type kerx_control_point_action_t = struct {
    u16 mark_control_point
    u16 curr_control_point
}
pub type kerx_anchor_point_action_t = struct {
    u16 mark_anchor_point
    u16 curr_anchor_point
}
pub type kerx_coordinate_action_t = struct {
    u16 mark_x
    u16 mark_y
    u16 curr_x
    u16 curr_y
}
pub type kerx_simple_array_header_t = struct {
    u32 row_width
    u32 left_offset_table
    u32 right_offset_table
    u32 the_array
    [u32; 1] first_table
}
pub type kerx_index_array_header_t = struct {
    u32 flags
    u16 row_count
    u16 column_count
    u32 row_index_table_offset
    u32 column_index_table_offset
    u32 kerning_array_offset
    u32 kerning_vector_offset
}
pub type bsln_format0_part_t = struct {
    [i16; 32] deltas
}
pub type bsln_format2_part_t = struct {
    u16 std_glyph
    [i16; 32] ctl_points
}
pub type almx_glyph_entry_t = struct {
    i16 glyph_index_offset
    i16 horizontal_advance
    i16 x_offset_to_h_origin
    i16 vertical_advance
    i16 y_offset_to_v_origin
}
pub type rota_glyph_entry_t = struct {
    i16 glyph_index_offset
    i16 h_baseline_offset
    i16 v_baseline_offset
}
pub type anchor_point_t = struct {
    i16 x
    i16 y
}
pub type anchor_point_table_t = struct {
    u32 n_points
    [anchor_point_t; 1] points
}
pub type ankr_table_t = struct {
    u16 version
    u16 flags
    u32 lookup_table_offset
    u32 anchor_point_table_offset
}
pub type ltag_string_range_t = struct {
    u16 offset
    u16 length
}
pub type ltag_table_t = struct {
    u32 version
    u32 flags
    u32 num_tags
    [ltag_string_range_t; 1] tag_range
}
pub type sfnt_directory_entry_t = struct {
    u32 table_tag
    u32 check_sum
    u32 offset
    u32 length
}
pub type sfnt_directory_t = struct {
    u32 format
    u16 num_offsets
    u16 search_range
    u16 entry_selector
    u16 range_shift
    [sfnt_directory_entry_t; 1] table
}
pub type sfnt_c_map_sub_header_t = struct {
    u16 format
    u16 length
    u16 language_id
}
pub type sfnt_c_map_extended_sub_header_t = struct {
    u16 format
    u16 reserved
    u32 length
    u32 language
}
pub type sfnt_c_map_encoding_t = struct {
    u16 platform_id
    u16 script_id
    u32 offset
}
pub type sfnt_c_map_header_t = struct {
    u16 version
    u16 num_tables
    [sfnt_c_map_encoding_t; 1] encoding
}
pub type sfnt_name_record_t = struct {
    u16 platform_id
    u16 script_id
    u16 language_id
    u16 name_id
    u16 length
    u16 offset
}
pub type sfnt_name_header_t = struct {
    u16 format
    u16 count
    u16 string_offset
    [sfnt_name_record_t; 1] rec
}
pub type sfnt_variation_axis_t = struct {
    u32 axis_tag
    i32 min_value
    i32 default_value
    i32 max_value
    i16 flags
    i16 name_id
}
pub type sfnt_instance_t = struct {
    i16 name_id
    i16 flags
    [i32; 1] coord
}
pub type sfnt_variation_header_t = struct {
    i32 version
    u16 offset_to_data
    u16 count_size_pairs
    u16 axis_count
    u16 axis_size
    u16 instance_count
    u16 instance_size
    [sfnt_variation_axis_t; 1] axis
    [sfnt_instance_t; 1] instance
}
pub type sfnt_font_descriptor_t = struct {
    u32 name
    i32 value
}
pub type sfnt_descriptor_header_t = struct {
    i32 version
    i32 descriptor_count
    [sfnt_font_descriptor_t; 1] descriptor
}
pub type sfnt_feature_name_t = struct {
    u16 feature_type
    u16 setting_count
    i32 offset_to_settings
    u16 feature_flags
    i16 name_id
}
pub type sfnt_font_feature_setting_t = struct {
    u16 setting
    i16 name_id
}
pub type sfnt_font_run_feature_t = struct {
    u16 feature_type
    u16 setting
}
pub type sfnt_feature_header_t = struct {
    i32 version
    u16 feature_name_count
    u16 feature_set_count
    i32 reserved
    [sfnt_feature_name_t; 1] names
    [sfnt_font_feature_setting_t; 1] settings
    [sfnt_font_run_feature_t; 1] runs
}
pub type font_variation_t = struct {
    u32 name
    i32 value
}

// --- constants

pub const CT_FONT_CLASS_MASK_SHIFT = 28
pub const CT_FONT_TRAIT_ITALIC = 1
pub const CT_FONT_TRAIT_BOLD = 2
pub const CT_FONT_TRAIT_EXPANDED = 32
pub const CT_FONT_TRAIT_CONDENSED = 64
pub const CT_FONT_TRAIT_MONO_SPACE = 1024
pub const CT_FONT_TRAIT_VERTICAL = 2048
pub const CT_FONT_TRAIT_UI_OPTIMIZED = 4096
pub const CT_FONT_TRAIT_COLOR_GLYPHS = 8192
pub const CT_FONT_TRAIT_COMPOSITE = 16384
pub const CT_FONT_TRAIT_CLASS_MASK = -268435456
pub const CT_FONT_ITALIC_TRAIT = 1
pub const CT_FONT_BOLD_TRAIT = 2
pub const CT_FONT_EXPANDED_TRAIT = 32
pub const CT_FONT_CONDENSED_TRAIT = 64
pub const CT_FONT_MONO_SPACE_TRAIT = 1024
pub const CT_FONT_VERTICAL_TRAIT = 2048
pub const CT_FONT_UI_OPTIMIZED_TRAIT = 4096
pub const CT_FONT_COLOR_GLYPHS_TRAIT = 8192
pub const CT_FONT_COMPOSITE_TRAIT = 16384
pub const CT_FONT_CLASS_MASK_TRAIT = -268435456
pub const CT_FONT_CLASS_UNKNOWN = 0
pub const CT_FONT_CLASS_OLD_STYLE_SERIFS = 268435456
pub const CT_FONT_CLASS_TRANSITIONAL_SERIFS = 536870912
pub const CT_FONT_CLASS_MODERN_SERIFS = 805306368
pub const CT_FONT_CLASS_CLARENDON_SERIFS = 1073741824
pub const CT_FONT_CLASS_SLAB_SERIFS = 1342177280
pub const CT_FONT_CLASS_FREEFORM_SERIFS = 1879048192
pub const CT_FONT_CLASS_SANS_SERIF = -2147483648
pub const CT_FONT_CLASS_ORNAMENTALS = -1879048192
pub const CT_FONT_CLASS_SCRIPTS = -1610612736
pub const CT_FONT_CLASS_SYMBOLIC = -1073741824
pub const CT_FONT_UNKNOWN_CLASS = 0
pub const CT_FONT_OLD_STYLE_SERIFS_CLASS = 268435456
pub const CT_FONT_TRANSITIONAL_SERIFS_CLASS = 536870912
pub const CT_FONT_MODERN_SERIFS_CLASS = 805306368
pub const CT_FONT_CLARENDON_SERIFS_CLASS = 1073741824
pub const CT_FONT_SLAB_SERIFS_CLASS = 1342177280
pub const CT_FONT_FREEFORM_SERIFS_CLASS = 1879048192
pub const CT_FONT_SANS_SERIF_CLASS = -2147483648
pub const CT_FONT_ORNAMENTALS_CLASS = -1879048192
pub const CT_FONT_SCRIPTS_CLASS = -1610612736
pub const CT_FONT_SYMBOLIC_CLASS = -1073741824
pub const CT_FONT_ORIENTATION_DEFAULT = 0
pub const CT_FONT_ORIENTATION_HORIZONTAL = 1
pub const CT_FONT_ORIENTATION_VERTICAL = 2
pub const CT_FONT_FORMAT_UNRECOGNIZED = 0
pub const CT_FONT_FORMAT_OPEN_TYPE_POST_SCRIPT = 1
pub const CT_FONT_FORMAT_OPEN_TYPE_TRUE_TYPE = 2
pub const CT_FONT_FORMAT_TRUE_TYPE = 3
pub const CT_FONT_FORMAT_POST_SCRIPT = 4
pub const CT_FONT_FORMAT_BITMAP = 5
pub const CT_FONT_PRIORITY_SYSTEM = 10000
pub const CT_FONT_PRIORITY_NETWORK = 20000
pub const CT_FONT_PRIORITY_COMPUTER = 30000
pub const CT_FONT_PRIORITY_USER = 40000
pub const CT_FONT_PRIORITY_DYNAMIC = 50000
pub const CT_FONT_PRIORITY_PROCESS = 60000
pub const CT_FONT_DESCRIPTOR_MATCHING_DID_BEGIN = 0
pub const CT_FONT_DESCRIPTOR_MATCHING_DID_FINISH = 1
pub const CT_FONT_DESCRIPTOR_MATCHING_WILL_BEGIN_QUERYING = 2
pub const CT_FONT_DESCRIPTOR_MATCHING_STALLED = 3
pub const CT_FONT_DESCRIPTOR_MATCHING_WILL_BEGIN_DOWNLOADING = 4
pub const CT_FONT_DESCRIPTOR_MATCHING_DOWNLOADING = 5
pub const CT_FONT_DESCRIPTOR_MATCHING_DID_FINISH_DOWNLOADING = 6
pub const CT_FONT_DESCRIPTOR_MATCHING_DID_MATCH = 7
pub const CT_FONT_DESCRIPTOR_MATCHING_DID_FAIL_WITH_ERROR = 8
pub const CT_FONT_OPTIONS_DEFAULT = 0
pub const CT_FONT_OPTIONS_PREVENT_AUTO_ACTIVATION = 1
pub const CT_FONT_OPTIONS_PREVENT_AUTO_DOWNLOAD = 2
pub const CT_FONT_OPTIONS_PREFER_SYSTEM_FONT = 4
pub const CT_FONT_UI_FONT_NONE = -1
pub const CT_FONT_UI_FONT_USER = 0
pub const CT_FONT_UI_FONT_USER_FIXED_PITCH = 1
pub const CT_FONT_UI_FONT_SYSTEM = 2
pub const CT_FONT_UI_FONT_EMPHASIZED_SYSTEM = 3
pub const CT_FONT_UI_FONT_SMALL_SYSTEM = 4
pub const CT_FONT_UI_FONT_SMALL_EMPHASIZED_SYSTEM = 5
pub const CT_FONT_UI_FONT_MINI_SYSTEM = 6
pub const CT_FONT_UI_FONT_MINI_EMPHASIZED_SYSTEM = 7
pub const CT_FONT_UI_FONT_VIEWS = 8
pub const CT_FONT_UI_FONT_APPLICATION = 9
pub const CT_FONT_UI_FONT_LABEL = 10
pub const CT_FONT_UI_FONT_MENU_TITLE = 11
pub const CT_FONT_UI_FONT_MENU_ITEM = 12
pub const CT_FONT_UI_FONT_MENU_ITEM_MARK = 13
pub const CT_FONT_UI_FONT_MENU_ITEM_CMD_KEY = 14
pub const CT_FONT_UI_FONT_WINDOW_TITLE = 15
pub const CT_FONT_UI_FONT_PUSH_BUTTON = 16
pub const CT_FONT_UI_FONT_UTILITY_WINDOW_TITLE = 17
pub const CT_FONT_UI_FONT_ALERT_HEADER = 18
pub const CT_FONT_UI_FONT_SYSTEM_DETAIL = 19
pub const CT_FONT_UI_FONT_EMPHASIZED_SYSTEM_DETAIL = 20
pub const CT_FONT_UI_FONT_TOOLBAR = 21
pub const CT_FONT_UI_FONT_SMALL_TOOLBAR = 22
pub const CT_FONT_UI_FONT_MESSAGE = 23
pub const CT_FONT_UI_FONT_PALETTE = 24
pub const CT_FONT_UI_FONT_TOOL_TIP = 25
pub const CT_FONT_UI_FONT_CONTROL_CONTENT = 26
pub const CT_FONT_TABLE_BASE = 1111577413
pub const CT_FONT_TABLE_CBDT = 1128416340
pub const CT_FONT_TABLE_CBLC = 1128418371
pub const CT_FONT_TABLE_CFF = 1128678944
pub const CT_FONT_TABLE_CFF2 = 1128678962
pub const CT_FONT_TABLE_COLR = 1129270354
pub const CT_FONT_TABLE_CPAL = 1129333068
pub const CT_FONT_TABLE_DSIG = 1146308935
pub const CT_FONT_TABLE_EBDT = 1161970772
pub const CT_FONT_TABLE_EBLC = 1161972803
pub const CT_FONT_TABLE_EBSC = 1161974595
pub const CT_FONT_TABLE_GDEF = 1195656518
pub const CT_FONT_TABLE_GPOS = 1196445523
pub const CT_FONT_TABLE_GSUB = 1196643650
pub const CT_FONT_TABLE_HVAR = 1213612370
pub const CT_FONT_TABLE_JSTF = 1246975046
pub const CT_FONT_TABLE_LTSH = 1280594760
pub const CT_FONT_TABLE_MATH = 1296127048
pub const CT_FONT_TABLE_MERG = 1296388679
pub const CT_FONT_TABLE_MVAR = 1297498450
pub const CT_FONT_TABLE_OS2 = 1330851634
pub const CT_FONT_TABLE_PCLT = 1346587732
pub const CT_FONT_TABLE_STAT = 1398030676
pub const CT_FONT_TABLE_SVG = 1398163232
pub const CT_FONT_TABLE_VDMX = 1447316824
pub const CT_FONT_TABLE_VORG = 1448038983
pub const CT_FONT_TABLE_VVAR = 1448493394
pub const CT_FONT_TABLE_ZAPF = 1516335206
pub const CT_FONT_TABLE_ACNT = 1633906292
pub const CT_FONT_TABLE_ANKR = 1634626418
pub const CT_FONT_TABLE_AVAR = 1635148146
pub const CT_FONT_TABLE_BDAT = 1650745716
pub const CT_FONT_TABLE_BHED = 1651008868
pub const CT_FONT_TABLE_BLOC = 1651273571
pub const CT_FONT_TABLE_BSLN = 1651731566
pub const CT_FONT_TABLE_CIDG = 1667851367
pub const CT_FONT_TABLE_CMAP = 1668112752
pub const CT_FONT_TABLE_CVAR = 1668702578
pub const CT_FONT_TABLE_CVT = 1668707360
pub const CT_FONT_TABLE_FDSC = 1717859171
pub const CT_FONT_TABLE_FEAT = 1717920116
pub const CT_FONT_TABLE_FMTX = 1718449272
pub const CT_FONT_TABLE_FOND = 1718578788
pub const CT_FONT_TABLE_FPGM = 1718642541
pub const CT_FONT_TABLE_FVAR = 1719034226
pub const CT_FONT_TABLE_GASP = 1734439792
pub const CT_FONT_TABLE_GLYF = 1735162214
pub const CT_FONT_TABLE_GVAR = 1735811442
pub const CT_FONT_TABLE_HDMX = 1751412088
pub const CT_FONT_TABLE_HEAD = 1751474532
pub const CT_FONT_TABLE_HHEA = 1751672161
pub const CT_FONT_TABLE_HMTX = 1752003704
pub const CT_FONT_TABLE_HSTY = 1752396921
pub const CT_FONT_TABLE_JUST = 1786082164
pub const CT_FONT_TABLE_KERN = 1801810542
pub const CT_FONT_TABLE_KERX = 1801810552
pub const CT_FONT_TABLE_LCAR = 1818452338
pub const CT_FONT_TABLE_LOCA = 1819239265
pub const CT_FONT_TABLE_LTAG = 1819566439
pub const CT_FONT_TABLE_MAXP = 1835104368
pub const CT_FONT_TABLE_META = 1835365473
pub const CT_FONT_TABLE_MORT = 1836020340
pub const CT_FONT_TABLE_MORX = 1836020344
pub const CT_FONT_TABLE_NAME = 1851878757
pub const CT_FONT_TABLE_OPBD = 1869636196
pub const CT_FONT_TABLE_POST = 1886352244
pub const CT_FONT_TABLE_PREP = 1886545264
pub const CT_FONT_TABLE_PROP = 1886547824
pub const CT_FONT_TABLE_SBIT = 1935829364
pub const CT_FONT_TABLE_SBIX = 1935829368
pub const CT_FONT_TABLE_TRAK = 1953653099
pub const CT_FONT_TABLE_VHEA = 1986553185
pub const CT_FONT_TABLE_VMTX = 1986884728
pub const CT_FONT_TABLE_XREF = 2020762982
pub const CT_FONT_TABLE_OPTION_NO_OPTIONS = 0
pub const CT_FONT_COLLECTION_COPY_DEFAULT_OPTIONS = 0
pub const CT_FONT_COLLECTION_COPY_UNIQUE = 1
pub const CT_FONT_COLLECTION_COPY_STANDARD_SORT = 2
pub const CT_FONT_MANAGER_ERROR_FILE_NOT_FOUND = 101
pub const CT_FONT_MANAGER_ERROR_INSUFFICIENT_PERMISSIONS = 102
pub const CT_FONT_MANAGER_ERROR_UNRECOGNIZED_FORMAT = 103
pub const CT_FONT_MANAGER_ERROR_INVALID_FONT_DATA = 104
pub const CT_FONT_MANAGER_ERROR_ALREADY_REGISTERED = 105
pub const CT_FONT_MANAGER_ERROR_EXCEEDED_RESOURCE_LIMIT = 106
pub const CT_FONT_MANAGER_ERROR_ASSET_NOT_FOUND = 107
pub const CT_FONT_MANAGER_ERROR_NOT_REGISTERED = 201
pub const CT_FONT_MANAGER_ERROR_IN_USE = 202
pub const CT_FONT_MANAGER_ERROR_SYSTEM_REQUIRED = 203
pub const CT_FONT_MANAGER_ERROR_REGISTRATION_FAILED = 301
pub const CT_FONT_MANAGER_ERROR_MISSING_ENTITLEMENT = 302
pub const CT_FONT_MANAGER_ERROR_INSUFFICIENT_INFO = 303
pub const CT_FONT_MANAGER_ERROR_CANCELLED_BY_USER = 304
pub const CT_FONT_MANAGER_ERROR_DUPLICATED_NAME = 305
pub const CT_FONT_MANAGER_ERROR_INVALID_FILE_PATH = 306
pub const CT_FONT_MANAGER_ERROR_UNSUPPORTED_SCOPE = 307
pub const CT_FONT_MANAGER_SCOPE_NONE = 0
pub const CT_FONT_MANAGER_SCOPE_PROCESS = 1
pub const CT_FONT_MANAGER_SCOPE_PERSISTENT = 2
pub const CT_FONT_MANAGER_SCOPE_SESSION = 3
pub const CT_FONT_MANAGER_SCOPE_USER = 2
pub const CT_FONT_MANAGER_AUTO_ACTIVATION_DEFAULT = 0
pub const CT_FONT_MANAGER_AUTO_ACTIVATION_DISABLED = 1
pub const CT_FONT_MANAGER_AUTO_ACTIVATION_ENABLED = 2
pub const CT_FRAME_PROGRESSION_TOP_TO_BOTTOM = 0
pub const CT_FRAME_PROGRESSION_RIGHT_TO_LEFT = 1
pub const CT_FRAME_PROGRESSION_LEFT_TO_RIGHT = 2
pub const CT_FRAME_PATH_FILL_EVEN_ODD = 0
pub const CT_FRAME_PATH_FILL_WINDING_NUMBER = 1
pub const CT_LINE_BOUNDS_EXCLUDE_TYPOGRAPHIC_LEADING = 1
pub const CT_LINE_BOUNDS_EXCLUDE_TYPOGRAPHIC_SHIFTS = 2
pub const CT_LINE_BOUNDS_USE_HANGING_PUNCTUATION = 4
pub const CT_LINE_BOUNDS_USE_GLYPH_PATH_BOUNDS = 8
pub const CT_LINE_BOUNDS_USE_OPTICAL_BOUNDS = 16
pub const CT_LINE_BOUNDS_INCLUDE_LANGUAGE_EXTENTS = 32
pub const CT_LINE_TRUNCATION_START = 0
pub const CT_LINE_TRUNCATION_END = 1
pub const CT_LINE_TRUNCATION_MIDDLE = 2
pub const CT_CHARACTER_COLLECTION_IDENTITY_MAPPING = 0
pub const CT_CHARACTER_COLLECTION_ADOBE_CNS1 = 1
pub const CT_CHARACTER_COLLECTION_ADOBE_GB1 = 2
pub const CT_CHARACTER_COLLECTION_ADOBE_JAPAN1 = 3
pub const CT_CHARACTER_COLLECTION_ADOBE_JAPAN2 = 4
pub const CT_CHARACTER_COLLECTION_ADOBE_KOREA1 = 5
pub const CT_TEXT_ALIGNMENT_LEFT = 0
pub const CT_TEXT_ALIGNMENT_RIGHT = 1
pub const CT_TEXT_ALIGNMENT_CENTER = 2
pub const CT_TEXT_ALIGNMENT_JUSTIFIED = 3
pub const CT_TEXT_ALIGNMENT_NATURAL = 4
pub const CT_LINE_BREAK_BY_WORD_WRAPPING = 0
pub const CT_LINE_BREAK_BY_CHAR_WRAPPING = 1
pub const CT_LINE_BREAK_BY_CLIPPING = 2
pub const CT_LINE_BREAK_BY_TRUNCATING_HEAD = 3
pub const CT_LINE_BREAK_BY_TRUNCATING_TAIL = 4
pub const CT_LINE_BREAK_BY_TRUNCATING_MIDDLE = 5
pub const CT_WRITING_DIRECTION_NATURAL = -1
pub const CT_WRITING_DIRECTION_LEFT_TO_RIGHT = 0
pub const CT_WRITING_DIRECTION_RIGHT_TO_LEFT = 1
pub const CT_PARAGRAPH_STYLE_SPECIFIER_ALIGNMENT = 0
pub const CT_PARAGRAPH_STYLE_SPECIFIER_FIRST_LINE_HEAD_INDENT = 1
pub const CT_PARAGRAPH_STYLE_SPECIFIER_HEAD_INDENT = 2
pub const CT_PARAGRAPH_STYLE_SPECIFIER_TAIL_INDENT = 3
pub const CT_PARAGRAPH_STYLE_SPECIFIER_TAB_STOPS = 4
pub const CT_PARAGRAPH_STYLE_SPECIFIER_DEFAULT_TAB_INTERVAL = 5
pub const CT_PARAGRAPH_STYLE_SPECIFIER_LINE_BREAK_MODE = 6
pub const CT_PARAGRAPH_STYLE_SPECIFIER_LINE_HEIGHT_MULTIPLE = 7
pub const CT_PARAGRAPH_STYLE_SPECIFIER_MAXIMUM_LINE_HEIGHT = 8
pub const CT_PARAGRAPH_STYLE_SPECIFIER_MINIMUM_LINE_HEIGHT = 9
pub const CT_PARAGRAPH_STYLE_SPECIFIER_PARAGRAPH_SPACING = 11
pub const CT_PARAGRAPH_STYLE_SPECIFIER_PARAGRAPH_SPACING_BEFORE = 12
pub const CT_PARAGRAPH_STYLE_SPECIFIER_BASE_WRITING_DIRECTION = 13
pub const CT_PARAGRAPH_STYLE_SPECIFIER_MAXIMUM_LINE_SPACING = 14
pub const CT_PARAGRAPH_STYLE_SPECIFIER_MINIMUM_LINE_SPACING = 15
pub const CT_PARAGRAPH_STYLE_SPECIFIER_LINE_SPACING_ADJUSTMENT = 16
pub const CT_PARAGRAPH_STYLE_SPECIFIER_LINE_BOUNDS_OPTIONS = 17
pub const CT_PARAGRAPH_STYLE_SPECIFIER_COUNT = 18
pub const CT_RUBY_ALIGNMENT_INVALID = -1
pub const CT_RUBY_ALIGNMENT_AUTO = 0
pub const CT_RUBY_ALIGNMENT_START = 1
pub const CT_RUBY_ALIGNMENT_CENTER = 2
pub const CT_RUBY_ALIGNMENT_END = 3
pub const CT_RUBY_ALIGNMENT_DISTRIBUTE_LETTER = 4
pub const CT_RUBY_ALIGNMENT_DISTRIBUTE_SPACE = 5
pub const CT_RUBY_ALIGNMENT_LINE_EDGE = 6
pub const CT_RUBY_OVERHANG_INVALID = -1
pub const CT_RUBY_OVERHANG_AUTO = 0
pub const CT_RUBY_OVERHANG_START = 1
pub const CT_RUBY_OVERHANG_END = 2
pub const CT_RUBY_OVERHANG_NONE = 3
pub const CT_RUBY_POSITION_BEFORE = 0
pub const CT_RUBY_POSITION_AFTER = 1
pub const CT_RUBY_POSITION_INTER_CHARACTER = 2
pub const CT_RUBY_POSITION_INLINE = 3
pub const CT_RUBY_POSITION_COUNT = 4
pub const CT_RUN_STATUS_NO_STATUS = 0
pub const CT_RUN_STATUS_RIGHT_TO_LEFT = 1
pub const CT_RUN_STATUS_NON_MONOTONIC = 2
pub const CT_RUN_STATUS_HAS_NON_IDENTITY_MATRIX = 4
pub const CT_RUN_DELEGATE_VERSION1 = 1
pub const CT_RUN_DELEGATE_CURRENT_VERSION = 1
pub const CT_UNDERLINE_STYLE_NONE = 0
pub const CT_UNDERLINE_STYLE_SINGLE = 1
pub const CT_UNDERLINE_STYLE_THICK = 2
pub const CT_UNDERLINE_STYLE_DOUBLE = 9
pub const CT_UNDERLINE_PATTERN_SOLID = 0
pub const CT_UNDERLINE_PATTERN_DOT = 256
pub const CT_UNDERLINE_PATTERN_DASH = 512
pub const CT_UNDERLINE_PATTERN_DASH_DOT = 768
pub const CT_UNDERLINE_PATTERN_DASH_DOT_DOT = 1024
pub const CT_WRITING_DIRECTION_EMBEDDING = 0
pub const CT_WRITING_DIRECTION_OVERRIDE = 2
pub const ALL_TYPOGRAPHIC_FEATURES_TYPE = 0
pub const LIGATURES_TYPE = 1
pub const CURSIVE_CONNECTION_TYPE = 2
pub const LETTER_CASE_TYPE = 3
pub const VERTICAL_SUBSTITUTION_TYPE = 4
pub const LINGUISTIC_REARRANGEMENT_TYPE = 5
pub const NUMBER_SPACING_TYPE = 6
pub const SMART_SWASH_TYPE = 8
pub const DIACRITICS_TYPE = 9
pub const VERTICAL_POSITION_TYPE = 10
pub const FRACTIONS_TYPE = 11
pub const OVERLAPPING_CHARACTERS_TYPE = 13
pub const TYPOGRAPHIC_EXTRAS_TYPE = 14
pub const MATHEMATICAL_EXTRAS_TYPE = 15
pub const ORNAMENT_SETS_TYPE = 16
pub const CHARACTER_ALTERNATIVES_TYPE = 17
pub const DESIGN_COMPLEXITY_TYPE = 18
pub const STYLE_OPTIONS_TYPE = 19
pub const CHARACTER_SHAPE_TYPE = 20
pub const NUMBER_CASE_TYPE = 21
pub const TEXT_SPACING_TYPE = 22
pub const TRANSLITERATION_TYPE = 23
pub const ANNOTATION_TYPE = 24
pub const KANA_SPACING_TYPE = 25
pub const IDEOGRAPHIC_SPACING_TYPE = 26
pub const UNICODE_DECOMPOSITION_TYPE = 27
pub const RUBY_KANA_TYPE = 28
pub const CJK_SYMBOL_ALTERNATIVES_TYPE = 29
pub const IDEOGRAPHIC_ALTERNATIVES_TYPE = 30
pub const CJK_VERTICAL_ROMAN_PLACEMENT_TYPE = 31
pub const ITALIC_CJK_ROMAN_TYPE = 32
pub const CASE_SENSITIVE_LAYOUT_TYPE = 33
pub const ALTERNATE_KANA_TYPE = 34
pub const STYLISTIC_ALTERNATIVES_TYPE = 35
pub const CONTEXTUAL_ALTERNATES_TYPE = 36
pub const LOWER_CASE_TYPE = 37
pub const UPPER_CASE_TYPE = 38
pub const LANGUAGE_TAG_TYPE = 39
pub const CJK_ROMAN_SPACING_TYPE = 103
pub const LAST_FEATURE_TYPE = -1
pub const ALL_TYPE_FEATURES_ON_SELECTOR = 0
pub const ALL_TYPE_FEATURES_OFF_SELECTOR = 1
pub const REQUIRED_LIGATURES_ON_SELECTOR = 0
pub const REQUIRED_LIGATURES_OFF_SELECTOR = 1
pub const COMMON_LIGATURES_ON_SELECTOR = 2
pub const COMMON_LIGATURES_OFF_SELECTOR = 3
pub const RARE_LIGATURES_ON_SELECTOR = 4
pub const RARE_LIGATURES_OFF_SELECTOR = 5
pub const LOGOS_ON_SELECTOR = 6
pub const LOGOS_OFF_SELECTOR = 7
pub const REBUS_PICTURES_ON_SELECTOR = 8
pub const REBUS_PICTURES_OFF_SELECTOR = 9
pub const DIPHTHONG_LIGATURES_ON_SELECTOR = 10
pub const DIPHTHONG_LIGATURES_OFF_SELECTOR = 11
pub const SQUARED_LIGATURES_ON_SELECTOR = 12
pub const SQUARED_LIGATURES_OFF_SELECTOR = 13
pub const ABBREV_SQUARED_LIGATURES_ON_SELECTOR = 14
pub const ABBREV_SQUARED_LIGATURES_OFF_SELECTOR = 15
pub const SYMBOL_LIGATURES_ON_SELECTOR = 16
pub const SYMBOL_LIGATURES_OFF_SELECTOR = 17
pub const CONTEXTUAL_LIGATURES_ON_SELECTOR = 18
pub const CONTEXTUAL_LIGATURES_OFF_SELECTOR = 19
pub const HISTORICAL_LIGATURES_ON_SELECTOR = 20
pub const HISTORICAL_LIGATURES_OFF_SELECTOR = 21
pub const UNCONNECTED_SELECTOR = 0
pub const PARTIALLY_CONNECTED_SELECTOR = 1
pub const CURSIVE_SELECTOR = 2
pub const UPPER_AND_LOWER_CASE_SELECTOR = 0
pub const ALL_CAPS_SELECTOR = 1
pub const ALL_LOWER_CASE_SELECTOR = 2
pub const SMALL_CAPS_SELECTOR = 3
pub const INITIAL_CAPS_SELECTOR = 4
pub const INITIAL_CAPS_AND_SMALL_CAPS_SELECTOR = 5
pub const SUBSTITUTE_VERTICAL_FORMS_ON_SELECTOR = 0
pub const SUBSTITUTE_VERTICAL_FORMS_OFF_SELECTOR = 1
pub const LINGUISTIC_REARRANGEMENT_ON_SELECTOR = 0
pub const LINGUISTIC_REARRANGEMENT_OFF_SELECTOR = 1
pub const MONOSPACED_NUMBERS_SELECTOR = 0
pub const PROPORTIONAL_NUMBERS_SELECTOR = 1
pub const THIRD_WIDTH_NUMBERS_SELECTOR = 2
pub const QUARTER_WIDTH_NUMBERS_SELECTOR = 3
pub const WORD_INITIAL_SWASHES_ON_SELECTOR = 0
pub const WORD_INITIAL_SWASHES_OFF_SELECTOR = 1
pub const WORD_FINAL_SWASHES_ON_SELECTOR = 2
pub const WORD_FINAL_SWASHES_OFF_SELECTOR = 3
pub const LINE_INITIAL_SWASHES_ON_SELECTOR = 4
pub const LINE_INITIAL_SWASHES_OFF_SELECTOR = 5
pub const LINE_FINAL_SWASHES_ON_SELECTOR = 6
pub const LINE_FINAL_SWASHES_OFF_SELECTOR = 7
pub const NON_FINAL_SWASHES_ON_SELECTOR = 8
pub const NON_FINAL_SWASHES_OFF_SELECTOR = 9
pub const SHOW_DIACRITICS_SELECTOR = 0
pub const HIDE_DIACRITICS_SELECTOR = 1
pub const DECOMPOSE_DIACRITICS_SELECTOR = 2
pub const NORMAL_POSITION_SELECTOR = 0
pub const SUPERIORS_SELECTOR = 1
pub const INFERIORS_SELECTOR = 2
pub const ORDINALS_SELECTOR = 3
pub const SCIENTIFIC_INFERIORS_SELECTOR = 4
pub const NO_FRACTIONS_SELECTOR = 0
pub const VERTICAL_FRACTIONS_SELECTOR = 1
pub const DIAGONAL_FRACTIONS_SELECTOR = 2
pub const PREVENT_OVERLAP_ON_SELECTOR = 0
pub const PREVENT_OVERLAP_OFF_SELECTOR = 1
pub const HYPHENS_TO_EM_DASH_ON_SELECTOR = 0
pub const HYPHENS_TO_EM_DASH_OFF_SELECTOR = 1
pub const HYPHEN_TO_EN_DASH_ON_SELECTOR = 2
pub const HYPHEN_TO_EN_DASH_OFF_SELECTOR = 3
pub const SLASHED_ZERO_ON_SELECTOR = 4
pub const SLASHED_ZERO_OFF_SELECTOR = 5
pub const FORM_INTERROBANG_ON_SELECTOR = 6
pub const FORM_INTERROBANG_OFF_SELECTOR = 7
pub const SMART_QUOTES_ON_SELECTOR = 8
pub const SMART_QUOTES_OFF_SELECTOR = 9
pub const PERIODS_TO_ELLIPSIS_ON_SELECTOR = 10
pub const PERIODS_TO_ELLIPSIS_OFF_SELECTOR = 11
pub const HYPHEN_TO_MINUS_ON_SELECTOR = 0
pub const HYPHEN_TO_MINUS_OFF_SELECTOR = 1
pub const ASTERISK_TO_MULTIPLY_ON_SELECTOR = 2
pub const ASTERISK_TO_MULTIPLY_OFF_SELECTOR = 3
pub const SLASH_TO_DIVIDE_ON_SELECTOR = 4
pub const SLASH_TO_DIVIDE_OFF_SELECTOR = 5
pub const INEQUALITY_LIGATURES_ON_SELECTOR = 6
pub const INEQUALITY_LIGATURES_OFF_SELECTOR = 7
pub const EXPONENTS_ON_SELECTOR = 8
pub const EXPONENTS_OFF_SELECTOR = 9
pub const MATHEMATICAL_GREEK_ON_SELECTOR = 10
pub const MATHEMATICAL_GREEK_OFF_SELECTOR = 11
pub const NO_ORNAMENTS_SELECTOR = 0
pub const DINGBATS_SELECTOR = 1
pub const PI_CHARACTERS_SELECTOR = 2
pub const FLEURONS_SELECTOR = 3
pub const DECORATIVE_BORDERS_SELECTOR = 4
pub const INTERNATIONAL_SYMBOLS_SELECTOR = 5
pub const MATH_SYMBOLS_SELECTOR = 6
pub const NO_ALTERNATES_SELECTOR = 0
pub const DESIGN_LEVEL1_SELECTOR = 0
pub const DESIGN_LEVEL2_SELECTOR = 1
pub const DESIGN_LEVEL3_SELECTOR = 2
pub const DESIGN_LEVEL4_SELECTOR = 3
pub const DESIGN_LEVEL5_SELECTOR = 4
pub const NO_STYLE_OPTIONS_SELECTOR = 0
pub const DISPLAY_TEXT_SELECTOR = 1
pub const ENGRAVED_TEXT_SELECTOR = 2
pub const ILLUMINATED_CAPS_SELECTOR = 3
pub const TITLING_CAPS_SELECTOR = 4
pub const TALL_CAPS_SELECTOR = 5
pub const TRADITIONAL_CHARACTERS_SELECTOR = 0
pub const SIMPLIFIED_CHARACTERS_SELECTOR = 1
pub const JIS1978_CHARACTERS_SELECTOR = 2
pub const JIS1983_CHARACTERS_SELECTOR = 3
pub const JIS1990_CHARACTERS_SELECTOR = 4
pub const TRADITIONAL_ALT_ONE_SELECTOR = 5
pub const TRADITIONAL_ALT_TWO_SELECTOR = 6
pub const TRADITIONAL_ALT_THREE_SELECTOR = 7
pub const TRADITIONAL_ALT_FOUR_SELECTOR = 8
pub const TRADITIONAL_ALT_FIVE_SELECTOR = 9
pub const EXPERT_CHARACTERS_SELECTOR = 10
pub const JIS2004_CHARACTERS_SELECTOR = 11
pub const HOJO_CHARACTERS_SELECTOR = 12
pub const NLC_CHARACTERS_SELECTOR = 13
pub const TRADITIONAL_NAMES_CHARACTERS_SELECTOR = 14
pub const LOWER_CASE_NUMBERS_SELECTOR = 0
pub const UPPER_CASE_NUMBERS_SELECTOR = 1
pub const PROPORTIONAL_TEXT_SELECTOR = 0
pub const MONOSPACED_TEXT_SELECTOR = 1
pub const HALF_WIDTH_TEXT_SELECTOR = 2
pub const THIRD_WIDTH_TEXT_SELECTOR = 3
pub const QUARTER_WIDTH_TEXT_SELECTOR = 4
pub const ALT_PROPORTIONAL_TEXT_SELECTOR = 5
pub const ALT_HALF_WIDTH_TEXT_SELECTOR = 6
pub const NO_TRANSLITERATION_SELECTOR = 0
pub const HANJA_TO_HANGUL_SELECTOR = 1
pub const HIRAGANA_TO_KATAKANA_SELECTOR = 2
pub const KATAKANA_TO_HIRAGANA_SELECTOR = 3
pub const KANA_TO_ROMANIZATION_SELECTOR = 4
pub const ROMANIZATION_TO_HIRAGANA_SELECTOR = 5
pub const ROMANIZATION_TO_KATAKANA_SELECTOR = 6
pub const HANJA_TO_HANGUL_ALT_ONE_SELECTOR = 7
pub const HANJA_TO_HANGUL_ALT_TWO_SELECTOR = 8
pub const HANJA_TO_HANGUL_ALT_THREE_SELECTOR = 9
pub const NO_ANNOTATION_SELECTOR = 0
pub const BOX_ANNOTATION_SELECTOR = 1
pub const ROUNDED_BOX_ANNOTATION_SELECTOR = 2
pub const CIRCLE_ANNOTATION_SELECTOR = 3
pub const INVERTED_CIRCLE_ANNOTATION_SELECTOR = 4
pub const PARENTHESIS_ANNOTATION_SELECTOR = 5
pub const PERIOD_ANNOTATION_SELECTOR = 6
pub const ROMAN_NUMERAL_ANNOTATION_SELECTOR = 7
pub const DIAMOND_ANNOTATION_SELECTOR = 8
pub const INVERTED_BOX_ANNOTATION_SELECTOR = 9
pub const INVERTED_ROUNDED_BOX_ANNOTATION_SELECTOR = 10
pub const FULL_WIDTH_KANA_SELECTOR = 0
pub const PROPORTIONAL_KANA_SELECTOR = 1
pub const FULL_WIDTH_IDEOGRAPHS_SELECTOR = 0
pub const PROPORTIONAL_IDEOGRAPHS_SELECTOR = 1
pub const HALF_WIDTH_IDEOGRAPHS_SELECTOR = 2
pub const CANONICAL_COMPOSITION_ON_SELECTOR = 0
pub const CANONICAL_COMPOSITION_OFF_SELECTOR = 1
pub const COMPATIBILITY_COMPOSITION_ON_SELECTOR = 2
pub const COMPATIBILITY_COMPOSITION_OFF_SELECTOR = 3
pub const TRANSCODING_COMPOSITION_ON_SELECTOR = 4
pub const TRANSCODING_COMPOSITION_OFF_SELECTOR = 5
pub const NO_RUBY_KANA_SELECTOR = 0
pub const RUBY_KANA_SELECTOR = 1
pub const RUBY_KANA_ON_SELECTOR = 2
pub const RUBY_KANA_OFF_SELECTOR = 3
pub const NO_CJK_SYMBOL_ALTERNATIVES_SELECTOR = 0
pub const CJK_SYMBOL_ALT_ONE_SELECTOR = 1
pub const CJK_SYMBOL_ALT_TWO_SELECTOR = 2
pub const CJK_SYMBOL_ALT_THREE_SELECTOR = 3
pub const CJK_SYMBOL_ALT_FOUR_SELECTOR = 4
pub const CJK_SYMBOL_ALT_FIVE_SELECTOR = 5
pub const NO_IDEOGRAPHIC_ALTERNATIVES_SELECTOR = 0
pub const IDEOGRAPHIC_ALT_ONE_SELECTOR = 1
pub const IDEOGRAPHIC_ALT_TWO_SELECTOR = 2
pub const IDEOGRAPHIC_ALT_THREE_SELECTOR = 3
pub const IDEOGRAPHIC_ALT_FOUR_SELECTOR = 4
pub const IDEOGRAPHIC_ALT_FIVE_SELECTOR = 5
pub const CJK_VERTICAL_ROMAN_CENTERED_SELECTOR = 0
pub const CJK_VERTICAL_ROMAN_H_BASELINE_SELECTOR = 1
pub const NO_CJK_ITALIC_ROMAN_SELECTOR = 0
pub const CJK_ITALIC_ROMAN_SELECTOR = 1
pub const CJK_ITALIC_ROMAN_ON_SELECTOR = 2
pub const CJK_ITALIC_ROMAN_OFF_SELECTOR = 3
pub const CASE_SENSITIVE_LAYOUT_ON_SELECTOR = 0
pub const CASE_SENSITIVE_LAYOUT_OFF_SELECTOR = 1
pub const CASE_SENSITIVE_SPACING_ON_SELECTOR = 2
pub const CASE_SENSITIVE_SPACING_OFF_SELECTOR = 3
pub const ALTERNATE_HORIZ_KANA_ON_SELECTOR = 0
pub const ALTERNATE_HORIZ_KANA_OFF_SELECTOR = 1
pub const ALTERNATE_VERT_KANA_ON_SELECTOR = 2
pub const ALTERNATE_VERT_KANA_OFF_SELECTOR = 3
pub const NO_STYLISTIC_ALTERNATES_SELECTOR = 0
pub const STYLISTIC_ALT_ONE_ON_SELECTOR = 2
pub const STYLISTIC_ALT_ONE_OFF_SELECTOR = 3
pub const STYLISTIC_ALT_TWO_ON_SELECTOR = 4
pub const STYLISTIC_ALT_TWO_OFF_SELECTOR = 5
pub const STYLISTIC_ALT_THREE_ON_SELECTOR = 6
pub const STYLISTIC_ALT_THREE_OFF_SELECTOR = 7
pub const STYLISTIC_ALT_FOUR_ON_SELECTOR = 8
pub const STYLISTIC_ALT_FOUR_OFF_SELECTOR = 9
pub const STYLISTIC_ALT_FIVE_ON_SELECTOR = 10
pub const STYLISTIC_ALT_FIVE_OFF_SELECTOR = 11
pub const STYLISTIC_ALT_SIX_ON_SELECTOR = 12
pub const STYLISTIC_ALT_SIX_OFF_SELECTOR = 13
pub const STYLISTIC_ALT_SEVEN_ON_SELECTOR = 14
pub const STYLISTIC_ALT_SEVEN_OFF_SELECTOR = 15
pub const STYLISTIC_ALT_EIGHT_ON_SELECTOR = 16
pub const STYLISTIC_ALT_EIGHT_OFF_SELECTOR = 17
pub const STYLISTIC_ALT_NINE_ON_SELECTOR = 18
pub const STYLISTIC_ALT_NINE_OFF_SELECTOR = 19
pub const STYLISTIC_ALT_TEN_ON_SELECTOR = 20
pub const STYLISTIC_ALT_TEN_OFF_SELECTOR = 21
pub const STYLISTIC_ALT_ELEVEN_ON_SELECTOR = 22
pub const STYLISTIC_ALT_ELEVEN_OFF_SELECTOR = 23
pub const STYLISTIC_ALT_TWELVE_ON_SELECTOR = 24
pub const STYLISTIC_ALT_TWELVE_OFF_SELECTOR = 25
pub const STYLISTIC_ALT_THIRTEEN_ON_SELECTOR = 26
pub const STYLISTIC_ALT_THIRTEEN_OFF_SELECTOR = 27
pub const STYLISTIC_ALT_FOURTEEN_ON_SELECTOR = 28
pub const STYLISTIC_ALT_FOURTEEN_OFF_SELECTOR = 29
pub const STYLISTIC_ALT_FIFTEEN_ON_SELECTOR = 30
pub const STYLISTIC_ALT_FIFTEEN_OFF_SELECTOR = 31
pub const STYLISTIC_ALT_SIXTEEN_ON_SELECTOR = 32
pub const STYLISTIC_ALT_SIXTEEN_OFF_SELECTOR = 33
pub const STYLISTIC_ALT_SEVENTEEN_ON_SELECTOR = 34
pub const STYLISTIC_ALT_SEVENTEEN_OFF_SELECTOR = 35
pub const STYLISTIC_ALT_EIGHTEEN_ON_SELECTOR = 36
pub const STYLISTIC_ALT_EIGHTEEN_OFF_SELECTOR = 37
pub const STYLISTIC_ALT_NINETEEN_ON_SELECTOR = 38
pub const STYLISTIC_ALT_NINETEEN_OFF_SELECTOR = 39
pub const STYLISTIC_ALT_TWENTY_ON_SELECTOR = 40
pub const STYLISTIC_ALT_TWENTY_OFF_SELECTOR = 41
pub const CONTEXTUAL_ALTERNATES_ON_SELECTOR = 0
pub const CONTEXTUAL_ALTERNATES_OFF_SELECTOR = 1
pub const SWASH_ALTERNATES_ON_SELECTOR = 2
pub const SWASH_ALTERNATES_OFF_SELECTOR = 3
pub const CONTEXTUAL_SWASH_ALTERNATES_ON_SELECTOR = 4
pub const CONTEXTUAL_SWASH_ALTERNATES_OFF_SELECTOR = 5
pub const DEFAULT_LOWER_CASE_SELECTOR = 0
pub const LOWER_CASE_SMALL_CAPS_SELECTOR = 1
pub const LOWER_CASE_PETITE_CAPS_SELECTOR = 2
pub const DEFAULT_UPPER_CASE_SELECTOR = 0
pub const UPPER_CASE_SMALL_CAPS_SELECTOR = 1
pub const UPPER_CASE_PETITE_CAPS_SELECTOR = 2
pub const HALF_WIDTH_CJK_ROMAN_SELECTOR = 0
pub const PROPORTIONAL_CJK_ROMAN_SELECTOR = 1
pub const DEFAULT_CJK_ROMAN_SELECTOR = 2
pub const FULL_WIDTH_CJK_ROMAN_SELECTOR = 3
pub const SFNT_LOOKUP_SIMPLE_ARRAY = 0
pub const SFNT_LOOKUP_SEGMENT_SINGLE = 2
pub const SFNT_LOOKUP_SEGMENT_ARRAY = 4
pub const SFNT_LOOKUP_SINGLE_TABLE = 6
pub const SFNT_LOOKUP_TRIMMED_ARRAY = 8
pub const SFNT_LOOKUP_VECTOR = 10
pub const ST_CLASS_END_OF_TEXT = 0
pub const ST_CLASS_OUT_OF_BOUNDS = 1
pub const ST_CLASS_DELETED_GLYPH = 2
pub const ST_CLASS_END_OF_LINE = 3
pub const ST_SET_MARK = 32768
pub const ST_NO_ADVANCE = 16384
pub const ST_MARK_END = 8192
pub const ST_LIG_ACTION_MASK = 16383
pub const ST_REARR_VERB_MASK = 15
pub const STX_HAS_LIG_ACTION = 8192
pub const STK_CROSS_STREAM_RESET = 8192
pub const LCAR_TAG = 1818452338
pub const LCAR_CURRENT_VERSION = 65536
pub const LCAR_LINEAR_FORMAT = 0
pub const LCAR_CTL_POINT_FORMAT = 1
pub const JUST_TAG = 1786082164
pub const JUST_CURRENT_VERSION = 65536
pub const JUST_STANDARD_FORMAT = 0
pub const JUS_TNO_GLYPHCODE = 65535
pub const JUS_TPC_DECOMPOSITION_ACTION = 0
pub const JUS_TPC_UNCONDITIONAL_ADD_ACTION = 1
pub const JUS_TPC_CONDITIONAL_ADD_ACTION = 2
pub const JUS_TPC_GLYPH_STRETCH_ACTION = 3
pub const JUS_TPC_DUCTILITY_ACTION = 4
pub const JUS_TPC_GLYPH_REPEAT_ADD_ACTION = 5
pub const JUST_KASHIDA_PRIORITY = 0
pub const JUST_SPACE_PRIORITY = 1
pub const JUST_LETTER_PRIORITY = 2
pub const JUST_NULL_PRIORITY = 3
pub const JUST_PRIORITY_COUNT = 4
pub const JUST_OVERRIDE_PRIORITY = 32768
pub const JUST_OVERRIDE_LIMITS = 16384
pub const JUST_OVERRIDE_UNLIMITED = 8192
pub const JUST_UNLIMITED = 4096
pub const JUST_PRIORITY_MASK = 3
pub const OPBD_TAG = 1869636196
pub const OPBD_CURRENT_VERSION = 65536
pub const OPBD_DISTANCE_FORMAT = 0
pub const OPBD_CONTROL_POINT_FORMAT = 1
pub const MORT_TAG = 1836020340
pub const MORT_CURRENT_VERSION = 65536
pub const MORT_COVER_VERTICAL = 32768
pub const MORT_COVER_DESCENDING = 16384
pub const MORT_COVER_IGNORE_VERTICAL = 8192
pub const MORT_COVER_TYPE_MASK = 15
pub const MORT_REARRANGEMENT_TYPE = 0
pub const MORT_CONTEXTUAL_TYPE = 1
pub const MORT_LIGATURE_TYPE = 2
pub const MORT_SWASH_TYPE = 4
pub const MORT_INSERTION_TYPE = 5
pub const MORT_LIG_LAST_ACTION = -2147483648
pub const MORT_LIG_STORE_LIGATURE = 1073741824
pub const MORT_LIG_FORM_OFFSET_MASK = 1073741823
pub const MORT_LIG_FORM_OFFSET_SHIFT = 2
pub const MOR_TRA_NO_ACTION = 0
pub const MOR_TRAX_A = 1
pub const MOR_TRA_DX = 2
pub const MOR_TRA_DX_A = 3
pub const MOR_TRAX_AB = 4
pub const MOR_TRAX_BA = 5
pub const MOR_TRA_C_DX = 6
pub const MOR_TRA_D_CX = 7
pub const MOR_TRA_C_DX_A = 8
pub const MOR_TRA_D_CX_A = 9
pub const MOR_TRA_DX_AB = 10
pub const MOR_TRA_DX_BA = 11
pub const MOR_TRA_C_DX_AB = 12
pub const MOR_TRA_C_DX_BA = 13
pub const MOR_TRA_D_CX_AB = 14
pub const MOR_TRA_D_CX_BA = 15
pub const MORT_DO_INSERTIONS_BEFORE = 128
pub const MORTIS_SPLIT_VOWEL_PIECE = 64
pub const MORT_INSERTIONS_COUNT_MASK = 63
pub const MORT_CURR_INSERT_KASHIDA_LIKE = 8192
pub const MORT_MARK_INSERT_KASHIDA_LIKE = 4096
pub const MORT_CURR_INSERT_BEFORE = 2048
pub const MORT_MARK_INSERT_BEFORE = 1024
pub const MORT_MARK_JUST_TABLE_COUNT_MASK = 16256
pub const MORT_MARK_JUST_TABLE_COUNT_SHIFT = 7
pub const MORT_CURR_JUST_TABLE_COUNT_MASK = 127
pub const MORT_CURR_JUST_TABLE_COUNT_SHIFT = 0
pub const MORT_CURR_INSERT_COUNT_MASK = 992
pub const MORT_CURR_INSERT_COUNT_SHIFT = 5
pub const MORT_MARK_INSERT_COUNT_MASK = 31
pub const MORT_MARK_INSERT_COUNT_SHIFT = 0
pub const MORX_TAG = 1836020344
pub const MORX_CURRENT_VERSION = 131072
pub const MORX_COVER_VERTICAL = -2147483648
pub const MORX_COVER_DESCENDING = 1073741824
pub const MORX_COVER_IGNORE_VERTICAL = 536870912
pub const MORX_COVER_LOGICAL_ORDER = 268435456
pub const MORX_COVER_TYPE_MASK = 255
pub const PROP_TAG = 1886547824
pub const PROP_CURRENT_VERSION = 196608
pub const PROP_PAIR_OFFSET_SHIFT = 8
pub const PROP_PAIR_OFFSET_SIGN = 7
pub const PROPIS_FLOATER_MASK = 32768
pub const PROP_CAN_HANG_LT_MASK = 16384
pub const PROP_CAN_HANG_RB_MASK = 8192
pub const PROP_USE_RL_PAIR_MASK = 4096
pub const PROP_PAIR_OFFSET_MASK = 3840
pub const PROP_RIGHT_CONNECT_MASK = 128
pub const PROP_ZERO_RESERVED = 96
pub const PROP_DIRECTION_MASK = 31
pub const PROPL_DIRECTION_CLASS = 0
pub const PROPR_DIRECTION_CLASS = 1
pub const PROPAL_DIRECTION_CLASS = 2
pub const PROPEN_DIRECTION_CLASS = 3
pub const PROPES_DIRECTION_CLASS = 4
pub const PROPET_DIRECTION_CLASS = 5
pub const PROPAN_DIRECTION_CLASS = 6
pub const PROPCS_DIRECTION_CLASS = 7
pub const PROPPS_DIRECTION_CLASS = 8
pub const PROPS_DIRECTION_CLASS = 9
pub const PROPWS_DIRECTION_CLASS = 10
pub const PROPON_DIRECTION_CLASS = 11
pub const PROPSEN_DIRECTION_CLASS = 12
pub const PROPLRE_DIRECTION_CLASS = 13
pub const PROPLRO_DIRECTION_CLASS = 14
pub const PROPRLE_DIRECTION_CLASS = 15
pub const PROPRLO_DIRECTION_CLASS = 16
pub const PROPPDF_DIRECTION_CLASS = 17
pub const PROPNSM_DIRECTION_CLASS = 18
pub const PROPBN_DIRECTION_CLASS = 19
pub const PROP_NUM_DIRECTION_CLASSES = 20
pub const TRAK_TAG = 1953653099
pub const TRAK_CURRENT_VERSION = 65536
pub const TRAK_UNIFORM_FORMAT = 0
pub const KERN_TAG = 1801810542
pub const KERN_CURRENT_VERSION = 65536
pub const KERN_VERTICAL = 32768
pub const KERN_RESET_CROSS_STREAM = 32768
pub const KERN_CROSS_STREAM = 16384
pub const KERN_VARIATION = 8192
pub const KERN_UNUSED_BITS = 7936
pub const KERN_FORMAT_MASK = 255
pub const KERN_ORDERED_LIST = 0
pub const KERN_STATE_TABLE = 1
pub const KERN_SIMPLE_ARRAY = 2
pub const KERN_INDEX_ARRAY = 3
pub const KERN_LINE_START = 1
pub const KERN_LINE_END_KERNING = 2
pub const KERN_NO_CROSS_KERNING = 4
pub const KERN_NOTES_REQUESTED = 8
pub const KERN_NO_STAKE_NOTE = 1
pub const KERN_CROSS_STREAM_RESET_NOTE = 2
pub const KERN_NOT_APPLIED = 1
pub const KERX_TAG = 1801810552
pub const KERX_CURRENT_VERSION = 131072
pub const KERX_VERTICAL = -2147483648
pub const KERX_RESET_CROSS_STREAM = 32768
pub const KERX_CROSS_STREAM = 1073741824
pub const KERX_VARIATION = 536870912
pub const KERX_DESCENDING = 268435456
pub const KERX_UNUSED_BITS = 268435200
pub const KERX_FORMAT_MASK = 255
pub const KERX_ORDERED_LIST = 0
pub const KERX_STATE_TABLE = 1
pub const KERX_SIMPLE_ARRAY = 2
pub const KERX_CONTROL_POINT = 4
pub const KERX_INDEX_ARRAY = 6
pub const KERX_LINE_START = 1
pub const KERX_LINE_END_KERNING = 2
pub const KERX_NO_CROSS_KERNING = 4
pub const KERX_NOTES_REQUESTED = 8
pub const KERX_NO_STAKE_NOTE = 1
pub const KERX_CROSS_STREAM_RESET_NOTE = 2
pub const KERX_NOT_APPLIED = 1
pub const KERX_ACTION_TYPE_MASK = 3221225472
pub const KERX_ACTION_TYPE_CONTROL_POINTS = 0
pub const KERX_ACTION_TYPE_ANCHOR_POINTS = 1073741824
pub const KERX_ACTION_TYPE_COORDINATES = 2147483648
pub const KERX_UNUSED_FLAGS = 1056964608
pub const KERX_ACTION_OFFSET_MASK = 16777215
pub const KERX_VALUES_ARE_LONG = 1
pub const BSLN_TAG = 1651731566
pub const BSLN_CURRENT_VERSION = 65536
pub const BSLN_DISTANCE_FORMAT_NO_MAP = 0
pub const BSLN_DISTANCE_FORMAT_WITH_MAP = 1
pub const BSLN_CONTROL_POINT_FORMAT_NO_MAP = 2
pub const BSLN_CONTROL_POINT_FORMAT_WITH_MAP = 3
pub const BSLN_ROMAN_BASELINE = 0
pub const BSLN_IDEOGRAPHIC_CENTER_BASELINE = 1
pub const BSLN_IDEOGRAPHIC_LOW_BASELINE = 2
pub const BSLN_HANGING_BASELINE = 3
pub const BSLN_MATH_BASELINE = 4
pub const BSLN_IDEOGRAPHIC_HIGH_BASELINE = 5
pub const BSLN_LAST_BASELINE = 31
pub const BSLN_NUM_BASELINE_CLASSES = 32
pub const BSLN_NO_BASELINE = 255
pub const BSLN_NO_BASELINE_OVERRIDE = 255
pub const ANKR_CURRENT_VERSION = 0
pub const LTAG_CURRENT_VERSION = 1
pub const SIZEOF_SFNT_DIRECTORY = 12
pub const CMAP_FONT_TABLE_TAG = 1668112752
pub const FONT_UNICODE_PLATFORM = 0
pub const FONT_MACINTOSH_PLATFORM = 1
pub const FONT_RESERVED_PLATFORM = 2
pub const FONT_MICROSOFT_PLATFORM = 3
pub const FONT_CUSTOM_PLATFORM = 4
pub const FONT_UNICODE_DEFAULT_SEMANTICS = 0
pub const FONT_UNICODE_V1_1_SEMANTICS = 1
pub const FONT_ISO10646_1993_SEMANTICS = 2
pub const FONT_UNICODE_V2_0_BMP_ONLY_SEMANTICS = 3
pub const FONT_UNICODE_V2_0_FULL_COVERAGE_SEMANTICS = 4
pub const FONT_UNICODE_V4_0_VARIATION_SEQUENCE_SEMANTICS = 5
pub const FONT_UNICODE_FULL_REPERTOIRE = 6
pub const FONT_ROMAN_SCRIPT = 0
pub const FONT_JAPANESE_SCRIPT = 1
pub const FONT_TRADITIONAL_CHINESE_SCRIPT = 2
pub const FONT_CHINESE_SCRIPT = 2
pub const FONT_KOREAN_SCRIPT = 3
pub const FONT_ARABIC_SCRIPT = 4
pub const FONT_HEBREW_SCRIPT = 5
pub const FONT_GREEK_SCRIPT = 6
pub const FONT_CYRILLIC_SCRIPT = 7
pub const FONT_RUSSIAN = 7
pub const FONT_R_SYMBOL_SCRIPT = 8
pub const FONT_DEVANAGARI_SCRIPT = 9
pub const FONT_GURMUKHI_SCRIPT = 10
pub const FONT_GUJARATI_SCRIPT = 11
pub const FONT_ORIYA_SCRIPT = 12
pub const FONT_BENGALI_SCRIPT = 13
pub const FONT_TAMIL_SCRIPT = 14
pub const FONT_TELUGU_SCRIPT = 15
pub const FONT_KANNADA_SCRIPT = 16
pub const FONT_MALAYALAM_SCRIPT = 17
pub const FONT_SINHALESE_SCRIPT = 18
pub const FONT_BURMESE_SCRIPT = 19
pub const FONT_KHMER_SCRIPT = 20
pub const FONT_THAI_SCRIPT = 21
pub const FONT_LAOTIAN_SCRIPT = 22
pub const FONT_GEORGIAN_SCRIPT = 23
pub const FONT_ARMENIAN_SCRIPT = 24
pub const FONT_SIMPLE_CHINESE_SCRIPT = 25
pub const FONT_TIBETAN_SCRIPT = 26
pub const FONT_MONGOLIAN_SCRIPT = 27
pub const FONT_GEEZ_SCRIPT = 28
pub const FONT_ETHIOPIC_SCRIPT = 28
pub const FONT_AMHARIC_SCRIPT = 28
pub const FONT_SLAVIC_SCRIPT = 29
pub const FONT_EAST_EUROPEAN_ROMAN_SCRIPT = 29
pub const FONT_VIETNAMESE_SCRIPT = 30
pub const FONT_EXTENDED_ARABIC_SCRIPT = 31
pub const FONT_SINDHI_SCRIPT = 31
pub const FONT_UNINTERPRETED_SCRIPT = 32
pub const FONT_MICROSOFT_SYMBOL_SCRIPT = 0
pub const FONT_MICROSOFT_STANDARD_SCRIPT = 1
pub const FONT_MICROSOFT_UCS4_SCRIPT = 10
pub const FONT_CUSTOM8_BIT_SCRIPT = 0
pub const FONT_CUSTOM816_BIT_SCRIPT = 1
pub const FONT_CUSTOM16_BIT_SCRIPT = 2
pub const FONT_ENGLISH_LANGUAGE = 0
pub const FONT_FRENCH_LANGUAGE = 1
pub const FONT_GERMAN_LANGUAGE = 2
pub const FONT_ITALIAN_LANGUAGE = 3
pub const FONT_DUTCH_LANGUAGE = 4
pub const FONT_SWEDISH_LANGUAGE = 5
pub const FONT_SPANISH_LANGUAGE = 6
pub const FONT_DANISH_LANGUAGE = 7
pub const FONT_PORTUGUESE_LANGUAGE = 8
pub const FONT_NORWEGIAN_LANGUAGE = 9
pub const FONT_HEBREW_LANGUAGE = 10
pub const FONT_JAPANESE_LANGUAGE = 11
pub const FONT_ARABIC_LANGUAGE = 12
pub const FONT_FINNISH_LANGUAGE = 13
pub const FONT_GREEK_LANGUAGE = 14
pub const FONT_ICELANDIC_LANGUAGE = 15
pub const FONT_MALTESE_LANGUAGE = 16
pub const FONT_TURKISH_LANGUAGE = 17
pub const FONT_CROATIAN_LANGUAGE = 18
pub const FONT_TRAD_CHINESE_LANGUAGE = 19
pub const FONT_URDU_LANGUAGE = 20
pub const FONT_HINDI_LANGUAGE = 21
pub const FONT_THAI_LANGUAGE = 22
pub const FONT_KOREAN_LANGUAGE = 23
pub const FONT_LITHUANIAN_LANGUAGE = 24
pub const FONT_POLISH_LANGUAGE = 25
pub const FONT_HUNGARIAN_LANGUAGE = 26
pub const FONT_ESTONIAN_LANGUAGE = 27
pub const FONT_LETTISH_LANGUAGE = 28
pub const FONT_LATVIAN_LANGUAGE = 28
pub const FONT_SAAMISK_LANGUAGE = 29
pub const FONT_LAPPISH_LANGUAGE = 29
pub const FONT_FAEROESE_LANGUAGE = 30
pub const FONT_FARSI_LANGUAGE = 31
pub const FONT_PERSIAN_LANGUAGE = 31
pub const FONT_RUSSIAN_LANGUAGE = 32
pub const FONT_SIMP_CHINESE_LANGUAGE = 33
pub const FONT_FLEMISH_LANGUAGE = 34
pub const FONT_IRISH_LANGUAGE = 35
pub const FONT_ALBANIAN_LANGUAGE = 36
pub const FONT_ROMANIAN_LANGUAGE = 37
pub const FONT_CZECH_LANGUAGE = 38
pub const FONT_SLOVAK_LANGUAGE = 39
pub const FONT_SLOVENIAN_LANGUAGE = 40
pub const FONT_YIDDISH_LANGUAGE = 41
pub const FONT_SERBIAN_LANGUAGE = 42
pub const FONT_MACEDONIAN_LANGUAGE = 43
pub const FONT_BULGARIAN_LANGUAGE = 44
pub const FONT_UKRAINIAN_LANGUAGE = 45
pub const FONT_BYELORUSSIAN_LANGUAGE = 46
pub const FONT_UZBEK_LANGUAGE = 47
pub const FONT_KAZAKH_LANGUAGE = 48
pub const FONT_AZERBAIJANI_LANGUAGE = 49
pub const FONT_AZERBAIJAN_AR_LANGUAGE = 50
pub const FONT_ARMENIAN_LANGUAGE = 51
pub const FONT_GEORGIAN_LANGUAGE = 52
pub const FONT_MOLDAVIAN_LANGUAGE = 53
pub const FONT_KIRGHIZ_LANGUAGE = 54
pub const FONT_TAJIKI_LANGUAGE = 55
pub const FONT_TURKMEN_LANGUAGE = 56
pub const FONT_MONGOLIAN_LANGUAGE = 57
pub const FONT_MONGOLIAN_CYR_LANGUAGE = 58
pub const FONT_PASHTO_LANGUAGE = 59
pub const FONT_KURDISH_LANGUAGE = 60
pub const FONT_KASHMIRI_LANGUAGE = 61
pub const FONT_SINDHI_LANGUAGE = 62
pub const FONT_TIBETAN_LANGUAGE = 63
pub const FONT_NEPALI_LANGUAGE = 64
pub const FONT_SANSKRIT_LANGUAGE = 65
pub const FONT_MARATHI_LANGUAGE = 66
pub const FONT_BENGALI_LANGUAGE = 67
pub const FONT_ASSAMESE_LANGUAGE = 68
pub const FONT_GUJARATI_LANGUAGE = 69
pub const FONT_PUNJABI_LANGUAGE = 70
pub const FONT_ORIYA_LANGUAGE = 71
pub const FONT_MALAYALAM_LANGUAGE = 72
pub const FONT_KANNADA_LANGUAGE = 73
pub const FONT_TAMIL_LANGUAGE = 74
pub const FONT_TELUGU_LANGUAGE = 75
pub const FONT_SINHALESE_LANGUAGE = 76
pub const FONT_BURMESE_LANGUAGE = 77
pub const FONT_KHMER_LANGUAGE = 78
pub const FONT_LAO_LANGUAGE = 79
pub const FONT_VIETNAMESE_LANGUAGE = 80
pub const FONT_INDONESIAN_LANGUAGE = 81
pub const FONT_TAGALOG_LANGUAGE = 82
pub const FONT_MALAY_ROMAN_LANGUAGE = 83
pub const FONT_MALAY_ARABIC_LANGUAGE = 84
pub const FONT_AMHARIC_LANGUAGE = 85
pub const FONT_TIGRINYA_LANGUAGE = 86
pub const FONT_GALLA_LANGUAGE = 87
pub const FONT_OROMO_LANGUAGE = 87
pub const FONT_SOMALI_LANGUAGE = 88
pub const FONT_SWAHILI_LANGUAGE = 89
pub const FONT_RUANDA_LANGUAGE = 90
pub const FONT_RUNDI_LANGUAGE = 91
pub const FONT_CHEWA_LANGUAGE = 92
pub const FONT_MALAGASY_LANGUAGE = 93
pub const FONT_ESPERANTO_LANGUAGE = 94
pub const FONT_WELSH_LANGUAGE = 128
pub const FONT_BASQUE_LANGUAGE = 129
pub const FONT_CATALAN_LANGUAGE = 130
pub const FONT_LATIN_LANGUAGE = 131
pub const FONT_QUECHUA_LANGUAGE = 132
pub const FONT_GUARANI_LANGUAGE = 133
pub const FONT_AYMARA_LANGUAGE = 134
pub const FONT_TATAR_LANGUAGE = 135
pub const FONT_UIGHUR_LANGUAGE = 136
pub const FONT_DZONGKHA_LANGUAGE = 137
pub const FONT_JAVANESE_ROM_LANGUAGE = 138
pub const FONT_SUNDANESE_ROM_LANGUAGE = 139
pub const FONT_NO_PLATFORM_CODE = 4294967295
pub const FONT_NO_SCRIPT_CODE = 4294967295
pub const FONT_NO_LANGUAGE_CODE = 4294967295
pub const SIZEOF_SFNT_C_MAP_SUB_HEADER = 6
pub const SIZEOF_SFNT_C_MAP_EXTENDED_SUB_HEADER = 12
pub const SIZEOF_SFNT_C_MAP_ENCODING = 8
pub const SIZEOF_SFNT_C_MAP_HEADER = 4
pub const NAME_FONT_TABLE_TAG = 1851878757
pub const FONT_COPYRIGHT_NAME = 0
pub const FONT_FAMILY_NAME = 1
pub const FONT_STYLE_NAME = 2
pub const FONT_UNIQUE_NAME = 3
pub const FONT_FULL_NAME = 4
pub const FONT_VERSION_NAME = 5
pub const FONT_POSTSCRIPT_NAME = 6
pub const FONT_TRADEMARK_NAME = 7
pub const FONT_MANUFACTURER_NAME = 8
pub const FONT_DESIGNER_NAME = 9
pub const FONT_DESCRIPTION_NAME = 10
pub const FONT_VENDOR_URL_NAME = 11
pub const FONT_DESIGNER_URL_NAME = 12
pub const FONT_LICENSE_DESCRIPTION_NAME = 13
pub const FONT_LICENSE_INFO_URL_NAME = 14
pub const FONT_PREFERRED_FAMILY_NAME = 16
pub const FONT_PREFERRED_SUBFAMILY_NAME = 17
pub const FONT_MAC_COMPATIBLE_FULL_NAME = 18
pub const FONT_SAMPLE_TEXT_NAME = 19
pub const FONT_POST_SCRIPT_CID_NAME = 20
pub const FONT_LAST_RESERVED_NAME = 255
pub const FONT_NO_NAME_CODE = 4294967295
pub const SIZEOF_SFNT_NAME_RECORD = 12
pub const SIZEOF_SFNT_NAME_HEADER = 6
pub const VARIATION_FONT_TABLE_TAG = 1719034226
pub const SIZEOF_SFNT_VARIATION_AXIS = 20
pub const SIZEOF_SFNT_INSTANCE = 4
pub const SIZEOF_SFNT_VARIATION_HEADER = 16
pub const DESCRIPTOR_FONT_TABLE_TAG = 1717859171
pub const SIZEOF_SFNT_DESCRIPTOR_HEADER = 8
pub const FEATURE_FONT_TABLE_TAG = 1717920116
pub const OS2_FONT_TABLE_TAG = 1330851634
pub const NON_GLYPH_ID = 65535

// --- selectors, once each was used

objc.sel_t s_imageForProposedSize_scaleFactor_imageOffset_imageSize_ = null

// --- classes, protocols and functions

// the protocol CTAdaptiveImageProviding

pub fn ct_adaptive_image_providing_t.image_for_proposed_size_scale_factor_image_offset_image_size(self, objc.size_t proposed_size, f64 scale_factor, ptr<objc.point_t> out_image_offset, ptr<objc.size_t> out_image_size):core_graphics.cg_image_t {
    return objc.msg4<core_graphics.cg_image_t, objc.size_t, f64, ptr<objc.point_t>, ptr<objc.size_t>>(self as anyptr, objc.cached_sel(&s_imageForProposedSize_scaleFactor_imageOffset_imageSize_, 'imageForProposedSize:scaleFactor:imageOffset:imageSize:'), proposed_size, scale_factor, out_image_offset, out_image_size)
}

pub fn ct_adaptive_image_providing_t.impl_image_for_proposed_size_scale_factor_image_offset_image_size(objc.new_class_t cls, fn(anyptr, objc.sel_t, objc.size_t, f64, ptr<objc.point_t>, ptr<objc.size_t>):core_graphics.cg_image_t code) {
    cls.of_protocol('CTAdaptiveImageProviding', 'imageForProposedSize:scaleFactor:imageOffset:imageSize:', true, code as anyptr)
}

anyptr g_kCTFontSymbolicTrait = null

pub fn ct_font_symbolic_trait():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontSymbolicTrait, LIBRARY, 'kCTFontSymbolicTrait') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontWeightTrait = null

pub fn ct_font_weight_trait():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontWeightTrait, LIBRARY, 'kCTFontWeightTrait') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontWidthTrait = null

pub fn ct_font_width_trait():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontWidthTrait, LIBRARY, 'kCTFontWidthTrait') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontSlantTrait = null

pub fn ct_font_slant_trait():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontSlantTrait, LIBRARY, 'kCTFontSlantTrait') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontDescriptorGetTypeID = null

pub fn ct_font_descriptor_get_type_id():u64 {
    objc.cached_symbol(&g_CTFontDescriptorGetTypeID, LIBRARY, 'CTFontDescriptorGetTypeID')
    var call = (&g_CTFontDescriptorGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCTFontURLAttribute = null

pub fn ct_font_url_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontURLAttribute, LIBRARY, 'kCTFontURLAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontNameAttribute = null

pub fn ct_font_name_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontNameAttribute, LIBRARY, 'kCTFontNameAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDisplayNameAttribute = null

pub fn ct_font_display_name_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDisplayNameAttribute, LIBRARY, 'kCTFontDisplayNameAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFamilyNameAttribute = null

pub fn ct_font_family_name_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFamilyNameAttribute, LIBRARY, 'kCTFontFamilyNameAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontStyleNameAttribute = null

pub fn ct_font_style_name_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontStyleNameAttribute, LIBRARY, 'kCTFontStyleNameAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontTraitsAttribute = null

pub fn ct_font_traits_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontTraitsAttribute, LIBRARY, 'kCTFontTraitsAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVariationAttribute = null

pub fn ct_font_variation_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVariationAttribute, LIBRARY, 'kCTFontVariationAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVariationAxesAttribute = null

pub fn ct_font_variation_axes_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVariationAxesAttribute, LIBRARY, 'kCTFontVariationAxesAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontSizeAttribute = null

pub fn ct_font_size_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontSizeAttribute, LIBRARY, 'kCTFontSizeAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontMatrixAttribute = null

pub fn ct_font_matrix_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontMatrixAttribute, LIBRARY, 'kCTFontMatrixAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontCascadeListAttribute = null

pub fn ct_font_cascade_list_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontCascadeListAttribute, LIBRARY, 'kCTFontCascadeListAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontCharacterSetAttribute = null

pub fn ct_font_character_set_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontCharacterSetAttribute, LIBRARY, 'kCTFontCharacterSetAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontLanguagesAttribute = null

pub fn ct_font_languages_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontLanguagesAttribute, LIBRARY, 'kCTFontLanguagesAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontBaselineAdjustAttribute = null

pub fn ct_font_baseline_adjust_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontBaselineAdjustAttribute, LIBRARY, 'kCTFontBaselineAdjustAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontMacintoshEncodingsAttribute = null

pub fn ct_font_macintosh_encodings_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontMacintoshEncodingsAttribute, LIBRARY, 'kCTFontMacintoshEncodingsAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeaturesAttribute = null

pub fn ct_font_features_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeaturesAttribute, LIBRARY, 'kCTFontFeaturesAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureSettingsAttribute = null

pub fn ct_font_feature_settings_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureSettingsAttribute, LIBRARY, 'kCTFontFeatureSettingsAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFixedAdvanceAttribute = null

pub fn ct_font_fixed_advance_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFixedAdvanceAttribute, LIBRARY, 'kCTFontFixedAdvanceAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontOrientationAttribute = null

pub fn ct_font_orientation_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontOrientationAttribute, LIBRARY, 'kCTFontOrientationAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFormatAttribute = null

pub fn ct_font_format_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFormatAttribute, LIBRARY, 'kCTFontFormatAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontRegistrationScopeAttribute = null

pub fn ct_font_registration_scope_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontRegistrationScopeAttribute, LIBRARY, 'kCTFontRegistrationScopeAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontPriorityAttribute = null

pub fn ct_font_priority_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontPriorityAttribute, LIBRARY, 'kCTFontPriorityAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontEnabledAttribute = null

pub fn ct_font_enabled_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontEnabledAttribute, LIBRARY, 'kCTFontEnabledAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDownloadableAttribute = null

pub fn ct_font_downloadable_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDownloadableAttribute, LIBRARY, 'kCTFontDownloadableAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDownloadedAttribute = null

pub fn ct_font_downloaded_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDownloadedAttribute, LIBRARY, 'kCTFontDownloadedAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontOpticalSizeAttribute = null

pub fn ct_font_optical_size_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontOpticalSizeAttribute, LIBRARY, 'kCTFontOpticalSizeAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptorLanguageAttribute = null

pub fn ct_font_descriptor_language_attribute():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorLanguageAttribute, LIBRARY, 'kCTFontDescriptorLanguageAttribute') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontDescriptorCreateWithNameAndSize = null

pub fn ct_font_descriptor_create_with_name_and_size(core_foundation.cf_string_t name, f64 size):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateWithNameAndSize, LIBRARY, 'CTFontDescriptorCreateWithNameAndSize')
    var call = (&g_CTFontDescriptorCreateWithNameAndSize as anyptr) as fn(core_foundation.cf_string_t, f64):ct_font_descriptor_t
    return call(name, size)
}

anyptr g_CTFontDescriptorCreateWithAttributes = null

pub fn ct_font_descriptor_create_with_attributes(core_foundation.cf_dictionary_t attributes):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateWithAttributes, LIBRARY, 'CTFontDescriptorCreateWithAttributes')
    var call = (&g_CTFontDescriptorCreateWithAttributes as anyptr) as fn(core_foundation.cf_dictionary_t):ct_font_descriptor_t
    return call(attributes)
}

anyptr g_CTFontDescriptorCreateCopyWithAttributes = null

pub fn ct_font_descriptor_create_copy_with_attributes(ct_font_descriptor_t original, core_foundation.cf_dictionary_t attributes):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateCopyWithAttributes, LIBRARY, 'CTFontDescriptorCreateCopyWithAttributes')
    var call = (&g_CTFontDescriptorCreateCopyWithAttributes as anyptr) as fn(ct_font_descriptor_t, core_foundation.cf_dictionary_t):ct_font_descriptor_t
    return call(original, attributes)
}

anyptr g_CTFontDescriptorCreateCopyWithFamily = null

pub fn ct_font_descriptor_create_copy_with_family(ct_font_descriptor_t original, core_foundation.cf_string_t family):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateCopyWithFamily, LIBRARY, 'CTFontDescriptorCreateCopyWithFamily')
    var call = (&g_CTFontDescriptorCreateCopyWithFamily as anyptr) as fn(ct_font_descriptor_t, core_foundation.cf_string_t):ct_font_descriptor_t
    return call(original, family)
}

anyptr g_CTFontDescriptorCreateCopyWithSymbolicTraits = null

pub fn ct_font_descriptor_create_copy_with_symbolic_traits(ct_font_descriptor_t original, ct_font_symbolic_traits_t sym_trait_value, ct_font_symbolic_traits_t sym_trait_mask):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateCopyWithSymbolicTraits, LIBRARY, 'CTFontDescriptorCreateCopyWithSymbolicTraits')
    var call = (&g_CTFontDescriptorCreateCopyWithSymbolicTraits as anyptr) as fn(ct_font_descriptor_t, ct_font_symbolic_traits_t, ct_font_symbolic_traits_t):ct_font_descriptor_t
    return call(original, sym_trait_value, sym_trait_mask)
}

anyptr g_CTFontDescriptorCreateCopyWithVariation = null

pub fn ct_font_descriptor_create_copy_with_variation(ct_font_descriptor_t original, core_foundation.cf_number_t variation_identifier, f64 variation_value):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateCopyWithVariation, LIBRARY, 'CTFontDescriptorCreateCopyWithVariation')
    var call = (&g_CTFontDescriptorCreateCopyWithVariation as anyptr) as fn(ct_font_descriptor_t, core_foundation.cf_number_t, f64):ct_font_descriptor_t
    return call(original, variation_identifier, variation_value)
}

anyptr g_CTFontDescriptorCreateCopyWithFeature = null

pub fn ct_font_descriptor_create_copy_with_feature(ct_font_descriptor_t original, core_foundation.cf_number_t feature_type_identifier, core_foundation.cf_number_t feature_selector_identifier):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateCopyWithFeature, LIBRARY, 'CTFontDescriptorCreateCopyWithFeature')
    var call = (&g_CTFontDescriptorCreateCopyWithFeature as anyptr) as fn(ct_font_descriptor_t, core_foundation.cf_number_t, core_foundation.cf_number_t):ct_font_descriptor_t
    return call(original, feature_type_identifier, feature_selector_identifier)
}

anyptr g_CTFontDescriptorCreateMatchingFontDescriptors = null

pub fn ct_font_descriptor_create_matching_font_descriptors(ct_font_descriptor_t descriptor, core_foundation.cf_set_t mandatory_attributes):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateMatchingFontDescriptors, LIBRARY, 'CTFontDescriptorCreateMatchingFontDescriptors')
    var call = (&g_CTFontDescriptorCreateMatchingFontDescriptors as anyptr) as fn(ct_font_descriptor_t, core_foundation.cf_set_t):core_foundation.cf_array_t
    return call(descriptor, mandatory_attributes)
}

anyptr g_CTFontDescriptorCreateMatchingFontDescriptor = null

pub fn ct_font_descriptor_create_matching_font_descriptor(ct_font_descriptor_t descriptor, core_foundation.cf_set_t mandatory_attributes):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontDescriptorCreateMatchingFontDescriptor, LIBRARY, 'CTFontDescriptorCreateMatchingFontDescriptor')
    var call = (&g_CTFontDescriptorCreateMatchingFontDescriptor as anyptr) as fn(ct_font_descriptor_t, core_foundation.cf_set_t):ct_font_descriptor_t
    return call(descriptor, mandatory_attributes)
}

anyptr g_kCTFontDescriptorMatchingSourceDescriptor = null

pub fn ct_font_descriptor_matching_source_descriptor():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorMatchingSourceDescriptor, LIBRARY, 'kCTFontDescriptorMatchingSourceDescriptor') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptorMatchingDescriptors = null

pub fn ct_font_descriptor_matching_descriptors():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorMatchingDescriptors, LIBRARY, 'kCTFontDescriptorMatchingDescriptors') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptorMatchingResult = null

pub fn ct_font_descriptor_matching_result():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorMatchingResult, LIBRARY, 'kCTFontDescriptorMatchingResult') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptorMatchingPercentage = null

pub fn ct_font_descriptor_matching_percentage():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorMatchingPercentage, LIBRARY, 'kCTFontDescriptorMatchingPercentage') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptorMatchingCurrentAssetSize = null

pub fn ct_font_descriptor_matching_current_asset_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorMatchingCurrentAssetSize, LIBRARY, 'kCTFontDescriptorMatchingCurrentAssetSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptorMatchingTotalDownloadedSize = null

pub fn ct_font_descriptor_matching_total_downloaded_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorMatchingTotalDownloadedSize, LIBRARY, 'kCTFontDescriptorMatchingTotalDownloadedSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptorMatchingTotalAssetSize = null

pub fn ct_font_descriptor_matching_total_asset_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorMatchingTotalAssetSize, LIBRARY, 'kCTFontDescriptorMatchingTotalAssetSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptorMatchingError = null

pub fn ct_font_descriptor_matching_error():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptorMatchingError, LIBRARY, 'kCTFontDescriptorMatchingError') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontDescriptorMatchFontDescriptorsWithProgressHandler = null

pub fn ct_font_descriptor_match_font_descriptors_with_progress_handler(core_foundation.cf_array_t descriptors, core_foundation.cf_set_t mandatory_attributes, fn(ct_font_descriptor_matching_state_t, core_foundation.cf_dictionary_t):bool progress_block):bool {
    objc.cached_symbol(&g_CTFontDescriptorMatchFontDescriptorsWithProgressHandler, LIBRARY, 'CTFontDescriptorMatchFontDescriptorsWithProgressHandler')
    var call = (&g_CTFontDescriptorMatchFontDescriptorsWithProgressHandler as anyptr) as fn(core_foundation.cf_array_t, core_foundation.cf_set_t, anyptr):bool
    var progress_block_block = objc.block2(progress_block, progress_block)
    return call(descriptors, mandatory_attributes, &progress_block_block as anyptr)
}

anyptr g_CTFontDescriptorCopyAttributes = null

pub fn ct_font_descriptor_copy_attributes(ct_font_descriptor_t descriptor):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CTFontDescriptorCopyAttributes, LIBRARY, 'CTFontDescriptorCopyAttributes')
    var call = (&g_CTFontDescriptorCopyAttributes as anyptr) as fn(ct_font_descriptor_t):core_foundation.cf_dictionary_t
    return call(descriptor)
}

anyptr g_CTFontDescriptorCopyAttribute = null

pub fn ct_font_descriptor_copy_attribute(ct_font_descriptor_t descriptor, core_foundation.cf_string_t attribute):anyptr {
    objc.cached_symbol(&g_CTFontDescriptorCopyAttribute, LIBRARY, 'CTFontDescriptorCopyAttribute')
    var call = (&g_CTFontDescriptorCopyAttribute as anyptr) as fn(ct_font_descriptor_t, core_foundation.cf_string_t):anyptr
    return call(descriptor, attribute)
}

anyptr g_CTFontDescriptorCopyLocalizedAttribute = null

pub fn ct_font_descriptor_copy_localized_attribute(ct_font_descriptor_t descriptor, core_foundation.cf_string_t attribute, ptr<core_foundation.cf_string_t> language):anyptr {
    objc.cached_symbol(&g_CTFontDescriptorCopyLocalizedAttribute, LIBRARY, 'CTFontDescriptorCopyLocalizedAttribute')
    var call = (&g_CTFontDescriptorCopyLocalizedAttribute as anyptr) as fn(ct_font_descriptor_t, core_foundation.cf_string_t, ptr<core_foundation.cf_string_t>):anyptr
    return call(descriptor, attribute, language)
}

anyptr g_CTFontGetTypeID = null

pub fn ct_font_get_type_id():u64 {
    objc.cached_symbol(&g_CTFontGetTypeID, LIBRARY, 'CTFontGetTypeID')
    var call = (&g_CTFontGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCTFontCopyrightNameKey = null

pub fn ct_font_copyright_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontCopyrightNameKey, LIBRARY, 'kCTFontCopyrightNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFamilyNameKey = null

pub fn ct_font_family_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFamilyNameKey, LIBRARY, 'kCTFontFamilyNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontSubFamilyNameKey = null

pub fn ct_font_sub_family_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontSubFamilyNameKey, LIBRARY, 'kCTFontSubFamilyNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontStyleNameKey = null

pub fn ct_font_style_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontStyleNameKey, LIBRARY, 'kCTFontStyleNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontUniqueNameKey = null

pub fn ct_font_unique_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontUniqueNameKey, LIBRARY, 'kCTFontUniqueNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFullNameKey = null

pub fn ct_font_full_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFullNameKey, LIBRARY, 'kCTFontFullNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVersionNameKey = null

pub fn ct_font_version_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVersionNameKey, LIBRARY, 'kCTFontVersionNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontPostScriptNameKey = null

pub fn ct_font_post_script_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontPostScriptNameKey, LIBRARY, 'kCTFontPostScriptNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontTrademarkNameKey = null

pub fn ct_font_trademark_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontTrademarkNameKey, LIBRARY, 'kCTFontTrademarkNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontManufacturerNameKey = null

pub fn ct_font_manufacturer_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontManufacturerNameKey, LIBRARY, 'kCTFontManufacturerNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDesignerNameKey = null

pub fn ct_font_designer_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDesignerNameKey, LIBRARY, 'kCTFontDesignerNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDescriptionNameKey = null

pub fn ct_font_description_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDescriptionNameKey, LIBRARY, 'kCTFontDescriptionNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVendorURLNameKey = null

pub fn ct_font_vendor_url_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVendorURLNameKey, LIBRARY, 'kCTFontVendorURLNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontDesignerURLNameKey = null

pub fn ct_font_designer_url_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontDesignerURLNameKey, LIBRARY, 'kCTFontDesignerURLNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontLicenseNameKey = null

pub fn ct_font_license_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontLicenseNameKey, LIBRARY, 'kCTFontLicenseNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontLicenseURLNameKey = null

pub fn ct_font_license_url_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontLicenseURLNameKey, LIBRARY, 'kCTFontLicenseURLNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontSampleTextNameKey = null

pub fn ct_font_sample_text_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontSampleTextNameKey, LIBRARY, 'kCTFontSampleTextNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontPostScriptCIDNameKey = null

pub fn ct_font_post_script_cid_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontPostScriptCIDNameKey, LIBRARY, 'kCTFontPostScriptCIDNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontCreateWithName = null

pub fn ct_font_create_with_name(core_foundation.cf_string_t name, f64 size, ptr<core_foundation.cg_affine_transform_t> matrix):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateWithName, LIBRARY, 'CTFontCreateWithName')
    var call = (&g_CTFontCreateWithName as anyptr) as fn(core_foundation.cf_string_t, f64, ptr<core_foundation.cg_affine_transform_t>):ct_font_t
    return call(name, size, matrix)
}

anyptr g_CTFontCreateWithFontDescriptor = null

pub fn ct_font_create_with_font_descriptor(ct_font_descriptor_t descriptor, f64 size, ptr<core_foundation.cg_affine_transform_t> matrix):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateWithFontDescriptor, LIBRARY, 'CTFontCreateWithFontDescriptor')
    var call = (&g_CTFontCreateWithFontDescriptor as anyptr) as fn(ct_font_descriptor_t, f64, ptr<core_foundation.cg_affine_transform_t>):ct_font_t
    return call(descriptor, size, matrix)
}

anyptr g_CTFontCreateWithNameAndOptions = null

pub fn ct_font_create_with_name_and_options(core_foundation.cf_string_t name, f64 size, ptr<core_foundation.cg_affine_transform_t> matrix, ct_font_options_t options):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateWithNameAndOptions, LIBRARY, 'CTFontCreateWithNameAndOptions')
    var call = (&g_CTFontCreateWithNameAndOptions as anyptr) as fn(core_foundation.cf_string_t, f64, ptr<core_foundation.cg_affine_transform_t>, ct_font_options_t):ct_font_t
    return call(name, size, matrix, options)
}

anyptr g_CTFontCreateWithFontDescriptorAndOptions = null

pub fn ct_font_create_with_font_descriptor_and_options(ct_font_descriptor_t descriptor, f64 size, ptr<core_foundation.cg_affine_transform_t> matrix, ct_font_options_t options):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateWithFontDescriptorAndOptions, LIBRARY, 'CTFontCreateWithFontDescriptorAndOptions')
    var call = (&g_CTFontCreateWithFontDescriptorAndOptions as anyptr) as fn(ct_font_descriptor_t, f64, ptr<core_foundation.cg_affine_transform_t>, ct_font_options_t):ct_font_t
    return call(descriptor, size, matrix, options)
}

anyptr g_CTFontCreateUIFontForLanguage = null

pub fn ct_font_create_ui_font_for_language(ct_font_ui_font_type_t ui_type, f64 size, core_foundation.cf_string_t language):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateUIFontForLanguage, LIBRARY, 'CTFontCreateUIFontForLanguage')
    var call = (&g_CTFontCreateUIFontForLanguage as anyptr) as fn(ct_font_ui_font_type_t, f64, core_foundation.cf_string_t):ct_font_t
    return call(ui_type, size, language)
}

anyptr g_CTFontGetUIFontType = null

pub fn ct_font_get_ui_font_type(ct_font_t font):ct_font_ui_font_type_t {
    objc.cached_symbol(&g_CTFontGetUIFontType, LIBRARY, 'CTFontGetUIFontType')
    var call = (&g_CTFontGetUIFontType as anyptr) as fn(ct_font_t):ct_font_ui_font_type_t
    return call(font)
}

anyptr g_CTFontCreateCopyWithAttributes = null

pub fn ct_font_create_copy_with_attributes(ct_font_t font, f64 size, ptr<core_foundation.cg_affine_transform_t> matrix, ct_font_descriptor_t attributes):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateCopyWithAttributes, LIBRARY, 'CTFontCreateCopyWithAttributes')
    var call = (&g_CTFontCreateCopyWithAttributes as anyptr) as fn(ct_font_t, f64, ptr<core_foundation.cg_affine_transform_t>, ct_font_descriptor_t):ct_font_t
    return call(font, size, matrix, attributes)
}

anyptr g_CTFontCreateCopyWithSymbolicTraits = null

pub fn ct_font_create_copy_with_symbolic_traits(ct_font_t font, f64 size, ptr<core_foundation.cg_affine_transform_t> matrix, ct_font_symbolic_traits_t sym_trait_value, ct_font_symbolic_traits_t sym_trait_mask):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateCopyWithSymbolicTraits, LIBRARY, 'CTFontCreateCopyWithSymbolicTraits')
    var call = (&g_CTFontCreateCopyWithSymbolicTraits as anyptr) as fn(ct_font_t, f64, ptr<core_foundation.cg_affine_transform_t>, ct_font_symbolic_traits_t, ct_font_symbolic_traits_t):ct_font_t
    return call(font, size, matrix, sym_trait_value, sym_trait_mask)
}

anyptr g_CTFontCreateCopyWithFamily = null

pub fn ct_font_create_copy_with_family(ct_font_t font, f64 size, ptr<core_foundation.cg_affine_transform_t> matrix, core_foundation.cf_string_t family):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateCopyWithFamily, LIBRARY, 'CTFontCreateCopyWithFamily')
    var call = (&g_CTFontCreateCopyWithFamily as anyptr) as fn(ct_font_t, f64, ptr<core_foundation.cg_affine_transform_t>, core_foundation.cf_string_t):ct_font_t
    return call(font, size, matrix, family)
}

anyptr g_CTFontCreateForString = null

pub fn ct_font_create_for_string(ct_font_t current_font, core_foundation.cf_string_t string_, core_foundation.cf_range_t range):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateForString, LIBRARY, 'CTFontCreateForString')
    var call = (&g_CTFontCreateForString as anyptr) as fn(ct_font_t, core_foundation.cf_string_t, core_foundation.cf_range_t):ct_font_t
    return call(current_font, string_, range)
}

anyptr g_CTFontCreateForStringWithLanguage = null

pub fn ct_font_create_for_string_with_language(ct_font_t current_font, core_foundation.cf_string_t string_, core_foundation.cf_range_t range, core_foundation.cf_string_t language):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateForStringWithLanguage, LIBRARY, 'CTFontCreateForStringWithLanguage')
    var call = (&g_CTFontCreateForStringWithLanguage as anyptr) as fn(ct_font_t, core_foundation.cf_string_t, core_foundation.cf_range_t, core_foundation.cf_string_t):ct_font_t
    return call(current_font, string_, range, language)
}

anyptr g_CTFontCopyFontDescriptor = null

pub fn ct_font_copy_font_descriptor(ct_font_t font):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontCopyFontDescriptor, LIBRARY, 'CTFontCopyFontDescriptor')
    var call = (&g_CTFontCopyFontDescriptor as anyptr) as fn(ct_font_t):ct_font_descriptor_t
    return call(font)
}

anyptr g_CTFontCopyAttribute = null

pub fn ct_font_copy_attribute(ct_font_t font, core_foundation.cf_string_t attribute):anyptr {
    objc.cached_symbol(&g_CTFontCopyAttribute, LIBRARY, 'CTFontCopyAttribute')
    var call = (&g_CTFontCopyAttribute as anyptr) as fn(ct_font_t, core_foundation.cf_string_t):anyptr
    return call(font, attribute)
}

anyptr g_CTFontGetSize = null

pub fn ct_font_get_size(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetSize, LIBRARY, 'CTFontGetSize')
    var call = (&g_CTFontGetSize as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetMatrix = null

pub fn ct_font_get_matrix(ct_font_t font):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CTFontGetMatrix, LIBRARY, 'CTFontGetMatrix')
    var call = (&g_CTFontGetMatrix as anyptr) as fn(ct_font_t):core_foundation.cg_affine_transform_t
    return call(font)
}

anyptr g_CTFontGetSymbolicTraits = null

pub fn ct_font_get_symbolic_traits(ct_font_t font):ct_font_symbolic_traits_t {
    objc.cached_symbol(&g_CTFontGetSymbolicTraits, LIBRARY, 'CTFontGetSymbolicTraits')
    var call = (&g_CTFontGetSymbolicTraits as anyptr) as fn(ct_font_t):ct_font_symbolic_traits_t
    return call(font)
}

anyptr g_CTFontCopyTraits = null

pub fn ct_font_copy_traits(ct_font_t font):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CTFontCopyTraits, LIBRARY, 'CTFontCopyTraits')
    var call = (&g_CTFontCopyTraits as anyptr) as fn(ct_font_t):core_foundation.cf_dictionary_t
    return call(font)
}

anyptr g_CTFontCopyDefaultCascadeListForLanguages = null

pub fn ct_font_copy_default_cascade_list_for_languages(ct_font_t font, core_foundation.cf_array_t language_pref_list):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCopyDefaultCascadeListForLanguages, LIBRARY, 'CTFontCopyDefaultCascadeListForLanguages')
    var call = (&g_CTFontCopyDefaultCascadeListForLanguages as anyptr) as fn(ct_font_t, core_foundation.cf_array_t):core_foundation.cf_array_t
    return call(font, language_pref_list)
}

anyptr g_CTFontCopyPostScriptName = null

pub fn ct_font_copy_post_script_name(ct_font_t font):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTFontCopyPostScriptName, LIBRARY, 'CTFontCopyPostScriptName')
    var call = (&g_CTFontCopyPostScriptName as anyptr) as fn(ct_font_t):core_foundation.cf_string_t
    return call(font)
}

anyptr g_CTFontCopyFamilyName = null

pub fn ct_font_copy_family_name(ct_font_t font):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTFontCopyFamilyName, LIBRARY, 'CTFontCopyFamilyName')
    var call = (&g_CTFontCopyFamilyName as anyptr) as fn(ct_font_t):core_foundation.cf_string_t
    return call(font)
}

anyptr g_CTFontCopyFullName = null

pub fn ct_font_copy_full_name(ct_font_t font):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTFontCopyFullName, LIBRARY, 'CTFontCopyFullName')
    var call = (&g_CTFontCopyFullName as anyptr) as fn(ct_font_t):core_foundation.cf_string_t
    return call(font)
}

anyptr g_CTFontCopyDisplayName = null

pub fn ct_font_copy_display_name(ct_font_t font):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTFontCopyDisplayName, LIBRARY, 'CTFontCopyDisplayName')
    var call = (&g_CTFontCopyDisplayName as anyptr) as fn(ct_font_t):core_foundation.cf_string_t
    return call(font)
}

anyptr g_CTFontCopyName = null

pub fn ct_font_copy_name(ct_font_t font, core_foundation.cf_string_t name_key):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTFontCopyName, LIBRARY, 'CTFontCopyName')
    var call = (&g_CTFontCopyName as anyptr) as fn(ct_font_t, core_foundation.cf_string_t):core_foundation.cf_string_t
    return call(font, name_key)
}

anyptr g_CTFontCopyLocalizedName = null

pub fn ct_font_copy_localized_name(ct_font_t font, core_foundation.cf_string_t name_key, ptr<core_foundation.cf_string_t> actual_language):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTFontCopyLocalizedName, LIBRARY, 'CTFontCopyLocalizedName')
    var call = (&g_CTFontCopyLocalizedName as anyptr) as fn(ct_font_t, core_foundation.cf_string_t, ptr<core_foundation.cf_string_t>):core_foundation.cf_string_t
    return call(font, name_key, actual_language)
}

anyptr g_CTFontCopyCharacterSet = null

pub fn ct_font_copy_character_set(ct_font_t font):core_foundation.cf_character_set_t {
    objc.cached_symbol(&g_CTFontCopyCharacterSet, LIBRARY, 'CTFontCopyCharacterSet')
    var call = (&g_CTFontCopyCharacterSet as anyptr) as fn(ct_font_t):core_foundation.cf_character_set_t
    return call(font)
}

anyptr g_CTFontGetStringEncoding = null

pub fn ct_font_get_string_encoding(ct_font_t font):u32 {
    objc.cached_symbol(&g_CTFontGetStringEncoding, LIBRARY, 'CTFontGetStringEncoding')
    var call = (&g_CTFontGetStringEncoding as anyptr) as fn(ct_font_t):u32
    return call(font)
}

anyptr g_CTFontCopySupportedLanguages = null

pub fn ct_font_copy_supported_languages(ct_font_t font):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCopySupportedLanguages, LIBRARY, 'CTFontCopySupportedLanguages')
    var call = (&g_CTFontCopySupportedLanguages as anyptr) as fn(ct_font_t):core_foundation.cf_array_t
    return call(font)
}

anyptr g_CTFontGetGlyphsForCharacters = null

pub fn ct_font_get_glyphs_for_characters(ct_font_t font, ptr<u16> characters, ptr<u16> glyphs, int count):bool {
    objc.cached_symbol(&g_CTFontGetGlyphsForCharacters, LIBRARY, 'CTFontGetGlyphsForCharacters')
    var call = (&g_CTFontGetGlyphsForCharacters as anyptr) as fn(ct_font_t, ptr<u16>, ptr<u16>, int):bool
    return call(font, characters, glyphs, count)
}

anyptr g_CTFontGetAscent = null

pub fn ct_font_get_ascent(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetAscent, LIBRARY, 'CTFontGetAscent')
    var call = (&g_CTFontGetAscent as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetDescent = null

pub fn ct_font_get_descent(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetDescent, LIBRARY, 'CTFontGetDescent')
    var call = (&g_CTFontGetDescent as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetLeading = null

pub fn ct_font_get_leading(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetLeading, LIBRARY, 'CTFontGetLeading')
    var call = (&g_CTFontGetLeading as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetUnitsPerEm = null

pub fn ct_font_get_units_per_em(ct_font_t font):u32 {
    objc.cached_symbol(&g_CTFontGetUnitsPerEm, LIBRARY, 'CTFontGetUnitsPerEm')
    var call = (&g_CTFontGetUnitsPerEm as anyptr) as fn(ct_font_t):u32
    return call(font)
}

anyptr g_CTFontGetGlyphCount = null

pub fn ct_font_get_glyph_count(ct_font_t font):int {
    objc.cached_symbol(&g_CTFontGetGlyphCount, LIBRARY, 'CTFontGetGlyphCount')
    var call = (&g_CTFontGetGlyphCount as anyptr) as fn(ct_font_t):int
    return call(font)
}

anyptr g_CTFontGetBoundingBox = null

pub fn ct_font_get_bounding_box(ct_font_t font):objc.rect_t {
    objc.cached_symbol(&g_CTFontGetBoundingBox, LIBRARY, 'CTFontGetBoundingBox')
    var call = (&g_CTFontGetBoundingBox as anyptr) as fn(ct_font_t):objc.rect_t
    return call(font)
}

anyptr g_CTFontGetUnderlinePosition = null

pub fn ct_font_get_underline_position(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetUnderlinePosition, LIBRARY, 'CTFontGetUnderlinePosition')
    var call = (&g_CTFontGetUnderlinePosition as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetUnderlineThickness = null

pub fn ct_font_get_underline_thickness(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetUnderlineThickness, LIBRARY, 'CTFontGetUnderlineThickness')
    var call = (&g_CTFontGetUnderlineThickness as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetSlantAngle = null

pub fn ct_font_get_slant_angle(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetSlantAngle, LIBRARY, 'CTFontGetSlantAngle')
    var call = (&g_CTFontGetSlantAngle as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetCapHeight = null

pub fn ct_font_get_cap_height(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetCapHeight, LIBRARY, 'CTFontGetCapHeight')
    var call = (&g_CTFontGetCapHeight as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetXHeight = null

pub fn ct_font_get_x_height(ct_font_t font):f64 {
    objc.cached_symbol(&g_CTFontGetXHeight, LIBRARY, 'CTFontGetXHeight')
    var call = (&g_CTFontGetXHeight as anyptr) as fn(ct_font_t):f64
    return call(font)
}

anyptr g_CTFontGetGlyphWithName = null

pub fn ct_font_get_glyph_with_name(ct_font_t font, core_foundation.cf_string_t glyph_name):u16 {
    objc.cached_symbol(&g_CTFontGetGlyphWithName, LIBRARY, 'CTFontGetGlyphWithName')
    var call = (&g_CTFontGetGlyphWithName as anyptr) as fn(ct_font_t, core_foundation.cf_string_t):u16
    return call(font, glyph_name)
}

anyptr g_CTFontCopyNameForGlyph = null

pub fn ct_font_copy_name_for_glyph(ct_font_t font, u16 glyph):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTFontCopyNameForGlyph, LIBRARY, 'CTFontCopyNameForGlyph')
    var call = (&g_CTFontCopyNameForGlyph as anyptr) as fn(ct_font_t, u16):core_foundation.cf_string_t
    return call(font, glyph)
}

anyptr g_CTFontGetBoundingRectsForGlyphs = null

pub fn ct_font_get_bounding_rects_for_glyphs(ct_font_t font, ct_font_orientation_t orientation, ptr<u16> glyphs, ptr<objc.rect_t> bounding_rects, int count):objc.rect_t {
    objc.cached_symbol(&g_CTFontGetBoundingRectsForGlyphs, LIBRARY, 'CTFontGetBoundingRectsForGlyphs')
    var call = (&g_CTFontGetBoundingRectsForGlyphs as anyptr) as fn(ct_font_t, ct_font_orientation_t, ptr<u16>, ptr<objc.rect_t>, int):objc.rect_t
    return call(font, orientation, glyphs, bounding_rects, count)
}

anyptr g_CTFontGetOpticalBoundsForGlyphs = null

pub fn ct_font_get_optical_bounds_for_glyphs(ct_font_t font, ptr<u16> glyphs, ptr<objc.rect_t> bounding_rects, int count, u64 options):objc.rect_t {
    objc.cached_symbol(&g_CTFontGetOpticalBoundsForGlyphs, LIBRARY, 'CTFontGetOpticalBoundsForGlyphs')
    var call = (&g_CTFontGetOpticalBoundsForGlyphs as anyptr) as fn(ct_font_t, ptr<u16>, ptr<objc.rect_t>, int, u64):objc.rect_t
    return call(font, glyphs, bounding_rects, count, options)
}

anyptr g_CTFontGetAdvancesForGlyphs = null

pub fn ct_font_get_advances_for_glyphs(ct_font_t font, ct_font_orientation_t orientation, ptr<u16> glyphs, ptr<objc.size_t> advances, int count):f64 {
    objc.cached_symbol(&g_CTFontGetAdvancesForGlyphs, LIBRARY, 'CTFontGetAdvancesForGlyphs')
    var call = (&g_CTFontGetAdvancesForGlyphs as anyptr) as fn(ct_font_t, ct_font_orientation_t, ptr<u16>, ptr<objc.size_t>, int):f64
    return call(font, orientation, glyphs, advances, count)
}

anyptr g_CTFontGetVerticalTranslationsForGlyphs = null

pub fn ct_font_get_vertical_translations_for_glyphs(ct_font_t font, ptr<u16> glyphs, ptr<objc.size_t> translations, int count) {
    objc.cached_symbol(&g_CTFontGetVerticalTranslationsForGlyphs, LIBRARY, 'CTFontGetVerticalTranslationsForGlyphs')
    var call = (&g_CTFontGetVerticalTranslationsForGlyphs as anyptr) as fn(ct_font_t, ptr<u16>, ptr<objc.size_t>, int):void
    call(font, glyphs, translations, count)
}

anyptr g_CTFontCreatePathForGlyph = null

pub fn ct_font_create_path_for_glyph(ct_font_t font, u16 glyph, ptr<core_foundation.cg_affine_transform_t> matrix):core_graphics.cg_path_t {
    objc.cached_symbol(&g_CTFontCreatePathForGlyph, LIBRARY, 'CTFontCreatePathForGlyph')
    var call = (&g_CTFontCreatePathForGlyph as anyptr) as fn(ct_font_t, u16, ptr<core_foundation.cg_affine_transform_t>):core_graphics.cg_path_t
    return call(font, glyph, matrix)
}

anyptr g_kCTFontVariationAxisIdentifierKey = null

pub fn ct_font_variation_axis_identifier_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVariationAxisIdentifierKey, LIBRARY, 'kCTFontVariationAxisIdentifierKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVariationAxisMinimumValueKey = null

pub fn ct_font_variation_axis_minimum_value_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVariationAxisMinimumValueKey, LIBRARY, 'kCTFontVariationAxisMinimumValueKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVariationAxisMaximumValueKey = null

pub fn ct_font_variation_axis_maximum_value_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVariationAxisMaximumValueKey, LIBRARY, 'kCTFontVariationAxisMaximumValueKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVariationAxisDefaultValueKey = null

pub fn ct_font_variation_axis_default_value_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVariationAxisDefaultValueKey, LIBRARY, 'kCTFontVariationAxisDefaultValueKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVariationAxisNameKey = null

pub fn ct_font_variation_axis_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVariationAxisNameKey, LIBRARY, 'kCTFontVariationAxisNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontVariationAxisHiddenKey = null

pub fn ct_font_variation_axis_hidden_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontVariationAxisHiddenKey, LIBRARY, 'kCTFontVariationAxisHiddenKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontCopyVariationAxes = null

pub fn ct_font_copy_variation_axes(ct_font_t font):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCopyVariationAxes, LIBRARY, 'CTFontCopyVariationAxes')
    var call = (&g_CTFontCopyVariationAxes as anyptr) as fn(ct_font_t):core_foundation.cf_array_t
    return call(font)
}

anyptr g_CTFontCopyVariation = null

pub fn ct_font_copy_variation(ct_font_t font):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CTFontCopyVariation, LIBRARY, 'CTFontCopyVariation')
    var call = (&g_CTFontCopyVariation as anyptr) as fn(ct_font_t):core_foundation.cf_dictionary_t
    return call(font)
}

anyptr g_kCTFontOpenTypeFeatureTag = null

pub fn ct_font_open_type_feature_tag():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontOpenTypeFeatureTag, LIBRARY, 'kCTFontOpenTypeFeatureTag') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontOpenTypeFeatureValue = null

pub fn ct_font_open_type_feature_value():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontOpenTypeFeatureValue, LIBRARY, 'kCTFontOpenTypeFeatureValue') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureTypeIdentifierKey = null

pub fn ct_font_feature_type_identifier_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureTypeIdentifierKey, LIBRARY, 'kCTFontFeatureTypeIdentifierKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureTypeNameKey = null

pub fn ct_font_feature_type_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureTypeNameKey, LIBRARY, 'kCTFontFeatureTypeNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureTypeExclusiveKey = null

pub fn ct_font_feature_type_exclusive_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureTypeExclusiveKey, LIBRARY, 'kCTFontFeatureTypeExclusiveKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureTypeSelectorsKey = null

pub fn ct_font_feature_type_selectors_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureTypeSelectorsKey, LIBRARY, 'kCTFontFeatureTypeSelectorsKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureSelectorIdentifierKey = null

pub fn ct_font_feature_selector_identifier_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureSelectorIdentifierKey, LIBRARY, 'kCTFontFeatureSelectorIdentifierKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureSelectorNameKey = null

pub fn ct_font_feature_selector_name_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureSelectorNameKey, LIBRARY, 'kCTFontFeatureSelectorNameKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureSelectorDefaultKey = null

pub fn ct_font_feature_selector_default_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureSelectorDefaultKey, LIBRARY, 'kCTFontFeatureSelectorDefaultKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureSelectorSettingKey = null

pub fn ct_font_feature_selector_setting_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureSelectorSettingKey, LIBRARY, 'kCTFontFeatureSelectorSettingKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureSampleTextKey = null

pub fn ct_font_feature_sample_text_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureSampleTextKey, LIBRARY, 'kCTFontFeatureSampleTextKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontFeatureTooltipTextKey = null

pub fn ct_font_feature_tooltip_text_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontFeatureTooltipTextKey, LIBRARY, 'kCTFontFeatureTooltipTextKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontCopyFeatures = null

pub fn ct_font_copy_features(ct_font_t font):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCopyFeatures, LIBRARY, 'CTFontCopyFeatures')
    var call = (&g_CTFontCopyFeatures as anyptr) as fn(ct_font_t):core_foundation.cf_array_t
    return call(font)
}

anyptr g_CTFontCopyFeatureSettings = null

pub fn ct_font_copy_feature_settings(ct_font_t font):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCopyFeatureSettings, LIBRARY, 'CTFontCopyFeatureSettings')
    var call = (&g_CTFontCopyFeatureSettings as anyptr) as fn(ct_font_t):core_foundation.cf_array_t
    return call(font)
}

anyptr g_CTFontCopyGraphicsFont = null

pub fn ct_font_copy_graphics_font(ct_font_t font, ptr<ct_font_descriptor_t> attributes):core_graphics.cg_font_t {
    objc.cached_symbol(&g_CTFontCopyGraphicsFont, LIBRARY, 'CTFontCopyGraphicsFont')
    var call = (&g_CTFontCopyGraphicsFont as anyptr) as fn(ct_font_t, ptr<ct_font_descriptor_t>):core_graphics.cg_font_t
    return call(font, attributes)
}

anyptr g_CTFontCreateWithGraphicsFont = null

pub fn ct_font_create_with_graphics_font(core_graphics.cg_font_t graphics_font, f64 size, ptr<core_foundation.cg_affine_transform_t> matrix, ct_font_descriptor_t attributes):ct_font_t {
    objc.cached_symbol(&g_CTFontCreateWithGraphicsFont, LIBRARY, 'CTFontCreateWithGraphicsFont')
    var call = (&g_CTFontCreateWithGraphicsFont as anyptr) as fn(core_graphics.cg_font_t, f64, ptr<core_foundation.cg_affine_transform_t>, ct_font_descriptor_t):ct_font_t
    return call(graphics_font, size, matrix, attributes)
}

anyptr g_CTFontCopyAvailableTables = null

pub fn ct_font_copy_available_tables(ct_font_t font, ct_font_table_options_t options):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCopyAvailableTables, LIBRARY, 'CTFontCopyAvailableTables')
    var call = (&g_CTFontCopyAvailableTables as anyptr) as fn(ct_font_t, ct_font_table_options_t):core_foundation.cf_array_t
    return call(font, options)
}

anyptr g_CTFontHasTable = null

pub fn ct_font_has_table(ct_font_t font, u32 tag):bool {
    objc.cached_symbol(&g_CTFontHasTable, LIBRARY, 'CTFontHasTable')
    var call = (&g_CTFontHasTable as anyptr) as fn(ct_font_t, u32):bool
    return call(font, tag)
}

anyptr g_CTFontCopyTable = null

pub fn ct_font_copy_table(ct_font_t font, u32 table, ct_font_table_options_t options):core_foundation.cf_data_t {
    objc.cached_symbol(&g_CTFontCopyTable, LIBRARY, 'CTFontCopyTable')
    var call = (&g_CTFontCopyTable as anyptr) as fn(ct_font_t, u32, ct_font_table_options_t):core_foundation.cf_data_t
    return call(font, table, options)
}

anyptr g_CTFontDrawGlyphs = null

pub fn ct_font_draw_glyphs(ct_font_t font, ptr<u16> glyphs, ptr<objc.point_t> positions, u64 count, core_graphics.cg_context_t context) {
    objc.cached_symbol(&g_CTFontDrawGlyphs, LIBRARY, 'CTFontDrawGlyphs')
    var call = (&g_CTFontDrawGlyphs as anyptr) as fn(ct_font_t, ptr<u16>, ptr<objc.point_t>, u64, core_graphics.cg_context_t):void
    call(font, glyphs, positions, count, context)
}

anyptr g_CTFontGetLigatureCaretPositions = null

pub fn ct_font_get_ligature_caret_positions(ct_font_t font, u16 glyph, ptr<f64> positions, int max_positions):int {
    objc.cached_symbol(&g_CTFontGetLigatureCaretPositions, LIBRARY, 'CTFontGetLigatureCaretPositions')
    var call = (&g_CTFontGetLigatureCaretPositions as anyptr) as fn(ct_font_t, u16, ptr<f64>, int):int
    return call(font, glyph, positions, max_positions)
}

anyptr g_kCTBaselineClassRoman = null

pub fn ct_baseline_class_roman():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineClassRoman, LIBRARY, 'kCTBaselineClassRoman') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineClassIdeographicCentered = null

pub fn ct_baseline_class_ideographic_centered():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineClassIdeographicCentered, LIBRARY, 'kCTBaselineClassIdeographicCentered') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineClassIdeographicLow = null

pub fn ct_baseline_class_ideographic_low():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineClassIdeographicLow, LIBRARY, 'kCTBaselineClassIdeographicLow') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineClassIdeographicHigh = null

pub fn ct_baseline_class_ideographic_high():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineClassIdeographicHigh, LIBRARY, 'kCTBaselineClassIdeographicHigh') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineClassHanging = null

pub fn ct_baseline_class_hanging():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineClassHanging, LIBRARY, 'kCTBaselineClassHanging') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineClassMath = null

pub fn ct_baseline_class_math():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineClassMath, LIBRARY, 'kCTBaselineClassMath') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineReferenceFont = null

pub fn ct_baseline_reference_font():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineReferenceFont, LIBRARY, 'kCTBaselineReferenceFont') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineOriginalFont = null

pub fn ct_baseline_original_font():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineOriginalFont, LIBRARY, 'kCTBaselineOriginalFont') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontGetTypographicBoundsForAdaptiveImageProvider = null

pub fn ct_font_get_typographic_bounds_for_adaptive_image_provider(ct_font_t font, anyptr provider):objc.rect_t { // macOS 15
    objc.cached_symbol(&g_CTFontGetTypographicBoundsForAdaptiveImageProvider, LIBRARY, 'CTFontGetTypographicBoundsForAdaptiveImageProvider')
    var call = (&g_CTFontGetTypographicBoundsForAdaptiveImageProvider as anyptr) as fn(ct_font_t, anyptr):objc.rect_t
    return call(font, provider)
}

anyptr g_CTFontDrawImageFromAdaptiveImageProviderAtPoint = null

pub fn ct_font_draw_image_from_adaptive_image_provider_at_point(ct_font_t font, anyptr provider, objc.point_t point, core_graphics.cg_context_t context) { // macOS 15
    objc.cached_symbol(&g_CTFontDrawImageFromAdaptiveImageProviderAtPoint, LIBRARY, 'CTFontDrawImageFromAdaptiveImageProviderAtPoint')
    var call = (&g_CTFontDrawImageFromAdaptiveImageProviderAtPoint as anyptr) as fn(ct_font_t, anyptr, objc.point_t, core_graphics.cg_context_t):void
    call(font, provider, point, context)
}

anyptr g_CTFontCollectionGetTypeID = null

pub fn ct_font_collection_get_type_id():u64 {
    objc.cached_symbol(&g_CTFontCollectionGetTypeID, LIBRARY, 'CTFontCollectionGetTypeID')
    var call = (&g_CTFontCollectionGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCTFontCollectionRemoveDuplicatesOption = null

pub fn ct_font_collection_remove_duplicates_option():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontCollectionRemoveDuplicatesOption, LIBRARY, 'kCTFontCollectionRemoveDuplicatesOption') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontCollectionIncludeDisabledFontsOption = null

pub fn ct_font_collection_include_disabled_fonts_option():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontCollectionIncludeDisabledFontsOption, LIBRARY, 'kCTFontCollectionIncludeDisabledFontsOption') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontCollectionDisallowAutoActivationOption = null

pub fn ct_font_collection_disallow_auto_activation_option():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontCollectionDisallowAutoActivationOption, LIBRARY, 'kCTFontCollectionDisallowAutoActivationOption') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontCollectionCreateFromAvailableFonts = null

pub fn ct_font_collection_create_from_available_fonts(core_foundation.cf_dictionary_t options):ct_font_collection_t {
    objc.cached_symbol(&g_CTFontCollectionCreateFromAvailableFonts, LIBRARY, 'CTFontCollectionCreateFromAvailableFonts')
    var call = (&g_CTFontCollectionCreateFromAvailableFonts as anyptr) as fn(core_foundation.cf_dictionary_t):ct_font_collection_t
    return call(options)
}

anyptr g_CTFontCollectionCreateWithFontDescriptors = null

pub fn ct_font_collection_create_with_font_descriptors(core_foundation.cf_array_t query_descriptors, core_foundation.cf_dictionary_t options):ct_font_collection_t {
    objc.cached_symbol(&g_CTFontCollectionCreateWithFontDescriptors, LIBRARY, 'CTFontCollectionCreateWithFontDescriptors')
    var call = (&g_CTFontCollectionCreateWithFontDescriptors as anyptr) as fn(core_foundation.cf_array_t, core_foundation.cf_dictionary_t):ct_font_collection_t
    return call(query_descriptors, options)
}

anyptr g_CTFontCollectionCreateCopyWithFontDescriptors = null

pub fn ct_font_collection_create_copy_with_font_descriptors(ct_font_collection_t original, core_foundation.cf_array_t query_descriptors, core_foundation.cf_dictionary_t options):ct_font_collection_t {
    objc.cached_symbol(&g_CTFontCollectionCreateCopyWithFontDescriptors, LIBRARY, 'CTFontCollectionCreateCopyWithFontDescriptors')
    var call = (&g_CTFontCollectionCreateCopyWithFontDescriptors as anyptr) as fn(ct_font_collection_t, core_foundation.cf_array_t, core_foundation.cf_dictionary_t):ct_font_collection_t
    return call(original, query_descriptors, options)
}

anyptr g_CTFontCollectionCreateMutableCopy = null

pub fn ct_font_collection_create_mutable_copy(ct_font_collection_t original):ct_mutable_font_collection_t {
    objc.cached_symbol(&g_CTFontCollectionCreateMutableCopy, LIBRARY, 'CTFontCollectionCreateMutableCopy')
    var call = (&g_CTFontCollectionCreateMutableCopy as anyptr) as fn(ct_font_collection_t):ct_mutable_font_collection_t
    return call(original)
}

anyptr g_CTFontCollectionCopyQueryDescriptors = null

pub fn ct_font_collection_copy_query_descriptors(ct_font_collection_t collection):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCollectionCopyQueryDescriptors, LIBRARY, 'CTFontCollectionCopyQueryDescriptors')
    var call = (&g_CTFontCollectionCopyQueryDescriptors as anyptr) as fn(ct_font_collection_t):core_foundation.cf_array_t
    return call(collection)
}

anyptr g_CTFontCollectionSetQueryDescriptors = null

pub fn ct_font_collection_set_query_descriptors(ct_mutable_font_collection_t collection, core_foundation.cf_array_t descriptors) {
    objc.cached_symbol(&g_CTFontCollectionSetQueryDescriptors, LIBRARY, 'CTFontCollectionSetQueryDescriptors')
    var call = (&g_CTFontCollectionSetQueryDescriptors as anyptr) as fn(ct_mutable_font_collection_t, core_foundation.cf_array_t):void
    call(collection, descriptors)
}

anyptr g_CTFontCollectionCopyExclusionDescriptors = null

pub fn ct_font_collection_copy_exclusion_descriptors(ct_font_collection_t collection):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCollectionCopyExclusionDescriptors, LIBRARY, 'CTFontCollectionCopyExclusionDescriptors')
    var call = (&g_CTFontCollectionCopyExclusionDescriptors as anyptr) as fn(ct_font_collection_t):core_foundation.cf_array_t
    return call(collection)
}

anyptr g_CTFontCollectionSetExclusionDescriptors = null

pub fn ct_font_collection_set_exclusion_descriptors(ct_mutable_font_collection_t collection, core_foundation.cf_array_t descriptors) {
    objc.cached_symbol(&g_CTFontCollectionSetExclusionDescriptors, LIBRARY, 'CTFontCollectionSetExclusionDescriptors')
    var call = (&g_CTFontCollectionSetExclusionDescriptors as anyptr) as fn(ct_mutable_font_collection_t, core_foundation.cf_array_t):void
    call(collection, descriptors)
}

anyptr g_CTFontCollectionCreateMatchingFontDescriptors = null

pub fn ct_font_collection_create_matching_font_descriptors(ct_font_collection_t collection):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCollectionCreateMatchingFontDescriptors, LIBRARY, 'CTFontCollectionCreateMatchingFontDescriptors')
    var call = (&g_CTFontCollectionCreateMatchingFontDescriptors as anyptr) as fn(ct_font_collection_t):core_foundation.cf_array_t
    return call(collection)
}

anyptr g_CTFontCollectionCreateMatchingFontDescriptorsSortedWithCallback = null

pub fn ct_font_collection_create_matching_font_descriptors_sorted_with_callback(ct_font_collection_t collection, anyptr sort_callback, anyptr ref_con):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCollectionCreateMatchingFontDescriptorsSortedWithCallback, LIBRARY, 'CTFontCollectionCreateMatchingFontDescriptorsSortedWithCallback')
    var call = (&g_CTFontCollectionCreateMatchingFontDescriptorsSortedWithCallback as anyptr) as fn(ct_font_collection_t, anyptr, anyptr):core_foundation.cf_array_t
    return call(collection, sort_callback, ref_con)
}

anyptr g_CTFontCollectionCreateMatchingFontDescriptorsWithOptions = null

pub fn ct_font_collection_create_matching_font_descriptors_with_options(ct_font_collection_t collection, core_foundation.cf_dictionary_t options):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCollectionCreateMatchingFontDescriptorsWithOptions, LIBRARY, 'CTFontCollectionCreateMatchingFontDescriptorsWithOptions')
    var call = (&g_CTFontCollectionCreateMatchingFontDescriptorsWithOptions as anyptr) as fn(ct_font_collection_t, core_foundation.cf_dictionary_t):core_foundation.cf_array_t
    return call(collection, options)
}

anyptr g_CTFontCollectionCreateMatchingFontDescriptorsForFamily = null

pub fn ct_font_collection_create_matching_font_descriptors_for_family(ct_font_collection_t collection, core_foundation.cf_string_t family_name, core_foundation.cf_dictionary_t options):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCollectionCreateMatchingFontDescriptorsForFamily, LIBRARY, 'CTFontCollectionCreateMatchingFontDescriptorsForFamily')
    var call = (&g_CTFontCollectionCreateMatchingFontDescriptorsForFamily as anyptr) as fn(ct_font_collection_t, core_foundation.cf_string_t, core_foundation.cf_dictionary_t):core_foundation.cf_array_t
    return call(collection, family_name, options)
}

anyptr g_CTFontCollectionCopyFontAttribute = null

pub fn ct_font_collection_copy_font_attribute(ct_font_collection_t collection, core_foundation.cf_string_t attribute_name, ct_font_collection_copy_options_t options):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCollectionCopyFontAttribute, LIBRARY, 'CTFontCollectionCopyFontAttribute')
    var call = (&g_CTFontCollectionCopyFontAttribute as anyptr) as fn(ct_font_collection_t, core_foundation.cf_string_t, ct_font_collection_copy_options_t):core_foundation.cf_array_t
    return call(collection, attribute_name, options)
}

anyptr g_CTFontCollectionCopyFontAttributes = null

pub fn ct_font_collection_copy_font_attributes(ct_font_collection_t collection, core_foundation.cf_set_t attribute_names, ct_font_collection_copy_options_t options):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontCollectionCopyFontAttributes, LIBRARY, 'CTFontCollectionCopyFontAttributes')
    var call = (&g_CTFontCollectionCopyFontAttributes as anyptr) as fn(ct_font_collection_t, core_foundation.cf_set_t, ct_font_collection_copy_options_t):core_foundation.cf_array_t
    return call(collection, attribute_names, options)
}

anyptr g_kCTFontManagerErrorDomain = null

pub fn ct_font_manager_error_domain():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontManagerErrorDomain, LIBRARY, 'kCTFontManagerErrorDomain') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFontManagerErrorFontURLsKey = null

pub fn ct_font_manager_error_font_urls_key():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontManagerErrorFontURLsKey, LIBRARY, 'kCTFontManagerErrorFontURLsKey') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontManagerCopyAvailablePostScriptNames = null

pub fn ct_font_manager_copy_available_post_script_names():core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontManagerCopyAvailablePostScriptNames, LIBRARY, 'CTFontManagerCopyAvailablePostScriptNames')
    var call = (&g_CTFontManagerCopyAvailablePostScriptNames as anyptr) as fn():core_foundation.cf_array_t
    return call()
}

anyptr g_CTFontManagerCopyAvailableFontFamilyNames = null

pub fn ct_font_manager_copy_available_font_family_names():core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontManagerCopyAvailableFontFamilyNames, LIBRARY, 'CTFontManagerCopyAvailableFontFamilyNames')
    var call = (&g_CTFontManagerCopyAvailableFontFamilyNames as anyptr) as fn():core_foundation.cf_array_t
    return call()
}

anyptr g_CTFontManagerCopyAvailableFontURLs = null

pub fn ct_font_manager_copy_available_font_urls():core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontManagerCopyAvailableFontURLs, LIBRARY, 'CTFontManagerCopyAvailableFontURLs')
    var call = (&g_CTFontManagerCopyAvailableFontURLs as anyptr) as fn():core_foundation.cf_array_t
    return call()
}

anyptr g_CTFontManagerCompareFontFamilyNames = null

pub fn ct_font_manager_compare_font_family_names(anyptr family1, anyptr family2, anyptr context):core_foundation.cf_comparison_result_t {
    objc.cached_symbol(&g_CTFontManagerCompareFontFamilyNames, LIBRARY, 'CTFontManagerCompareFontFamilyNames')
    var call = (&g_CTFontManagerCompareFontFamilyNames as anyptr) as fn(anyptr, anyptr, anyptr):core_foundation.cf_comparison_result_t
    return call(family1, family2, context)
}

anyptr g_CTFontManagerCreateFontDescriptorsFromURL = null

pub fn ct_font_manager_create_font_descriptors_from_url(core_foundation.cf_url_t file_url):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontManagerCreateFontDescriptorsFromURL, LIBRARY, 'CTFontManagerCreateFontDescriptorsFromURL')
    var call = (&g_CTFontManagerCreateFontDescriptorsFromURL as anyptr) as fn(core_foundation.cf_url_t):core_foundation.cf_array_t
    return call(file_url)
}

anyptr g_CTFontManagerCreateFontDescriptorFromData = null

pub fn ct_font_manager_create_font_descriptor_from_data(core_foundation.cf_data_t data):ct_font_descriptor_t {
    objc.cached_symbol(&g_CTFontManagerCreateFontDescriptorFromData, LIBRARY, 'CTFontManagerCreateFontDescriptorFromData')
    var call = (&g_CTFontManagerCreateFontDescriptorFromData as anyptr) as fn(core_foundation.cf_data_t):ct_font_descriptor_t
    return call(data)
}

anyptr g_CTFontManagerCreateFontDescriptorsFromData = null

pub fn ct_font_manager_create_font_descriptors_from_data(core_foundation.cf_data_t data):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFontManagerCreateFontDescriptorsFromData, LIBRARY, 'CTFontManagerCreateFontDescriptorsFromData')
    var call = (&g_CTFontManagerCreateFontDescriptorsFromData as anyptr) as fn(core_foundation.cf_data_t):core_foundation.cf_array_t
    return call(data)
}

anyptr g_CTFontManagerRegisterFontsForURL = null

pub fn ct_font_manager_register_fonts_for_url(core_foundation.cf_url_t font_url, ct_font_manager_scope_t scope, ptr<core_foundation.cf_error_t> error):bool {
    objc.cached_symbol(&g_CTFontManagerRegisterFontsForURL, LIBRARY, 'CTFontManagerRegisterFontsForURL')
    var call = (&g_CTFontManagerRegisterFontsForURL as anyptr) as fn(core_foundation.cf_url_t, ct_font_manager_scope_t, ptr<core_foundation.cf_error_t>):bool
    return call(font_url, scope, error)
}

anyptr g_CTFontManagerUnregisterFontsForURL = null

pub fn ct_font_manager_unregister_fonts_for_url(core_foundation.cf_url_t font_url, ct_font_manager_scope_t scope, ptr<core_foundation.cf_error_t> error):bool {
    objc.cached_symbol(&g_CTFontManagerUnregisterFontsForURL, LIBRARY, 'CTFontManagerUnregisterFontsForURL')
    var call = (&g_CTFontManagerUnregisterFontsForURL as anyptr) as fn(core_foundation.cf_url_t, ct_font_manager_scope_t, ptr<core_foundation.cf_error_t>):bool
    return call(font_url, scope, error)
}

anyptr g_CTFontManagerRegisterGraphicsFont = null

pub fn ct_font_manager_register_graphics_font(core_graphics.cg_font_t font, ptr<core_foundation.cf_error_t> error):bool {
    objc.cached_symbol(&g_CTFontManagerRegisterGraphicsFont, LIBRARY, 'CTFontManagerRegisterGraphicsFont')
    var call = (&g_CTFontManagerRegisterGraphicsFont as anyptr) as fn(core_graphics.cg_font_t, ptr<core_foundation.cf_error_t>):bool
    return call(font, error)
}

anyptr g_CTFontManagerUnregisterGraphicsFont = null

pub fn ct_font_manager_unregister_graphics_font(core_graphics.cg_font_t font, ptr<core_foundation.cf_error_t> error):bool {
    objc.cached_symbol(&g_CTFontManagerUnregisterGraphicsFont, LIBRARY, 'CTFontManagerUnregisterGraphicsFont')
    var call = (&g_CTFontManagerUnregisterGraphicsFont as anyptr) as fn(core_graphics.cg_font_t, ptr<core_foundation.cf_error_t>):bool
    return call(font, error)
}

anyptr g_CTFontManagerRegisterFontURLs = null

pub fn ct_font_manager_register_font_urls(core_foundation.cf_array_t font_urls, ct_font_manager_scope_t scope, bool enabled, fn(core_foundation.cf_array_t, bool):bool registration_handler) {
    objc.cached_symbol(&g_CTFontManagerRegisterFontURLs, LIBRARY, 'CTFontManagerRegisterFontURLs')
    var call = (&g_CTFontManagerRegisterFontURLs as anyptr) as fn(core_foundation.cf_array_t, ct_font_manager_scope_t, bool, anyptr):void
    var registration_handler_block = objc.block2(registration_handler, registration_handler)
    call(font_urls, scope, enabled, &registration_handler_block as anyptr)
}

anyptr g_CTFontManagerUnregisterFontURLs = null

pub fn ct_font_manager_unregister_font_urls(core_foundation.cf_array_t font_urls, ct_font_manager_scope_t scope, fn(core_foundation.cf_array_t, bool):bool registration_handler) {
    objc.cached_symbol(&g_CTFontManagerUnregisterFontURLs, LIBRARY, 'CTFontManagerUnregisterFontURLs')
    var call = (&g_CTFontManagerUnregisterFontURLs as anyptr) as fn(core_foundation.cf_array_t, ct_font_manager_scope_t, anyptr):void
    var registration_handler_block = objc.block2(registration_handler, registration_handler)
    call(font_urls, scope, &registration_handler_block as anyptr)
}

anyptr g_CTFontManagerRegisterFontDescriptors = null

pub fn ct_font_manager_register_font_descriptors(core_foundation.cf_array_t font_descriptors, ct_font_manager_scope_t scope, bool enabled, fn(core_foundation.cf_array_t, bool):bool registration_handler) {
    objc.cached_symbol(&g_CTFontManagerRegisterFontDescriptors, LIBRARY, 'CTFontManagerRegisterFontDescriptors')
    var call = (&g_CTFontManagerRegisterFontDescriptors as anyptr) as fn(core_foundation.cf_array_t, ct_font_manager_scope_t, bool, anyptr):void
    var registration_handler_block = objc.block2(registration_handler, registration_handler)
    call(font_descriptors, scope, enabled, &registration_handler_block as anyptr)
}

anyptr g_CTFontManagerUnregisterFontDescriptors = null

pub fn ct_font_manager_unregister_font_descriptors(core_foundation.cf_array_t font_descriptors, ct_font_manager_scope_t scope, fn(core_foundation.cf_array_t, bool):bool registration_handler) {
    objc.cached_symbol(&g_CTFontManagerUnregisterFontDescriptors, LIBRARY, 'CTFontManagerUnregisterFontDescriptors')
    var call = (&g_CTFontManagerUnregisterFontDescriptors as anyptr) as fn(core_foundation.cf_array_t, ct_font_manager_scope_t, anyptr):void
    var registration_handler_block = objc.block2(registration_handler, registration_handler)
    call(font_descriptors, scope, &registration_handler_block as anyptr)
}

anyptr g_CTFontManagerEnableFontDescriptors = null

pub fn ct_font_manager_enable_font_descriptors(core_foundation.cf_array_t descriptors, bool enable) {
    objc.cached_symbol(&g_CTFontManagerEnableFontDescriptors, LIBRARY, 'CTFontManagerEnableFontDescriptors')
    var call = (&g_CTFontManagerEnableFontDescriptors as anyptr) as fn(core_foundation.cf_array_t, bool):void
    call(descriptors, enable)
}

anyptr g_CTFontManagerGetScopeForURL = null

pub fn ct_font_manager_get_scope_for_url(core_foundation.cf_url_t font_url):ct_font_manager_scope_t {
    objc.cached_symbol(&g_CTFontManagerGetScopeForURL, LIBRARY, 'CTFontManagerGetScopeForURL')
    var call = (&g_CTFontManagerGetScopeForURL as anyptr) as fn(core_foundation.cf_url_t):ct_font_manager_scope_t
    return call(font_url)
}

anyptr g_CTFontManagerIsSupportedFont = null

pub fn ct_font_manager_is_supported_font(core_foundation.cf_url_t font_url):bool {
    objc.cached_symbol(&g_CTFontManagerIsSupportedFont, LIBRARY, 'CTFontManagerIsSupportedFont')
    var call = (&g_CTFontManagerIsSupportedFont as anyptr) as fn(core_foundation.cf_url_t):bool
    return call(font_url)
}

anyptr g_kCTFontManagerBundleIdentifier = null

pub fn ct_font_manager_bundle_identifier():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontManagerBundleIdentifier, LIBRARY, 'kCTFontManagerBundleIdentifier') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFontManagerSetAutoActivationSetting = null

pub fn ct_font_manager_set_auto_activation_setting(core_foundation.cf_string_t bundle_identifier, ct_font_manager_auto_activation_setting_t setting) {
    objc.cached_symbol(&g_CTFontManagerSetAutoActivationSetting, LIBRARY, 'CTFontManagerSetAutoActivationSetting')
    var call = (&g_CTFontManagerSetAutoActivationSetting as anyptr) as fn(core_foundation.cf_string_t, ct_font_manager_auto_activation_setting_t):void
    call(bundle_identifier, setting)
}

anyptr g_CTFontManagerGetAutoActivationSetting = null

pub fn ct_font_manager_get_auto_activation_setting(core_foundation.cf_string_t bundle_identifier):ct_font_manager_auto_activation_setting_t {
    objc.cached_symbol(&g_CTFontManagerGetAutoActivationSetting, LIBRARY, 'CTFontManagerGetAutoActivationSetting')
    var call = (&g_CTFontManagerGetAutoActivationSetting as anyptr) as fn(core_foundation.cf_string_t):ct_font_manager_auto_activation_setting_t
    return call(bundle_identifier)
}

anyptr g_kCTFontManagerRegisteredFontsChangedNotification = null

pub fn ct_font_manager_registered_fonts_changed_notification():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontManagerRegisteredFontsChangedNotification, LIBRARY, 'kCTFontManagerRegisteredFontsChangedNotification') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFrameGetTypeID = null

pub fn ct_frame_get_type_id():u64 {
    objc.cached_symbol(&g_CTFrameGetTypeID, LIBRARY, 'CTFrameGetTypeID')
    var call = (&g_CTFrameGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCTFrameProgressionAttributeName = null

pub fn ct_frame_progression_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFrameProgressionAttributeName, LIBRARY, 'kCTFrameProgressionAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFramePathFillRuleAttributeName = null

pub fn ct_frame_path_fill_rule_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFramePathFillRuleAttributeName, LIBRARY, 'kCTFramePathFillRuleAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFramePathWidthAttributeName = null

pub fn ct_frame_path_width_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFramePathWidthAttributeName, LIBRARY, 'kCTFramePathWidthAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFrameClippingPathsAttributeName = null

pub fn ct_frame_clipping_paths_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFrameClippingPathsAttributeName, LIBRARY, 'kCTFrameClippingPathsAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTFramePathClippingPathAttributeName = null

pub fn ct_frame_path_clipping_path_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFramePathClippingPathAttributeName, LIBRARY, 'kCTFramePathClippingPathAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTFrameGetStringRange = null

pub fn ct_frame_get_string_range(ct_frame_t frame):core_foundation.cf_range_t {
    objc.cached_symbol(&g_CTFrameGetStringRange, LIBRARY, 'CTFrameGetStringRange')
    var call = (&g_CTFrameGetStringRange as anyptr) as fn(ct_frame_t):core_foundation.cf_range_t
    return call(frame)
}

anyptr g_CTFrameGetVisibleStringRange = null

pub fn ct_frame_get_visible_string_range(ct_frame_t frame):core_foundation.cf_range_t {
    objc.cached_symbol(&g_CTFrameGetVisibleStringRange, LIBRARY, 'CTFrameGetVisibleStringRange')
    var call = (&g_CTFrameGetVisibleStringRange as anyptr) as fn(ct_frame_t):core_foundation.cf_range_t
    return call(frame)
}

anyptr g_CTFrameGetPath = null

pub fn ct_frame_get_path(ct_frame_t frame):core_graphics.cg_path_t {
    objc.cached_symbol(&g_CTFrameGetPath, LIBRARY, 'CTFrameGetPath')
    var call = (&g_CTFrameGetPath as anyptr) as fn(ct_frame_t):core_graphics.cg_path_t
    return call(frame)
}

anyptr g_CTFrameGetFrameAttributes = null

pub fn ct_frame_get_frame_attributes(ct_frame_t frame):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CTFrameGetFrameAttributes, LIBRARY, 'CTFrameGetFrameAttributes')
    var call = (&g_CTFrameGetFrameAttributes as anyptr) as fn(ct_frame_t):core_foundation.cf_dictionary_t
    return call(frame)
}

anyptr g_CTFrameGetLines = null

pub fn ct_frame_get_lines(ct_frame_t frame):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTFrameGetLines, LIBRARY, 'CTFrameGetLines')
    var call = (&g_CTFrameGetLines as anyptr) as fn(ct_frame_t):core_foundation.cf_array_t
    return call(frame)
}

anyptr g_CTFrameGetLineOrigins = null

pub fn ct_frame_get_line_origins(ct_frame_t frame, core_foundation.cf_range_t range, ptr<objc.point_t> origins) {
    objc.cached_symbol(&g_CTFrameGetLineOrigins, LIBRARY, 'CTFrameGetLineOrigins')
    var call = (&g_CTFrameGetLineOrigins as anyptr) as fn(ct_frame_t, core_foundation.cf_range_t, ptr<objc.point_t>):void
    call(frame, range, origins)
}

anyptr g_CTFrameDraw = null

pub fn ct_frame_draw(ct_frame_t frame, core_graphics.cg_context_t context) {
    objc.cached_symbol(&g_CTFrameDraw, LIBRARY, 'CTFrameDraw')
    var call = (&g_CTFrameDraw as anyptr) as fn(ct_frame_t, core_graphics.cg_context_t):void
    call(frame, context)
}

anyptr g_CTLineGetTypeID = null

pub fn ct_line_get_type_id():u64 {
    objc.cached_symbol(&g_CTLineGetTypeID, LIBRARY, 'CTLineGetTypeID')
    var call = (&g_CTLineGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CTLineCreateWithAttributedString = null

pub fn ct_line_create_with_attributed_string(core_foundation.cf_attributed_string_t attr_string):ct_line_t {
    objc.cached_symbol(&g_CTLineCreateWithAttributedString, LIBRARY, 'CTLineCreateWithAttributedString')
    var call = (&g_CTLineCreateWithAttributedString as anyptr) as fn(core_foundation.cf_attributed_string_t):ct_line_t
    return call(attr_string)
}

anyptr g_CTLineCreateTruncatedLine = null

pub fn ct_line_create_truncated_line(ct_line_t line, f64 width, ct_line_truncation_type_t truncation_type, ct_line_t truncation_token):ct_line_t {
    objc.cached_symbol(&g_CTLineCreateTruncatedLine, LIBRARY, 'CTLineCreateTruncatedLine')
    var call = (&g_CTLineCreateTruncatedLine as anyptr) as fn(ct_line_t, f64, ct_line_truncation_type_t, ct_line_t):ct_line_t
    return call(line, width, truncation_type, truncation_token)
}

anyptr g_CTLineCreateJustifiedLine = null

pub fn ct_line_create_justified_line(ct_line_t line, f64 justification_factor, f64 justification_width):ct_line_t {
    objc.cached_symbol(&g_CTLineCreateJustifiedLine, LIBRARY, 'CTLineCreateJustifiedLine')
    var call = (&g_CTLineCreateJustifiedLine as anyptr) as fn(ct_line_t, f64, f64):ct_line_t
    return call(line, justification_factor, justification_width)
}

anyptr g_CTLineGetGlyphCount = null

pub fn ct_line_get_glyph_count(ct_line_t line):int {
    objc.cached_symbol(&g_CTLineGetGlyphCount, LIBRARY, 'CTLineGetGlyphCount')
    var call = (&g_CTLineGetGlyphCount as anyptr) as fn(ct_line_t):int
    return call(line)
}

anyptr g_CTLineGetGlyphRuns = null

pub fn ct_line_get_glyph_runs(ct_line_t line):core_foundation.cf_array_t {
    objc.cached_symbol(&g_CTLineGetGlyphRuns, LIBRARY, 'CTLineGetGlyphRuns')
    var call = (&g_CTLineGetGlyphRuns as anyptr) as fn(ct_line_t):core_foundation.cf_array_t
    return call(line)
}

anyptr g_CTLineGetStringRange = null

pub fn ct_line_get_string_range(ct_line_t line):core_foundation.cf_range_t {
    objc.cached_symbol(&g_CTLineGetStringRange, LIBRARY, 'CTLineGetStringRange')
    var call = (&g_CTLineGetStringRange as anyptr) as fn(ct_line_t):core_foundation.cf_range_t
    return call(line)
}

anyptr g_CTLineGetPenOffsetForFlush = null

pub fn ct_line_get_pen_offset_for_flush(ct_line_t line, f64 flush_factor, f64 flush_width):f64 {
    objc.cached_symbol(&g_CTLineGetPenOffsetForFlush, LIBRARY, 'CTLineGetPenOffsetForFlush')
    var call = (&g_CTLineGetPenOffsetForFlush as anyptr) as fn(ct_line_t, f64, f64):f64
    return call(line, flush_factor, flush_width)
}

anyptr g_CTLineDraw = null

pub fn ct_line_draw(ct_line_t line, core_graphics.cg_context_t context) {
    objc.cached_symbol(&g_CTLineDraw, LIBRARY, 'CTLineDraw')
    var call = (&g_CTLineDraw as anyptr) as fn(ct_line_t, core_graphics.cg_context_t):void
    call(line, context)
}

anyptr g_CTLineGetTypographicBounds = null

pub fn ct_line_get_typographic_bounds(ct_line_t line, ptr<f64> ascent, ptr<f64> descent, ptr<f64> leading):f64 {
    objc.cached_symbol(&g_CTLineGetTypographicBounds, LIBRARY, 'CTLineGetTypographicBounds')
    var call = (&g_CTLineGetTypographicBounds as anyptr) as fn(ct_line_t, ptr<f64>, ptr<f64>, ptr<f64>):f64
    return call(line, ascent, descent, leading)
}

anyptr g_CTLineGetBoundsWithOptions = null

pub fn ct_line_get_bounds_with_options(ct_line_t line, ct_line_bounds_options_t options):objc.rect_t {
    objc.cached_symbol(&g_CTLineGetBoundsWithOptions, LIBRARY, 'CTLineGetBoundsWithOptions')
    var call = (&g_CTLineGetBoundsWithOptions as anyptr) as fn(ct_line_t, ct_line_bounds_options_t):objc.rect_t
    return call(line, options)
}

anyptr g_CTLineGetTrailingWhitespaceWidth = null

pub fn ct_line_get_trailing_whitespace_width(ct_line_t line):f64 {
    objc.cached_symbol(&g_CTLineGetTrailingWhitespaceWidth, LIBRARY, 'CTLineGetTrailingWhitespaceWidth')
    var call = (&g_CTLineGetTrailingWhitespaceWidth as anyptr) as fn(ct_line_t):f64
    return call(line)
}

anyptr g_CTLineGetImageBounds = null

pub fn ct_line_get_image_bounds(ct_line_t line, core_graphics.cg_context_t context):objc.rect_t {
    objc.cached_symbol(&g_CTLineGetImageBounds, LIBRARY, 'CTLineGetImageBounds')
    var call = (&g_CTLineGetImageBounds as anyptr) as fn(ct_line_t, core_graphics.cg_context_t):objc.rect_t
    return call(line, context)
}

anyptr g_CTLineGetStringIndexForPosition = null

pub fn ct_line_get_string_index_for_position(ct_line_t line, objc.point_t position):int {
    objc.cached_symbol(&g_CTLineGetStringIndexForPosition, LIBRARY, 'CTLineGetStringIndexForPosition')
    var call = (&g_CTLineGetStringIndexForPosition as anyptr) as fn(ct_line_t, objc.point_t):int
    return call(line, position)
}

anyptr g_CTLineGetOffsetForStringIndex = null

pub fn ct_line_get_offset_for_string_index(ct_line_t line, int char_index, ptr<f64> secondary_offset):f64 {
    objc.cached_symbol(&g_CTLineGetOffsetForStringIndex, LIBRARY, 'CTLineGetOffsetForStringIndex')
    var call = (&g_CTLineGetOffsetForStringIndex as anyptr) as fn(ct_line_t, int, ptr<f64>):f64
    return call(line, char_index, secondary_offset)
}

anyptr g_CTLineEnumerateCaretOffsets = null

pub fn ct_line_enumerate_caret_offsets(ct_line_t line, fn(f64, int, bool, ptr<bool>):void block) {
    objc.cached_symbol(&g_CTLineEnumerateCaretOffsets, LIBRARY, 'CTLineEnumerateCaretOffsets')
    var call = (&g_CTLineEnumerateCaretOffsets as anyptr) as fn(ct_line_t, anyptr):void
    var block_block = objc.block4(block, block)
    call(line, &block_block as anyptr)
}

anyptr g_CTTypesetterGetTypeID = null

pub fn ct_typesetter_get_type_id():u64 {
    objc.cached_symbol(&g_CTTypesetterGetTypeID, LIBRARY, 'CTTypesetterGetTypeID')
    var call = (&g_CTTypesetterGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCTTypesetterOptionAllowUnboundedLayout = null

pub fn ct_typesetter_option_allow_unbounded_layout():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTTypesetterOptionAllowUnboundedLayout, LIBRARY, 'kCTTypesetterOptionAllowUnboundedLayout') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTTypesetterOptionForcedEmbeddingLevel = null

pub fn ct_typesetter_option_forced_embedding_level():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTTypesetterOptionForcedEmbeddingLevel, LIBRARY, 'kCTTypesetterOptionForcedEmbeddingLevel') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTTypesetterCreateWithAttributedString = null

pub fn ct_typesetter_create_with_attributed_string(core_foundation.cf_attributed_string_t string_):ct_typesetter_t {
    objc.cached_symbol(&g_CTTypesetterCreateWithAttributedString, LIBRARY, 'CTTypesetterCreateWithAttributedString')
    var call = (&g_CTTypesetterCreateWithAttributedString as anyptr) as fn(core_foundation.cf_attributed_string_t):ct_typesetter_t
    return call(string_)
}

anyptr g_CTTypesetterCreateWithAttributedStringAndOptions = null

pub fn ct_typesetter_create_with_attributed_string_and_options(core_foundation.cf_attributed_string_t string_, core_foundation.cf_dictionary_t options):ct_typesetter_t {
    objc.cached_symbol(&g_CTTypesetterCreateWithAttributedStringAndOptions, LIBRARY, 'CTTypesetterCreateWithAttributedStringAndOptions')
    var call = (&g_CTTypesetterCreateWithAttributedStringAndOptions as anyptr) as fn(core_foundation.cf_attributed_string_t, core_foundation.cf_dictionary_t):ct_typesetter_t
    return call(string_, options)
}

anyptr g_CTTypesetterCreateLineWithOffset = null

pub fn ct_typesetter_create_line_with_offset(ct_typesetter_t typesetter, core_foundation.cf_range_t string_range, f64 offset):ct_line_t {
    objc.cached_symbol(&g_CTTypesetterCreateLineWithOffset, LIBRARY, 'CTTypesetterCreateLineWithOffset')
    var call = (&g_CTTypesetterCreateLineWithOffset as anyptr) as fn(ct_typesetter_t, core_foundation.cf_range_t, f64):ct_line_t
    return call(typesetter, string_range, offset)
}

anyptr g_CTTypesetterCreateLine = null

pub fn ct_typesetter_create_line(ct_typesetter_t typesetter, core_foundation.cf_range_t string_range):ct_line_t {
    objc.cached_symbol(&g_CTTypesetterCreateLine, LIBRARY, 'CTTypesetterCreateLine')
    var call = (&g_CTTypesetterCreateLine as anyptr) as fn(ct_typesetter_t, core_foundation.cf_range_t):ct_line_t
    return call(typesetter, string_range)
}

anyptr g_CTTypesetterSuggestLineBreakWithOffset = null

pub fn ct_typesetter_suggest_line_break_with_offset(ct_typesetter_t typesetter, int start_index, f64 width, f64 offset):int {
    objc.cached_symbol(&g_CTTypesetterSuggestLineBreakWithOffset, LIBRARY, 'CTTypesetterSuggestLineBreakWithOffset')
    var call = (&g_CTTypesetterSuggestLineBreakWithOffset as anyptr) as fn(ct_typesetter_t, int, f64, f64):int
    return call(typesetter, start_index, width, offset)
}

anyptr g_CTTypesetterSuggestLineBreak = null

pub fn ct_typesetter_suggest_line_break(ct_typesetter_t typesetter, int start_index, f64 width):int {
    objc.cached_symbol(&g_CTTypesetterSuggestLineBreak, LIBRARY, 'CTTypesetterSuggestLineBreak')
    var call = (&g_CTTypesetterSuggestLineBreak as anyptr) as fn(ct_typesetter_t, int, f64):int
    return call(typesetter, start_index, width)
}

anyptr g_CTTypesetterSuggestClusterBreakWithOffset = null

pub fn ct_typesetter_suggest_cluster_break_with_offset(ct_typesetter_t typesetter, int start_index, f64 width, f64 offset):int {
    objc.cached_symbol(&g_CTTypesetterSuggestClusterBreakWithOffset, LIBRARY, 'CTTypesetterSuggestClusterBreakWithOffset')
    var call = (&g_CTTypesetterSuggestClusterBreakWithOffset as anyptr) as fn(ct_typesetter_t, int, f64, f64):int
    return call(typesetter, start_index, width, offset)
}

anyptr g_CTTypesetterSuggestClusterBreak = null

pub fn ct_typesetter_suggest_cluster_break(ct_typesetter_t typesetter, int start_index, f64 width):int {
    objc.cached_symbol(&g_CTTypesetterSuggestClusterBreak, LIBRARY, 'CTTypesetterSuggestClusterBreak')
    var call = (&g_CTTypesetterSuggestClusterBreak as anyptr) as fn(ct_typesetter_t, int, f64):int
    return call(typesetter, start_index, width)
}

anyptr g_CTFramesetterGetTypeID = null

pub fn ct_framesetter_get_type_id():u64 {
    objc.cached_symbol(&g_CTFramesetterGetTypeID, LIBRARY, 'CTFramesetterGetTypeID')
    var call = (&g_CTFramesetterGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CTFramesetterCreateWithTypesetter = null

pub fn ct_framesetter_create_with_typesetter(ct_typesetter_t typesetter):ct_framesetter_t {
    objc.cached_symbol(&g_CTFramesetterCreateWithTypesetter, LIBRARY, 'CTFramesetterCreateWithTypesetter')
    var call = (&g_CTFramesetterCreateWithTypesetter as anyptr) as fn(ct_typesetter_t):ct_framesetter_t
    return call(typesetter)
}

anyptr g_CTFramesetterCreateWithAttributedString = null

pub fn ct_framesetter_create_with_attributed_string(core_foundation.cf_attributed_string_t attr_string):ct_framesetter_t {
    objc.cached_symbol(&g_CTFramesetterCreateWithAttributedString, LIBRARY, 'CTFramesetterCreateWithAttributedString')
    var call = (&g_CTFramesetterCreateWithAttributedString as anyptr) as fn(core_foundation.cf_attributed_string_t):ct_framesetter_t
    return call(attr_string)
}

anyptr g_CTFramesetterCreateFrame = null

pub fn ct_framesetter_create_frame(ct_framesetter_t framesetter, core_foundation.cf_range_t string_range, core_graphics.cg_path_t path, core_foundation.cf_dictionary_t frame_attributes):ct_frame_t {
    objc.cached_symbol(&g_CTFramesetterCreateFrame, LIBRARY, 'CTFramesetterCreateFrame')
    var call = (&g_CTFramesetterCreateFrame as anyptr) as fn(ct_framesetter_t, core_foundation.cf_range_t, core_graphics.cg_path_t, core_foundation.cf_dictionary_t):ct_frame_t
    return call(framesetter, string_range, path, frame_attributes)
}

anyptr g_CTFramesetterGetTypesetter = null

pub fn ct_framesetter_get_typesetter(ct_framesetter_t framesetter):ct_typesetter_t {
    objc.cached_symbol(&g_CTFramesetterGetTypesetter, LIBRARY, 'CTFramesetterGetTypesetter')
    var call = (&g_CTFramesetterGetTypesetter as anyptr) as fn(ct_framesetter_t):ct_typesetter_t
    return call(framesetter)
}

anyptr g_CTFramesetterSuggestFrameSizeWithConstraints = null

pub fn ct_framesetter_suggest_frame_size_with_constraints(ct_framesetter_t framesetter, core_foundation.cf_range_t string_range, core_foundation.cf_dictionary_t frame_attributes, objc.size_t constraints, ptr<core_foundation.cf_range_t> fit_range):objc.size_t {
    objc.cached_symbol(&g_CTFramesetterSuggestFrameSizeWithConstraints, LIBRARY, 'CTFramesetterSuggestFrameSizeWithConstraints')
    var call = (&g_CTFramesetterSuggestFrameSizeWithConstraints as anyptr) as fn(ct_framesetter_t, core_foundation.cf_range_t, core_foundation.cf_dictionary_t, objc.size_t, ptr<core_foundation.cf_range_t>):objc.size_t
    return call(framesetter, string_range, frame_attributes, constraints, fit_range)
}

anyptr g_CTGlyphInfoGetTypeID = null

pub fn ct_glyph_info_get_type_id():u64 {
    objc.cached_symbol(&g_CTGlyphInfoGetTypeID, LIBRARY, 'CTGlyphInfoGetTypeID')
    var call = (&g_CTGlyphInfoGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CTGlyphInfoCreateWithGlyphName = null

pub fn ct_glyph_info_create_with_glyph_name(core_foundation.cf_string_t glyph_name, ct_font_t font, core_foundation.cf_string_t base_string):ct_glyph_info_t {
    objc.cached_symbol(&g_CTGlyphInfoCreateWithGlyphName, LIBRARY, 'CTGlyphInfoCreateWithGlyphName')
    var call = (&g_CTGlyphInfoCreateWithGlyphName as anyptr) as fn(core_foundation.cf_string_t, ct_font_t, core_foundation.cf_string_t):ct_glyph_info_t
    return call(glyph_name, font, base_string)
}

anyptr g_CTGlyphInfoCreateWithGlyph = null

pub fn ct_glyph_info_create_with_glyph(u16 glyph, ct_font_t font, core_foundation.cf_string_t base_string):ct_glyph_info_t {
    objc.cached_symbol(&g_CTGlyphInfoCreateWithGlyph, LIBRARY, 'CTGlyphInfoCreateWithGlyph')
    var call = (&g_CTGlyphInfoCreateWithGlyph as anyptr) as fn(u16, ct_font_t, core_foundation.cf_string_t):ct_glyph_info_t
    return call(glyph, font, base_string)
}

anyptr g_CTGlyphInfoCreateWithCharacterIdentifier = null

pub fn ct_glyph_info_create_with_character_identifier(u16 cid, ct_character_collection_t collection, core_foundation.cf_string_t base_string):ct_glyph_info_t {
    objc.cached_symbol(&g_CTGlyphInfoCreateWithCharacterIdentifier, LIBRARY, 'CTGlyphInfoCreateWithCharacterIdentifier')
    var call = (&g_CTGlyphInfoCreateWithCharacterIdentifier as anyptr) as fn(u16, ct_character_collection_t, core_foundation.cf_string_t):ct_glyph_info_t
    return call(cid, collection, base_string)
}

anyptr g_CTGlyphInfoGetGlyphName = null

pub fn ct_glyph_info_get_glyph_name(ct_glyph_info_t glyph_info):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTGlyphInfoGetGlyphName, LIBRARY, 'CTGlyphInfoGetGlyphName')
    var call = (&g_CTGlyphInfoGetGlyphName as anyptr) as fn(ct_glyph_info_t):core_foundation.cf_string_t
    return call(glyph_info)
}

anyptr g_CTGlyphInfoGetGlyph = null

pub fn ct_glyph_info_get_glyph(ct_glyph_info_t glyph_info):u16 {
    objc.cached_symbol(&g_CTGlyphInfoGetGlyph, LIBRARY, 'CTGlyphInfoGetGlyph')
    var call = (&g_CTGlyphInfoGetGlyph as anyptr) as fn(ct_glyph_info_t):u16
    return call(glyph_info)
}

anyptr g_CTGlyphInfoGetCharacterIdentifier = null

pub fn ct_glyph_info_get_character_identifier(ct_glyph_info_t glyph_info):u16 {
    objc.cached_symbol(&g_CTGlyphInfoGetCharacterIdentifier, LIBRARY, 'CTGlyphInfoGetCharacterIdentifier')
    var call = (&g_CTGlyphInfoGetCharacterIdentifier as anyptr) as fn(ct_glyph_info_t):u16
    return call(glyph_info)
}

anyptr g_CTGlyphInfoGetCharacterCollection = null

pub fn ct_glyph_info_get_character_collection(ct_glyph_info_t glyph_info):ct_character_collection_t {
    objc.cached_symbol(&g_CTGlyphInfoGetCharacterCollection, LIBRARY, 'CTGlyphInfoGetCharacterCollection')
    var call = (&g_CTGlyphInfoGetCharacterCollection as anyptr) as fn(ct_glyph_info_t):ct_character_collection_t
    return call(glyph_info)
}

anyptr g_CTParagraphStyleGetTypeID = null

pub fn ct_paragraph_style_get_type_id():u64 {
    objc.cached_symbol(&g_CTParagraphStyleGetTypeID, LIBRARY, 'CTParagraphStyleGetTypeID')
    var call = (&g_CTParagraphStyleGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CTParagraphStyleCreate = null

pub fn ct_paragraph_style_create(ptr<ct_paragraph_style_setting_t> settings, u64 setting_count):ct_paragraph_style_t {
    objc.cached_symbol(&g_CTParagraphStyleCreate, LIBRARY, 'CTParagraphStyleCreate')
    var call = (&g_CTParagraphStyleCreate as anyptr) as fn(ptr<ct_paragraph_style_setting_t>, u64):ct_paragraph_style_t
    return call(settings, setting_count)
}

anyptr g_CTParagraphStyleCreateCopy = null

pub fn ct_paragraph_style_create_copy(ct_paragraph_style_t paragraph_style):ct_paragraph_style_t {
    objc.cached_symbol(&g_CTParagraphStyleCreateCopy, LIBRARY, 'CTParagraphStyleCreateCopy')
    var call = (&g_CTParagraphStyleCreateCopy as anyptr) as fn(ct_paragraph_style_t):ct_paragraph_style_t
    return call(paragraph_style)
}

anyptr g_CTParagraphStyleGetValueForSpecifier = null

pub fn ct_paragraph_style_get_value_for_specifier(ct_paragraph_style_t paragraph_style, ct_paragraph_style_specifier_t spec, u64 value_buffer_size, anyptr value_buffer):bool {
    objc.cached_symbol(&g_CTParagraphStyleGetValueForSpecifier, LIBRARY, 'CTParagraphStyleGetValueForSpecifier')
    var call = (&g_CTParagraphStyleGetValueForSpecifier as anyptr) as fn(ct_paragraph_style_t, ct_paragraph_style_specifier_t, u64, anyptr):bool
    return call(paragraph_style, spec, value_buffer_size, value_buffer)
}

anyptr g_CTRubyAnnotationGetTypeID = null

pub fn ct_ruby_annotation_get_type_id():u64 {
    objc.cached_symbol(&g_CTRubyAnnotationGetTypeID, LIBRARY, 'CTRubyAnnotationGetTypeID')
    var call = (&g_CTRubyAnnotationGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CTRubyAnnotationCreate = null

pub fn ct_ruby_annotation_create(ct_ruby_alignment_t alignment, ct_ruby_overhang_t overhang, f64 size_factor, ptr<core_foundation.cf_string_t> text):ct_ruby_annotation_t {
    objc.cached_symbol(&g_CTRubyAnnotationCreate, LIBRARY, 'CTRubyAnnotationCreate')
    var call = (&g_CTRubyAnnotationCreate as anyptr) as fn(ct_ruby_alignment_t, ct_ruby_overhang_t, f64, ptr<core_foundation.cf_string_t>):ct_ruby_annotation_t
    return call(alignment, overhang, size_factor, text)
}

anyptr g_kCTRubyAnnotationSizeFactorAttributeName = null

pub fn ct_ruby_annotation_size_factor_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTRubyAnnotationSizeFactorAttributeName, LIBRARY, 'kCTRubyAnnotationSizeFactorAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTRubyAnnotationScaleToFitAttributeName = null

pub fn ct_ruby_annotation_scale_to_fit_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTRubyAnnotationScaleToFitAttributeName, LIBRARY, 'kCTRubyAnnotationScaleToFitAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTRubyAnnotationCreateWithAttributes = null

pub fn ct_ruby_annotation_create_with_attributes(ct_ruby_alignment_t alignment, ct_ruby_overhang_t overhang, ct_ruby_position_t position, core_foundation.cf_string_t string_, core_foundation.cf_dictionary_t attributes):ct_ruby_annotation_t {
    objc.cached_symbol(&g_CTRubyAnnotationCreateWithAttributes, LIBRARY, 'CTRubyAnnotationCreateWithAttributes')
    var call = (&g_CTRubyAnnotationCreateWithAttributes as anyptr) as fn(ct_ruby_alignment_t, ct_ruby_overhang_t, ct_ruby_position_t, core_foundation.cf_string_t, core_foundation.cf_dictionary_t):ct_ruby_annotation_t
    return call(alignment, overhang, position, string_, attributes)
}

anyptr g_CTRubyAnnotationCreateCopy = null

pub fn ct_ruby_annotation_create_copy(ct_ruby_annotation_t ruby_annotation):ct_ruby_annotation_t {
    objc.cached_symbol(&g_CTRubyAnnotationCreateCopy, LIBRARY, 'CTRubyAnnotationCreateCopy')
    var call = (&g_CTRubyAnnotationCreateCopy as anyptr) as fn(ct_ruby_annotation_t):ct_ruby_annotation_t
    return call(ruby_annotation)
}

anyptr g_CTRubyAnnotationGetAlignment = null

pub fn ct_ruby_annotation_get_alignment(ct_ruby_annotation_t ruby_annotation):ct_ruby_alignment_t {
    objc.cached_symbol(&g_CTRubyAnnotationGetAlignment, LIBRARY, 'CTRubyAnnotationGetAlignment')
    var call = (&g_CTRubyAnnotationGetAlignment as anyptr) as fn(ct_ruby_annotation_t):ct_ruby_alignment_t
    return call(ruby_annotation)
}

anyptr g_CTRubyAnnotationGetOverhang = null

pub fn ct_ruby_annotation_get_overhang(ct_ruby_annotation_t ruby_annotation):ct_ruby_overhang_t {
    objc.cached_symbol(&g_CTRubyAnnotationGetOverhang, LIBRARY, 'CTRubyAnnotationGetOverhang')
    var call = (&g_CTRubyAnnotationGetOverhang as anyptr) as fn(ct_ruby_annotation_t):ct_ruby_overhang_t
    return call(ruby_annotation)
}

anyptr g_CTRubyAnnotationGetSizeFactor = null

pub fn ct_ruby_annotation_get_size_factor(ct_ruby_annotation_t ruby_annotation):f64 {
    objc.cached_symbol(&g_CTRubyAnnotationGetSizeFactor, LIBRARY, 'CTRubyAnnotationGetSizeFactor')
    var call = (&g_CTRubyAnnotationGetSizeFactor as anyptr) as fn(ct_ruby_annotation_t):f64
    return call(ruby_annotation)
}

anyptr g_CTRubyAnnotationGetTextForPosition = null

pub fn ct_ruby_annotation_get_text_for_position(ct_ruby_annotation_t ruby_annotation, ct_ruby_position_t position):core_foundation.cf_string_t {
    objc.cached_symbol(&g_CTRubyAnnotationGetTextForPosition, LIBRARY, 'CTRubyAnnotationGetTextForPosition')
    var call = (&g_CTRubyAnnotationGetTextForPosition as anyptr) as fn(ct_ruby_annotation_t, ct_ruby_position_t):core_foundation.cf_string_t
    return call(ruby_annotation, position)
}

anyptr g_CTRunGetTypeID = null

pub fn ct_run_get_type_id():u64 {
    objc.cached_symbol(&g_CTRunGetTypeID, LIBRARY, 'CTRunGetTypeID')
    var call = (&g_CTRunGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CTRunGetGlyphCount = null

pub fn ct_run_get_glyph_count(ct_run_t run):int {
    objc.cached_symbol(&g_CTRunGetGlyphCount, LIBRARY, 'CTRunGetGlyphCount')
    var call = (&g_CTRunGetGlyphCount as anyptr) as fn(ct_run_t):int
    return call(run)
}

anyptr g_CTRunGetAttributes = null

pub fn ct_run_get_attributes(ct_run_t run):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CTRunGetAttributes, LIBRARY, 'CTRunGetAttributes')
    var call = (&g_CTRunGetAttributes as anyptr) as fn(ct_run_t):core_foundation.cf_dictionary_t
    return call(run)
}

anyptr g_CTRunGetStatus = null

pub fn ct_run_get_status(ct_run_t run):ct_run_status_t {
    objc.cached_symbol(&g_CTRunGetStatus, LIBRARY, 'CTRunGetStatus')
    var call = (&g_CTRunGetStatus as anyptr) as fn(ct_run_t):ct_run_status_t
    return call(run)
}

anyptr g_CTRunGetGlyphsPtr = null

pub fn ct_run_get_glyphs_ptr(ct_run_t run):ptr<u16> {
    objc.cached_symbol(&g_CTRunGetGlyphsPtr, LIBRARY, 'CTRunGetGlyphsPtr')
    var call = (&g_CTRunGetGlyphsPtr as anyptr) as fn(ct_run_t):ptr<u16>
    return call(run)
}

anyptr g_CTRunGetGlyphs = null

pub fn ct_run_get_glyphs(ct_run_t run, core_foundation.cf_range_t range, ptr<u16> buffer) {
    objc.cached_symbol(&g_CTRunGetGlyphs, LIBRARY, 'CTRunGetGlyphs')
    var call = (&g_CTRunGetGlyphs as anyptr) as fn(ct_run_t, core_foundation.cf_range_t, ptr<u16>):void
    call(run, range, buffer)
}

anyptr g_CTRunGetPositionsPtr = null

pub fn ct_run_get_positions_ptr(ct_run_t run):ptr<objc.point_t> {
    objc.cached_symbol(&g_CTRunGetPositionsPtr, LIBRARY, 'CTRunGetPositionsPtr')
    var call = (&g_CTRunGetPositionsPtr as anyptr) as fn(ct_run_t):ptr<objc.point_t>
    return call(run)
}

anyptr g_CTRunGetPositions = null

pub fn ct_run_get_positions(ct_run_t run, core_foundation.cf_range_t range, ptr<objc.point_t> buffer) {
    objc.cached_symbol(&g_CTRunGetPositions, LIBRARY, 'CTRunGetPositions')
    var call = (&g_CTRunGetPositions as anyptr) as fn(ct_run_t, core_foundation.cf_range_t, ptr<objc.point_t>):void
    call(run, range, buffer)
}

anyptr g_CTRunGetAdvancesPtr = null

pub fn ct_run_get_advances_ptr(ct_run_t run):ptr<objc.size_t> {
    objc.cached_symbol(&g_CTRunGetAdvancesPtr, LIBRARY, 'CTRunGetAdvancesPtr')
    var call = (&g_CTRunGetAdvancesPtr as anyptr) as fn(ct_run_t):ptr<objc.size_t>
    return call(run)
}

anyptr g_CTRunGetAdvances = null

pub fn ct_run_get_advances(ct_run_t run, core_foundation.cf_range_t range, ptr<objc.size_t> buffer) {
    objc.cached_symbol(&g_CTRunGetAdvances, LIBRARY, 'CTRunGetAdvances')
    var call = (&g_CTRunGetAdvances as anyptr) as fn(ct_run_t, core_foundation.cf_range_t, ptr<objc.size_t>):void
    call(run, range, buffer)
}

anyptr g_CTRunGetStringIndicesPtr = null

pub fn ct_run_get_string_indices_ptr(ct_run_t run):ptr<int> {
    objc.cached_symbol(&g_CTRunGetStringIndicesPtr, LIBRARY, 'CTRunGetStringIndicesPtr')
    var call = (&g_CTRunGetStringIndicesPtr as anyptr) as fn(ct_run_t):ptr<int>
    return call(run)
}

anyptr g_CTRunGetStringIndices = null

pub fn ct_run_get_string_indices(ct_run_t run, core_foundation.cf_range_t range, ptr<int> buffer) {
    objc.cached_symbol(&g_CTRunGetStringIndices, LIBRARY, 'CTRunGetStringIndices')
    var call = (&g_CTRunGetStringIndices as anyptr) as fn(ct_run_t, core_foundation.cf_range_t, ptr<int>):void
    call(run, range, buffer)
}

anyptr g_CTRunGetStringRange = null

pub fn ct_run_get_string_range(ct_run_t run):core_foundation.cf_range_t {
    objc.cached_symbol(&g_CTRunGetStringRange, LIBRARY, 'CTRunGetStringRange')
    var call = (&g_CTRunGetStringRange as anyptr) as fn(ct_run_t):core_foundation.cf_range_t
    return call(run)
}

anyptr g_CTRunGetTypographicBounds = null

pub fn ct_run_get_typographic_bounds(ct_run_t run, core_foundation.cf_range_t range, ptr<f64> ascent, ptr<f64> descent, ptr<f64> leading):f64 {
    objc.cached_symbol(&g_CTRunGetTypographicBounds, LIBRARY, 'CTRunGetTypographicBounds')
    var call = (&g_CTRunGetTypographicBounds as anyptr) as fn(ct_run_t, core_foundation.cf_range_t, ptr<f64>, ptr<f64>, ptr<f64>):f64
    return call(run, range, ascent, descent, leading)
}

anyptr g_CTRunGetImageBounds = null

pub fn ct_run_get_image_bounds(ct_run_t run, core_graphics.cg_context_t context, core_foundation.cf_range_t range):objc.rect_t {
    objc.cached_symbol(&g_CTRunGetImageBounds, LIBRARY, 'CTRunGetImageBounds')
    var call = (&g_CTRunGetImageBounds as anyptr) as fn(ct_run_t, core_graphics.cg_context_t, core_foundation.cf_range_t):objc.rect_t
    return call(run, context, range)
}

anyptr g_CTRunGetTextMatrix = null

pub fn ct_run_get_text_matrix(ct_run_t run):core_foundation.cg_affine_transform_t {
    objc.cached_symbol(&g_CTRunGetTextMatrix, LIBRARY, 'CTRunGetTextMatrix')
    var call = (&g_CTRunGetTextMatrix as anyptr) as fn(ct_run_t):core_foundation.cg_affine_transform_t
    return call(run)
}

anyptr g_CTRunGetBaseAdvancesAndOrigins = null

pub fn ct_run_get_base_advances_and_origins(ct_run_t run_ref, core_foundation.cf_range_t range, ptr<objc.size_t> advances_buffer, ptr<objc.point_t> origins_buffer) {
    objc.cached_symbol(&g_CTRunGetBaseAdvancesAndOrigins, LIBRARY, 'CTRunGetBaseAdvancesAndOrigins')
    var call = (&g_CTRunGetBaseAdvancesAndOrigins as anyptr) as fn(ct_run_t, core_foundation.cf_range_t, ptr<objc.size_t>, ptr<objc.point_t>):void
    call(run_ref, range, advances_buffer, origins_buffer)
}

anyptr g_CTRunDraw = null

pub fn ct_run_draw(ct_run_t run, core_graphics.cg_context_t context, core_foundation.cf_range_t range) {
    objc.cached_symbol(&g_CTRunDraw, LIBRARY, 'CTRunDraw')
    var call = (&g_CTRunDraw as anyptr) as fn(ct_run_t, core_graphics.cg_context_t, core_foundation.cf_range_t):void
    call(run, context, range)
}

anyptr g_CTRunDelegateGetTypeID = null

pub fn ct_run_delegate_get_type_id():u64 {
    objc.cached_symbol(&g_CTRunDelegateGetTypeID, LIBRARY, 'CTRunDelegateGetTypeID')
    var call = (&g_CTRunDelegateGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_CTRunDelegateCreate = null

pub fn ct_run_delegate_create(ptr<ct_run_delegate_callbacks_t> callbacks, anyptr ref_con):ct_run_delegate_t {
    objc.cached_symbol(&g_CTRunDelegateCreate, LIBRARY, 'CTRunDelegateCreate')
    var call = (&g_CTRunDelegateCreate as anyptr) as fn(ptr<ct_run_delegate_callbacks_t>, anyptr):ct_run_delegate_t
    return call(callbacks, ref_con)
}

anyptr g_CTRunDelegateGetRefCon = null

pub fn ct_run_delegate_get_ref_con(ct_run_delegate_t run_delegate):anyptr {
    objc.cached_symbol(&g_CTRunDelegateGetRefCon, LIBRARY, 'CTRunDelegateGetRefCon')
    var call = (&g_CTRunDelegateGetRefCon as anyptr) as fn(ct_run_delegate_t):anyptr
    return call(run_delegate)
}

anyptr g_kCTFontAttributeName = null

pub fn ct_font_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTFontAttributeName, LIBRARY, 'kCTFontAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTForegroundColorFromContextAttributeName = null

pub fn ct_foreground_color_from_context_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTForegroundColorFromContextAttributeName, LIBRARY, 'kCTForegroundColorFromContextAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTKernAttributeName = null

pub fn ct_kern_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTKernAttributeName, LIBRARY, 'kCTKernAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTTrackingAttributeName = null

pub fn ct_tracking_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTTrackingAttributeName, LIBRARY, 'kCTTrackingAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTLigatureAttributeName = null

pub fn ct_ligature_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTLigatureAttributeName, LIBRARY, 'kCTLigatureAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTForegroundColorAttributeName = null

pub fn ct_foreground_color_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTForegroundColorAttributeName, LIBRARY, 'kCTForegroundColorAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBackgroundColorAttributeName = null

pub fn ct_background_color_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBackgroundColorAttributeName, LIBRARY, 'kCTBackgroundColorAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTParagraphStyleAttributeName = null

pub fn ct_paragraph_style_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTParagraphStyleAttributeName, LIBRARY, 'kCTParagraphStyleAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTStrokeWidthAttributeName = null

pub fn ct_stroke_width_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTStrokeWidthAttributeName, LIBRARY, 'kCTStrokeWidthAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTStrokeColorAttributeName = null

pub fn ct_stroke_color_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTStrokeColorAttributeName, LIBRARY, 'kCTStrokeColorAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTUnderlineStyleAttributeName = null

pub fn ct_underline_style_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTUnderlineStyleAttributeName, LIBRARY, 'kCTUnderlineStyleAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTSuperscriptAttributeName = null

pub fn ct_superscript_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTSuperscriptAttributeName, LIBRARY, 'kCTSuperscriptAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTUnderlineColorAttributeName = null

pub fn ct_underline_color_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTUnderlineColorAttributeName, LIBRARY, 'kCTUnderlineColorAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTVerticalFormsAttributeName = null

pub fn ct_vertical_forms_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTVerticalFormsAttributeName, LIBRARY, 'kCTVerticalFormsAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTHorizontalInVerticalFormsAttributeName = null

pub fn ct_horizontal_in_vertical_forms_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTHorizontalInVerticalFormsAttributeName, LIBRARY, 'kCTHorizontalInVerticalFormsAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTGlyphInfoAttributeName = null

pub fn ct_glyph_info_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTGlyphInfoAttributeName, LIBRARY, 'kCTGlyphInfoAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTLanguageAttributeName = null

pub fn ct_language_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTLanguageAttributeName, LIBRARY, 'kCTLanguageAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTRunDelegateAttributeName = null

pub fn ct_run_delegate_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTRunDelegateAttributeName, LIBRARY, 'kCTRunDelegateAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineClassAttributeName = null

pub fn ct_baseline_class_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineClassAttributeName, LIBRARY, 'kCTBaselineClassAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineInfoAttributeName = null

pub fn ct_baseline_info_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineInfoAttributeName, LIBRARY, 'kCTBaselineInfoAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineReferenceInfoAttributeName = null

pub fn ct_baseline_reference_info_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineReferenceInfoAttributeName, LIBRARY, 'kCTBaselineReferenceInfoAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTBaselineOffsetAttributeName = null

pub fn ct_baseline_offset_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTBaselineOffsetAttributeName, LIBRARY, 'kCTBaselineOffsetAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTWritingDirectionAttributeName = null

pub fn ct_writing_direction_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTWritingDirectionAttributeName, LIBRARY, 'kCTWritingDirectionAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTRubyAnnotationAttributeName = null

pub fn ct_ruby_annotation_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTRubyAnnotationAttributeName, LIBRARY, 'kCTRubyAnnotationAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kCTAdaptiveImageProviderAttributeName = null

pub fn ct_adaptive_image_provider_attribute_name():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kCTAdaptiveImageProviderAttributeName, LIBRARY, 'kCTAdaptiveImageProviderAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTTextTabGetTypeID = null

pub fn ct_text_tab_get_type_id():u64 {
    objc.cached_symbol(&g_CTTextTabGetTypeID, LIBRARY, 'CTTextTabGetTypeID')
    var call = (&g_CTTextTabGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_kCTTabColumnTerminatorsAttributeName = null

pub fn ct_tab_column_terminators_attribute_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kCTTabColumnTerminatorsAttributeName, LIBRARY, 'kCTTabColumnTerminatorsAttributeName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_CTTextTabCreate = null

pub fn ct_text_tab_create(ct_text_alignment_t alignment, f64 location, core_foundation.cf_dictionary_t options):ct_text_tab_t {
    objc.cached_symbol(&g_CTTextTabCreate, LIBRARY, 'CTTextTabCreate')
    var call = (&g_CTTextTabCreate as anyptr) as fn(ct_text_alignment_t, f64, core_foundation.cf_dictionary_t):ct_text_tab_t
    return call(alignment, location, options)
}

anyptr g_CTTextTabGetAlignment = null

pub fn ct_text_tab_get_alignment(ct_text_tab_t tab):ct_text_alignment_t {
    objc.cached_symbol(&g_CTTextTabGetAlignment, LIBRARY, 'CTTextTabGetAlignment')
    var call = (&g_CTTextTabGetAlignment as anyptr) as fn(ct_text_tab_t):ct_text_alignment_t
    return call(tab)
}

anyptr g_CTTextTabGetLocation = null

pub fn ct_text_tab_get_location(ct_text_tab_t tab):f64 {
    objc.cached_symbol(&g_CTTextTabGetLocation, LIBRARY, 'CTTextTabGetLocation')
    var call = (&g_CTTextTabGetLocation as anyptr) as fn(ct_text_tab_t):f64
    return call(tab)
}

anyptr g_CTTextTabGetOptions = null

pub fn ct_text_tab_get_options(ct_text_tab_t tab):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_CTTextTabGetOptions, LIBRARY, 'CTTextTabGetOptions')
    var call = (&g_CTTextTabGetOptions as anyptr) as fn(ct_text_tab_t):core_foundation.cf_dictionary_t
    return call(tab)
}
