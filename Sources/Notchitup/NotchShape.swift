import SwiftUI

struct NotchShape: Shape {
    static let shoulder: CGFloat = 12
    /// Bottom corner radius of the hardware notch, in points.
    static let hardwareRadius: CGFloat = 11

    /// The scale the shape will be drawn at. Corners are counter-scaled so they stay
    /// circular (and match the hardware notch) when the surface is squashed to collapse.
    var scale = CGSize(width: 1, height: 1)

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(scale.width, scale.height) }
        set { scale = CGSize(width: newValue.first, height: newValue.second) }
    }

    func path(in rect: CGRect) -> Path {
        let sx = max(scale.width, 0.01)
        let sy = max(scale.height, 0.01)
        let left = rect.minX + Self.shoulder
        let right = rect.maxX - Self.shoulder
        let bottom = rect.maxY

        // Open: generous 36pt corners. Collapsed: the hardware notch's radius, on screen.
        let target = sx >= 0.999 && sy >= 0.999 ? min(36, rect.height * 0.36) : Self.hardwareRadius
        let rx = min(target / sx, (right - left) / 2)
        let ry = min(target / sy, rect.height / 2)
        // Keep the shoulder curve as tall on screen as it is wide.
        let shoulderY = min(Self.shoulder * sx / sy, rect.height - ry)

        // Extend the glass above the display so no horizontal rim crosses the camera.
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: -6))
        path.addLine(to: CGPoint(x: rect.minX, y: 0))
        path.addQuadCurve(to: CGPoint(x: left, y: shoulderY), control: CGPoint(x: left, y: 0))
        path.addLine(to: CGPoint(x: left, y: bottom - ry))
        path.addQuadCurve(to: CGPoint(x: left + rx, y: bottom), control: CGPoint(x: left, y: bottom))
        path.addLine(to: CGPoint(x: right - rx, y: bottom))
        path.addQuadCurve(to: CGPoint(x: right, y: bottom - ry), control: CGPoint(x: right, y: bottom))
        path.addLine(to: CGPoint(x: right, y: shoulderY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: 0), control: CGPoint(x: right, y: 0))
        path.addLine(to: CGPoint(x: rect.maxX, y: -6))
        return path
    }
}
