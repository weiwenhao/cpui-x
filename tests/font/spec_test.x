import cpui.src.font.{
    FONT_ERROR_NOT_FOUND, FONT_ERROR_UNSUPPORTED, FONT_SPEC_GENERIC, FONT_SPEC_NAME, FONT_SPEC_PATH, GENERIC_SERIF,
    font_file_first, font_spec_generic, font_spec_name, font_spec_path,
}

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var a = font_spec_name('Menlo')
    check(a.kind == FONT_SPEC_NAME && a.name == 'Menlo', 'FontSpec::Name')
    var b = font_spec_path('/x/a.ttf')
    check(b.kind == FONT_SPEC_PATH && b.name == '/x/a.ttf', 'FontSpec::Path')
    var c = font_spec_generic(GENERIC_SERIF)
    check(c.kind == FONT_SPEC_GENERIC && c.generic == GENERIC_SERIF, 'FontSpec::Generic')
    var f = font_file_first('/x/a.ttf')
    check(f.path == '/x/a.ttf' && !f.has_postscript && !f.has_index, 'FontFile::first')
    check(FONT_ERROR_NOT_FOUND != FONT_ERROR_UNSUPPORTED, 'FontError tags')
    println('font_spec tests:', g_pass, 'passed,', g_fail, 'failed')
}
