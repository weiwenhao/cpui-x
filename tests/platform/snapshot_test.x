#!target darwin

import allocator as ac
import libc
import cpui.src.core
import cpui.src.testkit as tk

// crates/cpui-test/tests/snapshot.rs and src/snapshot/tests.rs: what the harness draws is the same
// on every machine of a system; the reference images in tests/snapshots/macos are Rust's, recorded
// on one Mac, and compared here pixel for pixel as Rust compares them (equal or not).

// Text in both fonts, shapes with round corners, an icon and a curve.
type settings_t:core.app_t = struct {
    string name
    bool wifi
    f64 volume
}

pub fn settings_t.ui(*self, ptr<core.ui_core_t> ui):void {
    ui.column().p(16.0 as f32).gap(10.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        ui.heading('Settings').show()
        ui.field('Name').children(fn(ptr<core.ui_core_t> ui) {
            ui.text_input(&self.name).show()
        })
        ui.switch_mut(&self.wifi, 'Wi-Fi').show()
        ui.slider_mut(&self.volume, 0.0, 1.0, false).aria_label('Volume').show()
        ui.row().gap(8.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
            ui.button('Save').primary().show()
            ui.spinner().show()
            ui.rich_text(fn(ptr<core.ui_rich_text_ui_t> text) {
                text.code('0x1F')
            }).show()
        })
    })
}

fn an_interface_is_drawn_the_same_on_every_machine_of_a_system() {
    // Rust's volume is an f32 0.3, widened to the f64 the slider keeps.
    var app = settings_t{name: 'Ada Lovelace', wifi: false, volume: (0.3 as f32) as f64}
    // At one and a half times the scale edges fall between pixels, where rounding would show.
    var h = tk.harness_with(tk.setup_new().size(280.0, 220.0).scale(1.5).fonts(tk.fonts()), core.app_runner_app_for(&app))
    h.assert_snapshot('settings')
    h.click(core.ACCESS_ROLE_SWITCH, 'Wi-Fi')
    h.click(core.ACCESS_ROLE_TEXT_INPUT, 'Name')
    h.assert_snapshot('settings-changed')
}

fn exists(string path):bool {
    return libc.access(path.to_cstr(), 0 as i32) == 0
}

// src/snapshot/tests.rs
fn a_snapshot_is_compared_with_its_reference_and_recorded_on_request() {
    var dir = tk.cat3('/tmp/cpui-test-', tk.itoa(libc.getpid() as int), '/')
    var reference = tk.cat(dir, 'panel.png')
    var drawn = tk.cat(dir, 'panel.new.png')
    var diff = tk.cat(dir, 'panel.diff.png')
    var white = vec<u8>.alloc(&ac.heap, 255 as u8, 2 * 2 * 4)
    var dotted = vec<u8>.alloc(&ac.heap, 255 as u8, 2 * 2 * 4)
    dotted[12] = 0 as u8
    dotted[13] = 0 as u8
    dotted[14] = 0 as u8

    // Without a reference it fails, and leaves what was drawn to look at.
    var c = tk.snapshot_check(reference, 2, 2, white, false)
    tk.check(!c.ok && tk.contains(c.problem, 'no reference image'), 'snapshot: no reference fails')
    tk.check(!exists(reference) && exists(drawn), 'snapshot: no reference leaves new')

    tk.check(tk.snapshot_check(reference, 2, 2, white, true).ok, 'snapshot: records')
    tk.check(exists(reference) && !exists(drawn), 'snapshot: recording clears new')
    tk.check(tk.snapshot_check(reference, 2, 2, white, false).ok, 'snapshot: same passes')

    c = tk.snapshot_check(reference, 2, 2, dotted, false)
    tk.check(!c.ok && tk.contains(c.problem, '1 of 4 pixels differ, the first at (1, 1)'), 'snapshot: says which pixels differ')
    tk.check(exists(drawn) && exists(diff), 'snapshot: a difference leaves new and diff')

    var half = vec<u8>.alloc(&ac.heap, 255 as u8, 8)
    c = tk.snapshot_check(reference, 1, 2, half, false)
    tk.check(!c.ok && tk.contains(c.problem, '1 × 2 pixels and the reference 2 × 2'), 'snapshot: says the sizes differ')
    tk.check(exists(drawn) && !exists(diff), 'snapshot: sizes differing leave no diff')

    // Recording a change makes it the reference and clears what the failure left.
    tk.check(tk.snapshot_check(reference, 2, 2, dotted, true).ok, 'snapshot: records a change')
    tk.check(tk.snapshot_check(reference, 2, 2, dotted, false).ok, 'snapshot: the change passes')
    tk.check(exists(reference) && !exists(drawn), 'snapshot: recording the change clears new')
    libc.remove(reference.to_cstr())
    libc.remove(diff.to_cstr())
    libc.rmdir(dir.to_cstr())
}

fn main() {
    a_snapshot_is_compared_with_its_reference_and_recorded_on_request()
    an_interface_is_drawn_the_same_on_every_machine_of_a_system()
    tk.report('snapshot')
}
