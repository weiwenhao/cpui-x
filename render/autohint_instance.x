mod render

import allocator as ac

// skrifa 0.50's outline/autohint/instance.rs: the automatic hinter's state for
// a font at one location (LocatedState) and the hinting instance that draws
// with it (Instance).
//
// Rust stores a LocatedState with the font at its location (ScalingData), so
// every scaler of the font there shares it. Here ah_located_states_t keeps
// them, keyed by font slot and location, until the scalers are cleared. A
// variable font away from its default location takes the glyph styles of the
// default location's state. Metrics are measured lazily, per style, at the
// state's location.

// The data the automatic hinter derives from a font at one location.
pub type ah_located_state_t = struct {
    u8 slot
    // The location: no coordinates for the default.
    font_coords_t coords
    ptr<ah_glyph_style_map_t> styles
    bool owns_styles
    // UnscaledStyleMetricsSet::Lazy, indexed by style class.
    [bool; 91] has_metrics
    vec<ah_style_metrics_t> metrics
    bool is_fixed_width
    // Style::Normal or not.
    bool is_italic
}

pub type ah_located_states_t = struct {
    vec<ptr<ah_located_state_t>> entries
}

pub fn ah_located_states_new():ah_located_states_t {
    return ah_located_states_t{entries: vec<ptr<ah_located_state_t>>.alloc(&ac.heap, null, 0)}
}

fn ah_located_state_t.release(*self) {
    var i = 0
    for i < AH_STYLE_COUNT {
        if self.has_metrics[i] {
            var m = &self.metrics[i]
            m.release()
            self.has_metrics[i] = false
        }
        i += 1
    }
    self.metrics.deinit()
    if self.owns_styles && self.styles != null {
        self.styles.release()
        ac.free(self.styles)
    }
    self.styles = null
}

pub fn ah_located_states_t.clear(*self) {
    var i = 0
    for i < self.entries.len() {
        var st = self.entries[i]
        st.release()
        ac.free(st)
        i += 1
    }
    self.entries.deinit()
    self.entries = vec<ptr<ah_located_state_t>>.alloc(&ac.heap, null, 0)
}

// The location as a key: a location with every coordinate zero is the
// default, which has none.
fn ah_location_key(font_coords_t coords):font_coords_t {
    var i = 0
    for i < coords.count {
        if coords.v[i] != 0 { return coords }
        i += 1
    }
    return font_coords_t{}
}

fn ah_same_location(font_coords_t a, font_coords_t b):bool {
    if a.count != b.count { return false }
    var i = 0
    for i < a.count {
        if a.v[i] != b.v[i] { return false }
        i += 1
    }
    return true
}

// The glyph styles of a new state: computed at the default location
// (GlyphStyles::from_context), else those of the default location's state.
fn ah_located_styles(ptr<ah_located_states_t> states, font_sfnt_t f, u8 slot, ptr<ah_context_t> ctx, bool at_default):ptr<ah_glyph_style_map_t> {
    if at_default {
        var shaper = ah_shaper_new(ctx, true)
        return ac.new(ah_glyph_style_map_new(ctx.glyph_count, &shaper))
    }
    var d = states.of_outlines(f, slot, font_coords_t{})
    return d.styles
}

// LocatedState::of_outlines: the state of the font in `slot` at `coords`,
// computed once.
pub fn ah_located_states_t.of_outlines(*self, font_sfnt_t f, u8 slot, font_coords_t coords):ptr<ah_located_state_t> {
    var key = ah_location_key(coords)
    var i = 0
    for i < self.entries.len() {
        var e = self.entries[i]
        if e.slot == slot && ah_same_location(e.coords, key) { return e }
        i += 1
    }
    var ctx = ah_context_new(f, key)
    var owns = key.count == 0
    var styles = ah_located_styles(self, f, slot, &ctx, owns)
    var st = ac.new(ah_located_state_t{
        slot: slot,
        coords: key,
        styles: styles,
        owns_styles: owns,
        metrics: vec<ah_style_metrics_t>.alloc(&ac.heap, ah_style_metrics_t{}, AH_STYLE_COUNT),
        is_fixed_width: ctx.is_fixed_pitch,
        is_italic: ctx.is_italic,
    })
    ctx.release()
    self.entries.push(st)
    return st
}

