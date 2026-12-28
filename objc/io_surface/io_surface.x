mod io_surface
import objc
import objc.core_foundation
import objc.foundation

// Written by tools/gen.py from the headers of IOSurface. Do not edit.

const LIBRARY = '/System/Library/Frameworks/IOSurface.framework/IOSurface'

// --- types

pub type io_surface_t = anyptr
pub type io_surface_lock_options_t = u32
pub type io_surface_purgeability_state_t = u32
pub type io_surface_component_name_t = i32
pub type io_surface_component_type_t = i32
pub type io_surface_component_range_t = i32
pub type io_surface_subsampling_t = i32
pub type io_surface_memory_ledger_tags_t = i32
pub type io_surface_memory_ledger_flags_t = u32

// --- constants

pub const IO_SURFACE_LOCK_READ_ONLY = 1
pub const IO_SURFACE_LOCK_AVOID_SYNC = 2
pub const IO_SURFACE_PURGEABLE_NON_VOLATILE = 0
pub const IO_SURFACE_PURGEABLE_VOLATILE = 1
pub const IO_SURFACE_PURGEABLE_EMPTY = 2
pub const IO_SURFACE_PURGEABLE_KEEP_CURRENT = 3
pub const IO_SURFACE_DEFAULT_CACHE = 0
pub const IO_SURFACE_INHIBIT_CACHE = 1
pub const IO_SURFACE_WRITE_THRU_CACHE = 2
pub const IO_SURFACE_COPYBACK_CACHE = 3
pub const IO_SURFACE_WRITE_COMBINE_CACHE = 4
pub const IO_SURFACE_COPYBACK_INNER_CACHE = 5
pub const IO_SURFACE_MAP_CACHE_SHIFT = 8
pub const IO_SURFACE_MAP_DEFAULT_CACHE = 0
pub const IO_SURFACE_MAP_INHIBIT_CACHE = 256
pub const IO_SURFACE_MAP_WRITE_THRU_CACHE = 512
pub const IO_SURFACE_MAP_COPYBACK_CACHE = 768
pub const IO_SURFACE_MAP_WRITE_COMBINE_CACHE = 1024
pub const IO_SURFACE_MAP_COPYBACK_INNER_CACHE = 1280
pub const IO_SURFACE_COMPONENT_NAME_UNKNOWN = 0
pub const IO_SURFACE_COMPONENT_NAME_ALPHA = 1
pub const IO_SURFACE_COMPONENT_NAME_RED = 2
pub const IO_SURFACE_COMPONENT_NAME_GREEN = 3
pub const IO_SURFACE_COMPONENT_NAME_BLUE = 4
pub const IO_SURFACE_COMPONENT_NAME_LUMA = 5
pub const IO_SURFACE_COMPONENT_NAME_CHROMA_RED = 6
pub const IO_SURFACE_COMPONENT_NAME_CHROMA_BLUE = 7
pub const IO_SURFACE_COMPONENT_TYPE_UNKNOWN = 0
pub const IO_SURFACE_COMPONENT_TYPE_UNSIGNED_INTEGER = 1
pub const IO_SURFACE_COMPONENT_TYPE_SIGNED_INTEGER = 2
pub const IO_SURFACE_COMPONENT_TYPE_FLOAT = 3
pub const IO_SURFACE_COMPONENT_TYPE_SIGNED_NORMALIZED = 4
pub const IO_SURFACE_COMPONENT_RANGE_UNKNOWN = 0
pub const IO_SURFACE_COMPONENT_RANGE_FULL_RANGE = 1
pub const IO_SURFACE_COMPONENT_RANGE_VIDEO_RANGE = 2
pub const IO_SURFACE_COMPONENT_RANGE_WIDE_RANGE = 3
pub const IO_SURFACE_SUBSAMPLING_UNKNOWN = 0
pub const IO_SURFACE_SUBSAMPLING_NONE = 1
pub const IO_SURFACE_SUBSAMPLING422 = 2
pub const IO_SURFACE_SUBSAMPLING420 = 3
pub const IO_SURFACE_SUBSAMPLING411 = 4
pub const IO_SURFACE_MEMORY_LEDGER_TAG_DEFAULT = 1
pub const IO_SURFACE_MEMORY_LEDGER_TAG_NETWORK = 2
pub const IO_SURFACE_MEMORY_LEDGER_TAG_MEDIA = 3
pub const IO_SURFACE_MEMORY_LEDGER_TAG_GRAPHICS = 4
pub const IO_SURFACE_MEMORY_LEDGER_TAG_NEURAL = 5
pub const IO_SURFACE_MEMORY_LEDGER_FLAG_NO_FOOTPRINT = 1

// --- selectors, once each was used

objc.sel_t s_alloc = null
objc.sel_t s_new = null
objc.sel_t s_init = null
objc.sel_t s_allocationSize = null
objc.sel_t s_width = null
objc.sel_t s_height = null
objc.sel_t s_baseAddress = null
objc.sel_t s_pixelFormat = null
objc.sel_t s_bytesPerRow = null
objc.sel_t s_bytesPerElement = null
objc.sel_t s_elementWidth = null
objc.sel_t s_elementHeight = null
objc.sel_t s_surfaceID = null
objc.sel_t s_seed = null
objc.sel_t s_planeCount = null
objc.sel_t s_isInUse = null
objc.sel_t s_localUseCount = null
objc.sel_t s_allowsPixelSizeCasting = null
objc.sel_t s_initWithProperties_ = null
objc.sel_t s_lockWithOptions_seed_ = null
objc.sel_t s_unlockWithOptions_seed_ = null
objc.sel_t s_widthOfPlaneAtIndex_ = null
objc.sel_t s_heightOfPlaneAtIndex_ = null
objc.sel_t s_bytesPerRowOfPlaneAtIndex_ = null
objc.sel_t s_bytesPerElementOfPlaneAtIndex_ = null
objc.sel_t s_elementWidthOfPlaneAtIndex_ = null
objc.sel_t s_elementHeightOfPlaneAtIndex_ = null
objc.sel_t s_baseAddressOfPlaneAtIndex_ = null
objc.sel_t s_setAttachment_forKey_ = null
objc.sel_t s_attachmentForKey_ = null
objc.sel_t s_removeAttachmentForKey_ = null
objc.sel_t s_setAllAttachments_ = null
objc.sel_t s_allAttachments = null
objc.sel_t s_removeAllAttachments = null
objc.sel_t s_incrementUseCount = null
objc.sel_t s_decrementUseCount = null
objc.sel_t s_setPurgeable_oldState_ = null

