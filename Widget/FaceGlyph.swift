import SwiftUI

struct FaceGlyph: View {
    let level: RingLevel
    var size: CGFloat = 22

    var body: some View {
        Canvas { context, canvas in
            let side = min(canvas.width, canvas.height)
            let origin = CGPoint(x: (canvas.width - side) / 2, y: (canvas.height - side) / 2)
            func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
                CGPoint(x: origin.x + x * side, y: origin.y + y * side)
            }

            let eye = side * 0.17
            for x in [0.3, 0.7] {
                let center = point(x, 0.34)
                context.fill(Path(ellipseIn: CGRect(x: center.x - eye / 2, y: center.y - eye / 2, width: eye, height: eye)),
                             with: .foreground)
            }

            var mouth = Path()
            switch level {
            case .high:
                mouth.move(to: point(0.24, 0.6))
                mouth.addQuadCurve(to: point(0.76, 0.6), control: point(0.5, 0.92))
            case .medium:
                mouth.move(to: point(0.28, 0.7))
                mouth.addLine(to: point(0.72, 0.7))
            case .low:
                mouth.move(to: point(0.26, 0.8))
                mouth.addQuadCurve(to: point(0.74, 0.8), control: point(0.5, 0.5))
            }
            context.stroke(mouth, with: .foreground,
                           style: StrokeStyle(lineWidth: side * 0.1, lineCap: .round, lineJoin: .round))
        }
        .frame(width: size, height: size)
        .foregroundStyle(.primary)
        .accessibilityHidden(true)
    }
}
