mod render

import allocator as ac

// The interpreter's engine, a port of skrifa 0.50's outline/glyf/hint/engine (with
// graphics.rs, projection.rs, zone.rs's point moves, value_stack.rs and program.rs): it decodes
// and runs one program over the twilight zone and the glyph's zone.

pub type tth_engine_t = struct {
    // ProgramState: the font, control value and glyph programs, which is running and where.
    anyptr code0
    int len0
    anyptr code1
    int len1
    anyptr code2
    int len2
    int initial
    int current
    anyptr bc
    int bc_len
    int pc
    vec<tth_call_t> calls
    int calls_len
    // Where the instruction just decoded is.
    int ins_pc
    int ins_start
    int ins_size
    // GraphicsState.
    tth_retained_t gs
    int pv_x
    int pv_y
    int pv_axis
    int dpv_x
    int dpv_y
    int dpv_axis
    int fv_x
    int fv_y
    int fv_axis
    int fdotp
    tth_round_state_t round_state
    int rp0
    int rp1
    int rp2
    int loop_counter
    int zp0
    int zp1
    int zp2
    tth_zone_t twilight
    tth_zone_t glyph
    bool is_composite
    bool backward_compatibility
    bool is_pedantic
    bool did_iup_x
    bool did_iup_y
    // DefinitionState: writable only while the font and control value programs run.
    vec<tth_def_t> functions
    vec<tth_def_t> instructions
    bool defs_mut
    tth_cow_t cvt
    tth_cow_t storage
    // ValueStack.
    vec<int> stack
    int sp
    // WorkBudget.
    int loop_limit
    int backward_jumps
    int loop_calls
    int skipped
    int axis_count
    font_coords_t coords
    tth_cleartype_t cleartype
    // The kind of the error that stopped the program, 0 for none.
    int err
}

// Engine::new: `point_count` is the glyph zone's, 0 for none.
fn tth_engine_new(int cvt_len, int point_count):tth_engine_t {
    var e = tth_engine_t{
        calls: vec<tth_call_t>.alloc(&ac.heap, tth_call_t{}, TTH_MAX_CALL_DEPTH),
        loop_counter: 1,
        zp0: 1,
        zp1: 1,
        zp2: 1,
        pv_x: 0x4000,
        dpv_x: 0x4000,
        fv_x: 0x4000,
        fdotp: 0x4000,
        round_state: tth_round_state_default(),
        backward_compatibility: true,
    }
    if point_count > 0 {
        var a = point_count * 10
        if a < 50 { a = 50 }
        var b = cvt_len / 10
        if b < 50 { b = 50 }
        e.loop_limit = a + b
    } else {
        e.loop_limit = 300 + 22 * cvt_len
    }
    return e
}

fn tth_engine_t.fail(*self, int kind):bool {
    if self.err == 0 { self.err = kind }
    return false
}

fn tth_engine_t.zone(*self, int z):ptr<tth_zone_t> {
    if z == 0 { return &self.twilight }
    return &self.glyph
}

fn tth_engine_t.code(*self, int program):(anyptr, int) {
    if program == TTH_FONT { return (self.code0, self.len0) }
    if program == TTH_CONTROL_VALUE { return (self.code1, self.len1) }
    return (self.code2, self.len2)
}

fn tth_engine_t.native_cleartype_x(*self):bool {
    return self.cleartype.is_native_enhanced() && self.initial == TTH_GLYPH && self.gs.target.is_smooth() && !self.backward_compatibility && self.pv_y == 0 && self.fv_y == 0
}

// ---------------------------------------------------------------------------
// value_stack.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.push(*self, int v):bool {
    if self.sp >= self.stack.len() { return self.fail(TTH_ERR_STACK_OVERFLOW) }
    self.stack[self.sp] = cff_wrap(v)
    self.sp += 1
    return true
}

// A value off the stack: 0 when empty, unless pedantic, where it is an error.
fn tth_engine_t.pop(*self):int {
    if self.sp > 0 {
        self.sp -= 1
        return self.stack[self.sp]
    }
    if self.is_pedantic { self.fail(TTH_ERR_STACK_UNDERFLOW) }
    return 0
}

fn tth_engine_t.pop_count_checked(*self):int {
    var v = self.pop()
    if v < 0 {
        if self.is_pedantic { self.fail(TTH_ERR_INVALID_STACK_VALUE) }
        return 0
    }
    return v
}

// ---------------------------------------------------------------------------
// projection.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.update_projection_state(*self) {
    var one = 0x4000
    if self.fv_x == one {
        self.fdotp = self.pv_x
    } else if self.fv_y == one {
        self.fdotp = self.pv_y
    } else {
        self.fdotp = cff_wrap(self.pv_x * self.fv_x + self.pv_y * self.fv_y) >> 14
    }
    self.pv_axis = TTH_BOTH
    if self.pv_x == one {
        self.pv_axis = TTH_X
    } else if self.pv_y == one {
        self.pv_axis = TTH_Y
    }
    self.dpv_axis = TTH_BOTH
    if self.dpv_x == one {
        self.dpv_axis = TTH_X
    } else if self.dpv_y == one {
        self.dpv_axis = TTH_Y
    }
    self.fv_axis = TTH_BOTH
    if self.fdotp == one {
        if self.fv_x == one {
            self.fv_axis = TTH_X
        } else if self.fv_y == one {
            self.fv_axis = TTH_Y
        }
    }
    var a = self.fdotp
    if a < 0 { a = -a }
    if a < 0x400 { self.fdotp = one }
}

fn tth_engine_t.project(*self, tth_point_t v1, tth_point_t v2):int {
    if self.pv_axis == TTH_X { return cff_wrap(v1.x - v2.x) }
    if self.pv_axis == TTH_Y { return cff_wrap(v1.y - v2.y) }
    return tth_dot14(cff_wrap(v1.x - v2.x), cff_wrap(v1.y - v2.y), self.pv_x, self.pv_y)
}

fn tth_engine_t.dual_project(*self, tth_point_t v1, tth_point_t v2):int {
    if self.dpv_axis == TTH_X { return cff_wrap(v1.x - v2.x) }
    if self.dpv_axis == TTH_Y { return cff_wrap(v1.y - v2.y) }
    return tth_dot14(cff_wrap(v1.x - v2.x), cff_wrap(v1.y - v2.y), self.dpv_x, self.dpv_y)
}

// ---------------------------------------------------------------------------
// graphics.rs and zone.rs: resets, bounds and moving points.
// ---------------------------------------------------------------------------

// GraphicsState::reset: all but the retained state, the zones and is_composite go back to
// their defaults.
fn tth_engine_t.reset_graphics(*self) {
    self.pv_x = 0x4000
    self.pv_y = 0
    self.dpv_x = 0x4000
    self.dpv_y = 0
    self.fv_x = 0x4000
    self.fv_y = 0
    self.fdotp = 0x4000
    self.round_state = tth_round_state_default()
    self.rp0 = 0
    self.rp1 = 0
    self.rp2 = 0
    self.loop_counter = 1
    self.zp0 = 1
    self.zp1 = 1
    self.zp2 = 1
    self.backward_compatibility = true
    self.is_pedantic = false
    self.did_iup_x = false
    self.did_iup_y = false
    self.update_projection_state()
}

fn tth_engine_t.unscaled_to_pixels(*self):int {
    if self.is_composite { return 1 << 16 }
    return self.gs.scale
}

fn tth_engine_t.in_bounds(*self, int z, int i):bool {
    var zone = self.zone(z)
    return i >= 0 && i < zone.points.len()
}

fn tth_engine_t.move_original(*self, int z, int i, int distance):bool {
    var zone = self.zone(z)
    if !zone.has_original(i) { return self.fail(TTH_ERR_INVALID_POINT) }
    if self.fv_axis == TTH_X {
        zone.original[i].x = cff_wrap(zone.original[i].x + distance)
    } else if self.fv_axis == TTH_Y {
        zone.original[i].y = cff_wrap(zone.original[i].y + distance)
    } else {
        if self.fv_x != 0 { zone.original[i].x = cff_wrap(zone.original[i].x + tth_mul_div(distance, self.fv_x, self.fdotp)) }
        if self.fv_y != 0 { zone.original[i].y = cff_wrap(zone.original[i].y + tth_mul_div(distance, self.fv_y, self.fdotp)) }
    }
    return true
}

fn tth_engine_t.move_point(*self, int z, int i, int distance):bool {
    var back_compat = self.backward_compatibility
    var back_compat_and_did_iup = back_compat && self.did_iup_x && self.did_iup_y
    var zone = self.zone(z)
    if !zone.has(i) { return self.fail(TTH_ERR_INVALID_POINT) }
    if self.fv_axis == TTH_X {
        if !back_compat { zone.points[i].x = cff_wrap(zone.points[i].x + distance) }
        if !zone.touch(i, TTH_X) { return self.fail(TTH_ERR_INVALID_POINT) }
    } else if self.fv_axis == TTH_Y {
        if !back_compat_and_did_iup { zone.points[i].y = cff_wrap(zone.points[i].y + distance) }
        if !zone.touch(i, TTH_Y) { return self.fail(TTH_ERR_INVALID_POINT) }
    } else {
        var horizontal = self.pv_y == 0
        if self.fv_x != 0 {
            if !back_compat || horizontal { zone.points[i].x = cff_wrap(zone.points[i].x + tth_mul_div(distance, self.fv_x, self.fdotp)) }
            if !zone.touch(i, TTH_X) { return self.fail(TTH_ERR_INVALID_POINT) }
        }
        if self.fv_y != 0 {
            if !back_compat_and_did_iup || horizontal { zone.points[i].y = cff_wrap(zone.points[i].y + tth_mul_div(distance, self.fv_y, self.fdotp)) }
            if !zone.touch(i, TTH_Y) { return self.fail(TTH_ERR_INVALID_POINT) }
        }
    }
    return true
}

