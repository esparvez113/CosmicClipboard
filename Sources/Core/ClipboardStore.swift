import SwiftUI
import AppKit
import Combine

public enum ShortcutTarget: String, CaseIterable, Identifiable {
    case clipboard = "Clipboard"
    case screenshot = "Screenshot"
    case screenRecord = "Screen Record"
    case textExtractor = "Text Extractor"
    
    public var id: String { rawValue }
}

@MainActor
class ClipboardStore: ObservableObject {
    @Published var items: [ClipboardItem] = []
    @Published var collections: [CollectionItem] = []
    @Published var selectedDestination: SidebarDestination = .all
    @Published var selectedTab: ContentTab = .allTypes
    @Published var searchText: String = ""
    @Published var isSearchExpanded: Bool = false
    @Published var sortOption: SortOption = .newest
    @Published var isSqueezed: Bool = false
    @Published var windowWidth: CGFloat = 572
    @Published var isPinnedWindow: Bool = false
    @Published var isSmartMinimizeEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(isSmartMinimizeEnabled, forKey: "cosmic_smart_minimize_enabled")
        }
    }
    @Published var isSettingsOpen: Bool = false
    @Published var isDarkMode: Bool = true
    @Published var settings: AppSettings = AppSettings()
    @Published var toastMessage: String? = nil
    @Published var recentlyCopiedId: UUID? = nil
    
    // UI Interaction states
    @Published var hoveredCardId: UUID? = nil
    @Published var isWindowControlsHovered: Bool = false
    @Published var showingClearConfirmation: Bool = false
    @Published var isSettingsHovered: Bool = false
    @Published var isThemeToggleHovered: Bool = false
    
    // Document UI states
    @Published var isDocsDropTargeted: Bool = false
    @Published var isWindowDropTargeted: Bool = false
    @Published var expandedDocId: UUID? = nil
    @Published var fullScreenPreviewItem: ClipboardItem? = nil
    @Published var fullScreenPdfMode: Int = 0 // 0 = Document View, 1 = Text & Tables
    @Published var docCardPdfMode: [UUID: Int] = [:] // 0 = Document View, 1 = Text & Tables
    @Published var pdfSelectedText: String = ""
    @Published var pdfCopiedRecently: Bool = false
    @Published var justCopiedDocLinkId: UUID? = nil
    @Published var hoveredDocId: UUID? = nil
    @Published var copiedSectionId: String? = nil
    @Published var selectedDocSectionId: String? = nil
    
    // Shortcut recording states
    @Published var recordingShortcutTarget: ShortcutTarget? = nil
    private var recordingKeyMonitor: Any? = nil
    
    // Internal flag to avoid re-capturing clips copied from within the app
    var isSelfCopying: Bool = false
    
    // Internal flag to avoid re-importing / duplicating clips when dragged within the app
    var isDraggingInternalCard: Bool = false
    
    private let fileManager = FileManager.default
    private var storageDirectory: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("CosmicClipboard", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }
    
    private var imagesDirectory: URL {
        let dir = storageDirectory.appendingPathComponent("images", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }
    
    init() {
        loadSettings()
        loadHistory()
        purgeExpiredHistory()
        selectedDestination = .all
        selectedTab = .allTypes
        if UserDefaults.standard.object(forKey: "cosmic_smart_minimize_enabled") != nil {
            isSmartMinimizeEnabled = UserDefaults.standard.bool(forKey: "cosmic_smart_minimize_enabled")
        } else {
            isSmartMinimizeEnabled = true
        }
    }
    
    // MARK: - Filtered Items
    var filteredItems: [ClipboardItem] {
        var result = items
        
        // Filter by sidebar destination
        switch selectedDestination {
        case .all:
            break
        case .pinned:
            result = result.filter { $0.isPinned }
        case .recent:
            let cutoff = Date().addingTimeInterval(-86400) // Last 24 hours
            result = result.filter { $0.timestamp >= cutoff }
        case .docsFolder:
            result = result.filter { $0.type == .doc }
        case .docItem(let docId):
            result = result.filter { $0.id == docId }
        case .collection(let colId):
            result = result.filter { $0.collectionId == colId }
        case .settings:
            break
        }
        
        // Filter by tab
        switch selectedTab {
        case .allTypes:
            break
        case .text:
            result = result.filter { $0.type == .text || $0.type == .url || $0.type == .table }
        case .images:
            result = result.filter { $0.type == .image }
        case .docs:
            result = result.filter { $0.type == .doc }
        }
        
        // Filter by search text
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let query = searchText.lowercased()
            result = result.filter {
                $0.title.lowercased().contains(query) ||
                $0.content.lowercased().contains(query) ||
                $0.sourceAppName.lowercased().contains(query) ||
                $0.previewText.lowercased().contains(query) ||
                ($0.extractedText?.lowercased().contains(query) ?? false) ||
                ($0.detectedUrls.joined(separator: " ").lowercased().contains(query))
            }
        }
        
        // Sort
        switch sortOption {
        case .newest:
            result.sort { $0.timestamp > $1.timestamp }
        case .oldest:
            result.sort { $0.timestamp < $1.timestamp }
        case .mostCopied:
            result.sort { $0.timestamp > $1.timestamp }
        }
        
        return result
    }
    
    var allClipsCount: Int { items.count }
    var pinnedClipsCount: Int { items.filter { $0.isPinned }.count }
    var recentClipsCount: Int {
        let cutoff = Date().addingTimeInterval(-86400)
        return items.filter { $0.timestamp >= cutoff }.count
    }
    var docClips: [ClipboardItem] {
        items.filter { $0.type == .doc }
    }
    var docClipsCount: Int {
        docClips.count
    }
    
    // MARK: - Actions
    func copyItem(_ item: ClipboardItem) {
        isSelfCopying = true
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        
        switch item.type {
        case .image:
            let effectiveVideoPath = (item.filePath?.hasSuffix(".mp4") == true) ? item.filePath : (item.content.hasSuffix(".mp4") ? item.content : nil)
            if let vPath = effectiveVideoPath, FileManager.default.fileExists(atPath: vPath) {
                let fileURL = URL(fileURLWithPath: vPath)
                pasteboard.writeObjects([fileURL as NSURL])
            } else if let imagePath = item.imagePath, FileManager.default.fileExists(atPath: imagePath),
               let image = NSImage(contentsOfFile: imagePath) {
                let fileURL = URL(fileURLWithPath: imagePath)
                pasteboard.writeObjects([fileURL as NSURL, image])
                if let pngData = try? Data(contentsOf: fileURL) {
                    pasteboard.setData(pngData, forType: .png)
                }
            } else if let assetPath = Bundle.main.path(forResource: "clipboard-image", ofType: "png", inDirectory: "Assets"),
                      let img = NSImage(contentsOfFile: assetPath) {
                pasteboard.writeObjects([img])
            } else {
                pasteboard.setString(item.content, forType: .string)
            }
        case .doc:
            let contentStr = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
            if let filePath = item.filePath, FileManager.default.fileExists(atPath: filePath) {
                let fileURL = URL(fileURLWithPath: filePath)
                // Write NSString FIRST so plain text pasting works in all text editors, browsers, notes, and chat apps
                pasteboard.writeObjects([(contentStr as NSString), fileURL as NSURL])
            } else {
                pasteboard.setString(contentStr, forType: .string)
            }
        default:
            let contentStr = item.content.trimmingCharacters(in: .whitespacesAndNewlines)
            if let filePath = item.filePath, FileManager.default.fileExists(atPath: filePath) {
                let fileURL = URL(fileURLWithPath: filePath)
                pasteboard.writeObjects([(contentStr as NSString), fileURL as NSURL])
            } else {
                pasteboard.setString(contentStr, forType: .string)
            }
        }
        
        if settings.playSoundOnCopy {
            SoundManager.playCopyFeedback()
        }
        
        recentlyCopiedId = item.id
        showToast("Copied to clipboard")
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self = self else { return }
            Task { @MainActor in
                if self.recentlyCopiedId == item.id {
                    self.recentlyCopiedId = nil
                }
                self.isSelfCopying = false
            }
        }
    }
    
    func copyDocumentText(_ item: ClipboardItem) {
        isSelfCopying = true
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(item.content, forType: .string)
        
        if settings.playSoundOnCopy {
            SoundManager.playCopyFeedback()
        }
        
        recentlyCopiedId = item.id
        showToast("Copied text (\(item.content.count) chars)")
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self = self else { return }
            Task { @MainActor in
                if self.recentlyCopiedId == item.id {
                    self.recentlyCopiedId = nil
                }
                self.isSelfCopying = false
            }
        }
    }
    
    func copyFileToPasteboard(filePath: String) {
        isSelfCopying = true
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        let fileURL = URL(fileURLWithPath: filePath)
        pasteboard.writeObjects([fileURL as NSURL])
        if settings.playSoundOnCopy {
            SoundManager.playCopyFeedback()
        }
        showToast("Copied file to clipboard")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.isSelfCopying = false
        }
    }
    
    func pasteDirectly(item: ClipboardItem) {
        copyItem(item)
        WindowManager.shared.hideWindow()
        
        // Give macOS a moment to refocus previous active application
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            let src = CGEventSource(stateID: .combinedSessionState)
            let vKeyCode: CGKeyCode = 9 // Key code 9 is 'v' in standard macOS layout
            let keyDown = CGEvent(keyboardEventSource: src, virtualKey: vKeyCode, keyDown: true)
            keyDown?.flags = .maskCommand
            let keyUp = CGEvent(keyboardEventSource: src, virtualKey: vKeyCode, keyDown: false)
            keyUp?.flags = .maskCommand
            keyDown?.post(tap: .cghidEventTap)
            keyUp?.post(tap: .cghidEventTap)
        }
    }
    
    func copyDocumentSection(text: String, sectionId: String) {
        isSelfCopying = true
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        
        if settings.playSoundOnCopy {
            SoundManager.playCopyFeedback()
        }
        
        copiedSectionId = sectionId
        showToast("Copied section to clipboard")
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self = self else { return }
            Task { @MainActor in
                if self.copiedSectionId == sectionId {
                    self.copiedSectionId = nil
                }
                self.isSelfCopying = false
            }
        }
    }
    
    func deleteDocumentSection(item: ClipboardItem, sectionId: String, sectionText: String) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        
        var content = items[idx].content
        if content.contains(sectionText) {
            content = content.replacingOccurrences(of: "\n\n" + sectionText, with: "")
            content = content.replacingOccurrences(of: sectionText + "\n\n", with: "")
            content = content.replacingOccurrences(of: "\n" + sectionText, with: "")
            content = content.replacingOccurrences(of: sectionText + "\n", with: "")
            content = content.replacingOccurrences(of: sectionText, with: "")
            items[idx].content = content.trimmingCharacters(in: .whitespacesAndNewlines)
            
            let words = items[idx].content.split { $0.isWhitespace || $0.isNewline }
            items[idx].wordCount = words.count
            items[idx].previewText = String(items[idx].content.prefix(320))
            
            items[idx].headers.removeAll { $0 == sectionText || $0.contains(sectionText) }
            items[idx].bodyParagraphs.removeAll { $0 == sectionText || $0.contains(sectionText) }
            items[idx].headerCount = items[idx].headers.count
            items[idx].bodyParagraphCount = items[idx].bodyParagraphs.count
            
            selectedDocSectionId = nil
            saveHistory()
            showToast("Line removed from document")
        }
    }
    
    func togglePin(_ item: ClipboardItem) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].isPinned.toggle()
            saveHistory()
            updateCollectionCounts()
        }
    }
    
    func deleteItem(_ item: ClipboardItem) {
        if let path = item.imagePath, !path.isEmpty {
            try? FileManager.default.removeItem(atPath: path)
        }
        if let path = item.filePath, !path.isEmpty, path.contains("CosmicClipboard/docs") {
            try? FileManager.default.removeItem(atPath: path)
        }
        items.removeAll { $0.id == item.id }
        if case .docItem(let docId) = selectedDestination, docId == item.id {
            selectedDestination = .docsFolder
        }
        saveHistory()
        updateCollectionCounts()
        showToast("Removed \"\(item.title)\"")
    }
    
    // MARK: - Document & File Import
    func findExistingItem(url: URL) -> Int? {
        let stdPath = url.standardizedFileURL.path
        let filename = url.lastPathComponent.lowercased()
        
        return items.firstIndex(where: { item in
            if let fp = item.filePath {
                let pStd = URL(fileURLWithPath: fp).standardizedFileURL.path
                if pStd == stdPath { return true }
                if URL(fileURLWithPath: fp).lastPathComponent.lowercased() == filename {
                    return true
                }
            }
            if let ip = item.imagePath {
                let pStd = URL(fileURLWithPath: ip).standardizedFileURL.path
                if pStd == stdPath { return true }
                if URL(fileURLWithPath: ip).lastPathComponent.lowercased() == filename {
                    return true
                }
            }
            if let docUrl = item.docUrl, docUrl == url.absoluteString {
                return true
            }
            return false
        })
    }
    
    func handleDroppedFile(url: URL) {
        let standardizedPath = url.standardizedFileURL.path
        
        // 1. Ignore internal files saved inside CosmicClipboard directories or Cosmic Screen Recordings
        if standardizedPath.contains("CosmicClipboard/docs") ||
           standardizedPath.contains("CosmicClipboard/images") ||
           standardizedPath.contains("Cosmic Recordings") ||
           standardizedPath.contains("cosmic_rec_") {
            return
        }
        
        // 2. Check if already exists in items
        if let existingIdx = findExistingItem(url: url) {
            items[existingIdx].timestamp = Date()
            let moved = items.remove(at: existingIdx)
            items.insert(moved, at: 0)
            saveHistory()
            showToast("Updated \"\(items[0].title)\"")
            return
        }
        
        captureFile(url: url, sourceAppName: "Finder", sourceAppBundleId: "com.apple.finder")
    }

    func captureFile(url: URL, sourceAppName: String, sourceAppBundleId: String?) {
        let ext = url.pathExtension.lowercased()
        let filename = url.lastPathComponent
        let standardizedPath = url.standardizedFileURL.path
        
        // Ignore internal files & Cosmic Screen Recordings (which have their own visual preview card)
        if standardizedPath.contains("CosmicClipboard/docs") ||
           standardizedPath.contains("CosmicClipboard/images") ||
           standardizedPath.contains("Cosmic Recordings") ||
           standardizedPath.contains("cosmic_rec_") {
            return
        }
        
        // Videos (.mp4, .mov, etc.) should never be captured as generic doc items
        if ext == "mp4" || ext == "mov" || ext == "m4v" {
            return
        }
        
        // Check if already exists in items
        if let existingIdx = findExistingItem(url: url) {
            items[existingIdx].timestamp = Date()
            let moved = items.remove(at: existingIdx)
            items.insert(moved, at: 0)
            saveHistory()
            showToast("Saved file \"\(filename)\"")
            return
        }
        
        let docExtensions = ["docx", "doc", "gdoc", "pdf", "txt", "md", "markdown", "rtf", "csv", "json"]
        if docExtensions.contains(ext) {
            importDocument(from: url)
            return
        }
        
        let imgExtensions = ["png", "jpg", "jpeg", "tiff", "tif", "bmp", "gif", "webp"]
        if imgExtensions.contains(ext), let img = NSImage(contentsOf: url) {
            if let saved = saveImageToDisk(image: img) {
                let title = filename
                addClip(
                    type: .image,
                    title: title,
                    content: saved.path,
                    previewText: "\(saved.width) × \(saved.height)",
                    sourceAppName: sourceAppName,
                    sourceAppBundleId: sourceAppBundleId,
                    imagePath: saved.path,
                    imageWidth: saved.width,
                    imageHeight: saved.height,
                    fileSizeBytes: saved.sizeBytes
                )
                showToast("Saved image \"\(filename)\"")
                return
            }
        }
        
        let fileSize = (try? FileManager.default.attributesOfItem(atPath: url.path)[.size] as? Int) ?? 0
        let item = ClipboardItem(
            type: .doc,
            title: filename,
            content: "File: \(url.path)",
            previewText: "\(ext.uppercased()) · \(url.path)",
            sourceAppName: sourceAppName,
            sourceAppBundleId: sourceAppBundleId,
            fileSizeBytes: fileSize,
            filePath: url.path,
            docExtension: ext
        )
        items.insert(item, at: 0)
        saveHistory()
        showToast("Saved file \"\(filename)\"")
    }
    
    func importDocument(from url: URL) {
        let standardizedPath = url.standardizedFileURL.path
        
        // If it's already an internal file, do not re-import
        if standardizedPath.contains("CosmicClipboard/docs") {
            if let existingIdx = items.firstIndex(where: {
                guard let fp = $0.filePath else { return false }
                return URL(fileURLWithPath: fp).standardizedFileURL.path == standardizedPath
            }) {
                items[existingIdx].timestamp = Date()
                let moved = items.remove(at: existingIdx)
                items.insert(moved, at: 0)
                saveHistory()
                return
            }
        }
        
        // Check if an item already exists with this URL or file
        if let existingIdx = findExistingItem(url: url) {
            items[existingIdx].timestamp = Date()
            let moved = items.remove(at: existingIdx)
            items.insert(moved, at: 0)
            saveHistory()
            return
        }
        
        guard let parsed = DocParser.shared.parse(url: url) else {
            showToast("Could not parse document")
            return
        }
        addParsedDoc(parsed)
    }
    
    func importDocumentFromTextOrUrl(string: String) {
        guard let parsed = DocParser.shared.parseTextOrUrl(string: string) else {
            return
        }
        addParsedDoc(parsed)
    }
    
    func addParsedDoc(_ parsed: ParsedDoc) {
        // If document already exists, touch timestamp and move to top
        if let existingIdx = items.firstIndex(where: {
            if let docUrl = $0.docUrl, let pUrl = parsed.docUrl, docUrl == pUrl {
                return true
            }
            if let fp = $0.filePath, let pFp = parsed.filePath {
                if fp == pFp { return true }
                let name1 = URL(fileURLWithPath: fp).lastPathComponent.lowercased()
                let name2 = URL(fileURLWithPath: pFp).lastPathComponent.lowercased()
                if name1 == name2 { return true }
            }
            if $0.title.lowercased() == parsed.title.lowercased() &&
               $0.docExtension?.lowercased() == parsed.docExtension.lowercased() &&
               ($0.wordCount ?? 0) == parsed.wordCount {
                return true
            }
            return false
        }) {
            items[existingIdx].timestamp = Date()
            let moved = items.remove(at: existingIdx)
            items.insert(moved, at: 0)
            saveHistory()
            selectedTab = .docs
            selectedDestination = .docsFolder
            showToast("Updated \"\(parsed.title)\"")
            return
        }
        
        let newItem = ClipboardItem(
            type: .doc,
            title: parsed.title,
            content: parsed.content,
            previewText: parsed.previewText,
            sourceAppName: parsed.isGoogleDoc ? "Google Docs" : parsed.docExtension.uppercased(),
            sourceAppBundleId: parsed.isGoogleDoc ? "com.google.Chrome" : "com.apple.Preview",
            timestamp: Date(),
            isPinned: false,
            collectionId: nil,
            filePath: parsed.filePath,
            docUrl: parsed.docUrl,
            docExtension: parsed.docExtension,
            wordCount: parsed.wordCount,
            pageCount: parsed.pageCount,
            headerCount: parsed.headerCount,
            bodyParagraphCount: parsed.bodyParagraphCount,
            headers: parsed.headers,
            bodyParagraphs: parsed.bodyParagraphs,
            docThumbnailPath: parsed.thumbnailPath,
            docMediaPaths: parsed.mediaPaths,
            docVideoUrls: parsed.videoUrls
        )
        
        items.insert(newItem, at: 0)
        
        if items.count > settings.maxHistoryItems {
            items = Array(items.prefix(settings.maxHistoryItems))
        }
        
        saveHistory()
        updateCollectionCounts()
        
        // Automatically switch to Docs view
        withAnimation(.easeInOut(duration: 0.2)) {
            selectedTab = .docs
            selectedDestination = .docsFolder
        }
        showToast("Added \"\(parsed.title)\" to Docs")
    }
    
    func purgeExpiredHistory() {
        guard settings.historyRetentionDays > 0 else { return }
        let cutoff = Calendar.current.date(byAdding: .day, value: -settings.historyRetentionDays, to: Date()) ?? Date()
        let initialCount = items.count
        items.removeAll { item in
            if item.isPinned { return false }
            if item.timestamp < cutoff {
                if let path = item.imagePath {
                    try? FileManager.default.removeItem(atPath: path)
                }
                if let docThumb = item.docThumbnailPath {
                    try? FileManager.default.removeItem(atPath: docThumb)
                }
                return true
            }
            return false
        }
        if items.count != initialCount {
            saveHistory()
            updateCollectionCounts()
        }
    }
    
    func clearAll() {
        items.removeAll { !$0.isPinned }
        saveHistory()
        updateCollectionCounts()
        showToast("Unpinned clips cleared")
    }
    
    func addClip(
        type: ClipboardContentType,
        title: String,
        content: String,
        previewText: String,
        sourceAppName: String,
        sourceAppBundleId: String? = nil,
        imagePath: String? = nil,
        imageWidth: Int = 0,
        imageHeight: Int = 0,
        fileSizeBytes: Int = 0,
        tableColumns: [String] = [],
        tableRows: [[String]] = [],
        isHeading: Bool = false,
        filePath: String? = nil,
        extractedText: String? = nil,
        detectedUrls: [String] = []
    ) {
        // De-duplicate matching content
        if let existingIdx = items.firstIndex(where: {
            if $0.type != type { return false }
            if type == .image {
                // If it's an image, also compare dimensions and byte size to prevent duplicate captures
                if let pathA = $0.imagePath, let pathB = imagePath, pathA == pathB { return true }
                return $0.imageWidth == imageWidth && $0.imageHeight == imageHeight && $0.fileSizeBytes == fileSizeBytes && abs($0.timestamp.timeIntervalSinceNow) < 3.0
            }
            return $0.content == content
        }) {
            items[existingIdx].timestamp = Date()
            if extractedText != nil {
                items[existingIdx].extractedText = extractedText
            }
            if !detectedUrls.isEmpty {
                items[existingIdx].detectedUrls = detectedUrls
            }
            let moved = items.remove(at: existingIdx)
            items.insert(moved, at: 0)
            saveHistory()
            return
        }
        
        let newItem = ClipboardItem(
            type: type,
            title: title,
            content: content,
            previewText: previewText,
            sourceAppName: sourceAppName,
            sourceAppBundleId: sourceAppBundleId,
            timestamp: Date(),
            isPinned: false,
            collectionId: nil,
            imagePath: imagePath,
            imageWidth: imageWidth,
            imageHeight: imageHeight,
            fileSizeBytes: fileSizeBytes,
            tableColumns: tableColumns,
            tableRows: tableRows,
            isHeading: isHeading,
            filePath: filePath,
            extractedText: extractedText,
            detectedUrls: detectedUrls
        )
        
        items.insert(newItem, at: 0)
        
        if items.count > settings.maxHistoryItems {
            items = Array(items.prefix(settings.maxHistoryItems))
        }
        
        saveHistory()
        updateCollectionCounts()
    }
    
    func saveImageToDisk(image: NSImage) -> (path: String, width: Int, height: Int, sizeBytes: Int)? {
        guard let tiffData = image.tiffRepresentation,
              let bitmapImage = NSBitmapImageRep(data: tiffData),
              let pngData = bitmapImage.representation(using: .png, properties: [:]) else {
            return nil
        }
        
        let filename = "\(UUID().uuidString).png"
        let fileURL = imagesDirectory.appendingPathComponent(filename)
        
        do {
            try pngData.write(to: fileURL)
            let width = Int(bitmapImage.pixelsWide)
            let height = Int(bitmapImage.pixelsHigh)
            let sizeBytes = pngData.count
            return (fileURL.path, width, height, sizeBytes)
        } catch {
            return nil
        }
    }
    
    func addScreenshotClip(image: NSImage, title: String, extractedText: String? = nil, detectedUrls: [String] = []) {
        guard let saved = saveImageToDisk(image: image) else { return }
        addClip(
            type: .image,
            title: title,
            content: saved.path,
            previewText: "\(saved.width) × \(saved.height)",
            sourceAppName: "Custom Screenshot Tool",
            sourceAppBundleId: "com.cosmic.screenshot",
            imagePath: saved.path,
            imageWidth: saved.width,
            imageHeight: saved.height,
            fileSizeBytes: saved.sizeBytes,
            extractedText: extractedText,
            detectedUrls: detectedUrls
        )
    }
    
    func addColorClip(hex: String) {
        addClip(
            type: .text,
            title: "Color \(hex)",
            content: hex,
            previewText: "Color HEX Code",
            sourceAppName: "Color Picker",
            sourceAppBundleId: "com.cosmic.colorpicker"
        )
    }
    
    func addVideoRecordingClip(videoURL: URL, thumbnail: NSImage, durationSeconds: Double, width: Int, height: Int, fps: Int) {
        let savedThumb = saveImageToDisk(image: thumbnail)
        let sizeBytes = (try? FileManager.default.attributesOfItem(atPath: videoURL.path)[.size] as? Int) ?? 0
        let durationFormatted = String(format: "%d:%02d", Int(durationSeconds) / 60, Int(durationSeconds) % 60)
        let title = "Screen Recording (\(width)×\(height) @ \(fps)fps)"
        
        addClip(
            type: .image,
            title: title,
            content: videoURL.path,
            previewText: "\(width) × \(height) • \(fps) fps • \(durationFormatted)",
            sourceAppName: "Screen Recorder",
            sourceAppBundleId: "com.cosmic.recorder",
            imagePath: savedThumb?.path,
            imageWidth: width,
            imageHeight: height,
            fileSizeBytes: sizeBytes,
            filePath: videoURL.path
        )
    }
    
    func createCollection(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let id = UUID().uuidString
        let col = CollectionItem(id: id, name: trimmed, iconName: "folder", count: 0)
        collections.append(col)
        saveCollections()
    }
    
    func assignItemToCollection(item: ClipboardItem, collectionId: String?) {
        if let idx = items.firstIndex(where: { $0.id == item.id }) {
            items[idx].collectionId = collectionId
            saveHistory()
            updateCollectionCounts()
        }
    }
    
    func updateCollectionCounts() {
        for i in 0..<collections.count {
            let colId = collections[i].id
            collections[i].count = items.filter { $0.collectionId == colId }.count
        }
    }
    
    func showToast(_ message: String) {
        toastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { [weak self] in
            guard let self = self else { return }
            Task { @MainActor in
                if self.toastMessage == message {
                    self.toastMessage = nil
                }
            }
        }
    }
    
    // MARK: - Persistence
    private func saveHistory() {
        let url = storageDirectory.appendingPathComponent("history.json")
        do {
            let data = try JSONEncoder().encode(items)
            try data.write(to: url)
        } catch {
            print("Failed to save history: \(error)")
        }
    }
    
    private func loadHistory() {
        let url = storageDirectory.appendingPathComponent("history.json")
        guard let data = try? Data(contentsOf: url) else { return }
        do {
            let loaded = try JSONDecoder().decode([ClipboardItem].self, from: data)
            // Filter out any duplicate doc cards created for video recordings
            let filtered = loaded.filter { item in
                if item.type == .doc && (
                    item.title.contains("Screen Recording") ||
                    item.filePath?.hasSuffix(".mp4") == true ||
                    item.filePath?.hasSuffix(".mov") == true ||
                    item.content.contains(".mp4") ||
                    item.docExtension?.lowercased() == "mp4" ||
                    item.docExtension?.lowercased() == "mov"
                ) {
                    return false
                }
                return true
            }
            items = filtered
            if filtered.count != loaded.count {
                saveHistory()
            }
            print("Successfully loaded \(filtered.count) items from history.json (purged \(loaded.count - filtered.count) duplicate recordings)")
        } catch {
            print("Failed to decode history: \(error)")
        }
    }
    
    private func saveCollections() {
        let url = storageDirectory.appendingPathComponent("collections.json")
        do {
            let data = try JSONEncoder().encode(collections)
            try data.write(to: url)
        } catch {
            print("Failed to save collections: \(error)")
        }
    }
    
    private func loadCollections() {
        let url = storageDirectory.appendingPathComponent("collections.json")
        guard let data = try? Data(contentsOf: url),
              let loaded = try? JSONDecoder().decode([CollectionItem].self, from: data) else {
            return
        }
        collections = loaded
    }
    
    func toggleAppearance() {
        isDarkMode.toggle()
        settings.isDarkMode = isDarkMode
        saveSettings()
        WindowManager.shared.updateAppearance(isDark: isDarkMode)
        showToast(isDarkMode ? "Dark Mode enabled" : "Light Mode enabled")
    }
    
    func saveSettings() {
        let url = storageDirectory.appendingPathComponent("settings.json")
        do {
            let data = try JSONEncoder().encode(settings)
            try data.write(to: url)
        } catch {
            print("Failed to save settings: \(error)")
        }
    }
    
    func setLaunchAtLogin(_ enabled: Bool) {
        settings.launchAtLogin = enabled
        saveSettings()
        let success = StartupManager.shared.setEnabled(enabled)
        if enabled {
            showToast(success ? "Launch at login enabled" : "Failed to set launch at login")
        } else {
            showToast(success ? "Launch at login disabled" : "Failed to disable launch at login")
        }
    }
    
    private func loadSettings() {
        let url = storageDirectory.appendingPathComponent("settings.json")
        guard let data = try? Data(contentsOf: url),
              let loaded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            // Check current system login item status
            settings.launchAtLogin = StartupManager.shared.isEnabled
            return
        }
        settings = loaded
        isDarkMode = loaded.isDarkMode
        // Synchronize with system login item state
        if StartupManager.shared.isEnabled != loaded.launchAtLogin {
            StartupManager.shared.setEnabled(loaded.launchAtLogin)
        }
        HotkeyManager.shared.registerHotkeys(
            clipboard: loaded.clipboardShortcut,
            screenshot: loaded.screenshotShortcut,
            screenRecord: loaded.screenRecordShortcut
        )
    }
    
    // MARK: - Shortcut Customization
    func startRecordingShortcut(target: ShortcutTarget) {
        stopRecordingShortcut()
        recordingShortcutTarget = target
        
        recordingKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            guard let currentTarget = self.recordingShortcutTarget else { return event }
            
            // Escape key (keyCode 53) cancels recording
            if event.keyCode == 53 {
                self.stopRecordingShortcut()
                self.showToast("Shortcut recording cancelled")
                return nil
            }
            
            // Try parsing shortcut
            if let shortcut = KeyShortcut.from(event: event) {
                self.applyShortcut(shortcut, for: currentTarget)
                self.stopRecordingShortcut()
                return nil
            }
            
            return nil
        }
    }
    
    func stopRecordingShortcut() {
        recordingShortcutTarget = nil
        if let mon = recordingKeyMonitor {
            NSEvent.removeMonitor(mon)
            recordingKeyMonitor = nil
        }
    }
    
    func applyShortcut(_ shortcut: KeyShortcut, for target: ShortcutTarget) {
        switch target {
        case .clipboard:
            settings.clipboardShortcut = shortcut
            settings.globalShortcut = shortcut.displayString
            showToast("Clipboard shortcut set to \(shortcut.displayString)")
        case .screenshot:
            settings.screenshotShortcut = shortcut
            showToast("Screenshot shortcut set to \(shortcut.displayString)")
        case .screenRecord:
            settings.screenRecordShortcut = shortcut
            showToast("Screen recorder shortcut set to \(shortcut.displayString)")
        case .textExtractor:
            settings.textExtractorShortcut = shortcut
            showToast("Text extractor shortcut set to \(shortcut.displayString)")
        }
        saveSettings()
        HotkeyManager.shared.registerHotkeys(
            clipboard: settings.clipboardShortcut,
            screenshot: settings.screenshotShortcut,
            screenRecord: settings.screenRecordShortcut,
            textExtractor: settings.textExtractorShortcut
        )
    }
    
    func resetShortcutsToDefault() {
        applyShortcut(.defaultClipboard, for: .clipboard)
        applyShortcut(.defaultScreenshot, for: .screenshot)
        applyShortcut(.defaultScreenRecord, for: .screenRecord)
        applyShortcut(.defaultTextExtractor, for: .textExtractor)
        showToast("Shortcuts reset to defaults")
    }
}
