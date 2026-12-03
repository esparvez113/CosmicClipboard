import Foundation
import AppKit
import PDFKit
import Vision
import UniformTypeIdentifiers

struct ParsedDoc {
    var title: String
    var content: String
    var previewText: String
    var filePath: String?
    var docUrl: String?
    var docExtension: String
    var fileSizeBytes: Int
    var wordCount: Int
    var pageCount: Int
    var isGoogleDoc: Bool
    
    // Header & Body structural breakdown
    var headerCount: Int
    var bodyParagraphCount: Int
    var headers: [String]
    var bodyParagraphs: [String]
    
    // Media & images
    var thumbnailPath: String?
    var mediaPaths: [String]
    var videoUrls: [String]
}

private struct GDocFileContent: Codable {
    var url: String?
    var doc_id: String?
    var resource_id: String?
    var email: String?
}

@MainActor
class DocParser {
    static let shared = DocParser()
    
    private let fileManager = FileManager.default
    
    var docsDirectory: URL {
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = appSupport.appendingPathComponent("CosmicClipboard/docs", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }
    
    var docsMediaDirectory: URL {
        let dir = docsDirectory.appendingPathComponent("media", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }
    
    func saveImage(_ image: NSImage, to url: URL) -> Bool {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else { return false }
        do {
            try png.write(to: url)
            return true
        } catch {
            return false
        }
    }
    
    func parse(url: URL) -> ParsedDoc? {
        if url.isFileURL {
            return parseLocalFile(url: url)
        } else {
            return parseWebURL(url: url)
        }
    }
    
    func parseTextOrUrl(string: String) -> ParsedDoc? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            if let url = URL(string: trimmed) {
                return parseWebURL(url: url)
            }
        }
        
        // If string contains a docs.google.com link within it
        if let match = trimmed.range(of: "https://docs.google.com/document/d/[a-zA-Z0-9_-]+", options: .regularExpression) {
            let docUrlStr = String(trimmed[match])
            if let url = URL(string: docUrlStr) {
                var doc = parseWebURL(url: url)
                if !trimmed.isEmpty && trimmed != docUrlStr {
                    doc.content = trimmed
                    let sections = parseHeadersAndBody(from: trimmed)
                    doc.headers = sections.headers
                    doc.bodyParagraphs = sections.body
                    doc.headerCount = sections.headers.count
                    doc.bodyParagraphCount = sections.body.count
                }
                return doc
            }
        }
        
        return nil
    }
    
    private func parseLocalFile(url: URL) -> ParsedDoc? {
        let filename = url.lastPathComponent
        let ext = url.pathExtension.lowercased()
        let title = url.deletingPathExtension().lastPathComponent
        
        let savedPath: String
        let workingURL: URL
        if url.path.hasPrefix(docsDirectory.path) {
            // Already inside docs directory, do not create redundant copy
            savedPath = url.path
            workingURL = url
        } else {
            // Copy file into CosmicClipboard/docs folder
            let targetURL = docsDirectory.appendingPathComponent("\(UUID().uuidString)_\(filename)")
            do {
                if fileManager.fileExists(atPath: targetURL.path) {
                    try? fileManager.removeItem(at: targetURL)
                }
                try fileManager.copyItem(at: url, to: targetURL)
            } catch {
                print("Failed to copy document to docs folder: \(error)")
            }
            if fileManager.fileExists(atPath: targetURL.path) {
                savedPath = targetURL.path
                workingURL = targetURL
            } else {
                savedPath = url.path
                workingURL = url
            }
        }
        
        let fileSize = (try? fileManager.attributesOfItem(atPath: savedPath)[.size] as? Int) ?? 0
        
        switch ext {
        case "gdoc":
            return parseGDocFile(at: workingURL, title: title, savedPath: savedPath, fileSize: fileSize)
            
        case "pdf":
            return parsePdfFile(at: workingURL, title: title, savedPath: savedPath, fileSize: fileSize)
            
        case "docx", "doc":
            return parseDocxFile(at: workingURL, title: title, savedPath: savedPath, fileSize: fileSize)
            
        case "txt", "md", "markdown", "rtf", "csv", "tsv", "json", "swift", "py", "js", "ts", "html", "css", "sh", "xml", "yaml", "yml", "sql", "rs", "go", "php", "rb", "c", "cpp", "h":
            return parsePlainTextFile(at: workingURL, title: title, ext: ext, savedPath: savedPath, fileSize: fileSize)
            
        default:
            // Check if it's a JSON or text-based gdoc file without extension or other document
            if let parsedGDoc = tryParseAsGDocJson(at: workingURL, title: title, savedPath: savedPath, fileSize: fileSize) {
                return parsedGDoc
            }
            
            // Check if it is a text-readable file
            if let text = try? String(contentsOf: workingURL, encoding: .utf8), !text.isEmpty {
                return parsePlainTextFile(at: workingURL, title: title, ext: ext, savedPath: savedPath, fileSize: fileSize)
            }
            
            // Otherwise parse as generic binary file
            return parseGenericBinaryFile(at: workingURL, title: title, ext: ext, savedPath: savedPath, fileSize: fileSize)
        }
    }
    
