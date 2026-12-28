mod objc

import libc

// objc.x: the Objective-C runtime. The classes and functions of macOS are in the modules beside it, objc.foundation, objc.app_kit
// and the rest; this is what they stand on, and what makes classes of one's own.
//
// An object is a pointer and nothing counts its references by itself. As everywhere in Cocoa: what comes from a method called
// alloc, new, copy or mutableCopy is yours to release; all else is only lent, until the pool that is open now is emptied.

pub type sel_t = anyptr

pub type point_t = struct {
    f64 x
    f64 y
}

pub type size_t = struct {
    f64 width
    f64 height
}

pub type rect_t = struct {
    point_t origin
    size_t size
}

pub type range_t = struct {
    uint location
    uint length
}

pub fn point(f64 x, f64 y):point_t { return point_t{x: x, y: y} }

pub fn size(f64 width, f64 height):size_t { return size_t{width: width, height: height} }

pub fn rect(f64 x, f64 y, f64 width, f64 height):rect_t { return rect_t{origin: point(x, y), size: size(width, height)} }

pub fn range(uint location, uint length):range_t { return range_t{location: location, length: length} }

// --- names ------------------------------------------------------------------------------------------------------------------

#linkid objc_getClass
fn get_class(libc.cstr name):anyptr

#linkid sel_registerName
fn register_name(libc.cstr name):sel_t

#linkid dlopen
fn dlopen(libc.cstr path, i32 mode):anyptr

#linkid dlsym
fn dlsym(anyptr library, libc.cstr name):anyptr

const LAZY = 1 // RTLD_LAZY

// A class by its name, null when there is none in what is loaded.
pub fn class(string name):anyptr { return get_class(name.to_cstr()) }

pub fn sel(string name):sel_t { return register_name(name.to_cstr()) }

// What the generated modules look their names up with. A framework is loaded when the first of its names is asked for, so that a
// program starts with no more than it uses. `library` is the path of its binary.

pub fn cached_sel(ptr<sel_t> cache, string name):sel_t {
    if *cache == null { *cache = sel(name) }
    return *cache
}

// null when this version of macOS has no such class. A message to it then does nothing and gives 0, as every message to null.
pub fn cached_class(ptr<anyptr> cache, string library, string name):anyptr {
    if *cache == null {
        *cache = class(name)
        if *cache == null {
            load(library)
            *cache = class(name)
        }
    }
    return *cache
}

// The address of a function or a constant of a framework, asked of that framework alone: with AppKit loaded there are hundreds of
// libraries, and to look through them all takes 10 to 50 us for a name.
pub fn cached_symbol(ptr<anyptr> cache, string library, string name):anyptr {
    if *cache == null {
        *cache = dlsym(load(library), name.to_cstr())
        if *cache == null {
            println('objc:', name, 'is not in', library)
            panic('this version of macOS lacks a function or constant that the program uses')
        }
    }
    return *cache
}

pub fn load(string library):anyptr {
    var loaded = dlopen(library.to_cstr(), LAZY)
    if loaded == null {
        println('objc: cannot load', library)
        panic('a framework is missing')
    }
    return loaded
}

// --- the life of objects ------------------------------------------------------------------------------------------------------

#linkid objc_retain
pub fn retain(anyptr object):anyptr

#linkid objc_release
pub fn release(anyptr object)

#linkid objc_autorelease
pub fn autorelease(anyptr object):anyptr

// What is lent lives until the pool that is open is closed. AppKit opens one for every event; a program's own loop, a thread and
// a tool without AppKit need theirs:
//
//     var pool = objc.pool_open()
//     defer objc.pool_close(pool)
#linkid objc_autoreleasePoolPush
pub fn pool_open():anyptr

#linkid objc_autoreleasePoolPop
pub fn pool_close(anyptr pool)

// --- classes of one's own -----------------------------------------------------------------------------------------------------

#linkid objc_allocateClassPair
fn allocate_class(anyptr above, libc.cstr name, u64 extra):anyptr

#linkid objc_registerClassPair
fn register_class(anyptr cls)

#linkid class_addMethod
fn add_method(anyptr cls, sel_t sel, anyptr code, libc.cstr types):bool

#linkid class_addProtocol
fn add_protocol(anyptr cls, anyptr protocol):bool

#linkid class_addIvar
fn add_ivar(anyptr cls, libc.cstr name, u64 size, u8 alignment, libc.cstr types):bool

#linkid class_getInstanceMethod
fn instance_method(anyptr cls, sel_t sel):anyptr

