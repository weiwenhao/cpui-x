mod render

// Port of cpui-render/src/text/shaper.rs::Settings (shaping plan key).
pub fn shaper_plan_entries():int { return 256 }
pub type shaper_settings_t = struct {
    u8 slot
    i16 optical
    int script
    bool rtl
    bool ligatures
    bool tabular
    bool kerning
    // The app's OpenType features (feature.rs FontFeature), applied after the settings' own so
    // they can turn one of those off or choose an alternate. Rust keys plans by an index into
    // Fonts::feature_sets and passes the features beside the settings; here the list itself is
    // part of the key.
    vec<font_feature_t> features
}

// feature.rs FontFeature: an OpenType feature to turn on or off, such as ss01, cv01 or zero.
// 0 turns it off, 1 on, higher values choose alternates.
pub type font_feature_t = struct {
    u32 tag
    u32 value
}

// FontFeature::new
pub fn font_feature_new(string tag, u32 value):font_feature_t {
    return font_feature_t{tag: font_sfnt_make_tag(tag), value: value}
}

// FontFeature::on
pub fn font_feature_on(string tag):font_feature_t { return font_feature_new(tag, 1 as u32) }

// FontFeature::off
pub fn font_feature_off(string tag):font_feature_t { return font_feature_new(tag, 0 as u32) }

pub fn font_features_equal(vec<font_feature_t> a, vec<font_feature_t> b):bool {
    var na = 0
    if (a as anyptr) != null { na = a.len() }
    var nb = 0
    if (b as anyptr) != null { nb = b.len() }
    if na != nb { return false }
    var i = 0
    for i < na {
        if a[i].tag != b[i].tag || a[i].value != b[i].value { return false }
        i += 1
    }
    return true
}
