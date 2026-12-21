import SwiftUI

struct GlassShelf: View {
    let expanded: Bool
    let shading: CGImage?
    /// The scale applied to the collapsed surface, so its corners can be counter-scaled.
    var collapsedScale = CGSize(width: 1, height: 1)
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    private let shape = NotchShape()

    var body: some View {
        Group {
            if expanded {
                material
                    .overlay {
                        if let shading {
                            Image(decorative: shading, scale: 1)
                                .resizable()
                                .clipShape(shape)
                        } else {
                            shape.fill(.black)
                        }
                    }
                    .overlay { rim }
            } else {
                NotchShape(scale: collapsedScale).fill(.black)
            }
        }
    }

    @ViewBuilder
    private var material: some View {
        if reduceTransparency {
            shape.fill(Color(nsColor: .windowBackgroundColor))
        } else if #available(macOS 26, *) {
            // The nonactivating panel should look active on hover without taking keyboard focus.
            Color.clear.glassEffect(.clear, in: shape)
                .environment(\.appearsActive, true)
        } else {
            shape.fill(.ultraThinMaterial)
        }
    }

    private var rim: some View {
        let reflection = LinearGradient(
            colors: [0.56, 0.14, 0.08, 0.45].map { Color.white.opacity($0) },
            startPoint: .leading,
            endPoint: .trailing
        )
        return shape.stroke(reflection, lineWidth: 0.9)
            .mask {
                LinearGradient(colors: [.clear, .clear, .white], startPoint: .top, endPoint: .bottom)
                    .padding(.bottom, -1)
            }
    }
}
