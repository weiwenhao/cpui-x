import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/font_inheritance.rs: containers give the text inside their weight, slant and
// family, which the text sets over.
//
// Rust's Draw<F> holds the closure that builds the interface; here the app holds which of the
// builds below to run.

const PLAIN = 0
const WEIGHT = 1
const OWN_WEIGHT = 2
const ITALIC = 3
const UPRIGHT_TEXT = 4
const UPRIGHT_CONTAINER = 5
const MONO = 6
const RICH = 7
const RICH_WEIGHT = 8
const RICH_UPRIGHT = 9
const OWN_OUTSIDE = 10
const OWN_INSIDE = 11
const FLOATING = 12
const APART = 13

type draw_t:core.app_t = struct {
    int build
}

// Paragraphs of runs.
fn paragraph(ptr<core.ui_core_t> ui) {
    ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
        t.text('Total')
    }).show()
}

// Headings, titles and buttons.
fn own(ptr<core.ui_core_t> ui) {
    ui.heading('Account').show()
    ui.title('Settings').show()
    ui.button('Save').show()
}

// What floats over the window.
fn floating(ptr<core.ui_core_t> ui) {
    ui.overlay(core.place_at(10.0, 40.0)).children(fn(ptr<core.ui_core_t> ui) {
        ui.text('Total').show()
    })
}

pub fn draw_t.ui(*self, ptr<core.ui_core_t> ui):void {
    var build = self.build
    if build == PLAIN {
        ui.text('Total').show()
    } else if build == WEIGHT {
        ui.column().font_semibold().children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Total').show()
        })
    } else if build == OWN_WEIGHT {
        ui.column().font_semibold().children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Total').font_normal().show()
        })
    } else if build == ITALIC {
        ui.column().italic().children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Total').show()
        })
    } else if build == UPRIGHT_TEXT {
        ui.column().italic().children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Total').not_italic().show()
        })
    } else if build == UPRIGHT_CONTAINER {
        ui.column().italic().children(fn(ptr<core.ui_core_t> ui) {
            ui.row().not_italic().children(fn(ptr<core.ui_core_t> ui) {
                ui.text('Total').show()
            })
        })
    } else if build == MONO {
        ui.column().mono().children(fn(ptr<core.ui_core_t> ui) {
            ui.text('Total').show()
        })
    } else if build == RICH {
        paragraph(ui)
    } else if build == RICH_WEIGHT {
        ui.column().font_semibold().children(fn(ptr<core.ui_core_t> ui) {
            paragraph(ui)
        })
    } else if build == RICH_UPRIGHT {
        ui.column().italic().children(fn(ptr<core.ui_core_t> ui) {
            ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> t) {
                t.text('Total').not_italic()
            }).show()
        })
    } else if build == OWN_OUTSIDE {
        own(ui)
    } else if build == OWN_INSIDE {
        ui.column().font_black().italic().mono().children(fn(ptr<core.ui_core_t> ui) {
            own(ui)
        })
    } else if build == FLOATING {
        floating(ui)
    } else if build == APART {
        ui.column().font_black().children(fn(ptr<core.ui_core_t> ui) {
            floating(ui)
        })
    }
}

// The pixels `build` draws.
fn drawn(int build):vec<u32> {
    var app = draw_t{build: build}
    var h = tk.sized(core.app_runner_app_for(&app), 240.0, 80.0)
    var image = h.snapshot()
    var out = vec<u32>.alloc(&ac.heap, 0 as u32, 0)
    var i = 0
    for i < image.pixels.len() {
        out.push(image.pixels[i])
        i += 1
    }
    return out
}

fn same(vec<u32> a, vec<u32> b):bool {
    if a.len() != b.len() { return false }
    var i = 0
    for i < a.len() {
        if a[i] != b[i] { return false }
        i += 1
    }
    return true
}

fn text_takes_the_font_of_its_container() {
    var plain = drawn(PLAIN)
    var weight = drawn(WEIGHT)
    var own_weight = drawn(OWN_WEIGHT)
    var italic = drawn(ITALIC)
    var upright_text = drawn(UPRIGHT_TEXT)
    var upright_container = drawn(UPRIGHT_CONTAINER)
    var mono = drawn(MONO)
    tk.check(!same(weight, plain), 'text_takes_the_font_of_its_container: the weight reaches the text')
    tk.check(same(own_weight, plain), 'text_takes_the_font_of_its_container: the text\'s own weight wins')
    tk.check(!same(italic, plain), 'text_takes_the_font_of_its_container: the slant reaches the text')
    tk.check(same(upright_text, plain), 'text_takes_the_font_of_its_container: a text can take the slant off')
    tk.check(same(upright_container, plain), 'text_takes_the_font_of_its_container: a container can take the slant off')
    tk.check(!same(mono, plain), 'text_takes_the_font_of_its_container: the family reaches the text')

    // Paragraphs of runs follow the container, and a run can take the slant off.
    var rich = drawn(RICH)
    var rich_weight = drawn(RICH_WEIGHT)
    var rich_upright = drawn(RICH_UPRIGHT)
    tk.check(!same(rich_weight, rich), 'text_takes_the_font_of_its_container: the container\'s font reaches the runs')
    tk.check(same(rich_upright, rich), 'text_takes_the_font_of_its_container: a run can take the slant off')

    // Headings, titles and buttons are set in their own font.
    var outside = drawn(OWN_OUTSIDE)
    var inside = drawn(OWN_INSIDE)
    tk.check(same(inside, outside), 'text_takes_the_font_of_its_container: they keep their own font')

    // What floats over the window is not in its containers.
    var apart = drawn(APART)
    tk.check(same(apart, drawn(FLOATING)), 'text_takes_the_font_of_its_container: a floating layer starts over')
}

fn main() {
    text_takes_the_font_of_its_container()
    tk.report('it_font_inheritance')
}
