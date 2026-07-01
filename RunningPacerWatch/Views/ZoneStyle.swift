import SwiftUI

/// 심박 존 표시용 색상 (Z1 청록 → Z5 빨강)
enum ZoneStyle {
    static func color(_ zone: Int) -> Color {
        switch zone {
        case 1: return .cyan
        case 2: return .green
        case 3: return .yellow
        case 4: return .orange
        case 5: return .red
        default: return .secondary
        }
    }
}
