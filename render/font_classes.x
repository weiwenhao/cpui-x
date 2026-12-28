mod render

type font_class_t = struct {
    int start
    int records
    int count
    int width
    int limit
}

fn font_layout_uint(anyptr data, int limit, int offset, int width):int {
    if width == 3 { return font_sfnt_u24(data, limit, offset) }
    return font_sfnt_u16(data, limit, offset)
}

fn font_class_read(anyptr data, int limit, int offset):font_class_t {
    var format = font_sfnt_u16(data, limit, offset)
    if format < 1 || format > 4 { return font_class_t{} }
    var width = 2
    if format >= 3 { width = 3 }
    var cursor = offset + 2
    var start = -1
    var stride = 2 * width + 2
    if (format & 1) != 0 {
        start = font_layout_uint(data, limit, cursor, width)
        cursor += width
        stride = width
    }
    var count = font_layout_uint(data, limit, cursor, width)
    cursor += width
    if count < 0 || cursor + count * stride > limit { return font_class_t{} }
    return font_class_t{start: start, records: cursor, count: count, width: width, limit: limit}
}

fn font_class_t.get(*self, anyptr data, int glyph):int {
    if self.count == 0 || glyph < 0 || glyph > 0xffffff { return 0 }
    if self.start >= 0 {
        var index = glyph - self.start
        if index < 0 || index >= self.count { return 0 }
        return font_layout_uint(data, self.limit, self.records + index * self.width, self.width)
    }
    var low = 0
    var high = self.count
    for low < high {
        var middle = (low + high) / 2
        var record = self.records + middle * (2 * self.width + 2)
        if glyph > font_layout_uint(data, self.limit, record + self.width, self.width) {
            low = middle + 1
        } else if glyph < font_layout_uint(data, self.limit, record, self.width) {
            high = middle
        } else {
            return font_sfnt_u16(data, self.limit, record + 2 * self.width)
        }
    }
    return 0
}

pub fn font_sfnt_class_index(anyptr data, int limit, int offset, int glyph):int {
    if data == null || limit <= 0 { return 0 }
    var table = font_class_read(data, limit, offset)
    return table.get(data, glyph)
}

fn font_mapping_get(vec<u16> mapping, u16 glyph):int {
    if mapping.len() == 0 { return -1 }
    var key = glyph as int
    var entry = mapping[key & 255] as int
    if entry == 65535 || (entry >> 8) != (key >> 8) { return -1 }
    return entry & 255
}

fn font_mapping_set(vec<u16> mapping, u16 glyph, int value):void {
    if mapping.len() == 0 || value < 0 || value > 255 { return }
    var key = glyph as int
    mapping[key & 255] = ((key & 0xff00) | value) as u16
}

fn font_relative_class(anyptr data, int limit, int base, int field):font_class_t {
    var rel = font_sfnt_u16(data, limit, base + field)
    if rel <= 0 { return font_class_t{} }
    return font_class_read(data, limit, base + rel)
}
