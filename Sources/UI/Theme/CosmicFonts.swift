import SwiftUI
import AppKit

enum CosmicFonts {
    private static let hasInter: Bool = NSFont(name: "Inter-Regular", size: 12) != nil
    private static let hasMono: Bool = NSFont(name: "IBMPlexMono-Regular", size: 12) != nil
    
    @inline(__always)
    static func regular(size: CGFloat) -> Font {
        hasInter ? Font.custom("Inter-Regular", size: size) : Font.system(size: size, weight: .regular)
    }
    
    @inline(__always)
    static func medium(size: CGFloat) -> Font {
        hasInter ? Font.custom("Inter-Medium", size: size) : Font.system(size: size, weight: .medium)
    }
    
    @inline(__always)
    static func semiBold(size: CGFloat) -> Font {
        hasInter ? Font.custom("Inter-SemiBold", size: size) : Font.system(size: size, weight: .semibold)
    }
    
    @inline(__always)
    static func mono(size: CGFloat) -> Font {
        hasMono ? Font.custom("IBMPlexMono-Regular", size: size) : Font.system(size: size, weight: .regular, design: .monospaced)
    }
}
