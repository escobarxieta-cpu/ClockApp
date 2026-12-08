import SwiftUI

struct StopwatchScreen: View {
    @State private var accumulatedTime: TimeInterval = 0
    @State private var startedAt: Date?
    @State private var laps: [StopwatchLap] = []

    private var isRunning: Bool { startedAt != nil }
    private var hasElapsedTime: Bool { accumulatedTime > 0 || !laps.isEmpty }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            VStack(spacing: 0) {
                Spacer(minLength: 70)

                TimelineView(.periodic(from: .now, by: 0.01)) { context in
                    timeDisplay(elapsed(at: context.date))
                }
                .padding(.horizontal, 14)

                Spacer(minLength: 48)

                controls
                    .padding(.horizontal, 30)
                    .padding(.bottom, 30)

                if laps.isEmpty {
                    Spacer(minLength: 90)
                } else {
                    lapSection
                }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func timeDisplay(_ elapsed: TimeInterval) -> some View {
        let centiseconds = max(0, Int(elapsed * 100))
        let minutes = (centiseconds / 6_000) % 60
        let seconds = (centiseconds / 100) % 60
        let fraction = centiseconds % 100
        let hours = centiseconds / 360_000

        return HStack(alignment: .firstTextBaseline, spacing: 0) {
            if hours > 0 {
                Text(String(format: "%02d:", hours))
                    .font(.system(size: 39, weight: .ultraLight, design: .rounded))
                    .foregroundStyle(.white)
            }
            Text(String(format: "%02d:%02d", minutes, seconds))
                .font(.system(size: 62, weight: .ultraLight, design: .rounded))
                .minimumScaleFactor(0.55)
                .lineLimit(1)
                .foregroundStyle(.white)
            Text(String(format: ".%02d", fraction))
                .font(.system(size: 35, weight: .ultraLight, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Elapsed time"))
        .accessibilityValue(Text(String(format: "%02d:%02d.%02d", minutes, seconds, fraction)))
    }

    private var controls: some View {
        HStack {
            controlButton(
                title: isRunning ? String(localized: "Lap") : (hasElapsedTime ? String(localized: "Reset") : String(localized: "Lap")),
                foreground: .white,
                fill: Color(white: 0.12),
                isEnabled: isRunning || hasElapsedTime,
                action: isRunning ? recordLap : reset
            )

            Spacer()

            if isRunning {
                controlButton(
                    title: String(localized: "Pause"),
                    foreground: Color(red: 1, green: 0.36, blue: 0.34),
                    fill: Color(red: 0.30, green: 0.09, blue: 0.09),
                    isEnabled: true,
                    action: pause
                )
            } else {
                controlButton(
                    title: hasElapsedTime ? String(localized: "Continue") : String(localized: "Start"),
                    foreground: Color(red: 0.34, green: 0.86, blue: 0.57),
                    fill: Color(red: 0.08, green: 0.29, blue: 0.18),
                    isEnabled: true,
                    action: start
                )
            }
        }
    }

    private func controlButton(
        title: String,
        foreground: Color,
        fill: Color,
        isEnabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: 74, height: 74)
                .background(fill, in: Circle())
                .overlay {
                    Circle().strokeBorder(foreground.opacity(0.12), lineWidth: 1)
                }
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
        .opacity(isEnabled ? 1 : 0.55)
        .accessibilityLabel(Text(title))
    }

    private var lapSection: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Lap")
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("TIME")
                    .frame(width: 110, alignment: .trailing)
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(.white.opacity(0.45))
            .padding(.vertical, 13)

            Rectangle()
                .fill(.white.opacity(0.15))
                .frame(height: 1)

            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(laps) { lap in
                        lapRow(lap)
                        Rectangle()
                            .fill(.white.opacity(0.09))
                            .frame(height: 1)
                    }
                }
            }
        }
        .padding(.horizontal, 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func lapRow(_ lap: StopwatchLap) -> some View {
        let quickest = laps.map(\.split).min() ?? lap.split
        let slowest = laps.map(\.split).max() ?? lap.split
        let isQuickest = laps.count > 1 && lap.split == quickest
        let isSlowest = laps.count > 1 && lap.split == slowest && !isQuickest
        let tint: Color = isQuickest ? Color(red: 0.34, green: 0.86, blue: 0.57)
            : isSlowest ? Color(red: 1, green: 0.43, blue: 0.4) : .white.opacity(0.9)

        return HStack {
            Text(String.localizedStringWithFormat(NSLocalizedString("Lap %02d", comment: "Stopwatch lap label"), lap.number))
                .foregroundStyle(tint)
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(formattedTime(lap.total))
                .foregroundStyle(tint)
                .frame(width: 110, alignment: .trailing)
        }
        .font(.system(size: 15, weight: .regular, design: .monospaced))
        .padding(.vertical, 15)
        .accessibilityElement(children: .combine)
    }

    private func elapsed(at date: Date) -> TimeInterval {
        accumulatedTime + (startedAt.map { max(0, date.timeIntervalSince($0)) } ?? 0)
    }

    private func start() {
        guard !isRunning else { return }
        startedAt = .now
    }

    private func pause() {
        guard let startedAt else { return }
        accumulatedTime += max(0, Date.now.timeIntervalSince(startedAt))
        self.startedAt = nil
    }

    private func recordLap() {
        guard let startedAt else { return }
        let currentTime = accumulatedTime + max(0, Date.now.timeIntervalSince(startedAt))
        let previousTime = laps.first?.total ?? 0
        laps.insert(
            StopwatchLap(number: laps.count + 1, split: currentTime - previousTime, total: currentTime),
            at: 0
        )
    }

    private func reset() {
        guard !isRunning else { return }
        accumulatedTime = 0
        startedAt = nil
        laps.removeAll()
    }

    private func formattedTime(_ time: TimeInterval) -> String {
        let units = max(0, Int(time * 100))
        let minutes = (units / 6_000) % 60
        let seconds = (units / 100) % 60
        let fraction = units % 100
        let hours = units / 360_000
        return hours > 0
            ? String(format: "%02d:%02d:%02d.%02d", hours, minutes, seconds, fraction)
            : String(format: "%02d:%02d.%02d", minutes, seconds, fraction)
    }
}

private struct StopwatchLap: Identifiable {
    let id = UUID()
    let number: Int
    let split: TimeInterval
    let total: TimeInterval
}
