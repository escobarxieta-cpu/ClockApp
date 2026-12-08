import SwiftUI

struct RootView: View {
    @State private var selectedTab: TabTag = .timers

    enum TabTag: String {
        case worldClock
        case alarms
        case stopwatch
        case timers
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("World Clock", systemImage: "globe", value: .worldClock) {
                WorldClockScreen()
            }

            Tab("Alarms", systemImage: "alarm.fill", value: .alarms) {
                AlarmsScreen()
            }

            Tab("Stopwatch", systemImage: "stopwatch.fill", value: .stopwatch) {
                StopwatchScreen()
            }

            Tab("Timers", systemImage: "timer", value: .timers) {
                TimersScreen()
            }
        }
        .tint(.orange)
    }
}
