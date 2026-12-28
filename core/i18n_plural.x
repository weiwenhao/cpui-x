mod core

import allocator as ac

// Generated exact CLDR cardinal plural rules (intl_pluralrules 7.0.2, CLDR 37, 212 locales).
// Do not hand-edit rule conditions; regenerate from the upstream table.

fn i18n_cldr_rule_0(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_1(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_2(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_3(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_4(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 3 && (i) <= 10)) {
        return 3 as int
    }
    if (((i) >= 11 && (i) <= 99)) {
        return 4 as int
    }
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    if (n == 0.0) {
        return 0 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_5(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 3 && (i) <= 10)) {
        return 3 as int
    }
    if (((i) >= 11 && (i) <= 99)) {
        return 4 as int
    }
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    if (n == 0.0) {
        return 0 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_6(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_7(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_8(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_9(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_10(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 2 && (i) <= 4) && !((i) >= 12 && (i) <= 14)) {
        return 3 as int
    }
    if (i % 10 == 0) || (((i) >= 5 && (i) <= 9)) || (((i) >= 11 && (i) <= 14)) {
        return 4 as int
    }
    if (i % 10 == 1 && i % 100 != 11) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_11(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_12(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_13(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_14(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_15(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_16(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_17(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_18(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if ((i % 10 == 9 || ((i) >= 3 && (i) <= 4)) && !((i) >= 10 && (i) <= 19) && !((i) >= 70 && (i) <= 79) && !((i) >= 90 && (i) <= 99)) {
        return 3 as int
    }
    if (n != 0.0 && i % 1000000 == 0) {
        return 4 as int
    }
    if (i % 10 == 1 && i % 100 != 11 && i % 100 != 71 && i % 100 != 91) {
        return 1 as int
    }
    if (i % 10 == 2 && i % 100 != 12 && i % 100 != 72 && i % 100 != 92) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_19(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_20(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 10) >= 2 && (i % 10) <= 4) && !((i % 100) >= 12 && (i % 100) <= 14)) || (((f % 10) >= 2 && (f % 10) <= 4) && !((f % 100) >= 12 && (f % 100) <= 14)) {
        return 3 as int
    }
    if (v == 0 && i % 10 == 1 && i % 100 != 11) || (f % 10 == 1 && f % 100 != 11) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_21(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_22(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_23(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && (i == 1 || i == 2 || i == 3)) || (v == 0 && i % 10 != 4 && i % 10 != 6 && i % 10 != 9) || (v != 0 && f % 10 != 4 && f % 10 != 6 && f % 10 != 9) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_24(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_25(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_26(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_27(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 2 && (i) <= 4) && v == 0) {
        return 3 as int
    }
    if (v != 0) {
        return 4 as int
    }
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_28(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 3.0) {
        return 3 as int
    }
    if (n == 6.0) {
        return 4 as int
    }
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    if (n == 0.0) {
        return 0 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_29(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) || (t != 0 && (i == 0 || i == 1)) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_30(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_31(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 100) >= 3 && (i % 100) <= 4)) || (((f % 100) >= 3 && (f % 100) <= 4)) {
        return 3 as int
    }
    if (v == 0 && i % 100 == 1) || (f % 100 == 1) {
        return 1 as int
    }
    if (v == 0 && i % 100 == 2) || (f % 100 == 2) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_32(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_33(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_34(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_35(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_36(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_37(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_38(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_39(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_40(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_41(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_42(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0 || i == 1) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_43(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_44(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && (i == 1 || i == 2 || i == 3)) || (v == 0 && i % 10 != 4 && i % 10 != 6 && i % 10 != 9) || (v != 0 && f % 10 != 4 && f % 10 != 6 && f % 10 != 9) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_45(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_46(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0 || i == 1) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_47(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_48(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_49(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 3 && (i) <= 6) && f == 0) {
        return 3 as int
    }
    if (((i) >= 7 && (i) <= 10) && f == 0) {
        return 4 as int
    }
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_50(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 3 && (i) <= 10) && f == 0 || ((i) >= 13 && (i) <= 19) && f == 0) {
        return 3 as int
    }
    if (n == 1.0 || n == 11.0) {
        return 1 as int
    }
    if (n == 2.0 || n == 12.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_51(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_52(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_53(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_54(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_55(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && (i % 100 == 0 || i % 100 == 20 || i % 100 == 40 || i % 100 == 60 || i % 100 == 80)) {
        return 3 as int
    }
    if (v != 0) {
        return 4 as int
    }
    if (v == 0 && i % 10 == 1) {
        return 1 as int
    }
    if (v == 0 && i % 10 == 2) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_56(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_57(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_58(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && !((i) >= 0 && (i) <= 10) && f == 0 && i % 10 == 0) {
        return 4 as int
    }
    if (i == 1 && v == 0) {
        return 1 as int
    }
    if (i == 2 && v == 0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_59(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_60(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 10) >= 2 && (i % 10) <= 4) && !((i % 100) >= 12 && (i % 100) <= 14)) || (((f % 10) >= 2 && (f % 10) <= 4) && !((f % 100) >= 12 && (f % 100) <= 14)) {
        return 3 as int
    }
    if (v == 0 && i % 10 == 1 && i % 100 != 11) || (f % 10 == 1 && f % 100 != 11) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_61(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 100) >= 3 && (i % 100) <= 4)) || (((f % 100) >= 3 && (f % 100) <= 4)) {
        return 3 as int
    }
    if (v == 0 && i % 100 == 1) || (f % 100 == 1) {
        return 1 as int
    }
    if (v == 0 && i % 100 == 2) || (f % 100 == 2) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_62(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_63(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0 || i == 1) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_64(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_65(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_66(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_67(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_68(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_69(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_70(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (t == 0 && i % 10 == 1 && i % 100 != 11) || (t != 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_71(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_72(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_73(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && !((i) >= 0 && (i) <= 10) && f == 0 && i % 10 == 0) {
        return 4 as int
    }
    if (i == 1 && v == 0) {
        return 1 as int
    }
    if (i == 2 && v == 0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_74(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_75(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_76(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_77(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_78(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_79(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_80(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_81(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_82(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0 || i == 1) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_83(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_84(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_85(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_86(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_87(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_88(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_89(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_90(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_91(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_92(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_93(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_94(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_95(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 0.0) {
        return 0 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_96(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_97(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i % 100 == 3 || i % 100 == 23 || i % 100 == 43 || i % 100 == 63 || i % 100 == 83) {
        return 3 as int
    }
    if (n != 1.0 && (i % 100 == 1 || i % 100 == 21 || i % 100 == 41 || i % 100 == 61 || i % 100 == 81)) {
        return 4 as int
    }
    if (n == 1.0) {
        return 1 as int
    }
    if (i % 100 == 2 || i % 100 == 22 || i % 100 == 42 || i % 100 == 62 || i % 100 == 82) || (i % 1000 == 0 && (i % 100000 == 40000 || i % 100000 == 60000 || i % 100000 == 80000 || ((i) >= 1000 && (i) <= 20000))) || (n != 0.0 && i % 1000000 == 100000) {
        return 2 as int
    }
    if (n == 0.0) {
        return 0 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_98(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_99(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if ((i == 0 || i == 1) && n != 0.0) {
        return 1 as int
    }
    if (n == 0.0) {
        return 0 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_100(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_101(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_102(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_103(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_104(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_105(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 2 && (i) <= 9) && !((i) >= 11 && (i) <= 19)) {
        return 3 as int
    }
    if (f != 0) {
        return 4 as int
    }
    if (i % 10 == 1 && !((i) >= 11 && (i) <= 19)) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_106(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i % 10 == 1 && i % 100 != 11) || (v == 2 && f % 10 == 1 && f % 100 != 11) || (v != 2 && f % 10 == 1) {
        return 1 as int
    }
    if (i % 10 == 0) || (((i) >= 11 && (i) <= 19)) || (v == 2 && ((f % 100) >= 11 && (f % 100) <= 19)) {
        return 0 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_107(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_108(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_109(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_110(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && i % 10 == 1 && i % 100 != 11) || (f % 10 == 1 && f % 100 != 11) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_111(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_112(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_113(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v != 0) || (n == 0.0) || (((i) >= 2 && (i) <= 19)) {
        return 3 as int
    }
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_114(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_115(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_116(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 0.0) || (((i) >= 2 && (i) <= 10)) {
        return 3 as int
    }
    if (((i) >= 11 && (i) <= 19)) {
        return 4 as int
    }
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_117(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_118(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_119(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_120(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_121(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_122(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_123(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_124(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_125(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_126(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_127(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_128(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_129(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_130(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_131(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_132(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_133(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_134(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_135(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_136(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_137(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_138(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_139(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 10) >= 2 && (i % 10) <= 4) && !((i % 100) >= 12 && (i % 100) <= 14)) {
        return 3 as int
    }
    if (v == 0 && i != 1 && ((i % 10) >= 0 && (i % 10) <= 1)) || (v == 0 && ((i % 10) >= 5 && (i % 10) <= 9)) || (v == 0 && ((i % 100) >= 12 && (i % 100) <= 14)) {
        return 4 as int
    }
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_140(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i % 10 == 1 && i % 100 != 11) || (v == 2 && f % 10 == 1 && f % 100 != 11) || (v != 2 && f % 10 == 1) {
        return 1 as int
    }
    if (i % 10 == 0) || (((i) >= 11 && (i) <= 19)) || (v == 2 && ((f % 100) >= 11 && (f % 100) <= 19)) {
        return 0 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_141(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_142(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1)) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_143(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_144(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_145(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v != 0) || (n == 0.0) || (((i) >= 2 && (i) <= 19)) {
        return 3 as int
    }
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_146(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_147(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 10) >= 2 && (i % 10) <= 4) && !((i % 100) >= 12 && (i % 100) <= 14)) {
        return 3 as int
    }
    if (v == 0 && i % 10 == 0) || (v == 0 && ((i % 10) >= 5 && (i % 10) <= 9)) || (v == 0 && ((i % 100) >= 11 && (i % 100) <= 14)) {
        return 4 as int
    }
    if (v == 0 && i % 10 == 1 && i % 100 != 11) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_148(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_149(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_150(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_151(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_152(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_153(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_154(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_155(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_156(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_157(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_158(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_159(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_160(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 10) >= 2 && (i % 10) <= 4) && !((i % 100) >= 12 && (i % 100) <= 14)) || (((f % 10) >= 2 && (f % 10) <= 4) && !((f % 100) >= 12 && (f % 100) <= 14)) {
        return 3 as int
    }
    if (v == 0 && i % 10 == 1 && i % 100 != 11) || (f % 10 == 1 && f % 100 != 11) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_161(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 2 && (i) <= 10) && f == 0) {
        return 3 as int
    }
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_162(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 0.0 || n == 1.0) || (i == 0 && f == 1) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_163(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 2 && (i) <= 4) && v == 0) {
        return 3 as int
    }
    if (v != 0) {
        return 4 as int
    }
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_164(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 100) >= 3 && (i % 100) <= 4)) || (v != 0) {
        return 3 as int
    }
    if (v == 0 && i % 100 == 1) {
        return 1 as int
    }
    if (v == 0 && i % 100 == 2) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_165(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_166(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_167(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_168(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_169(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    if (n == 2.0) {
        return 2 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_170(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_171(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_172(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_173(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 10) >= 2 && (i % 10) <= 4) && !((i % 100) >= 12 && (i % 100) <= 14)) || (((f % 10) >= 2 && (f % 10) <= 4) && !((f % 100) >= 12 && (f % 100) <= 14)) {
        return 3 as int
    }
    if (v == 0 && i % 10 == 1 && i % 100 != 11) || (f % 10 == 1 && f % 100 != 11) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_174(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_175(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_176(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_177(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_178(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_179(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_180(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_181(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_182(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_183(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_184(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_185(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_186(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_187(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_188(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && (i == 1 || i == 2 || i == 3)) || (v == 0 && i % 10 != 4 && i % 10 != 6 && i % 10 != 9) || (v != 0 && f % 10 != 4 && f % 10 != 6 && f % 10 != 9) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_189(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_190(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_191(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_192(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_193(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) || (((i) >= 11 && (i) <= 99) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_194(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_195(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (v == 0 && ((i % 10) >= 2 && (i % 10) <= 4) && !((i % 100) >= 12 && (i % 100) <= 14)) {
        return 3 as int
    }
    if (v == 0 && i % 10 == 0) || (v == 0 && ((i % 10) >= 5 && (i % 10) <= 9)) || (v == 0 && ((i % 100) >= 11 && (i % 100) <= 14)) {
        return 4 as int
    }
    if (v == 0 && i % 10 == 1 && i % 100 != 11) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_196(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_197(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_198(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_199(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_200(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_201(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_202(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (((i) >= 0 && (i) <= 1) && f == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_203(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_204(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_205(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_206(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_207(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 1 && v == 0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule_208(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_209(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_210(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    return 5 as int
}

fn i18n_cldr_rule_211(f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if (i == 0) || (n == 1.0) {
        return 1 as int
    }
    return 5 as int
}

fn i18n_cldr_rule(string tag, f64 n, i64 i, i64 v, i64 f, i64 t):int {
    if tag == 'af' { return i18n_cldr_rule_0(n, i, v, f, t) }
    if tag == 'ak' { return i18n_cldr_rule_1(n, i, v, f, t) }
    if tag == 'am' { return i18n_cldr_rule_2(n, i, v, f, t) }
    if tag == 'an' { return i18n_cldr_rule_3(n, i, v, f, t) }
    if tag == 'ar' { return i18n_cldr_rule_4(n, i, v, f, t) }
    if tag == 'ars' { return i18n_cldr_rule_5(n, i, v, f, t) }
    if tag == 'as' { return i18n_cldr_rule_6(n, i, v, f, t) }
    if tag == 'asa' { return i18n_cldr_rule_7(n, i, v, f, t) }
    if tag == 'ast' { return i18n_cldr_rule_8(n, i, v, f, t) }
    if tag == 'az' { return i18n_cldr_rule_9(n, i, v, f, t) }
    if tag == 'be' { return i18n_cldr_rule_10(n, i, v, f, t) }
    if tag == 'bem' { return i18n_cldr_rule_11(n, i, v, f, t) }
    if tag == 'bez' { return i18n_cldr_rule_12(n, i, v, f, t) }
    if tag == 'bg' { return i18n_cldr_rule_13(n, i, v, f, t) }
    if tag == 'bho' { return i18n_cldr_rule_14(n, i, v, f, t) }
    if tag == 'bm' { return i18n_cldr_rule_15(n, i, v, f, t) }
    if tag == 'bn' { return i18n_cldr_rule_16(n, i, v, f, t) }
    if tag == 'bo' { return i18n_cldr_rule_17(n, i, v, f, t) }
    if tag == 'br' { return i18n_cldr_rule_18(n, i, v, f, t) }
    if tag == 'brx' { return i18n_cldr_rule_19(n, i, v, f, t) }
    if tag == 'bs' { return i18n_cldr_rule_20(n, i, v, f, t) }
    if tag == 'ca' { return i18n_cldr_rule_21(n, i, v, f, t) }
    if tag == 'ce' { return i18n_cldr_rule_22(n, i, v, f, t) }
    if tag == 'ceb' { return i18n_cldr_rule_23(n, i, v, f, t) }
    if tag == 'cgg' { return i18n_cldr_rule_24(n, i, v, f, t) }
    if tag == 'chr' { return i18n_cldr_rule_25(n, i, v, f, t) }
    if tag == 'ckb' { return i18n_cldr_rule_26(n, i, v, f, t) }
    if tag == 'cs' { return i18n_cldr_rule_27(n, i, v, f, t) }
    if tag == 'cy' { return i18n_cldr_rule_28(n, i, v, f, t) }
    if tag == 'da' { return i18n_cldr_rule_29(n, i, v, f, t) }
    if tag == 'de' { return i18n_cldr_rule_30(n, i, v, f, t) }
    if tag == 'dsb' { return i18n_cldr_rule_31(n, i, v, f, t) }
    if tag == 'dv' { return i18n_cldr_rule_32(n, i, v, f, t) }
    if tag == 'dz' { return i18n_cldr_rule_33(n, i, v, f, t) }
    if tag == 'ee' { return i18n_cldr_rule_34(n, i, v, f, t) }
    if tag == 'el' { return i18n_cldr_rule_35(n, i, v, f, t) }
    if tag == 'en' { return i18n_cldr_rule_36(n, i, v, f, t) }
    if tag == 'eo' { return i18n_cldr_rule_37(n, i, v, f, t) }
    if tag == 'es' { return i18n_cldr_rule_38(n, i, v, f, t) }
    if tag == 'et' { return i18n_cldr_rule_39(n, i, v, f, t) }
    if tag == 'eu' { return i18n_cldr_rule_40(n, i, v, f, t) }
    if tag == 'fa' { return i18n_cldr_rule_41(n, i, v, f, t) }
    if tag == 'ff' { return i18n_cldr_rule_42(n, i, v, f, t) }
    if tag == 'fi' { return i18n_cldr_rule_43(n, i, v, f, t) }
    if tag == 'fil' { return i18n_cldr_rule_44(n, i, v, f, t) }
    if tag == 'fo' { return i18n_cldr_rule_45(n, i, v, f, t) }
    if tag == 'fr' { return i18n_cldr_rule_46(n, i, v, f, t) }
    if tag == 'fur' { return i18n_cldr_rule_47(n, i, v, f, t) }
    if tag == 'fy' { return i18n_cldr_rule_48(n, i, v, f, t) }
    if tag == 'ga' { return i18n_cldr_rule_49(n, i, v, f, t) }
    if tag == 'gd' { return i18n_cldr_rule_50(n, i, v, f, t) }
    if tag == 'gl' { return i18n_cldr_rule_51(n, i, v, f, t) }
    if tag == 'gsw' { return i18n_cldr_rule_52(n, i, v, f, t) }
    if tag == 'gu' { return i18n_cldr_rule_53(n, i, v, f, t) }
    if tag == 'guw' { return i18n_cldr_rule_54(n, i, v, f, t) }
    if tag == 'gv' { return i18n_cldr_rule_55(n, i, v, f, t) }
    if tag == 'ha' { return i18n_cldr_rule_56(n, i, v, f, t) }
    if tag == 'haw' { return i18n_cldr_rule_57(n, i, v, f, t) }
    if tag == 'he' { return i18n_cldr_rule_58(n, i, v, f, t) }
    if tag == 'hi' { return i18n_cldr_rule_59(n, i, v, f, t) }
    if tag == 'hr' { return i18n_cldr_rule_60(n, i, v, f, t) }
    if tag == 'hsb' { return i18n_cldr_rule_61(n, i, v, f, t) }
    if tag == 'hu' { return i18n_cldr_rule_62(n, i, v, f, t) }
    if tag == 'hy' { return i18n_cldr_rule_63(n, i, v, f, t) }
    if tag == 'ia' { return i18n_cldr_rule_64(n, i, v, f, t) }
    if tag == 'id' { return i18n_cldr_rule_65(n, i, v, f, t) }
    if tag == 'ig' { return i18n_cldr_rule_66(n, i, v, f, t) }
    if tag == 'ii' { return i18n_cldr_rule_67(n, i, v, f, t) }
    if tag == 'in' { return i18n_cldr_rule_68(n, i, v, f, t) }
    if tag == 'io' { return i18n_cldr_rule_69(n, i, v, f, t) }
    if tag == 'is' { return i18n_cldr_rule_70(n, i, v, f, t) }
    if tag == 'it' { return i18n_cldr_rule_71(n, i, v, f, t) }
    if tag == 'iu' { return i18n_cldr_rule_72(n, i, v, f, t) }
    if tag == 'iw' { return i18n_cldr_rule_73(n, i, v, f, t) }
    if tag == 'ja' { return i18n_cldr_rule_74(n, i, v, f, t) }
    if tag == 'jbo' { return i18n_cldr_rule_75(n, i, v, f, t) }
    if tag == 'jgo' { return i18n_cldr_rule_76(n, i, v, f, t) }
    if tag == 'ji' { return i18n_cldr_rule_77(n, i, v, f, t) }
    if tag == 'jmc' { return i18n_cldr_rule_78(n, i, v, f, t) }
    if tag == 'jv' { return i18n_cldr_rule_79(n, i, v, f, t) }
    if tag == 'jw' { return i18n_cldr_rule_80(n, i, v, f, t) }
    if tag == 'ka' { return i18n_cldr_rule_81(n, i, v, f, t) }
    if tag == 'kab' { return i18n_cldr_rule_82(n, i, v, f, t) }
    if tag == 'kaj' { return i18n_cldr_rule_83(n, i, v, f, t) }
    if tag == 'kcg' { return i18n_cldr_rule_84(n, i, v, f, t) }
    if tag == 'kde' { return i18n_cldr_rule_85(n, i, v, f, t) }
    if tag == 'kea' { return i18n_cldr_rule_86(n, i, v, f, t) }
    if tag == 'kk' { return i18n_cldr_rule_87(n, i, v, f, t) }
    if tag == 'kkj' { return i18n_cldr_rule_88(n, i, v, f, t) }
    if tag == 'kl' { return i18n_cldr_rule_89(n, i, v, f, t) }
    if tag == 'km' { return i18n_cldr_rule_90(n, i, v, f, t) }
    if tag == 'kn' { return i18n_cldr_rule_91(n, i, v, f, t) }
    if tag == 'ko' { return i18n_cldr_rule_92(n, i, v, f, t) }
    if tag == 'ks' { return i18n_cldr_rule_93(n, i, v, f, t) }
    if tag == 'ksb' { return i18n_cldr_rule_94(n, i, v, f, t) }
    if tag == 'ksh' { return i18n_cldr_rule_95(n, i, v, f, t) }
    if tag == 'ku' { return i18n_cldr_rule_96(n, i, v, f, t) }
    if tag == 'kw' { return i18n_cldr_rule_97(n, i, v, f, t) }
    if tag == 'ky' { return i18n_cldr_rule_98(n, i, v, f, t) }
    if tag == 'lag' { return i18n_cldr_rule_99(n, i, v, f, t) }
    if tag == 'lb' { return i18n_cldr_rule_100(n, i, v, f, t) }
    if tag == 'lg' { return i18n_cldr_rule_101(n, i, v, f, t) }
    if tag == 'lkt' { return i18n_cldr_rule_102(n, i, v, f, t) }
    if tag == 'ln' { return i18n_cldr_rule_103(n, i, v, f, t) }
    if tag == 'lo' { return i18n_cldr_rule_104(n, i, v, f, t) }
    if tag == 'lt' { return i18n_cldr_rule_105(n, i, v, f, t) }
    if tag == 'lv' { return i18n_cldr_rule_106(n, i, v, f, t) }
    if tag == 'mas' { return i18n_cldr_rule_107(n, i, v, f, t) }
    if tag == 'mg' { return i18n_cldr_rule_108(n, i, v, f, t) }
    if tag == 'mgo' { return i18n_cldr_rule_109(n, i, v, f, t) }
    if tag == 'mk' { return i18n_cldr_rule_110(n, i, v, f, t) }
    if tag == 'ml' { return i18n_cldr_rule_111(n, i, v, f, t) }
    if tag == 'mn' { return i18n_cldr_rule_112(n, i, v, f, t) }
    if tag == 'mo' { return i18n_cldr_rule_113(n, i, v, f, t) }
    if tag == 'mr' { return i18n_cldr_rule_114(n, i, v, f, t) }
    if tag == 'ms' { return i18n_cldr_rule_115(n, i, v, f, t) }
    if tag == 'mt' { return i18n_cldr_rule_116(n, i, v, f, t) }
    if tag == 'my' { return i18n_cldr_rule_117(n, i, v, f, t) }
    if tag == 'nah' { return i18n_cldr_rule_118(n, i, v, f, t) }
    if tag == 'naq' { return i18n_cldr_rule_119(n, i, v, f, t) }
    if tag == 'nb' { return i18n_cldr_rule_120(n, i, v, f, t) }
    if tag == 'nd' { return i18n_cldr_rule_121(n, i, v, f, t) }
    if tag == 'ne' { return i18n_cldr_rule_122(n, i, v, f, t) }
    if tag == 'nl' { return i18n_cldr_rule_123(n, i, v, f, t) }
    if tag == 'nn' { return i18n_cldr_rule_124(n, i, v, f, t) }
    if tag == 'nnh' { return i18n_cldr_rule_125(n, i, v, f, t) }
    if tag == 'no' { return i18n_cldr_rule_126(n, i, v, f, t) }
    if tag == 'nqo' { return i18n_cldr_rule_127(n, i, v, f, t) }
    if tag == 'nr' { return i18n_cldr_rule_128(n, i, v, f, t) }
    if tag == 'nso' { return i18n_cldr_rule_129(n, i, v, f, t) }
    if tag == 'ny' { return i18n_cldr_rule_130(n, i, v, f, t) }
    if tag == 'nyn' { return i18n_cldr_rule_131(n, i, v, f, t) }
    if tag == 'om' { return i18n_cldr_rule_132(n, i, v, f, t) }
    if tag == 'or' { return i18n_cldr_rule_133(n, i, v, f, t) }
    if tag == 'os' { return i18n_cldr_rule_134(n, i, v, f, t) }
    if tag == 'osa' { return i18n_cldr_rule_135(n, i, v, f, t) }
    if tag == 'pa' { return i18n_cldr_rule_136(n, i, v, f, t) }
    if tag == 'pap' { return i18n_cldr_rule_137(n, i, v, f, t) }
    if tag == 'pcm' { return i18n_cldr_rule_138(n, i, v, f, t) }
    if tag == 'pl' { return i18n_cldr_rule_139(n, i, v, f, t) }
    if tag == 'prg' { return i18n_cldr_rule_140(n, i, v, f, t) }
    if tag == 'ps' { return i18n_cldr_rule_141(n, i, v, f, t) }
    if tag == 'pt' { return i18n_cldr_rule_142(n, i, v, f, t) }
    if tag == 'pt-pt' { return i18n_cldr_rule_143(n, i, v, f, t) }
    if tag == 'rm' { return i18n_cldr_rule_144(n, i, v, f, t) }
    if tag == 'ro' { return i18n_cldr_rule_145(n, i, v, f, t) }
    if tag == 'rof' { return i18n_cldr_rule_146(n, i, v, f, t) }
    if tag == 'ru' { return i18n_cldr_rule_147(n, i, v, f, t) }
    if tag == 'rwk' { return i18n_cldr_rule_148(n, i, v, f, t) }
    if tag == 'sah' { return i18n_cldr_rule_149(n, i, v, f, t) }
    if tag == 'saq' { return i18n_cldr_rule_150(n, i, v, f, t) }
    if tag == 'sat' { return i18n_cldr_rule_151(n, i, v, f, t) }
    if tag == 'sc' { return i18n_cldr_rule_152(n, i, v, f, t) }
    if tag == 'scn' { return i18n_cldr_rule_153(n, i, v, f, t) }
    if tag == 'sd' { return i18n_cldr_rule_154(n, i, v, f, t) }
    if tag == 'sdh' { return i18n_cldr_rule_155(n, i, v, f, t) }
    if tag == 'se' { return i18n_cldr_rule_156(n, i, v, f, t) }
    if tag == 'seh' { return i18n_cldr_rule_157(n, i, v, f, t) }
    if tag == 'ses' { return i18n_cldr_rule_158(n, i, v, f, t) }
    if tag == 'sg' { return i18n_cldr_rule_159(n, i, v, f, t) }
    if tag == 'sh' { return i18n_cldr_rule_160(n, i, v, f, t) }
    if tag == 'shi' { return i18n_cldr_rule_161(n, i, v, f, t) }
    if tag == 'si' { return i18n_cldr_rule_162(n, i, v, f, t) }
    if tag == 'sk' { return i18n_cldr_rule_163(n, i, v, f, t) }
    if tag == 'sl' { return i18n_cldr_rule_164(n, i, v, f, t) }
    if tag == 'sma' { return i18n_cldr_rule_165(n, i, v, f, t) }
    if tag == 'smi' { return i18n_cldr_rule_166(n, i, v, f, t) }
    if tag == 'smj' { return i18n_cldr_rule_167(n, i, v, f, t) }
    if tag == 'smn' { return i18n_cldr_rule_168(n, i, v, f, t) }
    if tag == 'sms' { return i18n_cldr_rule_169(n, i, v, f, t) }
    if tag == 'sn' { return i18n_cldr_rule_170(n, i, v, f, t) }
    if tag == 'so' { return i18n_cldr_rule_171(n, i, v, f, t) }
    if tag == 'sq' { return i18n_cldr_rule_172(n, i, v, f, t) }
    if tag == 'sr' { return i18n_cldr_rule_173(n, i, v, f, t) }
    if tag == 'ss' { return i18n_cldr_rule_174(n, i, v, f, t) }
    if tag == 'ssy' { return i18n_cldr_rule_175(n, i, v, f, t) }
    if tag == 'st' { return i18n_cldr_rule_176(n, i, v, f, t) }
    if tag == 'su' { return i18n_cldr_rule_177(n, i, v, f, t) }
    if tag == 'sv' { return i18n_cldr_rule_178(n, i, v, f, t) }
    if tag == 'sw' { return i18n_cldr_rule_179(n, i, v, f, t) }
    if tag == 'syr' { return i18n_cldr_rule_180(n, i, v, f, t) }
    if tag == 'ta' { return i18n_cldr_rule_181(n, i, v, f, t) }
    if tag == 'te' { return i18n_cldr_rule_182(n, i, v, f, t) }
    if tag == 'teo' { return i18n_cldr_rule_183(n, i, v, f, t) }
    if tag == 'th' { return i18n_cldr_rule_184(n, i, v, f, t) }
    if tag == 'ti' { return i18n_cldr_rule_185(n, i, v, f, t) }
    if tag == 'tig' { return i18n_cldr_rule_186(n, i, v, f, t) }
    if tag == 'tk' { return i18n_cldr_rule_187(n, i, v, f, t) }
    if tag == 'tl' { return i18n_cldr_rule_188(n, i, v, f, t) }
    if tag == 'tn' { return i18n_cldr_rule_189(n, i, v, f, t) }
    if tag == 'to' { return i18n_cldr_rule_190(n, i, v, f, t) }
    if tag == 'tr' { return i18n_cldr_rule_191(n, i, v, f, t) }
    if tag == 'ts' { return i18n_cldr_rule_192(n, i, v, f, t) }
    if tag == 'tzm' { return i18n_cldr_rule_193(n, i, v, f, t) }
    if tag == 'ug' { return i18n_cldr_rule_194(n, i, v, f, t) }
    if tag == 'uk' { return i18n_cldr_rule_195(n, i, v, f, t) }
    if tag == 'ur' { return i18n_cldr_rule_196(n, i, v, f, t) }
    if tag == 'uz' { return i18n_cldr_rule_197(n, i, v, f, t) }
    if tag == 've' { return i18n_cldr_rule_198(n, i, v, f, t) }
    if tag == 'vi' { return i18n_cldr_rule_199(n, i, v, f, t) }
    if tag == 'vo' { return i18n_cldr_rule_200(n, i, v, f, t) }
    if tag == 'vun' { return i18n_cldr_rule_201(n, i, v, f, t) }
    if tag == 'wa' { return i18n_cldr_rule_202(n, i, v, f, t) }
    if tag == 'wae' { return i18n_cldr_rule_203(n, i, v, f, t) }
    if tag == 'wo' { return i18n_cldr_rule_204(n, i, v, f, t) }
    if tag == 'xh' { return i18n_cldr_rule_205(n, i, v, f, t) }
    if tag == 'xog' { return i18n_cldr_rule_206(n, i, v, f, t) }
    if tag == 'yi' { return i18n_cldr_rule_207(n, i, v, f, t) }
    if tag == 'yo' { return i18n_cldr_rule_208(n, i, v, f, t) }
    if tag == 'yue' { return i18n_cldr_rule_209(n, i, v, f, t) }
    if tag == 'zh' { return i18n_cldr_rule_210(n, i, v, f, t) }
    if tag == 'zu' { return i18n_cldr_rule_211(n, i, v, f, t) }
    return -1
}

// Exact CLDR cardinal category for `lang` and the given operands.
pub fn i18n_cldr_plural_category(string lang, f64 n, i64 i, i64 v, i64 f, i64 t):string {
    var buf = vec<u8>.alloc(&ac.heap, 0, 0)
    var k = 0
    for k < lang.len() {
        var c = lang[k]
        if c == 46 || c == 64 { break }
        if c >= 65 && c <= 90 { c = (c + 32) as u8 }
        if c == 95 { c = 45 }
        buf.push(c)
        k += 1
    }
    var tag = ''
    if buf.len() > 0 { tag = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len()) }
    buf.deinit()
    var candidate = tag
    for candidate.len() > 0 {
        var r = i18n_cldr_rule(candidate, n, i, v, f, t)
        if r >= 0 {
            if r == 0 { return 'zero' }
            if r == 1 { return 'one' }
            if r == 2 { return 'two' }
            if r == 3 { return 'few' }
            if r == 4 { return 'many' }
            return 'other'
        }
        var cut = -1
        var j = candidate.len() - 1
        for j >= 0 {
            if candidate[j] == 45 { cut = j; break }
            j -= 1
        }
        if cut <= 0 { break }
        candidate = string.alloc(&ac.heap, candidate.ref() as anyptr, cut)
    }
    var er = i18n_cldr_rule('en', n, i, v, f, t)
    if er == 1 { return 'one' }
    return 'other'
}

pub fn fluent_plural_category(string lang, i64 n):string {
    var absn = n
    if absn < 0 { absn = -absn }
    return i18n_cldr_plural_category(lang, absn as f64, absn, 0, 0, 0)
}
