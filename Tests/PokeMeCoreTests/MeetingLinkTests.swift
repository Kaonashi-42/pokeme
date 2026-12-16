import Foundation
import Testing

@testable import PokeMeCore

struct MeetingLinkTests {
    @Test(arguments: [
        ("Join: https://us02web.zoom.us/j/123?pwd=x thanks", "us02web.zoom.us"),
        ("<https://teams.microsoft.com/l/meetup-join/abc>", "teams.microsoft.com"),
        ("https://meet.google.com/abc-defg-hij", "meet.google.com"),
        ("Dial in: https://acme.webex.com/meet/bob", "acme.webex.com"),
    ])
    func findsKnownServices(text: String, host: String) {
        #expect(MeetingLink.find(in: [text])?.host == host)
    }

    @Test func skipsNonVideoLinksBeforeTheVideoLink() {
        let url = MeetingLink.find(in: ["Agenda https://docs.google.com/doc then https://meet.google.com/abc-defg-hij"])
        #expect(url?.absoluteString == "https://meet.google.com/abc-defg-hij")
    }

    @Test func searchesEveryField() {
        let url = MeetingLink.find(in: [nil, "Room 4", "Notes:\nhttps://zoom.us/j/42"])
        #expect(url?.host == "zoom.us")
    }

    @Test(arguments: [
        "Room 4, no link",
        "https://example.com/zoom.us",
        "https://notzoom.us/j/1",
        "ftp://zoom.us/j/1",
        "file://zoom.us/j/1",
        "",
    ])
    func ignoresNonVideoText(text: String) {
        #expect(MeetingLink.find(in: [text]) == nil)
    }

    /// Invites are untrusted: links dressed up to look like a known service must not become the Join button.
    @Test(arguments: [
        "https://zoom.us@evil.example/j/1",
        "https://zoom.us:pwd@evil.example/j/1",
        "https://zoom.us.evil.example/j/1",
        "https://evil.example/?u=https%3A%2F%2Fzoom.us",
        "https://evil.example#zoom.us",
        "https://xn--zom-0na.us/j/1",
        "https://zооm.us/j/1",
        "zoommtg://zoom.us/join?confno=1",
        "msteams://teams.microsoft.com/l/meetup-join/abc",
    ])
    func rejectsLookalikeAndUnsafeLinks(text: String) {
        #expect(MeetingLink.find(in: [text]) == nil)
    }

    /// The detector may still spot a bare `zoom.us` inside these, but never hands back their scheme.
    @Test(arguments: ["javascript:alert(1)//zoom.us", "data:text/html,zoom.us", "vbscript:zoom.us"])
    func neverReturnsUnsafeSchemes(text: String) {
        let url = MeetingLink.find(in: [text])
        #expect(url == nil || url?.scheme == "https")
    }

    @Test func picksTheRealServiceAfterALookalike() {
        let url = MeetingLink.find(in: ["https://zoom.us.evil.example/j/1 or https://zoom.us/j/2"])
        #expect(url?.absoluteString == "https://zoom.us/j/2")
    }

    @Test func upgradesSchemelessLinks() {
        #expect(MeetingLink.find(in: ["Join at zoom.us/j/1"])?.absoluteString == "https://zoom.us/j/1")
    }

    @Test func keepsNonDefaultPortsOnHTTPSLinks() {
        #expect(MeetingLink.find(in: ["https://zoom.us:8443/j/1"])?.port == 8443)
    }

    @Test(arguments: [
        ("http://zoom.us/j/1?pwd=x", "https://zoom.us/j/1?pwd=x"),
        ("HTTP://zoom.us/j/1", "https://zoom.us/j/1"),
        ("http://zoom.us:80/j/1", "https://zoom.us/j/1"),
        ("https://zoom.us/j/1", "https://zoom.us/j/1"),
    ])
    func upgradesLinksToHTTPS(text: String, expected: String) {
        #expect(MeetingLink.find(in: [text])?.absoluteString == expected)
    }

    @Test func ignoresLinksBeyondTheScanLimit() {
        let padding = String(repeating: "x", count: MeetingLink.maxScannedLength)
        #expect(MeetingLink.find(in: [padding, "https://zoom.us/j/1"]) == nil)
    }

    @Test func scanLimitCountsCombiningMarks() {
        // A single `Character`, however long.
        let padding = "a" + String(repeating: "\u{301}", count: MeetingLink.maxScannedLength)
        #expect(padding.count == 1)
        #expect(MeetingLink.find(in: [padding, "https://zoom.us/j/1"]) == nil)
    }

    @Test(arguments: [
        ("https://support.zoom.us/hc/en-us then https://us02web.zoom.us/j/123", "https://us02web.zoom.us/j/123"),
        ("https://meet.google.com and https://meet.google.com/abc-defg-hij", "https://meet.google.com/abc-defg-hij"),
        (
            "https://teams.microsoft.com/downloads https://teams.microsoft.com/l/meetup-join/abc",
            "https://teams.microsoft.com/l/meetup-join/abc"
        ),
        (
            "https://help.webex.com/en-us https://acme.webex.com/acme/j.php?MTID=m",
            "https://acme.webex.com/acme/j.php?MTID=m"
        ),
        // No link looks like a call: better the first one than none.
        ("https://zoom.us/new-kind/1 https://zoom.us/pricing", "https://zoom.us/new-kind/1"),
    ])
    func prefersCallsOverOtherPages(text: String, expected: String) {
        #expect(MeetingLink.find(in: [text])?.absoluteString == expected)
    }

    @Test(
        arguments: [
            (
                "https%3A%2F%2Fteams.microsoft.com%2Fl%2Fmeetup-join%2F19%253ameeting_a%2F0&data=05",
                "https://teams.microsoft.com/l/meetup-join/19%3ameeting_a/0"
            ),
            ("http%3A%2F%2Fzoom.us%2Fj%2F1", "https://zoom.us/j/1"),
            ("https%3A%2F%2Fevil.example%2Fzoom.us%2Fj%2F1", nil),
            ("file%3A%2F%2Fzoom.us%2Fj%2F1", nil),
            ("", nil),
        ] as [(String, String?)])
    func unwrapsOutlookSafeLinks(original: String, expected: String?) {
        let link = "https://eur01.safelinks.protection.outlook.com/?url=\(original)"
        #expect(MeetingLink.find(in: ["Join: <\(link)>"])?.absoluteString == expected)
    }

    @Test func ignoresSafeLinksLookalikes() {
        let link = "https://safelinks.protection.outlook.com.evil.example/?url=https%3A%2F%2Fzoom.us%2Fj%2F1"
        #expect(MeetingLink.find(in: [link]) == nil)
    }

    @Test func returnsNilWithNoFields() {
        #expect(MeetingLink.find(in: []) == nil)
        #expect(MeetingLink.find(in: [nil, nil]) == nil)
    }

    @Test(arguments: [
        ("https://zoom.us/j/1", "Zoom"),
        ("https://US02WEB.ZOOM.US/j/1", "Zoom"),
        ("https://meet.google.com/x", "Google Meet"),
        ("https://teams.live.com/meet/1", "Teams"),
        ("https://facetime.apple.com/join#v=1", "FaceTime"),
    ])
    func namesTheService(link: String, name: String) throws {
        let url = try #require(URL(string: link))
        #expect(MeetingLink.serviceName(for: url) == name)
    }

    @Test func unknownHostHasNoServiceName() throws {
        let url = try #require(URL(string: "https://example.com"))
        #expect(MeetingLink.serviceName(for: url) == nil)
    }
}
