import SwiftUI

/// Lays out one view at its ideal height for the width it is offered, but no taller than `maximum`:
/// what `.fixedSize(horizontal: false, vertical: true)` does, with a cap. A scroll view taller than
/// the cap is given the cap and scrolls, instead of growing its window past the screen.
struct FittedHeight: Layout {
    let maximum: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let content = subviews.first else { return .zero }
        let ideal = content.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil))
        return CGSize(width: ideal.width, height: min(ideal.height, maximum))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        subviews.first?.place(at: bounds.origin, proposal: ProposedViewSize(bounds.size))
    }
}
