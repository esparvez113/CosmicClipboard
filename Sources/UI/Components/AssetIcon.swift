import SwiftUI
import AppKit

struct AssetIcon: View {
    let name: String
    var size: CGFloat = 16
    var color: Color? = nil
    var renderingMode: Image.TemplateRenderingMode = .template
    
    private static let iconCache: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.countLimit = 64
        return cache
    }()
    
    private static func loadIcon(named name: String) -> NSImage? {
        let key = name as NSString
        if let cached = iconCache.object(forKey: key) {
            return cached
        }
        
        let extensions = ["svg", "png"]
        var foundPath: String?
        
        for ext in extensions {
            if let p = Bundle.main.path(forResource: name, ofType: ext, inDirectory: "Assets") {
                foundPath = p
                break
            }
            if let p = Bundle.main.path(forResource: name, ofType: ext) {
                foundPath = p
                break
            }
        }
        
        guard let path = foundPath, let img = NSImage(contentsOfFile: path) else {
            return nil
        }
        
        iconCache.setObject(img, forKey: key)
        return img
    }
    
    var body: some View {
        Group {
            if let nsImage = Self.loadIcon(named: name) {
                if name.hasSuffix(".png") || name == "clipboard-image" {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: size, height: size)
                } else {
                    Image(nsImage: nsImage)
                        .renderingMode(renderingMode)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: size, height: size)
                        .foregroundColor(color ?? CosmicTheme.textSecondary)
                }
            } else {
                fallbackSystemIcon
                    .frame(width: size, height: size)
            }
        }
    }
    
    @ViewBuilder
    private var fallbackSystemIcon: some View {
        let systemName: String = {
            switch name {
            case "copy": return "doc.on.doc"
            case "search": return "magnifyingglass"
            case "settings": return "gearshape"
            case "pin", "pin-card": return "pin"
            case "clock": return "clock"
            case "layers": return "square.stack.3d.up"
            case "folder": return "folder"
            case "image-icon": return "photo"
            case "file-text": return "doc.text"
            case "table-icon": return "tablecells"
            case "sort-order": return "arrow.up.arrow.down"
            case "plus": return "plus"
            case "chevron-right": return "chevron.right"
            default: return "sparkles"
            }
        }()
        
        Image(systemName: systemName)
            .resizable()
            .scaledToFit()
            .foregroundColor(color ?? CosmicTheme.textSecondary)
    }
}
