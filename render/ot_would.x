mod render

// Whether a GSUB feature would substitute a short glyph sequence: harfrust
// 0.16.2 WouldApplyContext (ot/apply.rs, ot/lookup/{mod,gsub,context}.rs), as
// the Indic shaper asks it of rphf, pref, blwf, pstf and vatu.

type ot_would_t = struct {
    int start
    int end
}

// The lookups of the GSUB stage that holds tag, or none.
fn ot_would_range(ptr<ot_map_t> mp, u32 tag):ot_would_t {
    var i = mp.find(tag)
    if i < 0 { return ot_would_t{} }
    var stage = mp.features[i].stage[0]
    var start = 0
    if stage > 0 { start = mp.gsub_stages[stage - 1].last_lookup }
    var end = mp.gsub_lookups.len()
    if stage < mp.gsub_stages.len() { end = mp.gsub_stages[stage].last_lookup }
    return ot_would_t{start: start, end: end}
}

type ot_glyphs3_t = struct {
    int n
    [int; 3] g
}

fn ot_would_cover(font_sfnt_t face, int limit, int table, int glyph):bool {
    if table == 0 { return false }
    return font_coverage_read(face.data, limit, table).get(face.data, limit, glyph) >= 0
}

fn ot_would_class(font_sfnt_t face, int limit, int table, int glyph):int {
    if table == 0 { return 0 }
    return font_class_read(face.data, limit, table).get(face.data, glyph)
}

// A rule of a context (chained or not) format 1 or 2 rule set.
fn ot_would_rule(font_sfnt_t face, int limit, bool chained, int rule, bool zero_context, ptr<ot_glyphs3_t> gs, int input_cd):bool {
    var input_count = 0
    var input_at = 0
    var back_count = 0
    var ahead_count = 0
    if chained {
        back_count = font_sfnt_u16(face.data, limit, rule)
        input_count = font_sfnt_u16(face.data, limit, rule + 2 + 2 * back_count)
        input_at = rule + 4 + 2 * back_count
        if input_count <= 0 { return false }
        ahead_count = font_sfnt_u16(face.data, limit, input_at + 2 * (input_count - 1))
    } else {
        input_count = font_sfnt_u16(face.data, limit, rule)
        input_at = rule + 4
    }
    if input_count <= 0 || back_count < 0 || ahead_count < 0 { return false }
    if zero_context && (back_count != 0 || ahead_count != 0) { return false }
    if gs.n != input_count { return false }
    var k = 1
    for k < gs.n {
        var value = font_sfnt_u16(face.data, limit, input_at + 2 * (k - 1))
        if input_cd < 0 {
            if value != gs.g[k] { return false }
        } else {
            if ot_would_class(face, limit, input_cd, gs.g[k]) != value { return false }
        }
        k += 1
    }
    return true
}

fn ot_would_rule_set(font_sfnt_t face, int limit, bool chained, int set, bool zero_context, ptr<ot_glyphs3_t> gs, int input_cd):bool {
    if set == 0 { return false }
    var n = font_sfnt_u16(face.data, limit, set)
    var k = 0
    for k < n {
        var rel = font_sfnt_u16(face.data, limit, set + 2 + 2 * k)
        k += 1
        if rel <= 0 { continue }
        if ot_would_rule(face, limit, chained, set + rel, zero_context, gs, input_cd) { return true }
    }
    return false
}