// UnscaledStyleMetricsSet::get (Lazy): the metrics of `style`'s class,
// measured with `ctx` when first asked for. False where the style has none.
fn ah_located_state_t.metrics_of(*self, ptr<ah_context_t> ctx, int style):bool {
    var ix = ah_glyph_style_index(style)
    if ix < 0 || ix >= AH_STYLE_COUNT { return false }
    if !self.styles.has_metrics(style) { return false }
    if self.has_metrics[ix] { return true }
    var shaper = ah_shaper_new(ctx, true)
    self.metrics[ix] = ah_compute_unscaled_style_metrics(&shaper, ix)
    self.has_metrics[ix] = true
    return true
}

// Instance: a located state hinting for a target, with the context and
// outline it draws through.
pub type ah_instance_t = struct {
    ptr<ah_located_state_t> state
    tth_target_t target
    ah_context_t ctx
    ah_outline_t outline
}

// Instance::from_state, drawing from `f` at `coords`.
pub fn ah_instance_new(ptr<ah_located_state_t> state, tth_target_t target, font_sfnt_t f, font_coords_t coords):ptr<ah_instance_t> {
    return ac.new(ah_instance_t{state: state, target: target, ctx: ah_context_new(f, coords), outline: ah_outline_new()})
}

pub fn ah_instance_t.release(*self) {
    self.ctx.release()
    self.outline.release()
}

// Instance::draw with PathStyle::FreeType: the hinted outline of `glyph` at
// `ppem` into `cmds`, in pixels with y down, and the hinted advance in
// pixels. False on any error (DrawError).
pub fn ah_instance_t.draw(*self, f32 ppem, int glyph, ptr<vec<outline_command_t>> cmds):(bool, f32) {
    var state = self.state
    var style = state.styles.style(glyph)
    if style < 0 { return (false, 0.0 as f32) }
    var ctx = &self.ctx
    if !state.metrics_of(ctx, style) { return (false, 0.0 as f32) }
    var metrics = &state.metrics[ah_glyph_style_index(style)]
    var outline = &self.outline
    if !ctx.fill_outline(glyph, outline) { return (false, 0.0 as f32) }
    var units_per_em = outline.units_per_em
    var size = ppem
    if size <= (0.0 as f32) { size = units_per_em as f32 }
    var group = ah_script_group[metrics.script()] as int
    var scale = ah_scale_new(size, units_per_em, state.is_italic, self.target, group)
    var hinted = ah_hint_outline(outline, metrics, scale, style)
    var h_advance = outline.advance
    var pp1x = 0
    var pp2x = ah_fixed_mul(h_advance, hinted.x_scale)
    var target = self.target
    var is_light = (!target.mono && target.mode == TTH_SMOOTH_LIGHT) || (!target.mono && target.preserve_linear_metrics)
    if !is_light && (scale.flags & AH_SCALE_NO_ADVANCE) == 0 && hinted.has_edge_metrics {
        var em = hinted.edge_metrics
        var old_rsb = cff_wrap(pp2x - em.right_opos)
        var old_lsb = em.left_opos
        var new_lsb = em.left_pos
        var pp1x_uh = cff_wrap(new_lsb - old_lsb)
        var pp2x_uh = cff_wrap(em.right_pos + old_rsb)
        if old_lsb < 24 { pp1x_uh = cff_wrap(pp1x_uh - 8) }
        if old_rsb < 24 { pp2x_uh = cff_wrap(pp2x_uh + 8) }
        pp1x = ah_pix_round(pp1x_uh)
        pp2x = ah_pix_round(pp2x_uh)
        if pp1x >= new_lsb && old_lsb > 0 { pp1x = cff_wrap(pp1x - 64) }
        if pp2x <= em.right_pos && old_rsb > 0 { pp2x = cff_wrap(pp2x + 64) }
    } else {
        pp1x = ah_pix_round(pp1x)
        pp2x = ah_pix_round(pp2x)
    }
    if pp1x != 0 {
        var pts = outline.points
        var i = 0
        for i < pts.len() {
            var p = &pts[i]
            p.x = cff_wrap(p.x - pp1x)
            i += 1
        }
    }
    var advance = 0
    if !is_light && (state.is_fixed_width || (metrics.digits_have_same_width && ah_glyph_style_is_digit(style))) {
        advance = ah_fixed_mul(h_advance, scale.x_scale)
    } else if h_advance != 0 {
        advance = cff_wrap(pp2x - pp1x)
    }
    if !outline.to_path(cmds) { return (false, 0.0 as f32) }
    return (true, (ah_pix_round(advance) as f32) / (64.0 as f32))
}
