import cpui.src.core
import cpui.src.testkit as tk
import libc

// What a window that rests keeps of its picture: drawn from the parts, it is the picture again.

u32 seed = 7

fn random(int most):int {
    seed = seed * 1103515245 + 12345
    return ((seed >> 8) as int) % most
}

type picture_t = struct {
    ptr<u32> pixels
    int width
    int height
    int stride
}

fn picture_t.at(*self, int x, int y):ptr<u32> { return (self.pixels as anyptr as int + (y * self.stride + x) * 4) as anyptr as ptr<u32> }

fn picture(int width, int height, u32 color):picture_t {
    var stride = (width + 15) / 16 * 16
    var p = picture_t{pixels: libc.calloc((stride * height) as u64, 4) as ptr<u32>, width: width, height: height, stride: stride}
    p.box(0, 0, width, height, color, 0)
    return p
}

// `kind` 0: one color; 1: every row another; 2: every pixel another.
fn picture_t.box(*self, int x, int y, int w, int h, u32 color, int kind) {
    for var j = y; j < y + h && j < self.height; j += 1 {
        for var i = x; i < x + w && i < self.width; i += 1 {
            var c = color
            if kind == 1 { c += j as u32 } else if kind == 2 { c = seed + random(1 << 20) as u32 }
            *self.at(i, j) = c
        }
    }
}

// Draws the parts from the sheet as the window server does and compares.
fn same(ptr<picture_t> p, bool opaque, string name):int {
    var sheet = core.rest_parts(p.pixels as anyptr, p.stride, p.width, p.height, opaque)
    defer sheet.deinit()
    if sheet.parts.len() == 0 { return 0 }
    var packed = picture(sheet.width as int, sheet.height as int, 0xdeadbeef)
    sheet.fill(packed.pixels as anyptr, packed.stride, p.pixels as anyptr, p.stride)
    var shown = picture(p.width, p.height, 0)
    for var i = 0; i < sheet.parts.len(); i += 1 {
        var part = sheet.parts[i]
        tk.check(part.sheet_x + part.sheet_w <= sheet.width && part.sheet_y + part.sheet_h <= sheet.height, name)
        var w = (part.area.x1 - part.area.x0) as int
        var h = (part.area.y1 - part.area.y0) as int
        for var y = 0; y < h; y += 1 {
            for var x = 0; x < w; x += 1 {
                *shown.at(part.area.x0 as int + x, part.area.y0 as int + y) = *packed.at(part.sheet_x as int + x * (part.sheet_w as int) / w, part.sheet_y as int + y * (part.sheet_h as int) / h)
            }
        }
    }
    var wrong = 0
    for var y = 0; y < p.height; y += 1 {
        for var x = 0; x < p.width; x += 1 {
            if *shown.at(x, y) != *p.at(x, y) { wrong += 1 }
        }
    }
    tk.check(wrong == 0, name)
    libc.free(packed.pixels as anyptr)
    libc.free(shown.pixels as anyptr)
    return sheet.width as int * (sheet.height as int)
}

fn main() {
    // A launcher: a line on top, rows with an icon, a name and a word at the end, one of them selected.
    var list = picture(1500, 950, 0)
    list.box(36, 30, 380, 40, 0, 2)
    for var i = 0; i < 10; i += 1 {
        if i == 1 { list.box(16, 140 + i * 76, 1468, 76, 0x20000000, 0) }
        list.box(36, 158 + i * 76, 42, 42, 0, 2)
        list.box(104, 166 + i * 76, 60 + i * 20, 26, 0, 2)
        list.box(1420, 166 + i * 76, 48, 24, 0, 2)
    }
    var kept = same(&list, false, 'a list')
    tk.check(kept > 0 && kept * 4 < 1500 * 950, 'a list keeps less than a quarter')
    // A window of its own color with a side bar and a row whose color changes from row to row.
    var window = picture(1601, 1203, 0xfff4f4f4)
    window.box(0, 0, 400, 1203, 0xffe0e0e8, 0)
    window.box(420, 100, 1181, 90, 0xff102030, 1)
    window.box(500, 700, 200, 33, 0, 2)
    kept = same(&window, true, 'a window')
    tk.check(kept > 0 && kept * 10 < 1601 * 1203, 'a window keeps less than a tenth')
    // Nothing to gain.
    var photo = picture(640, 480, 0)
    photo.box(0, 0, 640, 480, 0, 2)
    tk.check(same(&photo, true, 'a photo') == 0, 'a photo stays whole')
    // An empty one, one of a single row of cells, and any others.
    var empty = picture(300, 200, 0)
    tk.check(same(&empty, false, 'nothing') == 0, 'nothing has no parts')
    for var i = 0; i < 60; i += 1 {
        var opaque = random(2) == 1
        u32 ground = 0
        if opaque { ground = 0xff000000 + random(1 << 24) as u32 }
        var p = picture(20 + random(900), 8 + random(600), ground)
        var boxes = random(14)
        for var k = 0; k < boxes; k += 1 {
            p.box(random(p.width), random(p.height), 1 + random(p.width), 1 + random(80), 0xff000000 + random(1 << 24) as u32, random(3))
        }
        same(&p, opaque, 'boxes')
        libc.free(p.pixels as anyptr)
    }
    tk.report('resting picture')
}