fn tth_engine_t.move_zp2_point(*self, int i, int dx, int dy, bool do_touch):bool {
    var back_compat = self.backward_compatibility
    var back_compat_and_did_iup = back_compat && self.did_iup_x && self.did_iup_y
    var zone = self.zone(self.zp2)
    if self.fv_x != 0 {
        if !back_compat {
            if !zone.has(i) { return self.fail(TTH_ERR_INVALID_POINT) }
            zone.points[i].x = cff_wrap(zone.points[i].x + dx)
        }
        if do_touch && !zone.touch(i, TTH_X) { return self.fail(TTH_ERR_INVALID_POINT) }
    }
    if self.fv_y != 0 {
        if !back_compat_and_did_iup {
            if !zone.has(i) { return self.fail(TTH_ERR_INVALID_POINT) }
            zone.points[i].y = cff_wrap(zone.points[i].y + dy)
        }
        if do_touch && !zone.touch(i, TTH_Y) { return self.fail(TTH_ERR_INVALID_POINT) }
    }
    return true
}

// PointDisplacement: the zone and point of the reference the opcode names, and how far
// hinting moved it, along the freedom vector.
type tth_displacement_t = struct {
    bool ok
    int zone
    int point
    int dx
    int dy
}

fn tth_engine_t.point_displacement(*self, int opcode):tth_displacement_t {
    var z = self.zp1
    var p = self.rp2
    if (opcode & 1) != 0 {
        z = self.zp0
        p = self.rp1
    }
    var zone = self.zone(z)
    if !zone.has(p) || !zone.has_original(p) {
        self.fail(TTH_ERR_INVALID_POINT)
        return tth_displacement_t{}
    }
    var distance = self.project(zone.points[p], zone.original[p])
    return tth_displacement_t{
        ok: true,
        zone: z,
        point: p,
        dx: tth_mul_div(distance, self.fv_x, self.fdotp),
        dy: tth_mul_div(distance, self.fv_y, self.fdotp),
    }
}

// ---------------------------------------------------------------------------
// program.rs and decode.rs
// ---------------------------------------------------------------------------

fn tth_opcode_len(int op):int {
    if op == 0x40 { return -1 }
    if op == 0x41 { return -2 }
    if op >= 0xB0 && op <= 0xB7 { return op - 0xB0 + 2 }
    if op >= 0xB8 && op <= 0xBF { return (op - 0xB8) * 2 + 3 }
    return 1
}

fn tth_byte(anyptr base, int at):int { return *((base as int + at) as anyptr as ptr<u8>) as int }

// Decoder::decode: the next opcode, -1 at the end of the program, -2 for one cut short.
fn tth_engine_t.decode(*self):int {
    if self.pc < 0 || self.pc >= self.bc_len { return -1 }
    var op = tth_byte(self.bc, self.pc)
    var opcode_len = tth_opcode_len(op)
    var count_len = 0
    if opcode_len < 0 {
        if self.pc + 1 >= self.bc_len { return -2 }
        var inline_count = tth_byte(self.bc, self.pc + 1)
        opcode_len = -opcode_len * inline_count + 2
        count_len = 1
    }
    var next_pc = self.pc + opcode_len
    var inline_start = self.pc + 1 + count_len
    var inline_size = next_pc - inline_start
    if inline_size > 0 && inline_start + inline_size > self.bc_len { return -2 }
    self.ins_pc = self.pc
    self.ins_start = inline_start
    self.ins_size = inline_size
    self.pc += opcode_len
    return op
}

fn tth_engine_t.program_reset(*self, int program) {
    self.initial = program
    self.current = program
    var c = self.code(program)
    self.bc = c[0]
    self.bc_len = c[1]
    self.pc = 0
    self.calls_len = 0
}

fn tth_engine_t.enter(*self, tth_def_t def, int count):bool {
    if self.calls_len >= TTH_MAX_CALL_DEPTH { return self.fail(TTH_ERR_CALL_OVERFLOW) }
    self.calls[self.calls_len] = tth_call_t{caller_program: self.current, return_pc: self.pc, current_count: count, definition: def}
    self.calls_len += 1
    self.current = def.program
    var c = self.code(def.program)
    self.bc = c[0]
    self.bc_len = c[1]
    self.pc = def.start
    return true
}

fn tth_engine_t.leave(*self):bool {
    if self.calls_len == 0 { return self.fail(TTH_ERR_CALL_UNDERFLOW) }
    var top = self.calls_len - 1
    var record = self.calls[top]
    if record.current_count > 1 {
        self.calls[top].current_count = record.current_count - 1
        self.pc = record.definition.start
    } else {
        self.calls_len = top
        self.current = record.caller_program
        var c = self.code(record.caller_program)
        self.bc = c[0]
        self.bc_len = c[1]
        self.pc = record.return_pc
    }
    return true
}

// ---------------------------------------------------------------------------
// dispatch.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.run_program(*self, int program, bool is_pedantic):bool {
    self.reset(program, is_pedantic)
    return self.run()
}

fn tth_engine_t.reset(*self, int program, bool is_pedantic) {
    self.program_reset(program)
    self.reset_graphics()
    self.is_pedantic = is_pedantic
    self.backward_jumps = 0
    self.loop_calls = 0
    self.skipped = 0
    self.err = 0
    if program == TTH_FONT {
        if self.defs_mut {
            tth_def_reset(self.functions)
            tth_def_reset(self.instructions)
        }
    } else if program == TTH_CONTROL_VALUE {
        self.backward_compatibility = false
    } else {
        if (self.gs.instruct_control & 2) != 0 {
            self.gs = tth_retained_new(self.gs.scale, self.gs.ppem, self.gs.target)
        }
        if self.cleartype.is_hint_reliant {
            self.backward_compatibility = false
        } else if self.gs.target.preserve_linear() {
            self.backward_compatibility = true
        } else if self.gs.target.is_smooth() {
            self.backward_compatibility = (self.gs.instruct_control & 4) == 0
        } else {
            self.backward_compatibility = false
        }
    }
}

// The value at an address of the stack, the storage or the control values.
fn tth_word(int at):ptr<int> { return at as anyptr as ptr<int> }

