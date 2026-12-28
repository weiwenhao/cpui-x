mod core

import cpui.render as render

// What changed between two frames when nothing moved. damage.rs compares node i with node i: a row that gets a hint more,
// or a popup, puts all nodes after it out of step, and they are drawn again though they look as before. Here the two lists
// are brought back into step, as diff does with lines: a node with the same paint hash looks the same in the same place.

// How far ahead the lists are searched for where they agree again, and how many looks a frame spends on that in vain:
// another page agrees nowhere.
const DAMAGE_DIFF_AHEAD = 48
const DAMAGE_DIFF_LOOKS = 1024

// Where two lists that differ at (now, before) agree again: so many nodes on in each.
type damage_step_t = struct {
    int now
    int before
}

// Whether nodes i and j are alike, and those after them, of which one alone may be so by chance.
fn context_damage_state_t.agree(*self, int i, int j):bool {
    var n = self.paints.len()
    var m = self.painted.len()
    if i == n && j == m { return true }
    if i >= n || j >= m || self.paints[i].hash != self.painted[j].hash { return false }
    return i + 1 >= n || j + 1 >= m || self.paints[i + 1].hash == self.painted[j + 1].hash
}

// Whether node i of this frame draws anything itself: a box that only holds others does not, wherever it goes.
fn context_damage_state_t.inked(*self, ptr<ui_core_t> ui, int i):bool {
    var node = &(*ui).tree.nodes[i]
    return context_damage_draws(node, &(*ui).elements[i]) || context_damage_strokes(&(*ui).elements, &(*ui).draw_cmds, i + 1, node.end as int)
}

// The same of node j of the frame before.
fn context_damage_state_t.was_inked(*self, ptr<ui_core_t> ui, int j):bool {
    var before = &(*ui).before
    if ui.tree_reused || self.painted_serial == 0 || self.painted_serial != before.serial || j >= before.nodes.len() || j >= before.elements.len() { return true }
    return context_damage_draws(&before.nodes[j], &before.elements[j]) || context_damage_strokes(&before.elements, &before.draw_cmds, j + 1, before.nodes[j].end as int)
}

// Whether a drawing with lines is among the nodes from..to. Their masks are kept by their shape in 64ths of a pixel, and
// the first of those that round alike is used for all: a box around some is drawn again when damage.rs would, or they
// would differ from CPUI's by a level or two.
fn context_damage_strokes(ptr<vec<ui_core_content_t>> elements, ptr<vec<ui_draw_cmd_t>> commands, int from, int to):bool {
    var i = from
    for i < to && i < elements.len() {
        var el = &(*elements)[i]
        i += 1
        if el.kind != UI_CORE_CONTENT_DRAWING { continue }
        var k = el.draw_start as int
        for k < el.draw_end as int && k < commands.len() {
            var kind = (*commands)[k].kind
            if kind == UI_DRAW_LINE || kind == UI_DRAW_CIRCLE || kind == UI_DRAW_ICON { return true }
            k += 1
        }
    }
    return false
}

fn context_damage_draws(ptr<node_t> node, ptr<ui_core_content_t> el):bool {
    var style = &node.style
    if el.kind != UI_CORE_CONTENT_BOX || style.has_gradient || style.has_border || style.has_outset() { return true }
    // Round corners cut what is in it.
    if style.clip && style.radius.max() > 0.0 as f32 { return true }
    return style.has_background && style.background.a > 0.0
}

fn context_damage_state_t.next_agreement(*self, int i, int j, ptr<int> looks):damage_step_t {
    if *looks <= 0 { return damage_step_t{now: 1, before: 1} }
    var d = 1
    for d <= DAMAGE_DIFF_AHEAD {
        if self.agree(i + d, j + d) { return damage_step_t{now: d, before: d} }
        if self.agree(i + d, j) { return damage_step_t{now: d} }
        if self.agree(i, j + d) { return damage_step_t{before: d} }
        d += 1
    }
    *looks -= DAMAGE_DIFF_AHEAD * 3
    // As damage.rs goes on.
    return damage_step_t{now: 1, before: 1}
}

fn context_damage_state_t.declare_differences(*self, ptr<ui_core_t> ui, ptr<render.renderer_software_t> rr):f32 {
    var area = 0.0 as f32
    var n = self.paints.len()
    var m = self.painted.len()
    var common = n
    if m < common { common = m }
    var i = 0
    if common > 0 { i = damage_first_diff(&self.paints[0] as anyptr, &self.painted[0] as anyptr, common) }
    var j = i
    var looks = DAMAGE_DIFF_LOOKS
    for i < n || j < m {
        if i < n && j < m && self.paints[i].hash == self.painted[j].hash {
            i += 1
            j += 1
            continue
        }
        var step = self.next_agreement(i, j, &looks)
        if step.now != step.before { self.resteps += 1 }
        var k = 0
        for k < step.now || k < step.before {
            // Between two that differ, the same in the same place.
            if i + k < n && j + k < m && self.paints[i + k].hash == self.painted[j + k].hash {
                k += 1
                continue
            }
            var here = k < step.now && i + k < n && self.inked(ui, i + k)
            var there = k < step.before && j + k < m && self.was_inked(ui, j + k)
            if here && there {
                area += self.declare_changed(ui, rr, i + k, j + k)
            } else if here {
                area += context_damage_add(rr, self.paints[i + k].ink)
            } else if there {
                area += context_damage_add(rr, self.painted[j + k].ink)
            }
            k += 1
        }
        i += step.now
        j += step.before
    }
    return area
}