#linkid class_getInstanceVariable
fn instance_variable(anyptr cls, libc.cstr name):anyptr

#linkid class_getSuperclass
fn superclass(anyptr cls):anyptr

#linkid ivar_getOffset
fn ivar_offset(anyptr ivar):int

#linkid method_getTypeEncoding
fn method_types(anyptr method):libc.cstr

#linkid object_getClass
pub fn class_of(anyptr object):anyptr

// Makes the object one of another class, which has to be a subclass of its own that keeps no state.
#linkid object_setClass
pub fn set_class_of(anyptr object, anyptr cls):anyptr

#linkid objc_getProtocol
fn get_protocol(libc.cstr name):anyptr

type description_t = struct {
    sel_t name
    libc.cstr types
}

#linkid protocol_getMethodDescription
fn protocol_method(anyptr protocol, sel_t sel, bool required, bool instance):description_t

// A class that is being made:
//
//     var c = objc.new_class('Delegate', foundation.ns_object_t.class())
//     c.state<delegate_t>()
//     app_kit.ns_window_delegate_t.impl_window_should_close(c, should_close)
//     c.method('mouseDown:', mouse_down)
//     var delegate = objc.msg0<anyptr>(c.done(), objc.sel('new'))
//
// The functions take the object and the selector before what the method takes, and hold nothing: what an object has to remember is
// its state.
pub type new_class_t = struct {
    anyptr cls
    anyptr above
}

// `name` is known to the whole program, frameworks too, so give it a prefix of yours.
pub fn new_class(string name, anyptr above):new_class_t {
    var cls = allocate_class(above, name.to_cstr(), 0)
    if cls == null {
        println('objc: class', name)
        panic('the name of the class is taken, or the class above it is missing')
    }
    return new_class_t{cls: cls, above: above}
}

// To give a class that is there already the methods it does not have. It is in use, so there is no `done` for it.
pub fn open_class(anyptr cls):new_class_t { return new_class_t{cls: cls, above: superclass(cls)} }

// A method in the place of one that the class above has. What it takes and returns has to be the same, which nothing checks.
pub fn new_class_t.method<F>(self, string name, F code) {
    var s = sel(name)
    var method = instance_method(self.above, s)
    if method == null {
        println('objc: method', name)
        panic('the class above has no such method')
    }
    add_method(self.cls, s, libc.to_cfn(code as anyptr), method_types(method))
}

// A new method. `types` is what it takes and returns as `@encode` of clang writes it, with the object and selector: `v@:@` for an
// action.
pub fn new_class_t.add<F>(self, string name, string types, F code) {
    add_method(self.cls, sel(name), libc.to_cfn(code as anyptr), types.to_cstr())
}

// What a control calls when it is used, with itself.
pub fn new_class_t.action(self, string name, fn(anyptr, sel_t, anyptr):void code) {
    self.add(name, 'v@:@', code)
}

// A method of a protocol: what the generated `impl_…` functions call, which know its type. The class then has the protocol.
pub fn new_class_t.of_protocol(self, string protocol, string name, bool required, anyptr code) {
    var s = sel(name)
    var p = get_protocol(protocol.to_cstr())
    // The program has a protocol only if some code that is loaded uses it. The class is asked for the method, not for its types.
    var types = 'v@:'.to_cstr()
    if p != null {
        add_protocol(self.cls, p)
        var d = protocol_method(p, s, required, true)
        if d.types != null { types = d.types }
    }
    add_method(self.cls, s, libc.to_cfn(code), types)
}

const STATE = 'state'

// Room for a T in every object, all 0 at first.
pub fn new_class_t.state<T>(self) {
    // 16 bytes is what an object itself is aligned to.
    add_ivar(self.cls, STATE.to_cstr(), @sizeof(T) as u64, 4, '?'.to_cstr())
}

pub fn new_class_t.done(self):anyptr {
    register_class(self.cls)
    return self.cls
}

// The state of an object, whose class or one above it has a T.
pub fn state<T>(anyptr object):ptr<T> {
    var ivar = instance_variable(class_of(object), STATE.to_cstr())
    return ((object as int + ivar_offset(ivar)) as anyptr) as ptr<T>
}

pub type super_t = struct {
    anyptr object
    anyptr above
}

// To call the method that one of ours is in the place of: `cls` is the class that ours is in.
//
//     var above = objc.above(self, my_class)
//     objc.super1<void, anyptr>(&above, sel, event)
pub fn above(anyptr object, anyptr cls):super_t { return super_t{object: object, above: superclass(cls)} }