// Runs the program to its end, false when it fails. Nearly all that fonts run is pushes, sums, tests, variables and
// calls, a hundred thousand of them for the glyphs of a window: what is done to the top of the stack is done here, with
// the place in the program and the stack at hand. Everything else, and every one of these that is out of the ordinary
// (too few values, a variable that is not there), is left to dispatch as it stands.
fn tth_engine_t.run(*self):bool {
    var base = 0
    if self.stack.len() > 0 { base = &self.stack[0] as anyptr as int }
    var limit = base + self.stack.len() * 8
    var top = base + self.sp * 8
    var bc = self.bc as int
    var end = bc + self.bc_len
    var pc = bc + self.pc
    var count = 0
    for true {
        if count > TTH_MAX_RUN_INSTRUCTIONS { return self.fail(TTH_ERR_BUDGET) }
        if pc < bc || pc >= end {
            self.sp = (top - base) >> 3
            return true
        }
        var op = *(pc as anyptr as ptr<u8>) as int
        var held = top - base
        count += 1
        if op >= 0xB0 {
            if op < 0xC0 {
                var values = op - 0xAF
                if op >= 0xB8 { values = op - 0xB7 }
                var size = values
                if op >= 0xB8 { size = values * 2 }
                if pc + 1 + size <= end && top + values * 8 <= limit {
                    pc += 1
                    var stop = pc + size
                    if op < 0xB8 {
                        for pc < stop {
                            *tth_word(top) = *(pc as anyptr as ptr<u8>) as int
                            top += 8
                            pc += 1
                        }
                    } else {
                        for pc < stop {
                            *tth_word(top) = (((*(pc as anyptr as ptr<u8>) as int) << 56) >> 48) | (*((pc + 1) as anyptr as ptr<u8>) as int)
                            top += 8
                            pc += 2
                        }
                    }
                    continue
                }
            }
        } else if op >= 0x60 {
            if op < 0x64 {
                if held >= 16 {
                    var b = *tth_word(top - 8)
                    var a = *tth_word(top - 16)
                    if op == 0x60 {
                        a = cff_wrap(a + b)
                    } else if op == 0x61 {
                        a = cff_wrap(a - b)
                    } else if op == 0x63 {
                        // tth_mul_div(a, b, 64) without its division.
                        a = a * b
                        if a < 0 { a = cff_wrap(-((32 - a) >> 6)) } else { a = cff_wrap((a + 32) >> 6) }
                    } else if b != 0 {
                        a = tth_mul_div_no_round(a, 64, b)
                    }
                    if op != 0x62 || b != 0 {
                        top -= 8
                        pc += 1
                        *tth_word(top - 8) = a
                        continue
                    }
                }
            } else if op < 0x67 {
                if held >= 8 {
                    var n = *tth_word(top - 8)
                    if op == 0x66 {
                        n = tth_floor(n)
                    } else if op == 0x65 || n < 0 {
                        n = cff_wrap(-n)
                    }
                    pc += 1
                    *tth_word(top - 8) = n
                    continue
                }
            } else if op == 0x8A && held >= 24 {
                var a = *tth_word(top - 8)
                *tth_word(top - 8) = *tth_word(top - 24)
                *tth_word(top - 24) = *tth_word(top - 16)
                *tth_word(top - 16) = a
                pc += 1
                continue
            }
        } else if op >= 0x40 {
            if op == 0x43 {
                if held >= 8 {
                    var i = *tth_word(top - 8)
                    if i >= 0 && i < self.storage.len() {
                        *tth_word(top - 8) = *tth_word(self.storage.at() + i * 8)
                        pc += 1
                        continue
                    }
                }
            } else if op == 0x42 {
                if held >= 16 && self.storage.use_mut {
                    var i = *tth_word(top - 16)
                    if i >= 0 && i < self.storage.len() {
                        top -= 16
                        *tth_word(self.storage.at() + i * 8) = *tth_word(top + 8)
                        pc += 1
                        continue
                    }
                }
            } else if op == 0x58 {
                if held >= 8 {
                    top -= 8
                    pc += 1
                    if *tth_word(top) != 0 { continue }
                    pc = self.skip(pc, end, true)
                    if pc < 0 { return false }
                    continue
                }
            } else if op == 0x59 {
                pc += 1
                continue
            } else if op == 0x45 {
                if held >= 8 {
                    var i = *tth_word(top - 8)
                    if i >= 0 && i < self.cvt.len() {
                        *tth_word(top - 8) = self.cvt.get(i)
                        pc += 1
                        continue
                    }
                }
            } else if op >= 0x50 && op < 0x56 {
                if held >= 16 {
                    var b = *tth_word(top - 8)
                    var a = *tth_word(top - 16)
                    var r = false
                    if op == 0x50 {
                        r = a < b
                    } else if op == 0x51 {
                        r = a <= b
                    } else if op == 0x52 {
                        r = a > b
                    } else if op == 0x53 {
                        r = a >= b
                    } else if op == 0x54 {
                        r = a == b
                    } else {
                        r = a != b
                    }
                    top -= 8
                    pc += 1
                    if r { *tth_word(top - 8) = 1 } else { *tth_word(top - 8) = 0 }
                    continue
                }
            }
        } else if op >= 0x20 {
            if op == 0x20 {
                if held >= 8 && top < limit {
                    *tth_word(top) = *tth_word(top - 8)
                    top += 8
                    pc += 1
                    continue
                }
            } else if op == 0x23 {
                if held >= 16 {
                    var a = *tth_word(top - 8)
                    *tth_word(top - 8) = *tth_word(top - 16)
                    *tth_word(top - 16) = a
                    pc += 1
                    continue
                }
            } else if op == 0x25 {
                if held >= 8 {
                    var i = *tth_word(top - 8)
                    if i >= 0 && i * 8 < held {
                        *tth_word(top - 8) = *tth_word(top - 8 - i * 8)
                        pc += 1
                        continue
                    }
                }
            } else if op == 0x21 {
                if held >= 8 {
                    top -= 8
                    pc += 1
                    continue
                }
            }
        } else if op == 0x1B {
            pc = self.skip(pc + 1, end, false)
            if pc < 0 { return false }
            continue
        }
        self.pc = pc - bc
        self.sp = (top - base) >> 3
        op = self.decode()
        if op < 0 { return self.fail(TTH_ERR_UNEXPECTED_END) }
        if !self.dispatch(op) || self.err != 0 {
            if self.err == 0 { self.err = TTH_ERR_UNEXPECTED_END }
            return false
        }
        top = base + self.sp * 8
        bc = self.bc as int
        end = bc + self.bc_len
        pc = bc + self.pc
    }
    return true
}

// The instruction `op`, by the sixteen or so it is among: a test for each of the 200 before it would take longer than most
// of them do.
fn tth_engine_t.dispatch(*self, int op):bool {
    if op >= 0xB0 { return self.do_pushes(op) }
    if op >= 0x60 {
        if op >= 0x80 { return self.do_others(op) }
        if op >= 0x70 { return self.do_deltas(op) }
        return self.do_sums(op)
    }
    if op >= 0x40 {
        if op >= 0x50 { return self.do_tests(op) }
        return self.do_values(op)
    }
    if op >= 0x30 { return self.do_points(op) }
    if op >= 0x20 { return self.do_calls(op) }
    return self.do_vectors(op)
}

fn tth_engine_t.do_vectors(*self, int op):bool {
    if op <= 0x05 { return self.op_svtca(op) }
    if op <= 0x09 { return self.op_svtl(op) }
    if op == 0x0A { return self.op_spvfs() }
    if op == 0x0B { return self.op_sfvfs() }
    if op == 0x0C { return self.push(self.pv_x) && self.push(self.pv_y) }
    if op == 0x0D { return self.push(self.fv_x) && self.push(self.fv_y) }
    if op == 0x0E {
        self.fv_x = self.pv_x
        self.fv_y = self.pv_y
        self.update_projection_state()
        return true
    }
    if op == 0x0F { return self.op_isect() }
    if op == 0x10 {
        self.rp0 = self.pop()
        return true
    }
    if op == 0x11 {
        self.rp1 = self.pop()
        return true
    }
    if op == 0x12 {
        self.rp2 = self.pop()
        return true
    }
    if op >= 0x13 && op <= 0x16 { return self.op_szp(op) }
    if op == 0x17 { return self.op_sloop() }
    if op == 0x18 {
        self.round_state.mode = TTH_ROUND_GRID
        return true
    }
    if op == 0x19 {
        self.round_state.mode = TTH_ROUND_HALF_GRID
        return true
    }
    if op == 0x1A {
        self.gs.min_distance = self.pop()
        return true
    }
    if op == 0x1B { return self.skip_on(false) }
    if op == 0x1C { return self.do_jump(true) }
    if op == 0x1D {
        self.gs.control_value_cutin = self.pop()
        return true
    }
    if op == 0x1E {
        self.gs.single_width_cutin = self.pop()
        return true
    }
    if op == 0x1F {
        var n = self.pop()
        self.gs.single_width = tth_mul(n, self.gs.scale)
        return true
    }
    return self.do_call(true, 1, op)
}

fn tth_engine_t.do_calls(*self, int op):bool {
    if op == 0x20 { return self.op_dup() }
    if op == 0x21 {
        self.pop()
        return true
    }
    if op == 0x22 {
        self.sp = 0
        return true
    }
    if op == 0x23 {
        var a = self.pop()
        var b = self.pop()
        return self.push(a) && self.push(b)
    }
    if op == 0x24 { return self.push(self.sp) }
    if op == 0x25 { return self.op_cindex() }
    if op == 0x26 { return self.op_mindex() }
    if op == 0x27 { return self.op_alignpts() }
    if op == 0x29 { return self.op_utp() }
    if op == 0x2A { return self.op_loopcall() }
    if op == 0x2B {
        var f = self.pop()
        return self.do_call(false, 1, f)
    }
    if op == 0x2C {
        var f = self.pop()
        return self.do_def(false, f)
    }
    if op == 0x2D { return self.leave() }
    if op == 0x2E || op == 0x2F { return self.op_mdap(op) }
    return self.do_call(true, 1, op)
}

fn tth_engine_t.do_points(*self, int op):bool {
    if op == 0x30 || op == 0x31 { return self.op_iup(op) }
    if op == 0x32 || op == 0x33 { return self.op_shp(op) }
    if op == 0x34 || op == 0x35 { return self.op_shc(op) }
    if op == 0x36 || op == 0x37 { return self.op_shz(op) }
    if op == 0x38 { return self.op_shpix() }
    if op == 0x39 { return self.op_ip() }
    if op == 0x3A || op == 0x3B { return self.op_msirp(op) }
    if op == 0x3C { return self.op_alignrp() }
    if op == 0x3D {
        self.round_state.mode = TTH_ROUND_DOUBLE_GRID
        return true
    }
    if op == 0x3E || op == 0x3F { return self.op_miap(op) }
    return self.do_call(true, 1, op)
}

