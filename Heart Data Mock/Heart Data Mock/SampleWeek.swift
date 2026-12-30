import EventKit
import HealthKit
import UIKit

enum SampleWeek {
    private enum Source: String, CaseIterable {
        case fitness = "Fitness"
        case personal = "Personal"
        case work = "Work"

        var color: UIColor {
            switch self {
            case .fitness: .systemGreen
            case .personal: .systemBlue
            case .work: .systemPurple
            }
        }
    }

    private struct Activity {
        let source: Source
        let title: String
        let day: Int
        let hour: Int
        var minute = 0
        let duration: Int
        let bpm: Int
    }

    private static let activities = [
        Activity(source: .fitness, title: "Morning Yoga", day: 0, hour: 9, duration: 60, bpm: 91),
        Activity(source: .personal, title: "Brunch with Sam", day: 0, hour: 11, duration: 90, bpm: 74),

        Activity(source: .personal, title: "School Drop-Off", day: 1, hour: 8, duration: 30, bpm: 86),
        Activity(source: .work, title: "Team Presentation", day: 1, hour: 10, duration: 30, bpm: 108),
        Activity(source: .work, title: "Lunch with the Team", day: 1, hour: 12, duration: 60, bpm: 79),
        Activity(source: .personal, title: "Movie Night", day: 1, hour: 19, duration: 120, bpm: 65),

        Activity(source: .fitness, title: "Morning Walk", day: 2, hour: 7, duration: 30, bpm: 97),
        Activity(source: .work, title: "Daily Standup", day: 2, hour: 9, duration: 15, bpm: 78),
        Activity(source: .work, title: "Focus Time", day: 2, hour: 10, duration: 90, bpm: 64),
        Activity(source: .work, title: "Walking Meeting", day: 2, hour: 12, duration: 30, bpm: 95),
        Activity(source: .work, title: "Design Review", day: 2, hour: 14, duration: 45, bpm: 81),
        Activity(source: .personal, title: "Piano Lesson", day: 2, hour: 18, duration: 45, bpm: 72),

        Activity(source: .work, title: "Year in Review", day: 3, hour: 10, duration: 60, bpm: 83),
        Activity(source: .fitness, title: "Tennis", day: 3, hour: 17, minute: 30, duration: 60, bpm: 135),
        Activity(source: .personal, title: "Dinner with Alex", day: 3, hour: 19, duration: 90, bpm: 76),

        Activity(source: .personal, title: "Walk the Dog", day: 4, hour: 7, minute: 30, duration: 30, bpm: 98),
        Activity(source: .personal, title: "Call Mom", day: 4, hour: 10, duration: 30, bpm: 68),
        Activity(source: .personal, title: "Grocery Run", day: 4, hour: 14, duration: 45, bpm: 89),
        Activity(source: .personal, title: "Family Dinner", day: 4, hour: 18, duration: 90, bpm: 75),

        Activity(source: .personal, title: "Coffee with Maya", day: 5, hour: 10, duration: 45, bpm: 77),
        Activity(source: .personal, title: "Board Games", day: 5, hour: 15, duration: 90, bpm: 69),
        Activity(source: .personal, title: "Concert", day: 5, hour: 20, duration: 120, bpm: 116),

        Activity(source: .fitness, title: "5K Run", day: 6, hour: 8, duration: 30, bpm: 156),
        Activity(source: .personal, title: "Book Club", day: 6, hour: 15, duration: 60, bpm: 69)
    ]

    private static let offsets = [-4, 0, 4]
    static var eventCount: Int { activities.count }
    static var readingCount: Int { activities.count * offsets.count }

    enum Problem: LocalizedError {
        case calendar, health, localStore

        var errorDescription: String? {
            switch self {
            case .calendar: "Choose Full Access for Heart Data Mock in Calendars settings."
            case .health: "In Health, allow Heart Data Mock to write Heart Rate."
            case .localStore: "A local calendar and Health store are required. Try a fresh iPhone simulator."
            }
        }
    }

    static func add() async throws {
        guard HKHealthStore.isHealthDataAvailable() else { throw Problem.localStore }
        guard try await EKEventStore().requestFullAccessToEvents() else { throw Problem.calendar }
        let health = HKHealthStore()
        let type = HKQuantityType(.heartRate)
        try await health.requestAuthorization(toShare: [type], read: [])
        guard health.authorizationStatus(for: type) == .sharingAuthorized else { throw Problem.health }

        let calendar = Calendar.current
        let store = EKEventStore()
        guard let local = store.sources.first(where: { $0.sourceType == .local }),
              let thisWeek = calendar.dateInterval(of: .weekOfYear, for: .now)?.start,
              let start = calendar.date(byAdding: .weekOfYear, value: -1, to: thisWeek) else {
            throw Problem.localStore
        }

        let predicate = store.predicateForEvents(withStart: start, end: thisWeek, calendars: nil)
        let markers = Set(store.events(matching: predicate).compactMap(\.url))
        let calendars = try sampleCalendars(in: store, source: local)
        let unit = HKUnit.count().unitDivided(by: .minute())
        var samples: [HKQuantitySample] = []
        for activity in activities {
            guard let day = calendar.date(byAdding: .day, value: activity.day, to: start),
                  let date = calendar.date(bySettingHour: activity.hour, minute: activity.minute, second: 0, of: day)
            else { throw Problem.localStore }

            // Each sample has a distinct start time, independent of its position in the fixture.
            let identifier = "heart-calendar-sample://event/\(Int(date.timeIntervalSince1970))"
            guard let marker = URL(string: identifier) else { throw Problem.localStore }
            if !markers.contains(marker) {
                let event = EKEvent(eventStore: store)
                event.calendar = calendars[activity.source]
                event.title = activity.title
                event.url = marker
                event.startDate = date
                event.endDate = date.addingTimeInterval(Double(activity.duration) * 60)
                try store.save(event, span: .thisEvent, commit: false)
            }

            // Stable sync IDs make retries safe if one store succeeds before the other.
            for offset in offsets {
                let time = date.addingTimeInterval(Double(10 + offset) * 60)
                let rate = HKQuantity(unit: unit, doubleValue: Double(activity.bpm + offset))
                samples.append(HKQuantitySample(type: type, quantity: rate, start: time, end: time,
                                                metadata: [HKMetadataKeySyncIdentifier: "\(identifier)/\(offset)",
                                                           HKMetadataKeySyncVersion: 1]))
            }
        }
        try store.commit()
        try await health.save(samples)
    }

    private static func sampleCalendars(in store: EKEventStore, source: EKSource) throws -> [Source: EKCalendar] {
        var result: [Source: EKCalendar] = [:]
        for kind in Source.allCases {
            let key = "sampleCalendar.\(kind.rawValue)"
            if let identifier = UserDefaults.standard.string(forKey: key),
               let saved = store.calendar(withIdentifier: identifier),
               saved.source?.sourceIdentifier == source.sourceIdentifier {
                result[kind] = saved
            } else {
                let calendar = EKCalendar(for: .event, eventStore: store)
                calendar.source = source
                calendar.title = "\(kind.rawValue) · Sample"
                calendar.cgColor = kind.color.cgColor
                try store.saveCalendar(calendar, commit: true)
                UserDefaults.standard.set(calendar.calendarIdentifier, forKey: key)
                result[kind] = calendar
            }
        }
        return result
    }
}
