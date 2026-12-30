import SwiftUI

struct CalendarSheet: View {
    let model: TimelineModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var selection: Set<String>?
    @State private var hideMissing: Bool

    init(model: TimelineModel) {
        self.model = model
        _selection = State(initialValue: model.selectedCalendars)
        _hideMissing = State(initialValue: model.hideMissing)
    }

    private var all: Set<String> { Set(model.calendars.map(\.id)) }
    private var enabled: Set<String> { (selection ?? all).intersection(all) }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(model.calendars) { calendar in
                        calendarButton(for: calendar)
                    }
                } header: {
                    HStack {
                        Text("\(enabled.count) of \(model.calendars.count) selected")
                        Spacer()
                        if !all.isEmpty {
                            Button(enabled == all ? "Deselect All" : "Select All") {
                                selection = enabled == all ? [] : nil
                            }
                            .textCase(nil)
                        }
                    }
                }
                Section {
                    Toggle("Hide events without readings", isOn: $hideMissing)
                } footer: {
                    Text("Each event appears on its start day. Its average uses readings taken during the event.")
                }
            }
            .navigationTitle("Calendars")
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done", systemImage: "checkmark") { dismiss() }
                }
            }
        }
        .presentationDetents(detents)
        .onDisappear {
            model.apply(calendars: selection, hideMissing: hideMissing)
        }
    }

    private var detents: Set<PresentationDetent> {
        let count = model.calendars.count
        if count > 7 || typeSize > .large { return [.large] }
        // Leave room for the filters below the calendar rows on a typical iPhone.
        return [.height(260 + CGFloat(count) * 60), .large]
    }

    private func calendarButton(for calendar: EventCalendar) -> some View {
        let checked = enabled.contains(calendar.id)
        return Button {
            var updated = enabled
            if checked {
                updated.remove(calendar.id)
            } else {
                updated.insert(calendar.id)
            }
            selection = updated == all ? nil : updated
        } label: {
            HStack(spacing: 12) {
                Circle().fill(calendar.color).frame(width: 11, height: 11)
                VStack(alignment: .leading) {
                    Text(calendar.title).foregroundStyle(.primary)
                    if !calendar.account.isEmpty {
                        Text(calendar.account).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if checked {
                    Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.heart)
                }
            }
            .foregroundStyle(Color.primary)
            .contentShape(Rectangle())
        }
        .accessibilityAddTraits(checked ? .isSelected : [])
    }
}