fn tth_engine_t.do_values(*self, int op):bool {
    if op == 0x40 || op == 0x41 { return self.op_push(op) }
    if op == 0x42 {
        var value = self.pop()
        var location = self.pop()
        if !self.storage.has(location) {
            if self.is_pedantic { return self.fail(TTH_ERR_INVALID_STORAGE) }
            if !self.storage.use_mut { self.storage.set(-1, 0) }
            return true
        }
        self.storage.set(location, value)
        return true
    }
    if op == 0x43 {
        var location = self.pop()
        if !self.storage.has(location) {
            if self.is_pedantic { return self.fail(TTH_ERR_INVALID_STORAGE) }
            return self.push(0)
        }
        return self.push(self.storage.get(location))
    }
    if op == 0x44 {
        var value = self.pop()
        var location = self.pop()
        if !self.cvt.has(location) {
            if self.is_pedantic { return self.fail(TTH_ERR_INVALID_CVT) }
            if !self.cvt.use_mut { self.cvt.set(-1, 0) }
            return true
        }
        self.cvt.set(location, value)
        return true
    }
    if op == 0x45 {
        var location = self.pop()
        if !self.cvt.has(location) {
            if self.is_pedantic { return self.fail(TTH_ERR_INVALID_CVT) }
            return self.push(0)
        }
        return self.push(self.cvt.get(location))
    }
    if op == 0x46 || op == 0x47 { return self.op_gc(op) }
    if op == 0x48 { return self.op_scfs() }
    if op == 0x49 || op == 0x4A { return self.op_md(op) }
    if op == 0x4B { return self.push(self.gs.ppem) }
    if op == 0x4C {
        var mps = self.gs.ppem * 64
        if mps > 0x7FFFFFFF { mps = 0x7FFFFFFF }
        return self.push(mps)
    }
    if op == 0x4D {
        self.gs.auto_flip = true
        return true
    }
    if op == 0x4E {
        self.gs.auto_flip = false
        return true
    }
    if op == 0x4F {
        self.pop()
        return true
    }
    return self.do_call(true, 1, op)
}

fn tth_engine_t.do_tests(*self, int op):bool {
    if op >= 0x50 && op <= 0x55 { return self.op_compare(op) }
    if op == 0x56 || op == 0x57 {
        var e1 = self.pop()
        var odd = (self.round_state.round(e1) & 64) == 64
        if op == 0x57 { odd = !odd }
        if odd { return self.push(1) }
        return self.push(0)
    }
    if op == 0x58 { return self.op_if() }
    if op == 0x59 { return true }
    if op == 0x5A || op == 0x5B {
        var b = self.pop()
        var a = self.pop()
        var r = false
        if op == 0x5A { r = a != 0 && b != 0 } else { r = a != 0 || b != 0 }
        if r { return self.push(1) }
        return self.push(0)
    }
    if op == 0x5C {
        if self.pop() == 0 { return self.push(1) }
        return self.push(0)
    }
    if op == 0x5D { return self.op_deltap(0) }
    if op == 0x5E {
        self.gs.delta_base = self.pop() & 0xFFFF
        return true
    }
    if op == 0x5F {
        var n = self.pop()
        if n < 0 || n > 6 { return self.fail(TTH_ERR_INVALID_STACK_VALUE) }
        self.gs.delta_shift = n
        return true
    }
    return self.do_call(true, 1, op)
}

fn tth_engine_t.do_sums(*self, int op):bool {
    if op >= 0x60 && op <= 0x63 { return self.op_arith(op) }
    if op >= 0x64 && op <= 0x67 {
        var n = self.pop()
        var r = 0
        if op == 0x64 {
            r = n
            if r < 0 { r = cff_wrap(-r) }
        } else if op == 0x65 {
            r = cff_wrap(-n)
        } else if op == 0x66 {
            r = tth_floor(n)
        } else {
            r = tth_ceil(n)
        }
        return self.push(r)
    }
    if op >= 0x68 && op <= 0x6B {
        var native = self.native_cleartype_x()
        var n1 = self.pop()
        if native { return self.push(n1) }
        return self.push(self.round_state.round(n1))
    }
    if op >= 0x6C && op <= 0x6F { return true }
    return self.do_call(true, 1, op)
}

fn tth_engine_t.do_deltas(*self, int op):bool {
    if op == 0x70 {
        var value = self.pop()
        var location = self.pop()
        if !self.cvt.has(location) {
            if self.is_pedantic { return self.fail(TTH_ERR_INVALID_CVT) }
            if !self.cvt.use_mut { self.cvt.set(-1, 0) }
            return true
        }
        self.cvt.set(location, tth_mul(value, self.gs.scale))
        return true
    }
    if op == 0x71 { return self.op_deltap(16) }
    if op == 0x72 { return self.op_deltap(32) }
    if op == 0x73 { return self.op_deltac(0) }
    if op == 0x74 { return self.op_deltac(16) }
    if op == 0x75 { return self.op_deltac(32) }
    if op == 0x76 {
        var n = self.pop()
        self.super_round(0x4000, n)
        self.round_state.mode = TTH_ROUND_SUPER
        return true
    }
    if op == 0x77 {
        var n = self.pop()
        self.super_round(0x2D41, n)
        self.round_state.mode = TTH_ROUND_SUPER45
        return true
    }
    if op == 0x78 {
        var e = self.pop()
        return self.do_jump(e != 0)
    }
    if op == 0x79 {
        var e = self.pop()
        return self.do_jump(e == 0)
    }
    if op == 0x7A {
        self.round_state.mode = TTH_ROUND_OFF
        return true
    }
    if op == 0x7C {
        self.round_state.mode = TTH_ROUND_UP
        return true
    }
    if op == 0x7D {
        self.round_state.mode = TTH_ROUND_DOWN
        return true
    }
    if op == 0x7E {
        self.pop()
        return true
    }
    if op == 0x7F { return true }
    return self.do_call(true, 1, op)
}

fn tth_engine_t.do_others(*self, int op):bool {
    if op == 0x80 { return self.op_flippt() }
    if op == 0x81 { return self.set_on_curve_for_range(true) }
    if op == 0x82 { return self.set_on_curve_for_range(false) }
    // SCANCTRL and SCANTYPE tell a rasterizer how to fill gaps; these outlines are filled by coverage.
    if op == 0x85 || op == 0x8D {
        self.pop()
        return true
    }
    if op == 0x86 || op == 0x87 { return self.op_sdpvtl(op) }
    if op == 0x88 { return self.op_getinfo() }
    if op == 0x89 {
        var opcode = self.pop()
        return self.do_def(true, opcode)
    }
    if op == 0x8A {
        var a = self.pop()
        var b = self.pop()
        var c = self.pop()
        return self.push(b) && self.push(a) && self.push(c)
    }
    if op == 0x8B || op == 0x8C {
        var b = self.pop()
        var a = self.pop()
        if (op == 0x8B) == (a > b) { return self.push(a) }
        return self.push(b)
    }
    if op == 0x8E { return self.op_instctrl() }
    if op == 0x91 {
        if self.axis_count != 0 {
            var i = 0
            for i < self.axis_count {
                var c = 0
                if i < self.coords.count { c = self.coords.v[i] as int }
                if !self.push(c) { return false }
                i += 1
            }
            return true
        }
        return self.do_call(true, 1, 0x91)
    }
    if op == 0x92 {
        if self.axis_count != 0 { return self.push(17) }
        return self.do_call(true, 1, 0x92)
    }
    return self.do_call(true, 1, op)
}

fn tth_engine_t.do_pushes(*self, int op):bool {
    if op >= 0xE0 { return self.op_mirp(op) }
    if op >= 0xC0 { return self.op_mdrp(op) }
    if op >= 0xB0 { return self.op_push(op) }
    return self.do_call(true, 1, op)
}

// ---------------------------------------------------------------------------
// engine/graphics.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.op_svtca(*self, int opcode):bool {
    var x = (opcode & 1) << 14
    var y = x ^ 0x4000
    if opcode < 4 {
        self.pv_x = x
        self.pv_y = y
        self.dpv_x = x
        self.dpv_y = y
    }
    if (opcode & 2) == 0 {
        self.fv_x = x
        self.fv_y = y
    }
    self.update_projection_state()
    return true
}

fn tth_line_vector(tth_point_t p1, tth_point_t p2, bool is_parallel):tth_point_t {
    var a = cff_wrap(p1.x - p2.x)
    var b = cff_wrap(p1.y - p2.y)
    if a == 0 && b == 0 {
        a = 0x4000
    } else if !is_parallel {
        var c = b
        b = a
        a = cff_wrap(-c)
    }
    return tth_normalize14(a, b)
}

fn tth_engine_t.op_svtl(*self, int opcode):bool {
    var index1 = self.pop()
    var index2 = self.pop()
    var is_parallel = (opcode & 1) == 0
    var z1 = self.zone(self.zp1)
    var z2 = self.zone(self.zp2)
    if !z1.has(index2) || !z2.has(index1) { return self.fail(TTH_ERR_INVALID_POINT) }
    var v = tth_line_vector(z1.points[index2], z2.points[index1], is_parallel)
    if opcode < 8 {
        self.pv_x = v.x
        self.pv_y = v.y
        self.dpv_x = v.x
        self.dpv_y = v.y
    } else {
        self.fv_x = v.x
        self.fv_y = v.y
    }
    self.update_projection_state()
    return true
}

fn tth_engine_t.op_sdpvtl(*self, int opcode):bool {
    var index1 = self.pop()
    var index2 = self.pop()
    var is_parallel = (opcode & 1) == 0
    var z1 = self.zone(self.zp1)
    var z2 = self.zone(self.zp2)
    if !z1.has_original(index2) || !z2.has_original(index1) { return self.fail(TTH_ERR_INVALID_POINT) }
    var d = tth_line_vector(z1.original[index2], z2.original[index1], is_parallel)
    self.dpv_x = d.x
    self.dpv_y = d.y
    if !z1.has(index2) || !z2.has(index1) { return self.fail(TTH_ERR_INVALID_POINT) }
    var p = tth_line_vector(z1.points[index2], z2.points[index1], is_parallel)
    self.pv_x = p.x
    self.pv_y = p.y
    self.update_projection_state()
    return true
}

