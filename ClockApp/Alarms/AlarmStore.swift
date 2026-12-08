import AlarmKit
import Foundation
import Observation
import SwiftUI
import UserNotifications

struct ClockAlarmMetadata: AlarmMetadata, Codable { }

struct ClockAlarmItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var hour: Int
    var minute: Int
    var weekdays: [Int] = [] // Calendar weekday values: Sunday = 1 ... Saturday = 7.
    var label: String = ""
    var isEnabled: Bool = false
    var isSleep: Bool = false

    var time: Date {
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        parts.hour = hour
        parts.minute = minute
        return Calendar.current.date(from: parts) ?? .now
    }

    static func new(isSleep: Bool = false) -> ClockAlarmItem {
        var parts = Calendar.current.dateComponents([.year, .month, .day], from: .now)
        parts.hour = (parts.hour ?? 7)
        parts.minute = 0
        let date = Calendar.current.date(from: parts) ?? .now
        return ClockAlarmItem(
            hour: Calendar.current.component(.hour, from: date),
            minute: Calendar.current.component(.minute, from: date),
            weekdays: isSleep ? Array(1...7) : [],
            label: isSleep ? String(localized: "Wake Up") : "",
            isSleep: isSleep
        )
    }
}

@MainActor
@Observable
final class AlarmStore {
    private(set) var alarms: [ClockAlarmItem] = []
    var errorMessage: String?

