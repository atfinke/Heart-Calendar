import SwiftUI

enum SetupStep {
    case checking, welcome, health, settings, restricted, unavailable, ready
}

struct OnboardingView: View {
    let step: SetupStep
    let busy: Bool
    let failed: Bool
    let connect: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 24) {
                    Spacer(minLength: 0)
                    ExampleWeek()
                    VStack(spacing: 10) {
                        Text("Heart Calendar")
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("See your average heart rate during each calendar event. Tap an event to compare.")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    permissions
                    Spacer(minLength: 0)
                    if failed {
                        Text("Setup couldn’t finish. Unlock your iPhone and try again.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                    actions
                }
                .padding(.horizontal, 28)
                .padding(.vertical, 20)
                .frame(maxWidth: 480, minHeight: geometry.size.height)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .background { HeartBackground() }
    }

    @ViewBuilder private var permissions: some View {
        VStack(alignment: .leading, spacing: 24) {
            switch step {
            case .settings:
                permission("Calendar access is off", symbol: "calendar.badge.exclamationmark",
                           detail: "In Settings, open Privacy & Security → Calendars → Heart Calendar, " +
                            "then choose Full Access.")
            case .restricted:
                permission("Calendar access is restricted", symbol: "lock.fill",
                           detail: "This iPhone’s restrictions prevent Heart Calendar from reading events.")
            case .unavailable:
                permission("Health isn’t available", symbol: "heart.slash.fill",
                           detail: "Use Heart Calendar on an iPhone with access to Apple Health.")
            default:
                permission("Calendars", symbol: step == .health ? "checkmark.circle.fill" : "calendar",
                           detail: step == .health ? "Calendar access is on." :
                            "Full access lets Heart Calendar read event names and times. It never edits events.")
                permission("Heart Rate", symbol: "heart.fill",
                           detail: "Heart Calendar reads only your heart rate from Apple Health.")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func permission(_ title: String, symbol: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: symbol)
                .font(.title2.weight(.semibold))
                .foregroundStyle(Color.heart)
                .frame(width: 32, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.headline)
                Text(detail)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var actions: some View {
        VStack(spacing: 16) {
            Label("Matched privately on this iPhone", systemImage: "lock.fill")
                .font(.footnote)
                .foregroundStyle(.secondary)
            if step != .restricted && step != .unavailable {
                Button {
                    if step == .settings, let url = URL(string: UIApplication.openSettingsURLString) {
                        openURL(url)
                    } else {
                        connect()
                    }
                } label: {
                    Group {
                        if busy {
                            ProgressView().accessibilityLabel("Connecting")
                        } else {
                            Text(step == .settings ? "Open Settings" : "Continue")
                        }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 30)
                }
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .disabled(busy)
            }
        }
    }
}

private struct ExampleWeek: View {
    // A labeled illustration using the sample activities from Heart Data Mock.
    private let rates: [CGFloat] = [66, 85, 72, 135, 60, 92, 55]

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                Text("Tennis").fontWeight(.semibold)
                Image(systemName: "heart.fill").imageScale(.small)
                Text("135 BPM").fontWeight(.bold)
            }
            .font(.subheadline)
            .foregroundStyle(Color.heart)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.background, in: Capsule())
            .shadow(color: .heart.opacity(0.11), radius: 12, y: 5)
            HStack(alignment: .bottom, spacing: 0) {
                ForEach(rates.indices, id: \.self) { index in
                    HeartBar(height: rates[index] * 0.8, muted: index != 3)
                        .frame(width: 20)
                        .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 108)
            .background { ChartGuides() }
            Text("Example week").font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: 300)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example week. Tennis averaged 135 beats per minute.")
    }
}
