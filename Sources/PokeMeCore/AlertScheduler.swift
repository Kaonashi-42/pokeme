import Foundation

/// Decides which meeting deserves a full-screen poke, making sure each occurrence fires only once.
public struct AlertScheduler: Sendable {
    /// How long before the start the alert fires. Zero means exactly at start time.
    public var leadTime: TimeInterval
    /// How long after the start a missed alert still fires (e.g. the Mac just woke up from sleep).
    public var gracePeriod: TimeInterval
    /// Fired meeting IDs with their start date, so old entries can be pruned.
    private var fired: [String: Date] = [:]
    /// IDs of meetings to show as soon as possible, but not before the given date: due meetings that could not be shown
    /// yet, and snoozed ones. Only IDs are kept, so a meeting is always shown as it is now in the calendar.
    private var waiting: [String: Date] = [:]

    public init(leadTime: TimeInterval, gracePeriod: TimeInterval = 60) {
        self.leadTime = leadTime
        self.gracePeriod = gracePeriod
    }

    /// Whether `meeting` is inside its alert window at `now`, regardless of whether it already fired.
    public func isDue(_ meeting: Meeting, at now: Date) -> Bool {
        now >= meeting.start.addingTimeInterval(-leadTime) && now < meeting.start.addingTimeInterval(gracePeriod)
    }

    /// Shows `meeting` again from `date` on, unless it is over or no longer alertable by then.
    public mutating func snooze(_ meeting: Meeting, until date: Date) {
        waiting[meeting.id] = date
    }

    /// The earliest meeting to show now, each one being returned once unless snoozed. Nil when there is none.
    ///
    /// Call it even while an alert is on screen, with `isShowingAlert` set: nothing is returned, but the meetings that
    /// become due in the meantime are remembered, however long that alert stays up.
    public mutating func nextAlert(in meetings: [Meeting], at now: Date, isShowingAlert: Bool = false) -> Meeting? {
        let dayAgo = now.addingTimeInterval(-86_400)
        fired = fired.filter { $0.value > dayAgo }
        waiting = waiting.filter { $0.value > dayAgo }

        let candidates = Meeting.alertable(meetings)
        for meeting in candidates where fired[meeting.id] == nil && isDue(meeting, at: now) {
            fired[meeting.id] = meeting.start
            // Keep the date of a meeting that was snoozed before it was due.
            waiting[meeting.id] = waiting[meeting.id] ?? now
        }
        guard !isShowingAlert, let meeting = candidates.first(where: { isWaiting($0, at: now) }) else { return nil }
        waiting[meeting.id] = nil
        return meeting
    }

    /// Whether `meeting` is waiting to be shown and still worth it: not over, or only just started for very short ones.
    private func isWaiting(_ meeting: Meeting, at now: Date) -> Bool {
        guard let date = waiting[meeting.id] else { return false }
        return date <= now && now < max(meeting.end, meeting.start.addingTimeInterval(gracePeriod))
    }
}