    private let storageKey = "clockapp.alarms.v1"

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([ClockAlarmItem].self, from: data) {
            alarms = saved.sorted { $0.time < $1.time }
        }
    }

    func save(_ item: ClockAlarmItem) async {
        let old = alarms.first(where: { $0.id == item.id })
        if old?.isEnabled == true {
            await cancelScheduledAlarm(old!)
        }

        if let index = alarms.firstIndex(where: { $0.id == item.id }) {
            alarms[index] = item
        } else {
            alarms.append(item)
        }
        sortAndPersist()

        if item.isEnabled {
            do {
                try await schedule(item)
            } catch {
                updateEnabled(id: item.id, enabled: false)
                errorMessage = String(localized: "The alarm could not be scheduled. Check alarm or notification permissions and try again.")
            }
        }
    }

    func setEnabled(_ item: ClockAlarmItem, enabled: Bool) async {
        guard alarms.contains(where: { $0.id == item.id }) else { return }
        if enabled {
            do {
                try await schedule(item)
                updateEnabled(id: item.id, enabled: true)
            } catch {
                errorMessage = String(localized: "The alarm could not be scheduled. Check alarm or notification permissions and try again.")
                updateEnabled(id: item.id, enabled: false)
            }
        } else {
            await cancelScheduledAlarm(item)
            updateEnabled(id: item.id, enabled: false)
        }
    }

    func delete(at offsets: IndexSet) {
        let removed = offsets.map { alarms[$0] }
        alarms.remove(atOffsets: offsets)
        persist()
        for alarm in removed where alarm.isEnabled {
            Task { await cancelScheduledAlarm(alarm) }
        }
    }

    private func schedule(_ item: ClockAlarmItem) async throws {
        if #available(iOS 26.0, *) {
            try await scheduleWithAlarmKit(item)
        } else {
            try await scheduleWithNotifications(item)
        }
    }

    @available(iOS 26.0, *)
    private func scheduleWithAlarmKit(_ item: ClockAlarmItem) async throws {
        let manager = AlarmManager.shared
        switch manager.authorizationState {
        case .notDetermined:
            let state = try await manager.requestAuthorization()
            guard state == .authorized else { throw AlarmSchedulingError.notAuthorized }
        case .denied:
            throw AlarmSchedulingError.notAuthorized
        case .authorized:
            break
        @unknown default:
            throw AlarmSchedulingError.notAuthorized
        }

        let titleText = item.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? String(localized: "Alarm")
            : item.label
        let title = LocalizedStringResource(stringLiteral: titleText)
        let presentation = AlarmPresentation(alert: AlarmPresentation.Alert(title: title, stopButton: .clockAppStopButton))
        let attributes = AlarmAttributes<ClockAlarmMetadata>(presentation: presentation, tintColor: .orange)

        let time = Alarm.Schedule.Relative.Time(hour: item.hour, minute: item.minute)
        let repeatDays = item.weekdays.compactMap(Self.alarmKitWeekday(for:))
        let recurrence: Alarm.Schedule.Relative.Recurrence = repeatDays.isEmpty
            ? .never
            : .weekly(repeatDays)
        let schedule = Alarm.Schedule.relative(.init(time: time, repeats: recurrence))
        let configuration = AlarmManager.AlarmConfiguration<ClockAlarmMetadata>(
            schedule: schedule,
            attributes: attributes
        )
        _ = try await manager.schedule(id: item.id, configuration: configuration)
    }

    @available(iOS 26.0, *)
    private static func alarmKitWeekday(for value: Int) -> Locale.Weekday? {
        switch value {
        case 1: .sunday
        case 2: .monday
        case 3: .tuesday
        case 4: .wednesday
        case 5: .thursday
        case 6: .friday
        case 7: .saturday
        default: nil
        }
    }

    private func scheduleWithNotifications(_ item: ClockAlarmItem) async throws {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            let accepted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            guard accepted else { throw AlarmSchedulingError.notAuthorized }
        } else if settings.authorizationStatus == .denied {
            throw AlarmSchedulingError.notAuthorized
        }

        let content = UNMutableNotificationContent()
        content.title = item.label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? String(localized: "Alarm")
            : item.label
        content.body = String(localized: "Your alarm is ringing.")
        content.sound = .default

        if item.weekdays.isEmpty {
            var parts = Calendar.current.dateComponents([.year, .month, .day], from: .now)
            parts.hour = item.hour
            parts.minute = item.minute
            var target = Calendar.current.date(from: parts) ?? .now
            if target <= .now { target = Calendar.current.date(byAdding: .day, value: 1, to: target) ?? target }
            let interval = max(1, target.timeIntervalSinceNow)
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
            try await center.add(UNNotificationRequest(identifier: item.id.uuidString, content: content, trigger: trigger))
        } else {
            for weekday in item.weekdays.sorted() {
                var parts = DateComponents()
                parts.weekday = weekday
                parts.hour = item.hour
                parts.minute = item.minute
                let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: true)
                let request = UNNotificationRequest(
                    identifier: "\(item.id.uuidString)-\(weekday)",
                    content: content,
                    trigger: trigger
                )
                try await center.add(request)
            }
        }
    }

    private func cancelScheduledAlarm(_ item: ClockAlarmItem) async {
        if #available(iOS 26.0, *) {
            try? AlarmManager.shared.cancel(id: item.id)
        } else {
            let ids = item.weekdays.isEmpty
                ? [item.id.uuidString]
                : item.weekdays.map { "\(item.id.uuidString)-\($0)" }
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ids)
        }
    }

    private func updateEnabled(id: UUID, enabled: Bool) {
        guard let index = alarms.firstIndex(where: { $0.id == id }) else { return }
        alarms[index].isEnabled = enabled
        sortAndPersist()
    }

    private func sortAndPersist() {
        alarms.sort { lhs, rhs in
            if lhs.isSleep != rhs.isSleep { return lhs.isSleep && !rhs.isSleep }
            if lhs.hour != rhs.hour { return lhs.hour < rhs.hour }
            return lhs.minute < rhs.minute
        }
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(alarms) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    private enum AlarmSchedulingError: Error {
        case notAuthorized
    }
}


@available(iOS 26.0, *)
extension AlarmButton {
    static var clockAppStopButton: Self {
        AlarmButton(text: "Stop", textColor: .black, systemImageName: "stop.fill")
    }
}
