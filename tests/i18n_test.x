import cpui.core as core
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn find_problem(vec<string> problems, string want):bool {
    var i = 0
    for i < problems.len() {
        if problems[i] == want { return true }
        i += 1
    }
    return false
}

fn strings_has(vec<string> values, string want):bool {
    var i = 0
    for i < values.len() {
        if values[i] == want { return true }
        i += 1
    }
    return false
}

fn ids_has(vec<u64> ids, u64 want):bool {
    var i = 0
    for i < ids.len() {
        if ids[i] == want { return true }
        i += 1
    }
    return false
}

fn i18n_lookup_test() {
    var tr = core.translations_new()
    tr = tr.add('en-US', 'save = Save').add('en-US', 'open = Open')
    tr = tr.add('zh-CN', 'save = 保存\nopen = 打开')
    tr = tr.add('zh-CN', 'extra = 额外')
    check(tr.sources.len() == 2 && tr.sources[0].files.len() == 2 && tr.sources[1].files.len() == 2, 'files merge per tag')
    var problems = tr.check()
    check(problems.len() == 1, 'check reports extra id only')
    check(find_problem(problems, 'zh-CN: save is missing') == false, 'save is present in zh-CN')
    check(find_problem(problems, 'zh-CN: extra is not in en-US'), 'extra id reported')
    // en-US lacks extra -> zh-CN has extra, but en-US missing will be reported as "zh-CN: extra is not in en-US"
    // and zh-CN missing open? both save/open present; only extra reported.
    check(find_problem(problems, 'zh-CN: open is missing') == false, 'open is present')

    var pref = vec<string>.alloc(&ac.heap, '', 0)
    pref.push('zh-CN')
    var cat = tr.install(pref)
    check(cat.has_language() && cat.language() == 'zh-CN' && cat.languages().len() == 2 && cat.languages()[0] == 'en-US', 'install chooses preferred, source first')
    check(cat.lookup_text('save') == '保存' && cat.lookup_text('open') == '打开', 'lookup current language')
    check(cat.lookup_text('missing') == 'missing', 'missing id falls back to id')
    check(cat.revision == 1, 'install bumps revision to 1')

    // Fallback to source language when current lacks a message.
    var tr2 = core.translations_new()
    tr2 = tr2.add('en-US', 'save = Save\nopen = Open').add('zh-CN', 'save = 保存')
    var cat2 = tr2.install(pref)
    check(cat2.lookup_text('save') == '保存' && cat2.lookup_text('open') == 'Open', 'missing message falls back to source')

    // set_language changes current and bumps revision only when it changes.
    var r1 = cat2.revision
    check(cat2.set_language('en-GB') && cat2.language() == 'en-US' && cat2.revision == r1 + 1, 'set_language lookup en-GB -> en-US bumps revision')
    var r2 = cat2.revision
    check(cat2.set_language('en-US') && cat2.revision == r2, 'same language keeps revision')
    check(!cat2.set_language('fr-FR') && cat2.language() == 'en-US', 'unknown language refused')
    check(cat2.set_language('zh-Hant-HK') && cat2.language() == 'zh-CN', 'zh-Hant-HK lookup falls to zh-CN')
    check(cat2.set_language('ZH_cn') && cat2.language() == 'zh-CN', 'case/underscore normalization')

    // Preferred order negotiation.
    var tr3 = core.translations_new()
    tr3 = tr3.add('en-US', 'x = X').add('de-DE', 'x = XD').add('zh-CN', 'x = 叉')
    var order = vec<string>.alloc(&ac.heap, '', 0)
    order.push('fr-FR'); order.push('de-DE')
    var cat3 = tr3.install(order)
    check(cat3.language() == 'de-DE', 'preferred order picks first match')
    var empty = vec<string>.alloc(&ac.heap, '', 0)
    var cat0 = tr3.install(empty)
    check(cat0.language() == 'en-US', 'empty preference chooses source')

    // Empty catalog.
    var emptycat = core.i18n_catalog_empty()
    check(!emptycat.has_language() && emptycat.language() == '' && emptycat.lookup_text('x') == 'x' && !emptycat.set_language('en-US'), 'empty catalog lookups')
}

