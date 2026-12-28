import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// crates/cpui/src/layout/tests.rs: the layout tree (core/layout_tree.x, core/layout.x), node by
// node. Rust's `t.nodes[i].scroll`, `.extent` are nax's scroll_x/scroll_y and extent_w/extent_h;
// `Style::w(n)` with a number is `w_px(n)`; the Rust builders `gap`, `gap_x`, `gap_y`, `padding`,
// `absolute`, `inset`, `aspect_ratio`, `layout_priority`, `col_span` are `with_gap`, `with_gap_x`,
// `with_gap_y`, `with_padding_edges`, `set_absolute`, `with_inset`, `with_aspect_ratio`,
// `with_layout_priority`, `with_col_span`.
//
// scaled_and_translated_containers_size_and_transform_their_children and
// nested_child_transforms_compose_and_sanitize_inputs are in widgets/transform_test.x.

fn fixed(f32 w, f32 h):core.style_t {
    return core.style_default().w_px(w).h_px(h)
}

// rect(&t, i) == (x, y, w, h)
fn rect_is(ptr<core.layout_tree_t> t, u32 i, f32 x, f32 y, f32 w, f32 h):bool {
    var rc = t.nodes[i].rect
    return rc.x == x && rc.y == y && rc.w == w && rc.h == h
}

fn rect_of(ptr<core.layout_tree_t> t, u32 i):r.rect_t {
    return t.nodes[i].rect
}

fn same(r.rect_t rc, f32 x, f32 y, f32 w, f32 h):bool {
    return rc.x == x && rc.y == y && rc.w == w && rc.h == h
}

fn nan():f32 {
    var zero = 0.0 as f32
    return zero / zero
}

fn infinity():f32 {
    var zero = 0.0 as f32
    return (1.0 as f32) / zero
}

fn row_places_children_with_padding_and_gap() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_row().p(10.0).with_gap(5.0).justify_start().items_start())
    var a = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    var b = t.leaf(fixed(30.0, 40.0), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_is(&t, root, 0.0, 0.0, 75.0, 60.0), 'row_places_children_with_padding_and_gap: root')
    tk.check(rect_is(&t, a, 10.0, 10.0, 20.0, 10.0), 'row_places_children_with_padding_and_gap: a')
    tk.check(rect_is(&t, b, 35.0, 10.0, 30.0, 40.0), 'row_places_children_with_padding_and_gap: b')
}

fn leaf_fits_content_plus_padding() {
    var t = core.layout_tree_new()
    t.open(core.style_column())
    var label = t.leaf(core.style_default().with_padding_edges(core.edges_xy(8.0, 4.0)), 50.0, 16.0)
    t.layout()
    tk.check(rect_is(&t, label, 0.0, 0.0, 66.0, 24.0), 'leaf_fits_content_plus_padding')
}

fn grow_children_share_space_by_weight() {
    var t = core.layout_tree_new()
    t.open(core.style_row().w_px(100.0).with_gap(10.0))
    var a = t.leaf(core.style_default().w(core.sizing_grow(1.0)), 0.0, 0.0)
    var b = t.leaf(core.style_default().w(core.sizing_grow(3.0)), 10.0, 0.0)
    t.layout()
    // 90 after gaps, split 1:3; b's content width does not affect shares.
    tk.check(t.nodes[a].rect.w == 22.5, 'grow_children_share_space_by_weight: a')
    tk.check(t.nodes[b].rect.w == 67.5, 'grow_children_share_space_by_weight: b')
    tk.check(t.nodes[b].rect.x == 32.5, 'grow_children_share_space_by_weight: b x')
}

fn equal_grow_columns_ignore_different_content() {
    var t = core.layout_tree_new()
    t.open(core.style_row().w_px(420.0).with_gap(20.0))
    var a = t.leaf(core.style_default().w_fill(), 300.0, 0.0)
    var b = t.leaf(core.style_default().w_fill(), 50.0, 0.0)
    t.layout()
    tk.check(t.nodes[a].rect.w == 300.0, 'equal_grow_columns_ignore_different_content: content wider than its share keeps its width')
    tk.check(t.nodes[b].rect.w == 100.0, 'equal_grow_columns_ignore_different_content: the other gets the remaining space')

    var t2 = core.layout_tree_new()
    t2.open(core.style_row().w_px(820.0).with_gap(20.0))
    var a2 = t2.leaf(core.style_default().w_fill(), 300.0, 0.0)
    var b2 = t2.leaf(core.style_default().w_fill(), 50.0, 0.0)
    t2.layout()
    tk.check(t2.nodes[a2].rect.w == 400.0 && t2.nodes[b2].rect.w == 400.0, 'equal_grow_columns_ignore_different_content: equal widths when there is room')
}

fn grow_on_cross_axis_fills_parent() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w(core.sizing_fixed(200.0)).p(10.0))
    var a = t.leaf(core.style_default().w(core.sizing_grow(1.0)), 5.0, 5.0)
    t.layout()
    tk.check(rect_is(&t, a, 10.0, 10.0, 180.0, 5.0), 'grow_on_cross_axis_fills_parent')
}

fn percent_takes_share_of_inner_size() {
    var t = core.layout_tree_new()
    t.open(core.style_row().w(core.sizing_fixed(220.0)).p(10.0))
    var a = t.leaf(core.style_default().w(core.sizing_percent(0.25)), 0.0, 0.0)
    t.layout()
    tk.check(t.nodes[a].rect.w == 50.0, 'percent_takes_share_of_inner_size')
}

fn center_and_end_alignment() {
    var t = core.layout_tree_new()
    t.open(fixed(100.0, 100.0).justify_center().items_end())
    var a = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    t.layout()
    tk.check(rect_is(&t, a, 80.0, 45.0, 20.0, 10.0), 'center_and_end_alignment')
}

fn nested_grow_resolves_top_down() {
    var t = core.layout_tree_new()
    t.open(fixed(300.0, 100.0).justify_start().items_start())
    t.open(core.style_row().fill())
    var inner = t.leaf(core.style_default().w(core.sizing_grow(1.0)), 0.0, 0.0)
    t.layout()
    tk.check(t.nodes[1].rect.w == 300.0, 'nested_grow_resolves_top_down: row width')
    tk.check(t.nodes[1].rect.h == 100.0, 'nested_grow_resolves_top_down: row height')
    tk.check(t.nodes[inner].rect.w == 300.0, 'nested_grow_resolves_top_down: inner width')
}

fn scroll_offsets_children_and_records_extent() {
    var t = core.layout_tree_new()
    var list = t.open(fixed(100.0, 50.0).with_gap(2.0))
    var i = 0
    for i < 10 {
        t.leaf(fixed(100.0, 20.0), 0.0, 0.0)
        i += 1
    }
    t.close()
    t.nodes[list].scroll_x = 0
    t.nodes[list].scroll_y = 30
    t.layout()
    tk.check(t.nodes[list].extent_w == 100.0 && t.nodes[list].extent_h == 218.0, 'scroll_offsets_children_and_records_extent: extent')
    tk.check(t.nodes[1].rect.y == -30.0, 'scroll_offsets_children_and_records_extent: first')
    tk.check(t.nodes[2].rect.y == -8.0, 'scroll_offsets_children_and_records_extent: second')
}

