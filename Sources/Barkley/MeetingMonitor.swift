import EventKit

/// Your next meeting from the calendars in macOS Calendar, with its Zoom, Meet, Teams or Webex link.
final class MeetingMonitor {
    struct Meeting: Equatable {
        let id: String
        let title: String
        let start: Date
        let end: Date
        let link: URL?
    }

    var onChange: (() -> Void)?
    /// Called once per meeting, a minute before it starts.
    var onStartingSoon: (() -> Void)?
    private(set) var next: Meeting?

    private let store = EKEventStore()
    private var timer: Timer?
    private var announced: Set<String> = []

    static var isAuthorized: Bool {
        let status = EKEventStore.authorizationStatus(for: .event)
        if #available(macOS 14, *) { return status == .fullAccess }
        return status == .authorized
    }

    func requestAccess(_ done: @escaping (Bool) -> Void) {
        let finish: (Bool, Error?) -> Void = { granted, _ in DispatchQueue.main.async { done(granted) } }
        if #available(macOS 14, *) {
            store.requestFullAccessToEvents(completion: finish)
        } else {
            store.requestAccess(to: .event, completion: finish)
        }
    }

    func start() {
        guard timer == nil else { return }
        refresh()
        timer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in self?.refresh() }
        timer?.tolerance = 3
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        next = nil
        onChange?()
    }

    func refresh() {
        guard Self.isAuthorized else { return }
        let now = Date()
        let window = store.predicateForEvents(withStart: now.addingTimeInterval(-6 * 3600), end: now.addingTimeInterval(12 * 3600), calendars: nil)
        let upcoming = store.events(matching: window)
            .filter { !$0.isAllDay && $0.endDate > now && $0.status != .canceled }
            .sorted { $0.startDate < $1.startDate }
        let meeting = upcoming.first.map {
            Meeting(id: $0.eventIdentifier ?? UUID().uuidString, title: $0.title ?? "Meeting",
                    start: $0.startDate, end: $0.endDate, link: Self.link(in: $0))
        }

        if meeting != next {
            next = meeting
            onChange?()
        } else {
            onChange?() // "in 12 min" still needs to count down
        }
        if let meeting, !announced.contains(meeting.id), meeting.start.timeIntervalSince(now) <= 60, meeting.start > now.addingTimeInterval(-60) {
            announced.insert(meeting.id)
            onStartingSoon?()
        }
    }

    static func link(in event: EKEvent) -> URL? {
        let pattern = #"https://(meet\.google\.com|[\w.-]*zoom\.us|teams\.microsoft\.com|teams\.live\.com|[\w.-]*webex\.com)/[^\s<>"]+"#
        for text in [event.url?.absoluteString, event.location, event.notes].compactMap({ $0 }) {
            if let range = text.range(of: pattern, options: .regularExpression) {
                return URL(string: String(text[range]))
            }
        }
        return nil
    }
}
