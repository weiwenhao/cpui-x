mod render

import allocator as ac

// The outline scalers of glyphs.rs (Scalers) and the part of skrifa 0.50's ScalerFont
// (scaler/mod.rs) they use: a hinted scaler runs the font's programs when made, so a few are
// kept, the most recently used last.
//
// The hinting engines: the TrueType interpreter (glyf_hint*.x), the PostScript hinter
// (font_cff_hint.x) and the automatic hinter (autohint_*.x), which hints a TrueType font
// without instructions. The last two are called through scaler_hinting.x.

pub const SCALER_UNHINTED = 0
pub const SCALER_TRUETYPE = 1
// Setup failed: nothing draws (State::Failed).
pub const SCALER_FAILED = 2
pub const SCALER_POSTSCRIPT = 3
pub const SCALER_AUTO = 4

// Maximum scalers kept: covers UI, monospace and CJK fallbacks across weights and sizes.
const GLYPH_SCALERS = 24

pub type scaler_font_t = struct {
    // ScalerKey: slot, optical-size coordinate, pixels per em and whether hinted.
    u8 slot
    i16 optical
    u32 ppem_bits
    bool hinted
    font_sfnt_t font
    font_coords_t coords
    f32 ppem
    // Whether hinting options are set: asked for, or a font that needs its instructions.
    bool has_options
    int state
    ptr<tth_hinter_t> hinter
    ptr<cff_ps_hinter_t> ps
    ptr<ah_instance_t> autohint
}

pub type glyph_scalers_t = struct {
    vec<scaler_font_t> entries
    // The automatic hinter's state of each font at each location (ScalingData).
    ah_located_states_t located
}

pub fn glyph_scalers_new():glyph_scalers_t {
    return glyph_scalers_t{entries: vec<scaler_font_t>.alloc(&ac.heap, scaler_font_t{}, 0), located: ah_located_states_new()}
}

fn scaler_font_t.release(*self) {
    if self.hinter != null {
        self.hinter.release()
        ac.free(self.hinter)
        self.hinter = null
    }
    if self.ps != null || self.autohint != null { g_scaler_hinting.release(self) }
}

pub fn glyph_scalers_t.clear(*self) {
    var i = 0
    for i < self.entries.len() {
        var e = &self.entries[i]
        e.release()
        i += 1
    }
    self.entries.deinit()
    self.entries = vec<scaler_font_t>.alloc(&ac.heap, scaler_font_t{}, 0)
    if g_scaler_hinting != null { g_scaler_hinting.clear(&self.located) }
}

// ScalerFont::hinted(font, ppem, auto_fallback, Lcd, preserving linear metrics) when `hinted`,
// else ScalerFont::unhinted(font, ppem), which hints a font that needs its instructions with
// HintOptions::interpreter.
fn scaler_font_new(ptr<ah_located_states_t> located, u8 slot, font_sfnt_t f, font_coords_t coords, f32 ppem, bool hinted):scaler_font_t {
    var s = scaler_font_t{font: f, coords: coords, ppem: ppem, hinted: hinted}
    var glyf = f.glyf_off > 0 && f.loca_off > 0
    var reliant = glyf && tth_is_hint_reliant(f)
    s.has_options = hinted || reliant
    if !s.has_options { return s }
    var target = tth_target_t{mode: TTH_SMOOTH_NORMAL, symmetric_rendering: true}
    if hinted { target = tth_target_t{mode: TTH_SMOOTH_LCD, symmetric_rendering: true, preserve_linear_metrics: true} }
    // EngineChoice::new: a font that needs its instructions runs them; asked for the fallback,
    // a TrueType font runs its programs when it has any.
    var interpreter = reliant || !hinted || !glyf || tth_prefer_interpreter(f)
    if !interpreter || !glyf {
        if g_scaler_hinting != null && (glyf || f.cff_off > 0 || f.cff2_off > 0) { g_scaler_hinting.start(&s, located, slot, target, !interpreter) }
        return s
    }
    var hinter = ac.new(tth_hinter_t{})
    if hinter.reconfigure(f, coords, ppem, target, false, false) {
        s.state = SCALER_TRUETYPE
        s.hinter = hinter
    } else {
        hinter.release()
        ac.free(hinter)
        s.state = SCALER_FAILED
    }
    return s
}

