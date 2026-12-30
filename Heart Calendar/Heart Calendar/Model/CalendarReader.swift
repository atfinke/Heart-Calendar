import EventKit
import SwiftUI

// Keep synchronous EventKit enumeration and its mutable objects off the main actor.
actor CalendarReader {
    private let store = EKEventStore()

    func load(window: EventWindow, selection: Set<String>?, now: Date) throws -> Timeline {
        guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
            throw EventKitError.accessChanged
        }
        let calendars = store.calendars(for: .event)
        let sources = calendars.map { calendar in
            EventCalendar(id: calendar.calendarIdentifier, title: calendar.title,
                          account: calendar.source?.title ?? "", color: Color(cgColor: calendar.cgColor))
        }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        let selected = calendars.filter { selection?.contains($0.calendarIdentifier) ?? true }
        let start = window.interval.start
        let end = min(window.interval.end, now)
        // An empty EventKit filter can mean all calendars. Respect an explicit "none".
        guard !selected.isEmpty, end > start else {
            return Timeline(calendars: sources, events: [], readableFrom: nil)
        }

        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: selected)
        let byID = Dictionary(uniqueKeysWithValues: sources.map { ($0.id, $0) })
        var seen = Set<String>()
        let events: [CalendarEvent] = store.events(matching: predicate).compactMap { event in
            // EventKit also returns overlapping events. Place each occurrence on its start day once.
            guard let date = event.startDate, date >= start, date < end,
                  let calendar = event.calendar, let source = byID[calendar.calendarIdentifier] else { return nil }
            let occurrence = event.occurrenceDate ?? date
            let identifier = "\(source.id)/\(event.calendarItemIdentifier)/\(occurrence.timeIntervalSinceReferenceDate)"
            guard seen.insert(identifier).inserted else { return nil }
            return CalendarEvent(id: identifier, title: event.title ?? "Untitled Event", start: date,
                                 end: event.endDate ?? date, isAllDay: event.isAllDay, calendar: source)
        }
        return Timeline(calendars: sources, events: events, readableFrom: nil)
    }

    enum EventKitError: Error {
        case accessChanged
    }
}
