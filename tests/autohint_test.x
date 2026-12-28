import cpui.render as r
import allocator as ac
import libc

// The automatic hinter (render/autohint_*.x): its tables, the scaler that chooses it and what
// it draws. Outlines were compared with skrifa's to 1/64 px separately; these check the wiring.

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) {
    if ok {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', name)
    }
}

// The font file at `path`, opened as its first face; not ok when missing.
fn open_font(string path):r.font_sfnt_t {
    var fp = libc.fopen(path.to_cstr(), 'rb'.to_cstr())
    if fp as anyptr == (0 as anyptr) { return r.font_sfnt_t{} }
    libc.fseek(fp, 0 as i64, 2 as i32)
    var size = libc.ftell(fp) as int
    libc.fseek(fp, 0 as i64, 0 as i32)
    var data = libc.malloc(size as u64)
    libc.fread(data, 1 as u64, size as u64, fp)
    libc.fclose(fp)
    return r.font_sfnt_open(data, size, 0 as u32)
}

fn style_tables() {
    check(r.AH_SCRIPT_COUNT == 61 && r.AH_STYLE_COUNT == 91, 'styles: 61 scripts, 91 styles')
    check(r.AH_STYLE_LATN == 61 && r.AH_STYLE_HANI == 90, 'styles: LATN and HANI indices')
    // Mongolian's top blue string holds U+200D (written \u{200d} in Rust), not its escape.
    var zwj = 0
    var backslash = 0
    var i = 0
    for i < r.AH_CHAR_COUNT {
        if r.ah_chars[i] == 0x200d { zwj += 1 }
        if r.ah_chars[i] == 92 { backslash += 1 }
        i += 1
    }
    check(zwj == 4 && backslash == 0, 'styles: escapes decoded')
}

fn is_whole(f64 v):bool {
    return v == ((v + 1000.0) as int as f64) - 1000.0
}

// Whether the outline's top and bottom lie on whole pixel rows.
fn whole_rows(r.outline_glyph_t o):bool {
    if o.outline.len() == 0 { return false }
    var lo = 1000000.0
    var hi = -1000000.0
    var i = 0
    for i < o.outline.len() {
        var c = o.outline[i]
        if c.kind == r.OUTLINE_CMD_LINE || c.kind == r.OUTLINE_CMD_MOVE {
            var y = c.y0 as f64
            if y < lo { lo = y }
            if y > hi { hi = y }
        }
        i += 1
    }
    return is_whole(lo) && is_whole(hi)
}

fn scaler_choice() {
    var sf = open_font('/System/Library/Fonts/SFNS.ttf')
    var arial = open_font('/System/Library/Fonts/Supplemental/Arial.ttf')
    if !sf.ok || !arial.ok {
        println('autohint: system fonts missing, skipped')
        return
    }
    r.scaler_hinting_use()
    var sc = r.glyph_scalers_new()
    var coords = r.font_coords_t{}
    // SF Pro has no instructions: the automatic hinter when hinting.
    var hinted = sc.get(sf, coords, 0 as u8, 0 as i16, 13.0 as f32, true)
    check(hinted.state == r.SCALER_AUTO, 'scaler: SF hinted is automatic')
    var state13 = hinted.autohint.state
    var other = sc.get(sf, coords, 0 as u8, 0 as i16, 16.0 as f32, true)
    check(other.state == r.SCALER_AUTO && other.autohint.state == state13, 'scaler: sizes share the located state')
    var unhinted = sc.get(sf, coords, 0 as u8, 0 as i16, 13.0 as f32, false)
    check(unhinted.state == r.SCALER_UNHINTED, 'scaler: SF unhinted')
    var tt = sc.get(arial, coords, 1 as u8, 0 as i16, 13.0 as f32, true)
    check(tt.state == r.SCALER_TRUETYPE, 'scaler: Arial runs its instructions')
    // A variable location takes the glyph styles of the default location.
    var bold = r.font_coords_t{count: 1}
    bold.v[0] = 16384 as i16
    var at_bold = sc.get(sf, bold, 0 as u8, 1 as i16, 13.0 as f32, true)
    check(at_bold.state == r.SCALER_AUTO && at_bold.autohint.state != state13 && at_bold.autohint.state.styles == state13.styles, 'scaler: located states share styles')

    // `H` is straight: its top (the cap height zone) and bottom land on whole pixel rows when
    // hinted.
    var h = r.font_sfnt_glyph(sf, 72)
    hinted = sc.get(sf, coords, 0 as u8, 0 as i16, 13.0 as f32, true)
    var drawn = hinted.outline_px(h)
    check(drawn.ok && drawn.value.pixels && drawn.value.outline.len() > 4 && whole_rows(drawn.value), 'draw: H hinted to whole rows')
    unhinted = sc.get(sf, coords, 0 as u8, 0 as i16, 13.0 as f32, false)
    var plain = unhinted.outline_px(h)
    check(plain.ok && !whole_rows(plain.value), 'draw: H unhinted is not')
    // Past the glyphs nothing draws.
    hinted = sc.get(sf, coords, 0 as u8, 0 as i16, 13.0 as f32, true)
    check(!hinted.outline_px(65535 as u16).ok, 'draw: missing glyph')
    sc.clear()
    check(sc.entries.len() == 0 && sc.located.entries.len() == 0, 'scaler: clear drops the located states')
}

fn main() {
    style_tables()
    scaler_choice()
    println('autohint tests:', g_pass, 'passed,', g_fail, 'failed')
}