// --- classes, protocols and functions

// IOSurface
anyptr c_io_surface_t = null

pub fn io_surface_t.class():anyptr { return objc.cached_class(&c_io_surface_t, LIBRARY, 'IOSurface') }

pub fn io_surface_t.alloc():io_surface_t {
    return objc.msg0<io_surface_t>(io_surface_t.class(), objc.cached_sel(&s_alloc, 'alloc'))
}

pub fn io_surface_t.new():io_surface_t {
    return objc.msg0<io_surface_t>(io_surface_t.class(), objc.cached_sel(&s_new, 'new'))
}

pub fn io_surface_t.init(self):io_surface_t {
    return objc.msg0<io_surface_t>(self as anyptr, objc.cached_sel(&s_init, 'init'))
}

pub fn io_surface_t.allocation_size(self):int {
    return objc.msg0<int>(self as anyptr, objc.cached_sel(&s_allocationSize, 'allocationSize'))
}

pub fn io_surface_t.width(self):int {
    return objc.msg0<int>(self as anyptr, objc.cached_sel(&s_width, 'width'))
}

pub fn io_surface_t.height(self):int {
    return objc.msg0<int>(self as anyptr, objc.cached_sel(&s_height, 'height'))
}

pub fn io_surface_t.base_address(self):anyptr {
    return objc.msg0<anyptr>(self as anyptr, objc.cached_sel(&s_baseAddress, 'baseAddress'))
}

pub fn io_surface_t.pixel_format(self):u32 {
    return objc.msg0<u32>(self as anyptr, objc.cached_sel(&s_pixelFormat, 'pixelFormat'))
}

pub fn io_surface_t.bytes_per_row(self):int {
    return objc.msg0<int>(self as anyptr, objc.cached_sel(&s_bytesPerRow, 'bytesPerRow'))
}

pub fn io_surface_t.bytes_per_element(self):int {
    return objc.msg0<int>(self as anyptr, objc.cached_sel(&s_bytesPerElement, 'bytesPerElement'))
}

pub fn io_surface_t.element_width(self):int {
    return objc.msg0<int>(self as anyptr, objc.cached_sel(&s_elementWidth, 'elementWidth'))
}

pub fn io_surface_t.element_height(self):int {
    return objc.msg0<int>(self as anyptr, objc.cached_sel(&s_elementHeight, 'elementHeight'))
}

pub fn io_surface_t.surface_id(self):u32 { // macOS 15
    return objc.msg0<u32>(self as anyptr, objc.cached_sel(&s_surfaceID, 'surfaceID'))
}

pub fn io_surface_t.seed(self):u32 {
    return objc.msg0<u32>(self as anyptr, objc.cached_sel(&s_seed, 'seed'))
}

pub fn io_surface_t.plane_count(self):uint {
    return objc.msg0<uint>(self as anyptr, objc.cached_sel(&s_planeCount, 'planeCount'))
}

pub fn io_surface_t.is_in_use(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_isInUse, 'isInUse'))
}

pub fn io_surface_t.local_use_count(self):i32 {
    return objc.msg0<i32>(self as anyptr, objc.cached_sel(&s_localUseCount, 'localUseCount'))
}

pub fn io_surface_t.allows_pixel_size_casting(self):bool {
    return objc.msg0<bool>(self as anyptr, objc.cached_sel(&s_allowsPixelSizeCasting, 'allowsPixelSizeCasting'))
}

pub fn io_surface_t.init_with_properties(self, foundation.ns_dictionary_t properties):io_surface_t {
    return objc.msg1<io_surface_t, foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_initWithProperties_, 'initWithProperties:'), properties)
}

pub fn io_surface_t.lock_with_options_seed(self, io_surface_lock_options_t options, ptr<u32> seed):i32 {
    return objc.msg2<i32, io_surface_lock_options_t, ptr<u32>>(self as anyptr, objc.cached_sel(&s_lockWithOptions_seed_, 'lockWithOptions:seed:'), options, seed)
}

pub fn io_surface_t.unlock_with_options_seed(self, io_surface_lock_options_t options, ptr<u32> seed):i32 {
    return objc.msg2<i32, io_surface_lock_options_t, ptr<u32>>(self as anyptr, objc.cached_sel(&s_unlockWithOptions_seed_, 'unlockWithOptions:seed:'), options, seed)
}

pub fn io_surface_t.width_of_plane_at_index(self, uint plane_index):int {
    return objc.msg1<int, uint>(self as anyptr, objc.cached_sel(&s_widthOfPlaneAtIndex_, 'widthOfPlaneAtIndex:'), plane_index)
}

pub fn io_surface_t.height_of_plane_at_index(self, uint plane_index):int {
    return objc.msg1<int, uint>(self as anyptr, objc.cached_sel(&s_heightOfPlaneAtIndex_, 'heightOfPlaneAtIndex:'), plane_index)
}

pub fn io_surface_t.bytes_per_row_of_plane_at_index(self, uint plane_index):int {
    return objc.msg1<int, uint>(self as anyptr, objc.cached_sel(&s_bytesPerRowOfPlaneAtIndex_, 'bytesPerRowOfPlaneAtIndex:'), plane_index)
}

