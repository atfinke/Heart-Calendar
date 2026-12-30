import SwiftUI

struct HeartBackground: View {
    var height: CGFloat = 330
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Rectangle()
            .fill(.background)
            .overlay(alignment: .top) {
                LinearGradient(colors: [.heart.opacity(scheme == .dark ? 0.17 : 0.075), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: height)
                    // Keep the pinned sort header aligned with the tint behind the list.
                    .visualEffect { gradient, geometry in
                        gradient.offset(y: -geometry.frame(in: .global).minY)
                    }
            }
            .clipped()
            .ignoresSafeArea()
    }
}

struct DelayedProgress: View {
    let title: LocalizedStringKey
    @State private var visible = false

    var body: some View {
        ProgressView(title)
            .opacity(visible ? 1 : 0)
            .accessibilityHidden(!visible)
            .task {
                // Delay only the indicator. Fast local queries can finish in a few frames.
                do { try await Task.sleep(for: .milliseconds(200)) } catch { return }
                visible = true
            }
    }
}

struct CalendarNotice: View {
    let title: String
    let symbol: String
    let detail: String
    let action: String
    let perform: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol)
        } description: {
            Text(detail)
                .fixedSize(horizontal: false, vertical: true)
        } actions: {
            Button(action: perform) {
                Text(action)
                    .font(.headline)
                    .padding(.horizontal, 8)
            }
            .buttonStyle(.bordered)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
        }
    }
}

struct HeartBar: View {
    let height: CGFloat
    var muted = false

    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: 12, bottomLeadingRadius: 2,
                               bottomTrailingRadius: 2, topTrailingRadius: 12, style: .continuous)
            .fill(LinearGradient(colors: [Color(red: 1, green: 0.5, blue: 0.39),
                                          Color(red: 0.91, green: 0.09, blue: 0.3)],
                                 startPoint: .top, endPoint: .bottom))
            .frame(height: height)
            .opacity(muted ? 0.42 : 1)
    }
}

struct ChartGuides: View {
    var body: some View {
        VStack(spacing: 0) {
            Divider()
            Spacer()
            Divider()
            Spacer()
            Divider()
        }
        .opacity(0.55)
    }
}
