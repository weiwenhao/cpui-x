import cpui.render as r
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var a = r.font_spec_name('Menlo')
    check(a.kind == r.FONT_SPEC_NAME && a.name == 'Menlo', 'FontSpec::Name')
    var b = r.font_spec_path('/x/a.ttf')
    check(b.kind == r.FONT_SPEC_PATH && b.name == '/x/a.ttf', 'FontSpec::Path')
    var c = r.font_spec_generic(r.GENERIC_SERIF)
    check(c.kind == r.FONT_SPEC_GENERIC && c.generic == r.GENERIC_SERIF, 'FontSpec::Generic')
    var f = r.font_file_first('/x/a.ttf')
    check(f.path == '/x/a.ttf' && !f.has_postscript && !f.has_index, 'FontFile::first')
    check(r.FONT_ERROR_NOT_FOUND != r.FONT_ERROR_UNSUPPORTED, 'FontError tags')
    println('font_spec tests:', g_pass, 'passed,', g_fail, 'failed')
}
