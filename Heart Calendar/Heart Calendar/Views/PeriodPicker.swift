import SwiftUI

struct PeriodPicker: View {
    let model: TimelineModel
    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 24
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let displayed = model.displayedWindow
        HStack(spacing: 8) {
            Menu {
                if !model.isCurrent {
                    Button("Today", systemImage: "calendar") {
                        model.show(model.window.period, containing: nil)
                    }
                }
                Picker("Range", selection: Binding(get: { model.window.period }, set: model.changePeriod)) {
                    ForEach(Period.allCases, id: \.self) { period in
                        Text(period.title).tag(period)
                    }
                }
            } label: {
                dateLabel(displayed)
            }
            .accessibilityAddTraits(.isHeader)
            .accessibilityLabel("\(displayed.period.title), \(displayed.title)")
            .accessibilityHint("Change date range")
            Spacer(minLength: 0)
                .overlay {
                    if displayed != model.window {
                        DelayedProgress(title: "Matching events…")
                            .labelsHidden()
                            .controlSize(.small)
                    }
                }
            HStack(spacing: 0) {
                step(-1, symbol: "chevron.backward")
                step(1, symbol: "chevron.forward")
                    .disabled(model.isCurrent)
            }
            .glassEffect(.regular, in: .capsule)
        }
    }

    private func dateLabel(_ window: EventWindow) -> some View {
        HStack(spacing: 6) {
            ViewThatFits(in: .horizontal) {
                Text(window.title).fixedSize()
                Text(window.compactTitle).minimumScaleFactor(0.65)
            }
            .font(.system(size: titleSize, weight: .bold))
            .lineLimit(1)
            .contentTransition(.opacity)
            Image(systemName: "chevron.down")
                .font(.subheadline.bold())
                .foregroundStyle(.secondary)
        }
        .foregroundStyle(Color.primary)
        .frame(minHeight: 44)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: window)
    }

    private func step(_ offset: Int, symbol: String) -> some View {
        let direction = offset == -1 ? "Previous" : "Next"
        return Button {
            if let date = model.window.adjacent(offset) {
                model.show(model.window.period, containing: date)
            }
        } label: {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.borderless)
        .tint(.primary)
        .accessibilityLabel("\(direction) \(model.window.period.title.lowercased())")
    }
}
