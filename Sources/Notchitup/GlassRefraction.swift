#if DEBUG
import AppKit

/// Local macOS 27 experiment. These Core Animation filter inputs are undocumented.
/// Release builds use the stock SwiftUI material with no filter access.
@MainActor
enum GlassRefraction {
    private static let settings: [String: Double] = [
        "inputRefractionOpacity": 1,
        "inputInnerRefractionHeight": 25,
        "inputInnerRefractionAmount": -19,
        "inputBlurRadius": 1.5,
        "inputBlurOpacity0": 0.3,
        "inputBlurOpacity1": 0.3,
        "inputBlurOpacity2": 0.3,
        "inputBlurOpacity3": 0.3,
        "inputBlurOpacity4": 0.3
    ]

    static func prepare(in root: CALayer?) {
        guard let root, ProcessInfo.processInfo.operatingSystemVersion.majorVersion == 27,
              !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency else { return }
        guard let layer = findBackdrop(in: root),
              let original = layer.filters?.first as? NSObject,
              original.responds(to: NSSelectorFromString("inputKeys")),
              let keys = original.value(forKey: "inputKeys") as? [String],
              Set(Self.settings.keys).isSubset(of: keys),
              (original.value(forKey: "inputRefractionOpacity") as? Double) != 1,
              let copy = (original as? NSCopying)?.copy(with: nil) as? NSObject,
              copy !== original else { return }

        for (key, value) in Self.settings { copy.setValue(value, forKey: key) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        layer.filters = [copy]
        CATransaction.commit()
    }

    private static func findBackdrop(in layer: CALayer) -> CALayer? {
        if let filters = layer.filters, filters.count == 1,
           (filters.first as? NSObject)?.description == "glassBackground" { return layer }
        for child in layer.sublayers ?? [] {
            if let match = findBackdrop(in: child) { return match }
        }
        return nil
    }
}
#endif
