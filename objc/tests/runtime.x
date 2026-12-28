import objc
import libc
import allocator as ac

// The runtime by itself.

type counter_t = struct {
    int count
    f64 last
}

fn bump(anyptr self, objc.sel_t sel, int by, f64 at):int {
    var s = objc.state<counter_t>(self)
    s.count += by
    s.last = at
    return s.count
}

anyptr counter = null

fn is_equal(anyptr self, objc.sel_t sel, anyptr other):bool {
    var above = objc.above(self, counter)
    return other == null || objc.super1<bool, anyptr>(&above, sel, other)
}

fn text(string s):anyptr { return objc.msg1<anyptr, libc.cstr>(objc.class('NSString'), objc.sel('stringWithUTF8String:'), s.to_cstr()) }

fn each(anyptr list, fn(anyptr, uint, ptr<bool>):void f) {
    var b = objc.block3(f, f)
    objc.msg1<void, anyptr>(list, objc.sel('enumerateObjectsUsingBlock:'), &b as anyptr)
}

fn check(string what, bool right) {
    if !right {
        println('wrong:', what)
        libc.exit(1)
    }
}

fn main() {
    objc.load('/System/Library/Frameworks/Foundation.framework/Foundation')
    var pool = objc.pool_open()
    defer objc.pool_close(pool)

    var c = objc.new_class('ObjcTestCounter', objc.class('NSObject'))
    c.state<counter_t>()
    c.add('bump:at:', 'q@:qd', bump)
    c.method('isEqual:', is_equal)
    counter = c.done()
    var a = objc.msg0<anyptr>(counter, objc.sel('new'))
    var b = objc.msg0<anyptr>(counter, objc.sel('new'))
    var bump_at = objc.sel('bump:at:')
    check('a method of ours', objc.msg2<int, int, f64>(a, bump_at, 3, 0.25) == 3 && objc.msg2<int, int, f64>(a, bump_at, 4, 1.5) == 7)
    check('its state', objc.state<counter_t>(a).last == 1.5 && objc.state<counter_t>(b).count == 0)
    var equal = objc.sel('isEqual:')
    check('the method above', objc.msg1<bool, anyptr>(a, equal, a) && !objc.msg1<bool, anyptr>(a, equal, b) && objc.msg1<bool, anyptr>(a, equal, null))
    objc.release(a)
    objc.release(b)

    var r = objc.rect(1.0, 2.0, 30.5, 40.0)
    var v = objc.msg1<anyptr, objc.rect_t>(objc.class('NSValue'), objc.sel('valueWithRect:'), r)
    var back = objc.msg0<objc.rect_t>(v, objc.sel('rectValue'))
    check('a rect', back.origin.x == 1.0 && back.origin.y == 2.0 && back.size.width == 30.5 && back.size.height == 40.0)
    v = objc.msg1<anyptr, objc.range_t>(objc.class('NSValue'), objc.sel('valueWithRange:'), objc.range(5, 7))
    var g = objc.msg0<objc.range_t>(v, objc.sel('rangeValue'))
    check('a range', g.location == 5 && g.length == 7)

    var list = objc.msg1<anyptr, anyptr>(text('one two three four'), objc.sel('componentsSeparatedByString:'), text(' '))
    int seen = 0
    var p = &seen
    uint last = 2
    each(list, fn(anyptr o, uint i, ptr<bool> stop) {
        *p += objc.msg0<int>(o, objc.sel('length'))
        if i == last { *stop = true }
    })
    check('a block that stops', seen == 11)
}