    private func parseGenericBinaryFile(at url: URL, title: String, ext: String, savedPath: String, fileSize: Int) -> ParsedDoc {
        let utType = UTType(filenameExtension: ext)
        let kindDescription = utType?.localizedDescription ?? (ext.isEmpty ? "Generic File" : "\(ext.uppercased()) File")
        
        let attrs = (try? fileManager.attributesOfItem(atPath: savedPath)) ?? [:]
        let modDate = attrs[.modificationDate] as? Date ?? Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        let modDateStr = dateFormatter.string(from: modDate)
        
        let formattedSize = ByteCountFormatter.string(fromByteCount: Int64(fileSize), countStyle: .file)
        
        let content = """
        File: \(title).\(ext)
        Kind: \(kindDescription)
        Size: \(formattedSize)
        Modified: \(modDateStr)
        Path: \(savedPath)
        """
        
        let sections = parseHeadersAndBody(from: content)
        
        return ParsedDoc(
            title: title,
            content: content,
            previewText: "\(kindDescription) · \(formattedSize)",
            filePath: savedPath,
            docUrl: nil,
            docExtension: ext,
            fileSizeBytes: fileSize,
            wordCount: 0,
            pageCount: 1,
            isGoogleDoc: false,
            headerCount: sections.headers.count,
            bodyParagraphCount: sections.body.count,
            headers: sections.headers,
            bodyParagraphs: sections.body,
            thumbnailPath: nil,
            mediaPaths: [],
            videoUrls: []
        )
    }
    
    private func parseGDocFile(at url: URL, title: String, savedPath: String, fileSize: Int) -> ParsedDoc {
        var docUrl: String? = nil
        var docId: String? = nil
        
        if let data = try? Data(contentsOf: url),
           let gdoc = try? JSONDecoder().decode(GDocFileContent.self, from: data) {
            docUrl = gdoc.url
            docId = gdoc.doc_id ?? gdoc.resource_id
        }
        
        if docUrl == nil, let raw = try? String(contentsOf: url, encoding: .utf8) {
            if let range = raw.range(of: "https://docs.google.com/document/d/[a-zA-Z0-9_-]+", options: .regularExpression) {
                docUrl = String(raw[range])
            }
        }
        
        let resolvedUrl = docUrl ?? "https://docs.google.com/document/"
        let content = """
        Google Document: \(title)
        Link: \(resolvedUrl)
        \(docId != nil ? "Document ID: " + docId! : "")
        """
        
        let sections = parseHeadersAndBody(from: content)
        let videos = detectVideoUrls(in: content)
        
        return ParsedDoc(
            title: title,
            content: content,
            previewText: "Google Docs · \(title)",
            filePath: savedPath,
            docUrl: resolvedUrl,
            docExtension: "gdoc",
            fileSizeBytes: fileSize,
            wordCount: 0,
            pageCount: 1,
            isGoogleDoc: true,
            headerCount: sections.headers.count,
            bodyParagraphCount: sections.body.count,
            headers: sections.headers,
            bodyParagraphs: sections.body,
            thumbnailPath: nil,
            mediaPaths: [],
            videoUrls: videos
        )
    }
    
