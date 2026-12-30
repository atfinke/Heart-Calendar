import SwiftUI

struct EventRow: View {
    let event: CalendarEvent
    let reference: CalendarEvent?

    @ScaledMetric(relativeTo: .title) private var pointSize = 27
    @Environment(\.dynamicTypeSize) private var size

    private var selected: Bool { reference?.id == event.id }

    private var difference: String? {
        guard !selected, let bpm = event.bpm, let other = reference?.bpm else { return nil }
        let delta = bpm - other
        return delta.formatted(.number.sign(strategy: .always(includingZero: false)))
    }

    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        VStack(spacing: 0) {
            Divider().opacity(0.6)
            layout {
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.title)
                        .font(.headline)
                        .foregroundStyle(selected ? Color.heart : .primary)
                        .multilineTextAlignment(.leading)
                        .lineLimit(size.isAccessibilitySize ? nil : 2)
                    HStack(spacing: 6) {
                        Circle().fill(event.calendar.color).frame(width: 8, height: 8)
                        Text(event.subtitle)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                average
            }
            .padding(.vertical, 9)
            .frame(minHeight: 67)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(event.title), \(event.calendar.title) calendar, \(event.subtitle)")
        .accessibilityValue(spokenAverage)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    @ViewBuilder private var average: some View {
        if let bpm = event.bpm {
            VStack(alignment: .trailing, spacing: 1) {
                HStack(spacing: 7) {
                    if selected {
                        Image(systemName: "heart.fill").font(.subheadline)
                    }
                    Text(bpm, format: .number)
                        .font(.system(size: pointSize, weight: .bold, design: .rounded))
                        .monospacedDigit()
                }
                .foregroundStyle(selected ? Color.heart : .primary)
                if let difference {
                    Text(difference)
                        .font(.footnote.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            .fixedSize()
        } else {
            Text("—").font(.title3).foregroundStyle(.tertiary)
        }
    }

    private var spokenAverage: String {
        guard let bpm = event.bpm else { return "No heart rate readings" }
        let value = "\(bpm) beats per minute"
        if let reference, let difference { return "\(value), \(difference) compared with \(reference.title)" }
        return value
    }
}
