import cpui.src.render as r

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var h = r.fx_hasher_new()
    check(h.finish() == 0, 'fresh FxHasher is 0')
    h.write_u64(42)
    var first = h.finish()
    check(first != 0, 'write_u64 mixes')
    var a = r.fx_hasher_new()
    a.write_u8(42)
    check(a.finish() == first, 'write_u8(42) equals write_u64(42)')
    var b = r.fx_hasher_new()
    [u8; 8] bytes = [1, 2, 3, 4, 5, 6, 7, 8]
    b.write(&bytes[0] as anyptr, 8)
    var c = r.fx_hasher_new()
    c.write_u64(0x0807060504030201)
    check(b.finish() == c.finish(), 'write 8 LE bytes equals write_u64')
    var d = r.fx_hasher_new()
    d.write_usize(9)
    var e = r.fx_hasher_new()
    e.write_u64(9)
    check(d.finish() == e.finish(), 'write_usize equals write_u64')
    println('cache tests:', g_pass, 'passed,', g_fail, 'failed')
}