fn i18n_pattern_test() {
    var tr = core.translations_new()
    tr = tr.add('en-US', 'files = { $count -> [one] One file *[other] { $count } files }\ngreet = Hello, { $name }!\nlit = {\"raw\"} text')
    var cat = tr.install(vec<string>.alloc(&ac.heap, '', 0))
    var one = core.i18n_arg_number('count', 1)
    var many = core.i18n_arg_number('count', 3)
    var a1 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    a1.push(one)
    check(cat.lookup('files', a1) == 'One file', 'plural one')
    var a2 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    a2.push(many)
    check(cat.lookup('files', a2) == '3 files', 'plural other substitutes count')
    var an = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    an.push(core.i18n_arg_text('name', 'Ada'))
    check(cat.lookup('greet', an) == 'Hello, Ada!', 'variable substitution')
    var noargs = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    check(cat.lookup('greet', noargs) == 'Hello, {$name}!', 'missing argument leaves CPUI placeholder')
    check(cat.lookup('lit', noargs) == 'raw text', 'string literal placeable')

    // Exact numeric variant wins over plural category.
    var tr2 = core.translations_new()
    tr2 = tr2.add('en-US', 'n = { $count -> [0] none [1] one *[other] many }')
    var cat2 = tr2.install(vec<string>.alloc(&ac.heap, '', 0))
    var z = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    z.push(core.i18n_arg_number('count', 0))
    check(cat2.lookup('n', z) == 'none', 'exact zero variant')
    var two = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    two.push(core.i18n_arg_number('count', 2))
    check(cat2.lookup('n', two) == 'many', 'default variant')

    // Attribute selection and fallback of an attribute alone to source.
    var tr3 = core.translations_new()
    tr3 = tr3.add('en-US', 'field = Value\n    .help = Help text').add('zh-CN', 'field = 值')
    var cat3 = tr3.install(vec<string>.alloc(&ac.heap, '', 0))
    check(cat3.lookup_text('field') == 'Value' && cat3.lookup_text('field.help') == 'Help text', 'attribute lookup from source')
    var zh = vec<string>.alloc(&ac.heap, '', 0)
    zh.push('zh-CN')
    cat3.set_language('zh-CN')
    check(cat3.lookup_text('field') == '值' && cat3.lookup_text('field.help') == 'Help text', 'attribute fallback to source language')
}

fn i18n_check_test() {
    var tr = core.translations_new()
    tr = tr.add('en-US', 'save = Save\nopen = Open\nfiles = { $count -> [one] one *[other] many }\nform = v\n    .help = { $topic } help')
    tr = tr.add('zh-CN', 'save = 保存\nfiles = { $n } files\nform = v\n    .help = { $topic } 帮助')
    var problems = tr.check()
    check(find_problem(problems, 'zh-CN: open is missing'), 'missing id message')
    check(find_problem(problems, 'zh-CN: files uses $n, en-US uses $count'), 'variable mismatch message')
    check(find_problem(problems, 'zh-CN: form is missing') == false, 'message with only attributes not reported missing')
    check(find_problem(problems, 'zh-CN: form.help is missing') == false, 'matching attribute present')

    var extra = core.translations_new()
    extra = extra.add('en-US', 'a = A').add('de-DE', 'a = A\nb = B')
    var ep = extra.check()
    check(find_problem(ep, 'de-DE: b is not in en-US'), 'extra id message')

    var no_vars = core.translations_new()
    no_vars = no_vars.add('en-US', 'a = A').add('zh-CN', 'a = { $x }')
    var np = no_vars.check()
    check(find_problem(np, 'zh-CN: a uses $x, en-US uses no variables'), 'no variables wording')

    // Parse error line is reported (line counting starts at 1 and blanks count).
    var bad = core.translations_new()
    bad = bad.add('en-US', 'ok = Fine\n\nnot a message')
    var bp = bad.check()
    check(bp.len() == 1 && find_problem(bp, 'en-US: line 3: expected a message'), 'parse error line reported')

    // Comments, terms and multiline continuations parse into messages/attributes.
    var parse = core.fluent_parse('# comment\n## two\n-term = ignored\n    continued\nmsg = First\n    Second\n    .attr = A')
    check(parse.errors.len() == 0 && parse.messages.len() == 2, 'comments/terms/continuations parse')
    check(parse.messages[0].id == 'term' && parse.messages[0].is_term && parse.messages[0].value == 'ignored\ncontinued', 'term entry parsed')
    check(parse.messages[1].id == 'msg' && parse.messages[1].value == 'First\nSecond' && parse.messages[1].attributes.len() == 1 && parse.messages[1].attributes[0].id == 'attr' && parse.messages[1].attributes[0].pattern == 'A', 'message value/attribute parse')
}


