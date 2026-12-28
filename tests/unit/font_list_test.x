#!target darwin

import allocator as ac
import cpui.src.font.{
    font_candidates_file_equal, font_family_t, font_file_first, font_find_family, font_installed, font_list_sorted,
    font_path_normalize, font_refresh_installed, font_spec_name, font_spec_resolve,
}

// cpui-render/src/text/font_list/tests.rs: installed family listing, lookup and name table
// reading. installed_fonts is font_installed, refresh_installed_fonts font_refresh_installed,
// find_family font_find_family, sorted font_list_sorted, normalize font_path_normalize and
// FontSpec::resolve / check font_spec_resolve / font_spec_t.check. Font files are not scanned: only
// macOS lists its families.
//
// Left out: installed_families_include_fontconfig_directories, which runs on Linux only (the
// list comes from fontconfig there).

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok {
        g_pass += 1
    } else {
        g_fail += 1
        println('FAIL:', name)
    }
}

fn family(string name):font_family_t {
    return font_family_t{name: name, aliases: vec<string>.alloc(&ac.heap, '', 0), file: font_file_first('a.ttf')}
}

fn families_are_sorted_and_deduplicated_ignoring_how_names_are_written() {
    var all = vec<font_family_t>.alloc(&ac.heap, font_family_t{}, 0)
    all.push(family('Zed'))
    all.push(family('apple'))
    all.push(family('Maple Mono'))
    all.push(family('MapleMono'))
    var names = font_list_sorted(all)
    check(names.len() == 3, 'three families are left')
    if names.len() == 3 {
        check(names[0].name == 'apple' && names[1].name == 'Maple Mono' && names[2].name == 'Zed', 'apple, Maple Mono, Zed')
    }
}

fn an_unknown_or_blank_name_finds_no_family() {
    [string; 3] names = ['', ' - _', 'cpui 不存在的字体 42']
    var i = 0
    for i < 3 {
        var found = font_find_family(names[i])
        check(!found[0], names[i])
        i += 1
    }
}

fn installed(string name):font_family_t {
    var fonts = font_installed()
    var i = 0
    for i < fonts.len() {
        if fonts[i].name == name { return fonts[i] }
        i += 1
    }
    check(false, name)
    return font_family_t{}
}

fn installed_families_tell_monospace_from_proportional() {
    var fonts = font_installed()
    check(installed('Menlo').monospaced, 'Menlo is monospaced')
    check(!installed('Helvetica').monospaced, 'Helvetica is proportional')
    check(installed('SF Mono').monospaced, 'SF Mono is monospaced')
    var hidden = false
    var i = 0
    for i < fonts.len() {
        if fonts[i].name.len() > 0 && fonts[i].name[0] == 46 { hidden = true }
        i += 1
    }
    check(!hidden, 'no reserved names starting with a dot')
}

fn a_family_name_written_without_spaces_still_resolves() {
    var want = font_spec_resolve(font_spec_name('Courier New'))
    [string; 3] names = ['CourierNew', 'couriernew', 'courier-new']
    var i = 0
    for i < 3 {
        var found = font_spec_resolve(font_spec_name(names[i]))
        check(found.path.len() > 0 && font_candidates_file_equal(found, want), names[i])
        var usable = font_spec_name(names[i]).check()
        check(usable[0], names[i])
        i += 1
    }
}

fn a_family_is_found_by_a_localized_name_or_its_postscript_name() {
    var aliases = vec<string>.alloc(&ac.heap, '', 0)
    aliases.push('微软雅黑')
    aliases.push('MicrosoftYaHei')
    var yahei = font_family_t{name: 'Microsoft YaHei', aliases: aliases, file: font_file_first('a.ttf')}
    [string; 4] names = ['Microsoft YaHei', 'microsoft yahei', '微软雅黑', 'Microsoft-YaHei']
    var i = 0
    for i < 4 {
        check(yahei.matches(font_path_normalize(names[i])), names[i])
        i += 1
    }
    check(!yahei.matches(font_path_normalize('微软雅黑 UI')), 'another family is not matched')
}

fn same_family(font_family_t a, font_family_t b):bool {
    if a.name != b.name || a.monospaced != b.monospaced || !font_candidates_file_equal(a.file, b.file) { return false }
    if a.aliases.len() != b.aliases.len() { return false }
    var i = 0
    for i < a.aliases.len() {
        if a.aliases[i] != b.aliases[i] { return false }
        i += 1
    }
    return true
}

fn refreshing_reads_the_same_families_again() {
    var before = font_installed()
    var after = font_refresh_installed()
    var same = before.len() == after.len()
    var i = 0
    for same && i < before.len() {
        same = same_family(before[i], after[i])
        i += 1
    }
    check(same, 'the same families are read again')
    var cached = font_installed()
    check(cached.len() > 0 && after.len() > 0 && (&cached[0] as anyptr) == (&after[0] as anyptr), 'the cache takes the refreshed list')
}

fn main() {
    families_are_sorted_and_deduplicated_ignoring_how_names_are_written()
    an_unknown_or_blank_name_finds_no_family()
    installed_families_tell_monospace_from_proportional()
    a_family_name_written_without_spaces_still_resolves()
    a_family_is_found_by_a_localized_name_or_its_postscript_name()
    refreshing_reads_the_same_families_again()
    println('u_font_list tests:', g_pass, 'passed,', g_fail, 'failed')
}
