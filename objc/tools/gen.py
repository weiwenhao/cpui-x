#!/usr/bin/env python3
"""gen.py: writes the modules of the frameworks from the headers of the macOS SDK.

    pip install clang        (the Python part of libclang; the library itself comes with Xcode's command line tools)
    python3 tools/gen.py [module…]

What a name becomes:
    NSWindow                                  ns_window_t, a pointer
    -[NSWindow setFrame:display:]             ns_window_t.set_frame_display(self, …)
    +[NSColor redColor]                       ns_color_t.red_color()
    NSWindowStyleMaskTitled                   NS_WINDOW_STYLE_MASK_TITLED
    NSPasteboardTypeString, a constant        ns_pasteboard_type_string()
    CGColorCreateSRGB, a function             cg_color_create_srgb(…)
What cannot be called from nax is left out: functions with `...`, inline ones, unions and bit fields by value, and what was
deprecated by macOS 11.
"""
import ctypes, os, re, subprocess, sys, textwrap
from clang import cindex
from clang.cindex import CursorKind as C, TypeKind as T, AvailabilityKind

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OLDEST = "11.0"
FRAMEWORKS = "/System/Library/Frameworks/"

# module, framework, header if not the usual one
MODULES = [
    ("core_foundation", "CoreFoundation", None),
    ("core_graphics", "CoreGraphics", None),
    ("core_text", "CoreText", None),
    ("image_io", "ImageIO", None),
    ("io_surface", "IOSurface", None),
    ("foundation", "Foundation", None),
    ("quartz_core", "QuartzCore", None),
    ("uniform_type_identifiers", "UniformTypeIdentifiers", None),
    ("app_kit", "AppKit", None),
    ("user_notifications", "UserNotifications", None),
    ("service_management", "ServiceManagement", None),
    ("quick_look_thumbnailing", "QuickLookThumbnailing", None),
]
MODULE_OF = {framework: module for module, framework, _ in MODULES}
PREFIX = re.compile(r"^(NS|CG|CF)(?=[A-Z_])|^(CT|CA|CI|UN|UT|SM|QL|OS)(?=[A-Z][a-z]|_)")  # NSURL, but not UT of UTF8String

KEYWORDS = set("""any anyptr as asm bool break catch chan const continue defer else enum errdef errdefer f32 f64 false float fn for go
goto i16 i32 i64 i8 if import in inst int interface is let macro map match mod new null ptr pub quote ref return select self set string
struct test throw true try tup type u16 u32 u64 u8 uint union var vec void objc""".split())

SCALARS = {T.VOID: "void", T.BOOL: "bool", T.CHAR_S: "i8", T.SCHAR: "i8", T.UCHAR: "u8", T.CHAR_U: "u8", T.SHORT: "i16", T.USHORT: "u16",
           T.INT: "i32", T.UINT: "u32", T.LONG: "i64", T.ULONG: "u64", T.LONGLONG: "i64", T.ULONGLONG: "u64", T.FLOAT: "f32",
           T.DOUBLE: "f64", T.WCHAR: "i32"}
TYPEDEFS = {"BOOL": "bool", "Boolean": "bool", "NSInteger": "int", "NSUInteger": "uint", "CFIndex": "int", "CGFloat": "f64", "SEL": "objc.sel_t",
            "Class": "anyptr", "id": "anyptr", "IMP": "anyptr", "CGRect": "objc.rect_t", "NSRect": "objc.rect_t", "CGPoint": "objc.point_t",
            "NSPoint": "objc.point_t", "CGSize": "objc.size_t", "NSSize": "objc.size_t", "NSRange": "objc.range_t", "_NSRange": "objc.range_t",
            "unichar": "u16", "CFTypeRef": "anyptr", "va_list": None, "__builtin_va_list": None}


