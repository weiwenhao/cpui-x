import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var s = r.shaper_settings_t{slot: 1, optical: 3, script: 4, rtl: true, ligatures: true, tabular: false, kerning: true}
    check(s.slot == 1 && s.optical == 3 && s.script == 4 && s.rtl && s.ligatures && !s.tabular && s.kerning, 'Shaper Settings fields')
    check(r.shaper_plan_entries() == 256, 'Shaper plan cache constant')
    println('text_shaper tests:', g_pass, 'passed,', g_fail, 'failed')
}
