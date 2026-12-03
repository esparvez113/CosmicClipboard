import SwiftUI
import AppKit

enum HeaderLevel: String, CaseIterable, Codable {
    case h1 = "H1"
    case h2 = "H2"
    case h3 = "H3"
    case h4 = "H4"
    
    var tag: String {
        return rawValue
    }
    
    var fontSize: CGFloat {
        switch self {
        case .h1: return 15.5
        case .h2: return 14.0
        case .h3: return 13.0
        case .h4: return 12.0
        }
    }
    
    var tagColor: Color {
        switch self {
        case .h1: return Color(hex: 0x5e9eff) // Vibrant Blue
        case .h2: return Color(hex: 0xa78bfa) // Soft Violet
        case .h3: return Color(hex: 0x38bdf8) // Sky Cyan
        case .h4: return Color(hex: 0x94a3b8) // Slate Gray
        }
    }
}

struct DocumentSectionItem: Identifiable, Equatable {
    let id: String
    let text: String
    let cleanText: String
    let isHeader: Bool
    let headerLevel: HeaderLevel?
    let isTable: Bool
    let tableHeaders: [String]
    let tableRows: [[String]]
    
    init(
        id: String,
        text: String,
        cleanText: String,
        isHeader: Bool,
        headerLevel: HeaderLevel?,
        isTable: Bool,
        tableHeaders: [String],
        tableRows: [[String]]
    ) {
        self.id = id
        self.text = text
        self.cleanText = cleanText
        self.isHeader = isHeader
        self.headerLevel = headerLevel
        self.isTable = isTable
        self.tableHeaders = tableHeaders
        self.tableRows = tableRows
    }
}

struct DocumentSectionParser {
    private static let spaceRegex = try? NSRegularExpression(pattern: "\\s{2,}")
    static func parseHeaderInfo(from trimmed: String) -> (level: HeaderLevel, clean: String)? {
        if trimmed.hasPrefix("#### ") || trimmed.hasPrefix("####") {
            let clean = trimmed.replacingOccurrences(of: "^#{4}\\s*", with: "", options: .regularExpression)
            return (.h4, clean)
        } else if trimmed.hasPrefix("### ") || trimmed.hasPrefix("###") {
            let clean = trimmed.replacingOccurrences(of: "^#{3}\\s*", with: "", options: .regularExpression)
            return (.h3, clean)
        } else if trimmed.hasPrefix("## ") || trimmed.hasPrefix("##") {
            let clean = trimmed.replacingOccurrences(of: "^#{2}\\s*", with: "", options: .regularExpression)
            return (.h2, clean)
        } else if trimmed.hasPrefix("# ") || trimmed.hasPrefix("#") {
            let clean = trimmed.replacingOccurrences(of: "^#+\\s*", with: "", options: .regularExpression)
            return (.h1, clean)
        } else if trimmed.lowercased().hasPrefix("title:") {
            return (.h1, trimmed)
        } else if trimmed.lowercased().hasPrefix("heading:") || trimmed.lowercased().hasPrefix("overview:") {
            return (.h2, trimmed)
        } else if trimmed.lowercased().hasPrefix("template example:") || trimmed.lowercased().hasPrefix("closing cta:") {
            return (.h4, trimmed)
        } else if trimmed.count < 75 && !trimmed.hasSuffix(".") && !trimmed.hasSuffix(",") && !trimmed.hasSuffix(";") && !trimmed.hasPrefix("-") && !trimmed.hasPrefix("•") && (trimmed == trimmed.capitalized || trimmed == trimmed.uppercased() || trimmed.contains(":")) {
            return (.h3, trimmed)
        }
        return nil
    }
    
