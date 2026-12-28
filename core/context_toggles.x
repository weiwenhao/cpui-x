mod core

// Context::toggles and Context::inside (crates/cpui/src/context.rs): whether a
// collapsible, an accordion item, a tree branch or a revealed password is open,
// with the frame it was last declared in (Ui::frame), and of a tree branch
// declared inside another, that other. An open-addressed id index finds an
// entry as CPUI's IdMap does; a removed entry is marked gone and the vec is
// compacted when retain_toggles runs after the build.

pub type context_toggle_t = struct {
    u64 id
    bool open
    u64 seen
    bool gone
    bool dropping
}

pub type context_inside_t = struct {
    u64 id
    u64 outer
    bool gone
}

fn context_core_t.toggle_at(*self, u64 id):int {
    var at = self.toggle_index.find(id)
    if at >= 0 && !self.toggles[at].gone { return at }
    return -1
}

fn context_core_t.inside_at(*self, u64 id):int {
    var at = self.inside_index.find(id)
    if at >= 0 && !self.inside[at].gone { return at }
    return -1
}

// toggles.get(&id): (found, open, seen).
pub fn context_core_t.toggle(*self, u64 id):(bool, bool, u64) {
    var at = self.toggle_at(id)
    if at < 0 { return (false, false, 0) }
    return (true, self.toggles[at].open, self.toggles[at].seen)
}

// toggles.entry(id).or_insert((open, frame)): the entry, valid until the next insert.
pub fn context_core_t.toggle_entry(*self, u64 id, bool open, u64 frame):ptr<context_toggle_t> {
    var at = self.toggle_index.find(id)
    if at < 0 {
        self.toggle_index.insert(id, self.toggles.len())
        self.toggles.push(context_toggle_t{id: id, open: open, seen: frame})
        return &self.toggles[self.toggles.len() - 1]
    }
    var t = &self.toggles[at]
    if t.gone {
        t.gone = false
        t.open = open
        t.seen = frame
        self.toggles_gone -= 1
    }
    return t
}

// toggles.insert(id, (open, frame)).
pub fn context_core_t.set_toggle(*self, u64 id, bool open, u64 frame):void {
    var t = self.toggle_entry(id, open, frame)
    t.open = open
    t.seen = frame
}

// toggles.remove(&id): (found, open, seen) of what it held.
pub fn context_core_t.remove_toggle(*self, u64 id):(bool, bool, u64) {
    var at = self.toggle_at(id)
    if at < 0 { return (false, false, 0) }
    var t = &self.toggles[at]
    t.gone = true
    self.toggles_gone += 1
    return (true, t.open, t.seen)
}

// inside.insert(id, outer).
pub fn context_core_t.set_inside(*self, u64 id, u64 outer):void {
    var at = self.inside_index.find(id)
    if at < 0 {
        self.inside_index.insert(id, self.inside.len())
        self.inside.push(context_inside_t{id: id, outer: outer})
        return
    }
    self.inside[at].outer = outer
    self.inside[at].gone = false
}

// inside.get(&id).
pub fn context_core_t.inside_of(*self, u64 id):(bool, u64) {
    var at = self.inside_at(id)
    if at < 0 { return (false, 0) }
    return (true, self.inside[at].outer)
}

// Context::inside_closed_branch: whether the branch `id` of a tree was not declared because a
// branch around it is closed: it then keeps whether it is open for when that one opens again.
pub fn context_core_t.inside_closed_branch(*self, u64 id_in, u64 frame):bool {
    var id = id_in
    for true {
        var at = self.inside_at(id)
        if at < 0 { return false }
        var outer = self.inside[at].outer
        var t = self.toggle_at(outer)
        if t < 0 { return false }
        if self.toggles[t].seen == frame { return !self.toggles[t].open }
        id = outer
    }
    return false
}

// After layout: a toggle not declared this frame goes, with where it was declared, unless a
// closed branch around it hid it.
pub fn context_core_t.retain_toggles(*self, u64 frame):void {
    var n = self.toggles.len()
    var dropped = false
    var i = 0
    for i < n {
        var t = &self.toggles[i]
        if !t.gone && t.seen != frame && !self.inside_closed_branch(t.id, frame) {
            t.dropping = true
            dropped = true
        }
        i += 1
    }
    if dropped {
        i = 0
        for i < n {
            var d = &self.toggles[i]
            if d.dropping {
                d.dropping = false
                d.gone = true
                self.toggles_gone += 1
                var at = self.inside_at(d.id)
                if at >= 0 { self.inside[at].gone = true }
            }
            i += 1
        }
    }
    if self.toggles_gone == 0 { return }
    // Allocates nothing: the live entries move down and the indexes are built again.
    var kept = 0
    i = 0
    self.toggle_index.clear()
    for i < n {
        if !self.toggles[i].gone {
            if kept != i { self.toggles[kept] = self.toggles[i] }
            self.toggle_index.insert(self.toggles[kept].id, kept)
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&self.toggles, kept)
    self.toggles_gone = 0
    var m = self.inside.len()
    kept = 0
    i = 0
    self.inside_index.clear()
    for i < m {
        if !self.inside[i].gone {
            if kept != i { self.inside[kept] = self.inside[i] }
            self.inside_index.insert(self.inside[kept].id, kept)
            kept += 1
        }
        i += 1
    }
    frame_vec_truncate(&self.inside, kept)
}
