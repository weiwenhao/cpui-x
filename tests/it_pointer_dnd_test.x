import cpui.core as core
import cpui.render as r
import cpui.testkit as tk
import allocator as ac

// tests/integration/pointer_dnd.rs: dragging and dropping in a window. The other tests of the file
// are in ui_drag_test.x.

type in_dialog_t:core.app_t = struct {
    string name
    bool opened
    bool dropped
}

pub fn in_dialog_t.ui(*self, ptr<core.ui_core_t> ui):void {
    // !std::mem::replace(&mut self.opened, true)
    var was = self.opened
    self.opened = true
    if !was {
        ui.open_dialog('move')
    }
    ui.dialog('move').title('Move').children(fn(ptr<core.ui_core_t> ui) {
        var card = ui.button('Card').response()
        ui.drag_source(&card, fn():u8 {
            return 1 as u8
        })
        ui.text_input(&self.name).w(core.sizing_fixed(200.0)).show()
        var bin = ui.button('Bin').response()
        var target = ui.drop_target<u8>(&bin)
        if target.drop<u8>() != null { self.dropped = true }
    })
}

fn escape_cancels_a_drag_and_leaves_the_dialog_it_is_in() {
    var app = in_dialog_t{name: ''}
    var h = tk.window(core.app_runner_app_for(&app))
    var card = h.get(core.ACCESS_ROLE_BUTTON, 'Card').center()
    var bin = h.get(core.ACCESS_ROLE_BUTTON, 'Bin').center()
    h.press_at(card[0], card[1])
    var field = h.only(core.ACCESS_ROLE_TEXT_INPUT).center()
    tk.check(h.move_to(field[0], field[1]).cursor == core.CURSOR_GRABBING, 'escape: grabbing over a text field too')
    h.key(core.KEY_ESCAPE)
    h.release_at(bin[0], bin[1])
    var open = h.all(core.ACCESS_ROLE_DIALOG).len() > 0
    tk.check(open, 'escape: the dialog stays open')
    tk.check(!app.dropped, 'escape: nothing is dropped')
}

type link_app_t:core.app_t = struct {
    core.drag_out_t drag
    bool shown
    vec<int> ended
    int clicks
}

pub fn link_app_t.ui(*self, ptr<core.ui_core_t> ui):void {
    if !self.shown { return }
    var link = ui.button('Link').response()
    if link.clicked { self.clicks += 1 }
    var ended = ui.drag_out(&link, fn():core.drag_out_t {
        return self.drag
    })
    if ended[0] { self.ended.push(ended[1]) }
}

fn dragging_out_hands_the_payload_to_the_system_once_and_reports_how_it_ended() {
    var app = link_app_t{
        drag: core.drag_out_text('https://example.com'),
        shown: true,
        ended: vec<int>.alloc(&ac.heap, 0, 0),
    }
    var h = tk.window(core.app_runner_app_for(&app))
    var at = h.get(core.ACCESS_ROLE_BUTTON, 'Link').center()

    // A small movement is a click.
    h.press_at(at[0], at[1])
    tk.check(!h.move_to(at[0] + 2.0, at[1]).has_drag_out, 'drag out: a small movement is no drag')
    h.release()
    tk.check(app.clicks == 1, 'drag out: a small movement is a click')

    // Past the threshold the drag goes to the system, once, and the release is not a click.
    h.press_at(at[0], at[1])
    var out = h.move_to(at[0] + 12.0, at[1])
    tk.check(out.has_drag_out && out.drag_out.has_text && out.drag_out.text == 'https://example.com' && out.drag_out.files.len() == 0, 'drag out: the payload goes to the system')
    tk.check(!h.move_to(at[0] + 20.0, at[1]).has_drag_out, 'drag out: once')
    h.release()
    tk.check(app.clicks == 1, 'drag out: the release is not a click')

    // How it ended is reported on the frame after, once.
    h.input().has_drag_ended = true
    h.input().drag_ended = core.DRAG_END_DROPPED
    h.frame()
    h.frame()
    tk.check(app.ended.len() == 1 && app.ended[0] == core.DRAG_END_DROPPED, 'drag out: how it ended, once')

    // A source that is gone when it ends does not keep the next drag from starting.
    h.release()
    h.press_at(at[0], at[1])
    h.move_to(at[0] + 12.0, at[1])
    app.shown = false
    h.input().has_drag_ended = true
    h.input().drag_ended = core.DRAG_END_CANCELLED
    h.frame()
    app.shown = true
    h.release()
    h.press_at(at[0], at[1])
    tk.check(h.move_to(at[0] + 12.0, at[1]).has_drag_out, 'drag out: a gone source does not block the next drag')

    // A drag of nothing does not start.
    h.release()
    app.drag = core.drag_out_text('')
    h.press_at(at[0], at[1])
    tk.check(!h.move_to(at[0] + 12.0, at[1]).has_drag_out, 'drag out: a drag of nothing does not start')
}

fn main() {
    escape_cancels_a_drag_and_leaves_the_dialog_it_is_in()
    dragging_out_hands_the_payload_to_the_system_once_and_reports_how_it_ended()
    tk.report('pointer_dnd')
}