// The low 16 bits of a value, signed.
fn tth_i16(int v):int {
    var w = v & 0xFFFF
    if w >= 0x8000 { return w - 0x10000 }
    return w
}

fn tth_engine_t.op_spvfs(*self):bool {
    var y = tth_i16(self.pop())
    var x = tth_i16(self.pop())
    var vx = self.pv_x
    var vy = self.pv_y
    if x != 0 || y != 0 {
        var v = tth_normalize14(x, y)
        vx = v.x
        vy = v.y
    }
    self.pv_x = vx
    self.pv_y = vy
    self.dpv_x = vx
    self.dpv_y = vy
    self.update_projection_state()
    return true
}

fn tth_engine_t.op_sfvfs(*self):bool {
    var y = tth_i16(self.pop())
    var x = tth_i16(self.pop())
    if x != 0 || y != 0 {
        var v = tth_normalize14(x, y)
        self.fv_x = v.x
        self.fv_y = v.y
    }
    self.update_projection_state()
    return true
}

fn tth_engine_t.op_szp(*self, int op):bool {
    var n = self.pop()
    if n != 0 && n != 1 { return self.fail(TTH_ERR_INVALID_ZONE) }
    if op == 0x13 {
        self.zp0 = n
    } else if op == 0x14 {
        self.zp1 = n
    } else if op == 0x15 {
        self.zp2 = n
    } else {
        self.zp0 = n
        self.zp1 = n
        self.zp2 = n
    }
    return true
}

fn tth_engine_t.super_round(*self, int grid_period, int selector) {
    var period = self.round_state.period
    var s = selector & 0xC0
    if s == 0 {
        period = grid_period / 2
    } else if s == 0x40 {
        period = grid_period
    } else if s == 0x80 {
        period = grid_period * 2
    } else {
        period = grid_period
    }
    var phase = 0
    var p = selector & 0x30
    if p == 0x10 {
        phase = period / 4
    } else if p == 0x20 {
        phase = period / 2
    } else if p == 0x30 {
        phase = period * 3 / 4
    }
    var threshold = 0
    if (selector & 0x0F) == 0 {
        threshold = period - 1
    } else {
        threshold = ((selector & 0x0F) - 4) * period / 8
    }
    self.round_state.period = period >> 8
    self.round_state.phase = phase >> 8
    self.round_state.threshold = threshold >> 8
}

fn tth_engine_t.op_sloop(*self):bool {
    var n = self.pop()
    if n < 0 { return self.fail(TTH_ERR_NEGATIVE_LOOP) }
    if n > 0xFFFF { n = 0xFFFF }
    self.loop_counter = n
    return true
}

fn tth_engine_t.op_instctrl(*self):bool {
    var selector = tth_u32(self.pop())
    var value = tth_u32(self.pop())
    if selector < 1 || selector > 3 { return true }
    var flag = 1 << (selector - 1)
    if value != 0 && value != flag { return true }
    if selector == 3 && self.gs.target.preserve_linear() { return true }
    if self.initial == TTH_CONTROL_VALUE {
        self.gs.instruct_control = (self.gs.instruct_control & ~flag) | value
    } else if self.initial == TTH_GLYPH && selector == 3 {
        self.backward_compatibility = value != 4
    }
    return true
}

// ---------------------------------------------------------------------------
// engine/stack.rs, arith.rs, logical.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.op_dup(*self):bool {
    if self.sp > 0 { return self.push(self.stack[self.sp - 1]) }
    if self.is_pedantic { return self.fail(TTH_ERR_STACK_UNDERFLOW) }
    return self.push(0)
}

fn tth_engine_t.op_cindex(*self):bool {
    if self.sp == 0 { return self.fail(TTH_ERR_STACK_UNDERFLOW) }
    var top = self.sp - 1
    var index = self.stack[top]
    if index < 0 || index > top { return self.fail(TTH_ERR_STACK_UNDERFLOW) }
    self.stack[top] = self.stack[top - index]
    return true
}

fn tth_engine_t.op_mindex(*self):bool {
    if self.sp == 0 { return self.fail(TTH_ERR_STACK_UNDERFLOW) }
    var top = self.sp - 1
    var index = self.stack[top]
    if index < 0 || index > top { return self.fail(TTH_ERR_STACK_UNDERFLOW) }
    var element = top - index
    if top == 0 { return self.fail(TTH_ERR_STACK_UNDERFLOW) }
    var new_top = top - 1
    var value = self.stack[element]
    var i = element
    for i + 1 < self.sp {
        self.stack[i] = self.stack[i + 1]
        i += 1
    }
    self.stack[new_top] = value
    self.sp -= 1
    return true
}

fn tth_engine_t.op_push(*self, int op):bool {
    var words = (op >= 0xB8 && op <= 0xBF) || op == 0x41
    var count = self.ins_size
    if words { count = self.ins_size / 2 }
    if self.sp + count > self.stack.len() { return self.fail(TTH_ERR_STACK_OVERFLOW) }
    var i = 0
    for i < count {
        var v = 0
        if words {
            v = tth_i16((tth_byte(self.bc, self.ins_start + i * 2) << 8) | tth_byte(self.bc, self.ins_start + i * 2 + 1))
        } else {
            v = tth_byte(self.bc, self.ins_start + i)
        }
        self.stack[self.sp + i] = v
        i += 1
    }
    self.sp += count
    return true
}

fn tth_engine_t.op_arith(*self, int op):bool {
    var b = self.pop()
    var a = self.pop()
    if op == 0x60 { return self.push(cff_wrap(a + b)) }
    if op == 0x61 { return self.push(cff_wrap(a - b)) }
    if op == 0x62 {
        if b == 0 { return self.fail(TTH_ERR_DIVIDE_BY_ZERO) }
        return self.push(tth_mul_div_no_round(a, 64, b))
    }
    return self.push(tth_mul_div(a, b, 64))
}

fn tth_engine_t.op_compare(*self, int op):bool {
    var b = self.pop()
    var a = self.pop()
    var r = false
    if op == 0x50 {
        r = a < b
    } else if op == 0x51 {
        r = a <= b
    } else if op == 0x52 {
        r = a > b
    } else if op == 0x53 {
        r = a >= b
    } else if op == 0x54 {
        r = a == b
    } else {
        r = a != b
    }
    if r { return self.push(1) }
    return self.push(0)
}

// ---------------------------------------------------------------------------
// engine/control_flow.rs
// ---------------------------------------------------------------------------

// Where the program goes on after what an untrue IF passes over, to its ELSE or its EIF, or after what an ELSE does, to
// the EIF; -1 when the program ends before that or the budget does. `pc` and `end` are addresses.
fn tth_engine_t.skip(*self, int pc, int end, bool to_else):int {
    var depth = 1
    var skipped = self.skipped
    for pc < end {
        var op = *(pc as anyptr as ptr<u8>) as int
        var size = 1
        if op >= 0xB0 {
            if op < 0xB8 { size = op - 0xAE } else if op < 0xC0 { size = (op - 0xB8) * 2 + 3 }
        } else if op == 0x40 || op == 0x41 {
            if pc + 1 >= end { break }
            size = (*((pc + 1) as anyptr as ptr<u8>) as int) * (op - 0x3F) + 2
        }
        if size > 1 && pc + size > end { break }
        pc += size
        skipped += 1
        if skipped > TTH_MAX_RUN_INSTRUCTIONS {
            self.fail(TTH_ERR_BUDGET)
            return -1
        }
        var done = false
        if op == 0x58 {
            depth += 1
        } else if op == 0x59 {
            depth -= 1
            done = depth == 0
        } else if op == 0x1B {
            done = to_else && depth == 1
        }
        if done {
            self.skipped = skipped
            return pc
        }
    }
    self.fail(TTH_ERR_UNEXPECTED_END)
    return -1
}

fn tth_engine_t.op_if(*self):bool {
    if self.pop() != 0 { return true }
    return self.skip_on(true)
}

// The same from and to self.pc.
fn tth_engine_t.skip_on(*self, bool to_else):bool {
    var bc = self.bc as int
    var pc = self.skip(bc + self.pc, bc + self.bc_len, to_else)
    if pc < 0 { return false }
    self.pc = pc - bc
    return true
}

fn tth_engine_t.do_jump(*self, bool cond):bool {
    var jump_offset = cff_wrap(self.pop() - 1)
    if cond {
        if jump_offset < 0 {
            if jump_offset == -1 { return self.fail(TTH_ERR_INVALID_JUMP) }
            self.backward_jumps += 1
            if self.backward_jumps > self.loop_limit { return self.fail(TTH_ERR_BUDGET) }
        }
        self.pc = self.pc + jump_offset
    }
    return true
}

// ---------------------------------------------------------------------------
// engine/definition.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.op_loopcall(*self):bool {
    var f = self.pop()
    var count = self.pop()
    if count > 0 {
        self.loop_calls += count
        if self.loop_calls > self.loop_limit { return self.fail(TTH_ERR_BUDGET) }
        return self.do_call(false, count, f)
    }
    return true
}