pub fn io_surface_t.bytes_per_element_of_plane_at_index(self, uint plane_index):int {
    return objc.msg1<int, uint>(self as anyptr, objc.cached_sel(&s_bytesPerElementOfPlaneAtIndex_, 'bytesPerElementOfPlaneAtIndex:'), plane_index)
}

pub fn io_surface_t.element_width_of_plane_at_index(self, uint plane_index):int {
    return objc.msg1<int, uint>(self as anyptr, objc.cached_sel(&s_elementWidthOfPlaneAtIndex_, 'elementWidthOfPlaneAtIndex:'), plane_index)
}

pub fn io_surface_t.element_height_of_plane_at_index(self, uint plane_index):int {
    return objc.msg1<int, uint>(self as anyptr, objc.cached_sel(&s_elementHeightOfPlaneAtIndex_, 'elementHeightOfPlaneAtIndex:'), plane_index)
}

pub fn io_surface_t.base_address_of_plane_at_index(self, uint plane_index):anyptr {
    return objc.msg1<anyptr, uint>(self as anyptr, objc.cached_sel(&s_baseAddressOfPlaneAtIndex_, 'baseAddressOfPlaneAtIndex:'), plane_index)
}

pub fn io_surface_t.set_attachment_for_key(self, anyptr an_object, foundation.ns_string_t key) {
    objc.msg2<void, anyptr, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_setAttachment_forKey_, 'setAttachment:forKey:'), an_object, key)
}

pub fn io_surface_t.attachment_for_key(self, foundation.ns_string_t key):anyptr {
    return objc.msg1<anyptr, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_attachmentForKey_, 'attachmentForKey:'), key)
}

pub fn io_surface_t.remove_attachment_for_key(self, foundation.ns_string_t key) {
    objc.msg1<void, foundation.ns_string_t>(self as anyptr, objc.cached_sel(&s_removeAttachmentForKey_, 'removeAttachmentForKey:'), key)
}

pub fn io_surface_t.set_all_attachments(self, foundation.ns_dictionary_t dict) {
    objc.msg1<void, foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_setAllAttachments_, 'setAllAttachments:'), dict)
}

pub fn io_surface_t.all_attachments(self):foundation.ns_dictionary_t {
    return objc.msg0<foundation.ns_dictionary_t>(self as anyptr, objc.cached_sel(&s_allAttachments, 'allAttachments'))
}

pub fn io_surface_t.remove_all_attachments(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_removeAllAttachments, 'removeAllAttachments'))
}

pub fn io_surface_t.increment_use_count(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_incrementUseCount, 'incrementUseCount'))
}

pub fn io_surface_t.decrement_use_count(self) {
    objc.msg0<void>(self as anyptr, objc.cached_sel(&s_decrementUseCount, 'decrementUseCount'))
}

pub fn io_surface_t.set_purgeable_old_state(self, io_surface_purgeability_state_t new_state, ptr<io_surface_purgeability_state_t> old_state):i32 {
    return objc.msg2<i32, io_surface_purgeability_state_t, ptr<io_surface_purgeability_state_t>>(self as anyptr, objc.cached_sel(&s_setPurgeable_oldState_, 'setPurgeable:oldState:'), new_state, old_state)
}

anyptr g_kIOSurfaceAllocSize = null

pub fn io_surface_alloc_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceAllocSize, LIBRARY, 'kIOSurfaceAllocSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceWidth = null

pub fn io_surface_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceWidth, LIBRARY, 'kIOSurfaceWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceHeight = null

pub fn io_surface_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceHeight, LIBRARY, 'kIOSurfaceHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceBytesPerRow = null

pub fn io_surface_bytes_per_row():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceBytesPerRow, LIBRARY, 'kIOSurfaceBytesPerRow') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceBytesPerElement = null

pub fn io_surface_bytes_per_element():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceBytesPerElement, LIBRARY, 'kIOSurfaceBytesPerElement') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceElementWidth = null

pub fn io_surface_element_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceElementWidth, LIBRARY, 'kIOSurfaceElementWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceElementHeight = null

pub fn io_surface_element_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceElementHeight, LIBRARY, 'kIOSurfaceElementHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceOffset = null

pub fn io_surface_offset():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceOffset, LIBRARY, 'kIOSurfaceOffset') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneInfo = null

pub fn io_surface_plane_info():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneInfo, LIBRARY, 'kIOSurfacePlaneInfo') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneWidth = null

pub fn io_surface_plane_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneWidth, LIBRARY, 'kIOSurfacePlaneWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneHeight = null

pub fn io_surface_plane_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneHeight, LIBRARY, 'kIOSurfacePlaneHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneBytesPerRow = null

pub fn io_surface_plane_bytes_per_row():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneBytesPerRow, LIBRARY, 'kIOSurfacePlaneBytesPerRow') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneOffset = null

pub fn io_surface_plane_offset():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneOffset, LIBRARY, 'kIOSurfacePlaneOffset') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneSize = null

pub fn io_surface_plane_size():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneSize, LIBRARY, 'kIOSurfacePlaneSize') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneBase = null

pub fn io_surface_plane_base():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneBase, LIBRARY, 'kIOSurfacePlaneBase') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneBitsPerElement = null

pub fn io_surface_plane_bits_per_element():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneBitsPerElement, LIBRARY, 'kIOSurfacePlaneBitsPerElement') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneBytesPerElement = null

pub fn io_surface_plane_bytes_per_element():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneBytesPerElement, LIBRARY, 'kIOSurfacePlaneBytesPerElement') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneElementWidth = null

pub fn io_surface_plane_element_width():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneElementWidth, LIBRARY, 'kIOSurfacePlaneElementWidth') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneElementHeight = null

pub fn io_surface_plane_element_height():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneElementHeight, LIBRARY, 'kIOSurfacePlaneElementHeight') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceCacheMode = null