// Scalers::get: the scaler of the font in `slot` at `optical` and `ppem` pixels per em.
pub fn glyph_scalers_t.get(*self, font_sfnt_t f, font_coords_t coords, u8 slot, i16 optical, f32 ppem, bool hinted):ptr<scaler_font_t> {
    var bits = renderer_f32_bits(ppem)
    var n = self.entries.len()
    var at = -1
    var i = 0
    for i < n {
        var e = self.entries[i]
        if e.slot == slot && e.optical == optical && e.ppem_bits == bits && e.hinted == hinted {
            at = i
            break
        }
        i += 1
    }
    if at >= 0 {
        // Moved last.
        var found = self.entries[at]
        var k = at
        for k + 1 < n {
            self.entries[k] = self.entries[k + 1]
            k += 1
        }
        self.entries[n - 1] = found
        return &self.entries[n - 1]
    }
    var made = scaler_font_new(&self.located, slot, f, coords, ppem, hinted)
    made.slot = slot
    made.optical = optical
    made.ppem_bits = bits
    if n >= GLYPH_SCALERS {
        var first = &self.entries[0]
        first.release()
        var k2 = 0
        for k2 + 1 < n {
            self.entries[k2] = self.entries[k2 + 1]
            k2 += 1
        }
        self.entries[n - 1] = made
    } else {
        self.entries.push(made)
    }
    return &self.entries[self.entries.len() - 1]
}

// The unhinted outline of `glyph` at `ppem`, in pixels.
fn scaler_draw_unhinted(font_sfnt_t f, u16 glyph, font_coords_t coords, f32 ppem):outline_glyph_option_t {
    if f.glyf_off > 0 && f.loca_off > 0 { return font_var_outline_px(f, glyph, coords, ppem) }
    if f.cff_off > 0 || f.cff2_off > 0 { return font_cff_outline_px_at(f, glyph, coords, ppem) }
    return outline_glyph_option_t{}
}

// ScalerOutline::draw: the outline of `glyph` in pixels with the scaler's size and hinting;
// none where it cannot be drawn.
pub fn scaler_font_t.outline_px(*self, u16 glyph):outline_glyph_option_t {
    if self.state == SCALER_FAILED { return outline_glyph_option_t{} }
    if self.state == SCALER_POSTSCRIPT || self.state == SCALER_AUTO { return g_scaler_hinting.draw(self, glyph) }
    if self.state == SCALER_TRUETYPE && self.hinter != null {
        if self.hinter.is_enabled() { return self.hinter.outline_px(self.font, glyph, self.coords) }
        // Turned off by the control value program: drawn at the interpreter's size.
        var ppem = self.hinter.program_unhinted_ppem()
        if ppem <= (0.0 as f32) { ppem = self.ppem }
        return scaler_draw_unhinted(self.font, glyph, self.coords, ppem)
    }
    return scaler_draw_unhinted(self.font, glyph, self.coords, self.ppem)
}

// rasterize_mask's outline: the font's own outline of `key`'s glyph at `size_px`, hinted as
// `key` says, through the scaler kept for it; in em where it cannot be drawn so. The caller
// frees it.
fn glyph_cache_t.outline_drawn(*self, ptr<font_system_t> system, glyph_key_t key, i16 optical, f32 size_px):outline_glyph_option_t {
    var px = self.outline_scaled(system, key, optical, size_px)
    if px.ok { return px }
    return system.outline_for_glyph_at(key.slot, key.glyph, optical, 0.0 as f32)
}

fn glyph_cache_t.outline_scaled(*self, ptr<font_system_t> system, glyph_key_t key, i16 optical, f32 size_px):outline_glyph_option_t {
    var none = outline_glyph_option_t{}
    var sid = key.slot as int
    if sid < 0 || sid >= system.slots.len() || !system.slots[sid].has_loaded || system.slots[sid].system != null { return none }
    if size_px <= (0.0 as f32) { return none }
    var sfnt = system.slots[sid].sfnt
    var coords = system.coords_at(key.slot, optical)
    var scalers = &self.scalers
    var scaler = scalers.get(sfnt, coords, key.slot, optical, size_px, key.hinted)
    return scaler.outline_px(key.glyph)
}
