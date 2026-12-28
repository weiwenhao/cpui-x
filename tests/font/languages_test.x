#!target darwin

import allocator as ac
import libc
import objc.core_foundation as cf
import cpui.src.font.{system_languages, system_languages_in}
import cpui.src.testkit as tk

// The languages of the system's settings, read from their file.

// AppleLanguages: zh-Hant-TW, en-US; AppleLocale: en_US; Numbers: 0 to 19; NotTags: a, 3. Written by plistlib of Python.
[u8; 218] SETTINGS = [
    98, 112, 108, 105, 115, 116, 48, 48, 212, 1, 2, 3, 4, 5, 8, 9, 12, 94, 65, 112, 112, 108, 101, 76,
    97, 110, 103, 117, 97, 103, 101, 115, 91, 65, 112, 112, 108, 101, 76, 111, 99, 97, 108, 101, 87, 78, 111, 116,
    84, 97, 103, 115, 87, 78, 117, 109, 98, 101, 114, 115, 162, 6, 7, 90, 122, 104, 45, 72, 97, 110, 116, 45,
    84, 87, 85, 101, 110, 45, 85, 83, 85, 101, 110, 95, 85, 83, 162, 10, 11, 81, 97, 16, 3, 175, 16, 20,
    13, 14, 15, 11, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 16, 0, 16, 1,
    16, 2, 16, 4, 16, 5, 16, 6, 16, 7, 16, 8, 16, 9, 16, 10, 16, 11, 16, 12, 16, 13, 16, 14,
    16, 15, 16, 16, 16, 17, 16, 18, 16, 19, 8, 17, 32, 44, 52, 60, 63, 74, 80, 86, 89, 91, 93, 116,
    118, 120, 122, 124, 126, 128, 130, 132, 134, 136, 138, 140, 142, 144, 146, 148, 150, 152, 0, 0, 0, 0, 0, 0,
    1, 1, 0, 0, 0, 0, 0, 0, 0, 32, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
    0, 154,
]

fn test_settings() {
    var tags = system_languages_in(&SETTINGS[0] as anyptr, 218, 'AppleLanguages')
    tk.check(tags.len() == 2 && tags[0] == 'zh-Hant-TW' && tags[1] == 'en-US', 'the languages, best first')
    tk.check(system_languages_in(&SETTINGS[0] as anyptr, 218, 'AppleLocale').len() == 0, 'a text is no list')
    tk.check(system_languages_in(&SETTINGS[0] as anyptr, 218, 'NotTags').len() == 0, 'a list with a number is not of languages')
    tk.check(system_languages_in(&SETTINGS[0] as anyptr, 218, 'AppleColor').len() == 0, 'a setting that is not there')
}

// Cut short, or with any byte wrong, the file is read to an end.
fn test_broken() {
    var whole = 0
    for n in 0..218 {
        if system_languages_in(&SETTINGS[0] as anyptr, n, 'AppleLanguages').len() == 2 { whole += 1 }
    }
    for i in 0..218 {
        var was = SETTINGS[i]
        [int; 4] wrong = [0, 15, 127, 255]
        for k in 0..4 {
            SETTINGS[i] = wrong[k] as u8
            system_languages_in(&SETTINGS[0] as anyptr, 218, 'AppleLanguages')
        }
        SETTINGS[i] = was
    }
    tk.check(whole == 0, 'a file cut short has no languages')
}

// CoreFoundation names the same ones in the same order, unless this program has settings of its own.
fn test_system() {
    var ours = system_languages()
    var theirs = cf.cf_locale_copy_preferred_languages()
    var same = ours.len() == cf.cf_array_get_count(theirs) as int
    if same {
        for i in 0..ours.len() {
            [u8; 64] tag = []
            cf.cf_string_get_c_string(cf.cf_array_get_value_at_index(theirs, i) as cf.cf_string_t, &tag[0] as anyptr as libc.cstr, 64, cf.CF_STRING_ENCODING_UTF8)
            same = same && ours[i] == string.from_cstr(&ac.heap, &tag[0] as anyptr as libc.cstr)
        }
    }
    tk.check(same, 'the languages are those CoreFoundation names')
}

fn main() {
    test_settings()
    test_broken()
    test_system()
    tk.report('languages')
}
