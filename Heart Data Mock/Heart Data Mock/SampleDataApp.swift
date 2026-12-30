import SwiftUI

#if !targetEnvironment(simulator)
#error("Heart Data Mock is for iOS Simulator only.")
#endif

@main
struct SampleDataApp: App {
    var body: some Scene {
        WindowGroup {
            SampleWeekView()
                .tint(.pink)
        }
    }
}

private struct SampleWeekView: View {
    @State private var busy = false
    @State private var added = false
    @State private var problem: String?
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Label("Fitness", systemImage: "figure.run").foregroundStyle(.green)
                    Label("Personal", systemImage: "calendar").foregroundStyle(.blue)
                    Label("Work", systemImage: "briefcase.fill").foregroundStyle(.purple)
                } header: {
                    Text("Last week")
                } footer: {
                    Text("Adds \(SampleWeek.eventCount) events in three local sample calendars and \(SampleWeek.readingCount) synthetic heart rate readings. " +
                         "Use a disposable simulator. This never deletes existing data.")
                }

                Section {
                    if added {
                        Label("Sample week ready", systemImage: "checkmark.circle.fill")
                        Text("Open Heart Calendar, choose Week, then tap the left arrow. " +
                             "Choose the three calendars marked Sample to see just these events.")
                    } else {
                        Button("Add Sample Week") {
                            Task { await addWeek() }
                        }
                        .disabled(busy)
                        if busy { ProgressView("Adding samples…") }
                        if let problem {
                            Text(problem).foregroundStyle(.secondary)
                            Button("Open Settings") {
                                if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Heart Data Mock")
        }
    }

    private func addWeek() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        problem = nil
        do {
            try await SampleWeek.add()
            added = true
        } catch {
            problem = error.localizedDescription
        }
    }
}
