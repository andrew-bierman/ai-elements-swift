import SwiftUI

extension View {
    /// A system font of `size` at the default text size that grows with the reader's setting.
    func aiScaledFont(size: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default) -> some View {
        modifier(AIScaledFont(size: ScaledMetric(wrappedValue: size, relativeTo: .body), weight: weight, design: design))
    }
}

private struct AIScaledFont: ViewModifier {
    @ScaledMetric var size: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    init(size: ScaledMetric<CGFloat>, weight: Font.Weight, design: Font.Design) {
        _size = size
        self.weight = weight
        self.design = design
    }

    func body(content: Content) -> some View {
        content.font(.system(size: size, weight: weight, design: design))
    }
}
