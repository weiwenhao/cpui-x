import objc
import objc.app_kit as ak
import objc.core_graphics as cg
import objc.foundation as ns
import objc.foundation.{text}
import objc.quartz_core as ca
import allocator as ac
import libc

// What goes over to C and back: every size of number, structs in registers and in memory, more arguments than registers.

fn check(string what, bool right) {
    if !right {
        println('wrong:', what)
        libc.exit(1)
    }
}

fn near(f64 a, f64 b):bool { return a - b < 0.000001 && b - a < 0.000001 }

// What is left of a wider number must not reach the other side.
fn low8(int v):i8 { return v as i8 }
fn low16(int v):i16 { return v as i16 }
fn ulow8(int v):u8 { return v as u8 }

fn callback(anyptr self, objc.sel_t sel, i8 a, u8 b, i16 c, bool d, f32 e, objc.rect_t r, objc.range_t g, i64 h, f64 i):f64 {
    return (a as f64) + (b as f64) + (c as f64) + (d ? 1000.0 : 0.0) + (e as f64) + r.origin.x + r.size.height + (g.length as f64) + (h as f64) + i
}

fn gives_rect(anyptr self, objc.sel_t sel, f64 x):objc.rect_t { return objc.rect(x, x + 1.0, x + 2.0, x + 3.0) }

fn main() {
    var pool = objc.pool_open()
    defer objc.pool_close(pool)

    int wide = 0x12345678ff
    check('i8', ns.ns_number_t.number_with_char(low8(wide)).int_value() == -1)
    check('u8', ns.ns_number_t.number_with_unsigned_char(ulow8(wide)).int_value() == 255)
    check('i16', ns.ns_number_t.number_with_short(low16(wide)).int_value() == 0x78ff)
    check('i8 back', ns.ns_number_t.number_with_int(-3).char_value() == -3)
    check('u16 back', ns.ns_number_t.number_with_int(-3).unsigned_short_value() == 65533)
    check('u32', ns.ns_number_t.number_with_unsigned_int(4000000000).long_long_value() == 4000000000)
    check('f32', near(ns.ns_number_t.number_with_float(1.5).double_value(), 1.5))
    f32 half = ns.ns_number_t.number_with_double(0.5).float_value()
    check('f32 back', half == 0.5)
    int x = wide
    check('bool', ns.ns_number_t.number_with_bool(x > 5 && x != 7).int_value() == 1)
    check('bool back', ns.ns_number_t.number_with_int(256).bool_value() && !ns.ns_number_t.number_with_int(0).bool_value())

    // 48 bytes and 128 by value
    var move = cg.cg_affine_transform_make_translation(3.0, 4.0)
    var both = cg.cg_affine_transform_concat(cg.cg_affine_transform_make_scale(2.0, 5.0), move)
    check('48 bytes', near(both.a, 2.0) && near(both.d, 5.0) && near(both.tx, 3.0) && near(both.ty, 4.0))
    var r = cg.cg_rect_apply_affine_transform(objc.rect(1.0, 1.0, 10.0, 10.0), both)
    check('rect of 48', near(r.origin.x, 5.0) && near(r.origin.y, 9.0) && near(r.size.width, 20.0) && near(r.size.height, 50.0))
    var t = ca.ca_transform3d_concat(ca.ca_transform3d_make_scale(2.0, 3.0, 4.0), ca.ca_transform3d_make_translation(7.0, 8.0, 9.0))
    check('128 bytes', near(t.m11, 2.0) && near(t.m33, 4.0) && near(t.m43, 9.0))
    var kept = ca.ca_layer_t.layer()
    kept.set_transform(t)
    check('128 bytes back', near(kept.transform().m43, 9.0) && near(kept.transform().m22, 3.0))
    kept.set_frame(objc.rect(0.0, 0.0, 8.0, 9.0))
    kept.set_transform(ca.ca_transform3d_make_scale(1.0, 1.0, 1.0))
    kept.set_bounds(objc.rect(1.0, 2.0, 3.0, 4.0))
    check('rect back', near(kept.bounds().size.height, 4.0) && near(kept.bounds().origin.x, 1.0))

    // nine arguments and the two before them, numbers of both kinds
    var e = ak.ns_event_t.mouse_event_with_type_location_modifier_flags_timestamp_window_number_context_event_number_click_count_pressure(
        ak.NS_EVENT_TYPE_LEFT_MOUSE_DOWN, objc.point(11.0, 12.0), ak.NS_EVENT_MODIFIER_FLAG_SHIFT, 3.5, 0, null, 42, 2, 0.75)
    check('event', e.type_() == ak.NS_EVENT_TYPE_LEFT_MOUSE_DOWN && near(e.location_in_window().x, 11.0) && near(e.timestamp(), 3.5))
    check('event, last ones', e.event_number() == 42 && e.click_count() == 2 && e.pressure() == 0.75)
    var k = ak.ns_event_t.key_event_with_type_location_modifier_flags_timestamp_window_number_context_characters_characters_ignoring_modifiers_is_a_repeat_key_code(
        ak.NS_EVENT_TYPE_KEY_DOWN, objc.point(0.0, 0.0), 0, 1.0, 0, null, text('a'), text('b'), x > 5, 123)
    check('key', k.key_code() == 123 && k.is_a_repeat())
    var said = k.characters_ignoring_modifiers().to_string_alloc(&ac.heap)
    check('text', said == 'b')
    said.deinit()
    var none = (null as anyptr) as ns.ns_string_t
    check('text of null', none.to_string_alloc(&ac.heap).len() == 0)

    // the same from C to nax
    var c = objc.new_class('ObjcTestAbi', ns.ns_object_t.class())
    c.add('many:b:c:d:e:f:g:h:i:', 'd@:cCsBf{CGRect={CGPoint=dd}{CGSize=dd}}{_NSRange=QQ}qd', callback)
    c.add('rect:', '{CGRect={CGPoint=dd}{CGSize=dd}}@:d', gives_rect)
    var o = objc.msg0<anyptr>(c.done(), objc.sel('new'))
    var sum = objc.msg9<f64, i8, u8, i16, bool, f32, objc.rect_t, objc.range_t, i64, f64>(o, objc.sel('many:b:c:d:e:f:g:h:i:'), -1, 200, -300, true, 0.5,
        objc.rect(10.0, 0.0, 0.0, 20.0), objc.range(1, 3), 5, 0.25)
    check('many', near(sum, -1.0 + 200.0 - 300.0 + 1000.0 + 0.5 + 10.0 + 20.0 + 3.0 + 5.0 + 0.25))
    var made = objc.msg1<objc.rect_t, f64>(o, objc.sel('rect:'), 4.0)
    check('rect from nax', near(made.origin.x, 4.0) && near(made.size.height, 7.0))
}
