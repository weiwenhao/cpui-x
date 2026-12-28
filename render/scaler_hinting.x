mod render

import allocator as ac

// The PostScript hinter (font_cff_hint.x) and the automatic one (autohint_*.x) for the scalers of glyph_scalers.x, which
// reach them only through g_scaler_hinting: a program whose glyphs are never hinted, as those for Apple platforms, is
// linked without them.

pub type scaler_hint_start_fn_t = fn(ptr<scaler_font_t>, ptr<ah_located_states_t>, u8, tth_target_t, bool):void
pub type scaler_hint_draw_fn_t = fn(ptr<scaler_font_t>, u16):outline_glyph_option_t
pub type scaler_hint_release_fn_t = fn(ptr<scaler_font_t>):void
pub type scaler_hint_clear_fn_t = fn(ptr<ah_located_states_t>):void

pub type scaler_hinting_t = struct {
    scaler_hint_start_fn_t start
    scaler_hint_draw_fn_t draw
    scaler_hint_release_fn_t release
    scaler_hint_clear_fn_t clear
}

// Null until a glyph cache hints.
ptr<scaler_hinting_t> g_scaler_hinting = null

pub fn scaler_hinting_use() {
    if g_scaler_hinting != null { return }
    g_scaler_hinting = ac.new(scaler_hinting_t{
        start: scaler_hint_start as scaler_hint_start_fn_t,
        draw: scaler_hint_draw as scaler_hint_draw_fn_t,
        release: scaler_hint_release as scaler_hint_release_fn_t,
        clear: scaler_hint_clear as scaler_hint_clear_fn_t,
    })
}

fn scaler_hint_start(ptr<scaler_font_t> s, ptr<ah_located_states_t> located, u8 slot, tth_target_t target, bool automatic):void {
    if automatic {
        // The automatic hinter, sharing the font's state at this location.
        s.autohint = ah_instance_new(located.of_outlines(s.font, slot, s.coords), target, s.font, s.coords)
        s.state = SCALER_AUTO
        return
    }
    var ps = ac.new(cff_ps_hinter_t{subfonts: vec<cff_hinted_subfont_t>.alloc(&ac.heap, cff_hinted_subfont_t{}, 0)})
    ps.reconfigure(s.font, s.coords, s.ppem)
    s.ps = ps
    s.state = SCALER_POSTSCRIPT
}

fn scaler_hint_draw(ptr<scaler_font_t> s, u16 glyph):outline_glyph_option_t {
    if s.state == SCALER_POSTSCRIPT { return s.ps.outline_px(s.font, glyph) }
    var cmds = vec<outline_command_t>.alloc(&ac.heap, outline_command_t{}, 0)
    var drawn = s.autohint.draw(s.ppem, glyph as int, &cmds)
    if !drawn[0] {
        cmds.deinit()
        return outline_glyph_option_t{}
    }
    var advance = 0.0 as f32
    if s.font.units_per_em > 0 { advance = font_var_advance(s.font, glyph, s.coords) / (s.font.units_per_em as f32) }
    return outline_glyph_option_t{ok: true, value: outline_glyph_t{outline: cmds, advance: advance, pixels: true}}
}

fn scaler_hint_release(ptr<scaler_font_t> s):void {
    if s.ps != null {
        s.ps.release()
        ac.free(s.ps)
        s.ps = null
    }
    if s.autohint != null {
        s.autohint.release()
        ac.free(s.autohint)
        s.autohint = null
    }
}

fn scaler_hint_clear(ptr<ah_located_states_t> located):void { located.clear() }
