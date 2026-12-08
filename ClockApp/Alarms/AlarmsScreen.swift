import SwiftUI

struct AlarmsScreen: View {
    @State private var store = AlarmStore()
    @State private var editorAlarm: ClockAlarmItem?
    @State private var isEditing = false

    private var sleepAlarm: ClockAlarmItem? {
        store.alarms.first(where: \.isSleep)
    }

    private var otherAlarms: [ClockAlarmItem] {
        store.alarms.filter { !$0.isSleep }
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if let sleepAlarm {
                        alarmRow(sleepAlarm)
                    } else {
                        HStack {
                            Text("No alarm")
                                .foregroundStyle(.secondary)
                            Spacer()
                            Button("Set Up") {
                                editorAlarm = ClockAlarmItem.new(isSleep: true)
                            }
                            .font(.headline)
                            .foregroundStyle(.orange)
                            .buttonStyle(.borderedProminent)
                            .tint(.gray.opacity(0.25))
                        }
                        .padding(.vertical, 8)
                    }
                } header: {
                    Label("Sleep | Wake Up", systemImage: "bed.double.fill")
                        .font(.headline)
                        .foregroundStyle(.primary)
                }

                Section("Others") {
                    ForEach(otherAlarms) { alarm in
                        alarmRow(alarm)
                    }
                    .onDelete { offsets in
                        delete(from: otherAlarms, at: offsets)
                    }
                }
            }
            .listStyle(.plain)
            .environment(\.editMode, .constant(isEditing ? .active : .inactive))
            .navigationTitle("Alarms")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button(isEditing ? "Done" : "Edit") {
                        withAnimation { isEditing.toggle() }
                    }
                    .font(.system(size: 16, weight: .medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        editorAlarm = ClockAlarmItem.new()
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 19, weight: .medium))
                            .foregroundStyle(.white)
                            .frame(width: 44, height: 44)
                            .background(Color(uiColor: .tertiarySystemFill), in: Circle())
                    }
                    .accessibilityLabel("Add Alarm")
                }
            }
            .sheet(item: $editorAlarm) { alarm in
                AlarmEditorView(alarm: alarm) { updated in
                    Task { await store.save(updated) }
                }
            }
            .alert("Unable to Schedule Alarm", isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) { store.errorMessage = nil }
            } message: {
                Text(store.errorMessage ?? "")
            }
        }
    }

    private func alarmRow(_ alarm: ClockAlarmItem) -> some View {
        HStack(spacing: 12) {
            Button {
                editorAlarm = alarm
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(alarm.time, format: .dateTime.hour().minute())
                        .font(.system(size: 54, weight: .light, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(alarm.isEnabled ? .primary : .secondary)
                    HStack(spacing: 5) {
                        Text(alarm.isSleep ? String(localized: "Wake Up") : (alarm.label.isEmpty ? String(localized: "Alarm") : alarm.label))
                        if !alarm.weekdays.isEmpty {
                            Text("·")
                            Text(weekdaySummary(alarm.weekdays))
                                .lineLimit(1)
                        }
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Toggle("Alarm Enabled", isOn: Binding(
                get: { alarm.isEnabled },
                set: { enabled in Task { await store.setEnabled(alarm, enabled: enabled) } }
            ))
            .labelsHidden()
            .tint(.orange)
            .fixedSize()
        }
        .padding(.vertical, 8)
        .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16))
    }

    private func weekdaySummary(_ weekdays: [Int]) -> String {
        let formatter = DateFormatter()
        let symbols = formatter.shortWeekdaySymbols ?? []
        return weekdays.sorted().compactMap { index in
            guard (1...7).contains(index), symbols.indices.contains(index - 1) else { return nil }
            return symbols[index - 1]
        }.joined(separator: ", ")
    }

    private func delete(from section: [ClockAlarmItem], at offsets: IndexSet) {
        let ids = Set(offsets.compactMap { section.indices.contains($0) ? section[$0].id : nil })
        let globalOffsets = IndexSet(store.alarms.enumerated().compactMap { index, item in
            ids.contains(item.id) ? index : nil
        })
        store.delete(at: globalOffsets)
    }
}

private struct AlarmEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: ClockAlarmItem
    @State private var selectedTime: Date
    @State private var selectedDays: Set<Int>
    @State private var isEnabled: Bool

    let onSave: (ClockAlarmItem) -> Void

    init(alarm: ClockAlarmItem, onSave: @escaping (ClockAlarmItem) -> Void) {
        self.onSave = onSave
        _draft = State(initialValue: alarm)
        _selectedTime = State(initialValue: alarm.time)
        _selectedDays = State(initialValue: Set(alarm.weekdays))
        _isEnabled = State(initialValue: alarm.isEnabled)
    }

    var body: some View {
        NavigationStack {
            Form {
                DatePicker("Time", selection: $selectedTime, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)

                Section("Label") {
                    TextField(draft.isSleep ? "Wake Up" : "Alarm", text: $draft.label)
                        .textInputAutocapitalization(.sentences)
                        .autocorrectionDisabled()
                }

                Section("Repeat") {
                    HStack(spacing: 0) {
                        ForEach(1...7, id: \.self) { day in
                            Button {
                                if selectedDays.contains(day) {
                                    selectedDays.remove(day)
                                } else {
                                    selectedDays.insert(day)
                                }
                            } label: {
                                Text(daySymbol(day))
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(selectedDays.contains(day) ? .black : .primary)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 38)
                                    .background {
                                        Circle()
                                            .fill(selectedDays.contains(day) ? Color.orange : Color.clear)
                                            .frame(width: 34, height: 34)
                                    }
                                    .contentShape(Circle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(dayName(day))
                            .accessibilityAddTraits(selectedDays.contains(day) ? .isSelected : [])
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section {
                    Toggle("Enable alarm", isOn: $isEnabled)
                        .tint(.orange)
                }
            }
            .navigationTitle(draft.isSleep ? "Sleep | Wake Up" : "Alarm")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        var updated = draft
                        let parts = Calendar.current.dateComponents([.hour, .minute], from: selectedTime)
                        updated.hour = parts.hour ?? 7
                        updated.minute = parts.minute ?? 0
                        updated.weekdays = selectedDays.sorted()
                        updated.isEnabled = isEnabled
                        onSave(updated)
                        dismiss()
                    }
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func daySymbol(_ day: Int) -> String {
        let symbols = DateFormatter().veryShortWeekdaySymbols ?? []
        guard symbols.indices.contains(day - 1) else { return "" }
        return symbols[day - 1]
    }

    private func dayName(_ day: Int) -> String {
        let symbols = DateFormatter().weekdaySymbols ?? []
        guard symbols.indices.contains(day - 1) else { return "" }
        return symbols[day - 1]
    }
}