fn content_far_down_a_scroll_area_keeps_its_fractions() {
    var t = core.layout_tree_new()
    var list = t.open(fixed(100.0, 50.0).with_gap(0.3))
    t.leaf(fixed(100.0, 3000000.0), 0.0, 0.0)
    var a = t.leaf(fixed(100.0, 1.1), 0.0, 0.0)
    var b = t.leaf(fixed(100.0, 1.0), 0.0, 0.0)
    t.close()
    t.nodes[list].scroll_x = 0
    t.nodes[list].scroll_y = 3000000
    t.layout()
    var gap = t.nodes[b].rect.y - t.nodes[a].rect.y
    var d = gap - 1.4
    if d < 0.0 {
        d = -d
    }
    if d >= 0.01 {
        println('  gap:', gap)
    }
    tk.check(d < 0.01, 'content_far_down_a_scroll_area_keeps_its_fractions')
}

fn clipped_container_does_not_grow_with_content() {
    var t = core.layout_tree_new()
    t.open(fixed(100.0, 300.0))
    t.leaf(fixed(100.0, 40.0), 0.0, 0.0)
    var list = t.open(core.style_column().fill().overflow_hidden())
    var i = 0
    for i < 1000 {
        t.leaf(fixed(100.0, 20.0), 0.0, 0.0)
        i += 1
    }
    t.layout()
    tk.check(t.nodes[list].rect.h == 260.0, 'clipped_container_does_not_grow_with_content: height')
    tk.check(t.nodes[list].rect.w == 100.0, 'clipped_container_does_not_grow_with_content: width')
    tk.check(t.nodes[list].extent_h == 20000.0, 'clipped_container_does_not_grow_with_content: extent')
}

fn subtree_end_marks_contiguous_range() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_column())
    var a = t.open(core.style_row())
    t.leaf(core.style_default(), 1.0, 1.0)
    t.close()
    var b = t.leaf(core.style_default(), 1.0, 1.0)
    t.layout()
    tk.check(t.nodes[a].end == b, 'subtree_end_marks_contiguous_range: a')
    tk.check(t.nodes[root].end == 4, 'subtree_end_marks_contiguous_range: root')
}

fn not_a_number_case(f32 size, string name) {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(200.0))
    var bar = t.open(core.style_row().w(core.sizing_fixed(size)))
    var fill = t.leaf(core.style_default().w(core.sizing_grow(1.0)).h_px(4.0), 0.0, 0.0)
    t.close()
    var part = t.leaf(core.style_default().w(core.sizing_percent(size)).h_px(4.0), 0.0, 0.0)
    t.layout()
    tk.check(t.nodes[bar].rect.w == 0.0, tk.cat('a_size_that_is_not_a_number_counts_as_none: bar ', name))
    tk.check(t.nodes[fill].rect.w == 0.0, tk.cat('a_size_that_is_not_a_number_counts_as_none: fill ', name))
    tk.check(t.nodes[part].rect.w == 0.0, tk.cat('a_size_that_is_not_a_number_counts_as_none: part ', name))
}

fn a_size_that_is_not_a_number_counts_as_none() {
    not_a_number_case(nan(), 'NaN')
    not_a_number_case(infinity(), 'inf')
}

fn wrapping_text_shrinks_to_its_column() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(100.0))
    var text = t.wrap_leaf(core.style_default(), 300.0, 20.0, 50.0)
    t.layout()
    tk.check(t.nodes[text].rect.w == 100.0, 'wrapping_text_shrinks_to_its_column')
}

fn fit_containers_shrink_with_their_text() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(200.0).p(10.0))
    var row = t.open(core.style_row().with_gap(10.0))
    var fixed_leaf = t.leaf(core.style_default().w_px(60.0), 0.0, 0.0)
    var text = t.wrap_leaf(core.style_default(), 400.0, 20.0, 40.0)
    t.close()
    t.layout()
    tk.check(t.nodes[row].rect.w == 180.0, "fit_containers_shrink_with_their_text: the row stays within the parent's content box")
    tk.check(t.nodes[fixed_leaf].rect.w == 60.0, 'fit_containers_shrink_with_their_text: fixed width unchanged')
    tk.check(t.nodes[text].rect.w == 110.0, 'fit_containers_shrink_with_their_text: the text gives up the overflow')
}

fn text_never_shrinks_below_its_widest_word() {
    var t = core.layout_tree_new()
    t.open(core.style_row().w_px(100.0))
    t.leaf(core.style_default().w_px(80.0), 0.0, 0.0)
    var text = t.wrap_leaf(core.style_default(), 300.0, 20.0, 50.0)
    t.layout()
    tk.check(t.nodes[text].rect.w == 50.0, 'text_never_shrinks_below_its_widest_word')
}

fn fill_columns_with_long_text_still_share_equally() {
    var t = core.layout_tree_new()
    t.open(core.style_row().w_px(420.0).with_gap(20.0))
    var a = t.open(core.style_column().w_fill())
    t.wrap_leaf(core.style_default(), 900.0, 20.0, 30.0)
    t.close()
    var b = t.open(core.style_column().w_fill())
    t.wrap_leaf(core.style_default(), 50.0, 20.0, 30.0)
    t.close()
    t.layout()
    tk.check(t.nodes[a].rect.w == 200.0, 'fill_columns_with_long_text_still_share_equally: a')
    tk.check(t.nodes[b].rect.w == 200.0, 'fill_columns_with_long_text_still_share_equally: b')
}

fn floats_take_no_space_and_open_below_their_anchor() {
    var t = core.layout_tree_new()
    t.open(fixed(200.0, 100.0).justify_start().items_start())
    var a = t.leaf(fixed(50.0, 20.0), 0.0, 0.0)
    var anchor = r.rect_new(10.0, 20.0, 50.0, 20.0)
    var menu = t.open_float(core.style_default(), core.place_below(anchor))
    t.leaf(fixed(80.0, 30.0), 0.0, 0.0)
    t.close()
    var b = t.leaf(fixed(50.0, 20.0), 0.0, 0.0)
    t.layout()
    // Floats take no space.
    tk.check(rect_is(&t, a, 0.0, 0.0, 50.0, 20.0), 'floats_take_no_space_and_open_below_their_anchor: a')
    tk.check(rect_is(&t, b, 0.0, 20.0, 50.0, 20.0), 'floats_take_no_space_and_open_below_their_anchor: b')
    tk.check(rect_is(&t, menu, 10.0, 44.0, 80.0, 30.0), 'floats_take_no_space_and_open_below_their_anchor: menu')
}