def snake(name):
    name = PREFIX.sub(r"\g<0>_", name)
    name = re.sub(r"(\d)D(?=[A-Z_]|$)", r"\1d", name)  # Transform3DMake
    name = re.sub(r"([A-Z]{2,})s(?=[A-Z_]|$)", lambda m: m[1].capitalize() + "s", name)  # URLsForDirectory
    name = re.sub(r"([A-Z]+)([A-Z][a-z])", r"\1_\2", name)
    name = re.sub(r"([a-z\d])([A-Z])", r"\1_\2", name)
    return re.sub(r"_+", "_", name).lower().strip("_")


def safe(name):
    return name + "_" if name in KEYWORDS or not name[0].isalpha() and name[0] != "_" else name


def without_k(name):
    return name[1:] if len(name) > 1 and name[0] == "k" and name[1].isupper() else name


# --- what cindex does not wrap ------------------------------------------------------------------------------------------------

cindex.Config.set_library_file("/Library/Developer/CommandLineTools/usr/lib/libclang.dylib")
lib = cindex.conf.lib


class Version(ctypes.Structure):
    _fields_ = [("major", ctypes.c_int), ("minor", ctypes.c_int), ("patch", ctypes.c_int)]


class Text(ctypes.Structure):  # a CXString that is not freed when Python lets go of it
    _fields_ = [("data", ctypes.c_char_p), ("flags", ctypes.c_uint)]


class Availability(ctypes.Structure):
    _fields_ = [("platform", Text), ("introduced", Version), ("deprecated", Version), ("obsoleted", Version),
                ("unavailable", ctypes.c_int), ("message", Text)]


lib.clang_Cursor_getObjCPropertyAttributes.argtypes = [cindex.Cursor, ctypes.c_uint]
for f in ("clang_Cursor_getObjCPropertyGetterName", "clang_Cursor_getObjCPropertySetterName"):
    getattr(lib, f).argtypes = [cindex.Cursor]
    getattr(lib, f).restype = cindex._CXString
lib.clang_Cursor_isObjCOptional.argtypes = [cindex.Cursor]
lib.clang_Cursor_isVariadic.argtypes = [cindex.Cursor]
lib.clang_Cursor_isFunctionInlined.argtypes = [cindex.Cursor]
lib.clang_getCursorPlatformAvailability.argtypes = [cindex.Cursor, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p, ctypes.c_void_p,
                                                    ctypes.POINTER(Availability), ctypes.c_int]
lib.clang_Cursor_Evaluate.argtypes = [cindex.Cursor]
lib.clang_Cursor_Evaluate.restype = ctypes.c_void_p
for f, result in (("clang_EvalResult_getKind", ctypes.c_int), ("clang_EvalResult_getAsLongLong", ctypes.c_longlong),
                  ("clang_EvalResult_getAsDouble", ctypes.c_double)):
    getattr(lib, f).argtypes = [ctypes.c_void_p]
    getattr(lib, f).restype = result
READONLY, CLASS = 1, 0x1000


def getter(c):
    return cindex._CXString.from_result(lib.clang_Cursor_getObjCPropertyGetterName(c))


def setter(c):
    return cindex._CXString.from_result(lib.clang_Cursor_getObjCPropertySetterName(c))


# What a `static const` of a header holds, None if it is no number.
def value(c):
    result = lib.clang_Cursor_Evaluate(c)
    kind = lib.clang_EvalResult_getKind(result) if result else 0
    return {1: lib.clang_EvalResult_getAsLongLong, 2: lib.clang_EvalResult_getAsDouble}.get(kind, lambda _: None)(result)


def since(c):
    """The macOS a declaration came with, as a remark, when that is newer than the oldest one."""
    a = (Availability * 8)()
    n = lib.clang_getCursorPlatformAvailability(c, None, None, None, None, a, 8)
    for i in range(min(n, 8)):
        if a[i].platform.data == b"macos" and a[i].introduced.major > 11:
            v = a[i].introduced
            return f" // macOS {v.major}" + (f".{v.minor}" if v.minor > 0 else "")
    return ""


def usable(c):
    return c.availability == AvailabilityKind.AVAILABLE


