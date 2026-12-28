mod core

// Ui-side declarations bridging to Context tooltip labels and decoration
// pass-through. CPUI does this from widget/drop paths; Nax widgets expose
// explicit calls because they have no Drop.

pub fn ui_core_t.declare_decoration(*self, u64 id):bool {
    var i = 0
    for i < self.widgets.len() {
        var w = self.widgets[i]
        if w.id == id {
            self.ctx.register_decoration(id, w.node)
            return true
        }
        i += 1
    }
    return false
}

pub fn ui_core_t.declare_tooltip_label(*self, u64 id):bool {
    var i = 0
    for i < self.widgets.len() {
        var w = self.widgets[i]
        if w.id == id {
            self.ctx.add_tooltip_label(id, w.node)
            return true
        }
        i += 1
    }
    i = 0
    for i < self.focusables.len() {
        var f = self.focusables[i]
        if f.id == id {
            self.ctx.add_tooltip_label(id, f.node)
            return true
        }
        i += 1
    }
    return false
}
