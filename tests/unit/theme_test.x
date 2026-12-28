import allocator as ac
import cpui.src.core
import cpui.src.render as r
import cpui.src.testkit as tk

// Port of cpui/src/theme/tests.rs (core/theme.x, theme_contrast for contrast).

fn on(core.theme_t theme, r.color_t text, r.color_t behind, string what) {
    var ratio = core.theme_contrast(text, behind)
    var dark = 'light'
    if theme.is_dark() { dark = 'dark' }
    tk.check(ratio >= 4.5, tk.cat3(what, ' reads, ', dark))
}

fn text_reads_on_what_it_is_set_on() {
    [u32; 6] accents = [0x3b82f6, 0x16a34a, 0xf43f5e, 0xfacc15, 0x7c3aed, 0x0891b2]
    var themes = vec<core.theme_t>.alloc(&ac.heap, core.theme_t{}, 0)
    themes.push(core.theme_light(true))
    themes.push(core.theme_dark(true))
    var all = vec<core.theme_t>.alloc(&ac.heap, core.theme_t{}, 0)
    all.push(themes[0])
    all.push(themes[1])
    var t = 0
    for t < 2 {
        var a = 0
        for a < 6 {
            all.push(themes[t].with_accent(r.color_hex(accents[a])))
            a += 1
        }
        t += 1
    }
    var i = 0
    for i < all.len() {
        var theme = all[i]
        i += 1
        [r.color_t; 3] behind = [theme.background, theme.surface, theme.muted]
        var b = 0
        for b < 3 {
            on(theme, theme.foreground, behind[b], 'foreground')
            on(theme, theme.muted_foreground, behind[b], 'muted_foreground')
            b += 1
        }
        on(theme, theme.accent_foreground, theme.accent, 'accent_foreground')
        on(theme, theme.danger_foreground, theme.danger, 'danger_foreground')
        on(theme, theme.success_foreground, theme.success, 'success_foreground')
        on(theme, theme.warning_foreground, theme.warning, 'warning_foreground')
    }
}

fn main() {
    text_reads_on_what_it_is_set_on()
    tk.report('u_theme')
}
