import SwiftUI

struct StopwatchScreen: View {
    @State private var accumulatedTime: TimeInterval = 0
    @State private var startedAt: Date?
    @State private var laps: [StopwatchLap] = []
    @State private var isAnalogStyle = false

    private var isRunning: Bool { startedAt != nil }
    private var hasElapsedTime: Bool { accumulatedTime > 0 || !laps.isEmpty }

    var body: some View {
        GeometryReader { geometry in
            let dialDiameter = min(geometry.size.width - 64, geometry.size.height * 0.46)

            VStack(spacing: 0) {
                if isAnalogStyle {
                    analogStage(diameter: dialDiameter)
                } else {
                    digitalStage(height: geometry.size.height * 0.40)
                    controls
                }

                Rectangle()
                    .fill(.white.opacity(0.11))
                    .frame(height: 1)
                    .padding(.horizontal, 22)
                    .padding(.top, 12)

                if laps.isEmpty {
                    Spacer(minLength: 0)
                } else {
                    lapSection
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(Color.black)
            .contentShape(Rectangle())
            .simultaneousGesture(
                DragGesture(minimumDistance: 24)
                    .onEnded { value in
                        guard abs(value.translation.width) > abs(value.translation.height),
                              abs(value.translation.width) > 38 else { return }
                        withAnimation(.easeInOut(duration: 0.24)) {
                            isAnalogStyle = value.translation.width < 0
                        }
                    }
            )
        }
        .background(Color.black.ignoresSafeArea())
        .preferredColorScheme(.dark)
    }

    private func digitalStage(height: CGFloat) -> some View {
        ZStack {
            TimelineView(.periodic(from: .now, by: 0.01)) { context in
                Text(formattedTime(elapsed(at: context.date)))
                    .font(.system(size: 80, weight: .ultraLight, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.62)
                    .foregroundStyle(.white)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Elapsed time"))
            }
            .padding(.horizontal, 28)
            .offset(y: 12)
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }

    private func analogStage(diameter: CGFloat) -> some View {
        ZStack(alignment: .top) {
            TimelineView(.periodic(from: .now, by: 0.01)) { context in
                let currentTime = elapsed(at: context.date)
                AnalogStopwatchFace(
                    elapsed: currentTime,
                    timeText: formattedTime(currentTime)
                )
                .frame(width: diameter, height: diameter)
                .frame(maxWidth: .infinity)
            }

            VStack {
                Spacer(minLength: 0)
                controls.offset(y: 34)
            }
        }
        .frame(height: diameter + 34)
    }

    private var controls: some View {
        HStack(spacing: 0) {
            controlButton(
                title: isRunning ? String(localized: "Lap") : (hasElapsedTime ? String(localized: "Reset") : String(localized: "Lap")),
                foreground: .white.opacity(isRunning || hasElapsedTime ? 0.94 : 0.48),
                fill: Color(white: 0.12),
                isEnabled: isRunning || hasElapsedTime,
                action: isRunning ? recordLap : reset
            )

            Spacer(minLength: 12)
            pageIndicator
            Spacer(minLength: 12)

            if isRunning {
                controlButton(
                    title: String(localized: "Stop"),
                    foreground: Color(red: 1, green: 0.37, blue: 0.36),
                    fill: Color(red: 0.30, green: 0.09, blue: 0.09),
                    isEnabled: true,
                    action: pause
                )
            } else {
                controlButton(
                    title: hasElapsedTime ? String(localized: "Continue") : String(localized: "Start"),
                    foreground: Color(red: 0.26, green: 0.84, blue: 0.43),
                    fill: Color(red: 0.015, green: 0.20, blue: 0.075),
                    isEnabled: true,
                    action: start
                )
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 74)
    }

    private var pageIndicator: some View {
        HStack(spacing: 7) {
            ForEach(0..<2, id: \.self) { index in
                Button {
                    withAnimation(.easeInOut(duration: 0.24)) {
                        isAnalogStyle = index == 1
                    }
                } label: {
                    Circle()
                        .fill((isAnalogStyle == (index == 1)) ? .white : .white.opacity(0.38))
                        .frame(width: 7, height: 7)
                        .frame(width: 18, height: 32)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(String(localized: index == 0 ? "Digital" : "Analog")))
                .accessibilityAddTraits((isAnalogStyle == (index == 1)) ? .isSelected : [])
            }
        }
        .fixedSize()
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
                .font(.system(size: 14, weight: .regular))
                .foregroundStyle(foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(width: 74, height: 74)
                .background(fill, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled)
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
        let centiseconds = max(0, Int(time * 100))
        let minutes = (centiseconds / 6_000) % 60
        let seconds = (centiseconds / 100) % 60
        let fraction = centiseconds % 100
        let hours = centiseconds / 360_000
        return hours > 0
            ? String(format: "%02d:%02d:%02d.%02d", hours, minutes, seconds, fraction)
            : String(format: "%02d:%02d.%02d", minutes, seconds, fraction)
    }
}

private struct AnalogStopwatchFace: View {
    let elapsed: TimeInterval
    let timeText: String

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let center = size / 2
            let radius = size / 2

            ZStack {
                Circle()
                    .strokeBorder(.white.opacity(0.08), lineWidth: 0.8)

                Canvas { context, canvasSize in
                    let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    let r = min(canvasSize.width, canvasSize.height) / 2
                    for tick in 0..<300 {
                        let angle = Double(tick) * 2 * Double.pi / 300 - Double.pi / 2
                        let isFiveSecondMark = tick % 25 == 0
                        let isSecondMark = tick % 5 == 0
                        let length = isFiveSecondMark ? r * 0.055 : (isSecondMark ? r * 0.038 : r * 0.018)
                        let outer = CGPoint(x: c.x + CGFloat(cos(angle)) * r * 0.985, y: c.y + CGFloat(sin(angle)) * r * 0.985)
                        let inner = CGPoint(x: c.x + CGFloat(cos(angle)) * (r * 0.985 - length), y: c.y + CGFloat(sin(angle)) * (r * 0.985 - length))
                        var path = Path()
                        path.move(to: outer)
                        path.addLine(to: inner)
                        let tint = isFiveSecondMark ? Color.white.opacity(0.92) : (isSecondMark ? Color.white.opacity(0.56) : Color.white.opacity(0.28))
                        context.stroke(path, with: .color(tint), lineWidth: isFiveSecondMark ? 2.1 : (isSecondMark ? 1.5 : 0.9))
                    }
                }

                ForEach(0..<12, id: \.self) { index in
                    let angle = Double(index) * Double.pi / 6 - Double.pi / 2
                    let labelRadius = radius * 0.78
                    Text(index == 0 ? "60" : "\(index * 5)")
                        .font(.system(size: size * 0.069, weight: .regular, design: .rounded))
                        .foregroundStyle(.white)
                        .position(
                            x: center + CGFloat(cos(angle)) * labelRadius,
                            y: center + CGFloat(sin(angle)) * labelRadius
                        )
                }

                InnerMinuteDial(elapsed: elapsed)
                    .frame(width: size * 0.30, height: size * 0.30)
                    .position(x: center, y: center - size * 0.36)

                Rectangle()
                    .fill(Color.orange)
                    .frame(width: 2, height: size * 0.96)
                    .offset(y: -size * 0.31)
                    .rotationEffect(.degrees((elapsed.truncatingRemainder(dividingBy: 60)) * 6))

                Circle()
                    .fill(Color.black)
                    .frame(width: 8, height: 8)
                    .overlay(Circle().stroke(Color.orange, lineWidth: 2))
                    .offset(y: size * 0.18)
                    .rotationEffect(.degrees((elapsed.truncatingRemainder(dividingBy: 60)) * 6))

                Circle()
                    .fill(Color.orange)
                    .frame(width: 7, height: 7)

                Text(timeText)
                    .font(.system(size: size * 0.067, weight: .light, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .position(x: center, y: center + size * 0.20)
            }
            .frame(width: size, height: size)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("Elapsed time"))
        .accessibilityValue(Text(timeText))
    }
}

private struct InnerMinuteDial: View {
    let elapsed: TimeInterval

    var body: some View {
        GeometryReader { geometry in
            let size = min(geometry.size.width, geometry.size.height)
            let center = size / 2
            let radius = size / 2

            ZStack {
                Circle()
                    .strokeBorder(.white.opacity(0.24), lineWidth: 0.8)

                Canvas { context, canvasSize in
                    let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
                    let r = min(canvasSize.width, canvasSize.height) / 2
                    for tick in 0..<60 {
                        let angle = Double(tick) * 2 * Double.pi / 60 - Double.pi / 2
                        let isFiveMinuteMark = tick % 10 == 0
                        let length = isFiveMinuteMark ? r * 0.19 : r * 0.09
                        let outer = CGPoint(x: c.x + CGFloat(cos(angle)) * r * 0.92, y: c.y + CGFloat(sin(angle)) * r * 0.92)
                        let inner = CGPoint(x: c.x + CGFloat(cos(angle)) * (r * 0.92 - length), y: c.y + CGFloat(sin(angle)) * (r * 0.92 - length))
                        var path = Path()
                        path.move(to: outer)
                        path.addLine(to: inner)
                        context.stroke(path, with: .color(.white.opacity(isFiveMinuteMark ? 0.82 : 0.48)), lineWidth: isFiveMinuteMark ? 1.2 : 0.7)
                    }
                }

                ForEach(0..<6, id: \.self) { index in
                    let angle = Double(index) * Double.pi / 3 - Double.pi / 2
                    let labelRadius = radius * 0.64
                    Text(index == 0 ? "30" : "\(index * 5)")
                        .font(.system(size: size * 0.17, weight: .regular, design: .rounded))
                        .foregroundStyle(.white.opacity(0.9))
                        .position(
                            x: center + CGFloat(cos(angle)) * labelRadius,
                            y: center + CGFloat(sin(angle)) * labelRadius
                        )
                }

                Rectangle()
                    .fill(Color.orange.opacity(0.95))
                    .frame(width: 1.4, height: size * 0.72)
                    .offset(y: -size * 0.14)
                    .rotationEffect(.degrees((elapsed.truncatingRemainder(dividingBy: 1800)) / 1800 * 360))

                Circle()
                    .fill(Color.orange)
                    .frame(width: 5, height: 5)
            }
            .frame(width: size, height: size)
        }
    }
}

private struct StopwatchLap: Identifiable {
    let id = UUID()
    let number: Int
    let split: TimeInterval
    let total: TimeInterval
}
