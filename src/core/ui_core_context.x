mod core

// Ui-side declarations bridging to Context tooltip labels and decoration
// pass-through. CPUI does this from widget/drop paths; Nax widgets expose
// explicit calls because they have no Drop.

pub fn ui_core_t.declare_decoration(*self, u64 id):bool {
    for var i = 0; i < self.widgets.len(); i += 1 {
        var w = self.widgets[i]
        if w.id == id {
            self.ctx.register_decoration(id, w.node)
            return true
        }
    }
    return false
}

pub fn ui_core_t.declare_tooltip_label(*self, u64 id):bool {
    for var i = 0; i < self.widgets.len(); i += 1 {
        var w = self.widgets[i]
        if w.id == id {
            self.ctx.add_tooltip_label(id, w.node)
            return true
        }
    }
    for var i = 0; i < self.focusables.len(); i += 1 {
        var f = self.focusables[i]
        if f.id == id {
            self.ctx.add_tooltip_label(id, f.node)
            return true
        }
    }
    return false
}
