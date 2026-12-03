import SwiftUI
import AppKit

struct ImageCard: View {
    let item: ClipboardItem
    @EnvironmentObject var store: ClipboardStore
    
    private var isHovered: Bool {
        store.hoveredCardId == item.id
    }
    
    private var isCopiedRecently: Bool {
        store.recentlyCopiedId == item.id
    }
    
    private var isVideo: Bool {
        item.filePath?.hasSuffix(".mp4") == true || item.content.hasSuffix(".mp4")
    }
    
    private var loadedImage: NSImage? {
        if let path = item.imagePath, let img = ImageCache.shared.thumbnail(for: path) {
            return img
        }
        if let assetPath = Bundle.main.path(forResource: "clipboard-image", ofType: "png", inDirectory: "Assets"),
           let img = ImageCache.shared.image(for: assetPath) {
            return img
        }
        return nil
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Image Preview Area
            ZStack(alignment: .bottomLeading) {
                Color(hex: 0x0a0a0d)
                
                if let nsImage = loadedImage {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(minWidth: 0, maxWidth: .infinity)
                        .frame(height: 125)
                        .clipped()
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "photo")
                            .font(.system(size: 22))
                            .foregroundColor(CosmicTheme.textMuted)
                        Text("Image")
                            .font(CosmicFonts.regular(size: 11))
                            .foregroundColor(CosmicTheme.textMuted)
                    }
                    .frame(minWidth: 0, maxWidth: .infinity)
                    .frame(height: 125)
                }
                
