mod core

import libc

// Port of crates/cpui/src/date.rs. Option<Date> is a date_t with `valid == false` (zero value);
// Option<Time> a time_t with `valid == false`. year/month/day are i32 here.

pub type date_t = struct {
    i32 year
    i32 month
    i32 day
    bool valid
}

fn date_mod(i64 x, i64 m):i64 {
    var r = x % m
    if r < 0 { r += m }
    return r
}
fn date_div_euclid(i64 x, i64 m):i64 { return (x - date_mod(x, m)) / m }
fn date_bool_i64(bool b):i64 { if b { return 1 }; return 0 }

pub fn date_is_leap(i32 year):bool {
    return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0
}

pub fn date_days_in_month(i32 year, i32 month):i32 {
    if month == 2 {
        if date_is_leap(year) { return 29 }
        return 28
    }
    if month == 4 || month == 6 || month == 9 || month == 11 { return 30 }
    return 31
}

pub fn date_new(i32 year, i32 month, i32 day):date_t {
    if year < 1 || year > 9999 || month < 1 || month > 12 { return date_t{} }
    if day < 1 || day > date_days_in_month(year, month) { return date_t{} }
    return date_t{year: year, month: month, day: day, valid: true}
}

pub fn date_t.year(self):i32 { return self.year }
pub fn date_t.month(self):i32 { return self.month }
pub fn date_t.day(self):i32 { return self.day }

// Howard Hinnant's days_from_civil (same formula as CPUI to_days).
pub fn date_t.to_days(self):i64 {
    i64 year = (self.year as i64) - date_bool_i64(self.month <= 2)
    var era = date_div_euclid(year, 400)
    var of_era = date_mod(year, 400)
    i64 month = ((self.month as i64) + 9) % 12
    var of_year = (153 * month + 2) / 5 + (self.day as i64) - 1
    var days = of_era * 365 + of_era / 4 - of_era / 100 + of_year
    return era * 146097 + days - 719468
}

// Date::FIRST_DAY and Date::LAST_DAY: 0001-01-01 and 9999-12-31 as days after 1970-01-01.
pub const DATE_FIRST_DAY = -719162
pub const DATE_LAST_DAY = 2932896
pub fn date_first_day():i64 { return DATE_FIRST_DAY as i64 }
pub fn date_last_day():i64 { return DATE_LAST_DAY as i64 }

pub fn date_from_days(i64 days_in):date_t {
    var days = days_in
    if days < DATE_FIRST_DAY as i64 { days = DATE_FIRST_DAY as i64 }
    if days > DATE_LAST_DAY as i64 { days = DATE_LAST_DAY as i64 }
    var z = days + 719468
    var era = date_div_euclid(z, 146097)
    var of_era = date_mod(z, 146097)
    var year = (of_era - of_era / 1460 + of_era / 36524 - of_era / 146096) / 365
    var of_year = of_era - (365 * year + year / 4 - year / 100)
    var month = (5 * of_year + 2) / 153
    var day = of_year - (153 * month + 2) / 5 + 1
    i64 m = 0
    if month < 10 { m = month + 3 } else { m = month - 9 }
    var y = year + era * 400 + date_bool_i64(m <= 2)
    return date_t{year: y as i32, month: m as i32, day: day as i32, valid: true}
}

pub fn date_t.weekday(self):i32 {
    return date_mod(self.to_days() + 3, 7) as i32
}

pub fn date_t.days_until(self, date_t other):i64 {
    return other.to_days() - self.to_days()
}

// Date::add_days: saturating, then clamped to the years 1–9999.
pub fn date_t.add_days(self, i64 days):date_t {
    var from = self.to_days()
    i64 most = 9223372036854775807
    if days > 0 && from > most - days { return date_from_days(most) }
    if days < 0 && from < -most - 1 - days { return date_from_days(-most - 1) }
    return date_from_days(from + days)
}

pub fn date_t.add_months(self, i32 months):date_t {
    var index = (self.year as i64) * 12 + (self.month as i64) - 1 + (months as i64)
    i64 first = 12
    i64 last = 9999 * 12 + 11
    if index < first { index = first }
    if index > last { index = last }
    var year = (index / 12) as i32
    var month = (index % 12) as i32 + 1
    var longest = date_days_in_month(year, month)
    var day = self.day
    if day > longest { day = longest }
    return date_t{year: year, month: month, day: day, valid: true}
}

pub fn date_t.first_of_month(self):date_t {
    return date_t{year: self.year, month: self.month, day: 1, valid: true}
}

// The derived Ord and Eq of Date, (year, month, day) in that order, as one number.
pub fn date_t.key(self):i32 {
    return (self.year << 9) | (self.month << 5) | self.day
}

// Option<Date> equality: both None, or the same day.
pub fn date_t.same(self, date_t other):bool {
    if self.valid != other.valid { return false }
    if !self.valid { return true }
    return self.year == other.year && self.month == other.month && self.day == other.day
}

// Date::today: today's date in the system's time zone (platform::local_date), 1970-01-01 if the
// system has none.
pub fn date_today():date_t {
    var now = libc.time(null)
    var tm = libc.localtime(&now)
    if tm == null {
        return date_utc_date(now as i64)
    }
    var d = date_new(tm.tm_year + 1900, tm.tm_mon + 1, tm.tm_mday)
    if !d.valid { return date_t{year: 1970, month: 1, day: 1, valid: true} }
    return d
}

// The Display of Date, `year-month-day` as {:04}-{:02}-{:02}: ten bytes at `out`.
pub fn date_t.digits(self, ptr<u8> out):void {
    var y = self.year as int
    var m = self.month as int
    var d = self.day as int
    var b = out as anyptr as int
    *(b as anyptr as ptr<u8>) = (48 + y / 1000 % 10) as u8
    *((b + 1) as anyptr as ptr<u8>) = (48 + y / 100 % 10) as u8
    *((b + 2) as anyptr as ptr<u8>) = (48 + y / 10 % 10) as u8
    *((b + 3) as anyptr as ptr<u8>) = (48 + y % 10) as u8
    *((b + 4) as anyptr as ptr<u8>) = 45 as u8
    *((b + 5) as anyptr as ptr<u8>) = (48 + m / 10) as u8
    *((b + 6) as anyptr as ptr<u8>) = (48 + m % 10) as u8
    *((b + 7) as anyptr as ptr<u8>) = 45 as u8
    *((b + 8) as anyptr as ptr<u8>) = (48 + d / 10) as u8
    *((b + 9) as anyptr as ptr<u8>) = (48 + d % 10) as u8
}

// Time: hour 0..23, minute 0..59; Option<Time> represented by valid.
pub type time_t = struct {
    int hour
    int minute
    bool valid
}
pub fn time_new(int hour, int minute):time_t {
    if hour >= 0 && hour < 24 && minute >= 0 && minute < 60 {
        return time_t{hour: hour, minute: minute, valid: true}
    }
    return time_t{}
}
pub fn time_t.hour_of(self):int { return self.hour }
pub fn time_t.minute_of(self):int { return self.minute }

// The derived Ord of Time, as minutes of the day.
pub fn time_t.key(self):int { return self.hour * 60 + self.minute }

// Option<Time> equality.
pub fn time_t.same(self, time_t other):bool {
    if self.valid != other.valid { return false }
    if !self.valid { return true }
    return self.hour == other.hour && self.minute == other.minute
}

pub fn date_utc_date(i64 seconds):date_t {
    return date_from_days(date_div_euclid(seconds, 86400))
}
