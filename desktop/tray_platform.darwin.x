mod desktop

import libc
import allocator as ac
import cpui.core as core

// Port of cpui-desktop/src/tray/platform/macos.rs: an NSStatusItem in the menu bar, its button's
// target (class CpuiTrayTarget) reporting clicks and picked menu items, on the main thread.

#linkid dlsym
fn tr_dlsym(anyptr handle, anyptr name):anyptr
#linkid dlopen
fn tr_dlopen(anyptr path, i32 mode):anyptr
#linkid pthread_main_np
fn tr_main_np():i32

type tr_closure_t = struct {
    anyptr addr
    anyptr env
}

type tr_obj_fn_t = fn(anyptr, anyptr):anyptr
type tr_obj1_fn_t = fn(anyptr, anyptr, anyptr):anyptr
type tr_f64_obj_fn_t = fn(anyptr, anyptr, f64):anyptr
type tr_i64_void_fn_t = fn(anyptr, anyptr, i64):void
type tr_size_void_fn_t = fn(anyptr, anyptr, f64, f64):void
type tr_size_obj_fn_t = fn(anyptr, anyptr, f64, f64):anyptr
type tr_item_fn_t = fn(anyptr, anyptr, anyptr, anyptr, anyptr):anyptr
type tr_bytes_fn_t = fn(anyptr, anyptr, anyptr, u64, u64):anyptr
type tr_u64_obj_fn_t = fn(anyptr, anyptr, u64):anyptr
type tr_rep_fn_t = fn(anyptr, anyptr, anyptr, i64, i64, i64, i64, i32, i32, anyptr, i64, i64):anyptr
type tr_class_fn_t = fn(anyptr):anyptr
type tr_alloc_class_fn_t = fn(anyptr, anyptr, u64):anyptr
type tr_add_method_fn_t = fn(anyptr, anyptr, anyptr, anyptr):i32

// NSVariableStatusItemLength, the menu bar's icon height, and NSControlStateValueOn/Off.
const TR_VARIABLE_LENGTH = -1.0
const TR_HEIGHT = 18.0
const TR_UTF8 = 4
const TR_EVENTS = 64

int g_tr_state = 0
u64 g_tr_msg = 0
u64 g_tr_class = 0
u64 g_tr_sel = 0
u64 g_tr_item = 0
u64 g_tr_button = 0
u64 g_tr_target = 0
// Events not yet taken: 0 for Clicked, else a retained NSString, the picked item's id.
[u64; 64] g_tr_events = []
int g_tr_events_n = 0
u64 g_tr_waker_cell = 0

fn tr_cstr(string s):anyptr {
    var c = s.to_cstr()
    return c as anyptr
}

fn tr_init():bool {
    if g_tr_state == 1 { return true }
    if g_tr_state == -1 { return false }
    g_tr_state = -1
    tr_dlopen(tr_cstr('/System/Library/Frameworks/AppKit.framework/AppKit'), 2)
    var ms = tr_dlsym(-2 as anyptr, tr_cstr('objc_msgSend'))
    var gc = tr_dlsym(-2 as anyptr, tr_cstr('objc_getClass'))
    var sr = tr_dlsym(-2 as anyptr, tr_cstr('sel_registerName'))
    if ms == (0 as anyptr) || gc == (0 as anyptr) || sr == (0 as anyptr) { return false }
    g_tr_msg = ms as u64
    g_tr_class = gc as u64
    g_tr_sel = sr as u64
    g_tr_state = 1
    return true
}

fn tr_cls(string name):anyptr {
    var c = tr_closure_t{addr: g_tr_class as anyptr}
    var f = (&c as anyptr) as tr_class_fn_t
    return f(tr_cstr(name))
}

fn tr_sel(string name):anyptr {
    var c = tr_closure_t{addr: g_tr_sel as anyptr}
    var f = (&c as anyptr) as tr_class_fn_t
    return f(tr_cstr(name))
}

fn tr_obj(anyptr o, anyptr sel):anyptr {
    var c = tr_closure_t{addr: g_tr_msg as anyptr}
    var f = (&c as anyptr) as tr_obj_fn_t
    return f(o, sel)
}

