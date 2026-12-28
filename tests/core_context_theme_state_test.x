import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var st = core.context_theme_state_new(core.theme_light(true))
    check(!st.theme.is_dark() && st.appearance == core.APPEARANCE_SYSTEM && st.zoom == 1.0, 'Context theme new')
    st.set_theme(core.theme_dark(false))
    check(st.theme.is_dark(), 'Context set_theme both appearances')
    st.set_themes(core.theme_light(true), core.theme_dark(false))
    check(!st.theme.is_dark(), 'set_themes system light default')
    st.set_system_dark(true)
    check(st.theme.is_dark(), 'set_system_dark follows system')
    st.set_appearance(core.APPEARANCE_LIGHT)
    check(!st.theme.is_dark(), 'fixed light ignores system dark')
    st.set_appearance(core.APPEARANCE_DARK)
    check(st.theme.is_dark(), 'fixed dark')
    st.set_appearance(core.APPEARANCE_SYSTEM)
    var a = core.context_theme_state_t{}
    var cs = core.context_theme_state_new(core.theme_light(true).with_font_size(14.0))
    cs.set_text_scale(core.text_scale_fixed(1.5))
    check(cs.theme.font_size == 21.0, 'fixed text scale 1.5 at font 14 -> 21')
    cs.set_text_scale(core.text_scale_system()); cs.set_system_text_scale(2.0)
    check(cs.theme.font_size == 28.0, 'system text scale applies when System')
    cs.set_zoom(9.0); check(cs.zoom == 3.0, 'set_zoom clamps via zoom_within')
    cs.set_zoom(0.1); check(cs.zoom == 0.5, 'set_zoom low clamp')
    var ths = cs.themes()
    check(ths[0].font_size >= 0.0 && ths[1].font_size >= 0.0, 'themes tuple')
    cs.set_text_antialias(1); check(cs.has_text_antialias && cs.text_antialias == 1, 'text antialias override flag')
    println('core_context_theme_state tests:', g_pass, 'passed,', g_fail, 'failed')
}
