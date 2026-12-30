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
    @ObservationIgnored private var prefetchTask: Task<Void, Never>?
    @ObservationIgnored private var observers: [NotificationCenter.ObservationToken] = []

    private(set) var window: EventWindow
    private(set) var calendars: [EventCalendar] = []
    private(set) var selectedCalendars: Set<String>?
    private var pages: [EventWindow: TimelinePage] = [:]
    var isLoading: Bool { pages[window] == nil }
    var selection: String?

    // While another list loads, keep the last result and its date together.
    // Week pages stay tied to the continuous position of the pager.
    var displayedWindow: EventWindow {
        guard window.period != .week, isLoading else { return window }
        return pages.keys.first(where: { $0.period != .week }) ?? window
    }

    func page(for window: EventWindow) -> TimelinePage {
        pages[window] ?? TimelinePage(window: window)
    }

    var order: EventOrder {
        didSet {
            defaults.set(order.rawValue, forKey: "SortStyle")
            for key in pages.keys { pages[key]?.sort(by: order) }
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
        selection = nil
        defaults.set(period.rawValue, forKey: "Timespan")
        load(through: now, navigating: true)
    }

    func changePeriod(_ period: Period) {
        show(period, containing: anchor)
    }

    func selectCalendars(_ ids: Set<String>?) {
        guard selectedCalendars != ids else { return }
        selectedCalendars = ids
        defaults.set(ids?.sorted(), forKey: "calendarIdentifiers")
        pages.removeAll()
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
        prefetchTask?.cancel()
        // Health access can change in Settings. Never display the old readings on return.
        pages.removeAll()
    }

    @discardableResult
    func reload(after delay: Duration = .zero) -> Task<Void, Never> {
        let now = Date.now
        let requested = EventWindow(window.period, containing: anchor ?? now)
        if requested != window {
            window = requested
            selection = nil
        }
        return load(through: now, navigating: false, after: delay)
    }

    @discardableResult
    private func load(through now: Date, navigating: Bool, after delay: Duration = .zero) -> Task<Void, Never> {
        loadingTask?.cancel()
        prefetchTask?.cancel()
        let requested = window
        let nearby = requested.pages(through: now)
        pages = pages.filter { key, page in
            guard page.state == .ready else { return false }
            if requested.period != .week { return key.period != .week }
            // Retain adjacent weeks for the slide, but invalidate them on refresh.
            return navigating ? nearby.contains(key) : key == requested
        }
        let task = Task {
            do {
                if delay > .zero { try await Task.sleep(for: delay) }
                if !navigating || pages[requested] == nil || isCurrent {
                    try await read(requested, through: now)
                }
                try Task.checkCancellation()
                if pages[requested]?.event(id: selection) == nil { selection = nil }
            } catch {
                guard !Task.isCancelled else { return }
                selection = nil
                publish(TimelinePage(window: requested, state: .failed))
                return
            }

            // Finish the visible request first. Only warm immediate neighbors, one at a time.
            prefetchTask = Task(priority: .utility) {
                for other in nearby where other != requested && pages[other] == nil {
                    guard !Task.isCancelled else { return }
                    // A failed prefetch is retried when that week becomes visible.
                    try? await read(other, through: now)
                }
            }
        }
        loadingTask = task
        return task
    }

    private func read(_ target: EventWindow, through now: Date) async throws {
        try Task.checkCancellation()
        let source = try await calendarReader.load(window: target, selection: selectedCalendars, now: now)
        try Task.checkCancellation()
        let result = try await heartReader.measure(source, through: now)
        try Task.checkCancellation()
        if target == window { calendars = result.calendars }
        publish(TimelinePage(window: target, state: .ready,
                             measured: result.events.filter { $0.bpm != nil }.sorted(by: order.precedes),
                             missing: result.events.filter { $0.bpm == nil }.sorted(by: order.precedes),
                             readableFrom: result.readableFrom))
    }

    private func publish(_ page: TimelinePage) {
        if page.window.period == .week {
            pages[page.window] = page
        } else {
            // A single assignment swaps the old list for its complete replacement.
            pages = [page.window: page]
        }
    }
}
