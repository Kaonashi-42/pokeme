import Foundation

/// Finds video-call links (Zoom, Meet, Teams…) in free-form event fields.
public enum MeetingLink {
    /// Known video services, matched on the host or any of its subdomains.
    static let services: [(host: String, name: String)] = [
        ("zoom.us", "Zoom"),
        ("meet.google.com", "Google Meet"),
        ("teams.microsoft.com", "Teams"),
        ("teams.live.com", "Teams"),
        ("webex.com", "Webex"),
        ("whereby.com", "Whereby"),
        ("facetime.apple.com", "FaceTime"),
        ("chime.aws", "Chime"),
    ]

    private static let detector = try? NSDataDetector(
        types: NSTextCheckingResult.CheckingType.link.rawValue
    )

    /// Event notes come from whoever sent the invite: scanning is capped so a huge note can't burn CPU on every poll.
    static let maxScannedLength = 50_000

    /// The first link to a known video service found across `texts` (typically the event URL, location and notes).
    /// Always `https`: see `secured(_:)`.
    public static func find(in texts: [String?]) -> URL? {
        guard let detector else { return nil }
        let text = String(texts.compactMap { $0 }.joined(separator: "\n").prefix(maxScannedLength))
        return detector.matches(in: text, range: NSRange(text.startIndex..., in: text))
            .lazy
            .compactMap(\.url)
            .filter { serviceName(for: $0) != nil }
            .compactMap(secured)
            .first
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
        guard let host = url.host?.lowercased() else { return nil }
        return services.first { host == $0.host || host.hasSuffix("." + $0.host) }?.name
    }
}
