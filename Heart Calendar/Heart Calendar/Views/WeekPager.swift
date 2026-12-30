import SwiftUI

/// A week is one horizontal page. The inner event lists keep their own vertical scrolling.
struct WeekPager<Content: View>: View {
    let window: EventWindow
    let select: (EventWindow) -> Void
    let content: (EventWindow) -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var weeks: [EventWindow]
    @State private var position: ScrollPosition

    init(window: EventWindow, select: @escaping (EventWindow) -> Void,
         @ViewBuilder content: @escaping (EventWindow) -> Content) {
        self.window = window
        self.select = select
        self.content = content
        _weeks = State(initialValue: window.pages(through: .now))
        _position = State(initialValue: ScrollPosition(id: window, anchor: .center))
    }

    var body: some View {
        ScrollView(.horizontal) {
            LazyHStack(spacing: 0) {
                ForEach(weeks, id: \.self) { week in
                    content(week)
                        .containerRelativeFrame(.horizontal)
                        .accessibilityHidden(week != window)
                        .id(week)
                }
            }
            .scrollTargetLayout()
        }
        // A side status bar is outside the page width, but inside the scroll view.
        .mask { Rectangle().ignoresSafeArea(.container, edges: .vertical) }
        .contentShape(.rect)
        .scrollIndicators(.hidden, axes: .horizontal)
        .scrollTargetBehavior(.paging)
        .defaultScrollAnchor(window.interval.contains(.now) ? .trailing : .center, for: .initialOffset)
        .scrollPosition($position, anchor: .center)
        .onScrollPhaseChange { _, phase in
            // Keep both pages stable under the finger, including on a cancelled swipe.
            guard phase == .idle, let landed = position.viewID(type: EventWindow.self) else { return }
            if landed != window { select(landed) }
            weeks = landed.pages(through: .now)
        }
        .onChange(of: window) { _, target in
            guard position.viewID(type: EventWindow.self) != target else { return }
            if weeks.contains(target) && !reduceMotion {
                withAnimation(.smooth(duration: 0.34)) {
                    position.scrollTo(id: target, anchor: .center)
                }
            } else {
                // A jump to Today can span an arbitrary number of weeks.
                weeks = target.pages(through: .now)
                position.scrollTo(id: target, anchor: .center)
            }
        }
    }
}
