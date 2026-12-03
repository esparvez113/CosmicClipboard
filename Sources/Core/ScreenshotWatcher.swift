import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
class ScreenshotWatcher {
    static let shared = ScreenshotWatcher()
    
    private weak var store: ClipboardStore?
    private var sources: [DispatchSourceFileSystemObject] = []
    private var fileDescriptors: [Int32] = []
    private var pollTimer: Timer?
    private var processedPaths: Set<String> = []
    private var lastScanTime: Date = Date()
    
    private init() {}
    
    func startWatching(store: ClipboardStore) {
        self.store = store
        stopWatching()
        
        lastScanTime = Date()
        preloadExistingScreenshots()
        
        let dirs = screenshotDirectories()
        for dir in dirs {
            watchDirectory(url: dir)
        }
        
        // Gentle background fallback poll (every 5.0s)
        let t = Timer(timeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.scanForNewScreenshots()
            }
        }
        RunLoop.main.add(t, forMode: .common)
        self.pollTimer = t
    }
    
    func stopWatching() {
        pollTimer?.invalidate()
        pollTimer = nil
        
        for source in sources {
            source.cancel()
        }
        sources.removeAll()
        
        for fd in fileDescriptors {
            close(fd)
        }
        fileDescriptors.removeAll()
    }
    
    private func screenshotDirectories() -> [URL] {
        var dirs: [URL] = []
        let home = FileManager.default.homeDirectoryForCurrentUser
        let desktop = home.appendingPathComponent("Desktop")
        dirs.append(desktop)
        
        // Custom location from com.apple.screencapture location
        if let customLoc = UserDefaults(suiteName: "com.apple.screencapture")?.string(forKey: "location") {
            let customURL = URL(fileURLWithPath: (customLoc as NSString).expandingTildeInPath)
            if FileManager.default.fileExists(atPath: customURL.path) && !dirs.contains(customURL) {
                dirs.append(customURL)
            }
        }
        
        let pictures = home.appendingPathComponent("Pictures/Screenshots")
        if FileManager.default.fileExists(atPath: pictures.path) && !dirs.contains(pictures) {
            dirs.append(pictures)
        }
        
        return dirs
    }
    
    private func preloadExistingScreenshots() {
        for dir in screenshotDirectories() {
            let contents = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.creationDateKey, .fileSizeKey])) ?? []
            for fileURL in contents {
                if isScreenshotFileName(fileURL.lastPathComponent) {
                    processedPaths.insert(fileURL.path)
                }
            }
        }
    }
    
    private func watchDirectory(url: URL) {
        let fd = open(url.path, O_EVTONLY)
        guard fd >= 0 else { return }
        fileDescriptors.append(fd)
        
        let source = DispatchSource.makeFileSystemObjectSource(
            fileDescriptor: fd,
            eventMask: [.write, .extend, .attrib, .rename],
            queue: DispatchQueue.global(qos: .utility)
        )
        
        source.setEventHandler { [weak self] in
            Task { @MainActor in
                self?.scanForNewScreenshots()
            }
        }
        
        source.setCancelHandler {
            close(fd)
        }
        
        source.resume()
        sources.append(source)
    }
    
    func scanForNewScreenshots() {
        guard store != nil else { return }
        let now = Date()
        let dirs = screenshotDirectories()
        let processedSnapshot = self.processedPaths
        
        DispatchQueue.global(qos: .utility).async { [weak self] in
            guard let self = self else { return }
            for dir in dirs {
                guard let contents = try? FileManager.default.contentsOfDirectory(
                    at: dir,
                    includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey, .fileSizeKey],
                    options: [.skipsHiddenFiles]
                ) else { continue }
                
                for fileURL in contents {
                    let filename = fileURL.lastPathComponent
                    guard self.isScreenshotFileName(filename) else { continue }
                    guard !processedSnapshot.contains(fileURL.path) else { continue }
                    
                    guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path) else { continue }
                    let creationDate = (attrs[.creationDate] as? Date) ?? (attrs[.modificationDate] as? Date) ?? Date.distantPast
                    let fileSize = (attrs[.size] as? Int) ?? 0
                    
                    // Only capture screenshots created/modified recently (within last 15 seconds)
                    if now.timeIntervalSince(creationDate) <= 15.0 && fileSize > 100 {
                        DispatchQueue.main.async {
                            guard !self.processedPaths.contains(fileURL.path) else { return }
                            self.processedPaths.insert(fileURL.path)
                            self.importScreenshot(fileURL: fileURL)
                        }
                    }
                }
            }
        }
    }
    
    private func importScreenshot(fileURL: URL) {
        guard let store = store else { return }
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        
        guard let image = NSImage(contentsOf: fileURL) else { return }
        guard let saved = store.saveImageToDisk(image: image) else { return }
        
        let filename = fileURL.deletingPathExtension().lastPathComponent
        let displayTitle = filename.isEmpty ? "Screenshot" : filename
        
        store.addClip(
            type: .image,
            title: displayTitle,
            content: saved.path,
            previewText: "\(saved.width) × \(saved.height)",
            sourceAppName: "macOS Screenshot",
            sourceAppBundleId: "com.apple.screencapture",
            imagePath: saved.path,
            imageWidth: saved.width,
            imageHeight: saved.height,
            fileSizeBytes: saved.sizeBytes
        )
        
        if store.settings.playSoundOnCopy {
            SoundManager.playCopyFeedback()
        }
        
        store.showToast("Captured Screenshot")
    }
    
    nonisolated private func isScreenshotFileName(_ filename: String) -> Bool {
        let lower = filename.lowercased()
        let prefixes = [
            "screenshot",
            "screen shot",
            "screen_shot",
            "capture d’écran",
            "capture d'écran",
            "capture d'ecran",
            "bildschirmfoto",
            "captura de pantalla"
        ]
        
        let isPrefixMatch = prefixes.contains { lower.hasPrefix($0) }
        let isImageExt = lower.hasSuffix(".png") || lower.hasSuffix(".jpg") || lower.hasSuffix(".jpeg") || lower.hasSuffix(".tiff")
        
        return isPrefixMatch && isImageExt
    }
}