def module_of(cursor):
    f = cursor.location.file
    if not f:
        return None
    m = re.findall(r"/(\w+)\.framework/", f.name)
    if m:
        return MODULE_OF.get(m[-1])
    return "foundation" if "/usr/include/objc/NSObject.h" in f.name else None


# --- types --------------------------------------------------------------------------------------------------------------------

class Skip(Exception):
    pass


class Module:
    def __init__(self, name, framework):
        self.name, self.framework = name, framework
        self.types, self.consts, self.functions = {}, {}, []
        self.imports, self.sels, self.classes, self.symbols = set(), {}, {}, {}
        self.names = set()
        self.extended = {}  # module: types of it that get methods here


modules = {}
methods = set()  # (type, name), over all modules: categories add to classes of other frameworks


def declare(module, name, line):
    m = modules[module]
    if name not in m.types:
        m.types[name] = line
    return name


def named(to, module, name):
    """`name` of `to` as it is written in `module`."""
    if to == module:
        return name
    modules[module].imports.add(to)
    return f"{to}.{name}"


def record(t, module):
    d = t.get_declaration()
    if d.kind != C.STRUCT_DECL:
        raise Skip("union")
    d = d.get_definition() or d
    home, name = module_of(d), d.spelling
    if name.startswith("struct "):
        name = name[7:]
    if name in TYPEDEFS:
        return TYPEDEFS[name]
    if not home or not name or "(" in name:
        raise Skip("struct " + name)
    n = snake(name) + "_t"
    if n not in modules[home].types:
        fields = [f for f in d.get_children() if f.kind == C.FIELD_DECL]
        if not fields:
            raise Skip("incomplete " + name)
        modules[home].types[n] = None  # one that holds a pointer to itself
        try:
            if any(f.is_bitfield() for f in fields):
                raise Skip("bit field")
            modules[home].types[n] = f"pub type {n} = struct {{\n" + "".join(f"    {field(f.type, home)} {safe(snake(f.spelling))}\n" for f in fields) + "}"
        except Skip:
            del modules[home].types[n]
            raise
    return named(home, module, n)


def field(t, module):
    c = t.get_canonical()
    if c.kind == T.CONSTANTARRAY:
        return f"[{field(c.element_type, module)}; {c.element_count}]"
    return of(t, module, inside=True)


def function(t, module):
    """The type of a block, as that of the closure it is made of."""
    p = t.get_pointee()
    p = p if p.kind in (T.FUNCTIONPROTO, T.FUNCTIONNOPROTO) else p.get_canonical()
    if p.kind == T.FUNCTIONNOPROTO:
        return "fn():" + of(p.get_result(), module, inside=True)
    if p.is_function_variadic():
        raise Skip("variadic block")
    a = [of(x, module, inside=True) for x in p.argument_types()]
    if len(a) > 8:
        raise Skip("block of many")
    return f"fn({', '.join(a)}):{of(p.get_result(), module, inside=True)}"