    private func tryParseAsGDocJson(at url: URL, title: String, savedPath: String, fileSize: Int) -> ParsedDoc? {
        guard let data = try? Data(contentsOf: url),
              let gdoc = try? JSONDecoder().decode(GDocFileContent.self, from: data),
              let docUrl = gdoc.url, docUrl.contains("docs.google.com") else {
            return nil
        }
        return parseGDocFile(at: url, title: title, savedPath: savedPath, fileSize: fileSize)
    }
    
    private func parsePdfFile(at url: URL, title: String, savedPath: String, fileSize: Int) -> ParsedDoc {
        var extractedText = ""
        var pageCount = 1
        var thumbnailPath: String? = nil
        var mediaPaths: [String] = []
        
        if let pdf = PDFDocument(url: url) {
            pageCount = pdf.pageCount
            var parts: [String] = []
            for i in 0..<pdf.pageCount {
                if let page = pdf.page(at: i), let pageString = page.string {
                    let cleaned = pageString.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !cleaned.isEmpty {
                        parts.append(cleaned)
                    }
                }
            }
            extractedText = parts.joined(separator: "\n\n")
            
            // If embedded text is empty (e.g. scanned or raster PDF), run Apple Vision OCR on the pages
            if extractedText.isEmpty {
                var ocrParts: [String] = []
                let pagesToScan = min(pdf.pageCount, 20)
                for i in 0..<pagesToScan {
                    if let page = pdf.page(at: i) {
                        let pageRect = page.bounds(for: .mediaBox)
                        let scale: CGFloat = 2.0
                        let imgSize = CGSize(width: max(200, pageRect.width * scale), height: max(200, pageRect.height * scale))
                        let pageImage = page.thumbnail(of: imgSize, for: .mediaBox)
                        if let cgImage = pageImage.cgImage(forProposedRect: nil, context: nil, hints: nil) {
                            let requestHandler = VNImageRequestHandler(cgImage: cgImage, options: [:])
                            let request = VNRecognizeTextRequest()
                            request.recognitionLevel = .accurate
                            request.usesLanguageCorrection = true
                            try? requestHandler.perform([request])
                            if let observations = request.results {
                                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                                let pageText = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                                if !pageText.isEmpty {
                                    ocrParts.append(pageText)
                                }
                            }
                        }
                    }
                }
                if !ocrParts.isEmpty {
                    extractedText = ocrParts.joined(separator: "\n\n")
                }
            }
            
            // Render first page as high-res cover preview thumbnail
            if let page = pdf.page(at: 0) {
                let pageBounds = page.bounds(for: .mediaBox)
                let targetWidth: CGFloat = 500
                let scale = targetWidth / max(1, pageBounds.width)
                let targetHeight = max(100, pageBounds.height * scale)
                let thumbImage = page.thumbnail(of: CGSize(width: targetWidth, height: targetHeight), for: .mediaBox)
                
                let thumbUrl = docsMediaDirectory.appendingPathComponent("\(UUID().uuidString)_cover.png")
                if saveImage(thumbImage, to: thumbUrl) {
                    thumbnailPath = thumbUrl.path
                    mediaPaths.append(thumbUrl.path)
                }
            }
        }
        
        if extractedText.isEmpty {
            extractedText = "PDF Document: \(title) (\(pageCount) pages)"
        }
        
        let words = extractedText.split { $0.isWhitespace || $0.isNewline }
        let preview = String(extractedText.prefix(320))
        let sections = parseHeadersAndBody(from: extractedText)
        let videos = detectVideoUrls(in: extractedText)
        
        return ParsedDoc(
            title: title,
            content: extractedText,
            previewText: preview,
            filePath: savedPath,
            docUrl: nil,
            docExtension: "pdf",
            fileSizeBytes: fileSize,
            wordCount: words.count,
            pageCount: pageCount,
            isGoogleDoc: false,
            headerCount: sections.headers.count,
            bodyParagraphCount: sections.body.count,
            headers: sections.headers,
            bodyParagraphs: sections.body,
            thumbnailPath: thumbnailPath,
            mediaPaths: mediaPaths,
            videoUrls: videos
        )
    }
    
