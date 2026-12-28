#!target windows
mod core


import cpui.src.font.{font_catalog_t}

// weight::sibling's directory listing is not available here: siblings are
// looked for among the fonts already loaded.
fn native_font_siblings(ptr<font_catalog_t> into, ptr<font_catalog_t> known, string dir, string prefix):void {}
