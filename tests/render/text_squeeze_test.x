import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    check(r.squeeze_candidate(0x3002) && r.squeeze_candidate(0xff08) && !r.squeeze_candidate(65), 'squeeze candidate ranges')
    check(r.squeeze_blank_of(0.1, 0.2, 1.0) == r.SQUEEZE_BLANK_RIGHT, 'blank right')
    check(r.squeeze_blank_of(0.8, 0.9, 1.0) == r.SQUEEZE_BLANK_LEFT, 'blank left')
    check(r.squeeze_blank_of(0.2, 0.8, 1.0) == r.SQUEEZE_BLANK_NEITHER, 'blank neither')
    var t = r.squeeze_trim(16.0, 16.0, 16.0, r.SQUEEZE_BLANK_RIGHT, r.SQUEEZE_BLANK_LEFT)
    check(t.ok && t.value.width == 8.0 && t.value.first, 'trim first right + second left')
    var t2 = r.squeeze_trim(16.0, 16.0, 16.0, r.SQUEEZE_BLANK_LEFT, r.SQUEEZE_BLANK_LEFT)
    check(t2.ok && !t2.value.first, 'trim both left')
    var t3 = r.squeeze_trim(16.0, 10.0, 16.0, r.SQUEEZE_BLANK_RIGHT, r.SQUEEZE_BLANK_LEFT)
    check(!t3.ok, 'trim rejects narrow glyph')
    var t4 = r.squeeze_trim(16.0, 16.0, 16.0, r.SQUEEZE_BLANK_NEITHER, r.SQUEEZE_BLANK_LEFT)
    check(!t4.ok, 'trim neither')
    println('text_squeeze tests:', g_pass, 'passed,', g_fail, 'failed')
}
