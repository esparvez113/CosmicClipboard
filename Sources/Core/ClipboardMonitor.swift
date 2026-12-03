import AppKit
import Foundation

@MainActor
class ClipboardMonitor {
    private weak var store: ClipboardStore?
    private var timer: Timer?
    private var lastChangeCount: Int = 0
    private let pasteboard = NSPasteboard.general
    
    // Pasteboard types for concealed passwords (1Password, Bitwarden, Keychain, etc.)
    private let concealedTypes: [NSPasteboard.PasteboardType] = [
        NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType"),
        NSPasteboard.PasteboardType("org.nspasteboard.TransientType"),
        NSPasteboard.PasteboardType("com.agilebits.onepassword"),
        NSPasteboard.PasteboardType("de.petermaurer.TransientPasteboardType")
    ]
    
    init(store: ClipboardStore) {
        self.store = store
        self.lastChangeCount = pasteboard.changeCount
    }
    
    func startMonitoring() {
        stopMonitoring()
        let t = Timer(timeInterval: 0.3, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.checkPasteboard()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        self.timer = t
    }
    
    func stopMonitoring() {
        timer?.invalidate()
        timer = nil
    }
    
    private func checkPasteboard() {
        guard let store = store else { return }
        let currentChangeCount = pasteboard.changeCount
        
        guard currentChangeCount != lastChangeCount else { return }
        lastChangeCount = currentChangeCount
        
        // If the copy came from Cosmic Clipboard, ignore
        if store.isSelfCopying {
            return
        }
        
        // Check for password / concealed data
        if store.settings.ignoreConcealedData {
            if let types = pasteboard.types {
                for concealed in concealedTypes {
                    if types.contains(concealed) {
                        return
                    }
                }
            }
        }
        
        // Detect source app
        let frontApp = NSWorkspace.shared.frontmostApplication
        let appName = (frontApp?.bundleIdentifier == Bundle.main.bundleIdentifier) ? "Clipboard" : (frontApp?.localizedName ?? "Clipboard")
        let bundleId = frontApp?.bundleIdentifier
        
        // 1. Try File URLs (from Finder, Desktop, etc.)
        if let fileURLs = pasteboard.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL], !fileURLs.isEmpty {
            for fileURL in fileURLs {
                store.captureFile(url: fileURL, sourceAppName: appName, sourceAppBundleId: bundleId)
            }
            return
        }
        
        if let filePaths = pasteboard.propertyList(forType: NSPasteboard.PasteboardType("NSFilenamesPboardType")) as? [String], !filePaths.isEmpty {
            for filePath in filePaths {
                let fileURL = URL(fileURLWithPath: filePath)
                store.captureFile(url: fileURL, sourceAppName: appName, sourceAppBundleId: bundleId)
            }
            return
        }
        
        // 2. Try Image
        if let images = pasteboard.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage],
           let image = images.first {
            if let saved = store.saveImageToDisk(image: image) {
                let isScreenshot = appName.lowercased().contains("screencapture") ||
                                   appName.lowercased().contains("screenshot") ||
                                   bundleId == "com.apple.screencapture"
                let title = isScreenshot ? "Screenshot \(DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium))" : "\(appName) Image"
                let sourceApp = isScreenshot ? "macOS Screenshot" : appName
                let sourceBundle = isScreenshot ? "com.apple.screencapture" : bundleId
                
                store.addClip(
                    type: .image,
                    title: title,
                    content: saved.path,
                    previewText: "\(saved.width) × \(saved.height)",
                    sourceAppName: sourceApp,
                    sourceAppBundleId: sourceBundle,
                    imagePath: saved.path,
                    imageWidth: saved.width,
                    imageHeight: saved.height,
                    fileSizeBytes: saved.sizeBytes
                )
                if isScreenshot {
                    store.showToast("Captured Screenshot")
                }
                return
            }
        }
        
        // 2. Try String
        if let string = pasteboard.string(forType: .string), !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
            
            // Check URL
            let isURL = (trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://")) && !trimmed.contains("\n")
            let type: ClipboardContentType = isURL ? .url : .text
            
            // Determine if short heading or body text
            let lines = trimmed.components(separatedBy: .newlines).filter { !$0.isEmpty }
            let isHeading = lines.count == 1 && trimmed.count <= 35 && !trimmed.hasPrefix("http")
            
            let preview = trimmed.count > 120 ? String(trimmed.prefix(120)) + "..." : trimmed
            let title = isHeading ? trimmed : (lines.first ?? trimmed)
            
            store.addClip(
                type: type,
                title: title,
                content: trimmed,
                previewText: preview,
                sourceAppName: appName,
                sourceAppBundleId: bundleId,
                isHeading: isHeading
            )
        }
    }
}
