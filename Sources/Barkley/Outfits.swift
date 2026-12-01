import Foundation

/// What Barkley wears, by the calendar.
enum Outfits {
    /// He was born on 30 November 2026, the day the first version was written.
    static let barkleysBirthday = (month: 11, day: 30)

    /// - Parameter birthday: yours as "MM-dd", from Settings, if you gave it.
    static func outfit(on date: Date = Date(), birthday: String? = nil, calendar: Calendar = .current) -> Mascot.Outfit {
        let parts = calendar.dateComponents([.month, .day, .weekday, .hour], from: date)
        guard let month = parts.month, let day = parts.day else { return .none }

        if let birthday, birthday == String(format: "%02d-%02d", month, day) { return .partyHat }
        if month == barkleysBirthday.month, day == barkleysBirthday.day { return .partyHat }
        if (month == 12 && day == 31) || (month == 1 && day == 1) { return .partyHat }
        if month == 12, day <= 26 { return .santaHat }
        // Friday afternoon: weekend mode.
        if parts.weekday == 6, (parts.hour ?? 0) >= 15 { return .sunglasses }
        return .none
    }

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
