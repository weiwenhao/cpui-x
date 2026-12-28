mod core

import allocator as ac
import libc
import cpui.src.font.{
    FONT_HAN_SIMPLIFIED, FONT_HAN_USER, FONT_PLATFORM_APPLE, FONT_PLATFORM_UNIX, FONT_PLATFORM_WINDOWS, FONT_SPEC_BYTES,
    FONT_SPEC_NAME, FONT_SPEC_PATH, FONT_SYSTEM_LISTED_FONTS, FONT_SYSTEM_MAX_STACKS, font_candidates_cjk_language,
    font_candidates_han_of, font_candidates_load, font_catalog_find_bytes, font_catalog_new, font_catalog_t,
    font_file_t, font_set_default, font_set_t, font_spec_resolve, font_spec_t, font_str_concat,
    font_system_load_catalog, font_system_loader_fn_t, font_system_set_loader, font_system_set_siblings,
    font_system_siblings_fn_t, font_system_t,
}

pub type native_font_resources_t = struct {
    font_catalog_t catalog
    font_system_t system
}

var native_font_resources_cached = native_font_resources_t{}
bool native_font_resources_ready = false
string native_font_resources_backend = ''

// Fonts::load's file loading (face.rs load): every face of the font file at `path`, once.
fn native_font_catalog_load_file(ptr<font_catalog_t> catalog, string path):void {
    catalog.load_file(path)
}

fn native_font_catalog_load_files(ptr<font_catalog_t> catalog, vec<font_file_t> files):void {
    var i = 0
    for i < files.len() {
        native_font_catalog_load_file(catalog, files[i].path)
        i += 1
    }
}

fn native_font_catalog_register(ptr<font_catalog_t> catalog, vec<font_spec_t> specs):void {
    var index = 0
    for index < specs.len() && index < FONT_SYSTEM_LISTED_FONTS {
        var spec = specs[index]
        if spec.kind == FONT_SPEC_PATH {
            native_font_catalog_load_file(catalog, spec.name)
        } else if spec.kind == FONT_SPEC_NAME {
            // FontSpec::resolve: the file of the font the system knows by that name.
            var file = font_spec_resolve(spec)
            if file.path.len() > 0 { native_font_catalog_load_file(catalog, file.path) }
        } else if spec.kind == FONT_SPEC_BYTES && spec.bytes != null && spec.bytes_len > 0 {
            if font_catalog_find_bytes(*catalog, spec.bytes, spec.bytes_len) < 0 {
                var number = ui_data_int_text(catalog.entries.len())
                var key = font_str_concat('embedded:', number)
                number.deinit()
                if catalog.add_bytes(key, spec.bytes, spec.bytes_len) < 0 { key.deinit() }
            }
        }
        index += 1
    }
}

// candidates.rs cjk_language: the first of LC_ALL, LC_CTYPE and LANG that is set and not empty. Not for Apple platforms,
// where a program that Finder starts has none of them.
fn native_font_locale():string {
    var names = vec<string>.alloc(&ac.heap, '', 0)
    names.push('LC_ALL')
    names.push('LC_CTYPE')
    names.push('LANG')
    var i = 0
    for i < names.len() {
        var raw = libc.getenv(names[i].to_cstr()) as anyptr
        if raw != (0 as anyptr) {
            var n = 0
            for (*((raw as int + n) as anyptr as ptr<u8>)) != 0 {
                n += 1
            }
            if n > 0 { return string.alloc(&ac.heap, raw, n) }
        }
        i += 1
    }
    return ''
}

fn native_font_resources_build(string backend, font_set_t fonts, font_catalog_t catalog):native_font_resources_t {
    var platform = FONT_PLATFORM_UNIX
    if backend == 'appkit-dynamic' { platform = FONT_PLATFORM_APPLE }
    if backend == 'win32-user32' { platform = FONT_PLATFORM_WINDOWS }
    var language = font_candidates_cjk_language(fonts.cjk_language.len() > 0, fonts.cjk_language, native_font_locale())
    var han = font_candidates_han_of(language)
    if platform == FONT_PLATFORM_APPLE { han = font_candidates_han_of(fonts.cjk_language) }
    if han < 0 {
        han = FONT_HAN_SIMPLIFIED
        if platform == FONT_PLATFORM_APPLE { han = FONT_HAN_USER }
    }
    var windows_dir = ''
    if platform == FONT_PLATFORM_WINDOWS { windows_dir = 'C:/Windows/Fonts' }
    var empty = vec<font_file_t>.alloc(&ac.heap, font_file_t{}, 0)
    var candidates = font_candidates_load(platform, han, language, false, windows_dir, empty, empty)
    native_font_catalog_load_files(&catalog, candidates.mono)
    native_font_catalog_load_files(&catalog, candidates.ui)
    native_font_catalog_load_files(&catalog, candidates.math)
    native_font_catalog_load_files(&catalog, candidates.mono_rest)
    native_font_catalog_load_files(&catalog, candidates.ui_rest)
    // The files of the fallbacks are opened by the first character that needs them (font_system_set_loader below).
    native_font_catalog_register(&catalog, fonts.ui)
    native_font_catalog_register(&catalog, fonts.mono)
    var stack_index = 0
    for stack_index < fonts.stacks.len() && stack_index < FONT_SYSTEM_MAX_STACKS {
        native_font_catalog_register(&catalog, fonts.stacks[stack_index].fonts)
        stack_index += 1
    }
    font_system_set_siblings(native_font_siblings as font_system_siblings_fn_t)
    // Face::open_at for the fonts opened on demand: italics and the fonts the system names.
    font_system_set_loader(native_font_catalog_load_file as font_system_loader_fn_t)
    var system = font_system_load_catalog(fonts, catalog, platform, han, language, false, windows_dir)
    return native_font_resources_t{catalog: catalog, system: system}
}

pub fn native_font_resources_load(string backend):native_font_resources_t {
    if native_font_resources_ready && native_font_resources_backend == backend { return native_font_resources_cached }
    native_font_resources_cached = native_font_resources_build(backend, font_set_default(), font_catalog_new())
    native_font_resources_backend = backend
    native_font_resources_ready = true
    return native_font_resources_cached
}

pub fn native_font_resources_load_set(string backend, font_set_t fonts):native_font_resources_t {
    var defaults = native_font_resources_load(backend)
    var catalog = font_catalog_new()
    var index = 0
    for index < defaults.catalog.entries.len() {
        catalog.entries.push(defaults.catalog.entries[index])
        index += 1
    }
    return native_font_resources_build(backend, fonts, catalog)
}
