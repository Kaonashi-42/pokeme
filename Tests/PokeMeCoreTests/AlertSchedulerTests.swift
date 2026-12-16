import Foundation
import Testing

@testable import PokeMeCore

struct AlertSchedulerTests {
    @Test func firesInsideTheLeadWindow() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meeting = Meeting.fixture(startsIn: 45)
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == meeting)
    }

    @Test func doesNotFireBeforeTheLeadWindow() {
        var scheduler = AlertScheduler(leadTime: 60)
        #expect(scheduler.nextAlert(in: [.fixture(startsIn: 61)], at: t0) == nil)
    }

    @Test func zeroLeadTimeFiresExactlyAtStart() {
        var scheduler = AlertScheduler(leadTime: 0)
        let meeting = Meeting.fixture(startsIn: 1)
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == nil)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(1)) == meeting)
    }

    @Test func firesEachOccurrenceOnlyOnce() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meeting = Meeting.fixture(startsIn: 30)
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == meeting)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(10)) == nil)
    }

    @Test func stillFiresWithinGracePeriodAfterStart() {
        var scheduler = AlertScheduler(leadTime: 60, gracePeriod: 60)
        let meeting = Meeting.fixture(startsIn: -59)
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == meeting)
    }

    @Test func skipsMeetingsPastTheGracePeriod() {
        var scheduler = AlertScheduler(leadTime: 60, gracePeriod: 60)
        #expect(scheduler.nextAlert(in: [.fixture(startsIn: -60)], at: t0) == nil)
    }

    @Test func skipsAllDayDeclinedAndCanceledMeetings() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meetings: [Meeting] = [
            .fixture(startsIn: 10, isAllDay: true),
            .fixture(startsIn: 10, isDeclined: true),
            .fixture(startsIn: 10, isCanceled: true),
        ]
        #expect(scheduler.nextAlert(in: meetings, at: t0) == nil)
    }

    @Test func queuesBackToBackMeetingsSoonestFirst() {
        var scheduler = AlertScheduler(leadTime: 120)
        let later = Meeting.fixture(id: "later", startsIn: 90)
        let sooner = Meeting.fixture(id: "sooner", startsIn: 30)
        #expect(scheduler.nextAlert(in: [later, sooner], at: t0)?.id == "sooner")
        #expect(scheduler.nextAlert(in: [later, sooner], at: t0)?.id == "later")
        #expect(scheduler.nextAlert(in: [later, sooner], at: t0) == nil)
    }

    @Test func honoursLeadTimeChanges() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meeting = Meeting.fixture(startsIn: 240)
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == nil)
        scheduler.leadTime = 300
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == meeting)
    }

    @Test func remembersMeetingsThatBecomeDueWhileAnAlertIsShowing() {
        var scheduler = AlertScheduler(leadTime: 60, gracePeriod: 300)
        let meeting = Meeting.fixture(startsIn: 0, duration: 1_800)
        #expect(scheduler.nextAlert(in: [meeting], at: t0, isShowingAlert: true) == nil)
        // Well past the grace period, but the meeting is still going on.
        let later = t0.addingTimeInterval(1_200)
        #expect(scheduler.nextAlert(in: [meeting], at: later, isShowingAlert: true) == nil)
        #expect(scheduler.nextAlert(in: [meeting], at: later) == meeting)
        #expect(scheduler.nextAlert(in: [meeting], at: later) == nil)
    }

    @Test func dropsWaitingMeetingsOnceTheyAreOver() {
        var scheduler = AlertScheduler(leadTime: 60, gracePeriod: 300)
        let meeting = Meeting.fixture(startsIn: 0, duration: 1_800)
        #expect(scheduler.nextAlert(in: [meeting], at: t0, isShowingAlert: true) == nil)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(1_800)) == nil)
    }

    @Test func firesMeetingsWithoutDuration() {
        var scheduler = AlertScheduler(leadTime: 0, gracePeriod: 300)
        let meeting = Meeting.fixture(startsIn: 0, duration: 0)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(5)) == meeting)
    }

    @Test func snoozedMeetingComesBackOnce() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meeting = Meeting.fixture(startsIn: 30)
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == meeting)
        scheduler.snooze(meeting, until: t0.addingTimeInterval(60))
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(59)) == nil)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(60), isShowingAlert: true) == nil)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(70)) == meeting)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(80)) == nil)
    }

    @Test func snoozedMeetingStaysAwayWhenOverCanceledOrGone() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meeting = Meeting.fixture(id: "a", startsIn: 0, duration: 1_800)
        let canceled = Meeting.fixture(id: "a", startsIn: 0, duration: 1_800, isCanceled: true)
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == meeting)
        scheduler.snooze(meeting, until: t0.addingTimeInterval(60))
        #expect(scheduler.nextAlert(in: [canceled], at: t0.addingTimeInterval(60)) == nil)
        #expect(scheduler.nextAlert(in: [], at: t0.addingTimeInterval(60)) == nil)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(54_000)) == nil)
    }

    @Test func snoozedMeetingShowsItsLatestDetails() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meeting = Meeting.fixture(id: "a", startsIn: 0)
        let updated = Meeting.fixture(id: "a", startsIn: 0, location: "Room 5")
        #expect(scheduler.nextAlert(in: [meeting], at: t0) == meeting)
        scheduler.snooze(meeting, until: t0.addingTimeInterval(60))
        #expect(scheduler.nextAlert(in: [updated], at: t0.addingTimeInterval(60)) == updated)
    }

    /// A meeting opened from the menu can be snoozed before its own alert is due.
    @Test func becomingDueDoesNotCutASnoozeShort() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meeting = Meeting.fixture(startsIn: 60)
        scheduler.snooze(meeting, until: t0.addingTimeInterval(60))
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(1)) == nil)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(60)) == meeting)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(70)) == nil)
    }

    @Test func snoozingLongBeforeTheStartKeepsTheRegularAlert() {
        var scheduler = AlertScheduler(leadTime: 60)
        let meeting = Meeting.fixture(startsIn: 3_600)
        scheduler.snooze(meeting, until: t0.addingTimeInterval(60))
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(60)) == meeting)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(70)) == nil)
        #expect(scheduler.nextAlert(in: [meeting], at: t0.addingTimeInterval(3_540)) == meeting)
    }
}
