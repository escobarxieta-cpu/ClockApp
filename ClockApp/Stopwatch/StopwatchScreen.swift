import SwiftUI

struct StopwatchScreen: View {
    @State private var accumulatedTime: TimeInterval = 0
    @State private var startedAt: Date?
    @State private var laps: [StopwatchLap] = []

    private var isRunning: Bool { startedAt != nil }

    var body: some View {
        ZStack {
            Color(red: 0.035, green: 0.045, blue: 0.065)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                header
                    .padding(.top, 18)

                Spacer(minLength: 34)

                TimelineView(.periodic(from: .now, by: 0.01)) { context in
                    timeDisplay(elapsed(at: context.date))
                }
                .padding(.horizontal, 20)

                Text("Hours : Minutes . Seconds")
                    .font(.system(size: 12, weight: .medium, design: .rounded))
                    .tracking(1.3)
                    .foregroundStyle(.white.opacity(0.38))
                    .padding(.top, 14)

                Spacer(minLength: 38)

                controls
                    .padding(.horizontal, 26)
                    .padding(.bottom, 28)

                lapSection
            }
            .padding(.horizontal, 22)
        }
        .preferredColorScheme(.dark)
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image("ClockLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 24, height: 24)
                .accessibilityHidden(true)
            Text("Stopwatch")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .foregroundStyle(.white)
            Spacer()
        }
        .overlay(alignment: .trailing) {
            Button(action: reset) {
                Image(systemName: "arrow.counterclockwise")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.78))
                    .frame(width: 42, height: 42)
                    .background(.white.opacity(0.08), in: Circle())
            }
            .accessibilityLabel(Text("Reset"))
            .disabled(isRunning)
            .opacity(isRunning ? 0.35 : 1)
        }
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
                    .font(.system(size: 40, weight: .light, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.82))
            }
            Text(String(format: "%02d:%02d", minutes, seconds))
                .font(.system(size: 68, weight: .light, design: .monospaced))
                .minimumScaleFactor(0.55)
                .lineLimit(1)
                .foregroundStyle(.white)
            Text(String(format: ".%02d", fraction))
                .font(.system(size: 37, weight: .regular, design: .monospaced))
                .foregroundStyle(.white.opacity(0.58))
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Elapsed time"))
        .accessibilityValue(Text(String(format: "%02d:%02d.%02d", minutes, seconds, fraction)))
    }

    private var controls: some View {
        HStack(spacing: 0) {
            actionButton(
                title: "Lap",
                symbol: "flag.fill",
                tint: .white,
                background: Color.white.opacity(0.11),
                enabled: isRunning,
                action: recordLap
            )

            Spacer(minLength: 22)

            if isRunning {
                actionButton(
                    title: "Pause",
                    symbol: "pause.fill",
                    tint: Color(red: 0.98, green: 0.72, blue: 0.27),
                    background: Color(red: 0.35, green: 0.24, blue: 0.08),
                    enabled: true,
                    action: pause
                )
            } else {
                actionButton(
                    title: accumulatedTime > 0 ? "Continue" : "Start",
                    symbol: accumulatedTime > 0 ? "play.fill" : "play.fill",
                    tint: Color(red: 0.34, green: 0.86, blue: 0.57),
                    background: Color(red: 0.08, green: 0.29, blue: 0.18),
                    enabled: true,
                    action: start
                )
            }
        }
        .overlay(alignment: .leading) {
            if accumulatedTime > 0 && !isRunning {
                Button(action: stop) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Color(red: 1, green: 0.43, blue: 0.4))
                        .frame(width: 54, height: 54)
                        .background(Color(red: 0.31, green: 0.10, blue: 0.10), in: Circle())
                }
                .accessibilityLabel(Text("Stop"))
                .offset(y: 69)
            }
        }
        .padding(.bottom, accumulatedTime > 0 && !isRunning ? 64 : 0)
    }

    private func actionButton(
        title: String,
        symbol: String,
        tint: Color,
        background: Color,
        enabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 9) {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .semibold))
                    .frame(width: 64, height: 64)
                    .background(background, in: Circle())
                Text(title)
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(tint)
            }
            .foregroundStyle(tint)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.38)
    }

    private var lapSection: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Laps")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(.white.opacity(0.9))
                Spacer()
                Text("SPLIT")
                    .frame(width: 100, alignment: .trailing)
                Text("TIME")
                    .frame(width: 105, alignment: .trailing)
            }
            .font(.system(size: 10, weight: .bold, design: .rounded))
            .tracking(1.2)
            .foregroundStyle(.white.opacity(0.38))
            .padding(.vertical, 13)

            Rectangle()
                .fill(.white.opacity(0.12))
                .frame(height: 1)

            if laps.isEmpty {
                Spacer(minLength: 0)
                Text("No laps yet")
                    .font(.system(size: 14, weight: .medium, design: .rounded))
                    .foregroundStyle(.white.opacity(0.38))
                Spacer(minLength: 0)
            } else {
                ScrollView {
                    LazyVStack(spacing: 0) {
                        ForEach(laps) { lap in
                            lapRow(lap)
                            Rectangle()
                                .fill(.white.opacity(0.07))
                                .frame(height: 1)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func lapRow(_ lap: StopwatchLap) -> some View {
        let quickest = laps.map(\.split).min() ?? lap.split
        let slowest = laps.map(\.split).max() ?? lap.split
        let isQuickest = laps.count > 1 && lap.split == quickest
        let isSlowest = laps.count > 1 && lap.split == slowest && !isQuickest
        let tint: Color = isQuickest ? Color(red: 0.34, green: 0.86, blue: 0.57)
            : isSlowest ? Color(red: 1, green: 0.43, blue: 0.4) : .white.opacity(0.88)

        return HStack {
            Text(String.localizedStringWithFormat(NSLocalizedString("Lap %02d", comment: "Stopwatch lap label"), lap.number))
                .foregroundStyle(tint)
            Spacer()
            Text((lap.difference >= 0 ? "+" : "−") + formattedTime(abs(lap.difference)))
                .foregroundStyle(tint.opacity(0.82))
                .frame(width: 100, alignment: .trailing)
            Text(formattedTime(lap.split))
                .foregroundStyle(tint)
                .frame(width: 105, alignment: .trailing)
        }
        .font(.system(size: 14, weight: .medium, design: .monospaced))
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
        let previousTime = laps.last?.total ?? 0
        laps.insert(
            StopwatchLap(number: laps.count + 1, split: currentTime - previousTime,
                         total: currentTime, difference: laps.isEmpty ? 0 : currentTime - previousTime - laps[0].split),
            at: 0
        )
    }

    private func stop() {
        guard !isRunning else { return }
        accumulatedTime = 0
        startedAt = nil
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
    let difference: TimeInterval
}