fn tth_engine_t.do_def(*self, bool instruction, int key):bool {
    if self.initial == TTH_GLYPH || !self.defs_mut { return self.fail(TTH_ERR_DEFINITION_IN_GLYPH) }
    var defs = self.functions
    if instruction { defs = self.instructions }
    var ix = tth_def_allocate(defs, key)
    if ix < 0 { return self.fail(TTH_ERR_TOO_MANY_DEFINITIONS) }
    var start = self.pc
    for true {
        var op = self.decode()
        if op == -1 { break }
        if op == -2 { return self.fail(TTH_ERR_UNEXPECTED_END) }
        if op == 0x2C || op == 0x89 { return self.fail(TTH_ERR_NESTED_DEFINITION) }
        if op == 0x2D {
            var end = self.ins_pc + 1
            if self.is_pedantic && end - start > TTH_MAX_DEFINITION_SIZE {
                defs[ix] = tth_def_t{}
                return self.fail(TTH_ERR_DEFINITION_TOO_LARGE)
            }
            defs[ix] = tth_def_t{start: start, end: end, key: key, program: self.current, active: true}
            return true
        }
    }
    return self.fail(TTH_ERR_UNEXPECTED_END)
}

fn tth_engine_t.do_call(*self, bool instruction, int count, int key):bool {
    if count == 0 { return true }
    var defs = self.functions
    if instruction { defs = self.instructions }
    var ix = tth_def_get(defs, key)
    if ix < 0 {
        if instruction { return self.fail(TTH_ERR_UNHANDLED_OPCODE) }
        return self.fail(TTH_ERR_INVALID_DEFINITION)
    }
    return self.enter(defs[ix], count)
}

// ---------------------------------------------------------------------------
// engine/misc.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.op_getinfo(*self):bool {
    var selector = self.pop()
    var result = 0
    if (selector & 1) != 0 { result = 40 }
    if (selector & 2) != 0 && self.gs.is_rotated { result = result | (1 << 8) }
    if (selector & 4) != 0 && self.gs.is_stretched { result = result | (1 << 9) }
    if (selector & 8) != 0 && self.axis_count != 0 { result = result | (1 << 10) }
    if self.gs.target.is_smooth() {
        if (selector & (1 << 6)) != 0 { result = result | (1 << 13) }
        if (selector & (1 << 8)) != 0 && self.gs.target.is_vertical_lcd() { result = result | (1 << 15) }
        if (selector & (1 << 10)) != 0 { result = result | (1 << 17) }
        if (selector & (1 << 11)) != 0 && self.gs.target.symmetric() && self.cleartype.symmetric_smoothing() { result = result | (1 << 18) }
        if (selector & (1 << 12)) != 0 && self.gs.target.is_grayscale_cleartype() { result = result | (1 << 19) }
    }
    return self.push(result)
}

// ---------------------------------------------------------------------------
// engine/delta.rs
// ---------------------------------------------------------------------------

fn tth_delta_amount(int b_in, int shift):int {
    var b = (b_in & 0xF) - 8
    if b >= 0 { b += 1 }
    return b * (1 << (6 - shift))
}

fn tth_engine_t.op_deltap(*self, int extra):bool {
    var ppem = self.gs.ppem
    var point_count = self.zone(self.zp0).points.len()
    var n = self.pop_count_checked()
    if n > self.sp / 2 { n = self.sp / 2 }
    var bias = extra + self.gs.delta_base
    var back_compat = self.backward_compatibility
    var did_iup = self.did_iup_x && self.did_iup_y
    var k = 0
    for k < n {
        var point_ix = self.pop()
        var b = self.pop()
        k += 1
        if point_ix < 0 || point_ix >= point_count { continue }
        var c = ((tth_u32(b) & 0xF0) >> 4) + bias
        if ppem == c {
            var distance = tth_delta_amount(b, self.gs.delta_shift)
            if back_compat {
                var moves = false
                if !did_iup {
                    if self.is_composite && self.fv_y != 0 {
                        moves = true
                    } else {
                        moves = self.zone(self.zp0).is_touched(point_ix, TTH_Y)
                    }
                }
                if moves && !self.move_point(self.zp0, point_ix, distance) { return false }
            } else {
                if !self.move_point(self.zp0, point_ix, distance) { return false }
            }
        }
    }
    return true
}

fn tth_engine_t.op_deltac(*self, int extra):bool {
    var ppem = self.gs.ppem
    var n = self.pop_count_checked()
    if n > self.sp / 2 { n = self.sp / 2 }
    var bias = extra + self.gs.delta_base
    var k = 0
    for k < n {
        var cvt_ix = self.pop()
        var b = self.pop()
        k += 1
        var c = ((tth_u32(b) & 0xF0) >> 4) + bias
        if ppem == c {
            var amount = tth_delta_amount(b, self.gs.delta_shift)
            if !self.cvt.has(cvt_ix) { return self.fail(TTH_ERR_INVALID_CVT) }
            var value = self.cvt.get(cvt_ix)
            self.cvt.set(cvt_ix, value + amount)
        }
    }
    return true
}

// ---------------------------------------------------------------------------
// engine/data.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.op_gc(*self, int opcode):bool {
    var p = self.pop()
    var zone = self.zone(self.zp2)
    if !self.in_bounds(self.zp2, p) {
        if !self.is_pedantic { return self.push(0) }
        return self.fail(TTH_ERR_INVALID_POINT)
    }
    var value = 0
    if (opcode & 1) != 0 {
        if !zone.has_original(p) { return self.fail(TTH_ERR_INVALID_POINT) }
        value = self.dual_project(zone.original[p], tth_point_t{})
    } else {
        value = self.project(zone.points[p], tth_point_t{})
    }
    return self.push(value)
}

fn tth_engine_t.op_scfs(*self):bool {
    var value = self.pop()
    var p = self.pop()
    var zone = self.zone(self.zp2)
    if !zone.has(p) { return self.fail(TTH_ERR_INVALID_POINT) }
    var projection = self.project(zone.points[p], tth_point_t{})
    if !self.move_point(self.zp2, p, cff_wrap(value - projection)) { return false }
    if self.zp2 == 0 {
        if !self.twilight.has_original(p) { return self.fail(TTH_ERR_INVALID_POINT) }
        self.twilight.original[p] = self.twilight.points[p]
    }
    return true
}

fn tth_engine_t.op_md(*self, int opcode):bool {
    var p1 = self.pop()
    var p2 = self.pop()
    if !self.in_bounds(self.zp0, p2) || !self.in_bounds(self.zp1, p1) {
        if !self.is_pedantic { return self.push(0) }
        return self.fail(TTH_ERR_INVALID_POINT)
    }
    var z0 = self.zone(self.zp0)
    var z1 = self.zone(self.zp1)
    var distance = 0
    if (opcode & 1) != 0 {
        distance = self.project(z0.points[p2], z1.points[p1])
    } else if self.zp0 == 0 || self.zp1 == 0 {
        if !z0.has_original(p2) || !z1.has_original(p1) { return self.fail(TTH_ERR_INVALID_POINT) }
        distance = self.dual_project(z0.original[p2], z1.original[p1])
    } else {
        distance = tth_mul(self.dual_project_unscaled(z0.unscaled_at(p2), z1.unscaled_at(p1)), self.unscaled_to_pixels())
    }
    return self.push(distance)
}

fn tth_engine_t.dual_project_unscaled(*self, tth_point_t v1, tth_point_t v2):int {
    if self.dpv_axis == TTH_X { return cff_wrap(v1.x - v2.x) }
    if self.dpv_axis == TTH_Y { return cff_wrap(v1.y - v2.y) }
    return tth_dot14(cff_wrap(v1.x - v2.x), cff_wrap(v1.y - v2.y), self.dpv_x, self.dpv_y)
}

// ---------------------------------------------------------------------------
// engine/outline.rs
// ---------------------------------------------------------------------------

fn tth_engine_t.op_flippt(*self):bool {
    var count = self.loop_counter
    self.loop_counter = 1
    if self.backward_compatibility && self.did_iup_x && self.did_iup_y {
        var i = 0
        for i < count {
            self.pop()
            i += 1
        }
        return true
    }
    var i = 0
    for i < count {
        var p = self.pop()
        if p < 0 || p >= self.glyph.flags.len() { return self.fail(TTH_ERR_INVALID_POINT) }
        self.glyph.flags[p] = ((self.glyph.flags[p] as int) ^ 1) as u8
        i += 1
    }
    return true
}

fn tth_engine_t.set_on_curve_for_range(*self, bool on):bool {
    var high_point = self.pop()
    var low_point = self.pop()
    if self.backward_compatibility && self.did_iup_x && self.did_iup_y { return true }
    var high = high_point + 1
    if low_point < 0 || high_point < 0 || low_point > high || high > self.glyph.flags.len() { return self.fail(TTH_ERR_INVALID_POINT_RANGE) }
    var i = low_point
    for i < high {
        var f = self.glyph.flags[i] as int
        if on { f = f | 1 } else { f = f & ~1 }
        self.glyph.flags[i] = f as u8
        i += 1
    }
    return true
}

fn tth_engine_t.op_shp(*self, int opcode):bool {
    var d = self.point_displacement(opcode)
    if !d.ok { return false }
    var count = self.loop_counter
    self.loop_counter = 1
    var i = 0
    for i < count {
        var p = self.pop()
        if !self.move_zp2_point(p, d.dx, d.dy, true) { return false }
        i += 1
    }
    return true
}

