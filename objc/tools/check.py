#!/usr/bin/env python3
"""check.py: compares every generated method with what the Objective-C runtime of this Mac says that it takes and returns.

    python3 tools/check.py

The runtime knows nothing of the headers, so this finds what gen.py read wrongly. What this macOS does not have is only counted.
"""
import ctypes, glob, os, platform, re, sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
objc = ctypes.CDLL("/usr/lib/libobjc.A.dylib")
for f, r, a in (("objc_getClass", "p", "s"), ("sel_registerName", "p", "s"), ("class_getInstanceMethod", "p", "pp"), ("class_getClassMethod", "p", "pp"),
                ("method_getTypeEncoding", "s", "p")):
    kinds = {"p": ctypes.c_void_p, "s": ctypes.c_char_p}
    getattr(objc, f).restype, getattr(objc, f).argtypes = kinds[r], [kinds[x] for x in a]

# 64 bits are 64 bits: some classes are written with the other sign than their headers.
SCALARS = {"bool": "BcC", "i8": "c", "u8": "C", "i16": "s", "u16": "S", "i32": "i", "u32": "I", "i64": "qlQL", "int": "qlQL", "u64": "qlQL", "uint": "qlQL", "f32": "f",
           "f64": "d", "void": "v"}
STRUCTS = {"objc.rect_t": "CGRect", "objc.point_t": "CGPoint", "objc.size_t": "CGSize", "objc.range_t": "_NSRange"}
types = {}  # name with module: what it is in the end


def parts(encoding):
    """The types of an encoding, without the numbers between them."""
    out, i, s = [], 0, encoding
    while i < len(s):
        start = i
        while s[i] in "rnNoORVAj^":
            i += 1
        if s[i] in "{([":
            depth = 0
            while True:
                depth += (s[i] in "{([") - (s[i] in "})]")
                i += 1
                if not depth:
                    break
        elif s[i] == "@" and s[i + 1:i + 2] in ("?", '"'):
            i = s.index('"', i + 2) + 1 if s[i + 1] == '"' else i + 2
            if s[i:i + 1] == "<":
                i = s.index(">", i) + 1
        else:
            i += 1
        out.append(s[start:i].lstrip("rnNoORVAj"))
        while i < len(s) and s[i] in "0123456789+-":
            i += 1
    return out


def fits(name, encoded, module):
    if name in STRUCTS:
        return encoded.startswith("{" + STRUCTS[name] + "=")
    if name in SCALARS:
        return encoded in SCALARS[name]
    if name == "objc.sel_t":
        return encoded == ":"
    if name in ("anyptr", "libc.cstr") or name.startswith(("ptr<", "fn(")):
        return encoded[0] in "@^*#?["
    full = name if "." in name else f"{module}.{name}"
    base = types[full]
    if base == "struct":
        return encoded[0] == "{"
    return fits(base, encoded, module)


def split(s):
    out, depth, at = [], 0, 0
    for i, ch in enumerate(s):
        depth += (ch in "(<") - (ch in ")>")
        if ch == "," and not depth:
            out.append(s[at:i].strip())
            at = i + 1
    return out + [s[at:].strip()] if s.strip() else []


def main():
    text = {}
    for path in glob.glob(HERE + "/*/*.x"):
        module = os.path.basename(path)[:-2]
        if module == os.path.basename(os.path.dirname(path)) and "Written by tools/gen.py" in (s := open(path).read()):
            text[module] = s
            types.update({f"{module}.{n}": "struct" if t.startswith("struct") else t for n, t in re.findall(r"^pub type (\w+) = (.*)$", s, re.M)})
    classes = {}
    for module, s in text.items():
        library = re.search(r"^const LIBRARY = '(.*)'", s, re.M)[1]
        ctypes.CDLL(library)
        for n, name in re.findall(r"^pub fn (\w+)\.class\(\).*'(\w+)'\) \}$", s, re.M):
            classes[n] = name
    counted = {"right": 0, "not here": 0, "of a protocol": 0}
    wrong = []
    for module, s in text.items():
        for own, body in re.findall(r"^pub fn (\w+_t)\.\w+\(.*?\{(.*?)^\}", s, re.M | re.S):
            m = re.search(r"objc\.msg(\d+)<(.*?)>\((self|\w+)[ .].*?objc\.cached_sel\(&\w+, '([^']+)'\)", body)
            if not m:
                continue
            n, kinds, to, sel = int(m[1]), split(m[2]), m[3], m[4]
            if own not in classes:
                counted["of a protocol"] += 1
                continue
            cls = objc.objc_getClass(classes[own].encode())
            find = objc.class_getInstanceMethod if to == "self" else objc.class_getClassMethod
            method = cls and find(cls, objc.sel_registerName(sel.encode()))
            if not method:
                counted["not here"] += 1
                continue
            encoding = objc.method_getTypeEncoding(method).decode()
            real = parts(encoding)
            ok = len(real) == n + 3 and len(kinds) == n + 1 and all(fits(k, e, module) for k, e in zip(kinds, real[:1] + real[3:]))
            if ok:
                counted["right"] += 1
            else:
                wrong.append(f"{'-' if to == 'self' else '+'}[{classes[own]} {sel}] is {encoding}, written as {', '.join(kinds)}")
    print(f"macOS {platform.mac_ver()[0]}:", ", ".join(f"{v} {k}" for k, v in counted.items()) + f", {len(wrong)} wrong")
    for w in wrong[:int(os.environ.get("SHOW", 40))]:
        print(w)
    return bool(wrong)


if __name__ == "__main__":
    sys.exit(main())
