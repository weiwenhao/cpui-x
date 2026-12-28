# objc

Objective-C and the frameworks of macOS for [nax](https://github.com/naxlang/nax): windows, menus, text, images, notifications, called
from nax with their types, without a line of Objective-C. What `objc2` is for Rust.

```nax
import objc
import objc.app_kit as ak
import objc.foundation as ns
import objc.foundation.{text}

fn main() {
    var pool = objc.pool_open()
    defer objc.pool_close(pool)

    var app = ak.ns_application_t.shared_application()
    app.set_activation_policy(ak.NS_APPLICATION_ACTIVATION_POLICY_REGULAR)

    var window = ak.ns_window_t.alloc().init_with_content_rect_style_mask_backing_defer(objc.rect(0.0, 0.0, 320.0, 140.0),
        ak.NS_WINDOW_STYLE_MASK_TITLED | ak.NS_WINDOW_STYLE_MASK_CLOSABLE, ak.NS_BACKING_STORE_BUFFERED, false)
    window.set_title(text('Hello'))
    window.center()
    window.make_key_and_order_front(null)
    app.run()
}
```

[examples/counter.x](examples/counter.x) goes on with a button and a delegate.

## Frameworks

| module | |
|---|---|
| `objc` | messages, classes of your own, closures as blocks |
| `objc.foundation` | Foundation |
| `objc.app_kit` | AppKit |
| `objc.quartz_core` | QuartzCore: layers and animations |
| `objc.core_foundation`, `objc.core_graphics`, `objc.core_text`, `objc.image_io` | the C frameworks of the same names |
| `objc.io_surface`, `objc.uniform_type_identifiers`, `objc.user_notifications`, `objc.service_management`, `objc.quick_look_thumbnailing` | |

They hold 624 classes and 23,000 methods and functions. A program contains only those it calls, and a framework is loaded when its
first class or function is used.

## Install

It needs a Mac with Apple silicon, macOS 11 or later, and nax with [#437](https://github.com/naxlang/nax/pull/437), which mends how
the last of many arguments reach C. It is a package of its own in the repository of cpui-x, which makes its windows with it. Put cpui-x
beside your program and name the package in `package.toml`:

```toml
[dependencies]
objc = { type = "local", version = "v0.1.0", path = "../cpui-x/objc", use_links = true }
```

```bash
npkg sync
nax build -o program main.x
```

## Names

| in Objective-C | in nax |
|---|---|
| `NSWindow *` | `ns_window_t` |
| `[window setFrame:r display:YES]` | `window.set_frame_display(r, true)` |
| `[NSColor redColor]` | `ns_color_t.red_color()` |
| `NSWindowStyleMaskTitled` | `NS_WINDOW_STYLE_MASK_TITLED` |
| `NSPasteboardTypeString` | `ns_pasteboard_type_string()` |
| `CGColorCreateSRGB(…)` | `cg_color_create_srgb(…)` |
| `@"text"` | `text('text')` |

A method of a class above needs a cast: `(button as ak.ns_view_t).set_frame(r)`. A comment says so where something is newer than
macOS 11.

## Memory

Nothing counts references by itself. What comes from `alloc`, `new`, `copy` or `mutable_copy` is yours, to give back with
`objc.release`. All else is lent until the open pool is closed: keep it longer with `objc.retain`.

## Closures

A closure goes where Objective-C takes a block. It is copied with all it holds when the callee keeps it.

```nax
ns.ns_timer_t.scheduled_timer_with_time_interval_repeats_block(1.0, true, fn(ns.ns_timer_t timer) {
    println('a second later')
})
```

## Classes of your own

```nax
type app_t = struct {
    int clicks
}

fn clicked(anyptr self, objc.sel_t sel, anyptr sender) {
    objc.state<app_t>(self).clicks += 1
}

fn will_close(anyptr self, objc.sel_t sel, ns.ns_notification_t note) { … }

var c = objc.new_class('MyDelegate', ns.ns_object_t.class())
c.state<app_t>()                                              // what each object remembers
c.action('clicked:', clicked)                                 // the action of a control
ak.ns_window_delegate_t.impl_window_will_close(c, will_close) // a method of a protocol, its type is checked
var delegate = objc.msg0<anyptr>(c.done(), objc.sel('new'))
```

`c.method('mouseDown:', f)` takes the place of a method of the class above, which `objc.above` and `objc.super1` call.

## What is missing

Methods with `...`, such as `stringWithFormat:`, and what macOS 11 had already deprecated. From `.n` files closures cannot be passed
as blocks. A framework that is not in the table: add it to `MODULES` in `tools/gen.py`, or send messages by hand:

```nax
var length = objc.msg0<int>(object, objc.sel('length'))
```

## Work on it

```bash
scripts/test.sh             # builds and runs the tests
pip install clang
python3 tools/gen.py        # writes the modules again from the headers of the SDK, 2 s
python3 tools/check.py      # compares each method with the one macOS has: 14,058 agree, 168 are newer than macOS 26.5
```

## License

Apache License 2.0. See [LICENSE](../LICENSE).
