import SwiftUI

// Raw values are shared with the original SortStyle and Timespan preferences.
enum EventOrder: Int, CaseIterable {
    case highest, lowest, newest, oldest

    var title: String {
        switch self {
        case .highest: "Highest First"
        case .lowest: "Lowest First"
        case .newest: "Newest First"
        case .oldest: "Oldest First"
        }
    }

    func precedes(_ lhs: CalendarEvent, _ rhs: CalendarEvent) -> Bool {
        if lhs.bpm != rhs.bpm, let left = lhs.bpm, let right = rhs.bpm {
            switch self {
            case .highest: return left > right
            case .lowest: return left < right
            case .newest, .oldest: break
            }
        }
        if lhs.start != rhs.start {
            return self == .newest ? lhs.start > rhs.start : lhs.start < rhs.start
        }
        if lhs.title != rhs.title {
            return lhs.title.localizedStandardCompare(rhs.title) == .orderedAscending
        }
        return lhs.id < rhs.id
    }
}

enum Period: Int, CaseIterable {
    case day, week, month, year

    var title: String {
        switch self {
        case .day: "Day"
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        }
    }

    var component: Calendar.Component {
        switch self {
        case .day: .day
        case .week: .weekOfYear
        case .month: .month
        case .year: .year
        }
    }
}

struct EventWindow: Hashable, Sendable {
    let period: Period
    let interval: DateInterval
    let calendar: Calendar

    init(_ period: Period, containing date: Date, calendar: Calendar = .current) {
        self.calendar = calendar
        self.period = period
        interval = calendar.dateInterval(of: period.component, for: date)
            ?? DateInterval(start: calendar.startOfDay(for: date), end: date)
    }

    func adjacent(_ offset: Int) -> Date? {
        calendar.date(byAdding: period.component, value: offset, to: interval.start)
    }

    // Week paging has a hard stop at the present. Use calendar boundaries across DST.
    func pages(through now: Date) -> [EventWindow] {
        guard period == .week else { return [self] }
        return (-1...1).compactMap { offset in
            guard let date = adjacent(offset), date <= now else { return nil }
            return EventWindow(.week, containing: date, calendar: calendar)
        }
    }

    var days: [Date] {
        (0..<7).compactMap { calendar.date(byAdding: .day, value: $0, to: interval.start) }
    }

    // Preserve both years when a past week straddles New Year’s Day.
    var compactTitle: String {
        let start = interval.start
        switch period {
        case .month:
            return start.formatted(.dateTime.month(.abbreviated).year())
        case .week:
            let last = interval.end.addingTimeInterval(-1)
            guard !calendar.isDate(start, equalTo: last, toGranularity: .year) else { return title }
            let style = Date.FormatStyle.dateTime.month(.defaultDigits).day().year(.twoDigits)
            return "\(start.formatted(style))–\(last.formatted(style))"
        case .day, .year:
            return title
        }
    }

    var title: String {
        let start = interval.start
        let last = interval.end.addingTimeInterval(-1)
        let currentYear = calendar.isDate(start, equalTo: .now, toGranularity: .year)
        switch period {
        case .day:
            return start.formatted(currentYear ? .dateTime.month().day() : .dateTime.month().day().year())
        case .week:
            let span = start..<last
            let endsThisYear = calendar.isDate(last, equalTo: .now, toGranularity: .year)
            if currentYear != endsThisYear {
                let firstDate = start.formatted(.dateTime.month().day())
                let lastDate = last.formatted(.dateTime.month().day())
                return "\(firstDate) – \(lastDate)"
            }
            if currentYear {
                return span.formatted(.interval.month().day())
            }
            return span.formatted(.interval.year().month().day())
        case .month:
            return start.formatted(.dateTime.month(.wide).year())
        case .year:
            return start.formatted(.dateTime.year())
        }
    }
}

struct EventCalendar: Identifiable, Sendable {
    let id: String
    let title: String
    let account: String
    let color: Color
}

struct CalendarEvent: Identifiable, Sendable {
    let id: String
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let calendar: EventCalendar
    var bpm: Int?

    var subtitle: String {
        let date = start.formatted(.dateTime.month().day())
        let lastDay = isAllDay && end > start ? end.addingTimeInterval(-1) : end
        if isAllDay {
            if Calendar.current.isDate(start, inSameDayAs: lastDay) {
                return "\(date) · All day"
            }
            return "\((start..<lastDay).formatted(.interval.month().day())) · All day"
        }
        guard end > start else { return "\(date) · \(start.formatted(date: .omitted, time: .shortened))" }
        if Calendar.current.isDate(start, inSameDayAs: end) {
            return "\(date) · \((start..<end).formatted(.interval.hour().minute()))"
        }
        return (start..<end).formatted(.interval.month().day().hour().minute())
    }
}

struct Timeline: Sendable {
    let calendars: [EventCalendar]
    let events: [CalendarEvent]
    let readableFrom: Date?
}

// A chart and its rows always come from the same calendar interval and query.
struct TimelinePage {
    enum State { case loading, ready, failed }

    let window: EventWindow
    var state: State = .loading
    var measured: [CalendarEvent] = []
    var missing: [CalendarEvent] = []
    var readableFrom: Date?

    func event(id: String?) -> CalendarEvent? {
        guard let id else { return nil }
        return measured.first { $0.id == id }
    }

    mutating func sort(by order: EventOrder) {
        measured.sort(by: order.precedes)
        missing.sort(by: order.precedes)
    }
}
