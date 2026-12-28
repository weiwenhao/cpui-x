mod core

import cpui.render as render

// weight::sibling's directory listing is not available here: siblings are
// looked for among the fonts already loaded.
fn native_font_siblings(ptr<render.font_catalog_t> into, ptr<render.font_catalog_t> known, string dir, string prefix):void {}