fn fluent_empty_messages():vec<core.fluent_message_t> {
    return vec<core.fluent_message_t>.alloc(&ac.heap, core.fluent_message_t{}, 0)
}

fn i18n_fluent_v2_test() {
    // Whole-message override: a later file's message replaces the earlier
    // value and drops its old attributes, like add_resource_overriding.
    var tr = core.translations_new()
    tr = tr.add('en-US', 'field = Value\n    .help = Old help')
    tr = tr.add('en-US', 'field = Changed')
    var cat = tr.install(vec<string>.alloc(&ac.heap, '', 0))
    check(cat.lookup_text('field') == 'Changed', 'later message overrides value')
    check(cat.lookup_text('field.help') == 'field.help', 'later message override removes old attributes')

    // Terms, message references and message attributes.
    var tr2 = core.translations_new()
    tr2 = tr2.add('en-US', '-brand = Acme\nsource = Hello\n    .short = Hi\ntermmsg = { -brand } App\nrefmsg = { source } / { source.short }')
    var cat2 = tr2.install(vec<string>.alloc(&ac.heap, '', 0))
    check(cat2.lookup_text('termmsg') == 'Acme App', 'term reference resolves')
    check(cat2.lookup_text('refmsg') == 'Hello / Hi', 'message and message attribute references resolve')

    // Multiline select variants and quoted variant keys.
    var tr3 = core.translations_new()
    tr3 = tr3.add('en-US', 'files = { $count ->\n    [one] One file\n   *[other] { $count } files\n}\nquoted = { $kind ->\n    [\"a\"] Alpha\n   *[other] Other\n}')
    var cat3 = tr3.install(vec<string>.alloc(&ac.heap, '', 0))
    var a1 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    a1.push(core.i18n_arg_number('count', 1))
    check(cat3.lookup('files', a1) == 'One file', 'multiline select trims variant whitespace')
    var a2 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    a2.push(core.i18n_arg_number('count', 4))
    check(cat3.lookup('files', a2) == '4 files', 'multiline select other variant')
    var k1 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    k1.push(core.i18n_arg_text('kind', 'a'))
    check(cat3.lookup('quoted', k1) == 'Alpha', 'quoted variant key matches text argument')

    // Escapes in pattern text and quoted strings.
    var esc = core.fluent_parse('esc = a \\{ b \\\\ c\nlit = { \"x\\\"y\" }')
    check(esc.errors.len() == 0, 'escape patterns parse cleanly')
    var cat4 = core.translations_new()
    cat4 = cat4.add('en-US', 'esc = a \\{ b \\\\ c\nlit = { \"x\\\"y\" }')
    var cat4i = cat4.install(vec<string>.alloc(&ac.heap, '', 0))
    check(cat4i.lookup_text('esc') == 'a { b \\ c', 'text escapes unescape')
    check(cat4i.lookup_text('lit') == 'x\"y', 'quoted string escape unescapes')

    // Variable extraction sees real placeable variables, not literal '$' text.
    var vars = core.fluent_pattern_vars('price = $5 for { $name } and { $count -> [one] { $name } *[other] { $name } }')
    var vok = vars.len() == 2 && vars[0] == 'count' && vars[1] == 'name'
    check(vok, 'variable extraction ignores literal dollar text')
    var nv = core.translations_new()
    nv = nv.add('en-US', 'price = $5 for { $name }').add('zh-CN', 'price = $5')
    var nvp = nv.check()
    check(find_problem(nvp, 'zh-CN: price uses no variables, en-US uses $name'), 'literal dollar sign is not a variable in check')

    // CLDR cardinal plural categories (integer operands) per language.
    var empty = fluent_empty_messages()
    var pat = '{ $n -> [zero] zero [one] one [two] two [few] few [many] many *[other] other }'
    var r1 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    r1.push(core.i18n_arg_number('n', 1))
    check(core.fluent_format_lang(empty, pat, r1, 'en') == 'one', 'en plural one')
    var r0 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    r0.push(core.i18n_arg_number('n', 0))
    check(core.fluent_format_lang(empty, pat, r0, 'fr') == 'one', 'fr plural zero is one')
    check(core.fluent_format_lang(empty, pat, r1, 'zh') == 'other', 'zh has only other category')
    check(core.fluent_format_lang(empty, pat, r1, 'ja') == 'other', 'ja has only other category')
    var r2 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    r2.push(core.i18n_arg_number('n', 2))
    check(core.fluent_format_lang(empty, pat, r2, 'ru') == 'few', 'ru plural few for 2')
    var r5 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    r5.push(core.i18n_arg_number('n', 5))
    check(core.fluent_format_lang(empty, pat, r5, 'ru') == 'many', 'ru plural many for 5')
    check(core.fluent_format_lang(empty, pat, r1, 'ru') == 'one', 'ru plural one for 1')
    var r11 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    r11.push(core.i18n_arg_number('n', 11))
    check(core.fluent_format_lang(empty, pat, r11, 'ru') == 'many', 'ru plural many for 11')
    var r22 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    r22.push(core.i18n_arg_number('n', 22))
    check(core.fluent_format_lang(empty, pat, r22, 'pl') == 'few', 'pl plural few for 22')
    check(core.fluent_format_lang(empty, pat, r11, 'pl') == 'many', 'pl plural many for 12/11')
    var r3 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    r3.push(core.i18n_arg_number('n', 3))
    check(core.fluent_format_lang(empty, pat, r3, 'ar') == 'few', 'ar plural few for 3')
    var r100 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    r100.push(core.i18n_arg_number('n', 100))
    check(core.fluent_format_lang(empty, pat, r100, 'ar') == 'other', 'ar plural other for 100')

    // CPUI creates FluentBundle::new_concurrent without add_builtins(), so
    // NUMBER/DATETIME are unresolved and write the Fluent error placeholder
    // `{FUNC()}` (without arguments or whitespace).
    var num = core.fluent_format_lang(empty, 'n={ NUMBER($n) }', r1, 'en')
    check(num == 'n={NUMBER()}', 'unresolved NUMBER function writes CPUI placeholder')
    var fnres = core.fluent_format_lang(empty, 'n={ DATETIME($n) }', r1, 'en')
    check(fnres == 'n={DATETIME()}', 'unresolved DATETIME function writes CPUI placeholder')
    // Missing selector still writes the default variant; missing default writes nothing.
    var miss = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    check(core.fluent_format_lang(empty, '{ $missing -> [one] A *[other] B }', miss, 'en') == 'B', 'missing selector falls back to default variant')
    check(core.fluent_format_lang(empty, '{ $missing -> [one] A }', miss, 'en') == '', 'missing selector with no default writes nothing')
    check(core.fluent_format_lang(empty, '{ missing-msg }', miss, 'en') == '{missing-msg}', 'missing message ref placeholder')
    check(core.fluent_format_lang(empty, '{ missing-msg.attr }', miss, 'en') == '{missing-msg.attr}', 'missing message attribute placeholder')
    check(core.fluent_format_lang(empty, '{ -missing-term }', miss, 'en') == '{-missing-term}', 'missing term ref placeholder')

    // Syntax validation catches malformed resources.
    var bad1 = core.fluent_parse('bad = { $x')
    check(bad1.errors.len() > 0, 'unclosed placeable reported')
    var bad2 = core.fluent_parse('a = A\na = B')
    check(bad2.errors.len() > 0, 'duplicate message reported')
    var bad3 = core.fluent_parse('bad = }')
    check(bad3.errors.len() > 0, 'unmatched brace reported')
    var bad4 = core.fluent_parse('s = { $x -> [one] x }')
    check(bad4.errors.len() > 0, 'missing default variant reported')
    var bad5 = core.fluent_parse('bad = { $x -> [one] x *[other] y *[many] z }')
    check(bad5.errors.len() > 0, 'multiple default variants reported')
    var bad6 = core.fluent_parse('bad = a \\q')
    check(bad6.errors.len() > 0, 'invalid escape reported')
}


