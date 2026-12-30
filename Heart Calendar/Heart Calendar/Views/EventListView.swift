import Combine
import EventKit
import StoreKit
import SwiftUI

struct EventListView: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.requestReview) private var requestReview
    @State private var model = TimelineModel()
    @State private var showingCalendars = false
    @State private var appearance = Date.now

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                heading
                PeriodPicker(model: model)
                    .padding(.vertical, 6)
                if model.window.period == .week && !model.measured.isEmpty {
                    WeekChart(window: model.window, events: model.measured, selected: model.selectedEvent,
                              pick: compare)
                        .padding(.horizontal, -5)
                        .padding(.bottom, 8)
                }
                if model.measured.isEmpty {
                    emptyState
                } else {
                    if let limit = availabilityNote {
                        Label(limit, systemImage: "heart.text.clipboard")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                    }
                    Section {
                        ForEach(model.measured, id: \.rowID) { event in
                            Button { compare(event) } label: {
                                EventRow(event: event, reference: model.selectedEvent)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(model.selection == event.id ? "Stop comparing" : "Compare heart rates")
                        }
                    } header: {
                        sorting
                    }
                }
                if !model.hideMissing && !model.missing.isEmpty {
                    Text("No Heart Rate Readings")
                        .font(.headline)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 20)
                        .padding(.bottom, 10)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(model.missing, id: \.rowID) { event in
                        EventRow(event: event, reference: nil)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .background { HeartBackground(height: model.window.period == .week ? 330 : 160) }
        .refreshable { await model.reload().value }
        .onChange(of: phase, initial: true) { _, current in
            if current == .active { model.reload() }
            if current == .background { model.suspend() }
        }
        .onReceive(storeChanges) { _ in
            if phase == .active { model.reload() }
        }
        .onDisappear { model.cancel() }
        .sheet(isPresented: $showingCalendars) { CalendarSheet(model: model) }
        .sensoryFeedback(.selection, trigger: model.selection)
    }

    private var storeChanges: some Publisher<Notification, Never> {
        Publishers.Merge(
            NotificationCenter.default.publisher(for: .EKEventStoreChanged),
            NotificationCenter.default.publisher(for: UIApplication.significantTimeChangeNotification)
        )
        .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
    }

    private var heading: some View {
        HStack(spacing: 8) {
            Text("Heart Calendar")
                .font(.largeTitle.bold())
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            Button {
                showingCalendars = true
            } label: {
                Image(systemName: "calendar")
                    .font(.title3.weight(.medium))
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .controlSurface(Circle())
            .accessibilityLabel("Calendars")
        }
        .padding(.top, 12)
        .padding(.bottom, 6)
    }

    private var sorting: some View {
        @Bindable var model = model
        return HStack {
            Menu {
                Picker("Sort events", selection: $model.order) {
                    ForEach(EventOrder.allCases, id: \.self) { order in
                        Text(order.title).tag(order)
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Text(model.order.title).font(.subheadline.weight(.semibold))
                    Image(systemName: "chevron.down").font(.caption2.bold()).foregroundStyle(.secondary)
                }
                .foregroundStyle(Color.primary)
                .frame(minHeight: 44)
            }
            .accessibilityLabel("Sort events, \(model.order.title)")
            Spacer()
            if let reference = model.selectedEvent, let bpm = reference.bpm {
                Button { compare(reference) } label: {
                    HStack(spacing: 5) {
                        ViewThatFits(in: .horizontal) {
                            Text("vs. \(reference.title) · \(bpm) BPM").lineLimit(1)
                            Text("vs. \(bpm) BPM")
                        }
                        Image(systemName: "xmark.circle.fill")
                    }
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44)
                }
                .accessibilityLabel("Stop comparing with \(reference.title), \(bpm) beats per minute")
            } else {
                HStack(spacing: 4) {
                    Image(systemName: "heart.fill").imageScale(.small).foregroundStyle(Color.heart)
                    Text("Avg BPM").foregroundStyle(.secondary)
                }
                .font(.subheadline.weight(.medium))
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Average beats per minute")
            }
        }
        .background(Color(.systemBackground))
    }

    private var availabilityNote: String? {
        guard let date = model.readableFrom, date > model.window.interval.start else { return nil }
        let start = date.formatted(date: .abbreviated, time: .shortened)
        return "Health is sharing heart rate readings from \(start) onward."
    }

    @ViewBuilder private var emptyState: some View {
        if model.isLoading {
            ProgressView("Matching events…").padding(.top, 80)
        } else if model.failed {
            message("Couldn’t Load Events", symbol: "arrow.clockwise",
                    detail: "Unlock your iPhone and try again. You can also review access in Calendar and Health.",
                    action: "Try Again") { model.reload() }
        } else if model.calendars.isEmpty {
            message("No Calendars", symbol: "calendar",
                    detail: "Add a calendar in the Calendar app, then come back to see your events.",
                    action: "Refresh") { model.reload() }
        } else if !model.hasSelection {
            message("Choose Calendars", symbol: "calendar",
                    detail: "Select the calendars you want to match with heart rate readings.",
                    action: "Choose Calendars") { showingCalendars = true }
        } else if model.missing.isEmpty {
            message("No Events", symbol: "calendar",
                    detail: "Only events that have started appear here. Try an earlier date or choose more calendars.",
                    action: "Previous \(model.window.period.title)", perform: previous)
        } else if let limit = availabilityNote {
            message("Limited Heart Rate History", symbol: "heart", detail: limit,
                    action: "This Week") { model.show(.week, containing: nil) }
        } else {
            message("No Matching Readings", symbol: "heart",
                    detail: "Check Health for readings during these events. To review access, " +
                        "open Settings → Privacy & Security → Health → Heart Calendar.",
                    action: "Previous \(model.window.period.title)", perform: previous)
        }
    }

    private func message(_ title: String, symbol: String, detail: String, action: String,
                         perform: @escaping () -> Void) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(detail)
        } actions: {
            Button(action, action: perform).buttonStyle(.bordered)
        }
        .padding(.top, 32)
    }

    private func previous() {
        model.show(model.window.period, containing: model.window.adjacent(-1))
    }

    private func compare(_ event: CalendarEvent) {
        model.toggle(event)
        guard model.selection == nil, model.measured.count > 1,
              Date.now.timeIntervalSince(appearance) > 120 else { return }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        guard let version, UserDefaults.standard.string(forKey: "reviewVersion") != version else { return }
        UserDefaults.standard.set(version, forKey: "reviewVersion")
        requestReview()
    }
}

private extension CalendarEvent {
    // The lazy stack can reuse a measured button for the same event after access changes.
    var rowID: String { (bpm == nil ? "missing/" : "measured/") + id }
}
