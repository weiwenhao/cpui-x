mod render

// Port of cpui-render/src/present/soft.rs damage: where the system keeps what is not presented,
// only the painted rectangles are handed over.

// The parts of a `width` × `height` buffer to present after painting `painted`, in `out` (as
// many as REGION_MAX); the count, 0 for all of it. `has_painted` false is a whole repaint.
//
// Nothing painted means the system asked for the frame, perhaps to restore covered parts.
pub fn present_damage(bool has_painted, region_t painted, i32 width, i32 height, ptr<[irect_t; 3]> out):int {
    if !has_painted { return 0 }
    var all = irect_new(0, 0, width, height)
    var count = 0
    var i = 0
    for i < painted.count {
        var rect = painted.rects[i].intersect(all)
        if !rect.is_empty() {
            (*out)[count] = rect
            count += 1
        }
        i += 1
    }
    return count
}