def of(t, module, inside=False, own=None):
    """The nax type of `t`. `inside` a block a block is a pointer. `own` is what instancetype stands for."""
    k = t.kind
    if k in (T.ELABORATED, T.ATTRIBUTED) or k == T.UNEXPOSED:
        n = t.get_named_type() if k == T.ELABORATED else (t.get_modified_type() if hasattr(t, "get_modified_type") else t)
        if n.kind != T.INVALID and n != t:
            return of(n, module, inside, own)
        c = t.get_canonical()
        if c.kind == k:
            raise Skip("unexposed " + t.spelling)
        return of(c, module, inside, own)
    if k == T.TYPEDEF:
        d = t.get_declaration()
        name = d.spelling
        if name == "instancetype":
            return own or "anyptr"
        if name in TYPEDEFS:
            if TYPEDEFS[name] is None:
                raise Skip(name)
            return TYPEDEFS[name]
        c = t.get_canonical()
        home = module_of(d)
        if c.kind == T.POINTER and home:
            p = c.get_pointee()
            opaque = p.kind == T.RECORD and p.get_declaration().get_definition() is None
            if opaque or (p.kind == T.VOID and name.endswith("Ref")):
                n = snake(name[:-3] if name.endswith("Ref") else name) + "_t"
                declare(home, n, f"pub type {n} = anyptr")
                return named(home, module, n)
        if c.kind == T.ENUM:
            return enum(c, module, name)
        if c.kind in SCALARS and home and c.kind != T.VOID and (name.startswith(("NS", "CG", "CT", "CA", "UN", "SM"))) and is_options(d):
            n = snake(name) + "_t"
            declare(home, n, f"pub type {n} = {of(d.underlying_typedef_type, home)}")
            return named(home, module, n)
        return of(d.underlying_typedef_type, module, inside, own)
    if k in SCALARS:
        return SCALARS[k]
    if k == T.ENUM:
        return enum(t, module, t.get_declaration().spelling)
    if k == T.RECORD:
        return record(t, module)
    if k in (T.OBJCID, T.OBJCCLASS):
        return "anyptr"
    if k == T.OBJCSEL:
        return "objc.sel_t"
    if k == T.OBJCOBJECTPOINTER:
        d = t.get_pointee().get_declaration()
        if d.kind in (C.OBJC_INTERFACE_DECL, C.OBJC_CLASS_REF) or d.kind.is_declaration():
            home = module_of(d)
            # NSObject says no more than id, and is what dispatch_queue_t and its like are.
            if home and d.spelling and d.spelling != "NSObject" and d.kind == C.OBJC_INTERFACE_DECL:
                return named(home, module, class_type(home, d.spelling))
        return "anyptr"
    if k == T.BLOCKPOINTER:
        return "anyptr" if inside else function(t, module)
    if k in (T.INCOMPLETEARRAY, T.CONSTANTARRAY, T.VARIABLEARRAY):
        return pointer(t.element_type, module)
    if k == T.POINTER:
        return pointer(t.get_pointee(), module)
    if k == getattr(T, "OBJCTYPEPARAM", None):
        return "anyptr"
    c = t.get_canonical()
    if c.kind != k:
        return of(c, module, inside, own)
    raise Skip(f"{k} {t.spelling}")


def pointer(p, module):
    c = p.get_canonical()
    if c.kind in (T.CHAR_S, T.SCHAR) and p.get_declaration().spelling not in ("BOOL", "SInt8", "int8_t"):
        return "libc.cstr"
    if c.kind in (T.VOID, T.FUNCTIONPROTO, T.FUNCTIONNOPROTO):
        return "anyptr"
    try:
        inner = of(p, module, inside=True)
    except Skip:
        return "anyptr"
    return "anyptr" if inner == "void" else f"ptr<{inner}>"


def is_options(d):
    """NS_TYPED_ENUM of numbers."""
    return False


def enum(t, module, name):
    d = t.get_declaration()
    d = d.get_definition() or d
    home = module_of(d)
    base = SCALARS.get(d.enum_type.get_canonical().kind, "i32")
    spelled = d.enum_type.spelling
    base = {"NSInteger": "int", "NSUInteger": "uint"}.get(spelled, base)
    if not home or not name or "(" in name:
        return base
    n = snake(name) + "_t"
    declare(home, n, f"pub type {n} = {base}")
    return named(home, module, n)


def class_type(home, name):
    n = snake(name) + "_t"
    declare(home, n, f"pub type {n} = anyptr")
    return n


# --- declarations ---------------------------------------------------------------------------------------------------------------

left_out = {}


def skip(what, why):
    left_out.setdefault(str(why).split(" ")[0], []).append(what)


def unique(key, name):
    """`name`, or with `_` until nothing else in `key` has it."""
    while (key, name) in methods:
        name += "_"
    methods.add((key, name))
    return name


