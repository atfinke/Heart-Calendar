import EventKit
import HealthKit
import UIKit

enum SampleWeek {
    private enum Source: String, CaseIterable {
        case workout = "Workout"
        case life = "Life"
        case classes = "NU Classes"

        var color: UIColor {
            switch self {
            case .workout: .systemGreen
            case .life: .systemBlue
            case .classes: .systemPurple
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
        Activity(source: .workout, title: "Tennis", day: 0, hour: 15, duration: 90, bpm: 135),
        Activity(source: .life, title: "Submit App", day: 1, hour: 12, minute: 30, duration: 30, bpm: 66),
        Activity(source: .classes, title: "EECS 315: SIG", day: 1, hour: 16, duration: 60, bpm: 85),
        Activity(source: .workout, title: "Track", day: 2, hour: 7, duration: 120, bpm: 156),
        Activity(source: .life, title: "Game Night", day: 3, hour: 22, duration: 90, bpm: 72),
        Activity(source: .classes, title: "EECS 315: Discussion", day: 4, hour: 14, duration: 180, bpm: 60),
        Activity(source: .life, title: "Apple Event", day: 6, hour: 10, duration: 150, bpm: 92)
    ]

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
        for (index, activity) in activities.enumerated() {
            let identifier = "heart-calendar-sample://week/\(Int(start.timeIntervalSince1970))/\(index)"
            guard let marker = URL(string: identifier),
                  let day = calendar.date(byAdding: .day, value: activity.day, to: start),
                  let date = calendar.date(bySettingHour: activity.hour, minute: activity.minute, second: 0, of: day)
            else { throw Problem.localStore }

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
            for offset in [-4, 0, 4] {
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