fn flip_place(r.rect_t anchor):r.rect_t {
    var t = core.layout_tree_new()
    t.open(fixed(200.0, 100.0))
    var menu = t.open_float(core.style_default(), core.place_below(anchor))
    t.leaf(fixed(80.0, 30.0), 0.0, 0.0)
    t.close()
    t.layout()
    return rect_of(&t, menu)
}

fn floats_flip_above_and_stay_inside_the_window() {
    // No room below, so above.
    tk.check(same(flip_place(r.rect_new(10.0, 70.0, 50.0, 20.0)), 10.0, 36.0, 80.0, 30.0), 'floats_flip_above_and_stay_inside_the_window: above')
    // Overflows right: moved inside, 4 from the edge.
    tk.check(flip_place(r.rect_new(180.0, 0.0, 20.0, 20.0)).x == 116.0, 'floats_flip_above_and_stay_inside_the_window: inside')
}

fn point_place(f32 x, f32 y, f32 w, f32 h):r.rect_t {
    var t = core.layout_tree_new()
    t.open(fixed(400.0, 300.0))
    var menu = t.open_pointer_float(core.style_default(), core.place_at(x, y))
    t.leaf(fixed(w, h), 0.0, 0.0)
    t.close()
    t.layout()
    return rect_of(&t, menu)
}

fn a_menu_at_a_point_opens_up_and_left_when_it_does_not_fit() {
    // Room on both sides: down and right of the point.
    tk.check(same(point_place(20.0, 20.0, 100.0, 80.0), 20.0, 20.0, 100.0, 80.0), 'a_menu_at_a_point_opens_up_and_left_when_it_does_not_fit: room')
    // Near the bottom right, up and left of it, so the pointer stays on its corner.
    tk.check(same(point_place(380.0, 280.0, 100.0, 80.0), 280.0, 200.0, 100.0, 80.0), 'a_menu_at_a_point_opens_up_and_left_when_it_does_not_fit: up and left')
    // Cramped on one axis only: that axis flips, the other stays.
    tk.check(same(point_place(380.0, 20.0, 100.0, 80.0), 280.0, 20.0, 100.0, 80.0), 'a_menu_at_a_point_opens_up_and_left_when_it_does_not_fit: left')
    tk.check(same(point_place(20.0, 280.0, 100.0, 80.0), 20.0, 200.0, 100.0, 80.0), 'a_menu_at_a_point_opens_up_and_left_when_it_does_not_fit: up')
    // Too large for either side: kept inside the window.
    tk.check(same(point_place(10.0, 10.0, 500.0, 400.0), 4.0, 4.0, 500.0, 400.0), 'a_menu_at_a_point_opens_up_and_left_when_it_does_not_fit: too large')
}

fn tall_place(int side):f32 {
    var t = core.layout_tree_new()
    t.open(fixed(200.0, 300.0))
    var anchor = r.rect_new(10.0, 200.0, 60.0, 20.0)
    var place = core.place_anchored(anchor, side, core.ALIGN_START)
    var panel = t.open_float(core.style_default(), place)
    t.leaf(fixed(60.0, 197.0), 0.0, 0.0)
    t.close()
    t.layout()
    return rect_of(&t, panel).y
}

fn a_float_too_tall_for_either_side_opens_on_the_roomier_one() {
    // 80 below the anchor, 200 above: the panel fits neither, so it opens above, roomier.
    tk.check(tall_place(core.SIDE_BOTTOM) == 4.0, 'a_float_too_tall_for_either_side_opens_on_the_roomier_one: bottom')
    // The roomier side wins whichever side was asked for.
    tk.check(tall_place(core.SIDE_TOP) == 4.0, 'a_float_too_tall_for_either_side_opens_on_the_roomier_one: top')
}

fn a_panel_takes_the_room_on_the_roomier_side() {
    var window = r.rect_new(0.0, 0.0, 300.0, 200.0)
    // 120 above the anchor, 60 below it.
    var anchor = r.rect_new(10.0, 120.0, 80.0, 20.0)
    var below = core.place_below(anchor)
    tk.check(core.layout_float_room(below, window) == 120.0, 'a_panel_takes_the_room_on_the_roomier_side: below')
    var above = core.place_anchored(anchor, core.SIDE_TOP, core.ALIGN_START)
    tk.check(core.layout_float_room(above, window) == 120.0, 'a_panel_takes_the_room_on_the_roomier_side: above')
    // An anchor near the top takes the room below it.
    var high = r.rect_new(10.0, 20.0, 80.0, 20.0)
    tk.check(core.layout_float_room(core.place_below(high), window) == 160.0, 'a_panel_takes_the_room_on_the_roomier_side: near the top')
    // A dialog in the middle takes all of the window.
    tk.check(core.layout_float_room(core.place_center(), window) == 200.0, 'a_panel_takes_the_room_on_the_roomier_side: center')
}

fn fill_and_center_floats_use_the_window() {
    var t = core.layout_tree_new()
    t.open(fixed(200.0, 100.0))
    var scrim = t.open_float(core.style_default(), core.place_fill())
    t.close()
    var dialog = t.open_float(core.style_default(), core.place_center())
    t.leaf(fixed(80.0, 40.0), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_is(&t, scrim, 0.0, 0.0, 200.0, 100.0), 'fill_and_center_floats_use_the_window: scrim')
    tk.check(rect_is(&t, dialog, 60.0, 30.0, 80.0, 40.0), 'fill_and_center_floats_use_the_window: dialog')
}

fn a_float_moves_by_its_offset() {
    var t = core.layout_tree_new()
    t.open(fixed(200.0, 100.0))
    var dialog = t.open_float(core.style_default().offset(0.0, 8.0), core.place_center())
    t.leaf(fixed(80.0, 40.0), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_is(&t, dialog, 60.0, 38.0, 80.0, 40.0), 'a_float_moves_by_its_offset')
}

// Moved from core/layout_lines_test.x (test_wrapping_row_breaks_lines).
fn wrapping_row_breaks_lines_and_grows_in_height() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(100.0))
    var row = t.open(core.style_row().flex_wrap().with_gap(10.0).justify_start().items_start())
    var a = t.leaf(fixed(40.0, 10.0), 0.0, 0.0)
    var b = t.leaf(fixed(40.0, 20.0), 0.0, 0.0)
    var c = t.leaf(fixed(40.0, 10.0), 0.0, 0.0)
    t.close()
    var after = t.leaf(fixed(10.0, 10.0), 0.0, 0.0)
    t.close()
    t.layout()
    // Two fit (40 + 10 + 40); lines are as high as their tallest child.
    tk.check(rect_is(&t, a, 0.0, 0.0, 40.0, 10.0), 'wrapping_row_breaks_lines_and_grows_in_height: a')
    tk.check(rect_is(&t, b, 50.0, 0.0, 40.0, 20.0), 'wrapping_row_breaks_lines_and_grows_in_height: b')
    tk.check(rect_is(&t, c, 0.0, 30.0, 40.0, 10.0), 'wrapping_row_breaks_lines_and_grows_in_height: c on the second line')
    tk.check(rect_is(&t, row, 0.0, 0.0, 100.0, 40.0), 'wrapping_row_breaks_lines_and_grows_in_height: row grows in height')
    tk.check(rect_is(&t, after, 0.0, 40.0, 10.0, 10.0), 'wrapping_row_breaks_lines_and_grows_in_height: what follows')
}

