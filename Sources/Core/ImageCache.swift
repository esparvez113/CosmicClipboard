import AppKit
import Foundation

// MARK: - Fast In-Memory Image Cache (Prevents synchronous disk I/O on every frame)
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, NSImage>()
    
    private init() {
        cache.countLimit = 120
        cache.totalCostLimit = 100 * 1024 * 1024 // 100 MB limit
    }
    
    func image(for path: String) -> NSImage? {
        let key = path as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard FileManager.default.fileExists(atPath: path),
              let img = NSImage(contentsOfFile: path) else {
            return nil
        }
        // Approximate cost based on image pixels
        let cost = Int(img.size.width * img.size.height * 4)
        cache.setObject(img, forKey: key, cost: cost)
        return img
    }
    
    func thumbnail(for path: String, targetSize: CGSize = CGSize(width: 400, height: 250)) -> NSImage? {
        let key = "\(path)_thumb_\(Int(targetSize.width))" as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        
        let fileURL = URL(fileURLWithPath: path)
        guard let source = CGImageSourceCreateWithURL(fileURL as CFURL, nil) else {
            return image(for: path)
        }
        
        let maxPixelSize = max(targetSize.width, targetSize.height) * 2
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceShouldCacheImmediately: true
        ]
        
        guard let cgThumb = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return image(for: path)
        }
        
        let thumbImage = NSImage(cgImage: cgThumb, size: targetSize)
        cache.setObject(thumbImage, forKey: key, cost: Int(targetSize.width * targetSize.height * 4))
        return thumbImage
    }
    
    func remove(for path: String) {
        cache.removeObject(forKey: path as NSString)
    }
    
    func clear() {
        cache.removeAllObjects()
    }
}

// MARK: - Fast Document Section Cache (Avoids re-parsing regexes/tables on every hover/render)
final class DocumentSectionCache {
    static let shared = DocumentSectionCache()
    private var cache: [String: [DocumentSectionItem]] = [:]
    private let lock = NSLock()
    
    private init() {}
    
    func sections(for itemId: String, rawText: String) -> [DocumentSectionItem] {
        let key = "\(itemId)_\(rawText.hashValue)"
        lock.lock()
        defer { lock.unlock() }
        
        if let cached = cache[key] {
            return cached
        }
        let parsed = DocumentSectionParser.parseSections(itemId: itemId, rawText: rawText)
        cache[key] = parsed
        // Limit cache size to 200 documents
        if cache.count > 200 {
            cache.removeAll()
            cache[key] = parsed
        }
        return parsed
    }
    
    func invalidate(for itemId: String) {
        lock.lock()
        defer { lock.unlock() }
        cache = cache.filter { !$0.key.hasPrefix(itemId) }
    }
}
