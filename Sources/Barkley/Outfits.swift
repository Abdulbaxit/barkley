import Foundation

/// Barkley's calendar: his birthday, and the times of day he notices.
enum Outfits {
    /// He was born on 30 November 2026, the day the first version was written.
    static let barkleysBirthday = (month: 11, day: 30)

    /// 11 pm to 5 am.
    static func isLateNight(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        let hour = calendar.component(.hour, from: date)
        return hour >= 23 || hour < 5
    }

    /// 5 am to 11 am, when he has a coffee after waking up.
    static func isMorning(_ date: Date = Date(), calendar: Calendar = .current) -> Bool {
        (5..<11).contains(calendar.component(.hour, from: date))
    }
}