def params(cursor, module):
    out, seen = [], {"self"}
    for i, a in enumerate(cursor.get_arguments()):
        n = safe(snake(a.spelling) if a.spelling else f"a{i}")
        while n in seen or n in modules or n == "libc":
            n += "_"
        seen.add(n)
        out.append((of(a.type, module), n))
    return out


def sends(m, result, arguments, target, sel):
    """The body of a method: closures become blocks, the rest goes as it is."""
    lines, types, values = [], [], []
    for t, n in arguments:
        if t.startswith("fn("):
            count = len(split(t[3:t.rindex("):")]))
            lines.append(f"    var {n}_block = objc.block{count}({n}, {n})\n")
            types.append("anyptr")
            values.append(f"&{n}_block as anyptr")
        else:
            types.append(t)
            values.append(n)
    if len(arguments) > 12:
        raise Skip("many arguments")
    s = m.sels.setdefault(sel, "s_" + re.sub(r"\W", "_", sel))
    call = f"objc.msg{len(arguments)}<{', '.join([result] + types)}>({', '.join([target, f'objc.cached_sel(&{s}, {quoted(sel)})'] + values)})"
    return "".join(lines) + f"    {'return ' if result != 'void' else ''}{call}\n"


def split(s):
    """The parts between commas that are in no brackets."""
    out, depth, at = [], 0, 0
    for i, ch in enumerate(s):
        depth += ch in "(<" and 1 or ch in ")>" and -1 or 0
        if ch == "," and depth == 0:
            out.append(s[at:i].strip())
            at = i + 1
    return out + [s[at:].strip()] if s.strip() else []


def quoted(s):
    return f"'{s}'"


def emit(m, home, type_name, sel, static, result_type, arguments, cursor, own_class):
    """A method of `type_name`, which is one of `home`, into module m."""
    own = named(home, m.name, type_name)
    result = of(result_type, m.name, own=own)
    if result.startswith("fn("):
        result = "anyptr"
    name = safe(snake(sel.rstrip(":").replace(":", "_")))
    if (own_key(home, type_name), name) in methods:
        # A class method of the same name as one of the object, or another framework's of the same name.
        if static and (own_key(home, type_name), name + "_class") not in methods:
            name += "_class"
        else:
            return
    target = f"{own}.class()" if static else "self as anyptr"
    if static and name == "class":
        return
    body = sends(m, result, arguments, target, sel)
    methods.add((own_key(home, type_name), name))
    ps = ", ".join((["self"] if not static else []) + [f"{t} {n}" for t, n in arguments])
    if home != m.name:
        m.extended.setdefault(home, set()).add(type_name)
    m.functions.append(f"pub fn {type_name}.{name}({ps}){':' + result if result != 'void' else ''} {{{since(cursor)}\n{body}}}\n")


def own_key(home, type_name):
    return f"{home}.{type_name}"


def implement(m, type_name, protocol, sel, result_type, arguments, cursor):
    """How a class of the program's own gets a method of a protocol."""
    result = of(result_type, m.name, inside=True)
    types = ["anyptr", "objc.sel_t"] + ["anyptr" if t.startswith("fn(") else t for t, _ in arguments]
    name = "impl_" + snake(sel.rstrip(":").replace(":", "_"))
    if (own_key(m.name, type_name), name) in methods:
        return
    methods.add((own_key(m.name, type_name), name))
    required = "false" if lib.clang_Cursor_isObjCOptional(cursor) else "true"
    m.functions.append(f"pub fn {type_name}.{name}(objc.new_class_t cls, fn({', '.join(types)}):{result} code) {{{since(cursor)}\n"
                       f"    cls.of_protocol({quoted(protocol)}, {quoted(sel)}, {required}, code as anyptr)\n}}\n")


