import HealthKit

struct HeartRateReader: Sendable {
    private let store = HKHealthStore()
    private let heartRate = HKQuantityType(.heartRate)
    private let unit = HKUnit.count().unitDivided(by: .minute())

    var needsRequest: Bool {
        get async throws {
            try await store.statusForAuthorizationRequest(toShare: [], read: [heartRate]) == .shouldRequest
        }
    }

    func requestAccess() async throws {
        try await store.requestAuthorization(toShare: [], read: [heartRate])
    }

    func measure(_ timeline: Timeline, through now: Date) async throws -> Timeline {
        guard !timeline.events.isEmpty else { return timeline }
        let earliest: Date?
        if #available(iOS 27, *) {
            earliest = try await store.earliestAuthorizedSampleDate(for: [heartRate])[heartRate]
        } else {
            earliest = nil
        }

        // Bound outstanding statistics queries even for a full year of appointments.
        var events = timeline.events
        try await withThrowingTaskGroup(of: (Int, Int?).self) { group in
            var next = 0
            var completedCount = 0
            while next < events.count || !group.isEmpty {
                try Task.checkCancellation()
                while next < events.count && next - completedCount < 6 {
                    let index = next
                    let event = events[index]
                    group.addTask {
                        try Task.checkCancellation()
                        let start = max(event.start, earliest ?? event.start)
                        let end = min(event.end, now)
                        return (index, try await average(from: start, to: end))
                    }
                    next += 1
                }
                if let (index, bpm) = try await group.next() {
                    events[index].bpm = bpm
                    completedCount += 1
                }
            }
        }
        return Timeline(calendars: timeline.calendars, events: events, readableFrom: earliest)
    }

    private func average(from start: Date, to end: Date) async throws -> Int? {
        guard end > start else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end,
                                                    options: [.strictStartDate, .strictEndDate])
        let query = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: heartRate, predicate: predicate),
            options: .discreteAverage
        )
        do {
            let result = try await query.result(for: store)
            guard let bpm = result?.averageQuantity()?.doubleValue(for: unit),
                  bpm.isFinite, bpm >= 1, bpm < Double(Int.max) else { return nil }
            // Unit conversion can put an exact average just below a whole BPM.
            return Int(bpm.rounded())
        } catch let error as HKError where error.code == .errorNoData {
            return nil
        }
    }
}