fn ot_would_subtable(font_sfnt_t face, ptr<font_lookup_t> lookup, ptr<font_subtable_t> sub, bool zero_context, ptr<ot_glyphs3_t> gs):bool {
    var limit = lookup.limit
    var target = sub.target
    var kind = sub.kind
    var glyph = gs.g[0]
    if kind == 1 || kind == 2 || kind == 3 || kind == 8 {
        return gs.n == 1 && sub.coverage.get(face.data, limit, glyph) >= 0
    }
    if kind == 4 {
        var index = sub.coverage.get(face.data, limit, glyph)
        if index < 0 || index >= font_sfnt_u16(face.data, limit, target + 4) { return false }
        var rel = font_sfnt_u16(face.data, limit, target + 6 + 2 * index)
        if rel <= 0 { return false }
        var set = target + rel
        var n = font_sfnt_u16(face.data, limit, set)
        var k = 0
        for k < n {
            var lrel = font_sfnt_u16(face.data, limit, set + 2 + 2 * k)
            k += 1
            if lrel <= 0 { continue }
            var lig = set + lrel
            var count = font_sfnt_u16(face.data, limit, lig + 2)
            if count != gs.n { continue }
            var ok = true
            var c = 1
            for c < count {
                if font_sfnt_u16(face.data, limit, lig + 4 + 2 * (c - 1)) != gs.g[c] {
                    ok = false
                    break
                }
                c += 1
            }
            if ok { return true }
        }
        return false
    }
    if kind != 5 && kind != 6 { return false }
    var chained = kind == 6
    var format = sub.format
    if format == 1 {
        var index = sub.coverage.get(face.data, limit, glyph)
        if index < 0 || index >= font_sfnt_u16(face.data, limit, target + 4) { return false }
        var rel = font_sfnt_u16(face.data, limit, target + 6 + 2 * index)
        if rel <= 0 { return false }
        return ot_would_rule_set(face, limit, chained, target + rel, zero_context, gs, -1)
    }
    if format == 2 {
        var input_cd = 0
        var sets = target + 6
        if chained {
            var r = font_sfnt_u16(face.data, limit, target + 6)
            if r > 0 { input_cd = target + r }
            sets = target + 10
        } else {
            var r = font_sfnt_u16(face.data, limit, target + 4)
            if r > 0 { input_cd = target + r }
        }
        var klass = ot_would_class(face, limit, input_cd, glyph)
        if klass >= font_sfnt_u16(face.data, limit, sets) { return false }
        var rel = font_sfnt_u16(face.data, limit, sets + 2 + 2 * klass)
        if rel <= 0 { return false }
        return ot_would_rule_set(face, limit, chained, target + rel, zero_context, gs, input_cd)
    }
    if format == 3 {
        var back_count = 0
        var input_count = 0
        var input_at = 0
        var ahead_count = 0
        if chained {
            back_count = font_sfnt_u16(face.data, limit, target + 2)
            var at = target + 4 + 2 * back_count
            input_count = font_sfnt_u16(face.data, limit, at)
            input_at = at + 2
            ahead_count = font_sfnt_u16(face.data, limit, input_at + 2 * input_count)
        } else {
            input_count = font_sfnt_u16(face.data, limit, target + 2)
            input_at = target + 6
        }
        if input_count <= 0 || back_count < 0 || ahead_count < 0 { return false }
        if zero_context && (back_count != 0 || ahead_count != 0) { return false }
        if gs.n != input_count { return false }
        var k = 1
        for k < gs.n {
            var rel = font_sfnt_u16(face.data, limit, input_at + 2 * k)
            if rel <= 0 || !ot_would_cover(face, limit, target + rel, gs.g[k]) { return false }
            k += 1
        }
        return true
    }
    return false
}

fn ot_would_apply(font_sfnt_t face, ptr<font_lookup_t> lookup, bool zero_context, ptr<ot_glyphs3_t> gs):bool {
    var glyph = gs.g[0]
    var prepared = lookup.subtables.len() > 0
    if prepared && !lookup.digest.may_have(glyph) { return false }
    var position = 0
    for position < lookup.count {
        var tmp = lookup.read_subtable(face.data, position)
        if prepared {
            var sub = &lookup.subtables[position]
            if sub.kind == 0 || !sub.digest.may_have(glyph) {
                position += 1
                continue
            }
        } else if (tmp.kind == 5 || tmp.kind == 6) && tmp.coverage.get(face.data, lookup.limit, glyph) < 0 {
            // A context's digest holds its coverage, which formats 2 and 3 don't read again.
            position += 1
            continue
        }
        position += 1
        if tmp.kind == 0 { continue }
        if ot_would_subtable(face, lookup, &tmp, zero_context, gs) { return true }
    }
    return false
}

fn ot_would_substitute(font_sfnt_t face, ptr<ot_map_t> mp, ot_would_t range, bool zero_context, int n, int g0, int g1, int g2):bool {
    var gs = ot_glyphs3_t{n: n}
    gs.g[0] = g0
    gs.g[1] = g1
    gs.g[2] = g2
    var i = range.start
    for i < range.end {
        var scratch = font_lookup_t{}
        var lookup = font_lookup_get(face, true, mp.gsub_lookups[i].index, &scratch)
        i += 1
        if lookup == null || lookup.count == 0 { continue }
        if ot_would_apply(face, lookup, zero_context, &gs) { return true }
    }
    return false
}