fn tr_obj1(anyptr o, anyptr sel, anyptr a):anyptr {
    var c = tr_closure_t{addr: g_tr_msg as anyptr}
    var f = (&c as anyptr) as tr_obj1_fn_t
    return f(o, sel, a)
}

fn tr_set_i64(anyptr o, anyptr sel, i64 v):void {
    var c = tr_closure_t{addr: g_tr_msg as anyptr}
    var f = (&c as anyptr) as tr_i64_void_fn_t
    f(o, sel, v)
}

fn tr_ns_string(string text):anyptr {
    var alloc = tr_obj(tr_cls('NSString'), tr_sel('alloc'))
    var c = tr_closure_t{addr: g_tr_msg as anyptr}
    var f = (&c as anyptr) as tr_bytes_fn_t
    var bytes = 0 as anyptr
    if text.len() > 0 { bytes = text.ref() }
    return f(alloc, tr_sel('initWithBytes:length:encoding:'), bytes, text.len() as u64, TR_UTF8 as u64)
}

fn tr_rust_string(anyptr ns):string {
    if ns == (0 as anyptr) { return '' }
    var c = tr_closure_t{addr: g_tr_msg as anyptr}
    var f = (&c as anyptr) as tr_u64_obj_fn_t
    var data = f(ns, tr_sel('dataUsingEncoding:'), TR_UTF8 as u64)
    if data == (0 as anyptr) { return '' }
    var length = tr_obj(data, tr_sel('length')) as u64 as int
    var bytes = tr_obj(data, tr_sel('bytes'))
    if bytes == (0 as anyptr) || length <= 0 { return '' }
    return string.alloc(&ac.heap, bytes, length)
}

fn tr_push(u64 event):void {
    if g_tr_events_n >= TR_EVENTS {
        if event != 0 { tr_obj(event as anyptr, tr_sel('release')) }
        return
    }
    g_tr_events[g_tr_events_n] = event
    g_tr_events_n += 1
    if g_tr_waker_cell != 0 { (*(g_tr_waker_cell as anyptr as ptr<core.waker_t>)).wake() }
}

// Target clicked: the icon was clicked (it has no menu).
fn tr_clicked(anyptr this, anyptr cmd, anyptr sender):void {
    tr_push(0)
}

// Target picked: a menu item was picked; its id is the represented object.
fn tr_picked(anyptr this, anyptr cmd, anyptr sender):void {
    var id = tr_obj(sender, tr_sel('representedObject'))
    if id == (0 as anyptr) { id = tr_ns_string('') } else { id = tr_obj(id, tr_sel('retain')) }
    tr_push(id as u64)
}

fn tr_target_new():anyptr {
    var cls = tr_cls('CpuiTrayTarget')
    if cls == (0 as anyptr) {
        var ac_c = tr_closure_t{addr: tr_dlsym(-2 as anyptr, tr_cstr('objc_allocateClassPair'))}
        var ac_fn = (&ac_c as anyptr) as tr_alloc_class_fn_t
        cls = ac_fn(tr_cls('NSObject'), tr_cstr('CpuiTrayTarget'), 0 as u64)
        if cls == (0 as anyptr) { return 0 as anyptr }
        var am_c = tr_closure_t{addr: tr_dlsym(-2 as anyptr, tr_cstr('class_addMethod'))}
        var am_fn = (&am_c as anyptr) as tr_add_method_fn_t
        am_fn(cls, tr_sel('clicked:'), libc.to_cfn(tr_clicked as anyptr), tr_cstr('v@:@'))
        am_fn(cls, tr_sel('picked:'), libc.to_cfn(tr_picked as anyptr), tr_cstr('v@:@'))
        var rg_c = tr_closure_t{addr: tr_dlsym(-2 as anyptr, tr_cstr('objc_registerClassPair'))}
        var rg_fn = (&rg_c as anyptr) as tr_class_fn_t
        rg_fn(cls)
    }
    return tr_obj(tr_obj(cls, tr_sel('alloc')), tr_sel('init'))
}