// Moved from core/layout_lines_test.x (test_wrapping_row_shares_free_space).
fn wrapping_row_shares_free_space_within_each_line() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(100.0))
    t.open(core.style_row().flex_wrap().w_fill().justify_start().items_start())
    var a = t.leaf(fixed(60.0, 10.0), 0.0, 0.0)
    var b = t.leaf(core.style_default().w_fill().h_px(10.0), 20.0, 0.0)
    var c = t.leaf(core.style_default().w_fill().h_px(10.0), 50.0, 0.0)
    t.layout()
    // The second takes the line's remaining 40; the third wraps.
    tk.check(rect_is(&t, a, 0.0, 0.0, 60.0, 10.0), 'wrapping_row_shares_free_space_within_each_line: a')
    tk.check(rect_is(&t, b, 60.0, 0.0, 40.0, 10.0), 'wrapping_row_shares_free_space_within_each_line: b takes the rest of the line')
    tk.check(rect_is(&t, c, 0.0, 10.0, 100.0, 10.0), 'wrapping_row_shares_free_space_within_each_line: c wraps and fills')
}

fn grid_cells(f32 width):core.layout_tree_t {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(width))
    t.open(core.style_grid(100.0).with_gap(20.0))
    t.leaf(core.style_default().h_px(10.0), 30.0, 0.0)
    t.leaf(core.style_default().h_px(10.0), 30.0, 0.0)
    t.leaf(core.style_default().h_px(10.0), 30.0, 0.0)
    t.layout()
    return t
}

// Moved from core/layout_lines_test.x (test_grid_fits_columns). The cells are nodes 2, 3 and 4.
fn grid_fits_as_many_equal_columns_as_possible() {
    // Three columns fit 340 (3 × 100 + 2 × 20).
    var t = grid_cells(340.0)
    tk.check(rect_is(&t, 2, 0.0, 0.0, 100.0, 10.0) && rect_is(&t, 3, 120.0, 0.0, 100.0, 10.0) && rect_is(&t, 4, 240.0, 0.0, 100.0, 10.0), 'grid_fits_as_many_equal_columns_as_possible: three columns fit 340')
    // Two columns of 120 fit 260.
    var t2 = grid_cells(260.0)
    tk.check(rect_is(&t2, 2, 0.0, 0.0, 120.0, 10.0) && rect_is(&t2, 3, 140.0, 0.0, 120.0, 10.0) && rect_is(&t2, 4, 0.0, 30.0, 120.0, 10.0), 'grid_fits_as_many_equal_columns_as_possible: two columns of 120 fit 260')
    // Narrower than a column: one full-width column.
    var t3 = grid_cells(80.0)
    tk.check(rect_is(&t3, 4, 0.0, 60.0, 80.0, 10.0), 'grid_fits_as_many_equal_columns_as_possible: one full-width column')
}

fn max_width_caps_a_filling_child_and_gives_the_rest_to_others() {
    var t = core.layout_tree_new()
    t.open(core.style_row().w_px(300.0))
    var a = t.leaf(core.style_default().w_fill().max_w(50.0), 0.0, 0.0)
    var b = t.leaf(core.style_default().w_fill(), 0.0, 0.0)
    t.layout()
    tk.check(rect_of(&t, a).w == 50.0, 'max_width_caps_a_filling_child_and_gives_the_rest_to_others: a')
    tk.check(rect_is(&t, b, 50.0, 0.0, 250.0, 0.0), 'max_width_caps_a_filling_child_and_gives_the_rest_to_others: b')
}

fn min_width_raises_content_and_wins_over_max() {
    var t = core.layout_tree_new()
    t.open(core.style_row())
    var small = t.leaf(core.style_default().min_w(40.0), 10.0, 10.0)
    var both = t.leaf(core.style_default().min_w(60.0).max_w(40.0), 10.0, 10.0)
    var fixed_leaf = t.leaf(core.style_default().w_px(500.0).max_w(200.0), 0.0, 0.0)
    t.layout()
    tk.check(rect_of(&t, small).w == 40.0, 'min_width_raises_content_and_wins_over_max: small')
    tk.check(rect_of(&t, both).w == 60.0, 'min_width_raises_content_and_wins_over_max: the minimum wins')
    tk.check(rect_of(&t, fixed_leaf).w == 200.0, 'min_width_raises_content_and_wins_over_max: a fixed width is also capped by the maximum')
}

fn text_wraps_inside_a_capped_container() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(400.0))
    var bubble = t.open(core.style_column().max_w(120.0).p(10.0))
    var text = t.wrap_leaf(core.style_default(), 300.0, 20.0, 40.0)
    t.close()
    t.layout()
    tk.check(rect_of(&t, bubble).w == 120.0, 'text_wraps_inside_a_capped_container: bubble')
    tk.check(rect_of(&t, text).w == 100.0, 'text_wraps_inside_a_capped_container: text wraps within the maximum')
}

fn heights_respect_their_limits() {
    var t = core.layout_tree_new()
    t.open(core.style_column().h_px(300.0))
    var short = t.leaf(core.style_default().min_h(48.0), 10.0, 20.0)
    var tall = t.leaf(core.style_default().h_fill().max_h(100.0), 10.0, 20.0)
    t.layout()
    tk.check(rect_of(&t, short).h == 48.0, 'heights_respect_their_limits: short')
    tk.check(rect_of(&t, tall).h == 100.0, 'heights_respect_their_limits: tall')
}

fn floats_respect_their_limits() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(800.0).h_px(600.0))
    var panel = t.open_float(core.style_column().max_w(200.0), core.place_center())
    t.leaf(core.style_default(), 500.0, 20.0)
    t.close()
    t.layout()
    tk.check(rect_of(&t, panel).w == 200.0, 'floats_respect_their_limits')
}

fn space_freed_by_a_capped_child_goes_to_a_child_held_at_its_content() {
    // A exceeds its 150 share and B is capped at 10, so A gets all B frees.
    var t = core.layout_tree_new()
    t.open(core.style_row().w_px(300.0))
    var a = t.leaf(core.style_default().w_fill(), 200.0, 10.0)
    var b = t.leaf(core.style_default().w_fill().max_w(10.0), 0.0, 10.0)
    t.layout()
    tk.check(rect_of(&t, a).w == 290.0, 'space_freed_by_a_capped_child_goes_to_a_child_held_at_its_content: a')
    tk.check(rect_of(&t, b).w == 10.0, 'space_freed_by_a_capped_child_goes_to_a_child_held_at_its_content: b')
}

