import objc
import objc.app_kit as ak
import objc.foundation as ns
import objc.foundation.{text}

// A window with a button that counts its clicks.

type counter_t = struct {
    ak.ns_text_field_t label
    int clicks
}

fn clicked(anyptr self, objc.sel_t sel, anyptr sender) {
    var counter = objc.state<counter_t>(self)
    counter.clicks += 1
    var number = ns.ns_number_t.number_with_integer(counter.clicks)
    (counter.label as ak.ns_control_t).set_string_value(number.string_value())
}

fn closed_last(anyptr self, objc.sel_t sel, ak.ns_application_t app):bool { return true }

fn main() {
    var pool = objc.pool_open()
    defer objc.pool_close(pool)

    var counter_class = objc.new_class('Counter', ns.ns_object_t.class())
    counter_class.state<counter_t>()
    counter_class.action('clicked:', clicked)
    ak.ns_application_delegate_t.impl_application_should_terminate_after_last_window_closed(counter_class, closed_last)
    var counter = objc.msg0<anyptr>(counter_class.done(), objc.sel('new'))

    var label = ak.ns_text_field_t.label_with_string(text('0'))
    (label as ak.ns_view_t).set_frame(objc.rect(20.0, 80.0, 280.0, 24.0))
    objc.state<counter_t>(counter).label = label

    var button = ak.ns_button_t.button_with_title_target_action(text('Click'), counter, objc.sel('clicked:'))
    (button as ak.ns_view_t).set_frame(objc.rect(20.0, 30.0, 100.0, 32.0))

    var window = ak.ns_window_t.alloc().init_with_content_rect_style_mask_backing_defer(objc.rect(0.0, 0.0, 320.0, 140.0),
        ak.NS_WINDOW_STYLE_MASK_TITLED | ak.NS_WINDOW_STYLE_MASK_CLOSABLE, ak.NS_BACKING_STORE_BUFFERED, false)
    window.set_title(text('Counter'))
    window.content_view().add_subview(label as ak.ns_view_t)
    window.content_view().add_subview(button as ak.ns_view_t)
    window.center()
    window.make_key_and_order_front(null)

    var app = ak.ns_application_t.shared_application()
    app.set_activation_policy(ak.NS_APPLICATION_ACTIVATION_POLICY_REGULAR)
    app.set_delegate(counter)
    app.activate()
    app.run()
}