pub fn io_surface_cache_mode():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceCacheMode, LIBRARY, 'kIOSurfaceCacheMode') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePixelFormat = null

pub fn io_surface_pixel_format():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePixelFormat, LIBRARY, 'kIOSurfacePixelFormat') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePixelSizeCastingAllowed = null

pub fn io_surface_pixel_size_casting_allowed():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePixelSizeCastingAllowed, LIBRARY, 'kIOSurfacePixelSizeCastingAllowed') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneComponentBitDepths = null

pub fn io_surface_plane_component_bit_depths():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneComponentBitDepths, LIBRARY, 'kIOSurfacePlaneComponentBitDepths') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneComponentBitOffsets = null

pub fn io_surface_plane_component_bit_offsets():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneComponentBitOffsets, LIBRARY, 'kIOSurfacePlaneComponentBitOffsets') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceName = null

pub fn io_surface_name():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceName, LIBRARY, 'kIOSurfaceName') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneComponentNames = null

pub fn io_surface_plane_component_names():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneComponentNames, LIBRARY, 'kIOSurfacePlaneComponentNames') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneComponentTypes = null

pub fn io_surface_plane_component_types():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneComponentTypes, LIBRARY, 'kIOSurfacePlaneComponentTypes') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfacePlaneComponentRanges = null

pub fn io_surface_plane_component_ranges():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfacePlaneComponentRanges, LIBRARY, 'kIOSurfacePlaneComponentRanges') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceSubsampling = null

pub fn io_surface_subsampling():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceSubsampling, LIBRARY, 'kIOSurfaceSubsampling') as ptr<core_foundation.cf_string_t>)
}

anyptr g_IOSurfaceGetTypeID = null

pub fn io_surface_get_type_id():u64 {
    objc.cached_symbol(&g_IOSurfaceGetTypeID, LIBRARY, 'IOSurfaceGetTypeID')
    var call = (&g_IOSurfaceGetTypeID as anyptr) as fn():u64
    return call()
}

anyptr g_IOSurfaceCreate = null

pub fn io_surface_create(core_foundation.cf_dictionary_t properties):io_surface_t {
    objc.cached_symbol(&g_IOSurfaceCreate, LIBRARY, 'IOSurfaceCreate')
    var call = (&g_IOSurfaceCreate as anyptr) as fn(core_foundation.cf_dictionary_t):io_surface_t
    return call(properties)
}

anyptr g_IOSurfaceLookup = null

pub fn io_surface_lookup(u32 csid):io_surface_t {
    objc.cached_symbol(&g_IOSurfaceLookup, LIBRARY, 'IOSurfaceLookup')
    var call = (&g_IOSurfaceLookup as anyptr) as fn(u32):io_surface_t
    return call(csid)
}

anyptr g_IOSurfaceGetID = null

pub fn io_surface_get_id(io_surface_t buffer):u32 {
    objc.cached_symbol(&g_IOSurfaceGetID, LIBRARY, 'IOSurfaceGetID')
    var call = (&g_IOSurfaceGetID as anyptr) as fn(io_surface_t):u32
    return call(buffer)
}

anyptr g_IOSurfaceLock = null

pub fn io_surface_lock(io_surface_t buffer, io_surface_lock_options_t options, ptr<u32> seed):i32 {
    objc.cached_symbol(&g_IOSurfaceLock, LIBRARY, 'IOSurfaceLock')
    var call = (&g_IOSurfaceLock as anyptr) as fn(io_surface_t, io_surface_lock_options_t, ptr<u32>):i32
    return call(buffer, options, seed)
}

anyptr g_IOSurfaceUnlock = null

pub fn io_surface_unlock(io_surface_t buffer, io_surface_lock_options_t options, ptr<u32> seed):i32 {
    objc.cached_symbol(&g_IOSurfaceUnlock, LIBRARY, 'IOSurfaceUnlock')
    var call = (&g_IOSurfaceUnlock as anyptr) as fn(io_surface_t, io_surface_lock_options_t, ptr<u32>):i32
    return call(buffer, options, seed)
}

anyptr g_IOSurfaceGetAllocSize = null

pub fn io_surface_get_alloc_size(io_surface_t buffer):u64 {
    objc.cached_symbol(&g_IOSurfaceGetAllocSize, LIBRARY, 'IOSurfaceGetAllocSize')
    var call = (&g_IOSurfaceGetAllocSize as anyptr) as fn(io_surface_t):u64
    return call(buffer)
}

anyptr g_IOSurfaceGetWidth = null

pub fn io_surface_get_width(io_surface_t buffer):u64 {
    objc.cached_symbol(&g_IOSurfaceGetWidth, LIBRARY, 'IOSurfaceGetWidth')
    var call = (&g_IOSurfaceGetWidth as anyptr) as fn(io_surface_t):u64
    return call(buffer)
}

anyptr g_IOSurfaceGetHeight = null

pub fn io_surface_get_height(io_surface_t buffer):u64 {
    objc.cached_symbol(&g_IOSurfaceGetHeight, LIBRARY, 'IOSurfaceGetHeight')
    var call = (&g_IOSurfaceGetHeight as anyptr) as fn(io_surface_t):u64
    return call(buffer)
}

anyptr g_IOSurfaceGetBytesPerElement = null

pub fn io_surface_get_bytes_per_element(io_surface_t buffer):u64 {
    objc.cached_symbol(&g_IOSurfaceGetBytesPerElement, LIBRARY, 'IOSurfaceGetBytesPerElement')
    var call = (&g_IOSurfaceGetBytesPerElement as anyptr) as fn(io_surface_t):u64
    return call(buffer)
}

anyptr g_IOSurfaceGetBytesPerRow = null