def members(m, home, type_name, cursor, protocol=None):
    accessors = set()
    children = list(cursor.get_children())
    for c in children:
        if c.kind != C.OBJC_PROPERTY_DECL or not usable(c):
            continue
        attributes = lib.clang_Cursor_getObjCPropertyAttributes(c, 0)
        static = bool(attributes & CLASS)
        if static and protocol:
            continue
        get, put = getter(c), setter(c)
        accessors |= {get, put}
        try:
            emit(m, home, type_name, get, static, c.type, [], c, cursor)
            if protocol:
                implement(m, type_name, protocol, get, c.type, [], c)
        except Skip as e:
            skip(f"{cursor.spelling}.{get}", e)
        if attributes & READONLY:
            continue
        try:
            n = safe(snake(c.spelling))
            t = of(c.type, m.name)
            emit(m, home, type_name, put, static, void, [(t, n if n not in modules else n + "_")], c, cursor)
        except Skip as e:
            skip(f"{cursor.spelling}.{put}", e)
    for c in children:
        if c.kind not in (C.OBJC_INSTANCE_METHOD_DECL, C.OBJC_CLASS_METHOD_DECL) or not usable(c) or c.spelling in accessors:
            continue
        if lib.clang_Cursor_isVariadic(c):
            skip(f"{cursor.spelling} {c.spelling}", "variadic")
            continue
        if protocol and c.kind == C.OBJC_CLASS_METHOD_DECL:
            continue
        try:
            a = params(c, m.name)
            emit(m, home, type_name, c.spelling, c.kind == C.OBJC_CLASS_METHOD_DECL, c.result_type, a, c, cursor)
            if protocol and c.kind == C.OBJC_INSTANCE_METHOD_DECL:
                implement(m, type_name, protocol, c.spelling, c.result_type, a, c)
        except Skip as e:
            skip(f"{cursor.spelling} {c.spelling}", e)


void = None


