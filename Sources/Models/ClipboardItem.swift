import Foundation
import AppKit

public enum CosmicDragConstants {
    public static let internalItemUTI = "com.parvez.CosmicClipboard.internalCard"
}

enum ClipboardContentType: String, Codable, CaseIterable {
    case text
    case image
    case table
    case url
    case doc
    
    var displayName: String {
        switch self {
        case .text: return "Text"
        case .image: return "Images"
        case .table: return "Tables"
        case .url: return "URLs"
        case .doc: return "Docs"
        }
    }
}

struct ClipboardItem: Identifiable, Codable, Equatable {
    var id: UUID = UUID()
    var type: ClipboardContentType
    var title: String
    var content: String
    var previewText: String
    var sourceAppName: String
    var sourceAppBundleId: String? = nil
    var timestamp: Date = Date()
    var isPinned: Bool = false
    var collectionId: String? = nil
    
    // Metadata for images
    var imagePath: String? = nil
    var imageWidth: Int = 0
    var imageHeight: Int = 0
    var fileSizeBytes: Int = 0
    
    // Metadata for tables
    var tableColumns: [String] = []
    var tableRows: [[String]] = []
    
    // Formatting flag for text (heading vs body)
    var isHeading: Bool = false
    
    // Metadata for documents
    var filePath: String? = nil
    var docUrl: String? = nil
    var docExtension: String? = nil
    var wordCount: Int? = 0
    var pageCount: Int? = 1
    
    // Header & Body structural breakdown
    var headerCount: Int? = 0
    var bodyParagraphCount: Int? = 0
    var headers: [String] = []
    var bodyParagraphs: [String] = []
    
    // Media & images
    var docThumbnailPath: String? = nil
    var docMediaPaths: [String] = []
    var docVideoUrls: [String] = []
    
    // OCR & Vision metadata
    var extractedText: String? = nil
    var detectedUrls: [String] = []
    
    enum CodingKeys: String, CodingKey {
        case id, type, title, content, previewText, sourceAppName, sourceAppBundleId, timestamp, isPinned, collectionId
        case imagePath, imageWidth, imageHeight, fileSizeBytes
        case tableColumns, tableRows
        case isHeading
        case filePath, docUrl, docExtension, wordCount, pageCount
        case headerCount, bodyParagraphCount, headers, bodyParagraphs
        case docThumbnailPath, docMediaPaths, docVideoUrls
        case extractedText, detectedUrls
    }
    