fn i18n_r2_fidelity_test() {
    // Exact Rust f64 Display strings (shortest round-trip fixed decimal).
    check(core.i18n_f64_to_string(1.0) == '1', 'f64 display 1')
    check(core.i18n_f64_to_string(1.5) == '1.5', 'f64 display 1.5')
    check(core.i18n_f64_to_string(0.1) == '0.1', 'f64 display 0.1')
    check(core.i18n_f64_to_string(0.1 + 0.2) == '0.30000000000000004', 'f64 display shortest sum')
    check(core.i18n_f64_to_string(1.2345678901234567) == '1.2345678901234567', 'f64 display long fraction')
    check(core.i18n_f64_to_string(1e20) == '100000000000000000000', 'f64 display fixed large integer')
    check(core.i18n_f64_to_string(1e23) == '100000000000000000000000', 'f64 display shortest huge')
    check(core.i18n_f64_to_string(1e-10) == '0.0000000001', 'f64 display small fixed')
    check(core.i18n_f64_to_string(-0.25) == '-0.25', 'f64 display negative')
    check(core.i18n_f64_to_string(0.0) == '0' && core.i18n_f64_to_string(-0.0) == '-0', 'f64 display signed zero')
    check(core.i18n_f64_to_string(1.0 / 0.0) == 'inf' && core.i18n_f64_to_string(0.0 / 0.0) == 'NaN', 'f64 display inf/nan')

    // f32 and f64 args: CPUI stores FluentNumber(n as f64) with default options.
    var fargs = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    fargs.push(core.i18n_arg_f64('x', 1.5))
    check(core.fluent_format('v={ $x }', fargs) == 'v=1.5', 'f64 arg display')
    var f32args = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    f32args.push(core.i18n_arg_f32('x', 0.1 as f32))
    check(core.fluent_format('v={ $x }', f32args) == 'v=0.10000000149011612', 'f32 arg widens to f64 like CPUI')
    var lits = core.fluent_format('{ 1.50 } / { 1 }', vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0))
    check(lits == '1.50 / 1', 'number literals preserve minimum fraction digits')

    // Full CLDR cardinal rules (ported from intl_pluralrules 7.0.2/CLDR 37).
    var dl = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    var pat = '{ $n -> [zero] zero [one] one [two] two [few] few [many] many *[other] other }'
    var empty = fluent_empty_messages()
    var n0 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    n0.push(core.i18n_arg_number('n', 0))
    var n1 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    n1.push(core.i18n_arg_number('n', 1))
    var n2 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    n2.push(core.i18n_arg_number('n', 2))
    var n3 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    n3.push(core.i18n_arg_number('n', 3))
    var n6 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    n6.push(core.i18n_arg_number('n', 6))
    var n7 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    n7.push(core.i18n_arg_number('n', 7))
    check(core.fluent_format_lang(empty, pat, n0, 'cy') == 'zero', 'Welsh zero')
    check(core.fluent_format_lang(empty, pat, n2, 'cy') == 'two', 'Welsh two')
    check(core.fluent_format_lang(empty, pat, n3, 'cy') == 'few', 'Welsh few')
    check(core.fluent_format_lang(empty, pat, n6, 'cy') == 'many', 'Welsh many')
    check(core.fluent_format_lang(empty, pat, n2, 'ga') == 'two', 'Irish two')
    check(core.fluent_format_lang(empty, pat, n7, 'ga') == 'many', 'Irish many')
    check(core.fluent_format_lang(empty, pat, n2, 'sl') == 'two', 'Slovenian two')
    check(core.fluent_format_lang(empty, pat, n3, 'sl') == 'few', 'Slovenian few')
    // Portuguese regional rule: pt-BR has one for 0, pt-PT only for 1.
    check(core.fluent_format_lang(empty, pat, n0, 'pt-BR') == 'one', 'pt-BR zero is one')
    check(core.fluent_format_lang(empty, pat, n0, 'pt-PT') == 'other', 'pt-PT zero is other')
    // Decimal operands: visible fraction digits feed CLDR rules; 1.0 literal
    // has v=1 and therefore is not Russian "one".
    var d1 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    d1.push(core.i18n_arg_f64('n', 1.0))
    check(core.fluent_format_lang(empty, pat, d1, 'ru') == 'one', 'ru integer-valued f64 arg is one')
    var lit1 = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    check(core.fluent_format_lang(empty, '{ 1.0 }', lit1, 'en') == '1.0', 'literal 1.0 keeps fraction')
    check(core.fluent_format_lang(empty, '{ $n -> [one] one *[other] other }', d1, 'ru') == 'one', 'ru f64 1.0 arg one')
    var lit_select = core.fluent_format_lang(empty, '{ 1.0 -> [one] one *[other] other }', dl, 'ru')
    check(lit_select == 'other', 'literal 1.0 has v=1 and selects other in ru')
    // Fraction operand examples: 3.0 literal has f=0? (value.to_string "3" + minfd 1 => v=1 f=0)
    var ar3 = core.fluent_format_lang(empty, '{ $n -> [zero] zero [one] one [two] two [few] few [many] many *[other] other }', n3, 'ar')
    check(ar3 == 'few', 'Arabic three few')
}


