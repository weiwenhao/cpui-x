#!target windows
mod render

// Mirrored memory: `size` bytes mapped twice in a row, so that byte i and byte i + size are the same memory. This
// target has none; the pixel buffer is then a plain heap block and a scroll moves pixels.
pub fn mirror_map(int size):anyptr { return null }
pub fn mirror_unmap(anyptr base, int size):void {}
pub fn mirror_page():int { return 0 }

// See mirror_map_darwin.x: here the memory stays.
const MIRROR_GIVES = false
pub fn mirror_give(anyptr base):bool { return false }
pub fn mirror_take(anyptr base):bool { return true }