                // Subtle bottom shadow gradient
                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.55)],
                    startPoint: .center,
                    endPoint: .bottom
                )
                
                // Central Play Icon for Video Clips
                if isVideo {
                    Button(action: {
                        if let path = item.filePath ?? (item.content.hasSuffix(".mp4") ? item.content : nil) {
                            NSWorkspace.shared.open(URL(fileURLWithPath: path))
                        }
                    }) {
                        Circle()
                            .fill(Color.black.opacity(0.65))
                            .frame(width: 36, height: 36)
                            .overlay(
                                Image(systemName: "play.fill")
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                    .offset(x: 1)
                            )
                            .overlay(
                                Circle()
                                    .stroke(Color.white.opacity(0.35), lineWidth: 1.5)
                            )
                            .shadow(color: Color.black.opacity(0.4), radius: 4)
                    }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
                }
                
                // Minimal Dimension & Video Capsule
                HStack(spacing: 5) {
                    HStack(spacing: 4) {
                        if isVideo {
                            Image(systemName: "video.fill")
                                .font(.system(size: 8))
                                .foregroundColor(Color.red)
                        }
                        Text(isVideo ? "\(item.imageWidth) × \(item.imageHeight) • MP4" : "\(item.imageWidth) × \(item.imageHeight)")
                            .font(CosmicFonts.mono(size: 9))
                            .foregroundColor(Color.white.opacity(0.85))
                    }
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Color.black.opacity(0.6))
                    .clipShape(Capsule())
                    
                    if let text = item.extractedText, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        HStack(spacing: 3) {
                            Image(systemName: "text.viewfinder")
                                .font(.system(size: 8))
                                .foregroundColor(CosmicTheme.accentPurple)
                            Text("OCR")
                                .font(CosmicFonts.mono(size: 8.5))
                                .foregroundColor(Color.white.opacity(0.9))
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.6))
                        .clipShape(Capsule())
                    }
                    
                    Spacer()
                }
                .padding(8)
                
                // Top-right Close / Delete (✕) button
                VStack {
                    HStack {
                        if item.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 9))
                                .foregroundColor(CosmicTheme.accentGold)
                                .padding(5)
                                .background(Color.black.opacity(0.6))
                                .clipShape(Circle())
                        }
                        
                        Spacer()
                        
                        // Full Screen button
                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                store.fullScreenPreviewItem = item
                            }
                        }) {
                            Image(systemName: "viewfinder")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(Color.white.opacity(0.95))
                                .frame(width: 22, height: 22)
                                .background(Color.black.opacity(0.65))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Full screen preview")
                        
                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                                store.deleteItem(item)
                            }
                        }) {
                            Image(systemName: "xmark")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundColor(Color.white.opacity(0.95))
                                .frame(width: 22, height: 22)
                                .background(Color.black.opacity(0.65))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .help("Delete image clip")
                    }
                    .padding(8)
                    
                    Spacer()
                }
            }
            .frame(minWidth: 0, maxWidth: .infinity)
            .frame(height: 125)
            .clipped()
            .clipShape(
                UnevenRoundedRectangle(
                    topLeadingRadius: 15,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 15,
                    style: .continuous
                )
            )
            
            // Bottom Information Row
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(CosmicFonts.medium(size: 12))
                        .foregroundColor(CosmicTheme.textPrimary)
                        .lineLimit(1)
                    
                    Text("\(item.sourceAppName) · \(item.formattedRelativeTime)")
                        .font(CosmicFonts.regular(size: 10))
                        .foregroundColor(CosmicTheme.textMuted)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                
                // Copy Action Button
                Button(action: {
                    store.copyItem(item)
                }) {
                    ZStack {
                        if isCopiedRecently {
                            Image(systemName: "checkmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(CosmicTheme.successGreen)
                                .frame(width: 24, height: 24)
                                .background(CosmicTheme.successGreen.opacity(0.15))
                                .clipShape(Circle())
                        } else {
                            AssetIcon(
                                name: "copy",
                                size: 14,
                                color: isHovered ? CosmicTheme.textPrimary : CosmicTheme.textMuted
                            )
                            .frame(width: 26, height: 26)
                            .background(
                                Circle()
                                    .fill(isHovered ? Color.white.opacity(0.08) : Color.white.opacity(0.03))
                            )
                        }
                    }
                }
                .buttonStyle(.plain)
                .help("Copy image")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .frame(minWidth: 0, maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(isHovered ? CosmicTheme.bgCardHover : CosmicTheme.bgCard)
        )
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(
                    item.isPinned ? CosmicTheme.borderPinned : (isHovered ? CosmicTheme.borderHover : CosmicTheme.borderNormal),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(isHovered ? 0.25 : 0.08), radius: isHovered ? 10 : 4, x: 0, y: isHovered ? 4 : 2)
        .contentShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .onTapGesture {
            store.copyItem(item)
        }
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.12)) {
                if hovering {
                    store.hoveredCardId = item.id
                } else if store.hoveredCardId == item.id {
                    store.hoveredCardId = nil
                }
            }
        }
        .contextMenu {
            Button("Full Screen Preview") { store.fullScreenPreviewItem = item }
            Button("Copy Image") { store.copyItem(item) }
            Button("Paste Directly") { store.pasteDirectly(item: item) }
            Button(item.isPinned ? "Unpin" : "Pin to Top") { store.togglePin(item) }
            if let path = item.imagePath, let img = NSImage(contentsOfFile: path) {
                Button("Pin to Screen") {
                    FloatingPinController.shared.pin(image: img, cropRect: .zero)
                }
            }
            if let text = item.extractedText, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button("Copy Extracted Text (OCR)") {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(text, forType: .string)
                    store.showToast("Copied OCR text")
                }
            }
            if let qr = item.detectedUrls.first {
                Button(qr.hasPrefix("http") ? "Open QR Link" : "Copy QR Data") {
                    if let url = URL(string: qr), qr.hasPrefix("http") {
                        NSWorkspace.shared.open(url)
                    } else {
                        let pb = NSPasteboard.general
                        pb.clearContents()
                        pb.setString(qr, forType: .string)
                        store.showToast("Copied QR content")
                    }
                }
            }
            if let path = item.imagePath {
                Button("Reveal in Finder") {
                    NSWorkspace.shared.selectFile(path, inFileViewerRootedAtPath: "")
                }
                Button("Open in Preview") {
                    NSWorkspace.shared.open(URL(fileURLWithPath: path))
                }
            }
            Menu("Assign to Collection") {
                Button("None") { store.assignItemToCollection(item: item, collectionId: nil) }
                ForEach(store.collections) { col in
                    Button(col.name) {
                        store.assignItemToCollection(item: item, collectionId: col.id)
                    }
                }
            }
            Divider()
            Button("Delete Clip", role: .destructive) { store.deleteItem(item) }
        }
    }
}
