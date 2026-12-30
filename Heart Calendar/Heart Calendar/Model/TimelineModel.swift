import EventKit
import Observation
import UIKit

@Observable
@MainActor
final class TimelineModel {
    private let defaults: UserDefaults
    private let calendarReader = CalendarReader()
    private let heartReader = HeartRateReader()
    private var anchor: Date?
    @ObservationIgnored private var loadingTask: Task<Void, Never>?
    @ObservationIgnored private var observers: [NotificationCenter.ObservationToken] = []

    private(set) var window: EventWindow
    private(set) var calendars: [EventCalendar] = []
    private(set) var selectedCalendars: Set<String>?
    private(set) var measured: [CalendarEvent] = []
    private(set) var missing: [CalendarEvent] = []
    private(set) var readableFrom: Date?
    private(set) var isLoading = true
    private(set) var failed = false

    var selection: String?
    var selectedEvent: CalendarEvent? {
        guard let selection else { return nil }
        return measured.first { $0.id == selection }
    }

    var order: EventOrder {
        didSet {
            defaults.set(order.rawValue, forKey: "SortStyle")
            measured.sort(by: order.precedes)
            missing.sort(by: order.precedes)
        }
    }

    var hideMissing: Bool {
        didSet { defaults.set(hideMissing, forKey: "shouldHideNoDataEvents") }
    }

    var hasSelection: Bool {
        calendars.contains { selectedCalendars?.contains($0.id) ?? true }
    }

    var isCurrent: Bool { anchor == nil }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        order = EventOrder(rawValue: defaults.integer(forKey: "SortStyle")) ?? .highest
        hideMissing = defaults.bool(forKey: "shouldHideNoDataEvents")
        selectedCalendars = defaults.stringArray(forKey: "calendarIdentifiers").map { Set($0) }
        let saved = defaults.object(forKey: "Timespan") as? Int
        window = EventWindow(saved.flatMap(Period.init(rawValue:)) ?? .week, containing: .now)
    }

    func show(_ period: Period, containing date: Date?) {
        let now = Date.now
        let requested = EventWindow(period, containing: date ?? now)
        guard requested.interval.start <= now, requested != window else { return }
        anchor = requested.interval.end <= now ? date : nil
        window = requested
        defaults.set(period.rawValue, forKey: "Timespan")
        reload(clear: true)
    }

    func changePeriod(_ period: Period) {
        show(period, containing: anchor)
    }

    func selectCalendars(_ ids: Set<String>?) {
        guard selectedCalendars != ids else { return }
        selectedCalendars = ids
        defaults.set(ids?.sorted(), forKey: "calendarIdentifiers")
        reload()
    }

    func toggle(_ event: CalendarEvent) {
        selection = selection == event.id ? nil : event.id
    }

    func activate(onCalendarAccessLost: @escaping @MainActor () -> Void) {
        let center = NotificationCenter.default
        observers = [
            center.addObserver(of: EKEventStore.self, for: .changed) { [weak self] _ in
                guard EKEventStore.authorizationStatus(for: .event) == .fullAccess else {
                    self?.suspend()
                    onCalendarAccessLost()
                    return
                }
                // EventKit can report multiple changes for one calendar sync.
                self?.reload(after: .milliseconds(300))
            },
            center.addObserver(of: UIApplication.self, for: .significantTimeChange) { [weak self] _ in
                self?.reload()
            }
        ]
        reload()
    }

    func suspend() {
        observers.removeAll()
        loadingTask?.cancel()
        // Health access can change in Settings. Never display the old readings on return.
        resetEvents(keepingSelection: true)
        isLoading = true
    }

    @discardableResult
    func reload(clear: Bool = false, after delay: Duration = .zero) -> Task<Void, Never> {
        loadingTask?.cancel()
        let now = Date.now
        let requested = EventWindow(window.period, containing: anchor ?? now)
        if clear || requested != window {
            window = requested
            resetEvents()
        }
        isLoading = true
        failed = false
        let task = Task {
            do {
                if delay > .zero { try await Task.sleep(for: delay) }
                let source = try await calendarReader.load(window: requested, selection: selectedCalendars, now: now)
                try Task.checkCancellation()
                calendars = source.calendars
                let result = try await heartReader.measure(source, through: now)
                try Task.checkCancellation()
                measured = result.events.filter { $0.bpm != nil }.sorted(by: order.precedes)
                missing = result.events.filter { $0.bpm == nil }.sorted(by: order.precedes)
                readableFrom = result.readableFrom
                if selectedEvent == nil { selection = nil }
            } catch {
                guard !Task.isCancelled else { return }
                resetEvents()
                failed = true
            }
            isLoading = false
        }
        loadingTask = task
        return task
    }

    private func resetEvents(keepingSelection: Bool = false) {
        if !keepingSelection { selection = nil }
        measured = []
        missing = []
        readableFrom = nil
    }
}
