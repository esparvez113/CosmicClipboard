import SwiftUI
import AppKit

struct DocCard: View {
    let item: ClipboardItem
    @EnvironmentObject var store: ClipboardStore
    
    private var isHovered: Bool {
        store.hoveredDocId == item.id
    }
    
    private var isExpanded: Bool {
        store.expandedDocId == item.id
    }
    
    private var justCopiedLink: Bool {
        store.justCopiedDocLinkId == item.id
    }
    
    private var isCopied: Bool {
        store.recentlyCopiedId == item.id
    }
    
    private var isGoogleDoc: Bool {
        item.isGoogleDoc
    }
    
    private var badgeColor: Color {
        if isGoogleDoc {
            return Color(red: 0.26, green: 0.52, blue: 0.96) // Google Blue #4285F4
        }
        let ext = item.docExtension?.lowercased() ?? ""
        switch ext {
        case "pdf":
            return Color(red: 0.92, green: 0.26, blue: 0.21) // PDF Red
        case "docx", "doc":
            return Color(red: 0.17, green: 0.44, blue: 0.85) // Word Blue
        case "md", "markdown":
            return Color(red: 0.20, green: 0.78, blue: 0.65) // Mint
        default:
            return CosmicTheme.textSecondary
        }
    }
    
    private var badgeText: String {
        if isGoogleDoc {
            return "Google Doc"
        }
        let ext = item.docExtension?.uppercased() ?? "DOC"
        return ext.isEmpty ? "DOC" : ext
    }
    
