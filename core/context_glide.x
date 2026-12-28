mod core

// Port of context/glide.rs::same_place: within half a logical pixel at the
// window scale, or the finest float step offsets this large have.
pub fn glide_same_place(f32 a, f32 b, f32 scale):bool {
    var aa = a
    if aa < 0.0 { aa = -aa }
    var bb = b
    if bb < 0.0 { bb = -bb }
    var big = aa
    if bb > big { big = bb }
    var grain = big * (1.1920929e-7 as f32) * (2.0 as f32)
    var threshold = (0.5 as f32) / scale
    if grain > threshold { threshold = grain }
    var d = a - b
    if d < 0.0 { d = -d }
    return d <= threshold
}

// RowGoal (ui/list/rows.rs): a row a list glides to, kept from frame to frame, and where the
// glide was last aimed, so that another moving it, as the wheel or a press, is told from rows
// being measured.
pub type context_row_goal_t = struct {
    context_row_request_t request
    f32 aimed
}

// Context::glide_left: the distance the vertical glide of the area `id` has left, if it glides.
pub fn context_core_t.glide_left(*self, u64 id):(bool, f32) {
    return self.inertia[0].left_of(id)
}

// Context::same_place: whether scroll offsets `a` and `b` are the same place: within half a pixel,
// or the finest step offsets this large have, so that a list of millions of rows can arrive.
pub fn context_core_t.same_place(*self, f32 a, f32 b):bool {
    return glide_same_place(a, b, self.layout_scale)
}

// Context::glide_to: glides the vertical scroll area `id` on to offset `to`, from where it is, or
// where the glide it is in is going. Returns false when it cannot, as one glide runs at a time and
// another area has it: the caller scrolls at once then.
pub fn context_core_t.glide_to(*self, u64 id, f32 to):bool {
    var gliding = self.inertia[0].gliding()
    if gliding[0] && gliding[1] != id { return false }
    var at = self.find_scroll_index(id)
    if at < 0 { return false }
    var offset = self.scrolls[at].state.offset
    var left = 0.0 as f32
    var known = self.glide_left(id)
    if known[0] { left = known[1] }
    if self.same_place(offset + left, to) { return true }
    var delta = to - (offset + left)
    var inertia = &self.inertia[0]
    // A glide goes on the way it goes: to turn it, start another.
    if delta * left < (0.0 as f32) {
        inertia.stop(id)
        delta = to - offset
    }
    inertia.snap(id, delta, self.last_time, self.dt)
    self.repaint = true
    return true
}

// Context::run_passes: row_goals.retain(|goal| inertia[0].left_of(goal.list()).is_some()).
pub fn context_core_t.retain_row_goals(*self):void {
    var kept = 0
    var i = 0
    var n = self.row_goals.len()
    for i < n {
        if self.inertia[0].left_of(self.row_goals[i].request.list)[0] {
            if kept != i { self.row_goals[kept] = self.row_goals[i] }
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&self.row_goals, kept)
}
