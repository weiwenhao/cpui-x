mod core

import cpui.render as render

// Port of crates/cpui/src/ui/indicator.rs: the background behind the active row of a list or
// menu, sliding to another row when the active one changes; with Context::hold_length and
// Context::animate_length, the eased lengths it slides by.

// indicator.rs Row<K>: the active row last shown, its stable key and its rectangle in its
// container's coordinates.
pub type ui_indicator_row_t = struct {
    u64 key
    render.rect_t rect
    bool has
}

// indicator::show: draws the background behind the active row of the list in `scope`. `key` and
// `rect` (relative to the current container, whose following children are the rows) are the
// active row's, when `has_row`. The background moves with the row at once, and slides from the
// previous active row when the key changes.
pub fn ui_core_t.indicator_show(*self, u64 scope, bool has_row, u64 key, render.rect_t rect):void {
    var none = ui_indicator_row_t{}
    // ui.local_mut((scope, "indicator"), || None, Option::take)
    var kept = self.local_mut_pair(scope, 'indicator', none)
    var state = *kept
    *kept = none
    var id = ui_core_with_str(scope, 'indicator')
    var shown = rect
    var next = none
    if has_row {
        if !state.has {
            // The first selection, or one after the indicator was dropped: show it there at once.
            self.indicator_snap(id, rect)
        } else if state.key != key {
            // Another row: slide there.
            shown = self.indicator_slide(id, rect)
        } else if ui_popup_rect_eq(state.rect, rect) {
            // The same row: a slide already under way carries on, or it rests where it is.
            shown = self.indicator_slide(id, rect)
        } else {
            // The same row moved by layout: follow it at once.
            self.indicator_snap(id, rect)
        }
        next = ui_indicator_row_t{key: key, rect: rect, has: true}
    }
    // The rows declared since may have added locals; `kept` is a box of its own and stays put.
    *kept = next
    if !has_row { return }
    var t = &self.theme
    var style = style_default().set_absolute().left(shown.x).top(shown.y).w_px(shown.w).h_px(shown.h).bg(t.muted).rounded(t.radius_sm)
    self.leaf_plain(style)
}

// Puts the background at `rect` at once, from where it next slides.
fn ui_core_t.indicator_snap(*self, u64 id, render.rect_t rect):void {
    self.hold_length(id, 0, rect.x)
    self.hold_length(id, 1, rect.y)
    self.hold_length(id, 2, rect.w)
    self.hold_length(id, 3, rect.h)
}

// Eases the background toward `rect` over REVEAL times the theme's motion; without motion it
// reaches it at once.
fn ui_core_t.indicator_slide(*self, u64 id, render.rect_t rect):render.rect_t {
    var reveal = ui_collapsible_reveal()
    var x = self.animate_length(id, 0, rect.x, reveal)
    var y = self.animate_length(id, 1, rect.y, reveal)
    var w = self.animate_length(id, 2, rect.w, reveal)
    var h = self.animate_length(id, 3, rect.h, reveal)
    return render.rect_new(x, y, w, h)
}

// Context::hold_length: puts the length of animate_length at `value` at once, from where it next
// eases.
pub fn ui_core_t.hold_length(*self, u64 id, int slot, f32 value):void {
    var entry = ui_core_anim_t{id: id, slot: slot, tr: context_transition_at(value), seen: self.frame}
    var at = self.anim_find(id, slot)
    if at >= 0 {
        self.anims[at] = entry
        return
    }
    self.anims.push(entry)
}

// Context::animate_length: eases a length in logical pixels toward `target` for control feedback
// over `factor` times the theme's motion, however far that is; a new one starts there.
pub fn ui_core_t.animate_length(*self, u64 id, int slot, f32 target, f32 factor):f32 {
    return self.animate_length_effect(id, slot, target, factor, MOTION_EFFECT_FEEDBACK)
}

// Context::animate_length_effect: as animate_length, at once when the theme turns `effect` off.
pub fn ui_core_t.animate_length_effect(*self, u64 id, int slot, f32 target, f32 factor, int effect):f32 {
    var seconds = 0.0 as f32
    if self.theme.motion_enabled(effect) { seconds = self.theme.motion * factor }
    return self.animate_length_seconds(id, slot, target, seconds)
}

// Context::animate_length_seconds: the whole way in `seconds`.
fn ui_core_t.animate_length_seconds(*self, u64 id, int slot, f32 target, f32 seconds):f32 {
    var at = self.anim_find(id, slot)
    if at < 0 {
        self.anims.push(ui_core_anim_t{id: id, slot: slot, tr: context_transition_at(target), seen: self.frame})
        at = self.anims.len() - 1
    }
    var anim = &self.anims[at]
    anim.seen = self.frame
    // A transition set off by this frame's input in a later pass starts as if in the first.
    var starts = anim.tr.to != target
    var dt = self.ctx.dt
    var from = anim.tr.from
    if starts {
        dt = self.ctx.frame_dt
        from = anim.tr.shown
    }
    var far = target - from
    if far < 0.0 { far = -far }
    var rate = 0.0 as f32
    if far > 0.0 { rate = seconds / far }
    var shown = anim.tr.step(target, dt, rate)
    if shown != target { self.ctx.repaint = true }
    return shown
}