def main():
    global void
    wanted = sys.argv[1:]
    sdk = subprocess.check_output(["xcrun", "--show-sdk-path"], text=True).strip()
    builtin = subprocess.check_output(["xcrun", "clang", "-print-resource-dir"], text=True).strip()
    source = "".join(f"#import <{f}/{h or f + '.h'}>\n" for _, f, h in MODULES) + "void nothing(void);\n"
    unit = cindex.Index.create().parse("all.m", ["-x", "objective-c", "-fblocks", "-fobjc-arc", "-target", "arm64-apple-macos" + OLDEST, "-isysroot", sdk,
                                                "-resource-dir", builtin], unsaved_files=[("all.m", source)],
                                       options=cindex.TranslationUnit.PARSE_SKIP_FUNCTION_BODIES)
    errors = [d for d in unit.diagnostics if d.severity >= 3]
    for d in errors[:10]:
        print(d, file=sys.stderr)
    for name, framework, _ in MODULES:
        modules[name] = Module(name, framework)
    top = [c for c in unit.cursor.get_children() if module_of(c)]
    void = next(c for c in unit.cursor.get_children() if c.spelling == "nothing").result_type

    # The classes first, so that their methods win over what protocols and categories say again.
    order = {C.OBJC_INTERFACE_DECL: 0, C.OBJC_CATEGORY_DECL: 1, C.OBJC_PROTOCOL_DECL: 2}
    seen = set()
    objects = [c for c in top if c.kind in order]
    for c in sorted(objects, key=lambda c: order[c.kind]):
        m = modules[module_of(c)]
        if not usable(c):
            continue
        if c.kind == C.OBJC_INTERFACE_DECL:
            if c.spelling in seen:
                continue
            seen.add(c.spelling)
            n = class_type(m.name, c.spelling)
            m.classes[c.spelling] = n
            key = own_key(m.name, n)
            methods.add((key, "class"))
            m.functions.append(f"// {c.spelling}" + (since(c).replace(" //", ",") or "") + f"\nanyptr c_{n} = null\n\n" +
                               f"pub fn {n}.class():anyptr {{ return objc.cached_class(&c_{n}, LIBRARY, {quoted(c.spelling)}) }}\n")
            refused = {x.spelling for x in c.get_children() if x.kind in (C.OBJC_INSTANCE_METHOD_DECL, C.OBJC_CLASS_METHOD_DECL)
                       and x.availability == AvailabilityKind.NOT_AVAILABLE}
            for sel, target in (("alloc", f"{n}.class()"), ("new", f"{n}.class()"), ("init", None)):
                if sel in refused or c.spelling == "NSProxy" and sel != "alloc":
                    continue
                name = safe(sel) if sel != "new" else "new"
                methods.add((key, name))
                s = m.sels.setdefault(sel, "s_" + sel)
                m.functions.append(f"pub fn {n}.{name}({'self' if not target else ''}):{n} {{\n    return objc.msg0<{n}>({target or 'self as anyptr'}, "
                                   f"objc.cached_sel(&{s}, {quoted(sel)}))\n}}\n")
            members(m, m.name, n, c)
        elif c.kind == C.OBJC_CATEGORY_DECL:
            ref = next((x for x in c.get_children() if x.kind == C.OBJC_CLASS_REF), None)
            if not ref or not module_of(ref.referenced):
                continue
            home = module_of(ref.referenced)
            members(m, home, class_type(home, ref.spelling), c)
        else:
            d = c.get_definition() or c
            if d.location != c.location or ("protocol", c.spelling) in seen:
                continue
            seen.add(("protocol", c.spelling))
            n = class_type(m.name, c.spelling)
            m.functions.append(f"// the protocol {c.spelling}" + (since(c).replace(" //", ",") or "") + "\n")
            members(m, m.name, n, c, protocol=c.spelling)

    for c in top:
        m = modules[module_of(c)]
        if c.kind == C.ENUM_DECL:
            for v in c.get_children():
                if v.kind == C.ENUM_CONSTANT_DECL and usable(v):
                    m.consts.setdefault(without_k(v.spelling), v.enum_value)
        elif c.kind == C.VAR_DECL and usable(c) and c.storage_class == cindex.StorageClass.STATIC:
            if value(c) is not None:
                m.consts.setdefault(without_k(c.spelling), value(c))
        elif c.kind == C.VAR_DECL and usable(c) and c.storage_class == cindex.StorageClass.EXTERN:
            try:
                t = of(c.type, m.name, inside=True)
                n = safe(snake(without_k(c.spelling)))
                if n in m.names or c.type.get_canonical().kind in (T.INCOMPLETEARRAY, T.CONSTANTARRAY):
                    continue
                m.names.add(n)
                m.functions.append(f"anyptr g_{c.spelling} = null\n\npub fn {n}():{t} {{{since(c)}\n"
                                   f"    return *(objc.cached_symbol(&g_{c.spelling}, LIBRARY, {quoted(c.spelling)}) as ptr<{t}>)\n}}\n")
            except Skip as e:
                skip(c.spelling, e)
        elif c.kind == C.FUNCTION_DECL and usable(c) and c.storage_class != cindex.StorageClass.STATIC:
            if lib.clang_Cursor_isFunctionInlined(c) or c.type.kind == T.FUNCTIONPROTO and c.type.is_function_variadic():
                skip(c.spelling, "variadic or inline")
                continue
            try:
                n = safe(snake(c.spelling))
                if n in m.names:
                    continue
                a = params(c, m.name)
                r = of(c.result_type, m.name, inside=True)
                made = "".join(f"    var {x}_block = objc.block{len(split(t[3:t.rindex('):')]))}({x}, {x})\n" for t, x in a if t.startswith("fn("))
                kinds = ", ".join("anyptr" if t.startswith("fn(") else t for t, _ in a)
                values = ", ".join(f"&{x}_block as anyptr" if t.startswith("fn(") else x for t, x in a)
                m.names.add(n)
                m.functions.append(f"anyptr g_{c.spelling} = null\n\npub fn {n}({', '.join(f'{t} {x}' for t, x in a)}){':' + r if r != 'void' else ''} {{{since(c)}\n"
                                   f"    objc.cached_symbol(&g_{c.spelling}, LIBRARY, {quoted(c.spelling)})\n    var call = (&g_{c.spelling} as anyptr) as fn({kinds}):{r}\n{made}"
                                   f"    {'return ' if r != 'void' else ''}call({values})\n}}\n")
            except Skip as e:
                skip(c.spelling, e)
        elif c.kind == C.TYPEDEF_DECL and usable(c):
            try:
                of(c.type, m.name)
            except Skip:
                pass

    for name, m in modules.items():
        if not wanted or name in wanted:
            write(m)
    if not wanted:
        write_runtime(sdk)
    for why, what in sorted(left_out.items(), key=lambda x: -len(x[1])):
        print(f"left out, {why}: {len(what)}, as {', '.join(what[:4])}")
    return bool(errors)


