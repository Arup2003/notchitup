import CoreGraphics
import Foundation

/// A black overlay that fades outward from the camera's rounded corners.
struct NotchGradient {
    let camera: CGSize
    let surface: CGSize

    private let cornerRadius = 11.0
    private let blackMargin = 3.0
    private let horizontalSpread = 175.0

    private func opacity(x: Double, y: Double) -> Double {
        // Mirror the right half and measure from the nearest rounded camera edge.
        let dx = max(0, abs(x) - camera.width / 2 + cornerRadius)
        let dy = max(0, y - camera.height + cornerRadius)
        let distance = hypot(dx, dy)
        let inset = cornerRadius + blackMargin
        guard distance > inset else { return 1 }

        // A rounded rectangle falloff extends farther sideways than down.
        let scale = (distance - inset) / distance
        let u = dx * scale / (horizontalSpread - blackMargin)
        let v = dy * scale / max(1, surface.height - camera.height - blackMargin)
        let t = min(1, pow(pow(u, 3.5) + pow(v, 3.5), 1 / 3.5))
        let smooth = t * t * (3 - 2 * t)
        return 0.05 + 0.95 * pow(1 - smooth, 1.25)
    }

    func render(scale: CGFloat) -> CGImage? {
        let width = Int(surface.width * scale)
        let height = Int(surface.height * scale)
        var pixels = Data(count: width * height * 4)
        pixels.withUnsafeMutableBytes { (bytes: UnsafeMutableRawBufferPointer) in
            for row in 0..<height {
                let y = (Double(row) + 0.5) / scale
                for column in 0..<(width + 1) / 2 {
                    let x = (Double(column) + 0.5) / scale - surface.width / 2
                    let alpha = UInt8((opacity(x: x, y: y) * 255).rounded())
                    bytes[(row * width + column) * 4 + 3] = alpha
                    bytes[(row * width + width - 1 - column) * 4 + 3] = alpha
                }
            }
        }
        guard let provider = CGDataProvider(data: pixels as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }
}
