import SwiftUI

struct BeatXrSnakeIntroSlideshow: View {
    let onFinished: () -> Void

    @State private var startDate = Date()
    @State private var didComplete = false

    private let letters = ["B", "E", "A", "T", "-", "X", "R"]
    private let entryDuration: Double = 1.25
    private let holdDuration: Double = 1.00
    private let exitDuration: Double = 0.95
    private var totalDuration: Double { entryDuration + holdDuration + exitDuration }

    var body: some View {
        TimelineView(.animation) { timeline in
            let elapsed = max(0, timeline.date.timeIntervalSince(startDate))
            let progress = min(1.0, elapsed / totalDuration)

            GeometryReader { geo in
                let w = geo.size.width
                let h = geo.size.height
                let centerY = h * 0.5
                let letterSpacing: CGFloat = min(38, (w - 80) / CGFloat(letters.count))
                let totalWordWidth = letterSpacing * CGFloat(letters.count - 1)
                let startX = (w - totalWordWidth) * 0.5

                ZStack {
                    RadialGradient(
                        colors: [
                            Color(red: 0.22, green: 0.08, blue: 0.42),
                            Color.beatBg
                        ],
                        center: .center,
                        startRadius: 20,
                        endRadius: max(w, h) * 0.65
                    )
                    .ignoresSafeArea()

                    Canvas { context, size in
                        drawFluidSnakeRope(
                            context: context,
                            width: size.width,
                            centerY: centerY,
                            elapsed: elapsed
                        )
                    }

                    HStack(spacing: 0) {
                        ForEach(Array(letters.enumerated()), id: \.offset) { idx, ch in
                            let offset = letterTransform(
                                index: idx,
                                count: letters.count,
                                width: w,
                                elapsed: elapsed
                            )
                            Text(ch)
                                .font(.system(size: 38, weight: .black, design: .rounded))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [
                                            Color(red: 0.96, green: 0.90, blue: 1.0),
                                            Color(red: 0.78, green: 0.52, blue: 1.0),
                                            Color(red: 0.62, green: 0.26, blue: 0.96)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .shadow(color: Color.beatPurple.opacity(0.85), radius: 14)
                                .frame(width: letterSpacing)
                                .offset(x: offset.x, y: offset.y)
                                .opacity(offset.opacity)
                        }
                    }
                    .position(x: startX + totalWordWidth * 0.5, y: centerY - 24)
                }
                .opacity(elapsed > totalDuration - 0.25 ? max(0, (totalDuration - elapsed) / 0.25) : 1.0)
                .onChange(of: progress >= 1.0) { done in
                    if done && !didComplete {
                        didComplete = true
                        onFinished()
                    }
                }
            }
        }
        .onAppear {
            startDate = Date()
            didComplete = false
        }
    }

    private func letterTransform(index: Int, count: Int, width: CGFloat, elapsed: Double) -> (x: CGFloat, y: CGFloat, opacity: Double) {
        let stagger = Double(index) * 0.055
        if elapsed < entryDuration {
            let raw = max(0.0, min(1.0, (elapsed - stagger * 0.6) / (entryDuration * 0.72)))
            let ease = 1.0 - pow(1.0 - raw, 3.0)
            let x = -width * 0.65 * (1.0 - ease)
            let wave = sin((1.0 - ease) * .pi * 2.5 + Double(index) * 0.7) * 26.0 * (1.0 - ease)
            return (CGFloat(x), CGFloat(wave), ease)
        } else if elapsed < entryDuration + holdDuration {
            let holdT = elapsed - entryDuration
            let shimmerY = sin(holdT * 4.5 + Double(index) * 0.65) * 3.0
            return (0, CGFloat(shimmerY), 1.0)
        } else {
            let exitElapsed = elapsed - (entryDuration + holdDuration)
            let raw = max(0.0, min(1.0, (exitElapsed - stagger * 0.5) / (exitDuration * 0.72)))
            let ease = raw * raw * raw
            let x = width * 0.75 * ease
            let wave = sin(ease * .pi * 2.5 + Double(index) * 0.7) * 26.0 * ease
            return (CGFloat(x), CGFloat(wave), max(0.0, 1.0 - ease))
        }
    }

    private func drawFluidSnakeRope(context: GraphicsContext, width: CGFloat, centerY: CGFloat, elapsed: Double) {
        let headProgress: Double
        let tailProgress: Double

        if elapsed < entryDuration {
            let t = elapsed / entryDuration
            headProgress = min(1.0, t * 1.15)
            tailProgress = max(0.0, t - 0.35)
        } else if elapsed < entryDuration + holdDuration {
            headProgress = 1.0
            tailProgress = 0.0
        } else {
            let t = (elapsed - entryDuration - holdDuration) / exitDuration
            headProgress = 1.0 + t * 0.6
            tailProgress = min(1.0, t * 1.25)
        }

        let startX = width * (0.12 + 0.88 * tailProgress)
        let endX = width * min(1.05, 0.12 + 0.76 * headProgress)
        guard endX > startX else { return }

        var path = Path()
        let steps = 90
        for i in 0...steps {
            let f = Double(i) / Double(steps)
            let x = startX + (endX - startX) * f
            let amp: Double = (elapsed >= entryDuration && elapsed < entryDuration + holdDuration) ? 4.5 : 16.0
            let y = Double(centerY + 14) + sin(f * 10.0 - elapsed * 8.0) * amp
            if i == 0 {
                path.move(to: CGPoint(x: x, y: y))
            } else {
                path.addLine(to: CGPoint(x: x, y: y))
            }
        }

        let gradient = Gradient(colors: [
            Color(red: 0.48, green: 0.16, blue: 0.88).opacity(0.2),
            Color(red: 0.66, green: 0.33, blue: 0.97),
            Color(red: 0.91, green: 0.84, blue: 1.0),
            Color(red: 0.66, green: 0.33, blue: 0.97).opacity(0.3)
        ])
        let shading = GraphicsContext.Shading.linearGradient(
            gradient,
            startPoint: CGPoint(x: startX, y: centerY),
            endPoint: CGPoint(x: endX, y: centerY)
        )
        context.stroke(path, with: shading, style: StrokeStyle(lineWidth: 9, lineCap: .round))
        context.stroke(path, with: .color(Color.white.opacity(0.55)), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
    }
}

struct FluidPurpleTopHeader: View {
    @EnvironmentObject var lang: LanguageManager
    let onReplayIntro: () -> Void

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let phase = CGFloat((sin(t * 1.8) + 1.0) * 0.5)

            HStack(spacing: 10) {
                Button(action: onReplayIntro) {
                    HStack(spacing: 8) {
                        MiniSitarEmblem()
                            .frame(width: 24, height: 24)

                        Text("BEAT-XR")
                            .font(.system(size: 23, weight: .black, design: .rounded))
                            .tracking(2.0)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.95, green: 0.88, blue: 1.0),
                                        Color(red: 0.75, green: 0.45, blue: 1.0),
                                        Color(red: 0.58, green: 0.22, blue: 0.95),
                                        Color(red: 0.91, green: 0.84, blue: 1.0)
                                    ],
                                    startPoint: UnitPoint(x: phase * 0.6, y: 0),
                                    endPoint: UnitPoint(x: 0.4 + phase * 0.6, y: 1)
                                )
                            )
                            .shadow(color: Color.beatPurple.opacity(0.65), radius: 8)
                    }
                }
                .buttonStyle(.plain)

                Spacer()

                Menu {
                    ForEach(AppLanguage.allCases) { item in
                        Button {
                            lang.current = item
                        } label: {
                            if lang.current == item {
                                Label(item.displayName, systemImage: "checkmark")
                            } else {
                                Text(item.displayName)
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "globe")
                        Text(lang.current.shortCode)
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(Color.beatLavender)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color.beatCard, in: Capsule())
                    .overlay(Capsule().stroke(Color.beatPurple.opacity(0.6), lineWidth: 1))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color.beatBg)
        }
    }
}

struct MiniSitarEmblem: View {
    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let gourd = Path(ellipseIn: CGRect(x: w * 0.10, y: h * 0.48, width: w * 0.44, height: h * 0.44))
            context.fill(gourd, with: .color(Color(red: 0.66, green: 0.33, blue: 0.97)))
            context.stroke(gourd, with: .color(Color(red: 0.98, green: 0.88, blue: 0.55)), lineWidth: 1.2)

            var neck = Path()
            neck.move(to: CGPoint(x: w * 0.35, y: h * 0.65))
            neck.addLine(to: CGPoint(x: w * 0.86, y: h * 0.14))
            context.stroke(neck, with: .color(Color(red: 0.95, green: 0.84, blue: 1.0)), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))

            var stringLine = Path()
            stringLine.move(to: CGPoint(x: w * 0.32, y: h * 0.68))
            stringLine.addLine(to: CGPoint(x: w * 0.88, y: h * 0.12))
            context.stroke(stringLine, with: .color(Color(red: 0.99, green: 0.91, blue: 0.54)), lineWidth: 0.9)
        }
    }
}
