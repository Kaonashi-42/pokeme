import Foundation

/// A calendar event reduced to what PokeMe needs, decoupled from EventKit so the logic stays testable.
public struct Meeting: Equatable, Identifiable, Sendable {
    /// Unique per occurrence: recurring events share an event identifier, so the start date is part of it.
    public let id: String
    public let title: String
    public let start: Date
    public let end: Date
    public let location: String?
    public let joinURL: URL?
    public let calendarID: String?
    public let calendarTitle: String?
    public let attendeeCount: Int
    public let isAllDay: Bool
    public let isDeclined: Bool
    public let isCanceled: Bool
    /// Who sent the invite, or nil for the user's own events. See `organizerLabel(address:name:)`.
    public let organizer: String?
    /// Whether this is someone else's invite that the user has not accepted, even tentatively.
    public let isUnanswered: Bool

    public init(
        id: String,
        title: String,
        start: Date,
        end: Date,
        location: String? = nil,
        joinURL: URL? = nil,
        calendarID: String? = nil,
        calendarTitle: String? = nil,
        attendeeCount: Int = 0,
        isAllDay: Bool = false,
        isDeclined: Bool = false,
        isCanceled: Bool = false,
        organizer: String? = nil,
        isUnanswered: Bool = false
    ) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.location = location
        self.joinURL = joinURL
        self.calendarID = calendarID
        self.calendarTitle = calendarTitle
        self.attendeeCount = attendeeCount
        self.isAllDay = isAllDay
        self.isDeclined = isDeclined
        self.isCanceled = isCanceled
        self.organizer = organizer
        self.isUnanswered = isUnanswered
    }

    /// Whether Return may join. Anyone can send an invite, so an unanswered one takes a deliberate click instead.
    public var joinsOnReturn: Bool {
        joinURL != nil && !isUnanswered
    }

    /// The location worth showing: without its links, and nil when nothing else is left.
    public var displayLocation: String? {
        guard let location, !location.isEmpty else { return nil }
        guard location.contains("://") else { return location }
        let words = location.split(whereSeparator: \.isWhitespace).filter { !$0.contains("://") }
        // Drop what separated the link from the rest, as in "Room 4 / https://…".
        let text = words.joined(separator: " ").trimmingCharacters(in: CharacterSet(charactersIn: " /|,;:-–—·"))
        return text.isEmpty ? nil : text
    }

    /// Whether an event is an invite still waiting for the user's answer.
    /// - Parameters:
    ///   - organizedByUser: nil when the event has no organizer, as for events without attendees.
    ///   - acceptedByUser: nil when the user is not listed as an attendee, as for invites sent to a group.
    public static func isUnanswered(organizedByUser: Bool?, acceptedByUser: Bool?) -> Bool {
        if organizedByUser == true { return false }
        if let acceptedByUser { return !acceptedByUser }
        return organizedByUser != nil
    }

    /// The organizer's email address, or `name` when there is none. The address is preferred because the sender picks
    /// the name freely. It stays percent-encoded so it can't carry line breaks or invisible characters.
    public static func organizerLabel(address: URL?, name: String?) -> String? {
        if let address, address.scheme?.lowercased() == "mailto",
            let email = URLComponents(url: address, resolvingAgainstBaseURL: false)?.percentEncodedPath, !email.isEmpty
        {
            return email
        }
        return name.map(displayText).flatMap { $0.isEmpty ? nil : $0 }
    }

    /// `text` from an invite, safe to show: bidirectional overrides and isolates (which can make "moc.live" read as
    /// "evil.com") are dropped, and control characters such as line breaks become spaces. Joiners stay, for emoji.
    public static func displayText(_ text: String) -> String {
        let scalars = text.unicodeScalars.compactMap { scalar -> Unicode.Scalar? in
            switch scalar.value {
            case 0x200E, 0x200F, 0x061C, 0x202A...0x202E, 0x2066...0x2069: nil
            default: scalar.properties.generalCategory == .control ? " " : scalar
            }
        }
        return String(String.UnicodeScalarView(scalars)).trimmingCharacters(in: .whitespaces)
    }

    /// Meetings worth poking about (timed, not declined, not canceled), soonest first.
    public static func alertable(_ meetings: [Meeting]) -> [Meeting] {
        meetings
            .filter { !$0.isAllDay && !$0.isDeclined && !$0.isCanceled }
            .sorted { $0.start < $1.start }
    }
}
