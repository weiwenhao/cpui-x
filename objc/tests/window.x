import objc
import objc.app_kit as ak
import objc.foundation as ns
import objc.foundation.{text}
import libc

// A whole program: a window with a button that counts, clicked three times by a timer, which then closes it.

type app_t = struct {
    ak.ns_text_field_t label
    int clicks
}

fn clicked(anyptr self, objc.sel_t sel, anyptr sender) {
    var app = objc.state<app_t>(self)
    app.clicks += 1
    var said = ns.ns_number_t.number_with_integer(app.clicks).string_value()
    (app.label as ak.ns_control_t).set_string_value(said)
}

fn closes(anyptr self, objc.sel_t sel, ns.ns_notification_t note) {
    ak.ns_application_t.shared_application().terminate(null)
}

fn main() {
    var pool = objc.pool_open()
    defer objc.pool_close(pool)

    var c = objc.new_class('ObjcTestDelegate', ns.ns_object_t.class())
    c.state<app_t>()
    c.action('clicked:', clicked)
    ak.ns_window_delegate_t.impl_window_will_close(c, closes)
    c.done()
    var delegate = objc.msg0<anyptr>(objc.class('ObjcTestDelegate'), objc.sel('new'))

    var app = ak.ns_application_t.shared_application()
    app.set_activation_policy(ak.NS_APPLICATION_ACTIVATION_POLICY_REGULAR)

    ak.ns_window_style_mask_t style = ak.NS_WINDOW_STYLE_MASK_TITLED | ak.NS_WINDOW_STYLE_MASK_CLOSABLE | ak.NS_WINDOW_STYLE_MASK_RESIZABLE
    var window = ak.ns_window_t.alloc().init_with_content_rect_style_mask_backing_defer(objc.rect(0.0, 0.0, 320.0, 140.0), style, ak.NS_BACKING_STORE_BUFFERED, false)
    window.set_title(text('nax 你好'))
    window.set_delegate(delegate)
    window.center()

    var label = ak.ns_text_field_t.label_with_string(text('0'))
    (label as ak.ns_view_t).set_frame(objc.rect(20.0, 80.0, 280.0, 24.0))
    objc.state<app_t>(delegate).label = label
    var button = ak.ns_button_t.button_with_title_target_action(text('Click'), delegate, objc.sel('clicked:'))
    (button as ak.ns_view_t).set_frame(objc.rect(20.0, 30.0, 100.0, 32.0))
    window.content_view().add_subview(label as ak.ns_view_t)
    window.content_view().add_subview(button as ak.ns_view_t)
    window.make_key_and_order_front(null)
    app.activate()

    int left = 3
    ns.ns_timer_t.scheduled_timer_with_time_interval_repeats_block(0.2, true, fn(ns.ns_timer_t timer) {
        if left > 0 {
            (button as ak.ns_control_t).perform_click(null)
        } else {
            if objc.state<app_t>(delegate).clicks != 3 || window.frame().size.width != 320.0 {
                println('wrong: the window')
                libc.exit(1)
            }
            window.close()
        }
        left -= 1
    })
    app.run()
}
