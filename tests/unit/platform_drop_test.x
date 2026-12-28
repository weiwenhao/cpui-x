#!target darwin

import objc
import objc.app_kit as ak
import objc.foundation as ns
import cpui.src.core
import cpui.src.testkit as tk

// Unit test of crates/cpui/src/platform/apple/drop (tests.rs): what is dragged over a view is
// reported where it is and taken on a drop.

// The pasteboard and place the fake dragging info reports.
ak.ns_pasteboard_t g_board = null
objc.point_t g_place = objc.point_t{}
ak.ns_drag_operation_t g_mask = ak.NS_DRAG_OPERATION_COPY

fn board(anyptr self, objc.sel_t sel):ak.ns_pasteboard_t { return g_board }

fn mask(anyptr self, objc.sel_t sel):ak.ns_drag_operation_t { return g_mask }

fn location(anyptr self, objc.sel_t sel):objc.point_t { return g_place }

// An object that answers as the system's dragging info does.
fn info_new():anyptr {
    var c = objc.new_class('CPUITestDraggingInfo', ns.ns_object_t.class())
    ak.ns_dragging_info_t.impl_dragging_pasteboard(c, board)
    ak.ns_dragging_info_t.impl_dragging_source_operation_mask(c, mask)
    ak.ns_dragging_info_t.impl_dragging_location(c, location)
    return objc.msg0<anyptr>(c.done(), objc.sel('new'))
}

fn what_is_dragged_over_a_view_is_reported_where_it_is_and_taken_on_a_drop() {
    var info = info_new()
    var view = ak.ns_view_t.alloc().init_with_frame(objc.rect(0.0, 0.0, 200.0, 100.0)) as anyptr
    tk.check(core.platform_native_drop_register(view), 'drop: the view is registered')

    g_board = ak.ns_pasteboard_t.pasteboard_with_unique_name()
    g_board.clear_contents()
    g_board.set_string_for_type(ns.text('a\r\nb'), ak.ns_pasteboard_type_string())

    // The view is not flipped, so y counts from the bottom: 30 from it is 70 from the top.
    g_place = objc.point(10.0, 30.0)
    tk.check(core.platform_native_drop_dragging(view, info) == ak.NS_DRAG_OPERATION_COPY, 'drop: text is copied')
    var taken = core.platform_native_drop_take(view)
    var hover = taken[1]
    tk.check(taken[0] && hover.has_hover, 'drop: hovering')
    tk.check(hover.hover.kinds.text && !hover.hover.kinds.files, 'drop: the kinds are text')
    tk.check(hover.hover.at_x == 10.0 && hover.hover.at_y == 70.0, 'drop: where it is, from the top')

    tk.check(core.platform_native_drop_perform(view, info), 'drop: the text is taken')
    var dropped = core.platform_native_drop_take(view)
    tk.check(dropped[0] && !dropped[1].has_hover, 'drop: the hover ends')
    tk.check(dropped[1].has_text && dropped[1].text == 'a\nb', 'drop: the text with LF newlines')
    tk.check(dropped[1].has_at && dropped[1].at_x == 10.0 && dropped[1].at_y == 70.0, 'drop: where it dropped')

    // Files are not also text, and a drag of neither is refused.
    g_board.clear_contents()
    g_board.write_objects(ns.ns_array_t.array_with_object(ns.ns_url_t.file_url_with_path(ns.text('/tmp/a.txt')) as anyptr))
    g_board.set_string_for_type(ns.text('a\r\nb'), ak.ns_pasteboard_type_string())
    tk.check(core.platform_native_drop_dragging(view, info) == ak.NS_DRAG_OPERATION_COPY, 'drop: files are copied')
    var files_hover = core.platform_native_drop_take(view)
    tk.check(files_hover[0] && files_hover[1].has_hover, 'drop: hovering with files')
    tk.check(files_hover[1].hover.kinds.files && !files_hover[1].hover.kinds.text, 'drop: the kinds are files, not text')
    tk.check(core.platform_native_drop_perform(view, info), 'drop: the files are taken')
    var files = core.platform_native_drop_take(view)[1].files
    tk.check(files.len() == 1 && files[0] == '/tmp/a.txt', 'drop: the file by its path')

    // A source that allows only a move gets no answer, and an empty drag none either.
    g_mask = ak.NS_DRAG_OPERATION_MOVE
    tk.check(core.platform_native_drop_dragging(view, info) == ak.NS_DRAG_OPERATION_NONE, 'drop: a move is refused')
    g_mask = ak.NS_DRAG_OPERATION_GENERIC
    tk.check(core.platform_native_drop_dragging(view, info) == ak.NS_DRAG_OPERATION_GENERIC, 'drop: generic is answered')
    g_board.clear_contents()
    tk.check(core.platform_native_drop_dragging(view, info) == ak.NS_DRAG_OPERATION_NONE, 'drop: an empty drag is refused')
    tk.check(!core.platform_native_drop_perform(view, info), 'drop: nothing taken')

    core.platform_native_drop_forget(view)
    objc.release(view)
}

fn main() {
    what_is_dragged_over_a_view_is_reported_where_it_is_and_taken_on_a_drop()
    tk.report('u_platform_drop')
}