fn the_same_holds_vertically() {
    var t = core.layout_tree_new()
    t.open(core.style_column().h_px(300.0))
    var a = t.leaf(core.style_default().h_fill(), 10.0, 200.0)
    var b = t.leaf(core.style_default().h_fill().max_h(10.0), 10.0, 0.0)
    t.layout()
    tk.check(rect_of(&t, a).h == 290.0 && rect_of(&t, b).h == 10.0, 'the_same_holds_vertically')
}

// Style { clip: true, ..style }
fn clipped(core.style_t style):core.style_t {
    var s = style
    s.clip = true
    return s
}

fn a_scroll_container_with_a_maximum_fits_its_content_up_to_it() {
    var t = core.layout_tree_new()
    t.open(core.style_column())
    var short = t.open(clipped(core.style_column().max_h(100.0)))
    t.leaf(fixed(20.0, 40.0), 0.0, 0.0)
    t.close()
    var tall = t.open(clipped(core.style_column().max_h(100.0)))
    var i = 0
    for i < 5 {
        t.leaf(fixed(20.0, 40.0), 0.0, 0.0)
        i += 1
    }
    t.close()
    var plain = t.open(clipped(core.style_column()))
    t.leaf(fixed(20.0, 40.0), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_of(&t, short).h == 40.0, 'a_scroll_container_with_a_maximum_fits_its_content_up_to_it: content below the maximum: sized by content')
    tk.check(rect_of(&t, tall).h == 100.0, 'a_scroll_container_with_a_maximum_fits_its_content_up_to_it: above the maximum: capped, the rest scrolls')
    tk.check(rect_of(&t, plain).h == 0.0, 'a_scroll_container_with_a_maximum_fits_its_content_up_to_it: no maximum: still set by stretch or fixed size')
}

// A text leaf of size (w, h) with the given baseline.
fn text_leaf(ptr<core.layout_tree_t> t, f32 w, f32 h, f32 baseline):u32 {
    var leaf = t.leaf(core.style_default(), w, h)
    t.set_baseline(leaf, baseline)
    return leaf
}

fn a_stack_overlaps_its_children_and_aligns_each_by_itself() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_stack().p(10.0))
    var big = t.leaf(fixed(100.0, 60.0), 0.0, 0.0)
    var corner = t.leaf(fixed(20.0, 10.0).self_start().justify_self_end(), 0.0, 0.0)
    var middle = t.leaf(fixed(40.0, 20.0).self_center().justify_self_center(), 0.0, 0.0)
    var bottom = t.leaf(fixed(30.0, 10.0).self_end(), 0.0, 0.0)
    var filling = t.leaf(core.style_default().fill(), 0.0, 0.0)
    t.close()
    t.layout()
    // As large as the largest child plus padding.
    tk.check(rect_is(&t, root, 0.0, 0.0, 120.0, 80.0), 'a_stack_overlaps_its_children_and_aligns_each_by_itself: root')
    tk.check(rect_is(&t, big, 10.0, 10.0, 100.0, 60.0), 'a_stack_overlaps_its_children_and_aligns_each_by_itself: big')
    tk.check(rect_is(&t, corner, 90.0, 10.0, 20.0, 10.0), 'a_stack_overlaps_its_children_and_aligns_each_by_itself: corner')
    tk.check(rect_is(&t, middle, 40.0, 30.0, 40.0, 20.0), 'a_stack_overlaps_its_children_and_aligns_each_by_itself: middle')
    tk.check(rect_is(&t, bottom, 10.0, 60.0, 30.0, 10.0), 'a_stack_overlaps_its_children_and_aligns_each_by_itself: bottom')
    tk.check(rect_is(&t, filling, 10.0, 10.0, 100.0, 60.0), 'a_stack_overlaps_its_children_and_aligns_each_by_itself: filling')
}

fn a_stack_aligns_children_by_its_own_alignment_unless_they_set_theirs() {
    var t = core.layout_tree_new()
    t.open(core.style_stack().w_px(100.0).h_px(100.0).center())
    var centered = t.leaf(fixed(20.0, 20.0), 0.0, 0.0)
    var own = t.leaf(fixed(20.0, 20.0).self_end().justify_self_start(), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_is(&t, centered, 40.0, 40.0, 20.0, 20.0), 'a_stack_aligns_children_by_its_own_alignment_unless_they_set_theirs: centered')
    tk.check(rect_is(&t, own, 0.0, 80.0, 20.0, 20.0), 'a_stack_aligns_children_by_its_own_alignment_unless_they_set_theirs: own')
}

fn a_child_overrides_the_cross_alignment_of_its_container() {
    var t = core.layout_tree_new()
    t.open(core.style_row().h_px(60.0).items_start())
    var top = t.leaf(fixed(10.0, 20.0), 0.0, 0.0)
    var middle = t.leaf(fixed(10.0, 20.0).self_center(), 0.0, 0.0)
    var bottom = t.leaf(fixed(10.0, 20.0).self_end(), 0.0, 0.0)
    var tall = t.leaf(core.style_default().w_px(10.0).self_stretch(), 0.0, 5.0)
    t.close()
    t.open(core.style_column().w_px(80.0))
    var left = t.leaf(fixed(10.0, 10.0), 0.0, 0.0)
    var right = t.leaf(fixed(10.0, 10.0).self_end(), 0.0, 0.0)
    var wide = t.leaf(core.style_default().h_px(10.0).self_stretch(), 5.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_of(&t, top).y == 0.0 && rect_of(&t, middle).y == 20.0 && rect_of(&t, bottom).y == 40.0, 'a_child_overrides_the_cross_alignment_of_its_container: row')
    tk.check(rect_is(&t, tall, 30.0, 0.0, 10.0, 60.0), 'a_child_overrides_the_cross_alignment_of_its_container: tall')
    tk.check(rect_of(&t, left).x == 0.0 && rect_of(&t, right).x == 70.0, 'a_child_overrides_the_cross_alignment_of_its_container: column')
    tk.check(rect_of(&t, wide).w == 80.0, 'a_child_overrides_the_cross_alignment_of_its_container: wide')
}

fn baselines_of_text_in_a_row_meet_on_one_line() {
    var t = core.layout_tree_new()
    var row = t.open(core.style_row().items_baseline().with_gap(4.0))
    // Heights 30 and 15, baselines 24 and 12.
    var big = text_leaf(&t, 40.0, 30.0, 24.0)
    var small = text_leaf(&t, 20.0, 15.0, 12.0)
    // Padding pushes the baseline down.
    var boxed = t.open(core.style_row().p(5.0))
    text_leaf(&t, 20.0, 15.0, 12.0)
    t.close()
    // Textless: bottom on the baseline.
    var icon = t.leaf(fixed(10.0, 10.0), 0.0, 0.0)
    // Own alignment still applies.
    var top = t.leaf(fixed(10.0, 10.0).self_start(), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_of(&t, big).y == 0.0, 'baselines_of_text_in_a_row_meet_on_one_line: big')
    tk.check(rect_of(&t, small).y == 12.0, 'baselines_of_text_in_a_row_meet_on_one_line: 24 - 12')
    tk.check(rect_of(&t, boxed).y == 7.0, 'baselines_of_text_in_a_row_meet_on_one_line: 24 - (5 + 12)')
    tk.check(rect_of(&t, icon).y == 14.0, 'baselines_of_text_in_a_row_meet_on_one_line: 24 - 10')
    tk.check(rect_of(&t, top).y == 0.0, 'baselines_of_text_in_a_row_meet_on_one_line: top')
    // 24 above the baseline plus the deepest below (boxed: 25 - 17 = 8).
    tk.check(rect_of(&t, row).h == 32.0, 'baselines_of_text_in_a_row_meet_on_one_line: row height')
}

