import SwiftUI
import AppKit
import PDFKit

struct FullScreenPreviewModal: View {
    let item: ClipboardItem
    @EnvironmentObject var store: ClipboardStore
    
    private var isPdf: Bool {
        item.isPdf
    }
    
    private var isImage: Bool {
        item.type == .image
    }
    
    private var isDoc: Bool {
        item.type == .doc
    }
    
    private var badgeColor: Color {
        if item.isGoogleDoc {
            return Color(red: 0.26, green: 0.52, blue: 0.96)
        }
        let ext = item.docExtension?.lowercased() ?? ""
        switch ext {
        case "pdf": return Color(red: 0.92, green: 0.26, blue: 0.21)
        case "docx", "doc": return Color(red: 0.17, green: 0.44, blue: 0.85)
        case "swift", "py", "js", "ts", "json", "html", "css": return Color(red: 0.98, green: 0.55, blue: 0.16)
        case "csv", "tsv": return Color(red: 0.13, green: 0.77, blue: 0.52)
        default: return CosmicTheme.accentBlue
        }
    }
    
    var body: some View {
        ZStack {
            // Darkened frosted backdrop
            Color.black.opacity(0.75)
                .ignoresSafeArea()
                .onTapGesture {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.fullScreenPreviewItem = nil
                    }
                }
            
            // Full Screen Modal Box
            VStack(spacing: 0) {
                // Top Modal Bar
                HStack(spacing: 8) {
                    // Type Badge
                    HStack(spacing: 4) {
                        Image(systemName: fileIconName)
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(badgeColor)
                        Text(item.docExtension?.uppercased() ?? item.type.displayName.uppercased())
                            .font(CosmicFonts.semiBold(size: 9.5))
                            .foregroundColor(badgeColor)
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(badgeColor.opacity(0.12))
                    .clipShape(Capsule())
                    .layoutPriority(1)
                    
                    // Title
                    Text(item.title)
                        .font(CosmicFonts.semiBold(size: 13))
                        .foregroundColor(CosmicTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .layoutPriority(0)
                    
                    Spacer(minLength: 4)
                    
                    // Segmented view switcher for PDF
                    if isPdf {
                        HStack(spacing: 2) {
                            Button(action: { store.fullScreenPdfMode = 0 }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "doc.viewfinder")
                                        .font(.system(size: 10))
                                    Text("Doc")
                                        .font(CosmicFonts.medium(size: 11))
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(store.fullScreenPdfMode == 0 ? CosmicTheme.bgElevated : Color.clear)
                                .foregroundColor(store.fullScreenPdfMode == 0 ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .help("PDF Visual Document View")
                            
                            Button(action: { store.fullScreenPdfMode = 1 }) {
                                HStack(spacing: 4) {
                                    Image(systemName: "text.alignleft")
                                        .font(.system(size: 10))
                                    Text("Text")
                                        .font(CosmicFonts.medium(size: 11))
                                }
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(store.fullScreenPdfMode == 1 ? CosmicTheme.bgElevated : Color.clear)
                                .foregroundColor(store.fullScreenPdfMode == 1 ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                            }
                            .buttonStyle(.plain)
                            .help("Extracted Text & Tables")
                        }
                        .padding(2)
                        .background(Color.white.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .fixedSize(horizontal: true, vertical: false)
                        .layoutPriority(1)
                    }
                    
                    // Copy button
                    Button(action: {
                        if isPdf {
                            store.copyDocumentText(item)
                        } else {
                            store.copyItem(item)
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "doc.on.doc.fill")
                                .font(.system(size: 10))
                            Text(isPdf ? "Copy All Text" : "Copy")
                                .font(CosmicFonts.medium(size: 11))
                        }
                        .foregroundColor(CosmicTheme.textPrimary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(CosmicTheme.bgElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .fixedSize(horizontal: true, vertical: false)
                    .layoutPriority(1)
                    
                    // Close button (esc)
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.fullScreenPreviewItem = nil
                        }
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 17))
                            .foregroundColor(CosmicTheme.textMuted)
                    }
                    .buttonStyle(.plain)
                    .help("Close (Esc)")
                    .layoutPriority(1)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(CosmicTheme.bgTitleBar)
                .overlay(Divider().background(CosmicTheme.borderNormal), alignment: .bottom)
                
                // Modal Content Area
                contentBody
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                // Bottom Status Bar
                HStack(spacing: 12) {
                    if let path = item.filePath {
                        Text(path)
                            .font(CosmicFonts.mono(size: 10))
                            .foregroundColor(CosmicTheme.textMuted)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    } else {
                        Text("\(item.content.count) characters · \(item.formattedRelativeTime)")
                            .font(CosmicFonts.mono(size: 10))
                            .foregroundColor(CosmicTheme.textMuted)
                    }
                    
                    Spacer()
                    
                    if let filePath = item.filePath, FileManager.default.fileExists(atPath: filePath) {
                        Button("Reveal in Finder") {
                            NSWorkspace.shared.selectFile(filePath, inFileViewerRootedAtPath: "")
                        }
                        .font(CosmicFonts.medium(size: 11))
                        .buttonStyle(.plain)
                        .foregroundColor(CosmicTheme.textSecondary)
                        
                        Button("Open in Default App") {
                            NSWorkspace.shared.open(URL(fileURLWithPath: filePath))
                        }
                        .font(CosmicFonts.medium(size: 11))
                        .buttonStyle(.plain)
                        .foregroundColor(CosmicTheme.accentBlue)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(CosmicTheme.bgTitleBar)
                .overlay(Divider().background(CosmicTheme.borderNormal), alignment: .top)
            }
            .frame(maxWidth: 880, maxHeight: 620)
            .background(CosmicTheme.bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(CosmicTheme.borderHover, lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.4), radius: 24, x: 0, y: 12)
            .padding(10)
        }
    }
    
    @ViewBuilder
    private var contentBody: some View {
        if isPdf, let path = item.filePath, FileManager.default.fileExists(atPath: path), store.fullScreenPdfMode == 0 {
            CosmicPDFViewer(url: URL(fileURLWithPath: path), fullText: item.content)
                .background(Color.black.opacity(0.2))
        } else if isImage, let path = item.imagePath, let img = NSImage(contentsOfFile: path) {
            ScrollView([.horizontal, .vertical]) {
                Image(nsImage: img)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(16)
            }
            .background(Color.black.opacity(0.3))
        } else if item.isGenericBinaryFile, let path = item.filePath {
            genericFileView(filePath: path)
        } else if item.isCodeOrDataFile {
            // Code or Data file monospace view
            ScrollView([.horizontal, .vertical], showsIndicators: true) {
                Text(item.content)
                    .font(CosmicFonts.mono(size: 12))
                    .foregroundColor(CosmicTheme.textPrimary)
                    .lineSpacing(3.5)
                    .textSelection(.enabled)
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(CosmicTheme.bgBase)
        } else {
            // Document / PDF Extracted Text / Markdown Mode with header tags & copy buttons!
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(modalSections) { section in
                        modalSectionRowView(section)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(CosmicTheme.bgBase)
            .onAppear {
                NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    // 51 is Backspace / Delete
                    if event.keyCode == 51, let selectedId = store.selectedDocSectionId {
                        if let sec = modalSections.first(where: { $0.id == selectedId }) {
                            store.deleteDocumentSection(item: item, sectionId: sec.id, sectionText: sec.text)
                            return nil
                        }
                    }
                    return event
                }
            }
        }
    }
    
    private var modalSections: [DocumentSectionItem] {
        let rawText = item.content.isEmpty ? item.previewText : item.content
        return DocumentSectionCache.shared.sections(for: item.id.uuidString, rawText: rawText)
    }
    
    @ViewBuilder
    private func modalSectionRowView(_ section: DocumentSectionItem) -> some View {
        if section.isTable {
            modalTableRowView(section)
        } else {
            let isSectionCopied = store.copiedSectionId == section.id
            let isSelected = store.selectedDocSectionId == section.id
            
            HStack(alignment: .lastTextBaseline, spacing: 8) {
                if let level = section.headerLevel {
                    Text(section.cleanText)
                        .font(.system(size: level.fontSize + 1.0, weight: .bold))
                        .lineSpacing(3)
                        .foregroundColor(CosmicTheme.textPrimary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(0)
                    
                    // Header tag indicator placed next to text, at the end of the sentence
                    Text(level.tag)
                        .font(.system(size: 9.5, weight: .bold, design: .rounded))
                        .foregroundColor(level.tagColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2.5)
                        .background(level.tagColor.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .layoutPriority(1)
                } else {
                    Text(section.text)
                        .font(CosmicFonts.regular(size: 13))
                        .lineSpacing(4)
                        .foregroundColor(isSelected ? CosmicTheme.textPrimary : CosmicTheme.textSecondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(0)
                }
                
                Spacer(minLength: 8)
                
                HStack(spacing: 5) {
                    // Trash / Delete line button
                    if isSelected {
                        Button(action: {
                            store.deleteDocumentSection(item: item, sectionId: section.id, sectionText: section.text)
                        }) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(CosmicTheme.accentRose)
                                .frame(width: 22, height: 22)
                                .background(CosmicTheme.accentRose.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .help("Delete this line (Backspace)")
                    }
                    
                    // Copy button
                    Button(action: {
                        store.copyDocumentSection(text: section.cleanText, sectionId: section.id)
                    }) {
                        Image(systemName: isSectionCopied ? "checkmark" : "square.on.square")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(isSectionCopied ? CosmicTheme.successGreen : CosmicTheme.textMuted.opacity(0.85))
                            .frame(width: 22, height: 22)
                            .background(isSectionCopied ? CosmicTheme.successGreen.opacity(0.12) : Color.white.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                    }
                    .help("Copy this section")
                    
                    // Drag and Drop handle
                    Image(systemName: "hand.raised")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(CosmicTheme.textMuted.opacity(0.85))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                        .contentShape(Rectangle())
                        .onHover { hovering in
                            if hovering { NSCursor.openHand.push() } else { NSCursor.pop() }
                        }
                        .onDrag {
                            let provider = NSItemProvider(object: section.cleanText as NSString)
                            provider.registerDataRepresentation(forTypeIdentifier: CosmicDragConstants.internalItemUTI, visibility: .ownProcess) { completion in
                                completion(section.id.data(using: .utf8), nil)
                                return nil
                            }
                            return provider
                        }
                        .help("Drag text block into fields")
                }
                .layoutPriority(1)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, section.isHeader ? 6 : 4)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? CosmicTheme.accentBlue.opacity(0.10) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isSelected ? CosmicTheme.accentBlue.opacity(0.4) : Color.clear, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.easeInOut(duration: 0.15)) {
                    if store.selectedDocSectionId == section.id {
                        store.selectedDocSectionId = nil
                    } else {
                        store.selectedDocSectionId = section.id
                    }
                }
            }
        }
    }
    
    @ViewBuilder
    private func modalTableRowView(_ section: DocumentSectionItem) -> some View {
        let isTableCopied = store.copiedSectionId == section.id
        let isSelected = store.selectedDocSectionId == section.id
        
        VStack(alignment: .leading, spacing: 0) {
            // Header Bar
            HStack(spacing: 0) {
                ForEach(Array(section.tableHeaders.enumerated()), id: \.offset) { colIdx, header in
                    if colIdx > 0 {
                        Rectangle()
                            .fill(Color.white.opacity(0.18))
                            .frame(width: 1)
                    }
                    Text(header)
                        .font(CosmicFonts.semiBold(size: 12.5))
                        .foregroundColor(CosmicTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                HStack(spacing: 6) {
                    if isSelected {
                        Button(action: {
                            store.deleteDocumentSection(item: item, sectionId: section.id, sectionText: section.text)
                        }) {
                            Image(systemName: "trash.fill")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundColor(CosmicTheme.accentRose)
                                .frame(width: 22, height: 22)
                                .background(CosmicTheme.accentRose.opacity(0.12))
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        }
                        .buttonStyle(.plain)
                        .help("Delete this table (Backspace)")
                    }
                    
                    Button(action: {
                        let tsv = DocumentSectionParser.formatTableAsText(headers: section.tableHeaders, rows: section.tableRows)
                        store.copyDocumentSection(text: tsv, sectionId: section.id)
                    }) {
                        Image(systemName: isTableCopied ? "checkmark" : "square.on.square")
                            .font(.system(size: 12, weight: .regular))
                            .foregroundColor(isTableCopied ? CosmicTheme.successGreen : CosmicTheme.textMuted.opacity(0.85))
                            .frame(width: 22, height: 22)
                            .background(isTableCopied ? CosmicTheme.successGreen.opacity(0.12) : Color.white.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("Copy table")
                    
                    Image(systemName: "hand.raised")
                        .font(.system(size: 11.5, weight: .regular))
                        .foregroundColor(CosmicTheme.textMuted.opacity(0.85))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .contentShape(Rectangle())
                        .onHover { hovering in
                            if hovering { NSCursor.openHand.push() } else { NSCursor.pop() }
                        }
                        .onDrag {
                            let tsv = DocumentSectionParser.formatTableAsText(headers: section.tableHeaders, rows: section.tableRows)
                            let provider = NSItemProvider(object: tsv as NSString)
                            provider.registerDataRepresentation(forTypeIdentifier: CosmicDragConstants.internalItemUTI, visibility: .ownProcess) { completion in
                                completion(section.id.data(using: .utf8), nil)
                                return nil
                            }
                            return provider
                        }
                        .help("Drag table into spreadsheet or Sanity")
                }
                .padding(.trailing, 10)
            }
            .background(Color.white.opacity(0.06))
            
            Rectangle()
                .fill(Color.white.opacity(0.18))
                .frame(height: 1)
            
            // Rows
            ForEach(Array(section.tableRows.enumerated()), id: \.offset) { rIdx, row in
                if rIdx > 0 {
                    Rectangle()
                        .fill(Color.white.opacity(0.12))
                        .frame(height: 1)
                }
                HStack(spacing: 0) {
                    ForEach(Array(row.enumerated()), id: \.offset) { cIdx, cell in
                        if cIdx > 0 {
                            Rectangle()
                                .fill(Color.white.opacity(0.12))
                                .frame(width: 1)
                        }
                        Text(cell)
                            .font(CosmicFonts.regular(size: 12))
                            .foregroundColor(CosmicTheme.textSecondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .background(rIdx % 2 == 1 ? Color.white.opacity(0.02) : Color.clear)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(isSelected ? CosmicTheme.accentBlue.opacity(0.7) : Color.white.opacity(0.16), lineWidth: isSelected ? 1.5 : 1)
        )
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(isSelected ? CosmicTheme.accentBlue.opacity(0.06) : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.15)) {
                if store.selectedDocSectionId == section.id {
                    store.selectedDocSectionId = nil
                } else {
                    store.selectedDocSectionId = section.id
                }
            }
        }
    }
    
    private func genericFileView(filePath: String) -> some View {
        let icon = NSWorkspace.shared.icon(forFile: filePath)
        let attrs = (try? FileManager.default.attributesOfItem(atPath: filePath)) ?? [:]
        let size = (attrs[.size] as? Int) ?? item.fileSizeBytes
        let formattedSize = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
        let modDate = (attrs[.modificationDate] as? Date) ?? Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .long
        dateFormatter.timeStyle = .medium
        
        return VStack(spacing: 20) {
            Spacer()
            
            Image(nsImage: icon)
                .resizable()
                .frame(width: 80, height: 80)
                .shadow(color: Color.black.opacity(0.25), radius: 8, x: 0, y: 4)
            
            VStack(spacing: 6) {
                Text(item.title)
                    .font(CosmicFonts.semiBold(size: 16))
                    .foregroundColor(CosmicTheme.textPrimary)
                
                Text("\(item.docExtension?.uppercased() ?? "FILE") · \(formattedSize)")
                    .font(CosmicFonts.mono(size: 12))
                    .foregroundColor(CosmicTheme.textMuted)
            }
            
            VStack(spacing: 8) {
                infoRow(label: "Location", value: filePath)
                infoRow(label: "Modified", value: dateFormatter.string(from: modDate))
                infoRow(label: "Size", value: "\(formattedSize) (\(size.formatted()) bytes)")
            }
            .padding(14)
            .background(CosmicTheme.bgElevated)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .frame(maxWidth: 500)
            
            Spacer()
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func infoRow(label: String, value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(CosmicFonts.medium(size: 11))
                .foregroundColor(CosmicTheme.textMuted)
                .frame(width: 70, alignment: .leading)
            Text(value)
                .font(CosmicFonts.mono(size: 11))
                .foregroundColor(CosmicTheme.textPrimary)
                .lineLimit(2)
                .truncationMode(.middle)
            Spacer()
        }
    }
    
    private var fileIconName: String {
        if isPdf { return "doc.richtext.fill" }
        if isImage { return "photo.fill" }
        if item.isDocx { return "doc.text.fill" }
        if item.isGoogleDoc { return "doc.text.fill" }
        if item.isCodeOrDataFile { return "chevron.left.forwardslash.chevron.right" }
        return "doc.fill"
    }
}
