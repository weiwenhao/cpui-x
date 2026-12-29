#!target linux, darwin
mod core

import allocator as ac
import libc.dirent as dirent
import cpui.src.font.{font_catalog_find_path, font_catalog_t, font_str_join, font_weight_sibling_named}

// weight::sibling's directory listing: loads into `into` the font files of
// `dir` whose lowercase names start with `prefix` and that `known` does not
// hold, in directory order.
fn native_font_siblings(ptr<font_catalog_t> into, ptr<font_catalog_t> known, string dir, string prefix):void {
    var d = dirent.opendir(dir.to_cstr() as anyptr)
    if d == 0 { return }
    for true {
        ptr<dirent.dirent_t> entry = dirent.readdir(d)
        if entry == null { break }
        var n = 0
        // A name ends in a zero: within 256 bytes on Linux, 1024 on macOS.
        for n < 1024 && entry.name[n] != 0 {
            n += 1
        }
        if n > 0 {
            var name = string.alloc(&ac.heap, &entry.name[0] as anyptr, n)
            if font_weight_sibling_named(name, prefix) {
                var path = font_str_join(dir, name, '/')
                if font_catalog_find_path(*known, path) < 0 { native_font_catalog_load_file(into, path) } else { path.deinit() }
            }
            name.deinit()
        }
    }
    dirent.closedir(d)
}
