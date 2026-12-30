import EventKit
import HealthKit
import SwiftUI

@main
struct HeartCalendarApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .tint(.heart)
        }
    }
}

private struct RootView: View {
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("completedSetup") private var completedSetup = false
    @State private var access: SetupStep = .checking
    @State private var isRequesting = false
    @State private var requestFailed = false

    var body: some View {
        ZStack {
            // Mount the timeline once, behind the existing setup screen, while it loads.
            if access == .matching || access == .ready {
                EventListView(onCalendarAccessLost: {
                    access = calendarStep ?? .ready
                }, onResult: revealTimeline)
                .allowsHitTesting(access == .ready)
                .accessibilityHidden(access != .ready)
            }
            if access == .checking {
                DelayedProgress(title: "Checking access…")
            } else if access != .ready {
                OnboardingView(step: access, busy: isRequesting || access == .matching, failed: requestFailed) {
                    Task { await connect() }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .task(id: phase) {
            if phase == .active { await checkAccess() }
        }
    }

    private func revealTimeline() {
        guard access == .matching else { return }
        if let problem = calendarStep {
            access = problem
            return
        }
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.24)) {
            access = .ready
        }
    }

    private var calendarStep: SetupStep? {
        switch EKEventStore.authorizationStatus(for: .event) {
        case .fullAccess: nil
        case .notDetermined: .welcome
        case .restricted: .restricted
        case .denied, .writeOnly: .settings
        @unknown default: .settings
        }
    }

    private func checkAccess() async {
        guard !isRequesting else { return }
        guard HKHealthStore.isHealthDataAvailable() else {
            access = .unavailable
            return
        }
        if let step = calendarStep {
            access = step
        } else if !completedSetup {
            access = .health
        } else if access != .matching {
            do {
                let needsRequest = try await HeartRateReader().needsRequest
                guard !Task.isCancelled, !isRequesting else { return }
                access = calendarStep ?? (needsRequest ? .health : .ready)
            } catch {
                guard !Task.isCancelled, !isRequesting else { return }
                access = .health
                requestFailed = true
            }
        }
    }

    private func connect() async {
        guard !isRequesting, access == .welcome || access == .health else { return }
        isRequesting = true
        requestFailed = false
        defer { isRequesting = false }
        do {
            if calendarStep == .welcome {
                _ = try await EKEventStore().requestFullAccessToEvents()
            }
            if let step = calendarStep {
                access = step
                return
            }
            access = .health
            try await HeartRateReader().requestAccess()
            // A completed request never tells us whether Health granted read access.
            completedSetup = true
            access = calendarStep ?? .matching
        } catch {
            access = calendarStep ?? .health
            requestFailed = access == .welcome || access == .health
        }
    }
}
