import cpui.core as core
import cpui.render as r
import allocator as ac

int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) {
    if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) }
}

fn find_tree_id(core.access_tree_t tree, u64 id):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].id == id { return i }
        i += 1
    }
    return -1
}

fn find_tree_label(core.access_tree_t tree, string label):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].has_label && tree.nodes[i].label == label { return i }
        i += 1
    }
    return -1
}

fn find_tree_value(core.access_tree_t tree, string value):int {
    var i = 0
    for i < tree.nodes.len() {
        if tree.nodes[i].has_value && tree.nodes[i].value == value { return i }
        i += 1
    }
    return -1
}

fn i18n_builtin_widgets_test() {
    var tr = core.translations_new()
    tr = tr.add('en-US', 'app_title = Settings\nsave = Save').add('zh-CN', 'app_title = 设置\nsave = 保存')
    var pref = vec<string>.alloc(&ac.heap, '', 0)
    pref.push('en-US')
    var st = core.i18n_ui_new(tr, pref, 9)
    var ui = core.ui_core_new(core.theme_light(true))
    ui.begin_frame(0.0)
    ui.begin_build(260.0 as f32, 180.0 as f32)
    var title = st.i18n_ui_title(&ui, 'app_title')
    ui.text_place(title)
    var btn = st.i18n_ui_button(&ui, 'save')
    var bresp = ui.button_place(btn)
    var okb = st.i18n_ui_ok_button(&ui)
    ui.button_place(okb)
    var canb = st.i18n_ui_cancel_button(&ui)
    ui.button_place(canb)
    var clr = st.i18n_ui_clear_button(&ui)
    ui.button_place(clr)
    check(ui.end_build(), 'localized builtin frame build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
    check(ui.text_slice(title.spec.text) == 'Settings' && ui.text_slice(btn.text) == 'Save', 'message title/button localized en')
    check(ui.text_slice(okb.text) == 'OK' && ui.text_slice(canb.text) == 'Cancel' && ui.text_slice(clr.text) == 'Clear', 'framework button labels en')
    check(st.set_language('zh-CN'), 'switch builtin locale to zh-CN')
    ui.begin_frame(0.016)
    ui.begin_build(260.0 as f32, 180.0 as f32)
    var title2 = st.i18n_ui_title(&ui, 'app_title')
    ui.text_place(title2)
    var btn2 = st.i18n_ui_button(&ui, 'save')
    ui.button_place(btn2)
    var okb2 = st.i18n_ui_ok_button(&ui)
    ui.button_place(okb2)
    var canb2 = st.i18n_ui_cancel_button(&ui)
    ui.button_place(canb2)
    var clr2 = st.i18n_ui_clear_button(&ui)
    ui.button_place(clr2)
    var sbtn = st.i18n_ui_search_button(&ui)
    ui.button_place(sbtn)
    var txt = st.i18n_ui_no_results_text(&ui)
    ui.text_place(txt)
    check(ui.end_build(), 'localized builtin frame 2 build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
    check(ui.text_slice(title2.spec.text) == '设置' && ui.text_slice(btn2.text) == '保存', 'message title/button localized zh-CN')
    check(ui.text_slice(okb2.text) == '确定' && ui.text_slice(canb2.text) == '取消' && ui.text_slice(clr2.text) == '清除', 'framework button labels zh-CN')
    check(ui.text_slice(sbtn.text) == '搜索…' && ui.text_slice(txt.spec.text) == '没有匹配的选项', 'framework search/no-results labels zh-CN')
}

fn example_app_i18n_test() {
    var s = core.example_app_state_t{}
    var app = core.example_app_new(&s as anyptr)
    var ui = core.ui_core_new(core.theme_light(true))
    var req = core.app_runner_requests_t{}
    ui.begin_frame(0.0)
    ui.begin_build(240.0 as f32, 160.0 as f32)
    app.ui_fn(app.state, &ui, &req)
    check(ui.end_build(), 'example app localized frame build')
    check(ui.layout_and_publish(1.0 as f32), 'example app localized layout')
    ui.end_frame()
    ui.ctx.finish_output()
    var tree = ui.accessibility()
    check(find_tree_label(tree, 'Example') >= 0, 'example title label in access tree')
    check(find_tree_label(tree, 'Click') >= 0, 'example button label in access tree')
    check(find_tree_label(tree, 'Option') >= 0, 'example checkbox label in access tree')
    check(s.i18n_ui.set_language('zh-CN'), 'example switch locale zh-CN')
    ui.begin_frame(0.016)
    ui.begin_build(240.0 as f32, 160.0 as f32)
    app.ui_fn(app.state, &ui, &req)
    check(ui.end_build(), 'example app zh frame build')
    ui.layout_and_publish(1.0 as f32)
    ui.end_frame()
    ui.ctx.finish_output()
    var tree2 = ui.accessibility()
    check(find_tree_label(tree2, '示例') >= 0 && find_tree_label(tree2, '点击') >= 0 && find_tree_label(tree2, '选项') >= 0, 'example labels localized zh-CN')
}

fn main() {
    i18n_builtin_widgets_test()
    example_app_i18n_test()
    println('access_i18n_widgets tests:', g_pass, 'passed,', g_fail, 'failed')
}