fn tth_engine_t.op_shc(*self, int opcode):bool {
    var contour_ix = self.pop()
    var z2 = self.zone(self.zp2)
    if !self.is_pedantic && (contour_ix < 0 || contour_ix >= z2.contours.len()) { return true }
    var d = self.point_displacement(opcode)
    if !d.ok { return false }
    var start = 0
    if contour_ix != 0 {
        if contour_ix - 1 < 0 || contour_ix - 1 >= z2.contours.len() { return self.fail(TTH_ERR_INVALID_CONTOUR) }
        start = z2.contours[contour_ix - 1] + 1
    }
    var end = 0
    if self.zp2 == 0 {
        end = z2.points.len()
    } else {
        if contour_ix < 0 || contour_ix >= z2.contours.len() { return self.fail(TTH_ERR_INVALID_CONTOUR) }
        end = z2.contours[contour_ix] + 1
    }
    var i = start
    for i < end {
        if d.zone != self.zp2 || d.point != i {
            if !self.move_zp2_point(i, d.dx, d.dy, true) { return false }
        }
        i += 1
    }
    return true
}

fn tth_engine_t.op_shz(*self, int opcode):bool {
    var e = self.pop()
    if e != 0 && e != 1 { return self.fail(TTH_ERR_INVALID_ZONE) }
    var d = self.point_displacement(opcode)
    if !d.ok { return false }
    var z2 = self.zone(self.zp2)
    var end = 0
    if self.zp2 == 0 {
        end = z2.points.len()
    } else if z2.contours.len() > 0 {
        end = z2.contours[z2.contours.len() - 1] + 1
    }
    var i = 0
    for i < end {
        if d.zone != self.zp2 || i != d.point {
            if !self.move_zp2_point(i, d.dx, d.dy, false) { return false }
        }
        i += 1
    }
    return true
}

fn tth_engine_t.op_shpix(*self):bool {
    var in_twilight = self.zp0 == 0 || self.zp1 == 0 || self.zp2 == 0
    var amount = self.pop()
    var dx = tth_mul14(amount, self.fv_x)
    var dy = tth_mul14(amount, self.fv_y)
    var count = self.loop_counter
    self.loop_counter = 1
    var did_iup = self.did_iup_x && self.did_iup_y
    var i = 0
    for i < count {
        var p = self.pop()
        i += 1
        if self.backward_compatibility {
            var moves = in_twilight
            if !moves && !did_iup {
                if self.is_composite && self.fv_y != 0 {
                    moves = true
                } else {
                    var z2 = self.zone(self.zp2)
                    if p < 0 || p >= z2.flags.len() { return self.fail(TTH_ERR_INVALID_POINT) }
                    moves = z2.is_touched(p, TTH_Y)
                }
            }
            if moves && !self.move_zp2_point(p, dx, dy, true) { return false }
        } else {
            if !self.move_zp2_point(p, dx, dy, true) { return false }
        }
    }
    return true
}

fn tth_engine_t.op_msirp(*self, int opcode):bool {
    var distance = self.pop()
    var point_ix = self.pop()
    if !self.is_pedantic && (!self.in_bounds(self.zp1, point_ix) || !self.in_bounds(self.zp0, self.rp0)) { return true }
    var z0 = self.zone(self.zp0)
    var z1 = self.zone(self.zp1)
    if self.zp1 == 0 {
        if !z0.has_original(self.rp0) || !z1.has(point_ix) { return self.fail(TTH_ERR_INVALID_POINT) }
        z1.points[point_ix] = z0.original[self.rp0]
        if !self.move_original(self.zp1, point_ix, distance) { return false }
        z1.points[point_ix] = z1.original[point_ix]
    }
    if !z1.has(point_ix) || !z0.has(self.rp0) { return self.fail(TTH_ERR_INVALID_POINT) }
    var d = self.project(z1.points[point_ix], z0.points[self.rp0])
    if !self.move_point(self.zp1, point_ix, cff_wrap(distance - d)) { return false }
    self.rp1 = self.rp0
    self.rp2 = point_ix
    if (opcode & 1) != 0 { self.rp0 = point_ix }
    return true
}

fn tth_engine_t.op_mdap(*self, int opcode):bool {
    var native = self.native_cleartype_x()
    var p = self.pop()
    if !self.is_pedantic && !self.in_bounds(self.zp0, p) {
        self.rp0 = p
        self.rp1 = p
        return true
    }
    var distance = 0
    if (opcode & 1) != 0 && !native {
        var z0 = self.zone(self.zp0)
        if !z0.has(p) { return self.fail(TTH_ERR_INVALID_POINT) }
        var cur = self.project(z0.points[p], tth_point_t{})
        distance = cff_wrap(self.round_state.round(cur) - cur)
    }
    if !self.move_point(self.zp0, p, distance) { return false }
    self.rp0 = p
    self.rp1 = p
    return true
}

fn tth_engine_t.op_miap(*self, int opcode):bool {
    var native = self.native_cleartype_x()
    var cvt_entry = self.pop()
    var point_ix = self.pop()
    if !self.cvt.has(cvt_entry) { return self.fail(TTH_ERR_INVALID_CVT) }
    var distance = self.cvt.get(cvt_entry)
    var z0 = self.zone(self.zp0)
    if self.zp0 == 0 {
        if !z0.has_original(point_ix) || !z0.has(point_ix) { return self.fail(TTH_ERR_INVALID_POINT) }
        z0.original[point_ix].x = tth_mul14(distance, self.fv_x)
        z0.original[point_ix].y = tth_mul14(distance, self.fv_y)
        z0.points[point_ix] = z0.original[point_ix]
    }
    if !z0.has(point_ix) { return self.fail(TTH_ERR_INVALID_POINT) }
    var original_distance = self.project(z0.points[point_ix], tth_point_t{})
    if (opcode & 1) != 0 {
        var cutin = self.gs.control_value_cutin
        if native { cutin = cutin >> 4 }
        var delta = cff_wrap(distance - original_distance)
        if delta < 0 { delta = cff_wrap(-delta) }
        if delta > cutin { distance = original_distance }
        if !native { distance = self.round_state.round(distance) }
    }
    if !self.move_point(self.zp0, point_ix, cff_wrap(distance - original_distance)) { return false }
    self.rp0 = point_ix
    self.rp1 = point_ix
    return true
}

fn tth_engine_t.op_mdrp(*self, int opcode):bool {
    var native = self.native_cleartype_x()
    var p = self.pop()
    if !self.is_pedantic && (!self.in_bounds(self.zp1, p) || !self.in_bounds(self.zp0, self.rp0)) {
        self.rp1 = self.rp0
        self.rp2 = p
        if (opcode & 16) != 0 { self.rp0 = p }
        return true
    }
    var z0 = self.zone(self.zp0)
    var z1 = self.zone(self.zp1)
    var original_distance = 0
    if self.zp0 == 0 || self.zp1 == 0 {
        if !z1.has_original(p) || !z0.has_original(self.rp0) { return self.fail(TTH_ERR_INVALID_POINT) }
        original_distance = self.dual_project(z1.original[p], z0.original[self.rp0])
    } else {
        var dist = self.dual_project_unscaled(z1.unscaled_at(p), z0.unscaled_at(self.rp0))
        original_distance = tth_mul(dist, self.unscaled_to_pixels())
    }
    var cutin = self.gs.single_width_cutin
    var value = self.gs.single_width
    if cutin > 0 && original_distance < cff_wrap(value + cutin) && original_distance > cff_wrap(value - cutin) {
        if original_distance >= 0 { original_distance = value } else { original_distance = cff_wrap(-value) }
    }
    var distance = original_distance
    if (opcode & 4) != 0 && !native { distance = self.round_state.round(original_distance) }
    if (opcode & 8) != 0 {
        var min_distance = self.gs.min_distance
        if native { min_distance = min_distance >> 1 }
        if original_distance >= 0 {
            if distance < min_distance { distance = min_distance }
        } else if distance > cff_wrap(-min_distance) {
            distance = cff_wrap(-min_distance)
        }
    }
    if !z1.has(p) || !z0.has(self.rp0) { return self.fail(TTH_ERR_INVALID_POINT) }
    original_distance = self.project(z1.points[p], z0.points[self.rp0])
    if !self.move_point(self.zp1, p, cff_wrap(distance - original_distance)) { return false }
    self.rp1 = self.rp0
    self.rp2 = p
    if (opcode & 16) != 0 { self.rp0 = p }
    return true
}

