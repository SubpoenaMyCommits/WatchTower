import SwiftUI

// BLACKOUT palette: #080808 · #242424 · #484848 · #888888 · #E8E8E8
extension Color {
    static let bkBackground  = Color(hex: "080808")
    static let bkSurface     = Color(hex: "242424")
    static let bkBorder      = Color(hex: "484848")
    static let bkSecondary   = Color(hex: "888888")
    static let bkPrimary     = Color(hex: "E8E8E8")

    init(hex: String) {
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        self.init(
            red:   Double((int >> 16) & 0xFF) / 255,
            green: Double((int >> 8)  & 0xFF) / 255,
            blue:  Double( int        & 0xFF) / 255
        )
    }
}

extension View {
    func blackoutBackground() -> some View {
        self.background(Color.bkBackground)
    }

    func blackoutCard() -> some View {
        self
            .background(Color.bkSurface)
            .cornerRadius(8)
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.bkBorder, lineWidth: 1)
            )
    }
}