def write(m):
    folder = os.path.join(HERE, m.name)
    os.makedirs(folder, exist_ok=True)
    body = "\n".join(m.functions)
    head = [f"mod {m.name}\n", "import libc\n" if "libc." in body + "".join(x or "" for x in m.types.values()) else "", "import objc\n"]
    head += [f"import objc.{i}\n" for i in sorted(m.imports)]
    head += [f"import objc.{i}.{{{', '.join(sorted(t))}}}\n" for i, t in sorted(m.extended.items())]
    out = "".join(head) + f"\n// Written by tools/gen.py from the headers of {m.framework}. Do not edit.\n\n"
    out += f"const LIBRARY = '{FRAMEWORKS}{m.framework}.framework/{m.framework}'\n\n"
    out += "// --- types\n\n" + "\n".join(x for x in m.types.values() if x) + "\n\n"
    if m.consts:
        out += "// --- constants\n\n" + "\n".join(f"pub const {snake(k).upper()} = {v}" for k, v in dedupe(m.consts)) + "\n\n"
    if m.sels:
        out += "// --- selectors, once each was used\n\n" + "\n".join(f"objc.sel_t {s} = null" for s in m.sels.values()) + "\n\n"
    out += "// --- classes, protocols and functions\n\n" + body
    path = os.path.join(folder, m.name + ".x")
    with open(path, "w") as f:
        f.write(out)
    print(f"{m.name}: {len(m.classes)} classes, {len(m.functions)} methods and functions, {len(m.consts)} constants, {out.count(chr(10))} lines")


def write_runtime(sdk):
    """objc.tbd, what the linker has to know of libobjc. All of it is there: the linker takes this file for the library of that
    name, also for the Objective-C that a program brings itself."""
    with open(os.path.join(sdk, "usr/lib/libobjc.A.tbd")) as f:
        text = f.read()
    names = {}
    for part in re.split(r"\n  - targets:", text)[1:]:
        if "arm64e-macos" in part[:part.index("]")]:
            for key, value in re.findall(r"\n    ([a-z-]+): +\[([^]]*)\]", part):
                names.setdefault(key, set()).update(x.strip() for x in value.split(",") if "$ld$" not in x)
    out = "--- !tapi-tbd\n# Written by tools/gen.py. Do not edit.\ntbd-version:     4\ntargets:         [ arm64-macos ]\n"
    out += "install-name:    '/usr/lib/libobjc.A.dylib'\n" + re.search(r"current-version:.*\n", text)[0]
    out += "exports:\n  - targets:         [ arm64-macos ]\n"
    for key, value in names.items():
        out += textwrap.fill(", ".join(sorted(value)), 120, initial_indent=f"    {key + ':':<17}[ ", subsequent_indent=" " * 23,
                             break_long_words=False, break_on_hyphens=False) + " ]\n"
    with open(os.path.join(HERE, "objc.tbd"), "w") as f:
        f.write(out + "...\n")
    print("objc.tbd:", ", ".join(f"{len(v)} {k}" for k, v in names.items()))


def dedupe(consts):
    seen = set()
    for k, v in consts.items():
        n = snake(k)
        if n not in seen:
            seen.add(n)
            yield k, v


if __name__ == "__main__":
    sys.exit(main())