// Backend::new: made on the main thread; the status item is retained here, as the system does
// not retain it.
fn tray_backend_new(string app_id, core.bitmap_t icon):desktop_error_t {
    if tr_main_np() != 1 { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the tray icon on macOS is made on the main thread'} }
    if !tr_init() { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'no AppKit'} }
    if g_tr_item != 0 { tray_backend_drop() }
    tr_obj(tr_cls('NSApplication'), tr_sel('sharedApplication'))
    var bar = tr_obj(tr_cls('NSStatusBar'), tr_sel('systemStatusBar'))
    if bar == (0 as anyptr) { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the menu bar gave no item'} }
    var c = tr_closure_t{addr: g_tr_msg as anyptr}
    var f = (&c as anyptr) as tr_f64_obj_fn_t
    var item = f(bar, tr_sel('statusItemWithLength:'), TR_VARIABLE_LENGTH)
    if item == (0 as anyptr) { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the menu bar gave no item'} }
    item = tr_obj(item, tr_sel('retain'))
    var button = tr_obj(item, tr_sel('button'))
    if button == (0 as anyptr) { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the menu bar item has no button'} }
    var target = tr_target_new()
    tr_obj1(button, tr_sel('setTarget:'), target)
    tr_obj1(button, tr_sel('setAction:'), tr_sel('clicked:'))
    g_tr_item = item as u64
    g_tr_button = button as u64
    g_tr_target = target as u64
    tray_backend_set_icon(icon)
    return desktop_error_t{kind: -1}
}

// image: an NSImage of the icon, premultiplied as an image of no bitmap format is, 18 points
// tall, a template if it is black and clear only; null for an empty icon.
fn tr_image(core.bitmap_t icon):anyptr {
    var width = icon.width as i64
    var height = icon.height as i64
    if width == 0 || height == 0 { return 0 as anyptr }
    var space = tr_ns_string('NSDeviceRGBColorSpace')
    var rep = tr_obj(tr_cls('NSBitmapImageRep'), tr_sel('alloc'))
    var rc = tr_closure_t{addr: g_tr_msg as anyptr}
    var rep_fn = (&rc as anyptr) as tr_rep_fn_t
    rep = rep_fn(rep, tr_sel('initWithBitmapDataPlanes:pixelsWide:pixelsHigh:bitsPerSample:samplesPerPixel:hasAlpha:isPlanar:colorSpaceName:bytesPerRow:bitsPerPixel:'), 0 as anyptr, width, height, 8, 4, 1, 0, space, width * 4, 32)
    if rep == (0 as anyptr) { return 0 as anyptr }
    var data = tr_obj(rep, tr_sel('bitmapData'))
    if data == (0 as anyptr) { return 0 as anyptr }
    var n = (width * height * 4) as int
    var i = 0
    for i < n && i + 3 < icon.rgba.len() {
        var alpha = icon.rgba[i + 3] as int
        var c = 0
        for c < 3 {
            *((data as int + i + c) as anyptr as ptr<u8>) = (((icon.rgba[i + c] as int) * alpha + 127) / 255) as u8
            c += 1
        }
        *((data as int + i + 3) as anyptr as ptr<u8>) = icon.rgba[i + 3]
        i += 4
    }
    var w = TR_HEIGHT * (width as f64) / (height as f64)
    var sc = tr_closure_t{addr: g_tr_msg as anyptr}
    var set_size = (&sc as anyptr) as tr_size_void_fn_t
    set_size(rep, tr_sel('setSize:'), w, TR_HEIGHT)
    var ic = tr_closure_t{addr: g_tr_msg as anyptr}
    var init_size = (&ic as anyptr) as tr_size_obj_fn_t
    var image = init_size(tr_obj(tr_cls('NSImage'), tr_sel('alloc')), tr_sel('initWithSize:'), w, TR_HEIGHT)
    if image == (0 as anyptr) { return 0 as anyptr }
    tr_obj1(image, tr_sel('addRepresentation:'), rep)
    i64 template = 0
    if tray_is_template(icon) { template = 1 }
    tr_set_i64(image, tr_sel('setTemplate:'), template)
    return image
}

fn tray_backend_set_icon(core.bitmap_t icon):void {
    if g_tr_button == 0 { return }
    tr_obj1(g_tr_button as anyptr, tr_sel('setImage:'), tr_image(icon))
}

fn tray_backend_set_tooltip(string tooltip):void {
    if g_tr_button == 0 { return }
    tr_obj1(g_tr_button as anyptr, tr_sel('setToolTip:'), tr_ns_string(tooltip))
}

fn tr_menu_item(string title, anyptr action):anyptr {
    var item = tr_obj(tr_cls('NSMenuItem'), tr_sel('alloc'))
    var c = tr_closure_t{addr: g_tr_msg as anyptr}
    var f = (&c as anyptr) as tr_item_fn_t
    item = f(item, tr_sel('initWithTitle:action:keyEquivalent:'), tr_ns_string(title), action, tr_ns_string(''))
    tr_obj1(item, tr_sel('setTarget:'), g_tr_target as anyptr)
    return item
}

// menu: the entries from `root` along the list; disabled items stay as given, not as the
// system's validation sees them.
fn tr_menu(tray_menu_t menu, int root):anyptr {
    var ns_menu = tr_obj(tr_obj(tr_cls('NSMenu'), tr_sel('alloc')), tr_sel('init'))
    tr_set_i64(ns_menu, tr_sel('setAutoenablesItems:'), 0)
    var at = root
    for at >= 0 {
        var node = menu.nodes[at]
        var item = 0 as anyptr
        if node.kind == TRAY_ENTRY_SEPARATOR {
            item = tr_obj(tr_cls('NSMenuItem'), tr_sel('separatorItem'))
        } else if node.kind == TRAY_ENTRY_ITEM {
            item = tr_menu_item(node.item.label, tr_sel('picked:'))
            tr_obj1(item, tr_sel('setRepresentedObject:'), tr_ns_string(node.item.id))
            i64 enabled = 1
            if node.item.disabled { enabled = 0 }
            tr_set_i64(item, tr_sel('setEnabled:'), enabled)
            i64 state = 0
            if node.item.has_checked && node.item.checked { state = 1 }
            tr_set_i64(item, tr_sel('setState:'), state)
        } else {
            item = tr_menu_item(node.label, 0 as anyptr)
            tr_obj1(item, tr_sel('setSubmenu:'), tr_menu(menu, node.child))
        }
        tr_obj1(ns_menu, tr_sel('addItem:'), item)
        at = node.next
    }
    return ns_menu
}

fn tray_backend_set_menu(tray_menu_t menu):void {
    if g_tr_item == 0 { return }
    var ns_menu = 0 as anyptr
    if menu.root >= 0 { ns_menu = tr_menu(menu, menu.root) }
    tr_obj1(g_tr_item as anyptr, tr_sel('setMenu:'), ns_menu)
}

fn tray_backend_wake_with(core.waker_t waker):void {
    if g_tr_waker_cell != 0 { return }
    var cell = vec<core.waker_t>.alloc(&ac.heap, waker, 1)
    g_tr_waker_cell = &cell[0] as anyptr as u64
}

fn tray_backend_take():vec<tray_event_t> {
    var out = vec<tray_event_t>.alloc(&ac.heap, tray_event_t{}, 0)
    var i = 0
    for i < g_tr_events_n {
        var event = g_tr_events[i]
        if event == 0 {
            out.push(tray_event_clicked())
        } else {
            out.push(tray_event_menu(tr_rust_string(event as anyptr)))
            tr_obj(event as anyptr, tr_sel('release'))
        }
        i += 1
    }
    g_tr_events_n = 0
    return out
}

// Drop for Backend: the button no longer sends to the target, which is about to go.
fn tray_backend_drop():void {
    if g_tr_item == 0 { return }
    tr_obj1(g_tr_button as anyptr, tr_sel('setTarget:'), 0 as anyptr)
    tr_obj1(g_tr_item as anyptr, tr_sel('setMenu:'), 0 as anyptr)
    var bar = tr_obj(tr_cls('NSStatusBar'), tr_sel('systemStatusBar'))
    if bar != (0 as anyptr) { tr_obj1(bar, tr_sel('removeStatusItem:'), g_tr_item as anyptr) }
    tr_obj(g_tr_item as anyptr, tr_sel('release'))
    tr_obj(g_tr_target as anyptr, tr_sel('release'))
    g_tr_item = 0
    g_tr_button = 0
    g_tr_target = 0
    g_tr_waker_cell = 0
}