pub fn io_surface_get_bytes_per_row(io_surface_t buffer):u64 {
    objc.cached_symbol(&g_IOSurfaceGetBytesPerRow, LIBRARY, 'IOSurfaceGetBytesPerRow')
    var call = (&g_IOSurfaceGetBytesPerRow as anyptr) as fn(io_surface_t):u64
    return call(buffer)
}

anyptr g_IOSurfaceGetBaseAddress = null

pub fn io_surface_get_base_address(io_surface_t buffer):anyptr {
    objc.cached_symbol(&g_IOSurfaceGetBaseAddress, LIBRARY, 'IOSurfaceGetBaseAddress')
    var call = (&g_IOSurfaceGetBaseAddress as anyptr) as fn(io_surface_t):anyptr
    return call(buffer)
}

anyptr g_IOSurfaceGetElementWidth = null

pub fn io_surface_get_element_width(io_surface_t buffer):u64 {
    objc.cached_symbol(&g_IOSurfaceGetElementWidth, LIBRARY, 'IOSurfaceGetElementWidth')
    var call = (&g_IOSurfaceGetElementWidth as anyptr) as fn(io_surface_t):u64
    return call(buffer)
}

anyptr g_IOSurfaceGetElementHeight = null

pub fn io_surface_get_element_height(io_surface_t buffer):u64 {
    objc.cached_symbol(&g_IOSurfaceGetElementHeight, LIBRARY, 'IOSurfaceGetElementHeight')
    var call = (&g_IOSurfaceGetElementHeight as anyptr) as fn(io_surface_t):u64
    return call(buffer)
}

anyptr g_IOSurfaceGetPixelFormat = null

pub fn io_surface_get_pixel_format(io_surface_t buffer):u32 {
    objc.cached_symbol(&g_IOSurfaceGetPixelFormat, LIBRARY, 'IOSurfaceGetPixelFormat')
    var call = (&g_IOSurfaceGetPixelFormat as anyptr) as fn(io_surface_t):u32
    return call(buffer)
}

anyptr g_IOSurfaceGetSeed = null

pub fn io_surface_get_seed(io_surface_t buffer):u32 {
    objc.cached_symbol(&g_IOSurfaceGetSeed, LIBRARY, 'IOSurfaceGetSeed')
    var call = (&g_IOSurfaceGetSeed as anyptr) as fn(io_surface_t):u32
    return call(buffer)
}

anyptr g_IOSurfaceGetPlaneCount = null

pub fn io_surface_get_plane_count(io_surface_t buffer):u64 {
    objc.cached_symbol(&g_IOSurfaceGetPlaneCount, LIBRARY, 'IOSurfaceGetPlaneCount')
    var call = (&g_IOSurfaceGetPlaneCount as anyptr) as fn(io_surface_t):u64
    return call(buffer)
}

anyptr g_IOSurfaceGetWidthOfPlane = null

pub fn io_surface_get_width_of_plane(io_surface_t buffer, u64 plane_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetWidthOfPlane, LIBRARY, 'IOSurfaceGetWidthOfPlane')
    var call = (&g_IOSurfaceGetWidthOfPlane as anyptr) as fn(io_surface_t, u64):u64
    return call(buffer, plane_index)
}

anyptr g_IOSurfaceGetHeightOfPlane = null

pub fn io_surface_get_height_of_plane(io_surface_t buffer, u64 plane_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetHeightOfPlane, LIBRARY, 'IOSurfaceGetHeightOfPlane')
    var call = (&g_IOSurfaceGetHeightOfPlane as anyptr) as fn(io_surface_t, u64):u64
    return call(buffer, plane_index)
}

anyptr g_IOSurfaceGetBytesPerElementOfPlane = null

pub fn io_surface_get_bytes_per_element_of_plane(io_surface_t buffer, u64 plane_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetBytesPerElementOfPlane, LIBRARY, 'IOSurfaceGetBytesPerElementOfPlane')
    var call = (&g_IOSurfaceGetBytesPerElementOfPlane as anyptr) as fn(io_surface_t, u64):u64
    return call(buffer, plane_index)
}

anyptr g_IOSurfaceGetBytesPerRowOfPlane = null

pub fn io_surface_get_bytes_per_row_of_plane(io_surface_t buffer, u64 plane_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetBytesPerRowOfPlane, LIBRARY, 'IOSurfaceGetBytesPerRowOfPlane')
    var call = (&g_IOSurfaceGetBytesPerRowOfPlane as anyptr) as fn(io_surface_t, u64):u64
    return call(buffer, plane_index)
}

anyptr g_IOSurfaceGetBaseAddressOfPlane = null

pub fn io_surface_get_base_address_of_plane(io_surface_t buffer, u64 plane_index):anyptr {
    objc.cached_symbol(&g_IOSurfaceGetBaseAddressOfPlane, LIBRARY, 'IOSurfaceGetBaseAddressOfPlane')
    var call = (&g_IOSurfaceGetBaseAddressOfPlane as anyptr) as fn(io_surface_t, u64):anyptr
    return call(buffer, plane_index)
}

anyptr g_IOSurfaceGetElementWidthOfPlane = null

pub fn io_surface_get_element_width_of_plane(io_surface_t buffer, u64 plane_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetElementWidthOfPlane, LIBRARY, 'IOSurfaceGetElementWidthOfPlane')
    var call = (&g_IOSurfaceGetElementWidthOfPlane as anyptr) as fn(io_surface_t, u64):u64
    return call(buffer, plane_index)
}

anyptr g_IOSurfaceGetElementHeightOfPlane = null

pub fn io_surface_get_element_height_of_plane(io_surface_t buffer, u64 plane_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetElementHeightOfPlane, LIBRARY, 'IOSurfaceGetElementHeightOfPlane')
    var call = (&g_IOSurfaceGetElementHeightOfPlane as anyptr) as fn(io_surface_t, u64):u64
    return call(buffer, plane_index)
}

