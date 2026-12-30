import StoreKit
import SwiftUI

struct EventListView: View {
    let onCalendarAccessLost: @MainActor () -> Void
    let onResult: @MainActor () -> Void

    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @Environment(\.requestReview) private var requestReview
    @State private var model = TimelineModel()
    @State private var showingCalendars = false
    @State private var appearance = Date.now

    var body: some View {
        VStack(spacing: 0) {
            if model.window.period == .week {
                controls
                    .padding(.horizontal, 20)
                    .frame(maxWidth: 620)
                WeekPager(window: model.window) { week in
                    model.show(.week, containing: week.interval.start)
                } content: { week in
                    timeline(for: week)
                }
            } else {
                timeline(for: model.window)
            }
        }
        .background { HeartBackground(height: model.window.period == .week ? 330 : 160) }
        .onChange(of: phase, initial: true) { _, current in
            if current == .active { model.activate(onCalendarAccessLost: onCalendarAccessLost) }
            if current == .background { model.suspend() }
        }
        .onChange(of: model.isLoading) { _, loading in
            if !loading { onResult() }
        }
        .onDisappear { model.suspend() }
        .sheet(isPresented: $showingCalendars) { CalendarSheet(model: model) }
        .sensoryFeedback(.selection, trigger: model.selection)
    }

    private var controls: some View {
        VStack(spacing: 0) {
            heading
            PeriodPicker(model: model)
                .padding(.vertical, 6)
        }
    }

    private func timeline(for window: EventWindow) -> some View {
        let page = model.page(for: window)
        let selected = page.event(id: model.selection)
        return ScrollView {
            LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                if window.period != .week { controls }
                if window.period == .week && !page.measured.isEmpty {
                    WeekChart(window: window, events: page.measured, selected: selected,
                              pick: compare)
                        .padding(.horizontal, -5)
                        .padding(.bottom, 8)
                }
                if page.measured.isEmpty {
                    emptyState(page)
                        .padding(.top, 32)
                } else {
                    if let start = page.readableFrom, start > window.interval.start {
                        Label(historyNote(from: start), systemImage: "heart.text.clipboard")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.vertical, 8)
                    }
                    Section {
                        ForEach(page.measured, id: \.rowID) { event in
                            Button { compare(event) } label: {
                                EventRow(event: event, reference: selected)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(model.selection == event.id ? "Stop comparing" : "Compare heart rates")
                        }
                    } header: {
                        sorting(reference: selected).transaction { $0.animation = nil }
                    }
                }
                if !model.hideMissing && !page.missing.isEmpty { missingEvents(page) }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 20)
            .frame(maxWidth: 620)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await model.reload().value }
    }

    @ViewBuilder private func missingEvents(_ page: TimelinePage) -> some View {
        Text(page.measured.isEmpty ? "Events" : "No Heart Rate Readings")
            .font(.headline)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 20)
            .padding(.bottom, 10)
            .accessibilityAddTraits(.isHeader)
        ForEach(page.missing, id: \.rowID) { event in
            EventRow(event: event, reference: nil)
        }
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
            .glassEffect(.regular.interactive(), in: .circle)
            .accessibilityLabel("Calendars")
        }
        .padding(.top, 12)
        .padding(.bottom, 6)
    }

    private func sorting(reference: CalendarEvent?) -> some View {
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
            if let reference, let bpm = reference.bpm {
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
        .background(.background)
    }

    private func historyNote(from date: Date) -> String {
        let start = date.formatted(date: .abbreviated, time: .shortened)
        return "Health is sharing heart rate readings from \(start) onward."
    }

    @ViewBuilder private func emptyState(_ page: TimelinePage) -> some View {
        if page.state == .loading {
            DelayedProgress(title: "Matching events…").padding(.top, 48)
        } else if page.state == .failed {
            CalendarNotice(title: "Couldn’t Load Events", symbol: "arrow.clockwise",
                           detail: "Unlock your iPhone and try again. You can also check Calendar and Health access.",
                           action: "Try Again") { model.reload() }
        } else if model.calendars.isEmpty {
            CalendarNotice(title: "No Calendars", symbol: "calendar",
                           detail: "Add a calendar in the Calendar app, then come back to see your events.",
                           action: "Refresh") { model.reload() }
        } else if !model.hasSelection {
            CalendarNotice(title: "No Calendars Selected", symbol: "calendar",
                           detail: "Choose which calendars to match with your heart rate.",
                           action: "Choose Calendars") { showingCalendars = true }
        } else if page.missing.isEmpty {
            CalendarNotice(title: "No Events", symbol: "calendar",
                           detail: "Only events that have started appear here. " +
                            "Try an earlier date or choose more calendars.",
                           action: "Previous \(page.window.period.title)", perform: previous)
        } else if let start = page.readableFrom {
            noReadings(since: start, page: page)
        } else {
            // HealthKit returns the same empty result for absent readings and denied read access.
            CalendarNotice(title: "No Matching Readings", symbol: "heart",
                           detail: "Try another date or check Heart Rate access in Settings under " +
                            "Privacy & Security → Health → Heart Calendar.",
                           action: "Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
            }
        }
    }

    private func noReadings(since start: Date, page: TimelinePage) -> CalendarNotice {
        let noSamples = "Health didn’t share any heart rate readings for these events. Try another date."
        if page.window.interval.start > start {
            return CalendarNotice(title: "No Matching Readings", symbol: "heart", detail: noSamples,
                                  action: "Previous \(page.window.period.title)", perform: previous)
        }

        // An earlier period would be entirely outside the shared history.
        let outsideHistory = page.missing.allSatisfy { $0.end <= start }
        let title = outsideHistory ? "Limited Heart Rate History" : "No Matching Readings"
        let detail = outsideHistory ? historyNote(from: start) : noSamples
        if page.window.period == .week && page.window.interval.contains(.now) {
            return CalendarNotice(title: title, symbol: "heart", detail: detail,
                                  action: "Choose Calendars") { showingCalendars = true }
        }
        return CalendarNotice(title: title, symbol: "heart", detail: detail,
                              action: "This Week") { model.show(.week, containing: nil) }
    }

    private func previous() {
        model.show(model.window.period, containing: model.window.adjacent(-1))
    }

    private func compare(_ event: CalendarEvent) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) {
            model.toggle(event)
        }
        guard model.selection == nil, model.page(for: model.window).measured.count > 1,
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
