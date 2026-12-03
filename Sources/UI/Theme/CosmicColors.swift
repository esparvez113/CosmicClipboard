import SwiftUI
import AppKit

extension Color {
    init(hex: UInt, opacity: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 08) & 0xff) / 255,
            blue: Double((hex >> 00) & 0xff) / 255,
            opacity: opacity
        )
    }
    
    static func dynamic(darkHex: UInt, lightHex: UInt) -> Color {
        Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            let hex = isDark ? darkHex : lightHex
            return NSColor(
                red: CGFloat((hex >> 16) & 0xff) / 255.0,
                green: CGFloat((hex >> 08) & 0xff) / 255.0,
                blue: CGFloat((hex >> 00) & 0xff) / 255.0,
                alpha: 1.0
            )
        }))
    }
    
    static func dynamicAlpha(darkAlpha: Double, lightAlpha: Double) -> Color {
        Color(nsColor: NSColor(name: nil, dynamicProvider: { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return isDark ? NSColor(white: 1.0, alpha: CGFloat(darkAlpha)) : NSColor(white: 0.0, alpha: CGFloat(lightAlpha))
        }))
    }
}

enum CosmicTheme {
    // Minimalist macOS Palette (Adaptive Dark & Light)
    static let bgBase = Color.dynamic(darkHex: 0x111114, lightHex: 0xf5f5f7)
    static let bgTitleBar = Color.dynamic(darkHex: 0x111114, lightHex: 0xf5f5f7)
    static let bgSidebar = Color.dynamic(darkHex: 0x0d0d10, lightHex: 0xeaeaf0)
    static let bgCard = Color.dynamic(darkHex: 0x18181c, lightHex: 0xffffff)
    static let bgCardHover = Color.dynamic(darkHex: 0x1e1e23, lightHex: 0xf8f8fc)
    static let bgElevated = Color.dynamic(darkHex: 0x222228, lightHex: 0xe4e4eb)
    static let bgActiveSidebar = Color.dynamicAlpha(darkAlpha: 0.08, lightAlpha: 0.12)
    static let bgHover = Color.dynamicAlpha(darkAlpha: 0.05, lightAlpha: 0.06)
    
    // Hairlines & Borders
    static let borderNormal = Color.dynamicAlpha(darkAlpha: 0.06, lightAlpha: 0.09)
    static let borderSubtle = Color.dynamicAlpha(darkAlpha: 0.04, lightAlpha: 0.06)
    static let borderHover = Color.dynamicAlpha(darkAlpha: 0.12, lightAlpha: 0.18)
    static let borderPinned = Color(hex: 0xe5b869).opacity(0.4)
    
    // Typography
    static let textPrimary = Color.dynamic(darkHex: 0xf5f5f7, lightHex: 0x18181b)
    static let textSecondary = Color.dynamic(darkHex: 0x9c9ca4, lightHex: 0x52525b)
    static let textMuted = Color.dynamic(darkHex: 0x636369, lightHex: 0x71717a)
    
    // Subtle Accents
    static let accentMinimal = Color.dynamic(darkHex: 0xa5a5b5, lightHex: 0x64748b)
    static let accentGold = Color(hex: 0xe5b869)
    static let accentBlue = Color(hex: 0x3b82f6)
    static let accentPurple = Color(hex: 0x8b5cf6)
    static let accentCyan = Color(hex: 0x0284c7)
    static let accentEmerald = Color(hex: 0x10b981)
    static let successGreen = Color(hex: 0x22c55e)
    static let accentRose = Color(hex: 0xef4444)
    
    // Window Controls
    static let controlClose = Color(hex: 0xff5f56)
    static let controlMinimize = Color(hex: 0xffbd2e)
    static let controlMaximize = Color(hex: 0x27c93f)
}