fn a_column_inside_a_baseline_row_uses_its_first_line() {
    var t = core.layout_tree_new()
    t.open(core.style_row().items_baseline())
    var label = text_leaf(&t, 30.0, 20.0, 16.0)
    var lines = t.open(core.style_column().with_gap(2.0))
    text_leaf(&t, 30.0, 30.0, 24.0)
    text_leaf(&t, 30.0, 30.0, 24.0)
    t.close()
    t.close()
    t.layout()
    tk.check(rect_of(&t, label).y == 8.0 && rect_of(&t, lines).y == 0.0, 'a_column_inside_a_baseline_row_uses_its_first_line')
}

fn free_space_is_spread_around_or_evenly() {
    var t = core.layout_tree_new()
    t.open(core.style_row().w_px(100.0).justify_around())
    var a0 = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    var a1 = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    t.close()
    t.open(core.style_row().w_px(100.0).justify_evenly())
    var e0 = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    var e1 = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    t.close()
    t.layout()
    // 60 free: 15 on each side.
    tk.check(rect_of(&t, a0).x == 15.0 && rect_of(&t, a1).x == 65.0, 'free_space_is_spread_around_or_evenly: around')
    // 60 free: three gaps of 20.
    tk.check(rect_of(&t, e0).x == 20.0 && rect_of(&t, e1).x == 60.0, 'free_space_is_spread_around_or_evenly: evenly')
}

fn an_aspect_ratio_sets_the_height_from_the_width_or_the_width_from_a_fixed_height() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(160.0))
    var ratio = (16.0 as f32) / (9.0 as f32)
    var video = t.leaf(core.style_default().w_fill().with_aspect_ratio(ratio), 0.0, 0.0)
    var square = t.leaf(core.style_default().w_px(40.0).with_aspect_ratio(1.0), 0.0, 0.0)
    var by_height = t.leaf(core.style_default().h_px(30.0).with_aspect_ratio(2.0), 0.0, 0.0)
    // Ignored with a fixed height or a ratio that is not positive.
    var fixed_both = t.leaf(fixed(50.0, 10.0).with_aspect_ratio(1.0), 0.0, 0.0)
    var ignored = t.leaf(core.style_default().w_px(40.0).with_aspect_ratio(0.0), 0.0, 7.0)
    t.close()
    t.layout()
    tk.check(rect_is(&t, video, 0.0, 0.0, 160.0, 90.0), 'an_aspect_ratio_sets_the_height_from_the_width_or_the_width_from_a_fixed_height: video')
    tk.check(rect_is(&t, square, 0.0, 90.0, 40.0, 40.0), 'an_aspect_ratio_sets_the_height_from_the_width_or_the_width_from_a_fixed_height: square')
    tk.check(rect_is(&t, by_height, 0.0, 130.0, 60.0, 30.0), 'an_aspect_ratio_sets_the_height_from_the_width_or_the_width_from_a_fixed_height: by height')
    tk.check(rect_is(&t, fixed_both, 0.0, 160.0, 50.0, 10.0), 'an_aspect_ratio_sets_the_height_from_the_width_or_the_width_from_a_fixed_height: fixed both')
    tk.check(rect_of(&t, ignored).h == 7.0, 'an_aspect_ratio_sets_the_height_from_the_width_or_the_width_from_a_fixed_height: ignored')
}

fn horizontal_and_vertical_gaps_can_differ() {
    var t = core.layout_tree_new()
    // Column gap 4, line gap 10.
    t.open(core.style_row().flex_wrap().w_px(50.0).with_gap(4.0).with_gap_y(10.0).items_start())
    t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    var cell1 = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    var cell2 = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    t.close()
    // Columns use the vertical gap, rows the horizontal.
    var column = t.open(core.style_column().with_gap(2.0).with_gap_y(6.0))
    t.leaf(fixed(10.0, 10.0), 0.0, 0.0)
    t.leaf(fixed(10.0, 10.0), 0.0, 0.0)
    t.close()
    var row = t.open(core.style_row().with_gap(2.0).with_gap_x(7.0).with_gap_y(99.0))
    t.leaf(fixed(10.0, 10.0), 0.0, 0.0)
    t.leaf(fixed(10.0, 10.0), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_of(&t, cell1).x == 24.0, 'horizontal_and_vertical_gaps_can_differ: second cell')
    tk.check(rect_of(&t, cell2).x == 0.0 && rect_of(&t, cell2).y == 20.0, 'horizontal_and_vertical_gaps_can_differ: third cell')
    tk.check(rect_of(&t, column).h == 26.0, 'horizontal_and_vertical_gaps_can_differ: column')
    tk.check(rect_of(&t, row).w == 27.0, 'horizontal_and_vertical_gaps_can_differ: row')
}

// Moved from core/layout_lines_test.x (test_line_break).
fn a_line_break_ends_the_line_and_what_grows_takes_only_its_rest() {
    var t = core.layout_tree_new()
    t.open(core.style_row().flex_wrap().w_px(100.0).with_gap(8.0).justify_start().items_start())
    t.leaf(fixed(40.0, 10.0), 0.0, 0.0)
    var grow = t.leaf(core.style_default().w(core.sizing_grow(1.0)).h(core.sizing_fixed(10.0)), 0.0, 0.0)
    var line_break = t.leaf(core.style_default().set_absolute(), 0.0, 0.0)
    t.nodes[line_break].breaks = true
    var next = t.leaf(core.style_default().w(core.sizing_grow(1.0)).h(core.sizing_fixed(10.0)), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_of(&t, grow).w == 52.0, 'a_line_break_ends_the_line_and_what_grows_takes_only_its_rest: the grower takes its line rest')
    // The next line is a height and a gap down, as when a line wraps by itself, and has its own room.
    tk.check(rect_is(&t, next, 0.0, 18.0, 100.0, 10.0), 'a_line_break_ends_the_line_and_what_grows_takes_only_its_rest: the next line has its own room')
}

// Three texts of width 100 and minimum 20 in 200: 100 to give up. The leaves are nodes 1 to 3.
fn priority_widths(f32 p0, f32 p1, f32 p2):core.layout_tree_t {
    var t = core.layout_tree_new()
    t.open(core.style_row().w_px(200.0))
    t.wrap_leaf(core.style_default().with_layout_priority(p0), 100.0, 10.0, 20.0)
    t.wrap_leaf(core.style_default().with_layout_priority(p1), 100.0, 10.0, 20.0)
    t.wrap_leaf(core.style_default().with_layout_priority(p2), 100.0, 10.0, 20.0)
    t.close()
    t.layout()
    return t
}

