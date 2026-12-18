import Foundation
import Testing

@testable import PokeMeCore

/// Drives the scheduler through random days the way the app does (a tick every 10 s, sleep, snoozes, lead time changes,
/// calendar edits) and checks the rules that must always hold.
struct AlertSchedulerFuzzTests {
    static let grace: TimeInterval = 300

    @Test(arguments: 0..<300)
    func randomDaysKeepTheSchedulingRules(seed: Int) {
        var rng = SplitMix64(seed: UInt64(seed))
        var scheduler = AlertScheduler(leadTime: 60, gracePeriod: Self.grace)
        var meetings = (0..<30).map { Self.randomMeeting(id: "m\($0)", using: &rng) }
        var nextID = 30

        var dueSeen: Set<String> = []  // became due at a tick, as the scheduler can only know then
        var shownCount: [String: Int] = [:]
        var snoozeCount: [String: Int] = [:]
        var snoozedUntil: [String: Date] = [:]
        var pending: Set<String> = []  // due or snoozed-and-ready, not shown since
        var overlay: (meeting: Meeting, closesAt: Date, snoozes: Bool)?

        var now = t0
        let end = t0.addingTimeInterval(8 * 3_600)
        while now < end {
            // The user acts on the overlay; the app ticks right after a dismissal.
            if let shown = overlay, shown.closesAt <= now {
                if shown.snoozes {
                    let until = now.addingTimeInterval(60)
                    scheduler.snooze(shown.meeting, until: until)
                    snoozedUntil[shown.meeting.id] = until
                    snoozeCount[shown.meeting.id, default: 0] += 1
                }
                overlay = nil
            }

            // Calendar edits and setting changes between ticks.
            if rng.chance(0.01) { scheduler.leadTime = [0, 60, 120, 300].randomElement(using: &rng) ?? 0 }
            if rng.chance(0.01), let i = meetings.indices.randomElement(using: &rng) {
                switch Int.random(in: 0..<3, using: &rng) {
                case 0: meetings[i] = meetings[i].with(isCanceled: true)
                case 1: meetings.remove(at: i)
                default:  // Moving a meeting gives it a new occurrence ID, as EventKit start dates are part of it.
                    meetings[i] = meetings[i].moved(by: .random(in: -1_800...1_800, using: &rng), id: "m\(nextID)")
                    nextID += 1
                }
            }

            let alertable = Meeting.alertable(meetings)
            let isLive = { (m: Meeting) in now < max(m.end, m.start.addingTimeInterval(Self.grace)) }
            for m in alertable where !dueSeen.contains(m.id) && scheduler.isDue(m, at: now) {
                dueSeen.insert(m.id)
                pending.insert(m.id)
            }
            for (id, until) in snoozedUntil where until <= now {
                pending.insert(id)
                snoozedUntil[id] = nil
            }
            let stillPending = alertable.filter { pending.contains($0.id) && isLive($0) }

            let shown = scheduler.nextAlert(in: meetings, at: now, isShowingAlert: overlay != nil)
            let at = "seed \(seed) at +\(Int(now.timeIntervalSince(t0)))s:"

            if overlay != nil {
                #expect(shown == nil, "\(at) an alert while one is on screen")
            } else if !stillPending.isEmpty {
                #expect(shown != nil, "\(at) idle while \(stillPending.map(\.id)) wait")
            }
            if let shown {
                #expect(alertable.contains(shown), "\(at) \(shown.id) is not alertable")
                #expect(isLive(shown), "\(at) \(shown.id) is already over")
                #expect(dueSeen.contains(shown.id), "\(at) \(shown.id) shown before it was due")
                #expect(pending.contains(shown.id), "\(at) \(shown.id) shown again without a snooze")
                shownCount[shown.id, default: 0] += 1
                let allowed = 1 + snoozeCount[shown.id, default: 0]
                #expect(shownCount[shown.id, default: 0] <= allowed, "\(at) \(shown.id) shown too often")
                pending.remove(shown.id)
                overlay = (shown, now.addingTimeInterval(.random(in: 0...240, using: &rng)), rng.chance(0.3))
            }

            // Next tick: every 10 s, or a sleep that skips ticks (the app ticks again on wake).
            now = now.addingTimeInterval(rng.chance(0.003) ? .random(in: 60...1_500, using: &rng) : 10)
        }
    }

    static func randomMeeting(id: String, using rng: inout SplitMix64) -> Meeting {
        Meeting.fixture(
            id: id,
            startsIn: .random(in: 0...(8 * 3_600), using: &rng).rounded(),
            duration: [0, 300, 900, 1_800, 3_600].randomElement(using: &rng) ?? 0,
            isAllDay: rng.chance(0.05),
            isDeclined: rng.chance(0.05),
            isCanceled: rng.chance(0.05)
        )
    }
}

/// Small seeded generator, so a failing seed can be replayed.
struct SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func chance(_ p: Double) -> Bool { Double.random(in: 0..<1, using: &self) < p }
}

extension Meeting {
    fileprivate func with(isCanceled: Bool) -> Meeting {
        Meeting(
            id: id, title: title, start: start, end: end, isAllDay: isAllDay, isDeclined: isDeclined,
            isCanceled: isCanceled)
    }

    fileprivate func moved(by offset: TimeInterval, id: String) -> Meeting {
        Meeting(
            id: id, title: title, start: start.addingTimeInterval(offset), end: end.addingTimeInterval(offset),
            isAllDay: isAllDay, isDeclined: isDeclined, isCanceled: isCanceled)
    }
}
