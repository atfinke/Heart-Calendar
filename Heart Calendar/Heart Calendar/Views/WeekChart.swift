import SwiftUI

struct WeekChart: View {
    let window: EventWindow
    let events: [CalendarEvent]
    let selected: CalendarEvent?
    let pick: (CalendarEvent) -> Void

    private let plotHeight: CGFloat = 104

    var body: some View {
        let peak = events.max { ($0.bpm ?? 0) < ($1.bpm ?? 0) }
        let scale = max(20, ceil(CGFloat(peak?.bpm ?? 0) / 20) * 20)
        let marked = selected ?? peak
        let groups = Dictionary(grouping: events) { window.calendar.startOfDay(for: $0.start) }
        HStack(spacing: 0) {
            ForEach(window.days, id: \.self) { date in
                let readings = (groups[date] ?? []).sorted(by: EventOrder.oldest.precedes)
                WeekDay(date: date, readings: readings, marked: marked,
                        hasSelection: selected != nil, factor: plotHeight / scale, pick: pick)
                    .frame(maxWidth: .infinity)
            }
        }
        .background(alignment: .top) {
            ChartGuides()
                .frame(height: plotHeight)
                .padding(.top, 26)
                .padding(.horizontal, 5)
        }
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .contain)
    }
}

private struct WeekDay: View {
    let date: Date
    let readings: [CalendarEvent]
    let marked: CalendarEvent?
    let hasSelection: Bool
    let factor: CGFloat
    let pick: (CalendarEvent) -> Void

    @Environment(\.colorScheme) private var scheme

    private var marker: CalendarEvent? {
        readings.first { $0.id == marked?.id }
    }

    private var selected: Bool { hasSelection && marker != nil }

    private var next: CalendarEvent? {
        guard hasSelection, let index = readings.firstIndex(where: { $0.id == marked?.id }) else {
            return readings.first
        }
        return readings.dropFirst(index + 1).first
    }

    var body: some View {
        let name = date.formatted(date: .complete, time: .omitted)
        if readings.isEmpty {
            column
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(name)
                .accessibilityValue("No readings")
        } else {
            Button {
                if let event = next ?? marker { pick(event) }
            } label: {
                column
            }
            .buttonStyle(.plain)
            .accessibilityLabel(name)
            .accessibilityValue(accessibilitySummary)
            .accessibilityHint(next.map { "Highlight \($0.title)" } ?? "Clear selection")
            .accessibilityAddTraits(selected ? .isSelected : [])
        }
    }

    private var column: some View {
        VStack(spacing: 7) {
            bars
            dateLabel
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private var bars: some View {
        let gap: CGFloat = readings.count > 10 ? 0 : readings.count > 4 ? 1 : 3
        return VStack(spacing: 4) {
            if !hasSelection, let bpm = marker?.bpm {
                HStack(spacing: 2) {
                    Image(systemName: "heart.fill").imageScale(.small)
                    Text(bpm, format: .number)
                }
                .font(.footnote.bold())
                .foregroundStyle(Color.heart)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            }
            HStack(alignment: .bottom, spacing: gap) {
                ForEach(readings) { event in
                    HeartBar(height: CGFloat(event.bpm ?? 0) * factor,
                             muted: hasSelection && event.id != marked?.id)
                        .frame(maxWidth: 13)
                        .overlay(alignment: .bottom) {
                            if hasSelection, event.id == marked?.id, let bpm = event.bpm {
                                // Use the selected bar's center but clear every bar in this day.
                                let tallest = CGFloat(readings.compactMap(\.bpm).max() ?? bpm) * factor
                                Text(bpm, format: .number)
                                    .font(.footnote.bold())
                                    .foregroundStyle(Color.heart)
                                    .fixedSize()
                                    .offset(y: -tallest - 4)
                            }
                        }
                }
            }
            .padding(.horizontal, 3)
        }
        .frame(maxWidth: .infinity, minHeight: 130, maxHeight: 130, alignment: .bottom)
    }

    private var dateLabel: some View {
        let ink = scheme == .dark ? Color.black : .white
        return VStack(spacing: 2) {
            Text(date, format: .dateTime.weekday(.abbreviated))
                .font(.caption.weight(.medium))
                .foregroundStyle(selected ? ink : .secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(date, format: .dateTime.day())
                .font(.body.weight(readings.isEmpty ? .regular : .semibold))
                .foregroundStyle(selected ? ink : readings.isEmpty ? Color.secondary : .primary)
        }
        .frame(maxWidth: 38, minHeight: 52)
        .background(selected ? Color.heart : .clear, in: Capsule())
    }

    private var accessibilitySummary: String {
        readings.map { event in
            let name = selected && event.id == marker?.id ? "Selected, \(event.title)" : event.title
            return "\(name), \(event.bpm ?? 0) beats per minute"
        }.joined(separator: ". ")
    }
}
