import SwiftUI

enum PicwiseTheme {
    static let cardCornerRadius: CGFloat = 16
    static let thumbnailCornerRadius: CGFloat = 12
    static let contentPadding: CGFloat = 20

    enum DecisionColor {
        static let keep = Color.green
        static let backup = Color.orange
        static let ignore = Color.secondary
        static let single = Color.accentColor
    }

    static func decisionColor(for decision: PickDecision) -> Color {
        switch decision {
        case .keep: DecisionColor.keep
        case .backup: DecisionColor.backup
        case .ignore: DecisionColor.ignore
        case .single: DecisionColor.single
        }
    }
}

struct GlassCardModifier: ViewModifier {
    var cornerRadius: CGFloat = PicwiseTheme.cardCornerRadius

    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content
                .glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            content
                .background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius))
        }
    }
}
