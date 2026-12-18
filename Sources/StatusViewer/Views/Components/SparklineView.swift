import SwiftUI

struct SparklineView: View {
    let values: [Double]
    let maxValue: Double?
    let color: Color

    init(values: [Double], maxValue: Double? = 100, color: Color = .accentColor) {
        self.values = values
        self.maxValue = maxValue
        self.color = color
    }

    var body: some View {
        Canvas { context, size in
            guard values.count >= 2 else { return }
            let upper = max(maxValue ?? (values.max() ?? 1), 0.001)
            let stepX = size.width / CGFloat(values.count - 1)

            var linePath = Path()
            for (index, val) in values.enumerated() {
                let x = CGFloat(index) * stepX
                let clamped = min(max(val / upper, 0), 1)
                let y = size.height * (1.0 - CGFloat(clamped))
                if index == 0 {
                    linePath.move(to: CGPoint(x: x, y: y))
                } else {
                    linePath.addLine(to: CGPoint(x: x, y: y))
                }
            }

            var fillPath = linePath
            fillPath.addLine(to: CGPoint(x: size.width, y: size.height))
            fillPath.addLine(to: CGPoint(x: 0, y: size.height))
            fillPath.closeSubpath()

            context.fill(
                fillPath,
                with: .linearGradient(
                    Gradient(colors: [color.opacity(0.28), color.opacity(0.02)]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: size.height)
                )
            )

            context.stroke(
                linePath,
                with: .color(color),
                style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round)
            )
        }
    }
}

struct UsageBarView: View {
    let fraction: Double
    let color: Color
    var height: CGFloat = 5

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.secondary.opacity(0.18))
                Capsule()
                    .fill(color)
                    .frame(width: max(0, geo.size.width * CGFloat(min(max(fraction, 0), 1))))
            }
        }
        .frame(height: height)
    }
}

struct MiniVerticalBar: View {
    let fraction: Double
    let color: Color

    var body: some View {
        ZStack(alignment: .bottom) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(Color.primary.opacity(0.18))
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color)
                .frame(height: max(1, 12 * CGFloat(min(max(fraction, 0), 1))))
        }
        .frame(width: 4, height: 12)
    }
}
