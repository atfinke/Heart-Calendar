import SwiftUI

enum SetupStep {
    case checking, welcome, health, settings, restricted, unavailable, matching, ready
}

struct OnboardingView: View {
    let step: SetupStep
    let busy: Bool
    let failed: Bool
    let connect: () -> Void

    @Environment(\.openURL) private var openURL
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            switch step {
            case .settings:
                CalendarNotice(title: "Calendar Access Needed", symbol: "calendar.badge.exclamationmark",
                               detail: "In Settings, open Privacy & Security → Calendars → Heart Calendar " +
                                "and choose Full Access.",
                               action: "Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            case .restricted:
                ContentUnavailableView("Calendar Access Restricted", systemImage: "lock",
                                       description: Text("This iPhone doesn’t allow access to calendar events."))
            case .unavailable:
                ContentUnavailableView("Health Unavailable", systemImage: "heart.slash",
                                       description: Text("Use Heart Calendar on an iPhone with Apple Health."))
            default:
                welcome
            }
        }
        .background { HeartBackground() }
    }

    private var welcome: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: 24) {
                    Spacer(minLength: 0)
                    ExampleWeek()
                    VStack(spacing: 10) {
                        Text("Heart Calendar")
                            .font(.largeTitle.bold())
                            .accessibilityAddTraits(.isHeader)
                        Text("Each bar shows your average heart rate for one event. Tap an event to highlight it.")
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
    }

    private var permissions: some View {
        let connected = step == .health || step == .matching
        return VStack(alignment: .leading, spacing: 24) {
            // Keep the same text metrics while the two system permission sheets hand off.
            permission("Calendars", symbol: connected ? "checkmark.circle.fill" : "calendar",
                       detail: "Full access lets Heart Calendar read event names and times. It never edits events.")
                .accessibilityValue(connected ? "Full access granted" : "")
            permission("Heart Rate", symbol: "heart.fill",
                       detail: "Heart Calendar reads only your heart rate from Apple Health.")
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
            Button(action: connect) {
                Text("Continue")
                    .font(.headline)
                    .opacity(busy ? 0 : 1)
                    .frame(maxWidth: .infinity, minHeight: 30)
                    .overlay {
                        if busy {
                            ProgressView()
                                .controlSize(.regular)
                                .tint(.white)
                        }
                    }
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: busy)
            }
            .buttonStyle(.glassProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .allowsHitTesting(!busy)
            .accessibilityLabel(step == .matching ? "Matching events" : busy ? "Connecting" : "Continue")
            .accessibilityRespondsToUserInteraction(!busy)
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