anyptr g_IOSurfaceGetNumberOfComponentsOfPlane = null

pub fn io_surface_get_number_of_components_of_plane(io_surface_t buffer, u64 plane_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetNumberOfComponentsOfPlane, LIBRARY, 'IOSurfaceGetNumberOfComponentsOfPlane')
    var call = (&g_IOSurfaceGetNumberOfComponentsOfPlane as anyptr) as fn(io_surface_t, u64):u64
    return call(buffer, plane_index)
}

anyptr g_IOSurfaceGetNameOfComponentOfPlane = null

pub fn io_surface_get_name_of_component_of_plane(io_surface_t buffer, u64 plane_index, u64 component_index):io_surface_component_name_t {
    objc.cached_symbol(&g_IOSurfaceGetNameOfComponentOfPlane, LIBRARY, 'IOSurfaceGetNameOfComponentOfPlane')
    var call = (&g_IOSurfaceGetNameOfComponentOfPlane as anyptr) as fn(io_surface_t, u64, u64):io_surface_component_name_t
    return call(buffer, plane_index, component_index)
}

anyptr g_IOSurfaceGetTypeOfComponentOfPlane = null

pub fn io_surface_get_type_of_component_of_plane(io_surface_t buffer, u64 plane_index, u64 component_index):io_surface_component_type_t {
    objc.cached_symbol(&g_IOSurfaceGetTypeOfComponentOfPlane, LIBRARY, 'IOSurfaceGetTypeOfComponentOfPlane')
    var call = (&g_IOSurfaceGetTypeOfComponentOfPlane as anyptr) as fn(io_surface_t, u64, u64):io_surface_component_type_t
    return call(buffer, plane_index, component_index)
}

anyptr g_IOSurfaceGetRangeOfComponentOfPlane = null

pub fn io_surface_get_range_of_component_of_plane(io_surface_t buffer, u64 plane_index, u64 component_index):io_surface_component_range_t {
    objc.cached_symbol(&g_IOSurfaceGetRangeOfComponentOfPlane, LIBRARY, 'IOSurfaceGetRangeOfComponentOfPlane')
    var call = (&g_IOSurfaceGetRangeOfComponentOfPlane as anyptr) as fn(io_surface_t, u64, u64):io_surface_component_range_t
    return call(buffer, plane_index, component_index)
}

anyptr g_IOSurfaceGetBitDepthOfComponentOfPlane = null

pub fn io_surface_get_bit_depth_of_component_of_plane(io_surface_t buffer, u64 plane_index, u64 component_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetBitDepthOfComponentOfPlane, LIBRARY, 'IOSurfaceGetBitDepthOfComponentOfPlane')
    var call = (&g_IOSurfaceGetBitDepthOfComponentOfPlane as anyptr) as fn(io_surface_t, u64, u64):u64
    return call(buffer, plane_index, component_index)
}

anyptr g_IOSurfaceGetBitOffsetOfComponentOfPlane = null

pub fn io_surface_get_bit_offset_of_component_of_plane(io_surface_t buffer, u64 plane_index, u64 component_index):u64 {
    objc.cached_symbol(&g_IOSurfaceGetBitOffsetOfComponentOfPlane, LIBRARY, 'IOSurfaceGetBitOffsetOfComponentOfPlane')
    var call = (&g_IOSurfaceGetBitOffsetOfComponentOfPlane as anyptr) as fn(io_surface_t, u64, u64):u64
    return call(buffer, plane_index, component_index)
}

anyptr g_IOSurfaceGetSubsampling = null

pub fn io_surface_get_subsampling(io_surface_t buffer):io_surface_subsampling_t {
    objc.cached_symbol(&g_IOSurfaceGetSubsampling, LIBRARY, 'IOSurfaceGetSubsampling')
    var call = (&g_IOSurfaceGetSubsampling as anyptr) as fn(io_surface_t):io_surface_subsampling_t
    return call(buffer)
}

anyptr g_kIOSurfaceColorSpace = null

pub fn io_surface_color_space():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceColorSpace, LIBRARY, 'kIOSurfaceColorSpace') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceICCProfile = null

pub fn io_surface_icc_profile():core_foundation.cf_string_t {
    return *(objc.cached_symbol(&g_kIOSurfaceICCProfile, LIBRARY, 'kIOSurfaceICCProfile') as ptr<core_foundation.cf_string_t>)
}

anyptr g_kIOSurfaceContentHeadroom = null

pub fn io_surface_content_headroom():core_foundation.cf_string_t { // macOS 15
    return *(objc.cached_symbol(&g_kIOSurfaceContentHeadroom, LIBRARY, 'kIOSurfaceContentHeadroom') as ptr<core_foundation.cf_string_t>)
}

anyptr g_IOSurfaceSetValue = null

pub fn io_surface_set_value(io_surface_t buffer, core_foundation.cf_string_t key, anyptr value) {
    objc.cached_symbol(&g_IOSurfaceSetValue, LIBRARY, 'IOSurfaceSetValue')
    var call = (&g_IOSurfaceSetValue as anyptr) as fn(io_surface_t, core_foundation.cf_string_t, anyptr):void
    call(buffer, key, value)
}

anyptr g_IOSurfaceCopyValue = null

pub fn io_surface_copy_value(io_surface_t buffer, core_foundation.cf_string_t key):anyptr {
    objc.cached_symbol(&g_IOSurfaceCopyValue, LIBRARY, 'IOSurfaceCopyValue')
    var call = (&g_IOSurfaceCopyValue as anyptr) as fn(io_surface_t, core_foundation.cf_string_t):anyptr
    return call(buffer, key)
}

anyptr g_IOSurfaceRemoveValue = null

pub fn io_surface_remove_value(io_surface_t buffer, core_foundation.cf_string_t key) {
    objc.cached_symbol(&g_IOSurfaceRemoveValue, LIBRARY, 'IOSurfaceRemoveValue')
    var call = (&g_IOSurfaceRemoveValue as anyptr) as fn(io_surface_t, core_foundation.cf_string_t):void
    call(buffer, key)
}