    private func parseDocxFile(at url: URL, title: String, savedPath: String, fileSize: Int) -> ParsedDoc {
        var extractedText = ""
        var mediaPaths: [String] = []
        var thumbnailPath: String? = nil
        
        // 1. Extract embedded images from word/media/
        let docMediaDir = docsMediaDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? fileManager.createDirectory(at: docMediaDir, withIntermediateDirectories: true)
        
        let unzipMedia = Process()
        unzipMedia.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        unzipMedia.arguments = ["-q", "-j", "-o", url.path, "word/media/*", "-d", docMediaDir.path]
        try? unzipMedia.run()
        unzipMedia.waitUntilExit()
        
        if let files = try? fileManager.contentsOfDirectory(atPath: docMediaDir.path) {
            for file in files.sorted() {
                if !file.hasPrefix(".") {
                    mediaPaths.append(docMediaDir.appendingPathComponent(file).path)
                }
            }
        }
        thumbnailPath = mediaPaths.first
        
        // 2. Extract XML text
        let pipe = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-p", url.path, "word/document.xml"]
        process.standardOutput = pipe
        process.standardError = Pipe()
        
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            if let xml = String(data: data, encoding: .utf8) {
                extractedText = cleanDocxXML(xml)
            }
        } catch {
            print("Failed to extract docx XML: \(error)")
        }
        
        if extractedText.isEmpty {
            extractedText = "Word Document: \(title)"
        }
        
        let words = extractedText.split { $0.isWhitespace || $0.isNewline }
        let preview = String(extractedText.prefix(320))
        let sections = parseHeadersAndBody(from: extractedText)
        let videos = detectVideoUrls(in: extractedText)
        