fn tth_engine_t.op_mirp(*self, int opcode):bool {
    var native = self.native_cleartype_x()
    var n = cff_wrap(self.pop() + 1)
    var p = self.pop()
    if !self.is_pedantic && (!self.in_bounds(self.zp1, p) || !self.in_bounds(self.zp0, self.rp0) || n < 0 || n > self.cvt.len()) {
        self.rp1 = self.rp0
        if (opcode & 16) != 0 { self.rp0 = p }
        self.rp2 = p
        return true
    }
    var cvt_distance = 0
    if n != 0 {
        if !self.cvt.has(n - 1) { return self.fail(TTH_ERR_INVALID_CVT) }
        cvt_distance = self.cvt.get(n - 1)
    }
    var cutin = self.gs.single_width_cutin
    var value = self.gs.single_width
    var delta = cff_wrap(cvt_distance - value)
    if delta < 0 { delta = cff_wrap(-delta) }
    if delta < cutin {
        if cvt_distance >= 0 { cvt_distance = value } else { cvt_distance = cff_wrap(-value) }
    }
    var z0 = self.zone(self.zp0)
    var z1 = self.zone(self.zp1)
    if self.zp1 == 0 {
        if !z0.has_original(self.rp0) || !z1.has_original(p) || !z1.has(p) { return self.fail(TTH_ERR_INVALID_POINT) }
        var p2 = z0.original[self.rp0]
        z1.original[p].x = cff_wrap(p2.x + tth_mul14(cvt_distance, self.fv_x))
        z1.original[p].y = cff_wrap(p2.y + tth_mul14(cvt_distance, self.fv_y))
        z1.points[p] = z1.original[p]
    }
    if !z1.has_original(p) || !z0.has_original(self.rp0) || !z1.has(p) || !z0.has(self.rp0) { return self.fail(TTH_ERR_INVALID_POINT) }
    var original_distance = self.dual_project(z1.original[p], z0.original[self.rp0])
    var current_distance = self.project(z1.points[p], z0.points[self.rp0])
    if self.gs.auto_flip && (original_distance ^ cvt_distance) < 0 { cvt_distance = cff_wrap(-cvt_distance) }
    var distance = cvt_distance
    if (opcode & 4) != 0 {
        if self.zp0 == self.zp1 {
            var cv_cutin = self.gs.control_value_cutin
            if native { cv_cutin = cv_cutin >> 4 }
            delta = cff_wrap(cvt_distance - original_distance)
            if delta < 0 { delta = cff_wrap(-delta) }
            if delta > cv_cutin { cvt_distance = original_distance }
        }
        if native { distance = cvt_distance } else { distance = self.round_state.round(cvt_distance) }
    }
    if (opcode & 8) != 0 {
        var min_distance = self.gs.min_distance
        if native { min_distance = min_distance >> 1 }
        if original_distance >= 0 {
            if distance < min_distance { distance = min_distance }
        } else if distance > cff_wrap(-min_distance) {
            distance = cff_wrap(-min_distance)
        }
    }
    if !self.move_point(self.zp1, p, cff_wrap(distance - current_distance)) { return false }
    self.rp1 = self.rp0
    if (opcode & 16) != 0 { self.rp0 = p }
    self.rp2 = p
    return true
}

fn tth_engine_t.op_alignrp(*self):bool {
    var count = self.loop_counter
    self.loop_counter = 1
    var i = 0
    for i < count {
        var p = self.pop()
        var z0 = self.zone(self.zp0)
        var z1 = self.zone(self.zp1)
        if !z1.has(p) || !z0.has(self.rp0) { return self.fail(TTH_ERR_INVALID_POINT) }
        var distance = self.project(z1.points[p], z0.points[self.rp0])
        if !self.move_point(self.zp1, p, cff_wrap(-distance)) { return false }
        i += 1
    }
    return true
}

fn tth_engine_t.op_isect(*self):bool {
    var b1 = self.pop()
    var b0 = self.pop()
    var a1 = self.pop()
    var a0 = self.pop()
    var point_ix = self.pop()
    var z1 = self.zone(self.zp1)
    var z0 = self.zone(self.zp0)
    if !z1.has(a0) || !z1.has(a1) || !z0.has(b0) || !z0.has(b1) { return self.fail(TTH_ERR_INVALID_POINT) }
    var pa0 = z1.points[a0]
    var pa1 = z1.points[a1]
    var pb0 = z0.points[b0]
    var pb1 = z0.points[b1]
    var dbx = cff_wrap(pb1.x - pb0.x)
    var dby = cff_wrap(pb1.y - pb0.y)
    var dax = cff_wrap(pa1.x - pa0.x)
    var day = cff_wrap(pa1.y - pa0.y)
    var dx = cff_wrap(pb0.x - pa0.x)
    var dy = cff_wrap(pb0.y - pa0.y)
    var discriminant = cff_wrap(tth_mul_div(dax, cff_wrap(-dby), 0x40) + tth_mul_div(day, dbx, 0x40))
    var dotproduct = cff_wrap(tth_mul_div(dax, dbx, 0x40) + tth_mul_div(day, dby, 0x40))
    var z2 = self.zone(self.zp2)
    if !z2.has(point_ix) { return self.fail(TTH_ERR_INVALID_POINT) }
    var dabs = discriminant
    if dabs < 0 { dabs = cff_wrap(-dabs) }
    var pabs = dotproduct
    if pabs < 0 { pabs = cff_wrap(-pabs) }
    if cff_wrap(dabs * 19) > pabs {
        var v = cff_wrap(tth_mul_div(dx, cff_wrap(-dby), 0x40) + tth_mul_div(dy, dbx, 0x40))
        var x = tth_mul_div(v, dax, discriminant)
        var y = tth_mul_div(v, day, discriminant)
        z2.points[point_ix].x = cff_wrap(pa0.x + x)
        z2.points[point_ix].y = cff_wrap(pa0.y + y)
    } else {
        z2.points[point_ix].x = cff_wrap(pa0.x + pa1.x + pb0.x + pb1.x) / 4
        z2.points[point_ix].y = cff_wrap(pa0.y + pa1.y + pb0.y + pb1.y) / 4
    }
    if !z2.touch(point_ix, TTH_BOTH) { return self.fail(TTH_ERR_INVALID_POINT) }
    return true
}

fn tth_engine_t.op_alignpts(*self):bool {
    var p2 = self.pop()
    var p1 = self.pop()
    var z0 = self.zone(self.zp0)
    var z1 = self.zone(self.zp1)
    if !z0.has(p2) || !z1.has(p1) { return self.fail(TTH_ERR_INVALID_POINT) }
    var distance = self.project(z0.points[p2], z1.points[p1]) / 2
    if !self.move_point(self.zp1, p1, distance) { return false }
    return self.move_point(self.zp0, p2, cff_wrap(-distance))
}

fn tth_engine_t.op_ip(*self):bool {
    var count = self.loop_counter
    self.loop_counter = 1
    if !self.is_pedantic && (!self.in_bounds(self.zp0, self.rp1) || !self.in_bounds(self.zp1, self.rp2)) { return true }
    var in_twilight = self.zp0 == 0 || self.zp1 == 0 || self.zp2 == 0
    var z0 = self.zone(self.zp0)
    var z1 = self.zone(self.zp1)
    var z2 = self.zone(self.zp2)
    var orus_base = tth_point_t{}
    if in_twilight {
        if !z0.has_original(self.rp1) { return self.fail(TTH_ERR_INVALID_POINT) }
        orus_base = z0.original[self.rp1]
    } else {
        orus_base = z0.unscaled_at(self.rp1)
    }
    if !z0.has(self.rp1) { return self.fail(TTH_ERR_INVALID_POINT) }
    var cur_base = z0.points[self.rp1]
    var old_range = 0
    if in_twilight {
        if !z1.has_original(self.rp2) { return self.fail(TTH_ERR_INVALID_POINT) }
        old_range = self.dual_project(z1.original[self.rp2], orus_base)
    } else {
        old_range = self.dual_project(z1.unscaled_at(self.rp2), orus_base)
    }
    if !z1.has(self.rp2) { return self.fail(TTH_ERR_INVALID_POINT) }
    var cur_range = self.project(z1.points[self.rp2], cur_base)
    var i = 0
    for i < count {
        var point = self.pop()
        i += 1
        if !self.is_pedantic && !self.in_bounds(self.zp2, point) { continue }
        var original_distance = 0
        if in_twilight {
            if !z2.has_original(point) { return self.fail(TTH_ERR_INVALID_POINT) }
            original_distance = self.dual_project(z2.original[point], orus_base)
        } else {
            original_distance = self.dual_project(z2.unscaled_at(point), orus_base)
        }
        if !z2.has(point) { return self.fail(TTH_ERR_INVALID_POINT) }
        var cur_distance = self.project(z2.points[point], cur_base)
        var new_distance = 0
        if original_distance != 0 {
            if old_range != 0 {
                new_distance = tth_mul_div(original_distance, cur_range, old_range)
            } else {
                new_distance = original_distance
            }
        }
        if !self.move_point(self.zp2, point, cff_wrap(new_distance - cur_distance)) { return false }
    }
    return true
}

fn tth_engine_t.op_iup(*self, int opcode):bool {
    var axis = TTH_Y
    if (opcode & 1) != 0 { axis = TTH_X }
    var run = true
    if self.backward_compatibility {
        if self.did_iup_x && self.did_iup_y { run = false }
        if axis == TTH_X { self.did_iup_x = true } else { self.did_iup_y = true }
    }
    if run && !self.glyph.iup(axis) { return self.fail(TTH_ERR_INVALID_POINT) }
    return true
}

fn tth_engine_t.op_utp(*self):bool {
    var p = self.pop()
    var axis = -1
    if self.fv_x != 0 && self.fv_y != 0 {
        axis = TTH_BOTH
    } else if self.fv_x != 0 {
        axis = TTH_X
    } else if self.fv_y != 0 {
        axis = TTH_Y
    }
    if axis >= 0 {
        var z0 = self.zone(self.zp0)
        if !z0.untouch(p, axis) { return self.fail(TTH_ERR_INVALID_POINT) }
    }
    return true
}