fn repeat_bytes(string unit, int n):string {
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var k = 0
    for k < n {
        var j = 0
        for j < unit.len() {
            buf.push(unit[j])
            j += 1
        }
        k += 1
    }
    var s = ''
    if buf.len() == 0 { s = '' } else { s = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len()) }
    buf.deinit()
    return s
}

fn test_concat(string a, string b):string {
    var buf = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    var i = 0
    for i < a.len() {
        buf.push(a[i])
        i += 1
    }
    i = 0
    for i < b.len() {
        buf.push(b[i])
        i += 1
    }
    var s = ''
    if buf.len() > 0 { s = string.alloc(&ac.heap, &buf[0] as anyptr, buf.len()) }
    buf.deinit()
    return s
}

fn i18n_r4_parity_test() {
    var tr = core.translations_new()
    tr = tr.add('en-US', '-item = { $name } ({ $count })\n-brand = Acme\n    .short = Ac\n-day = day\n    .long = { $name } day\nuse = { -item(name: $who, count: $n) }\nisolation = { $who } / { -item }\nfrac = { -item(name: "n", count: 1.50) }\nbrand = { -brand.short }\ndaylong = { -day.long(name: $who) }')
    var cat = tr.install(vec<string>.alloc(&ac.heap, '', 0))
    var a = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    a.push(core.i18n_arg_text('who', 'Ada'))
    a.push(core.i18n_arg_number('n', 3))
    check(cat.lookup('use', a) == 'Ada (3)', 'parameterized term named args')
    check(cat.lookup('isolation', a) == 'Ada / {$name} ({$count})', 'term local args isolate outer args')
    check(cat.lookup('frac', a) == 'n (1.50)', 'term arg number literal keeps fraction digits')
    check(cat.lookup('brand', a) == 'Ac', 'term attribute lookup')
    check(cat.lookup('daylong', a) == 'Ada day', 'term attribute with named arg')
    var pos = core.translations_new()
    pos = pos.add('en-US', '-item = { $name }\npos = { -item("Ada") }')
    var catp = pos.install(vec<string>.alloc(&ac.heap, '', 0))
    check(catp.lookup_text('pos') == '{$name}', 'term positional args are not named')
    var parse_term = core.fluent_parse('-item = { $x }\nuse = { -item(x: 1) }')
    check(parse_term.errors.len() == 0, 'term call arguments validate cleanly')
    var bad_term = core.fluent_parse('use = { -item(x: }')
    check(bad_term.errors.len() > 0, 'malformed term args reported')

    // MAX_PLACEABLES = 100: the 101st placeable makes the pattern dirty and
    // stops writing (including trailing text and nested writes).
    var empty = fluent_empty_messages()
    var noargs = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    var p100 = repeat_bytes('{ "a" }', 100)
    check(core.fluent_format_lang(empty, p100, noargs, 'en') == repeat_bytes('a', 100), '100 placeables allowed')
    var p101 = core.fluent_format_lang(empty, test_concat(repeat_bytes('{ "a" }', 101), 'Z'), noargs, 'en')
    check(p101 == repeat_bytes('a', 100), '101st placeable stops output before trailing text')
    var src = test_concat('m = { "a" }\nmany = ', repeat_bytes('{ m }', 51))
    var parsed = core.fluent_parse(src)
    check(parsed.errors.len() == 0, 'nested placeable resource parses')
    var nested = core.fluent_format_lang(parsed.messages, parsed.messages[1].value, noargs, 'en')
    check(nested == repeat_bytes('a', 50), 'nested message refs share the 100-placeable budget')
}


