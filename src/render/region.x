mod render

// Port of cpui-render/src/region.rs: damaged region of up to three IRects, or, for what a renderer draws again
// (region_fine), of more of them: changes that lie apart, as the numbers of a dashboard do, are not made one with all
// between them. Past three, those close to each other are, where drawing that costs less than one rectangle more.
pub const REGION_MAX = 3
pub const REGION_ROOM = 12
// Pixels that take as long to draw as going through what lies in one rectangle more.
const REGION_APART = 24576
// Those next to each other, as the letters of a row that changes one by one, are made one at once.
const REGION_NEAR = 4096

pub type region_t = struct {
    [irect_t; 12] rects
    int count
    bool fine
}

pub fn region_empty():region_t {
    return region_t{}
}

pub fn region_fine():region_t { return region_t{fine: true} }

fn region_area(irect_t r):int {
    return r.pixels()
}

// Whether `a` and `b`, neither empty, overlap, or abut along a full edge so their union is a rectangle.
fn region_joins(ptr<irect_t> a, ptr<irect_t> b):bool {
    if a.y0 > b.y1 || a.y1 < b.y0 || a.x0 > b.x1 || a.x1 < b.x0 { return false }
    if a.y0 == b.y1 || a.y1 == b.y0 { return a.x0 == b.x0 && a.x1 == b.x1 }
    if a.x0 == b.x1 || a.x1 == b.x0 { return a.y0 == b.y0 && a.y1 == b.y1 }
    return true
}

// How many pixels more a rectangle around `a` and `b` has than `a`.
fn region_grow(ptr<irect_t> a, ptr<irect_t> b):int {
    var x0 = a.x0
    if b.x0 < x0 { x0 = b.x0 }
    var y0 = a.y0
    if b.y0 < y0 { y0 = b.y0 }
    var x1 = a.x1
    if b.x1 > x1 { x1 = b.x1 }
    var y1 = a.y1
    if b.y1 > y1 { y1 = b.y1 }
    return ((x1 - x0) as int) * ((y1 - y0) as int) - ((a.x1 - a.x0) as int) * ((a.y1 - a.y0) as int)
}

// Whether one rectangle around `i` and `j`, with all others it then runs into, is no dearer than they are apart.
fn region_t.close(*self, int i, int j):bool {
    var around = self.rects[i].union_rect(self.rects[j])
    var apart = region_area(self.rects[i]) + region_area(self.rects[j])
    if region_area(around) - apart > REGION_APART { return false }
    var taken = (1 << i) | (1 << j)
    var k = 0
    for k < self.count {
        if (taken & (1 << k)) != 0 || !region_joins(&self.rects[k], &around) {
            k += 1
            continue
        }
        taken = taken | (1 << k)
        around = around.union_rect(self.rects[k])
        apart += region_area(self.rects[k])
        k = 0
    }
    return region_area(around) - apart <= REGION_APART
}

fn region_t.remove_at(*self, int i) {
    var k = i
    for k + 1 < self.count {
        self.rects[k] = self.rects[k + 1]
        k += 1
    }
    if self.count > 0 { self.count -= 1 }
}

pub fn region_t.add(*self, irect_t rect) {
    if rect.is_empty() { return }
    var merged = rect
    var i = 0
    for i < self.count {
        var r = &self.rects[i]
        if merged.y0 >= r.y0 && merged.y1 <= r.y1 && merged.x0 >= r.x0 && merged.x1 <= r.x1 { return }
        i += 1
    }
    if self.fine && self.count > 0 {
        var last = &self.rects[self.count - 1]
        if region_grow(last, &merged) - region_area(rect) <= REGION_NEAR {
            merged = last.union_rect(rect)
            self.count -= 1
        }
    }
    // Merge until disjoint, so no pixel is drawn twice, and until no two share a full edge:
    // touching rectangles cost a slot and a damage call each while their union costs one.
    for true {
        i = 0
        for i < self.count && !region_joins(&self.rects[i], &merged) { i += 1 }
        if i == self.count { break }
        merged = self.rects[i].union_rect(merged)
        self.remove_at(i)
    }
    var most = REGION_MAX
    if self.fine { most = REGION_ROOM }
    if self.count < most {
        self.rects[self.count] = merged
        self.count += 1
        return
    }
    var best = 0
    var best_grow = -1
    i = 0
    for i < self.count {
        var grow = region_grow(&self.rects[i], &merged)
        if best_grow < 0 || grow < best_grow { best_grow = grow; best = i }
        i += 1
    }
    var combined = self.rects[best].union_rect(merged)
    self.remove_at(best)
    self.add(combined)
}

// With more than Rust would have, makes one of those close to each other that `add` kept apart, as it met them early on.
fn region_t.simplify(*self) {
    var i = 0
    for i < self.count && self.count > REGION_MAX {
        var j = i + 1
        for j < self.count && !self.close(i, j) {
            j += 1
        }
        if j == self.count {
            i += 1
            continue
        }
        var merged = self.rects[i].union_rect(self.rects[j])
        self.remove_at(j)
        self.remove_at(i)
        self.add(merged)
        i = 0
    }
}

pub fn region_t.merge(*self, region_t other) {
    var i = 0
    for i < other.count {
        self.add(other.rects[i])
        i += 1
    }
}

pub fn region_t.area(self):int {
    var total = 0
    var i = 0
    for i < self.count {
        total += region_area(self.rects[i])
        i += 1
    }
    return total
}

pub fn region_t.rect_at(self, int i):irect_t {
    return self.rects[i]
}
