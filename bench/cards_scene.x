mod bench

import cpui.core as core

// cpui-bench Cards app using Ui core containers/text: scroll column p16 gap12
// with 200 cards (p12 gap6, surface bg, rounded 6, shadow_md = blur 12 offset
// 2 theme.shadow), each with a heading title and body text. Wheel drive routes
// through the real ui_core scroll container.

pub type bench_cards_state_t:core.app_t = struct {
    int ui_calls
    u64 scroll_id
    f32 last_offset
}

pub fn bench_cards_state_new():bench_cards_state_t {
    return bench_cards_state_t{ui_calls: 0, scroll_id: 0, last_offset: 0.0 as f32}
}

pub fn bench_cards_state_t.ui(*self, ptr<core.ui_core_t> ui):void {
    self.ui_calls += 1
    var theme = ui.theme
    var sc = ui.scroll().fill()
    var sid = ui.container_begin(sc)
    self.scroll_id = sid
    ui.column().w_fill().p(16.0 as f32).gap(12.0 as f32).children(fn(ptr<core.ui_core_t> ui) {
        var i = 0
        for i < BENCH_CARD_COUNT {
            // ui.column().w_fill().p(12).gap(6).bg_surface().rounded_md().shadow_md()
            ui.column().w_fill().p(12.0 as f32).gap(6.0 as f32).bg(theme.surface).rounded(6.0 as f32).shadow(12.0 as f32, 2.0 as f32, theme.shadow).children(fn(ptr<core.ui_core_t> ui) {
                // ui.heading(format_args!("第 {} 条", i + 1)): formatted straight into the arena.
                var title = ui.text_mark()
                ui.write_str('第 ')
                ui.write_int(i + 1)
                ui.write_str(' 条')
                ui.heading_from(core.ui_core_range_t{start: title, end: ui.text_mark()}).show()
                ui.text(bench_card_body()).show()
            })
            i += 1
        }
    })
    ui.container_end()
    self.last_offset = ui.scroll_offset(sid)
}

pub fn bench_cards_ui(anyptr state, ptr<core.ui_core_t> ui, ptr<core.app_runner_requests_t> requests):void {
    var s = state as ptr<bench_cards_state_t>
    s.ui(ui)
}