fn i18n_r5_lang_test() {
    var a = core.i18n_lang_parse('EN_us')
    check(a[0] && core.i18n_lang_to_string(a[1]) == 'en-US', 'langid canonicalizes case and underscore')
    var b = core.i18n_lang_parse('zh-hant-tw')
    check(b[0] && core.i18n_lang_to_string(b[1]) == 'zh-Hant-TW', 'langid canonical script/region')
    var c = core.i18n_lang_parse('de-1996')
    check(c[0] && core.i18n_lang_to_string(c[1]) == 'de-1996', 'langid numeric region')
    var d = core.i18n_lang_parse('en-US-u-ca-gregory')
    check(!d[0], 'langid rejects extensions like unic-langid LanguageIdentifier')
    var u = core.i18n_lang_parse('und')
    check(u[0] && core.i18n_lang_to_string(u[1]) == 'und', 'und round trips')
    var e = core.i18n_lang_parse('en')
    var i18n_lang_max = e[1]
    check(core.i18n_lang_maximize(&i18n_lang_max) && core.i18n_lang_to_string(i18n_lang_max) == 'en-Latn-US', 'maximize en')
    var f = core.i18n_lang_parse('fr-FR')
    i18n_lang_max = f[1]
    check(core.i18n_lang_maximize(&i18n_lang_max) && core.i18n_lang_to_string(i18n_lang_max) == 'fr-FR', 'maximize fr-FR mock keeps no script')
    var g = core.i18n_lang_parse('zh-US')
    i18n_lang_max = g[1]
    check(core.i18n_lang_maximize(&i18n_lang_max) && core.i18n_lang_to_string(i18n_lang_max) == 'zh-Hant-US', 'maximize zh-US special')
    var h = core.i18n_lang_parse('de-AT')
    i18n_lang_max = h[1]
    check(core.i18n_lang_maximize(&i18n_lang_max) && core.i18n_lang_to_string(i18n_lang_max) == 'de-DE', 'maximize de-AT region-matching key')
    var no = core.i18n_lang_parse('en-US')
    i18n_lang_max = no[1]
    check(!core.i18n_lang_maximize(&i18n_lang_max), 'maximize en-US is false in default mock table')

    var avail = vec<string>.alloc(&ac.heap, '', 0)
    avail.push('en-GB'); avail.push('en-US')
    var req = vec<string>.alloc(&ac.heap, '', 0)
    req.push('en')
    check(core.i18n_choose(avail, req) == 1, 'maximize en chooses en-US by likely subtags over first prefix')
    var avail2 = vec<string>.alloc(&ac.heap, '', 0)
    avail2.push('en'); avail2.push('en-US')
    var req2 = vec<string>.alloc(&ac.heap, '', 0)
    req2.push('en-US')
    check(core.i18n_choose(avail2, req2) == 1, 'exact match precedes available-as-range')
    var avail3 = vec<string>.alloc(&ac.heap, '', 0)
    avail3.push('de-DE')
    var req3 = vec<string>.alloc(&ac.heap, '', 0)
    req3.push('de-AT')
    check(core.i18n_choose(avail3, req3) == 0, 'mock maximize matches de-AT to de-DE')
    var avail4 = vec<string>.alloc(&ac.heap, '', 0)
    avail4.push('ja-JP-wxyz')
    var req4 = vec<string>.alloc(&ac.heap, '', 0)
    req4.push('ja-JP-macos')
    check(core.i18n_choose(avail4, req4) == 0, 'variant range fallback')
    var avail5 = vec<string>.alloc(&ac.heap, '', 0)
    avail5.push('not!valid'); avail5.push('zh-CN')
    var req5 = vec<string>.alloc(&ac.heap, '', 0)
    req5.push('und')
    check(core.i18n_choose(avail5, req5) == 0, 'invalid available tag defaults to und')
    var req6 = vec<string>.alloc(&ac.heap, '', 0)
    req6.push('not!valid')
    check(core.i18n_choose(avail5, req6) == -1, 'invalid requested tag is skipped')
    var avail7 = vec<string>.alloc(&ac.heap, '', 0)
    avail7.push('fr')
    avail7.push('en-GB'); avail7.push('en_US')
    var req7 = vec<string>.alloc(&ac.heap, '', 0)
    req7.push('pl'); req7.push('fr')
    check(core.i18n_choose(avail7, req7) == 0, 'Lookup tries requested in order')
}

