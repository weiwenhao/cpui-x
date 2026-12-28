import cpui.core as core
int g_pass = 0
int g_fail = 0
fn check(bool ok, string name) { if ok { g_pass += 1 } else { g_fail += 1; println('FAIL:', name) } }

fn main() {
    var d = core.date_new(2024, 2, 29)
    check(d.valid && d.year == 2024 && d.month == 2 && d.day == 29, 'leap date')
    check(!core.date_new(2023, 2, 29).valid, 'invalid leap')
    check(!core.date_new(2026, 13, 1).valid && !core.date_new(0, 1, 1).valid, 'invalid month/year')
    var next = d.add_days(1)
    check(next.year == 2024 && next.month == 3 && next.day == 1, 'add_days')
    var d2 = core.date_new(2024, 1, 31).add_months(1)
    check(d2.year == 2024 && d2.month == 2 && d2.day == 29, 'add_months clamp day')
    check(core.date_new(2000, 1, 1).weekday() == 5, 'weekday 2000-01-01 Saturday')
    check(core.date_new(2026, 2, 27).days_until(core.date_new(2026, 3, 2)) == 3, 'days_until')
    check(core.date_new(2025, 12, 31).add_days(1).year == 2026, 'new year add_days')
    var back = core.date_new(1, 1, 1).add_days(-100)
    check(back.valid && back.year == 1, 'clamp first year')
    check(core.date_new(2026, 3, 9).first_of_month().day == 1, 'first_of_month')
    var roundtrip = core.date_from_days(d.to_days())
    check(roundtrip.year == d.year && roundtrip.month == d.month && roundtrip.day == d.day, 'to/from days roundtrip')
    var t = core.time_new(9, 5)
    check(t.valid && t.hour_of() == 9 && t.minute_of() == 5, 'Time valid')
    check(!core.time_new(24, 0).valid && !core.time_new(12, 60).valid, 'Time invalid')
    var u = core.date_utc_date(0)
    check(u.year == 1970 && u.month == 1 && u.day == 1, 'utc_date epoch')
    var n = core.date_utc_date(-1)
    check(n.year == 1969 && n.month == 12 && n.day == 31, 'utc_date negative')
    println('core_date tests:', g_pass, 'passed,', g_fail, 'failed')
}
