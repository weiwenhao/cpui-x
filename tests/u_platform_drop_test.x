import cpui.core as core
import cpui.testkit as tk
import libc

// Unit test of crates/cpui/src/platform/apple/drop (tests.rs): what is dragged over a view is
// reported where it is and taken on a drop. The test reaches the Objective-C runtime as the
// backend does: through dlsym and objc_msgSend.

#linkid dlopen
fn t_dlopen(anyptr path, i32 mode):anyptr

#linkid dlsym
fn t_dlsym(anyptr handle, anyptr name):anyptr

type t_closure_t = struct {
    anyptr addr
    anyptr env
}

type t_point_t = struct {
    f64 x
    f64 y
}

type t_cls_fn_t = fn(anyptr):anyptr
type t_send0_fn_t = fn(anyptr, anyptr):anyptr
type t_send1_fn_t = fn(anyptr, anyptr, anyptr):anyptr
type t_send2_fn_t = fn(anyptr, anyptr, anyptr, anyptr):anyptr
type t_send_rect_fn_t = fn(anyptr, anyptr, f64, f64, f64, f64):anyptr
type t_alloc_class_fn_t = fn(anyptr, anyptr, u64):anyptr
type t_add_method_fn_t = fn(anyptr, anyptr, anyptr, anyptr):i32
type t_void_obj_fn_t = fn(anyptr):void

u64 g_objc_get_class = 0
u64 g_sel_register = 0
u64 g_msg_send = 0
u64 g_appkit = 0

fn cstr(string s):anyptr {
    return s.to_cstr() as anyptr
}

fn sym(string name):anyptr {
    return t_dlsym(-2 as anyptr, cstr(name))
}

fn objc_init():bool {
    g_appkit = t_dlopen(cstr('/System/Library/Frameworks/AppKit.framework/AppKit'), 2) as u64
    g_objc_get_class = sym('objc_getClass') as u64
    g_sel_register = sym('sel_registerName') as u64
    g_msg_send = sym('objc_msgSend') as u64
    return g_appkit != 0 && g_objc_get_class != 0 && g_sel_register != 0 && g_msg_send != 0
}

fn class(string name):anyptr {
    var c = t_closure_t{addr: g_objc_get_class as anyptr}
    var f = (&c as anyptr) as t_cls_fn_t
    return f(cstr(name))
}

fn sel(string name):anyptr {
    var c = t_closure_t{addr: g_sel_register as anyptr}
    var f = (&c as anyptr) as t_cls_fn_t
    return f(cstr(name))
}

fn send0(anyptr obj, string name):anyptr {
    var c = t_closure_t{addr: g_msg_send as anyptr}
    var f = (&c as anyptr) as t_send0_fn_t
    return f(obj, sel(name))
}

fn send1(anyptr obj, string name, anyptr a):anyptr {
    var c = t_closure_t{addr: g_msg_send as anyptr}
    var f = (&c as anyptr) as t_send1_fn_t
    return f(obj, sel(name), a)
}

fn send2(anyptr obj, string name, anyptr a, anyptr b):anyptr {
    var c = t_closure_t{addr: g_msg_send as anyptr}
    var f = (&c as anyptr) as t_send2_fn_t
    return f(obj, sel(name), a, b)
}

// An AppKit global NSString, such as NSPasteboardTypeString.
fn appkit_string(string name):anyptr {
    var at = t_dlsym(g_appkit as anyptr, cstr(name))
    if at == (0 as anyptr) { return 0 as anyptr }
    return *(at as ptr<anyptr>)
}

fn ns_string(string s):anyptr {
    return send1(class('NSString'), 'stringWithUTF8String:', cstr(s))
}

// The pasteboard and place the fake dragging info reports.
u64 g_board = 0
f64 g_place_x = 0.0
f64 g_place_y = 0.0
u64 g_mask = 1

fn board(anyptr this, anyptr cmd):anyptr {
    return g_board as anyptr
}

fn mask(anyptr this, anyptr cmd):u64 {
    return g_mask
}

fn location(anyptr this, anyptr cmd):t_point_t {
    return t_point_t{x: g_place_x, y: g_place_y}
}