        return ParsedDoc(
            title: title,
            content: extractedText,
            previewText: preview,
            filePath: savedPath,
            docUrl: nil,
            docExtension: "docx",
            fileSizeBytes: fileSize,
            wordCount: words.count,
            pageCount: max(1, words.count / 350),
            isGoogleDoc: false,
            headerCount: sections.headers.count,
            bodyParagraphCount: sections.body.count,
            headers: sections.headers,
            bodyParagraphs: sections.body,
            thumbnailPath: thumbnailPath,
            mediaPaths: mediaPaths,
            videoUrls: videos
        )
    }
    
    private func parsePlainTextFile(at url: URL, title: String, ext: String, savedPath: String, fileSize: Int) -> ParsedDoc {
        var text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        if text.isEmpty {
            text = (try? String(contentsOf: url, encoding: .isoLatin1)) ?? ""
        }
        
        let words = text.split { $0.isWhitespace || $0.isNewline }
        let preview = String(text.prefix(320))
        let sections = parseHeadersAndBody(from: text)
        let videos = detectVideoUrls(in: text)
        
        // Extract any image markdown links: ![alt](path)
        var mediaPaths: [String] = []
        let imgPattern = "!\\[.*?\\]\\((.*?)\\)"
        if let regex = try? NSRegularExpression(pattern: imgPattern, options: []) {
            let nsStr = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsStr.length))
            for match in matches {
                if match.numberOfRanges > 1 {
                    let imgPath = nsStr.substring(with: match.range(at: 1))
                    mediaPaths.append(imgPath)
                }
            }
        }
        
        return ParsedDoc(
            title: title,
            content: text,
            previewText: preview,
            filePath: savedPath,
            docUrl: nil,
            docExtension: ext.isEmpty ? "txt" : ext,
            fileSizeBytes: fileSize,
            wordCount: words.count,
            pageCount: max(1, words.count / 400),
            isGoogleDoc: false,
            headerCount: sections.headers.count,
            bodyParagraphCount: sections.body.count,
            headers: sections.headers,
            bodyParagraphs: sections.body,
            thumbnailPath: mediaPaths.first,
            mediaPaths: mediaPaths,
            videoUrls: videos
        )
    }
    
    private func parseWebURL(url: URL) -> ParsedDoc {
        let urlString = url.absoluteString
        let isGDoc = urlString.contains("docs.google.com")
        
        var title = "Google Document"
        if let docIdMatch = urlString.range(of: "/d/([a-zA-Z0-9_-]+)", options: .regularExpression) {
            let id = urlString[docIdMatch].replacingOccurrences(of: "/d/", with: "")
            title = "Google Doc (\(id.prefix(8)))"
        }
        
        let content = """
        Google Document: \(title)
        URL: \(urlString)
        """
        
        let sections = parseHeadersAndBody(from: content)
        let videos = detectVideoUrls(in: urlString)
        
        return ParsedDoc(
            title: title,
            content: content,
            previewText: "Google Docs · \(urlString)",
            filePath: nil,
            docUrl: urlString,
            docExtension: "gdoc",
            fileSizeBytes: 0,
            wordCount: 0,
            pageCount: 1,
            isGoogleDoc: isGDoc,
            headerCount: sections.headers.count,
            bodyParagraphCount: sections.body.count,
            headers: sections.headers,
            bodyParagraphs: sections.body,
            thumbnailPath: nil,
            mediaPaths: [],
            videoUrls: videos
        )
    }
    
    func parseHeadersAndBody(from text: String) -> (headers: [String], body: [String]) {
        let lines = text.components(separatedBy: .newlines)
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
    
    func detectVideoUrls(in text: String) -> [String] {
        var urls: [String] = []
        let pattern = "(https?://(www\\.)?(youtube\\.com|youtu\\.be|vimeo\\.com|loom\\.com)/[^\\s\"'<>]+)|(https?://[^\\s\"'<>]+\\.(mp4|mov|webm|m4v))"
        if let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) {
            let nsStr = text as NSString
            let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: nsStr.length))
            for match in matches {
                urls.append(nsStr.substring(with: match.range))
            }
        }
        return urls
    }
    
    func convertDocxHeadingsToMarkdown(xml: String) -> String {
        let pPattern = "<w:p[\\s>][\\s\\S]*?</w:p>"
        guard let pRegex = try? NSRegularExpression(pattern: pPattern) else { return xml }
        let nsXml = xml as NSString
        let matches = pRegex.matches(in: xml, range: NSRange(location: 0, length: nsXml.length))
        
        var result = xml
        for match in matches.reversed() {
            let pXml = nsXml.substring(with: match.range)
            var prefix = ""
            if pXml.contains("w:val=\"Heading1\"") || pXml.contains("w:val=\"Title\"") {
                prefix = "# "
            } else if pXml.contains("w:val=\"Heading2\"") || pXml.contains("w:val=\"Subtitle\"") {
                prefix = "## "
            } else if pXml.contains("w:val=\"Heading3\"") {
                prefix = "### "
            } else if pXml.contains("w:val=\"Heading4\"") {
                prefix = "#### "
            }
            
            if !prefix.isEmpty {
                if let tRange = pXml.range(of: "<w:t[^>]*>", options: .regularExpression) {
                    var modifiedP = pXml
                    modifiedP.insert(contentsOf: prefix, at: tRange.upperBound)
                    result = (result as NSString).replacingCharacters(in: match.range, with: modifiedP)
                }
            }
        }
        return result
    }
    
    func convertDocxTablesToMarkdown(xml: String) -> String {
        let tblPattern = "<w:tbl[\\s>][\\s\\S]*?</w:tbl>"
        guard let tblRegex = try? NSRegularExpression(pattern: tblPattern) else { return xml }
        let trRegex = try! NSRegularExpression(pattern: "<w:tr[\\s>][\\s\\S]*?</w:tr>")
        let tcRegex = try! NSRegularExpression(pattern: "<w:tc[\\s>][\\s\\S]*?</w:tc>")
        let tRegex = try! NSRegularExpression(pattern: "<w:t[^>]*>([\\s\\S]*?)</w:t>")
        
        let nsXml = xml as NSString
        let matches = tblRegex.matches(in: xml, range: NSRange(location: 0, length: nsXml.length))
        guard !matches.isEmpty else { return xml }
        
        var result = xml
        for match in matches.reversed() {
            let tblXml = nsXml.substring(with: match.range)
            let nsTbl = tblXml as NSString
            let trMatches = trRegex.matches(in: tblXml, range: NSRange(location: 0, length: nsTbl.length))
            
            var rows: [[String]] = []
            for trMatch in trMatches {
                let trXml = nsTbl.substring(with: trMatch.range)
                let nsTr = trXml as NSString
                let tcMatches = tcRegex.matches(in: trXml, range: NSRange(location: 0, length: nsTr.length))
                
                var cells: [String] = []
                for tcMatch in tcMatches {
                    let tcXml = nsTr.substring(with: tcMatch.range)
                    let nsTc = tcXml as NSString
                    let tMatches = tRegex.matches(in: tcXml, range: NSRange(location: 0, length: nsTc.length))
                    var cellText = ""
                    for tMatch in tMatches {
                        cellText += nsTc.substring(with: tMatch.range(at: 1))
                    }
                    cells.append(cellText.replacingOccurrences(of: "\n", with: " ").trimmingCharacters(in: .whitespacesAndNewlines))
                }
                if cells.contains(where: { !$0.isEmpty }) {
                    rows.append(cells)
                }
            }
            
            if let firstRow = rows.first, !rows.isEmpty {
                let maxCols = rows.map { $0.count }.max() ?? firstRow.count
                guard maxCols > 0 else { continue }
                
                var out = "\n\n| "
                out += (0..<maxCols).map { i in i < firstRow.count ? firstRow[i] : "" }.joined(separator: " | ")
                out += " |\n| "
                out += (0..<maxCols).map { _ in "---" }.joined(separator: " | ")
                out += " |\n"
                
                for row in rows.dropFirst() {
                    out += "| "
                    out += (0..<maxCols).map { i in i < row.count ? row[i] : "" }.joined(separator: " | ")
                    out += " |\n"
                }
                out += "\n"
                
                result = (result as NSString).replacingCharacters(in: match.range, with: out)
            }
        }
        return result
    }
    
    private func cleanDocxXML(_ xml: String) -> String {
        let xmlWithHeadings = convertDocxHeadingsToMarkdown(xml: xml)
        let xmlWithTables = convertDocxTablesToMarkdown(xml: xmlWithHeadings)
        var text = xmlWithTables.replacingOccurrences(of: "</w:p>", with: "\n\n")
        text = text.replacingOccurrences(of: "<w:br/>", with: "\n")
        text = text.replacingOccurrences(of: "<w:tab/>", with: "\t")
        text = text.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "&amp;", with: "&")
        text = text.replacingOccurrences(of: "&lt;", with: "<")
        text = text.replacingOccurrences(of: "&gt;", with: ">")
        text = text.replacingOccurrences(of: "&quot;", with: "\"")
        text = text.replacingOccurrences(of: "&apos;", with: "'")
        
        while text.contains("\n\n\n") {
            text = text.replacingOccurrences(of: "\n\n\n", with: "\n\n")
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
