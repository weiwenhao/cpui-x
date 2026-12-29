#!target darwin
mod desktop

import allocator as ac
import objc
import objc.app_kit as ak
import objc.foundation as ns
import cpui.src.core

// Port of cpui-desktop/src/tray/platform/macos.rs: an NSStatusItem in the menu bar, its button's
// target (class CPUITrayTarget) reporting clicks and picked menu items, on the main thread.

// The menu bar's icon height.
const TR_HEIGHT = 18.0
const TR_EVENTS = 64

ak.ns_status_item_t g_tr_item = null
anyptr g_tr_target = null
anyptr g_tr_target_class = null
// Events not yet taken: null for Clicked, else the picked item's id, retained.
[ns.ns_string_t; 64] g_tr_events = []
int g_tr_events_n = 0
ptr<core.waker_t> g_tr_waker = null

fn tr_push(ns.ns_string_t event):void {
    if g_tr_events_n >= TR_EVENTS { return }
    g_tr_events[g_tr_events_n] = objc.retain(event as anyptr) as ns.ns_string_t
    g_tr_events_n += 1
    if g_tr_waker != null { g_tr_waker.wake() }
}

// Target clicked: the icon was clicked (it has no menu).
fn tr_clicked(anyptr self, objc.sel_t sel, anyptr sender):void { tr_push(null) }

// Target picked: a menu item was picked; its id is the represented object.
fn tr_picked(anyptr self, objc.sel_t sel, anyptr sender):void { tr_push((sender as ak.ns_menu_item_t).represented_object() as ns.ns_string_t) }

fn tr_target_new():anyptr {
    if g_tr_target_class == null {
        var c = objc.new_class('CPUITrayTarget', ns.ns_object_t.class())
        c.action('clicked:', tr_clicked)
        c.action('picked:', tr_picked)
        g_tr_target_class = c.done()
    }
    return objc.msg0<anyptr>(g_tr_target_class, objc.sel('new'))
}

