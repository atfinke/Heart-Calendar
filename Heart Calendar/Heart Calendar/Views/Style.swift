import SwiftUI

extension Color {
    static let heart = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            UIColor(red: 1, green: 0.34, blue: 0.47, alpha: 1)
        } else {
            UIColor(red: 0.79, green: 0.03, blue: 0.23, alpha: 1)
        }
    })
}

struct HeartBackground: View {
    var height: CGFloat = 330
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Color(.systemBackground)
            .overlay(alignment: .top) {
                LinearGradient(colors: [.heart.opacity(scheme == .dark ? 0.17 : 0.075), .clear],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: height)
            }
            .ignoresSafeArea()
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

extension View {
    @ViewBuilder
    func controlSurface<S: Shape>(_ shape: S) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular, in: shape)
        } else {
            background(.regularMaterial, in: shape)
        }
    }

    @ViewBuilder
    func primaryAction() -> some View {
        if #available(iOS 26, *) {
            buttonStyle(.glassProminent)
        } else {
            buttonStyle(.borderedProminent)
        }
    }
}
