import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }
fn main() {
    var t = core.drag_out_text('https://example.com')
    check(t.has_text && t.as_text() == 'https://example.com' && !t.is_empty(), 'DragOut::text')
    check(t.label() == 'https://example.com', 'DragOut text label')
    var lines = core.drag_out_text('\n  first line  \nsecond')
    check(lines.label() == 'first line', 'DragOut trims first non-empty line label')
    var f = core.drag_out_new()
    f.add_file('/tmp/a.txt'); f.add_file('/tmp/b.txt')
    check(f.file_count() == 2 && !f.is_empty(), 'DragOut::files count')
    check(f.label() == '2 files', 'DragOut files count label')
    var one = core.drag_out_new(); one.add_file('/tmp/photo.png')
    check(one.label() == 'photo.png', 'DragOut single file basename label')
    var e = core.drag_out_new()
    check(e.is_empty() && e.label() == '0 files', 'DragOut empty')
    check(core.CURSOR_DEFAULT == 0 && core.CURSOR_NOT_ALLOWED == 24 && core.CURSOR_TEXT == 2, 'CursorIcon tag constants')
    println('core_drag_out tests:', g_pass, 'passed,', g_fail, 'failed')
}
