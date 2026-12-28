mod objc

import libc

// block.x: closures as Objective-C blocks. The generated methods make them by themselves; by hand:
//
//     var b = objc.block2(f, f)
//     objc.msg1<void, anyptr>(list, objc.sel('...'), &b as anyptr)
//
// The block lies on the stack with what the closure holds. Who keeps it copies it to the heap and frees it, as with one from
// clang. It is a plain copy: an object the closure holds has to be retained for as long as the block may be called.

type about_t = struct {
    u64 reserved
    u64 size
}

pub type block_t<T> = struct {
    anyptr isa
    i32 flags
    i32 reserved
    anyptr invoke
    ptr<about_t> about
    T f
}

const LARGEST = 1024

// One for every size, for a copy of a block may outlive all else.
[about_t; 129] abouts = []

#linkid _NSConcreteStackBlock
fn stack_block()

fn made<T>(T f, anyptr invoke):block_t<T> {
    var size = @sizeof(block_t<T>)
    if size > LARGEST { panic('a closure that holds more than 1 kB cannot be a block') }
    var about = &abouts[size / 8]
    about.size = size as u64
    return block_t<T>{isa: libc.to_cfn(stack_block as anyptr), flags: 0, reserved: 0, invoke: libc.to_cfn(invoke), about: about, f: f}
}

// `like` is the closure again; its type says what the block takes and returns.

pub fn block0<T, R>(T f, fn():R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own):R { return own.f() }
    return made(f, invoke as anyptr)
}

pub fn block1<T, R, A>(T f, fn(A):R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own, A a):R { return own.f(a) }
    return made(f, invoke as anyptr)
}

pub fn block2<T, R, A, B>(T f, fn(A, B):R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own, A a, B b):R { return own.f(a, b) }
    return made(f, invoke as anyptr)
}

pub fn block3<T, R, A, B, C>(T f, fn(A, B, C):R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own, A a, B b, C c):R { return own.f(a, b, c) }
    return made(f, invoke as anyptr)
}

pub fn block4<T, R, A, B, C, D>(T f, fn(A, B, C, D):R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own, A a, B b, C c, D d):R { return own.f(a, b, c, d) }
    return made(f, invoke as anyptr)
}

pub fn block5<T, R, A, B, C, D, E>(T f, fn(A, B, C, D, E):R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own, A a, B b, C c, D d, E e):R { return own.f(a, b, c, d, e) }
    return made(f, invoke as anyptr)
}

pub fn block6<T, R, A, B, C, D, E, F>(T f, fn(A, B, C, D, E, F):R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own, A a, B b, C c, D d, E e, F f):R { return own.f(a, b, c, d, e, f) }
    return made(f, invoke as anyptr)
}

pub fn block7<T, R, A, B, C, D, E, F, G>(T f, fn(A, B, C, D, E, F, G):R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own, A a, B b, C c, D d, E e, F f, G g):R { return own.f(a, b, c, d, e, f, g) }
    return made(f, invoke as anyptr)
}

pub fn block8<T, R, A, B, C, D, E, F, G, H>(T f, fn(A, B, C, D, E, F, G, H):R like):block_t<T> {
    var invoke = fn(ptr<block_t<T>> own, A a, B b, C c, D d, E e, F f, G g, H h):R { return own.f(a, b, c, d, e, f, g, h) }
    return made(f, invoke as anyptr)
}

// Calls a block that the system gave.

pub fn call0<R>(anyptr block):R {
    var f = ((block as u64 + 16) as anyptr) as fn(anyptr):R
    return f(block)
}

pub fn call1<R, A>(anyptr block, A a):R {
    var f = ((block as u64 + 16) as anyptr) as fn(anyptr, A):R
    return f(block, a)
}

pub fn call2<R, A, B>(anyptr block, A a, B b):R {
    var f = ((block as u64 + 16) as anyptr) as fn(anyptr, A, B):R
    return f(block, a, b)
}

pub fn call3<R, A, B, C>(anyptr block, A a, B b, C c):R {
    var f = ((block as u64 + 16) as anyptr) as fn(anyptr, A, B, C):R
    return f(block, a, b, c)
}

pub fn call4<R, A, B, C, D>(anyptr block, A a, B b, C c, D d):R {
    var f = ((block as u64 + 16) as anyptr) as fn(anyptr, A, B, C, D):R
    return f(block, a, b, c, d)
}