anyptr g_IOSurfaceSetValues = null

pub fn io_surface_set_values(io_surface_t buffer, core_foundation.cf_dictionary_t keys_and_values) {
    objc.cached_symbol(&g_IOSurfaceSetValues, LIBRARY, 'IOSurfaceSetValues')
    var call = (&g_IOSurfaceSetValues as anyptr) as fn(io_surface_t, core_foundation.cf_dictionary_t):void
    call(buffer, keys_and_values)
}

anyptr g_IOSurfaceCopyAllValues = null

pub fn io_surface_copy_all_values(io_surface_t buffer):core_foundation.cf_dictionary_t {
    objc.cached_symbol(&g_IOSurfaceCopyAllValues, LIBRARY, 'IOSurfaceCopyAllValues')
    var call = (&g_IOSurfaceCopyAllValues as anyptr) as fn(io_surface_t):core_foundation.cf_dictionary_t
    return call(buffer)
}

anyptr g_IOSurfaceRemoveAllValues = null

pub fn io_surface_remove_all_values(io_surface_t buffer) {
    objc.cached_symbol(&g_IOSurfaceRemoveAllValues, LIBRARY, 'IOSurfaceRemoveAllValues')
    var call = (&g_IOSurfaceRemoveAllValues as anyptr) as fn(io_surface_t):void
    call(buffer)
}

anyptr g_IOSurfaceCreateMachPort = null

pub fn io_surface_create_mach_port(io_surface_t buffer):u32 {
    objc.cached_symbol(&g_IOSurfaceCreateMachPort, LIBRARY, 'IOSurfaceCreateMachPort')
    var call = (&g_IOSurfaceCreateMachPort as anyptr) as fn(io_surface_t):u32
    return call(buffer)
}

anyptr g_IOSurfaceLookupFromMachPort = null

pub fn io_surface_lookup_from_mach_port(u32 port):io_surface_t {
    objc.cached_symbol(&g_IOSurfaceLookupFromMachPort, LIBRARY, 'IOSurfaceLookupFromMachPort')
    var call = (&g_IOSurfaceLookupFromMachPort as anyptr) as fn(u32):io_surface_t
    return call(port)
}

anyptr g_IOSurfaceGetPropertyMaximum = null

pub fn io_surface_get_property_maximum(core_foundation.cf_string_t property):u64 {
    objc.cached_symbol(&g_IOSurfaceGetPropertyMaximum, LIBRARY, 'IOSurfaceGetPropertyMaximum')
    var call = (&g_IOSurfaceGetPropertyMaximum as anyptr) as fn(core_foundation.cf_string_t):u64
    return call(property)
}

anyptr g_IOSurfaceGetPropertyAlignment = null

pub fn io_surface_get_property_alignment(core_foundation.cf_string_t property):u64 {
    objc.cached_symbol(&g_IOSurfaceGetPropertyAlignment, LIBRARY, 'IOSurfaceGetPropertyAlignment')
    var call = (&g_IOSurfaceGetPropertyAlignment as anyptr) as fn(core_foundation.cf_string_t):u64
    return call(property)
}

anyptr g_IOSurfaceAlignProperty = null

pub fn io_surface_align_property(core_foundation.cf_string_t property, u64 value):u64 {
    objc.cached_symbol(&g_IOSurfaceAlignProperty, LIBRARY, 'IOSurfaceAlignProperty')
    var call = (&g_IOSurfaceAlignProperty as anyptr) as fn(core_foundation.cf_string_t, u64):u64
    return call(property, value)
}

anyptr g_IOSurfaceIncrementUseCount = null

pub fn io_surface_increment_use_count(io_surface_t buffer) {
    objc.cached_symbol(&g_IOSurfaceIncrementUseCount, LIBRARY, 'IOSurfaceIncrementUseCount')
    var call = (&g_IOSurfaceIncrementUseCount as anyptr) as fn(io_surface_t):void
    call(buffer)
}

anyptr g_IOSurfaceDecrementUseCount = null

pub fn io_surface_decrement_use_count(io_surface_t buffer) {
    objc.cached_symbol(&g_IOSurfaceDecrementUseCount, LIBRARY, 'IOSurfaceDecrementUseCount')
    var call = (&g_IOSurfaceDecrementUseCount as anyptr) as fn(io_surface_t):void
    call(buffer)
}

anyptr g_IOSurfaceGetUseCount = null

pub fn io_surface_get_use_count(io_surface_t buffer):i32 {
    objc.cached_symbol(&g_IOSurfaceGetUseCount, LIBRARY, 'IOSurfaceGetUseCount')
    var call = (&g_IOSurfaceGetUseCount as anyptr) as fn(io_surface_t):i32
    return call(buffer)
}

anyptr g_IOSurfaceIsInUse = null

pub fn io_surface_is_in_use(io_surface_t buffer):bool {
    objc.cached_symbol(&g_IOSurfaceIsInUse, LIBRARY, 'IOSurfaceIsInUse')
    var call = (&g_IOSurfaceIsInUse as anyptr) as fn(io_surface_t):bool
    return call(buffer)
}

anyptr g_IOSurfaceAllowsPixelSizeCasting = null

pub fn io_surface_allows_pixel_size_casting(io_surface_t buffer):bool {
    objc.cached_symbol(&g_IOSurfaceAllowsPixelSizeCasting, LIBRARY, 'IOSurfaceAllowsPixelSizeCasting')
    var call = (&g_IOSurfaceAllowsPixelSizeCasting as anyptr) as fn(io_surface_t):bool
    return call(buffer)
}

anyptr g_IOSurfaceSetPurgeable = null

