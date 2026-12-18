import Foundation
import Testing

@testable import PokeMeCore

struct MeetingTests {
    @Test func alertableDropsAllDayDeclinedAndCanceledAndSortsByStart() {
        let meetings: [Meeting] = [
            .fixture(id: "late", startsIn: 600),
            .fixture(id: "allDay", startsIn: 0, isAllDay: true),
            .fixture(id: "early", startsIn: 60),
            .fixture(id: "declined", startsIn: 30, isDeclined: true),
            .fixture(id: "canceled", startsIn: 45, isCanceled: true),
        ]
        #expect(Meeting.alertable(meetings).map(\.id) == ["early", "late"])
    }

    @Test(
        arguments: [
            ("Room 4", "Room 4"),
            ("https://zoom.us/j/1", nil),
            ("Room 4 / https://zoom.us/j/1", "Room 4"),
            ("https://zoom.us/j/1; Room 4 (2nd floor)", "Room 4 (2nd floor)"),
            ("Room 4\n<https://zoom.us/j/1>", "Room 4"),
            ("https://zoom.us/j/1 | https://meet.google.com/x", nil),
            ("", nil),
        ] as [(String, String?)])
    func displayLocation(location: String, expected: String?) {
        #expect(Meeting.fixture(startsIn: 0, location: location).displayLocation == expected)
    }

    @Test func displayLocationIsNilWithoutLocation() {
        #expect(Meeting.fixture(startsIn: 0).displayLocation == nil)
    }

    @Test(
        arguments: [
            (nil, nil, false),  // Personal event without attendees.
            (true, nil, false),
            (true, false, false),  // The user's own meeting, whatever their attendee status.
            (false, true, false),
            (false, false, true),
            (false, nil, true),  // Sent to a group the user belongs to.
            (nil, false, true),
        ] as [(Bool?, Bool?, Bool)])
    func isUnanswered(organizedByUser: Bool?, acceptedByUser: Bool?, expected: Bool) {
        #expect(Meeting.isUnanswered(organizedByUser: organizedByUser, acceptedByUser: acceptedByUser) == expected)
    }

    @Test func returnJoinsOnlyAnsweredMeetingsWithALink() {
        let link = URL(string: "https://zoom.us/j/1")
        #expect(Meeting.fixture(startsIn: 0, joinURL: link).joinsOnReturn)
        #expect(!Meeting.fixture(startsIn: 0, joinURL: link, isUnanswered: true).joinsOnReturn)
        #expect(!Meeting.fixture(startsIn: 0).joinsOnReturn)
    }

    @Test func unansweredMeetingsStillAlert() {
        #expect(Meeting.alertable([.fixture(startsIn: 0, isUnanswered: true)]).count == 1)
    }

    @Test(
        arguments: [
            ("mailto:bob@acme.com", "Your boss", "bob@acme.com"),
            ("MAILTO:bob@acme.com", nil, "bob@acme.com"),
            ("mailto:bob%0A@acme.com", nil, "bob%0A@acme.com"),
            ("mailto:", "Bob", "Bob"),
            ("/principals/123", "Bob", "Bob"),
            (nil, "Bob", "Bob"),
            (nil, "", nil),
            (nil, "\u{202E}moc.live", "moc.live"),
            (nil, "\u{2067}", nil),
            (nil, nil, nil),
        ] as [(String?, String?, String?)])
    func organizerLabel(address: String?, name: String?, expected: String?) {
        #expect(Meeting.organizerLabel(address: address.flatMap(URL.init(string:)), name: name) == expected)
    }

    @Test(arguments: [
        ("Standup", "Standup"),
        ("Pay \u{202E}fdp.exe", "Pay fdp.exe"),
        ("\u{2066}a\u{2069}\u{200F}b\u{061C}", "ab"),
        ("Line one\nLine two\t!", "Line one Line two !"),
        ("\u{0}\u{7F}", ""),
        ("👩‍💻 Review", "👩‍💻 Review"),
        ("مرحبا", "مرحبا"),
    ])
    func displayText(raw: String, expected: String) {
        #expect(Meeting.displayText(raw) == expected)
    }
}
