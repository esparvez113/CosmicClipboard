import SwiftUI
import UniformTypeIdentifiers

struct CosmicClipboardListView: View {
    @EnvironmentObject var store: ClipboardStore
    
    private var isDocsDropTargeted: Bool {
        store.isDocsDropTargeted
    }
    
    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMMM d"
        return formatter
    }()
    
    private var formattedDateString: String {
        Self.dateFormatter.string(from: Date())
    }
    
    private var textClips: [ClipboardItem] {
        store.filteredItems.filter { $0.type == .text || $0.type == .url || $0.type == .table }
    }
    
    private var headingClips: [ClipboardItem] {
        textClips.filter { $0.isHeading }
    }
    
    private var bodyClips: [ClipboardItem] {
        textClips.filter { !$0.isHeading }
    }
    
    private var imageClips: [ClipboardItem] {
        store.filteredItems.filter { $0.type == .image }
    }
    
    private var docClips: [ClipboardItem] {
        store.items.filter { $0.type == .doc }
    }
    
    private var displayedDocs: [ClipboardItem] {
        if case .docItem(let docId) = store.selectedDestination {
            return docClips.filter { $0.id == docId }
        }
        return docClips
    }
    
    var body: some View {
        ScrollView(.vertical, showsIndicators: true) {
            VStack(alignment: .leading, spacing: 18) {
                // Minimal Timeline & Sort Header
                HStack {
                    HStack(spacing: 6) {
                        Text("TODAY")
                            .font(CosmicFonts.semiBold(size: 10))
                            .tracking(0.5)
                            .foregroundColor(CosmicTheme.textSecondary)
                        
                        Text("·  \(formattedDateString)")
                            .font(CosmicFonts.regular(size: 10))
                            .foregroundColor(CosmicTheme.textMuted)
                    }
                    
                    Spacer()
                    
                    // Sort order dropdown
                    Menu {
                        ForEach(SortOption.allCases, id: \.self) { option in
                            Button(action: {
                                withAnimation {
                                    store.sortOption = option
                                }
                            }) {
                                HStack {
                                    Text(option.rawValue)
                                    if store.sortOption == option {
                                        Image(systemName: "checkmark")
                                    }
                                }
                            }
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundColor(CosmicTheme.textSecondary)
                            .frame(width: 24, height: 24)
                            .background(Color.white.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(Color.white.opacity(0.06), lineWidth: 1)
                            )
                    }
                    .menuStyle(.borderlessButton)
                    .help("Sort & Filter: \(store.sortOption.rawValue)")
                    .fixedSize()
                }
                .frame(height: 18)
                
                if store.filteredItems.isEmpty {
                    emptyStateView
                } else {
                    switch store.selectedTab {
                    case .allTypes:
                        allTypesContent
                    case .text:
                        textContent
                    case .images:
                        imagesContent
                    case .docs:
                        docsContent
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.top, 14)
            .padding(.bottom, 54)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
    
    // MARK: - Card Renderer with Drag & Drop
    @ViewBuilder
    private func renderCard(for item: ClipboardItem) -> some View {
        Group {
            switch item.type {
            case .text, .url:
                if item.isHeading {
                    TextHeadingCard(item: item)
                } else {
                    TextBodyCard(item: item)
                }
            case .image:
                ImageCard(item: item)
            case .doc:
                DocCard(item: item)
            case .table:
                TextBodyCard(item: item)
            }
        }
        .onDrag {
            store.isDraggingInternalCard = true
            return item.createDragItemProvider()
        }
    }
    
    // MARK: - ALL TYPES Section Layout
    private var allTypesContent: some View {
        VStack(spacing: 10) {
            ForEach(store.filteredItems) { item in
                renderCard(for: item)
            }
        }
    }
    
    // MARK: - Tab Specific Contents
    private var textContent: some View {
        VStack(spacing: 10) {
            ForEach(textClips) { item in
                renderCard(for: item)
            }
        }
    }
    
    private var imagesContent: some View {
        Group {
            if store.windowWidth >= 480 {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                    ForEach(imageClips) { item in
                        renderCard(for: item)
                    }
                }
            } else {
                VStack(spacing: 12) {
                    ForEach(imageClips) { item in
                        renderCard(for: item)
                    }
                }
            }
        }
    }
    
    private var docsContent: some View {
        VStack(spacing: 12) {
            // If a specific document is filtered from the sidebar, show filter banner
            if case .docItem(let docId) = store.selectedDestination,
               let doc = store.items.first(where: { $0.id == docId }) {
                HStack(spacing: 8) {
                    Image(systemName: doc.isGoogleDoc ? "doc.text.fill" : "doc.fill")
                        .font(.system(size: 11))
                        .foregroundColor(Color(red: 0.26, green: 0.52, blue: 0.96))
                    
                    Text("Filtered: \(doc.title)")
                        .font(CosmicFonts.medium(size: 11))
                        .foregroundColor(CosmicTheme.textSecondary)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    Button(action: {
                        withAnimation {
                            store.selectedDestination = .docsFolder
                        }
                    }) {
                        Text("Show all docs")
                            .font(CosmicFonts.medium(size: 10))
                            .foregroundColor(CosmicTheme.textPrimary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.06))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.02))
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            
            if docClips.isEmpty {
                // Interactive Drag & Drop target for Google Docs and files
                VStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(Color(red: 0.26, green: 0.52, blue: 0.96).opacity(isDocsDropTargeted ? 0.25 : 0.12))
                            .frame(width: 58, height: 58)
                        
                        Image(systemName: "doc.badge.plus")
                            .font(.system(size: 24, weight: .medium))
                            .foregroundColor(Color(red: 0.26, green: 0.52, blue: 0.96))
                    }
                    .padding(.top, 24)
                    
                    VStack(spacing: 5) {
                        Text("Drag & drop Google Docs here")
                            .font(CosmicFonts.semiBold(size: 14))
                            .foregroundColor(CosmicTheme.textPrimary)
                        
                        Text("Drop .gdoc files, links, PDFs, Word docs or markdown")
                            .font(CosmicFonts.regular(size: 11))
                            .foregroundColor(CosmicTheme.textMuted)
                    }
                    
                    Button(action: openDocumentPicker) {
                        HStack(spacing: 6) {
                            Image(systemName: "plus.circle.fill")
                                .font(.system(size: 12))
                            Text("Browse Files...")
                                .font(CosmicFonts.medium(size: 11))
                        }
                        .foregroundColor(CosmicTheme.textPrimary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(CosmicTheme.bgElevated)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(CosmicTheme.borderHover, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                    .padding(.bottom, 22)
                }
                .frame(maxWidth: .infinity)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isDocsDropTargeted ? Color(red: 0.26, green: 0.52, blue: 0.96).opacity(0.08) : Color.white.opacity(0.02))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .stroke(
                            isDocsDropTargeted ? Color(red: 0.26, green: 0.52, blue: 0.96) : Color.white.opacity(0.1),
                            style: StrokeStyle(lineWidth: isDocsDropTargeted ? 2 : 1.5, dash: isDocsDropTargeted ? [] : [6, 4])
                        )
                )
                .padding(.vertical, 6)
            } else {
                // Sleek top drop zone banner
                HStack(spacing: 8) {
                    Image(systemName: "arrow.down.doc")
                        .font(.system(size: 12))
                        .foregroundColor(Color(red: 0.26, green: 0.52, blue: 0.96))
                    
                    Text("Drop Google Doc or document files here")
                        .font(CosmicFonts.regular(size: 11))
                        .foregroundColor(CosmicTheme.textSecondary)
                    
                    Spacer()
                    
                    Button(action: openDocumentPicker) {
                        Text("Browse...")
                            .font(CosmicFonts.medium(size: 10))
                            .foregroundColor(CosmicTheme.textMuted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.05))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
                .frame(height: 38)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isDocsDropTargeted ? Color(red: 0.26, green: 0.52, blue: 0.96).opacity(0.12) : Color.white.opacity(0.02))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(
                            isDocsDropTargeted ? Color(red: 0.26, green: 0.52, blue: 0.96) : Color.white.opacity(0.08),
                            style: StrokeStyle(lineWidth: 1, dash: [4, 4])
                        )
                )
                
                // Document cards with full preview & copy content support
                ForEach(displayedDocs) { doc in
                    renderCard(for: doc)
                }
            }
        }
        .onDrop(of: [.fileURL, .url, .utf8PlainText, .plainText], isTargeted: $store.isDocsDropTargeted) { providers in
            if store.isDraggingInternalCard || providers.contains(where: { $0.hasItemConformingToTypeIdentifier(CosmicDragConstants.internalItemUTI) }) {
                store.isDraggingInternalCard = false
                return false
            }
            return handleDrop(providers: providers)
        }
    }
    
    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        if store.isDraggingInternalCard || providers.contains(where: { $0.hasItemConformingToTypeIdentifier(CosmicDragConstants.internalItemUTI) }) {
            store.isDraggingInternalCard = false
            return false
        }
        var handled = false
        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    if let url = url {
                        if url.path.contains("CosmicClipboard/docs") || url.path.contains("CosmicClipboard/images") {
                            return
                        }
                        Task { @MainActor in
                            store.handleDroppedFile(url: url)
                        }
                    }
                }
                handled = true
            } else if provider.hasItemConformingToTypeIdentifier(UTType.url.identifier) {
                _ = provider.loadObject(ofClass: URL.self) { url, _ in
                    if let url = url {
                        if url.isFileURL && (url.path.contains("CosmicClipboard/docs") || url.path.contains("CosmicClipboard/images")) {
                            return
                        }
                        Task { @MainActor in
                            store.handleDroppedFile(url: url)
                        }
                    }
                }
                handled = true
            } else if provider.hasItemConformingToTypeIdentifier(UTType.plainText.identifier) {
                _ = provider.loadObject(ofClass: String.self) { string, _ in
                    if let string = string {
                        Task { @MainActor in
                            store.importDocumentFromTextOrUrl(string: string)
                        }
                    }
                }
                handled = true
            }
        }
        return handled
    }
    
    private func openDocumentPicker() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.canChooseFiles = true
        panel.allowedContentTypes = [
            UTType.pdf,
            UTType.plainText,
            UTType.text,
            UTType.rtf,
            UTType.data,
            UTType(filenameExtension: "gdoc") ?? .data,
            UTType(filenameExtension: "docx") ?? .data
        ]
        
        if panel.runModal() == .OK {
            for url in panel.urls {
                store.importDocument(from: url)
            }
        }
    }
    
    // MARK: - Minimal Section Header
    private func sectionHeader(title: String, count: Int, viewAllAction: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(CosmicFonts.medium(size: 13))
                .foregroundColor(CosmicTheme.textPrimary)
            
            Text("\(count)")
                .font(CosmicFonts.mono(size: 10))
                .foregroundColor(CosmicTheme.textMuted)
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(Color.white.opacity(0.04))
                .clipShape(Capsule())
            
            Spacer()
            
            Button(action: viewAllAction) {
                HStack(spacing: 2) {
                    Text("View all")
                        .font(CosmicFonts.medium(size: 11))
                    
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9))
                }
                .foregroundColor(CosmicTheme.textMuted)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
            }
            .buttonStyle(.plain)
        }
        .frame(height: 22)
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 24))
                .foregroundColor(CosmicTheme.textMuted)
                .padding(.top, 40)
            
            if !store.searchText.isEmpty {
                Text("No results for \"\(store.searchText)\"")
                    .font(CosmicFonts.medium(size: 13))
                    .foregroundColor(CosmicTheme.textPrimary)
                
                Button(action: {
                    withAnimation {
                        store.searchText = ""
                        store.isSearchExpanded = false
                    }
                }) {
                    Text("Clear filter")
                        .font(CosmicFonts.medium(size: 11))
                        .foregroundColor(CosmicTheme.textSecondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.05))
                        .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            } else if store.selectedDestination == .pinned {
                Text("No pinned clips")
                    .font(CosmicFonts.medium(size: 13))
                    .foregroundColor(CosmicTheme.textPrimary)
                
                Button(action: {
                    withAnimation {
                        store.selectedDestination = .all
                    }
                }) {
                    Text("Show all clips")
                        .font(CosmicFonts.medium(size: 11))
                        .foregroundColor(CosmicTheme.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(CosmicTheme.bgElevated)
                        .clipShape(Capsule())
                        .overlay(
                            Capsule()
                                .stroke(CosmicTheme.borderHover, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            } else {
                Text("No clips found")
                    .font(CosmicFonts.medium(size: 13))
                    .foregroundColor(CosmicTheme.textPrimary)
                
                Text("Copy text, links, or images to view them here.")
                    .font(CosmicFonts.regular(size: 12))
                    .foregroundColor(CosmicTheme.textMuted)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