fn widths_are(ptr<core.layout_tree_t> t, f32 a, f32 b, f32 c):bool {
    return t.nodes[1].rect.w == a && t.nodes[2].rect.w == b && t.nodes[3].rect.w == c
}

// Moved from core/layout_lines_test.x (test_priorities).
fn lower_priorities_give_way_first_when_a_row_does_not_fit() {
    // Equal priorities shrink together.
    var e = priority_widths(0.0, 0.0, 0.0)
    var third = (200.0 as f32) / (3.0 as f32)
    tk.check(tk.within(e.nodes[1].rect.w, third, 0.01) && tk.within(e.nodes[2].rect.w, third, 0.01) && tk.within(e.nodes[3].rect.w, third, 0.01), 'lower_priorities_give_way_first_when_a_row_does_not_fit: equal ones shrink together')
    // The others give 50 each.
    var a = priority_widths(1.0, 0.0, 0.0)
    tk.check(widths_are(&a, 100.0, 50.0, 50.0), 'lower_priorities_give_way_first_when_a_row_does_not_fit: the others give 50 each')
    // The higher level shrinks only after the lower is at its minimum.
    var b = priority_widths(1.0, 1.0, 0.0)
    tk.check(widths_are(&b, 90.0, 90.0, 20.0), 'lower_priorities_give_way_first_when_a_row_does_not_fit: the higher level shrinks after the lower is at its minimum')
    // The negative one gives 80 first; the others split 20.
    var c = priority_widths(0.0, -1.0, 0.0)
    tk.check(widths_are(&c, 90.0, 20.0, 90.0), 'lower_priorities_give_way_first_when_a_row_does_not_fit: the negative one gives first')
}

// Moved from core/layout_lines_test.x (test_grid_spans).
fn a_grid_with_fixed_columns_places_spans_and_wraps_them() {
    var t = core.layout_tree_new()
    // Width 320, 3 columns, gap 10: columns of 100.
    var grid = t.open(core.style_grid_cols(3).w_px(320.0).with_gap(10.0))
    var wide = t.leaf(core.style_default().with_col_span(2), 10.0, 20.0)
    var one = t.leaf(core.style_default(), 10.0, 20.0)
    // One column left is too few for a span of two.
    var a = t.leaf(core.style_default(), 10.0, 20.0)
    var b = t.leaf(core.style_default(), 10.0, 20.0)
    var wrapped = t.leaf(core.style_default().with_col_span(2), 10.0, 30.0)
    // The span is capped at the column count.
    var whole = t.leaf(core.style_default().with_col_span(9), 10.0, 20.0)
    t.close()
    t.layout()
    tk.check(rect_is(&t, wide, 0.0, 0.0, 210.0, 20.0), 'a_grid_with_fixed_columns_places_spans_and_wraps_them: two columns')
    tk.check(rect_is(&t, one, 220.0, 0.0, 100.0, 20.0), 'a_grid_with_fixed_columns_places_spans_and_wraps_them: one beside it')
    tk.check(rect_is(&t, a, 0.0, 30.0, 100.0, 20.0) && rect_of(&t, b).x == 110.0, 'a_grid_with_fixed_columns_places_spans_and_wraps_them: next line')
    tk.check(rect_is(&t, wrapped, 0.0, 60.0, 210.0, 30.0), 'a_grid_with_fixed_columns_places_spans_and_wraps_them: too few columns left wraps')
    tk.check(rect_is(&t, whole, 0.0, 100.0, 320.0, 20.0), 'a_grid_with_fixed_columns_places_spans_and_wraps_them: capped at the column count')
    tk.check(rect_of(&t, grid).h == 120.0, 'a_grid_with_fixed_columns_places_spans_and_wraps_them: grid height')
}

// Moved from core/layout_lines_test.x (test_offset).
fn an_offset_moves_an_element_without_moving_its_neighbors() {
    var t = core.layout_tree_new()
    var row = t.open(core.style_row().items_start())
    var a = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    var moved = t.open(fixed(20.0, 10.0).offset(5.0, -3.0))
    var inside = t.leaf(fixed(4.0, 4.0), 0.0, 0.0)
    t.close()
    var c = t.leaf(fixed(20.0, 10.0), 0.0, 0.0)
    t.close()
    t.layout()
    tk.check(rect_is(&t, row, 0.0, 0.0, 60.0, 10.0), 'an_offset_moves_an_element_without_moving_its_neighbors: the row keeps its size')
    tk.check(rect_of(&t, a).x == 0.0 && rect_of(&t, c).x == 40.0, 'an_offset_moves_an_element_without_moving_its_neighbors: neighbors stay')
    tk.check(rect_is(&t, moved, 25.0, -3.0, 20.0, 10.0), 'an_offset_moves_an_element_without_moving_its_neighbors: moved')
    // Content moves along.
    tk.check(rect_of(&t, inside).x == 25.0 && rect_of(&t, inside).y == -3.0, 'an_offset_moves_an_element_without_moving_its_neighbors: content moves along')
}

fn stretch_case(core.style_t container, string name) {
    var t = core.layout_tree_new()
    t.open(container.items_stretch())
    var tall = t.leaf(core.style_default().w_px(45.0), 45.0, 30.0)
    var short = t.leaf(core.style_default().w_px(45.0), 45.0, 10.0)
    // The second line has its own height; a stretched container passes it to its children.
    var own = t.leaf(core.style_default().w_px(45.0).self_start(), 45.0, 25.0)
    var boxed = t.open(core.style_column().w_px(45.0).items_start())
    var inside = t.leaf(core.style_default().h_fill(), 10.0, 5.0)
    t.close()
    t.close()
    t.layout()
    tk.check(rect_of(&t, tall).h == 30.0 && rect_of(&t, short).h == 30.0, tk.cat('stretch_fills_the_height_of_each_line_in_wrapping_rows_and_grids: the line height ', name))
    tk.check(rect_of(&t, own).h == 25.0, tk.cat('stretch_fills_the_height_of_each_line_in_wrapping_rows_and_grids: self_start keeps its own ', name))
    tk.check(rect_of(&t, boxed).h == 25.0 && rect_of(&t, inside).h == 25.0, tk.cat('stretch_fills_the_height_of_each_line_in_wrapping_rows_and_grids: passed to the children ', name))
}

