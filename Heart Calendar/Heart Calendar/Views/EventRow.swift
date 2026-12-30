import SwiftUI

struct EventRow: View {
    let event: CalendarEvent
    let selected: Bool

    @ScaledMetric(relativeTo: .title) private var pointSize = 27
    @Environment(\.dynamicTypeSize) private var size

    var body: some View {
        let layout = size.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(spacing: 12))
        VStack(spacing: 0) {
            Divider().opacity(0.6)
            layout {
                VStack(alignment: .leading, spacing: 4) {
                    Text(event.title)
                        .font(event.bpm == nil ? .body : .headline)
                        .foregroundStyle(titleColor)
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

    private var titleColor: Color {
        guard event.bpm != nil else { return .secondary }
        return selected ? .heart : .primary
    }

    @ViewBuilder private var average: some View {
        if let bpm = event.bpm {
            Text(bpm, format: .number)
                .font(.system(size: pointSize, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(selected ? Color.heart : .primary)
                .fixedSize()
        } else {
            Text("—").font(.title3).foregroundStyle(.tertiary)
        }
    }

    private var spokenAverage: String {
        guard let bpm = event.bpm else { return "No heart rate readings" }
        return "\(bpm) beats per minute"
    }
}
