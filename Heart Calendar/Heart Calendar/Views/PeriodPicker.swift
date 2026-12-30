import SwiftUI

struct PeriodPicker: View {
    let model: TimelineModel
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
                HStack(spacing: 6) {
                    Text(displayed.title)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .minimumScaleFactor(0.85)
                        .contentTransition(.opacity)
                    Image(systemName: "chevron.down").font(.caption.bold()).foregroundStyle(.secondary)
                }
                .foregroundStyle(Color.primary)
                .frame(minHeight: 44)
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: displayed)
            }
            .accessibilityLabel("\(displayed.period.title), \(displayed.title)")
            .accessibilityHint("Change date range")
            Spacer()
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
            .glassEffect()
        }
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