    init(
        id: UUID = UUID(),
        type: ClipboardContentType,
        title: String,
        content: String,
        previewText: String,
        sourceAppName: String,
        sourceAppBundleId: String? = nil,
        timestamp: Date = Date(),
        isPinned: Bool = false,
        collectionId: String? = nil,
        imagePath: String? = nil,
        imageWidth: Int = 0,
        imageHeight: Int = 0,
        fileSizeBytes: Int = 0,
        tableColumns: [String] = [],
        tableRows: [[String]] = [],
        isHeading: Bool = false,
        filePath: String? = nil,
        docUrl: String? = nil,
        docExtension: String? = nil,
        wordCount: Int? = 0,
        pageCount: Int? = 1,
        headerCount: Int? = 0,
        bodyParagraphCount: Int? = 0,
        headers: [String] = [],
        bodyParagraphs: [String] = [],
        docThumbnailPath: String? = nil,
        docMediaPaths: [String] = [],
        docVideoUrls: [String] = [],
        extractedText: String? = nil,
        detectedUrls: [String] = []
    ) {
        self.id = id
        self.type = type
        self.title = title
        self.content = content
        self.previewText = previewText
        self.sourceAppName = sourceAppName
        self.sourceAppBundleId = sourceAppBundleId
        self.timestamp = timestamp
        self.isPinned = isPinned
        self.collectionId = collectionId
        self.imagePath = imagePath
        self.imageWidth = imageWidth
        self.imageHeight = imageHeight
        self.fileSizeBytes = fileSizeBytes
        self.tableColumns = tableColumns
        self.tableRows = tableRows
        self.isHeading = isHeading
        self.filePath = filePath
        self.docUrl = docUrl
        self.docExtension = docExtension
        self.wordCount = wordCount
        self.pageCount = pageCount
        self.headerCount = headerCount
        self.bodyParagraphCount = bodyParagraphCount
        self.headers = headers
        self.bodyParagraphs = bodyParagraphs
        self.docThumbnailPath = docThumbnailPath
        self.docMediaPaths = docMediaPaths
        self.docVideoUrls = docVideoUrls
        self.extractedText = extractedText
        self.detectedUrls = detectedUrls
    }
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(UUID.self, forKey: .id)) ?? UUID()
        self.type = (try? container.decodeIfPresent(ClipboardContentType.self, forKey: .type)) ?? .text
        self.title = (try? container.decodeIfPresent(String.self, forKey: .title)) ?? ""
        self.content = (try? container.decodeIfPresent(String.self, forKey: .content)) ?? ""
        self.previewText = (try? container.decodeIfPresent(String.self, forKey: .previewText)) ?? ""
        self.sourceAppName = (try? container.decodeIfPresent(String.self, forKey: .sourceAppName)) ?? "Unknown"
        self.sourceAppBundleId = try? container.decodeIfPresent(String.self, forKey: .sourceAppBundleId)
        self.timestamp = (try? container.decodeIfPresent(Date.self, forKey: .timestamp)) ?? Date()
        self.isPinned = (try? container.decodeIfPresent(Bool.self, forKey: .isPinned)) ?? false
        self.collectionId = try? container.decodeIfPresent(String.self, forKey: .collectionId)
        
        self.imagePath = try? container.decodeIfPresent(String.self, forKey: .imagePath)
        self.imageWidth = (try? container.decodeIfPresent(Int.self, forKey: .imageWidth)) ?? 0
        self.imageHeight = (try? container.decodeIfPresent(Int.self, forKey: .imageHeight)) ?? 0
        self.fileSizeBytes = (try? container.decodeIfPresent(Int.self, forKey: .fileSizeBytes)) ?? 0
        
        self.tableColumns = (try? container.decodeIfPresent([String].self, forKey: .tableColumns)) ?? []
        self.tableRows = (try? container.decodeIfPresent([[String]].self, forKey: .tableRows)) ?? []
        
        self.isHeading = (try? container.decodeIfPresent(Bool.self, forKey: .isHeading)) ?? false
        
        self.filePath = try? container.decodeIfPresent(String.self, forKey: .filePath)
        self.docUrl = try? container.decodeIfPresent(String.self, forKey: .docUrl)
        self.docExtension = try? container.decodeIfPresent(String.self, forKey: .docExtension)
        self.wordCount = (try? container.decodeIfPresent(Int.self, forKey: .wordCount)) ?? 0
        self.pageCount = (try? container.decodeIfPresent(Int.self, forKey: .pageCount)) ?? 1
        
        self.headerCount = (try? container.decodeIfPresent(Int.self, forKey: .headerCount)) ?? 0
        self.bodyParagraphCount = (try? container.decodeIfPresent(Int.self, forKey: .bodyParagraphCount)) ?? 0
        self.headers = (try? container.decodeIfPresent([String].self, forKey: .headers)) ?? []
        self.bodyParagraphs = (try? container.decodeIfPresent([String].self, forKey: .bodyParagraphs)) ?? []
        
        self.docThumbnailPath = try? container.decodeIfPresent(String.self, forKey: .docThumbnailPath)
        self.docMediaPaths = (try? container.decodeIfPresent([String].self, forKey: .docMediaPaths)) ?? []
        self.docVideoUrls = (try? container.decodeIfPresent([String].self, forKey: .docVideoUrls)) ?? []
        self.extractedText = try? container.decodeIfPresent(String.self, forKey: .extractedText)
        self.detectedUrls = (try? container.decodeIfPresent([String].self, forKey: .detectedUrls)) ?? []
    }
    
    var isGoogleDoc: Bool {
        if let ext = docExtension?.lowercased(), ext == "gdoc" { return true }
        if let url = docUrl?.lowercased(), url.contains("docs.google.com") { return true }
        return false
    }
    
    var effectiveWordCount: Int {
        if let wc = wordCount, wc > 0 { return wc }
        let words = content.split { $0.isWhitespace || $0.isNewline }
        return words.count
    }
    
    var effectivePageCount: Int {
        return max(1, pageCount ?? 1)
    }
    
    var effectiveHeaderCount: Int {
        if let hc = headerCount, hc > 0 { return hc }
        if !headers.isEmpty { return headers.count }
        return computeParsedSections().headers.count
    }
    
    var effectiveBodyCount: Int {
        if let bc = bodyParagraphCount, bc > 0 { return bc }
        if !bodyParagraphs.isEmpty { return bodyParagraphs.count }
        return computeParsedSections().body.count
    }
    
    var effectiveHeaders: [String] {
        if !headers.isEmpty { return headers }
        return computeParsedSections().headers
    }
    
    var effectiveBodyParagraphs: [String] {
        if !bodyParagraphs.isEmpty { return bodyParagraphs }
        return computeParsedSections().body
    }
    
    var allHeadersText: String {
        effectiveHeaders.joined(separator: "\n")
    }
    
    var allBodyText: String {
        effectiveBodyParagraphs.joined(separator: "\n\n")
    }
    
    var detectedVideoUrls: [String] {
        if !docVideoUrls.isEmpty { return docVideoUrls }
        var urls: [String] = []
        let pattern = "(https?://(www\\.)?(youtube\\.com|youtu\\.be|vimeo\\.com|loom\\.com)/[^\\s\"'<>]+)|(https?://[^\\s\"'<>]+\\.(mp4|mov|webm|m4v))"
        if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
            let nsStr = content as NSString
            let matches = regex.matches(in: content, options: [], range: NSRange(location: 0, length: nsStr.length))
            for match in matches {
                urls.append(nsStr.substring(with: match.range))
            }
        }
        return urls
    }
    
    func computeParsedSections() -> (headers: [String], body: [String]) {
        let lines = content.components(separatedBy: .newlines)
        var hdrs: [String] = []
        var bdy: [String] = []
        var currentBodyParagraph = ""
        
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty {
                if !currentBodyParagraph.isEmpty {
                    bdy.append(currentBodyParagraph)
                    currentBodyParagraph = ""
                }
                continue
            }
            
            let isMarkdownHeading = trimmed.hasPrefix("#")
            let isPrefixHeading = trimmed.lowercased().hasPrefix("title:") ||
                                  trimmed.lowercased().hasPrefix("heading:") ||
                                  trimmed.lowercased().hasPrefix("overview:") ||
                                  trimmed.lowercased().hasPrefix("summary:")
            let isShortHeading = trimmed.count < 75 &&
                                 !trimmed.hasSuffix(".") &&
                                 !trimmed.hasSuffix(",") &&
                                 !trimmed.hasSuffix(";") &&
                                 !trimmed.hasPrefix("-") &&
                                 !trimmed.hasPrefix("*") &&
                                 !trimmed.hasPrefix("•") &&
                                 (trimmed == trimmed.capitalized || trimmed == trimmed.uppercased() || trimmed.contains(":"))
            
            if isMarkdownHeading || isPrefixHeading || isShortHeading {
                if !currentBodyParagraph.isEmpty {
                    bdy.append(currentBodyParagraph)
                    currentBodyParagraph = ""
                }
                let cleanHeading = trimmed.replacingOccurrences(of: "^#+\\s*", with: "", options: .regularExpression)
                if !cleanHeading.isEmpty {
                    hdrs.append(cleanHeading)
                }
            } else {
                if currentBodyParagraph.isEmpty {
                    currentBodyParagraph = trimmed
                } else {
                    currentBodyParagraph += " " + trimmed
                }
            }
        }
        
        if !currentBodyParagraph.isEmpty {
            bdy.append(currentBodyParagraph)
        }
        
        return (hdrs, bdy)
    }
    
    var formattedDocFileSize: String {
        guard fileSizeBytes > 0 else { return "" }
        let kb = fileSizeBytes / 1024
        if kb > 1024 {
            let mb = Double(kb) / 1024.0
            return String(format: "%.1f MB", mb)
        } else {
            return "\(max(1, kb)) KB"
        }
    }
    
    var formattedRelativeTime: String {
        let diff = Date().timeIntervalSince(timestamp)
        if diff < 60 {
            return "Just now"
        } else if diff < 3600 {
            let minutes = max(1, Int(diff / 60))
            return "\(minutes) min ago"
        } else if diff < 86400 {
            let hours = Int(diff / 3600)
            return "\(hours)h ago"
        } else {
            let days = Int(diff / 86400)
            return "\(days)d ago"
        }
    }
    
    var formattedImageMeta: String {
        let kb = fileSizeBytes / 1024
        if kb > 1024 {
            let mb = Double(kb) / 1024.0
            return "\(imageWidth) × \(imageHeight) · \(String(format: "%.1f", mb)) MB"
        } else {
            return "\(imageWidth) × \(imageHeight) · \(kb) KB"
        }
    }
    
    var tableDimensionString: String {
        let rows = tableRows.count
        let cols = tableColumns.count
        return "\(rows) rows × \(cols) columns"
    }
    
    var isPdf: Bool {
        docExtension?.lowercased() == "pdf"
    }
    
    var isDocx: Bool {
        let ext = docExtension?.lowercased() ?? ""
        return ext == "docx" || ext == "doc"
    }
    
    var isCodeOrDataFile: Bool {
        let ext = docExtension?.lowercased() ?? ""
        let codeExts = ["swift", "py", "js", "ts", "html", "css", "json", "csv", "tsv", "xml", "yaml", "yml", "sh", "sql", "rs", "go", "php", "rb", "c", "cpp", "h", "txt", "md", "markdown"]
        return codeExts.contains(ext)
    }
    
    var isGenericBinaryFile: Bool {
        let ext = docExtension?.lowercased() ?? ""
        let known = ["pdf", "docx", "doc", "gdoc", "txt", "md", "markdown", "rtf", "csv", "tsv", "json", "swift", "py", "js", "ts", "html", "css", "sh"]
        return !known.contains(ext) && !isGoogleDoc && type == .doc
    }
    
    var isScreenshot: Bool {
        sourceAppName.lowercased().contains("screenshot") ||
        title.lowercased().hasPrefix("screenshot") ||
        title.lowercased().hasPrefix("screen shot")
    }
}

extension ClipboardItem {
    func createDragItemProvider() -> NSItemProvider {
        let provider: NSItemProvider
        if self.type == .image, let path = self.imagePath, FileManager.default.fileExists(atPath: path) {
            let fileURL = URL(fileURLWithPath: path)
            provider = NSItemProvider(object: fileURL as NSURL)
            provider.suggestedName = fileURL.lastPathComponent
        } else if let path = self.filePath, FileManager.default.fileExists(atPath: path) {
            let fileURL = URL(fileURLWithPath: path)
            provider = NSItemProvider(object: fileURL as NSURL)
            provider.suggestedName = fileURL.lastPathComponent
        } else if let docUrl = self.docUrl, let url = URL(string: docUrl) {
            provider = NSItemProvider(object: url as NSURL)
        } else {
            provider = NSItemProvider(object: self.content as NSString)
        }
        
        provider.registerDataRepresentation(forTypeIdentifier: CosmicDragConstants.internalItemUTI, visibility: .ownProcess) { completion in
            completion(self.id.uuidString.data(using: .utf8), nil)
            return nil
        }
        return provider
    }
}