    static func parseSections(itemId: String, rawText: String) -> [DocumentSectionItem] {
        let blocks = rawText.components(separatedBy: "\n\n")
        var result: [DocumentSectionItem] = []
        
        for (idx, block) in blocks.enumerated() {
            let trimmed = block.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            
            let lines = trimmed.components(separatedBy: .newlines)
            let cleanLines = lines.map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
            
            // 1. Check if this block is a Markdown Table (with pipes and optional separator)
            if cleanLines.count >= 2 && cleanLines[0].contains("|") {
                let hasSeparator = cleanLines.count >= 2 && cleanLines[1].contains("---")
                let headerLine = cleanLines[0]
                let headers = headerLine.split(separator: "|")
                    .map { String($0).trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                
                if headers.count >= 2 {
                    var rows: [[String]] = []
                    let dataLines = hasSeparator ? Array(cleanLines.dropFirst(2)) : Array(cleanLines.dropFirst(1))
                    for line in dataLines {
                        let cells = line.split(separator: "|")
                            .map { String($0).trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }
                        if !cells.isEmpty {
                            rows.append(cells)
                        }
                    }
                    
                    if !rows.isEmpty {
                        result.append(DocumentSectionItem(
                            id: "\(itemId)_tbl_\(idx)",
                            text: trimmed,
                            cleanText: trimmed,
                            isHeader: false,
                            headerLevel: nil,
                            isTable: true,
                            tableHeaders: headers,
                            tableRows: rows
                        ))
                        continue
                    }
                }
            }
            
            // 2. Check if this block is a Tab-Separated or Multi-space Table (e.g. from Google Docs / Excel / PDF)
            if cleanLines.count >= 2 {
                var parsedRows: [[String]] = []
                
                for line in cleanLines {
                    var cells: [String] = []
                    if line.contains("\t") {
                        cells = line.components(separatedBy: "\t")
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }
                    } else if let regex = Self.spaceRegex {
                        let range = NSRange(location: 0, length: line.utf16.count)
                        let modified = regex.stringByReplacingMatches(in: line, options: [], range: range, withTemplate: "\t")
                        cells = modified.components(separatedBy: "\t")
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }
                    }
                    if cells.count >= 2 {
                        parsedRows.append(cells)
                    }
                }
                
                // If all (or at least 2) lines have 2 or more columns of consistent column counts
                if parsedRows.count >= 2 && parsedRows.count == cleanLines.count {
                    let headers = parsedRows[0]
                    let rows = Array(parsedRows.dropFirst())
                    result.append(DocumentSectionItem(
                        id: "\(itemId)_tbl_\(idx)",
                        text: trimmed,
                        cleanText: trimmed,
                        isHeader: false,
                        headerLevel: nil,
                        isTable: true,
                        tableHeaders: headers,
                        tableRows: rows
                    ))
                    continue
                }
            }
            
            if lines.count > 1 && lines.contains(where: { $0.hasPrefix("#") || $0.lowercased().hasPrefix("title:") || $0.lowercased().hasPrefix("heading:") }) {
                for (subIdx, line) in lines.enumerated() {
                    let subTrimmed = line.trimmingCharacters(in: .whitespaces)
                    guard !subTrimmed.isEmpty else { continue }
                    let hdr = parseHeaderInfo(from: subTrimmed)
                    result.append(DocumentSectionItem(
                        id: "\(itemId)_\(idx)_\(subIdx)",
                        text: subTrimmed,
                        cleanText: hdr?.clean ?? subTrimmed,
                        isHeader: hdr != nil,
                        headerLevel: hdr?.level,
                        isTable: false,
                        tableHeaders: [],
                        tableRows: []
                    ))
                }
            } else {
                let hdr = parseHeaderInfo(from: trimmed)
                result.append(DocumentSectionItem(
                    id: "\(itemId)_\(idx)",
                    text: trimmed,
                    cleanText: hdr?.clean ?? trimmed,
                    isHeader: hdr != nil,
                    headerLevel: hdr?.level,
                    isTable: false,
                    tableHeaders: [],
                    tableRows: []
                ))
            }
        }
        
        if result.isEmpty && !rawText.isEmpty {
            result.append(DocumentSectionItem(
                id: "\(itemId)_0",
                text: rawText,
                cleanText: rawText,
                isHeader: false,
                headerLevel: nil,
                isTable: false,
                tableHeaders: [],
                tableRows: []
            ))
        }
        return result
    }
    
    static func formatTableAsText(headers: [String], rows: [[String]]) -> String {
        var result = headers.joined(separator: "\t") + "\n"
        for row in rows {
            result += row.joined(separator: "\t") + "\n"
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