    private var badgeIcon: String {
        if isGoogleDoc {
            return "doc.text.fill"
        }
        let ext = item.docExtension?.lowercased() ?? ""
        switch ext {
        case "pdf": return "doc.richtext.fill"
        case "docx", "doc": return "doc.text.fill"
        default: return "doc.fill"
        }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // MARK: - Header
            HStack(alignment: .center, spacing: 8) {
                // Document type badge
                HStack(spacing: 5) {
                    Image(systemName: badgeIcon)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(badgeColor)
                    
                    Text(badgeText)
                        .font(CosmicFonts.semiBold(size: 10))
                        .foregroundColor(badgeColor)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(badgeColor.opacity(0.12))
                .clipShape(Capsule())
                
                // Document title
                Text(item.title)
                    .font(CosmicFonts.medium(size: 13))
                    .foregroundColor(CosmicTheme.textPrimary)
                    .lineLimit(1)
                
                Spacer(minLength: 4)
                
                // Timestamp
                if !store.isSqueezed {
                    Text(item.formattedRelativeTime)
                        .font(CosmicFonts.regular(size: 11))
                        .foregroundColor(CosmicTheme.textMuted)
                }
                
                // Full Screen Preview button
                if !store.isSqueezed {
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.fullScreenPreviewItem = item
                        }
                    }) {
                        Image(systemName: "viewfinder")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(CosmicTheme.textMuted)
                            .frame(width: 22, height: 22)
                            .background(Color.white.opacity(0.04))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Full screen preview")
                }
                
                // Pin button
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        store.togglePin(item)
                    }
                }) {
                    Image(systemName: item.isPinned ? "pin.fill" : "pin")
                        .font(.system(size: 11))
                        .foregroundColor(item.isPinned ? CosmicTheme.accentGold : CosmicTheme.textMuted)
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(item.isPinned ? 0.08 : 0.03))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help(item.isPinned ? "Unpin document" : "Pin document")
                
                // Delete button
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        store.deleteItem(item)
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(CosmicTheme.textMuted)
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.04))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Delete document")
            }
            
            // MARK: - Metadata Bar
            HStack(spacing: 8) {
                if item.effectiveWordCount > 0 {
                    HStack(spacing: 3) {
                        Image(systemName: "character.book.closed")
                            .font(.system(size: 10))
                        Text("\(item.effectiveWordCount) words")
                            .font(CosmicFonts.mono(size: 10))
                    }
                    .foregroundColor(CosmicTheme.textMuted)
                }
                
                if item.effectivePageCount > 1 {
                    Text("·")
                        .foregroundColor(CosmicTheme.textMuted)
                    HStack(spacing: 3) {
                        Image(systemName: "doc")
                            .font(.system(size: 10))
                        Text("\(item.effectivePageCount) pages")
                            .font(CosmicFonts.mono(size: 10))
                    }
                    .foregroundColor(CosmicTheme.textMuted)
                }
                
                if !item.formattedDocFileSize.isEmpty {
                    Text("·")
                        .foregroundColor(CosmicTheme.textMuted)
                    Text(item.formattedDocFileSize)
                        .font(CosmicFonts.mono(size: 10))
                        .foregroundColor(CosmicTheme.textMuted)
                }
                
                if let urlStr = item.docUrl, !urlStr.isEmpty {
                    Text("·")
                        .foregroundColor(CosmicTheme.textMuted)
                    HStack(spacing: 3) {
                        Image(systemName: "link")
                            .font(.system(size: 9))
                        Text("Google Docs Link")
                            .font(CosmicFonts.regular(size: 10))
                    }
                    .foregroundColor(badgeColor.opacity(0.85))
                }
            }
            .padding(.horizontal, 2)
            
            // MARK: - Full Document Preview Box
            VStack(alignment: .leading, spacing: 8) {
                if isExpanded {
                    if item.isPdf, let path = item.filePath, FileManager.default.fileExists(atPath: path) {
                        let pdfMode = store.docCardPdfMode[item.id] ?? 0
                        
                        VStack(spacing: 6) {
                            // Segmented switcher for PDF in card: PDF View vs Text & Sections
                            HStack {
                                HStack(spacing: 2) {
                                    Button(action: {
                                        store.docCardPdfMode[item.id] = 0
                                    }) {
                                        HStack(spacing: 4) {
                                            Image(systemName: "doc.viewfinder")
                                                .font(.system(size: 10))
                                            Text("PDF View")
                                                .font(CosmicFonts.medium(size: 10))
                                        }
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(pdfMode == 0 ? CosmicTheme.bgElevated : Color.clear)
                                        .foregroundColor(pdfMode == 0 ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
                                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                    
                                    Button(action: {
                                        store.docCardPdfMode[item.id] = 1
                                    }) {
                                        HStack(spacing: 4) {
                                            Image(systemName: "text.alignleft")
                                                .font(.system(size: 10))
                                            Text("Text & Sections")
                                                .font(CosmicFonts.medium(size: 10))
                                        }
                                        .padding(.horizontal, 7)
                                        .padding(.vertical, 3)
                                        .background(pdfMode == 1 ? CosmicTheme.bgElevated : Color.clear)
                                        .foregroundColor(pdfMode == 1 ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
                                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                    }
                                    .buttonStyle(.plain)
                                }
                                .padding(2)
                                .background(Color.white.opacity(0.04))
                                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                                
                                Spacer()
                                
                                Button(action: {
                                    store.copyDocumentText(item)
                                }) {
                                    HStack(spacing: 4) {
                                        Image(systemName: "doc.on.doc")
                                            .font(.system(size: 9))
                                        Text("Copy All Text")
                                            .font(CosmicFonts.medium(size: 10))
                                    }
                                    .foregroundColor(CosmicTheme.accentBlue)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(CosmicTheme.accentBlue.opacity(0.1))
                                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                                }
                                .buttonStyle(.plain)
                                .help("Copy entire PDF text to clipboard")
                            }
                            .padding(.horizontal, 4)
                            .padding(.top, 2)
                            
                            if pdfMode == 0 {
                                CosmicPDFViewer(url: URL(fileURLWithPath: path), fullText: item.content)
                                    .frame(height: 320)
                                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                                    .padding(4)
                            } else {
                                ScrollView(.vertical, showsIndicators: true) {
                                    VStack(alignment: .leading, spacing: 12) {
                                        ForEach(documentSections) { section in
                                            sectionRowView(section)
                                        }
                                    }
                                    .padding(10)
                                }
                                .frame(maxHeight: 280)
                            }
                        }
                    } else if item.isGenericBinaryFile, let path = item.filePath {
                        genericFileInspector(filePath: path)
                    } else {
                        ScrollView(.vertical, showsIndicators: true) {
                            VStack(alignment: .leading, spacing: 12) {
                                ForEach(documentSections) { section in
                                    sectionRowView(section)
                                }
                            }
                            .padding(10)
                        }
                        .frame(maxHeight: 280)
                    }
                } else {
                    if item.isPdf, let path = item.filePath, FileManager.default.fileExists(atPath: path) {
                        // PDF Compact Cover Snippet
                        HStack(spacing: 12) {
                            if let thumb = item.docThumbnailPath,
                               let img = ImageCache.shared.image(for: thumb) {
                                Image(nsImage: img)
                                    .resizable()
                                    .aspectRatio(contentMode: .fit)
                                    .frame(width: 48, height: 62)
                                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            } else {
                                ZStack {
                                    Color.red.opacity(0.12)
                                    Image(systemName: "doc.richtext.fill")
                                        .font(.system(size: 22))
                                        .foregroundColor(Color.red.opacity(0.8))
                                }
                                .frame(width: 48, height: 62)
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            }
                            
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.title)
                                    .font(CosmicFonts.semiBold(size: 13))
                                    .foregroundColor(CosmicTheme.textPrimary)
                                    .lineLimit(1)
                                
                                Text("\(item.effectivePageCount) pages · \(item.formattedDocFileSize)")
                                    .font(CosmicFonts.mono(size: 11))
                                    .foregroundColor(CosmicTheme.textMuted)
                                
                                if let firstSec = documentSections.first, !firstSec.cleanText.isEmpty {
                                    Text(firstSec.cleanText)
                                        .font(CosmicFonts.regular(size: 11))
                                        .foregroundColor(CosmicTheme.textSecondary)
                                        .lineLimit(2)
                                        .textSelection(.enabled)
                                }
                            }
                            Spacer()
                        }
                        .padding(10)
                    } else if item.isGenericBinaryFile, let path = item.filePath {
                        compactGenericFileSnippet(filePath: path)
                    } else {
                        VStack(alignment: .leading, spacing: 12) {
                            let previewList = Array(documentSections.prefix(4))
                            ForEach(previewList) { section in
                                sectionRowView(section)
                            }
                        }
                        .padding(10)
                    }
                }
                
                // Toggle expand/collapse & Full Screen
                HStack {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if store.expandedDocId == item.id {
                                store.expandedDocId = nil
                            } else {
                                store.expandedDocId = item.id
                            }
                        }
                    }) {
                        HStack(spacing: 4) {
                            if isExpanded {
                                Text("Collapse preview")
                                    .font(CosmicFonts.medium(size: 11))
                                Image(systemName: "chevron.up")
                                    .font(.system(size: 9, weight: .bold))
                            } else {
                                Text("Show full preview")
                                    .font(CosmicFonts.medium(size: 11))
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 9, weight: .bold))
                            }
                        }
                        .foregroundColor(badgeColor)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.plain)
                    
                    Spacer()
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.fullScreenPreviewItem = item
                        }
                    }) {
                        HStack(spacing: 4) {
                            Image(systemName: "viewfinder")
                                .font(.system(size: 10, weight: .bold))
                            Text("Full Screen")
                                .font(CosmicFonts.medium(size: 11))
                        }
                        .foregroundColor(CosmicTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Open in full screen preview")
                    .padding(.trailing, 10)
                }
                .padding(.bottom, 2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.025))
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            
            // MARK: - Document Actions Bar
            HStack(spacing: 8) {
                copyContentButton
                
                if let docUrl = item.docUrl, let url = URL(string: docUrl) {
                    copyLinkButton(docUrl: docUrl)
                    openDocButton(url: url)
                } else if let filePath = item.filePath, FileManager.default.fileExists(atPath: filePath) {
                    openFileButton(filePath: filePath)
                    revealInFinderButton(filePath: filePath)
                }
                
                Spacer()
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
        .padding(store.isSqueezed ? 8 : 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isHovered ? CosmicTheme.bgCardHover : CosmicTheme.bgCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(isHovered ? CosmicTheme.borderHover : CosmicTheme.borderNormal, lineWidth: 1)
        )
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                if hovering {
                    store.hoveredDocId = item.id
                } else if store.hoveredDocId == item.id {
                    store.hoveredDocId = nil
                }
            }
        }
        .contextMenu {
            Button("Full Screen Preview") { store.fullScreenPreviewItem = item }
            Button(item.isPdf ? "Copy All PDF Text" : "Copy Document Text") {
                store.copyDocumentText(item)
            }
            if let path = item.filePath {
                Button("Copy File to Pasteboard") {
                    store.copyFileToPasteboard(filePath: path)
                }
            }
            Button("Paste Directly") { store.pasteDirectly(item: item) }
            Button(item.isPinned ? "Unpin" : "Pin to Top") { store.togglePin(item) }
            if let path = item.filePath {
                Button("Reveal in Finder") {
                    NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: "")
                }
            }
            Divider()
            Button("Delete Document", role: .destructive) { store.deleteItem(item) }
        }
        .onAppear {
            NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                // 51 is Backspace / Delete
                if event.keyCode == 51, let selectedId = store.selectedDocSectionId {
                    if let sec = documentSections.first(where: { $0.id == selectedId }) {
                        store.deleteDocumentSection(item: item, sectionId: sec.id, sectionText: sec.text)
                        return nil
                    }
                }
                return event
            }
        }
    }
    
    // MARK: - Subviews for Actions
    @ViewBuilder
    private var copyContentButton: some View {
        Button(action: {
            if item.isPdf {
                store.copyDocumentText(item)
            } else {
                store.copyItem(item)
            }
        }) {
            HStack(spacing: 5) {
                if isCopied {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(CosmicTheme.successGreen)
                    Text("Copied Text")
                        .font(CosmicFonts.medium(size: 11))
                        .foregroundColor(CosmicTheme.successGreen)
                } else {
                    Image(systemName: "doc.on.doc.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundColor(CosmicTheme.textPrimary)
                    Text(item.isPdf ? "Copy PDF Text" : "Copy Content")
                        .font(CosmicFonts.medium(size: 11))
                        .foregroundColor(CosmicTheme.textPrimary)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(isCopied ? CosmicTheme.successGreen.opacity(0.12) : CosmicTheme.bgHover)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .help("Copy all document text to clipboard")
    }
    
    @ViewBuilder
    private func copyLinkButton(docUrl: String) -> some View {
        Button(action: {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(docUrl, forType: .string)
            store.justCopiedDocLinkId = item.id
            store.showToast("Copied doc link to clipboard")
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                if store.justCopiedDocLinkId == item.id {
                    store.justCopiedDocLinkId = nil
                }
            }
        }) {
            HStack(spacing: 4) {
                if justCopiedLink {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10))
                        .foregroundColor(CosmicTheme.successGreen)
                    Text("Link Copied")
                        .font(CosmicFonts.medium(size: 11))
                        .foregroundColor(CosmicTheme.successGreen)
                } else {
                    Image(systemName: "link")
                        .font(.system(size: 10))
                        .foregroundColor(CosmicTheme.textSecondary)
                    Text("Copy Link")
                        .font(CosmicFonts.medium(size: 11))
                        .foregroundColor(CosmicTheme.textSecondary)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(CosmicTheme.bgHover)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    @ViewBuilder
    private func openDocButton(url: URL) -> some View {
        Button(action: {
            NSWorkspace.shared.open(url)
        }) {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 11, weight: .medium))
                Text("Open Doc")
                    .font(CosmicFonts.medium(size: 11))
            }
            .foregroundColor(CosmicTheme.textPrimary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(CosmicTheme.bgHover)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    @ViewBuilder
    private func openFileButton(filePath: String) -> some View {
        Button(action: {
            NSWorkspace.shared.open(URL(fileURLWithPath: filePath))
        }) {
            HStack(spacing: 5) {
                Image(systemName: "arrow.up.right.square")
                    .font(.system(size: 11, weight: .medium))
                Text("Open File")
                    .font(CosmicFonts.medium(size: 11))
            }
            .foregroundColor(CosmicTheme.textPrimary)
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(CosmicTheme.bgHover)
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    @ViewBuilder
    private func revealInFinderButton(filePath: String) -> some View {
        Button(action: {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: filePath)])
        }) {
            Image(systemName: "folder")
                .font(.system(size: 12))
                .foregroundColor(CosmicTheme.textSecondary)
                .frame(width: 28, height: 26)
                .background(CosmicTheme.bgHover)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
        .help("Show in Finder")
    }
    
    private var documentSections: [DocumentSectionItem] {
        let rawText = item.content.isEmpty ? item.previewText : item.content
        return DocumentSectionCache.shared.sections(for: item.id.uuidString, rawText: rawText)
    }
    
    private func formatTableAsText(headers: [String], rows: [[String]]) -> String {
        DocumentSectionParser.formatTableAsText(headers: headers, rows: rows)
    }
    
    @ViewBuilder
    private func tableHeaderCell(_ title: String) -> some View {
        Text(title)
            .font(CosmicFonts.semiBold(size: 12))
            .foregroundColor(CosmicTheme.textPrimary)
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    @ViewBuilder
    private func tableDataCell(_ text: String) -> some View {
        Text(text)
            .font(CosmicFonts.regular(size: 11.5))
            .foregroundColor(CosmicTheme.textSecondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    @ViewBuilder
    private func tableActionButtons(section: DocumentSectionItem, isSelected: Bool, isTableCopied: Bool) -> some View {
        HStack(spacing: 6) {
            if isSelected {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        store.deleteDocumentSection(item: item, sectionId: section.id, sectionText: section.text)
                    }
                }) {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .foregroundColor(CosmicTheme.accentRose)
                        .frame(width: 20, height: 20)
                        .background(CosmicTheme.accentRose.opacity(0.15))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
                .help("Delete table (Backspace ⌫)")
            }
            
            Button(action: {
                let tsv = formatTableAsText(headers: section.tableHeaders, rows: section.tableRows)
                store.copyDocumentSection(text: tsv, sectionId: section.id)
            }) {
                Image(systemName: isTableCopied ? "checkmark" : "square.on.square")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(isTableCopied ? CosmicTheme.successGreen : CosmicTheme.textMuted.opacity(0.85))
                    .frame(width: 20, height: 20)
                    .background(isTableCopied ? CosmicTheme.successGreen.opacity(0.12) : Color.white.opacity(0.04))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Copy table")
            
            // Drag handle for table into Sanity / spreadsheets
            Image(systemName: "hand.raised")
                .font(.system(size: 11, weight: .regular))
                .foregroundColor(CosmicTheme.textMuted.opacity(0.85))
                .frame(width: 20, height: 20)
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .contentShape(Rectangle())
                .onHover { hovering in
                    if hovering { NSCursor.openHand.push() } else { NSCursor.pop() }
                }
                .onDrag {
                    let tsv = formatTableAsText(headers: section.tableHeaders, rows: section.tableRows)
                    let provider = NSItemProvider(object: tsv as NSString)
                    provider.registerDataRepresentation(forTypeIdentifier: CosmicDragConstants.internalItemUTI, visibility: .ownProcess) { completion in
                        completion(section.id.data(using: .utf8), nil)
                        return nil
                    }
                    return provider
                }
                .help("Drag table into spreadsheet or Sanity")
        }
        .padding(.trailing, 8)
    }
    
    @ViewBuilder
    private func tableHeaderBar(_ section: DocumentSectionItem, isSelected: Bool, isTableCopied: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(section.tableHeaders.enumerated()), id: \.offset) { colIdx, header in
                if colIdx > 0 {
                    Rectangle()
                        .fill(Color.white.opacity(0.18))
                        .frame(width: 1)
                }
                tableHeaderCell(header)
            }
            tableActionButtons(section: section, isSelected: isSelected, isTableCopied: isTableCopied)
        }
        .background(Color.white.opacity(0.06))
    }
    
    @ViewBuilder
    private func tableRowsView(_ section: DocumentSectionItem) -> some View {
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
                    tableDataCell(cell)
                }
            }
            .background(rIdx % 2 == 1 ? Color.white.opacity(0.02) : Color.clear)
        }
    }
    
    @ViewBuilder
    private func tableRowView(_ section: DocumentSectionItem) -> some View {
        let isSelected = store.selectedDocSectionId == section.id
        let isTableCopied = store.copiedSectionId == section.id
        
        VStack(alignment: .leading, spacing: 0) {
            tableHeaderBar(section, isSelected: isSelected, isTableCopied: isTableCopied)
            
            Rectangle()
                .fill(Color.white.opacity(0.18))
                .frame(height: 1)
            
            tableRowsView(section)
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(isSelected ? CosmicTheme.accentBlue.opacity(0.8) : Color.white.opacity(0.16), lineWidth: isSelected ? 1.5 : 1)
        )
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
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
    
    @ViewBuilder
    private func sectionRowView(_ section: DocumentSectionItem) -> some View {
        if section.isTable {
            tableRowView(section)
        } else {
            let isSectionCopied = store.copiedSectionId == section.id
            let isSelected = store.selectedDocSectionId == section.id
            
            HStack(alignment: .lastTextBaseline, spacing: 6) {
                if let level = section.headerLevel {
                    Text(section.cleanText)
                        .font(.system(size: level.fontSize, weight: .bold))
                        .lineSpacing(3)
                        .foregroundColor(CosmicTheme.textPrimary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(0)
                    
                    // Header tag indicator placed next to text, at the end of the sentence
                    Text(level.tag)
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundColor(level.tagColor)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(level.tagColor.opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .layoutPriority(1)
                } else {
                    Text(section.text)
                        .font(CosmicFonts.regular(size: 12))
                        .lineSpacing(3.5)
                        .foregroundColor(isSelected ? CosmicTheme.textPrimary : CosmicTheme.textSecondary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(0)
                }
                
                Spacer(minLength: 4)
                
                HStack(spacing: 5) {
                    // Copy button
                    Button(action: {
                        store.copyDocumentSection(text: section.cleanText, sectionId: section.id)
                    }) {
                        Image(systemName: isSectionCopied ? "checkmark" : "square.on.square")
                            .font(.system(size: 11, weight: .regular))
                            .foregroundColor(isSectionCopied ? CosmicTheme.successGreen : CosmicTheme.textMuted.opacity(0.85))
                            .frame(width: 20, height: 20)
                            .background(isSectionCopied ? CosmicTheme.successGreen.opacity(0.12) : Color.white.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        if hovering { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                    }
                    .help("Copy this section")
                    
                    // Drag and Drop handle for Sanity & form fields
                    Image(systemName: "hand.raised")
                        .font(.system(size: 11, weight: .regular))
                        .foregroundColor(CosmicTheme.textMuted.opacity(0.85))
                        .frame(width: 20, height: 20)
                        .background(Color.white.opacity(0.04))
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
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
                    
                    if isSelected {
                        Button(action: {
                            withAnimation(.easeInOut(duration: 0.2)) {
                                store.deleteDocumentSection(item: item, sectionId: section.id, sectionText: section.text)
                            }
                        }) {
                            Image(systemName: "trash")
                                .font(.system(size: 11))
                                .foregroundColor(CosmicTheme.accentRose)
                                .frame(width: 20, height: 20)
                                .background(CosmicTheme.accentRose.opacity(0.15))
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        }
                        .buttonStyle(.plain)
                        .help("Delete this line (Backspace ⌫)")
                    }
                }
                .layoutPriority(1)
            }
            .padding(.horizontal, isSelected ? 6 : 0)
            .padding(.vertical, isSelected ? 4 : (section.isHeader ? 2 : 0))
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? CosmicTheme.accentBlue.opacity(0.10) : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(isSelected ? CosmicTheme.accentBlue.opacity(0.65) : Color.clear, lineWidth: 1)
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
    
    // MARK: - Generic Binary File Helpers
    private func compactGenericFileSnippet(filePath: String) -> some View {
        let icon = NSWorkspace.shared.icon(forFile: filePath)
        let attrs = (try? FileManager.default.attributesOfItem(atPath: filePath)) ?? [:]
        let size = (attrs[.size] as? Int) ?? item.fileSizeBytes
        let formattedSize = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
        
        return HStack(spacing: 12) {
            Image(nsImage: icon)
                .resizable()
                .frame(width: 38, height: 38)
            
            VStack(alignment: .leading, spacing: 3) {
                Text(item.title)
                    .font(CosmicFonts.semiBold(size: 13))
                    .foregroundColor(CosmicTheme.textPrimary)
                    .lineLimit(1)
                
                Text("\(item.docExtension?.uppercased() ?? "FILE") · \(formattedSize)")
                    .font(CosmicFonts.mono(size: 11))
                    .foregroundColor(CosmicTheme.textMuted)
            }
            Spacer()
        }
        .padding(10)
    }
    
    private func genericFileInspector(filePath: String) -> some View {
        let icon = NSWorkspace.shared.icon(forFile: filePath)
        let attrs = (try? FileManager.default.attributesOfItem(atPath: filePath)) ?? [:]
        let size = (attrs[.size] as? Int) ?? item.fileSizeBytes
        let formattedSize = ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
        let modDate = (attrs[.modificationDate] as? Date) ?? Date()
        let dateFormatter = DateFormatter()
        dateFormatter.dateStyle = .medium
        dateFormatter.timeStyle = .short
        
        return VStack(spacing: 12) {
            HStack(spacing: 14) {
                Image(nsImage: icon)
                    .resizable()
                    .frame(width: 48, height: 48)
                
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title)
                        .font(CosmicFonts.semiBold(size: 13))
                        .foregroundColor(CosmicTheme.textPrimary)
                    Text("\(item.docExtension?.uppercased() ?? "FILE") · \(formattedSize)")
                        .font(CosmicFonts.mono(size: 11))
                        .foregroundColor(CosmicTheme.textMuted)
                    Text("Modified: \(dateFormatter.string(from: modDate))")
                        .font(CosmicFonts.regular(size: 10))
                        .foregroundColor(CosmicTheme.textMuted)
                }
                Spacer()
            }
            .padding(store.isSqueezed ? 8 : 12)
            .background(CosmicTheme.bgElevated)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            
            HStack {
                Text(filePath)
                    .font(CosmicFonts.mono(size: 10))
                    .foregroundColor(CosmicTheme.textMuted)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer()
            }
            .padding(.horizontal, 4)
        }
        .padding(10)
    }
}