pub fn io_surface_set_purgeable(io_surface_t buffer, u32 new_state, ptr<u32> old_state):i32 {
    objc.cached_symbol(&g_IOSurfaceSetPurgeable, LIBRARY, 'IOSurfaceSetPurgeable')
    var call = (&g_IOSurfaceSetPurgeable as anyptr) as fn(io_surface_t, u32, ptr<u32>):i32
    return call(buffer, new_state, old_state)
}

anyptr g_IOSurfaceSetOwnershipIdentity = null

pub fn io_surface_set_ownership_identity(io_surface_t buffer, u32 task_id_token, i32 new_ledger_tag, u32 new_ledger_options):i32 { // macOS 14.4
    objc.cached_symbol(&g_IOSurfaceSetOwnershipIdentity, LIBRARY, 'IOSurfaceSetOwnershipIdentity')
    var call = (&g_IOSurfaceSetOwnershipIdentity as anyptr) as fn(io_surface_t, u32, i32, u32):i32
    return call(buffer, task_id_token, new_ledger_tag, new_ledger_options)
}

anyptr g_IOSurfaceCreateXPCObject = null

pub fn io_surface_create_xpc_object(io_surface_t a_surface):anyptr {
    objc.cached_symbol(&g_IOSurfaceCreateXPCObject, LIBRARY, 'IOSurfaceCreateXPCObject')
    var call = (&g_IOSurfaceCreateXPCObject as anyptr) as fn(io_surface_t):anyptr
    return call(a_surface)
}

anyptr g_IOSurfaceLookupFromXPCObject = null

pub fn io_surface_lookup_from_xpc_object(anyptr xobj):io_surface_t {
    objc.cached_symbol(&g_IOSurfaceLookupFromXPCObject, LIBRARY, 'IOSurfaceLookupFromXPCObject')
    var call = (&g_IOSurfaceLookupFromXPCObject as anyptr) as fn(anyptr):io_surface_t
    return call(xobj)
}

anyptr g_IOSurfacePropertyKeyAllocSize = null

pub fn io_surface_property_key_alloc_size():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyAllocSize, LIBRARY, 'IOSurfacePropertyKeyAllocSize') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyWidth = null

pub fn io_surface_property_key_width():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyWidth, LIBRARY, 'IOSurfacePropertyKeyWidth') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyHeight = null

pub fn io_surface_property_key_height():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyHeight, LIBRARY, 'IOSurfacePropertyKeyHeight') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyBytesPerRow = null

pub fn io_surface_property_key_bytes_per_row():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyBytesPerRow, LIBRARY, 'IOSurfacePropertyKeyBytesPerRow') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyBytesPerElement = null

pub fn io_surface_property_key_bytes_per_element():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyBytesPerElement, LIBRARY, 'IOSurfacePropertyKeyBytesPerElement') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyElementWidth = null

pub fn io_surface_property_key_element_width():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyElementWidth, LIBRARY, 'IOSurfacePropertyKeyElementWidth') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyElementHeight = null

pub fn io_surface_property_key_element_height():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyElementHeight, LIBRARY, 'IOSurfacePropertyKeyElementHeight') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyOffset = null

pub fn io_surface_property_key_offset():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyOffset, LIBRARY, 'IOSurfacePropertyKeyOffset') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneInfo = null

pub fn io_surface_property_key_plane_info():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneInfo, LIBRARY, 'IOSurfacePropertyKeyPlaneInfo') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneWidth = null

pub fn io_surface_property_key_plane_width():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneWidth, LIBRARY, 'IOSurfacePropertyKeyPlaneWidth') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneHeight = null

pub fn io_surface_property_key_plane_height():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneHeight, LIBRARY, 'IOSurfacePropertyKeyPlaneHeight') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneBytesPerRow = null

pub fn io_surface_property_key_plane_bytes_per_row():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneBytesPerRow, LIBRARY, 'IOSurfacePropertyKeyPlaneBytesPerRow') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneOffset = null

pub fn io_surface_property_key_plane_offset():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneOffset, LIBRARY, 'IOSurfacePropertyKeyPlaneOffset') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneSize = null

pub fn io_surface_property_key_plane_size():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneSize, LIBRARY, 'IOSurfacePropertyKeyPlaneSize') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneBase = null

pub fn io_surface_property_key_plane_base():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneBase, LIBRARY, 'IOSurfacePropertyKeyPlaneBase') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneBytesPerElement = null

pub fn io_surface_property_key_plane_bytes_per_element():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneBytesPerElement, LIBRARY, 'IOSurfacePropertyKeyPlaneBytesPerElement') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneElementWidth = null

pub fn io_surface_property_key_plane_element_width():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneElementWidth, LIBRARY, 'IOSurfacePropertyKeyPlaneElementWidth') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPlaneElementHeight = null

pub fn io_surface_property_key_plane_element_height():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPlaneElementHeight, LIBRARY, 'IOSurfacePropertyKeyPlaneElementHeight') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyCacheMode = null

pub fn io_surface_property_key_cache_mode():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyCacheMode, LIBRARY, 'IOSurfacePropertyKeyCacheMode') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPixelFormat = null

pub fn io_surface_property_key_pixel_format():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPixelFormat, LIBRARY, 'IOSurfacePropertyKeyPixelFormat') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyPixelSizeCastingAllowed = null

pub fn io_surface_property_key_pixel_size_casting_allowed():foundation.ns_string_t {
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyPixelSizeCastingAllowed, LIBRARY, 'IOSurfacePropertyKeyPixelSizeCastingAllowed') as ptr<foundation.ns_string_t>)
}

anyptr g_IOSurfacePropertyKeyName = null

pub fn io_surface_property_key_name():foundation.ns_string_t { // macOS 13
    return *(objc.cached_symbol(&g_IOSurfacePropertyKeyName, LIBRARY, 'IOSurfacePropertyKeyName') as ptr<foundation.ns_string_t>)
}