fn i18n_revision_test() {
    var tr = core.translations_new()
    tr = tr.add('en-US', 'save = Save').add('zh-CN', 'save = 保存').add('ja-JP', 'save = 保存する')
    var empty = vec<string>.alloc(&ac.heap, '', 0)
    var cat = tr.install(empty)
    check(cat.watchers.len() == 0 && cat.all_settled(), 'no watchers is settled')
    cat.watch(1)
    cat.watch(2)
    cat.watch(1)
    check(cat.watchers.len() == 2, 'watch is idempotent')
    check(cat.settled_set().len() == 0 && cat.unsettled_set().len() == 2 && !cat.all_settled(), 'new watchers start unseen')
    var sync1 = cat.sync_watcher(1)
    check(sync1.changed && sync1.has_locale && sync1.revision == 1, 'first sync moves to revision 1')
    check(cat.watcher_locale(1).some && cat.watcher_locale(1).locale.ok == 'OK', 'watcher stores framework locale')
    check(cat.settled_set().len() == 1 && ids_has(cat.settled_set(), 1) && !ids_has(cat.settled_set(), 2), 'settled set holds synced watcher')
    check(cat.unsettled_set().len() == 1 && ids_has(cat.unsettled_set(), 2), 'unsettled set holds unseen watcher')
    var sync1b = cat.sync_watcher(1)
    check(!sync1b.changed, 'same revision no change')
    cat.sync_watcher(2)
    check(cat.all_settled() && cat.settled_set().len() == 2, 'all watchers settled')

    check(cat.set_language('zh-CN') && cat.revision == 2, 'language change bumps revision')
    check(cat.settled_set().len() == 0 && cat.unsettled_set().len() == 2, 'language change unsettles all watchers')
    var s1 = cat.sync_watcher(1)
    check(s1.changed && s1.locale.cancel == '取消', 'watcher gets new locale')
    var s2 = cat.sync_watcher(2)
    check(s2.changed && s2.locale.ok == '确定', 'second watcher gets new locale')
    check(cat.all_settled(), 'all settled after resync')
    check(cat.watcher_locale(2).locale.cancel == '取消', 'watcher locale stored')
    var stale = cat.locale_since(1)
    check(stale.changed && stale.revision == 2 && stale.locale.cancel == '取消', 'locale_since reports moved revision')
    var current = cat.locale_since(2)
    check(!current.changed, 'locale_since unchanged at current revision')
    cat.watch(3)
    check(!cat.all_settled() && cat.unsettled_set().len() == 1 && cat.sync_watcher(3).changed, 'late watcher syncs')

    // Installing fresh translations starts a new revision 1; existing watchers
    // in a new catalog are registrations again (caller passes watchers along).
    var cat2 = tr.install(empty)
    check(cat2.revision == 1 && cat2.watchers.len() == 0, 'fresh install has new catalog and empty watchers')

    // Locale override attaches to a language.
    var custom = core.locale_en()
    custom.cancel = 'Abbrechen'
    var trl = core.translations_new()
    trl = trl.add('en-US', 'save = Save').add('de-DE', 'save = Speichern').locale('de-DE', custom)
    var catl = trl.install(empty)
    check(catl.current_locale().locale.ok == 'OK' && catl.set_language('de-DE') && catl.current_locale().locale.cancel == 'Abbrechen', 'explicit locale override')
}

