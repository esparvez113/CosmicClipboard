import SwiftUI
import AppKit

struct AppBadgeView: View {
    let appName: String
    var bundleId: String? = nil
    var iconSize: CGFloat = 14
    
    private var appIconImage: NSImage? {
        if let bundleId = bundleId, let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        
        let commonPaths = [
            "/System/Applications/\(appName).app",
            "/Applications/\(appName).app",
            "/System/Applications/Utilities/\(appName).app"
        ]
        
        for path in commonPaths {
            if FileManager.default.fileExists(atPath: path) {
                return NSWorkspace.shared.icon(forFile: path)
            }
        }
        
        return nil
    }
    
    var body: some View {
        HStack(spacing: 5) {
            if let icon = appIconImage {
                Image(nsImage: icon)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(width: iconSize, height: iconSize)
                    .clipShape(RoundedRectangle(cornerRadius: 3.5, style: .continuous))
            } else {
                fallbackIcon
            }
            
            Text(appName)
                .font(CosmicFonts.medium(size: 11))
                .foregroundColor(CosmicTheme.textSecondary)
                .lineLimit(1)
        }
    }
    
    @ViewBuilder
    private var fallbackIcon: some View {
        let nameLower = appName.lowercased()
        if nameLower.contains("safari") || nameLower.contains("chrome") || nameLower.contains("web") {
            Image(systemName: "globe")
                .font(.system(size: iconSize * 0.85))
                .foregroundColor(CosmicTheme.textMuted)
        } else if nameLower.contains("number") || nameLower.contains("excel") || nameLower.contains("sheet") {
            Image(systemName: "tablecells")
                .font(.system(size: iconSize * 0.85))
                .foregroundColor(CosmicTheme.textMuted)
        } else if nameLower.contains("mail") {
            Image(systemName: "envelope.fill")
                .font(.system(size: iconSize * 0.8))
                .foregroundColor(CosmicTheme.textMuted)
        } else {
            Image(systemName: "doc.text")
                .font(.system(size: iconSize * 0.85))
                .foregroundColor(CosmicTheme.textMuted)
        }
    }
}
