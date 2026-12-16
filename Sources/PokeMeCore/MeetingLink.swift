import Foundation

/// Finds video-call links (Zoom, Meet, Teams…) in free-form event fields.
public enum MeetingLink {
    /// Known video services, matched on the host or any of its subdomains. `callPaths` are the parts of a path that tell
    /// a call from the service's other pages, such as its help center. Empty when any page but the home page is a call.
    static let services: [(host: String, name: String, callPaths: [String])] = [
        ("zoom.us", "Zoom", ["/j/", "/my/", "/s/", "/w/", "/wc/"]),
        ("meet.google.com", "Google Meet", []),
        ("teams.microsoft.com", "Teams", ["/meetup-join/", "/meet/"]),
        ("teams.live.com", "Teams", ["/meetup-join/", "/meet/"]),
        ("webex.com", "Webex", ["/meet/", "/join/", "/j.php", "/wbxmjs/"]),
        ("whereby.com", "Whereby", []),
        ("facetime.apple.com", "FaceTime", []),
        ("chime.aws", "Chime", []),
    ]

    /// Outlook replaces links in invites with a redirect through this host, carrying the original in its `url` parameter.
    private static let safeLinksHost = ".safelinks.protection.outlook.com"

    private static let detector = try? NSDataDetector(
        types: NSTextCheckingResult.CheckingType.link.rawValue
    )

    /// Event notes come from whoever sent the invite: scanning is capped so a huge note can't burn CPU on every poll.
    /// Counted in Unicode scalars, because a single `Character` can hold any number of combining marks.
    static let maxScannedLength = 50_000

    /// The first link to a call on a known video service found across `texts` (typically the event URL, location and
    /// notes), or else the first link to such a service, in case its calls use a path we don't know.
    /// Always `https`: see `secured(_:)`.
    public static func find(in texts: [String?]) -> URL? {
        guard let detector else { return nil }
        let text = String(texts.compactMap { $0 }.joined(separator: "\n").unicodeScalars.prefix(maxScannedLength))
        let links = detector.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .compactMap(\.url)
            .map(unwrapped)
            .filter { serviceName(for: $0) != nil }
            .compactMap(secured)
        return links.first(where: isCall) ?? links.first
    }

    /// The original link behind an Outlook Safe Links redirect, or `url` itself when it is not one.
    private static func unwrapped(_ url: URL) -> URL {
        guard let host = url.host?.lowercased(), host.hasSuffix(safeLinksHost),
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
            let original = items.first(where: { $0.name == "url" })?.value.flatMap(URL.init(string:))
        else { return url }
        return original
    }

    private static func isCall(_ url: URL) -> Bool {
        guard let service = service(for: url) else { return false }
        let path = url.path.lowercased()
        return service.callPaths.isEmpty ? path.count > 1 : service.callPaths.contains { path.contains($0) }
    }

    /// `url` over `https`, or nil if it is not a web link: a calendar invite is untrusted input and could carry other
    /// schemes. Plain `http` links are upgraded rather than rejected, as every known service supports `https`.
    private static func secured(_ url: URL) -> URL? {
        switch url.scheme?.lowercased() {
        case "https":
            return url
        case "http":
            var components = URLComponents(url: url, resolvingAgainstBaseURL: false)
            components?.scheme = "https"
            // An explicit port 80 would break the upgraded link.
            if components?.port == 80 { components?.port = nil }
            return components?.url
        default:
            return nil
        }
    }

    /// Human-readable service name ("Zoom", "Google Meet"…) or nil if the link is not a known video service.
    public static func serviceName(for url: URL) -> String? {
        service(for: url)?.name
    }

    private static func service(for url: URL) -> (host: String, name: String, callPaths: [String])? {
        guard let host = url.host?.lowercased() else { return nil }
        return services.first { host == $0.host || host.hasSuffix("." + $0.host) }
    }
}
