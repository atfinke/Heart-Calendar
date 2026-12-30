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
    @AppStorage("completedSetup") private var completedSetup = false
    @State private var access: SetupStep = .checking
    @State private var isRequesting = false
    @State private var requestFailed = false

    var body: some View {
        Group {
            switch access {
            case .checking:
                ProgressView("Checking access…")
            case .ready:
                EventListView()
            default:
                OnboardingView(step: access, busy: isRequesting, failed: requestFailed) {
                    Task { await connect() }
                }
            }
        }
        .task(id: phase) {
            if phase == .active { await checkAccess() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .EKEventStoreChanged)) { _ in
            if !isRequesting, access == .ready, let problem = calendarStep {
                access = problem
            }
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
        } else {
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
        guard !isRequesting else { return }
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
            access = calendarStep ?? .ready
        } catch {
            access = calendarStep ?? .health
            requestFailed = access == .welcome || access == .health
        }
    }
}