// Moved from core/layout_lines_test.x (test_stretch_lines).
fn stretch_fills_the_height_of_each_line_in_wrapping_rows_and_grids() {
    stretch_case(core.style_row().flex_wrap().w_px(100.0).with_gap(10.0), 'row')
    stretch_case(core.style_grid_cols(2).w_px(100.0).with_gap(10.0), 'grid')
    // self_stretch alone, and a fixed height is kept.
    var t = core.layout_tree_new()
    t.open(core.style_grid_cols(3).w_px(300.0).items_start())
    var tall = t.leaf(core.style_default(), 10.0, 40.0)
    var stretched = t.leaf(core.style_default().self_stretch(), 10.0, 10.0)
    var fixed_height = t.leaf(core.style_default().h_px(15.0).self_stretch(), 10.0, 10.0)
    t.close()
    t.layout()
    tk.check(rect_of(&t, tall).h == 40.0, 'stretch_fills_the_height_of_each_line_in_wrapping_rows_and_grids: tall')
    tk.check(rect_of(&t, stretched).h == 40.0, 'stretch_fills_the_height_of_each_line_in_wrapping_rows_and_grids: self_stretch alone')
    tk.check(rect_of(&t, fixed_height).h == 15.0, 'stretch_fills_the_height_of_each_line_in_wrapping_rows_and_grids: a fixed height is kept')
}

// Moved from core/layout_lines_test.x (test_margins).
fn margins_add_space_around_a_child() {
    var t = core.layout_tree_new()
    t.open(core.style_column().w_px(100.0).items_start())
    var row = t.open(core.style_row().items_start())
    var a = t.leaf(fixed(20.0, 10.0).m(5.0), 0.0, 0.0)
    var b = t.leaf(fixed(10.0, 10.0).mx(3.0), 0.0, 0.0)
    t.close()
    var fill = t.leaf(core.style_default().w_fill().h(core.sizing_fixed(5.0)).mx(10.0), 0.0, 0.0)
    t.layout()
    tk.check(rect_is(&t, row, 0.0, 0.0, 46.0, 20.0), 'margins_add_space_around_a_child: row')
    tk.check(rect_is(&t, a, 5.0, 5.0, 20.0, 10.0), 'margins_add_space_around_a_child: a')
    tk.check(rect_is(&t, b, 33.0, 0.0, 10.0, 10.0), 'margins_add_space_around_a_child: b')
    // A filling child fills what its margins leave.
    tk.check(rect_is(&t, fill, 10.0, 20.0, 80.0, 5.0), 'margins_add_space_around_a_child: a filling child fills what its margins leave')
}

// Moved from core/layout_lines_test.x (test_absolute).
fn absolute_children_take_no_space_and_sit_by_their_insets() {
    var t = core.layout_tree_new()
    var root = t.open(core.style_row().p(10.0).items_start())
    var a = t.leaf(fixed(20.0, 20.0), 0.0, 0.0)
    var badge = t.leaf(fixed(10.0, 10.0).set_absolute().top(-4.0).right(-4.0), 0.0, 0.0)
    var cover = t.leaf(core.style_default().set_absolute().with_inset(0.0), 0.0, 0.0)
    var centered = t.leaf(fixed(10.0, 10.0).set_absolute().justify_self_center().self_center(), 0.0, 0.0)
    var b = t.leaf(fixed(20.0, 20.0), 0.0, 0.0)
    t.layout()
    tk.check(rect_is(&t, root, 0.0, 0.0, 60.0, 40.0), 'absolute_children_take_no_space_and_sit_by_their_insets: root')
    tk.check(rect_is(&t, a, 10.0, 10.0, 20.0, 20.0), 'absolute_children_take_no_space_and_sit_by_their_insets: a')
    tk.check(rect_is(&t, b, 30.0, 10.0, 20.0, 20.0), 'absolute_children_take_no_space_and_sit_by_their_insets: b')
    tk.check(rect_is(&t, badge, 54.0, -4.0, 10.0, 10.0), 'absolute_children_take_no_space_and_sit_by_their_insets: badge')
    // Set against both edges, it stretches between them; set against none, it aligns.
    tk.check(rect_is(&t, cover, 0.0, 0.0, 60.0, 40.0), 'absolute_children_take_no_space_and_sit_by_their_insets: cover')
    tk.check(rect_is(&t, centered, 25.0, 15.0, 10.0, 10.0), 'absolute_children_take_no_space_and_sit_by_their_insets: centered')
}

fn main() {
    row_places_children_with_padding_and_gap()
    leaf_fits_content_plus_padding()
    grow_children_share_space_by_weight()
    equal_grow_columns_ignore_different_content()
    grow_on_cross_axis_fills_parent()
    percent_takes_share_of_inner_size()
    center_and_end_alignment()
    nested_grow_resolves_top_down()
    scroll_offsets_children_and_records_extent()
    content_far_down_a_scroll_area_keeps_its_fractions()
    clipped_container_does_not_grow_with_content()
    subtree_end_marks_contiguous_range()
    a_size_that_is_not_a_number_counts_as_none()
    wrapping_text_shrinks_to_its_column()
    fit_containers_shrink_with_their_text()
    text_never_shrinks_below_its_widest_word()
    fill_columns_with_long_text_still_share_equally()
    floats_take_no_space_and_open_below_their_anchor()
    floats_flip_above_and_stay_inside_the_window()
    a_menu_at_a_point_opens_up_and_left_when_it_does_not_fit()
    a_float_too_tall_for_either_side_opens_on_the_roomier_one()
    a_panel_takes_the_room_on_the_roomier_side()
    fill_and_center_floats_use_the_window()
    a_float_moves_by_its_offset()
    wrapping_row_breaks_lines_and_grows_in_height()
    wrapping_row_shares_free_space_within_each_line()
    grid_fits_as_many_equal_columns_as_possible()
    max_width_caps_a_filling_child_and_gives_the_rest_to_others()
    min_width_raises_content_and_wins_over_max()
    text_wraps_inside_a_capped_container()
    heights_respect_their_limits()
    floats_respect_their_limits()
    space_freed_by_a_capped_child_goes_to_a_child_held_at_its_content()
    the_same_holds_vertically()
    a_scroll_container_with_a_maximum_fits_its_content_up_to_it()
    a_stack_overlaps_its_children_and_aligns_each_by_itself()
    a_stack_aligns_children_by_its_own_alignment_unless_they_set_theirs()
    a_child_overrides_the_cross_alignment_of_its_container()
    baselines_of_text_in_a_row_meet_on_one_line()
    a_column_inside_a_baseline_row_uses_its_first_line()
    free_space_is_spread_around_or_evenly()
    an_aspect_ratio_sets_the_height_from_the_width_or_the_width_from_a_fixed_height()
    horizontal_and_vertical_gaps_can_differ()
    a_line_break_ends_the_line_and_what_grows_takes_only_its_rest()
    lower_priorities_give_way_first_when_a_row_does_not_fit()
    a_grid_with_fixed_columns_places_spans_and_wraps_them()
    an_offset_moves_an_element_without_moving_its_neighbors()
    stretch_fills_the_height_of_each_line_in_wrapping_rows_and_grids()
    margins_add_space_around_a_child()
    absolute_children_take_no_space_and_sit_by_their_insets()
    tk.report('u_layout')
}
