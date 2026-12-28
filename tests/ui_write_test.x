import cpui.core as core
import cpui.bench as bench
import libc

int g_pass = 0
int g_fail = 0

fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println("FAIL:", name) } }

// The bytes ui.write_* put in Context::strings since `start` equal `expected`.
fn written_is(ptr<core.ui_core_t> ui, u32 start, string expected):bool {
    var n = (ui.text_mark() - start) as int
    if n != expected.len() { return false }
    if n == 0 { return true }
    return libc.memcmp((ui.strings.ref() as int + start as int) as anyptr, expected.ref(), n as u64) == 0
}

fn main() {
    var ui = core.ui_core_new(core.theme_light(true))
    [int; 12] values = [0, 1, 9, 10, 99, 100, 12345, 99999, 100000, -1, -907, 9223372036854775807]
    var k = 0
    for k < 12 {
        var v = values[k]
        var start = ui.text_mark()
        ui.write_int(v)
        var expected = bench.bench_text_int(v)
        check(written_is(&ui, start, expected), "write_int matches the decimal of bench_text_int")
        expected.deinit()
        k += 1
    }
    var i = 0
    for i < 300 {
        var line = ui.text_mark()
        ui.write_str("第 ")
        ui.write_int(i + 1)
        ui.write_str(" 行：CPU 合成，只画看得见的部分")
        var row = bench.bench_list_row_text(i)
        check(written_is(&ui, line, row), "a List row written in place matches bench_list_row_text")
        row.deinit()
        var number = ui.text_mark()
        ui.write_int(i + 1)
        var num = bench.bench_list_row_number(i)
        check(written_is(&ui, number, num), "a List row number written in place matches bench_list_row_number")
        num.deinit()
        var end = ui.text_mark()
        var t = ui.text_written(line)
        check(t.spec.text.start == line && t.spec.text.end == end, "text_written takes the range written since the mark")
        i += 1
    }
    println("ui_write tests:", g_pass, "passed,", g_fail, "failed")
}
