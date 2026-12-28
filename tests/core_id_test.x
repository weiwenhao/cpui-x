import cpui.core as core

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    check(core.id_root() == core.id_root(), 'Id::ROOT')
    var a = core.id_with_u64(core.id_root(), 1)
    var b = core.id_with_u64(core.id_root(), 2)
    check(a != b && a != core.id_root(), 'Id::with distinct')
    var c = core.id_with_u64(a, 3)
    check(c != a, 'chained id')
    // usize/u32 adapters equal u64 words
    var d = core.id_with_usize(core.id_root(), 7)
    var e = core.id_with_u64(core.id_root(), 7)
    check(d == e, 'write_usize == write_u64')
    var f = core.id_with_u32(core.id_root(), 7)
    check(f == e, 'write_u32 == write_u64')
    // bytes: 8 LE bytes equal the corresponding u64
    [u8; 8] bytes = [1, 2, 3, 4, 5, 6, 7, 8]
    var g = core.id_with_bytes(core.id_root(), &bytes[0] as anyptr, 8)
    var h = core.id_with_u64(core.id_root(), 0x0807060504030201)
    check(g == h, 'write bytes LE == write_u64')
    println('core_id tests:', g_pass, 'passed,', g_fail, 'failed')
}