// An object that answers as the system's dragging info does.
fn info():anyptr {
    var cls = class('CpuiTestDraggingInfo')
    if cls == (0 as anyptr) {
        var ac_c = t_closure_t{addr: sym('objc_allocateClassPair')}
        var alloc_fn = (&ac_c as anyptr) as t_alloc_class_fn_t
        cls = alloc_fn(class('NSObject'), cstr('CpuiTestDraggingInfo'), 0 as u64)
        var am = t_closure_t{addr: sym('class_addMethod')}
        var add_fn = (&am as anyptr) as t_add_method_fn_t
        add_fn(cls, sel('draggingPasteboard'), libc.to_cfn(board as anyptr), cstr('@@:'))
        add_fn(cls, sel('draggingSourceOperationMask'), libc.to_cfn(mask as anyptr), cstr('Q@:'))
        add_fn(cls, sel('draggingLocation'), libc.to_cfn(location as anyptr), cstr('{CGPoint=dd}@:'))
        var rc = t_closure_t{addr: sym('objc_registerClassPair')}
        var register_fn = (&rc as anyptr) as t_void_obj_fn_t
        register_fn(cls)
    }
    return send0(cls, 'new')
}

const COPY = 1
const GENERIC = 4
const NONE = 0

fn what_is_dragged_over_a_view_is_reported_where_it_is_and_taken_on_a_drop() {
    if core.platform_native_backend_name() != 'appkit-dynamic' { return }
    tk.check(objc_init(), 'drop: the Objective-C runtime')
    var c = t_closure_t{addr: g_msg_send as anyptr}
    var init_rect = (&c as anyptr) as t_send_rect_fn_t
    var view = init_rect(send0(class('NSView'), 'alloc'), sel('initWithFrame:'), 0.0, 0.0, 200.0, 100.0)
    tk.check(core.platform_native_drop_register(view), 'drop: the view is registered')

    var b = send0(class('NSPasteboard'), 'pasteboardWithUniqueName')
    g_board = b as u64
    send0(b, 'clearContents')
    var text = ns_string('a\r\nb')
    var string_type = appkit_string('NSPasteboardTypeString')
    send2(b, 'setString:forType:', text, string_type)

    // The view is not flipped, so y counts from the bottom: 30 from it is 70 from the top.
    g_place_x = 10.0
    g_place_y = 30.0
    tk.check(core.platform_native_drop_dragging(view, info()) == COPY, 'drop: text is copied')
    var taken = core.platform_native_drop_take(view)
    var hover = taken[1]
    tk.check(taken[0] && hover.has_hover, 'drop: hovering')
    tk.check(hover.hover.kinds.text && !hover.hover.kinds.files, 'drop: the kinds are text')
    tk.check(hover.hover.at_x == 10.0 && hover.hover.at_y == 70.0, 'drop: where it is, from the top')

    tk.check(core.platform_native_drop_perform(view, info()), 'drop: the text is taken')
    var dropped = core.platform_native_drop_take(view)
    tk.check(dropped[0] && !dropped[1].has_hover, 'drop: the hover ends')
    tk.check(dropped[1].has_text && dropped[1].text == 'a\nb', 'drop: the text with LF newlines')
    tk.check(dropped[1].has_at && dropped[1].at_x == 10.0 && dropped[1].at_y == 70.0, 'drop: where it dropped')

    // Files are not also text, and a drag of neither is refused.
    send0(b, 'clearContents')
    var url = send1(class('NSURL'), 'fileURLWithPath:', ns_string('/tmp/a.txt'))
    var urls = send1(class('NSArray'), 'arrayWithObject:', url)
    send1(b, 'writeObjects:', urls)
    send2(b, 'setString:forType:', text, string_type)
    tk.check(core.platform_native_drop_dragging(view, info()) == COPY, 'drop: files are copied')
    var files_hover = core.platform_native_drop_take(view)
    tk.check(files_hover[0] && files_hover[1].has_hover, 'drop: hovering with files')
    tk.check(files_hover[1].hover.kinds.files && !files_hover[1].hover.kinds.text, 'drop: the kinds are files, not text')
    tk.check(core.platform_native_drop_perform(view, info()), 'drop: the files are taken')
    var files = core.platform_native_drop_take(view)[1].files
    tk.check(files.len() == 1 && files[0] == '/tmp/a.txt', 'drop: the file by its path')

    // A source that allows only a move gets no answer, and an empty drag none either.
    g_mask = 16
    tk.check(core.platform_native_drop_dragging(view, info()) == NONE, 'drop: a move is refused')
    g_mask = GENERIC
    tk.check(core.platform_native_drop_dragging(view, info()) == GENERIC, 'drop: generic is answered')
    send0(b, 'clearContents')
    tk.check(core.platform_native_drop_dragging(view, info()) == NONE, 'drop: an empty drag is refused')
    tk.check(!core.platform_native_drop_perform(view, info()), 'drop: nothing taken')

    core.platform_native_drop_forget(view)
    send0(view, 'release')
}

fn main() {
    what_is_dragged_over_a_view_is_reported_where_it_is_and_taken_on_a_drop()
    tk.report('u_platform_drop')
}
