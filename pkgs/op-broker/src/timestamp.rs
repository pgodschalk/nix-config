//! Seconds since the Unix epoch as a UTC date and time.

/// The seconds in a day; UTC as Unix counts it has no leap seconds.
const DAY: u64 = 86_400;

/// The days from 0000-03-01 to 1970-01-01.
const EPOCH: u64 = 719_468;

/// The days in the 400 years after which the calendar repeats.
const ERA: u64 = 146_097;

/// `seconds` since the Unix epoch as an RFC 3339 UTC timestamp, such as
/// `2026-11-26T11:18:05Z`.
pub fn rfc3339(seconds: u64) -> String {
    let (year, month, day) = civil(seconds / DAY);
    let second = seconds % DAY;
    format!(
        "{year:04}-{month:02}-{day:02}T{:02}:{:02}:{:02}Z",
        second / 3600,
        second / 60 % 60,
        second % 60
    )
}

/// The year, month and day in the proleptic Gregorian calendar that lie
/// `days` after 1970-01-01.
fn civil(days: u64) -> (u64, u64, u64) {
    // A year here starts on the first of March, so a leap day is its
    // last day and the months before it have fixed lengths.
    let shifted = days + EPOCH;
    let era = shifted / ERA;
    let day_of_era = shifted % ERA;
    let year_of_era =
        (day_of_era - day_of_era / 1460 + day_of_era / 36_524 - day_of_era / 146_096) / 365;
    let day_of_year = day_of_era - (365 * year_of_era + year_of_era / 4 - year_of_era / 100);
    let shifted_month = (5 * day_of_year + 2) / 153;
    let day = day_of_year - (153 * shifted_month + 2) / 5 + 1;
    let month = if shifted_month < 10 {
        shifted_month + 3
    } else {
        shifted_month - 9
    };
    let year = year_of_era + era * 400 + u64::from(month <= 2);
    (year, month, day)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_epoch_is_the_first_second_of_1970() {
        assert_eq!(rfc3339(0), "1970-01-01T00:00:00Z");
        assert_eq!(rfc3339(59), "1970-01-01T00:00:59Z");
    }

    #[test]
    fn a_leap_day_is_the_29th_of_february() {
        assert_eq!(rfc3339(1_709_210_096), "2024-02-29T12:34:56Z");
        assert_eq!(rfc3339(951_782_400), "2000-02-29T00:00:00Z");
    }

    #[test]
    fn february_has_28_days_in_a_common_year() {
        assert_eq!(rfc3339(1_677_628_799), "2023-02-28T23:59:59Z");
        assert_eq!(rfc3339(1_677_628_800), "2023-03-01T00:00:00Z");
    }

    #[test]
    fn a_century_not_divisible_by_400_has_no_leap_day() {
        assert_eq!(rfc3339(4_107_542_399), "2100-02-28T23:59:59Z");
        assert_eq!(rfc3339(4_107_542_400), "2100-03-01T00:00:00Z");
    }

    #[test]
    fn a_year_ends_on_the_last_second_of_december() {
        assert_eq!(rfc3339(946_684_799), "1999-12-31T23:59:59Z");
        assert_eq!(rfc3339(946_684_800), "2000-01-01T00:00:00Z");
        assert_eq!(rfc3339(1_735_689_599), "2024-12-31T23:59:59Z");
    }

    #[test]
    fn a_day_in_a_late_month_keeps_its_date_and_time() {
        assert_eq!(rfc3339(1_795_691_885), "2026-11-26T11:18:05Z");
        assert_eq!(rfc3339(253_402_300_799), "9999-12-31T23:59:59Z");
    }

    #[test]
    fn no_count_of_seconds_panics() {
        assert!(rfc3339(u64::MAX).ends_with('Z'));
    }
}