// Backend::new: made on the main thread; the status item is retained here, as the system does
// not retain it.
fn tray_backend_new(string app_id, core.bitmap_t icon):desktop_error_t {
    if !ns.ns_thread_t.is_main_thread_class() { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the tray icon on macOS is made on the main thread'} }
    if g_tr_item != null { tray_backend_drop() }
    ak.ns_application_t.shared_application()
    var item = ak.ns_status_bar_t.system_status_bar().status_item_with_length(ak.NS_VARIABLE_STATUS_ITEM_LENGTH)
    if item == null { return desktop_error_t{kind: DESKTOP_ERROR_UNAVAILABLE, message: 'the menu bar gave no item'} }
    objc.retain(item as anyptr)
    g_tr_item = item
    g_tr_target = tr_target_new()
    var button = item.button() as ak.ns_control_t
    button.set_target(g_tr_target)
    button.set_action(objc.sel('clicked:'))
    tray_backend_set_icon(icon)
    return desktop_error_t{kind: -1}
}

// image: an NSImage of the icon, premultiplied as an image of no bitmap format is, 18 points
// tall, a template if it is black and clear only; null for an empty icon.
fn tr_image(core.bitmap_t icon):ak.ns_image_t {
    var width = icon.width as int
    var height = icon.height as int
    if width == 0 || height == 0 { return null }
    var rep = ak.ns_bitmap_image_rep_t.alloc()
        .init_with_bitmap_data_planes_pixels_wide_pixels_high_bits_per_sample_samples_per_pixel_has_alpha_is_planar_color_space_name_bytes_per_row_bits_per_pixel(
            null, width, height, 8, 4, true, false, ak.ns_device_rgb_color_space(), width * 4, 32)
    if rep == null { return null }
    var data = rep.bitmap_data() as anyptr as int
    var n = width * height * 4
    var i = 0
    for i < n && i + 3 < icon.rgba.len() {
        var alpha = icon.rgba[i + 3] as int
        for var c = 0; c < 3; c += 1 {
            *((data + i + c) as anyptr as ptr<u8>) = (((icon.rgba[i + c] as int) * alpha + 127) / 255) as u8
        }
        *((data + i + 3) as anyptr as ptr<u8>) = icon.rgba[i + 3]
        i += 4
    }
    var size = objc.size(TR_HEIGHT * (icon.width as f64) / (icon.height as f64), TR_HEIGHT)
    (rep as ak.ns_image_rep_t).set_size(size)
    var image = ak.ns_image_t.alloc().init_with_size(size)
    image.add_representation(rep as ak.ns_image_rep_t)
    objc.release(rep as anyptr)
    image.set_template(tray_is_template(icon))
    return objc.autorelease(image as anyptr) as ak.ns_image_t
}

fn tray_backend_set_icon(core.bitmap_t icon):void { (g_tr_item.button() as ak.ns_button_t).set_image(tr_image(icon)) }

fn tray_backend_set_tooltip(string tooltip):void { (g_tr_item.button() as ak.ns_view_t).set_tool_tip(ns.text(tooltip)) }

fn tr_menu_item(string title, objc.sel_t action):ak.ns_menu_item_t {
    var item = ak.ns_menu_item_t.alloc().init_with_title_action_key_equivalent(ns.text(title), action, ns.text(''))
    item.set_target(g_tr_target)
    return objc.autorelease(item as anyptr) as ak.ns_menu_item_t
}

// menu: the entries that end with `last`, put in from the last to the first; disabled items stay as
// given, not as the system's validation sees them.
fn tr_menu(tray_menu_t menu, int last):ak.ns_menu_t {
    var out = ak.ns_menu_t.new()
    out.set_autoenables_items(false)
    var at = last
    for at >= 0 {
        var node = (*menu.nodes)[at]
        var item = ak.ns_menu_item_t.separator_item()
        if node.kind == TRAY_ENTRY_ITEM {
            item = tr_menu_item(node.item.label, objc.sel('picked:'))
            item.set_represented_object(ns.text(node.item.id) as anyptr)
            item.set_enabled(!node.item.disabled)
            if node.item.has_checked && node.item.checked { item.set_state(ak.NS_CONTROL_STATE_VALUE_ON) }
        } else if node.kind != TRAY_ENTRY_SEPARATOR {
            item = tr_menu_item(node.label, null)
            item.set_submenu(tr_menu(menu, node.child))
        }
        out.insert_item_at_index(item, 0)
        at = node.previous
    }
    return objc.autorelease(out as anyptr) as ak.ns_menu_t
}

fn tray_backend_set_menu(tray_menu_t menu):void {
    ak.ns_menu_t made = null
    if menu.last >= 0 { made = tr_menu(menu, menu.last) }
    g_tr_item.set_menu(made)
}

fn tray_backend_wake_with(core.waker_t waker):void {
    if g_tr_waker == null { g_tr_waker = ac.new(waker) }
}

fn tray_backend_take():vec<tray_event_t> {
    var out = vec<tray_event_t>.alloc(&ac.heap, tray_event_t{}, 0)
    for var i = 0; i < g_tr_events_n; i += 1 {
        var event = g_tr_events[i]
        if event == null {
            out.push(tray_event_clicked())
        } else {
            out.push(tray_event_menu(event.to_string(&ac.heap)))
            objc.release(event as anyptr)
        }
    }
    g_tr_events_n = 0
    return out
}

// Drop for Backend: the button no longer sends to the target, which is about to go.
fn tray_backend_drop():void {
    if g_tr_item == null { return }
    (g_tr_item.button() as ak.ns_control_t).set_target(null)
    g_tr_item.set_menu(null)
    ak.ns_status_bar_t.system_status_bar().remove_status_item(g_tr_item)
    objc.release(g_tr_item as anyptr)
    objc.release(g_tr_target)
    g_tr_item = null
    g_tr_target = null
    ac.free(g_tr_waker)
    g_tr_waker = null
    for var i = 0; i < g_tr_events_n; i += 1 {
        if g_tr_events[i] != null { objc.release(g_tr_events[i] as anyptr) }
    }
    g_tr_events_n = 0
}
