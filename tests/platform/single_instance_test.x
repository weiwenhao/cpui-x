#!target darwin

import allocator as ac
import cpui.src.core
import cpui.src.desktop
import cpui.src.testkit as tk

// Port of cpui-desktop/src/single_instance/tests.rs.

#linkid getpid
fn t_getpid():i32
#linkid creat
fn t_creat(anyptr path, u16 mode):i32
#linkid close
fn t_close(i32 fd):i32
#linkid access
fn t_access(anyptr path, i32 mode):i32

int g_woken = 0

fn woke():void {
    g_woken += 1
}

// A name no other test, and no other run, uses.
fn unique(string name):string {
    return tk.cat3(tk.cat('cpui.test.', name), '.', tk.itoa(t_getpid() as int))
}

fn args(string a, string b):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    out.push(a)
    out.push(b)
    return out
}

fn one(string a):vec<string> {
    var out = vec<string>.alloc(&ac.heap, '', 0)
    out.push(a)
    return out
}

fn none():vec<string> {
    return vec<string>.alloc(&ac.heap, '', 0)
}

fn a_later_launch_hands_over_its_arguments_and_the_name_is_free_once_the_instance_is_dropped() {
    var id = unique('hand-over')
    var got = desktop.single_instance_acquire_with(id, one('first'))
    tk.check(got.kind == desktop.SI_HELD, 'hand over: the first holds the instance')
    var first = got.instance
    first.wake_with(core.waker_new(woke))
    // Two launches, handing over in turn, the second with the desktop's token.
    var a = desktop.single_instance_acquire_with_token(id, args('a.txt', 'b c.txt'), false, '')
    tk.check(a.kind == desktop.SI_FORWARDED, 'hand over: the first launch is forwarded')
    var b = desktop.single_instance_acquire_with_token(id, args('--new', ''), true, 't0k3n')
    tk.check(b.kind == desktop.SI_FORWARDED, 'hand over: the second launch is forwarded')
    var acts = first.activations()
    tk.check(acts.len() == 2, 'hand over: two activations')
    if acts.len() == 2 {
        tk.check(acts[0].args.len() == 2 && acts[0].args[0] == 'a.txt' && acts[0].args[1] == 'b c.txt', 'hand over: the first arguments')
        tk.check(acts[1].args.len() == 2 && acts[1].args[0] == '--new' && acts[1].args[1] == '', 'hand over: the second arguments')
        tk.check(!acts[0].has_token, 'hand over: no token')
        tk.check(acts[1].has_token && acts[1].token == 't0k3n', 'hand over: the token')
        tk.check(acts[0].cwd.len() > 0 && acts[0].cwd[0] == (47 as u8), 'hand over: the working directory')
    }
    tk.check(g_woken == 2, tk.cat('hand over: woken twice, ', tk.itoa(g_woken)))
    // Taken once: the next call has nothing, and first's own arguments never arrive.
    tk.check(first.activations().len() == 0, 'hand over: taken once')
    first.drop()
    var again = desktop.single_instance_acquire_with(id, none())
    tk.check(again.kind == desktop.SI_HELD, 'hand over: the name is free once dropped')
    again.instance.drop()
}

fn a_message_keeps_any_text_and_is_refused_when_it_is_not_whole() {
    // Text the system holds as bytes is not always UTF-8.
    var odd_bytes = vec<u8>.alloc(&ac.heap, 0 as u8, 0)
    odd_bytes.push(102 as u8)
    odd_bytes.push(255 as u8)
    odd_bytes.push(254 as u8)
    var odd = string.alloc(&ac.heap, &odd_bytes[0] as anyptr, 3)
    var list = vec<string>.alloc(&ac.heap, '', 0)
    list.push(odd)
    list.push('日本語')
    list.push('')
    var (ok, message) = desktop.single_instance_encode(true, 'token 日本', 'work', list)
    tk.check(ok, 'message: encoded')
    var body_len = message.len() - desktop.SI_HEADER
    tk.check(desktop.single_instance_body_len(&message[0] as anyptr) == body_len, 'message: the header gives the body length')
    var body = (&message[0] as anyptr as int + desktop.SI_HEADER) as anyptr
    var (whole, activation) = desktop.single_instance_decode(body, body_len)
    tk.check(whole && activation.args.len() == 3 && activation.args[0] == odd && activation.args[1] == '日本語' && activation.args[2] == '' && activation.cwd == 'work', 'message: any text is kept')
    tk.check(activation.has_token && activation.token == 'token 日本', 'message: the token is kept')
    // Cut short, with a stray byte after it, or announced longer than any message.
    var (cut, a1) = desktop.single_instance_decode(body, body_len - 1)
    tk.check(!cut, 'message: cut short is refused')
    message.push(0 as u8)
    var (stray, a2) = desktop.single_instance_decode((&message[0] as anyptr as int + desktop.SI_HEADER) as anyptr, body_len + 1)
    tk.check(!stray, 'message: a stray byte is refused')
    [u8; 8] foreign = []
    var i = 0
    for i < 8 {
        foreign[i] = message[i]
        i += 1
    }
    foreign[0] = foreign[0] ^ (1 as u8)
    tk.check(desktop.single_instance_body_len(&foreign[0] as anyptr) == -1, 'message: a foreign header is refused')
    foreign[0] = message[0]
    foreign[4] = 255 as u8
    foreign[5] = 255 as u8
    foreign[6] = 255 as u8
    foreign[7] = 255 as u8
    tk.check(desktop.single_instance_body_len(&foreign[0] as anyptr) == -1, 'message: too long is refused')
}

fn what_a_crashed_instance_left_behind_does_not_stop_the_next() {
    var id = unique('crashed')
    var (ok, lock, socket) = desktop.single_instance_paths(id)
    tk.check(ok, 'crashed: paths')
    // The socket of an instance that died: nothing listens, and nothing holds the lock.
    var fd = t_creat(socket.to_cstr() as anyptr, 384 as u16)
    t_close(fd)
    var got = desktop.single_instance_acquire_with(id, one('x'))
    tk.check(got.kind == desktop.SI_HELD, 'crashed: the next holds the instance')
    var first = got.instance
    var launch = desktop.single_instance_acquire_with(id, one('y'))
    tk.check(launch.kind == desktop.SI_FORWARDED, 'crashed: a launch is forwarded')
    tk.check(first.activations().len() == 1, 'crashed: one activation')
    first.drop()
    // Its own socket goes with it.
    tk.check(t_access(socket.to_cstr() as anyptr, 0) != 0, 'crashed: the socket goes with it')
}

fn main() {
    a_later_launch_hands_over_its_arguments_and_the_name_is_free_once_the_instance_is_dropped()
    a_message_keeps_any_text_and_is_refused_when_it_is_not_whole()
    what_a_crashed_instance_left_behind_does_not_stop_the_next()
    tk.report('single_instance')
}
