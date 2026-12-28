import cpui.src.render as r
import cpui.src.testkit as tk

// crates/cpui-render/src/region/tests.rs: Region keeps up to three rectangles.

fn rr(i32 x, i32 y, i32 w, i32 h):r.irect_t {
    return r.irect_new(x, y, w, h)
}

fn same(r.irect_t a, r.irect_t b):bool {
    return a.x0 == b.x0 && a.y0 == b.y0 && a.x1 == b.x1 && a.y1 == b.y1
}

fn contains(r.region_t region, r.irect_t rect):bool {
    var i = 0
    for i < region.count {
        if same(region.rect_at(i), rect) { return true }
        i += 1
    }
    return false
}

fn keeps_up_to_three_separate_rects() {
    var region = r.region_empty()
    region.add(rr(0, 0, 10, 10))
    region.add(rr(100, 0, 10, 10))
    region.add(rr(0, 100, 10, 10))
    tk.check(region.count == 3, 'keeps_up_to_three_separate_rects')
}

fn fourth_rect_merges_where_area_grows_least() {
    var region = r.region_empty()
    region.add(rr(0, 0, 10, 10))
    region.add(rr(500, 0, 10, 10))
    region.add(rr(0, 500, 10, 10))
    region.add(rr(12, 0, 10, 10))
    tk.check(contains(region, rr(0, 0, 22, 10)), 'fourth_rect_merges_where_area_grows_least: merged')
    tk.check(region.count == 3, 'fourth_rect_merges_where_area_grows_least: three')
}

fn overlapping_rects_merge_so_no_pixel_is_painted_twice() {
    var region = r.region_empty()
    region.add(rr(0, 0, 10, 10))
    region.add(rr(100, 0, 10, 10))
    region.add(rr(5, 5, 100, 2))
    tk.check(region.count == 1 && same(region.rect_at(0), rr(0, 0, 110, 10)), 'overlapping_rects_merge_so_no_pixel_is_painted_twice')
}

fn contained_rects_do_not_take_a_slot() {
    var region = r.region_empty()
    region.add(rr(0, 0, 100, 100))
    region.add(rr(10, 10, 5, 5))
    region.add(rr(0, 0, 0, 5))
    tk.check(region.count == 1, 'contained_rects_do_not_take_a_slot')
}

fn rects_sharing_a_whole_edge_merge_into_one() {
    var region = r.region_empty()
    region.add(rr(0, 0, 10, 4))
    region.add(rr(0, 4, 10, 4))
    region.add(rr(0, 8, 10, 4))
    tk.check(region.count == 1 && same(region.rect_at(0), rr(0, 0, 10, 12)), 'rects_sharing_a_whole_edge_merge_into_one')
}

fn rects_sharing_only_part_of_an_edge_stay_apart() {
    var region = r.region_empty()
    region.add(rr(0, 0, 10, 10))
    region.add(rr(0, 10, 4, 10))
    tk.check(region.count == 2, 'rects_sharing_only_part_of_an_edge_stay_apart')
}

fn main() {
    keeps_up_to_three_separate_rects()
    fourth_rect_merges_where_area_grows_least()
    overlapping_rects_merge_so_no_pixel_is_painted_twice()
    contained_rects_do_not_take_a_slot()
    rects_sharing_a_whole_edge_merge_into_one()
    rects_sharing_only_part_of_an_edge_stay_apart()
    tk.report('u_region')
}