fn i18n_tag_test() {
    var avail = vec<string>.alloc(&ac.heap, '', 0)
    avail.push('en-US'); avail.push('zh-CN'); avail.push('zh-TW'); avail.push('ja-JP')
    var req = vec<string>.alloc(&ac.heap, '', 0)
    req.push('fr-FR'); req.push('zh-Hant-HK'); req.push('en-GB')
    var chosen = core.i18n_choose(avail, req)
    check(chosen == 1, 'lookup prefers zh primary over en when zh-Hant requested')
    var req2 = vec<string>.alloc(&ac.heap, '', 0)
    req2.push('zh-TW')
    check(core.i18n_choose(avail, req2) == 2, 'exact tag match beats prefix')
    var req3 = vec<string>.alloc(&ac.heap, '', 0)
    check(core.i18n_choose(avail, req3) == -1, 'no match returns -1')
    check(core.i18n_normalize_tag('EN_us.UTF-8') == 'en-us', 'normalize tag')
    var vars = core.fluent_pattern_vars('{ $b } { $a } { $count -> [one] { $a } *[other] { $b } }')
    check(vars.len() == 3 && vars[0] == 'a' && vars[1] == 'b' && vars[2] == 'count', 'variables sorted and unique')
    check(core.fluent_format('plain { $x } and { $y }', vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)) == 'plain {$x} and {$y}', 'missing args use CPUI placeholders')
    var numargs = vec<core.i18n_arg_t>.alloc(&ac.heap, core.i18n_arg_t{}, 0)
    numargs.push(core.i18n_arg_number('x', -12))
    check(core.fluent_format('n={ $x }', numargs) == 'n=-12', 'negative numeric substitution')
}

fn main() {
    i18n_lookup_test()
    i18n_pattern_test()
    i18n_check_test()
    i18n_fluent_v2_test()
    i18n_r2_fidelity_test()
    i18n_r4_parity_test()
    i18n_r5_lang_test()
    i18n_revision_test()
    i18n_tag_test()
    println('i18n tests:', g_pass, 'passed,', g_fail, 'failed')
}
