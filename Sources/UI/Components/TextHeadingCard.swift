import SwiftUI

struct TextHeadingCard: View {
    let item: ClipboardItem
    @EnvironmentObject var store: ClipboardStore
    
    private var isHovered: Bool {
        store.hoveredCardId == item.id
    }
    
    private var isCopiedRecently: Bool {
        store.recentlyCopiedId == item.id
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Header metadata
            HStack(spacing: 8) {
                AppBadgeView(
                    appName: item.sourceAppName.isEmpty ? "Cosmic" : item.sourceAppName,
                    bundleId: item.sourceAppBundleId,
                    iconSize: 13
                )
                
                Text("·  \(item.formattedRelativeTime)")
                    .font(CosmicFonts.regular(size: 11))
                    .foregroundColor(CosmicTheme.textMuted)
                
                Spacer()
                
                if item.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10))
                        .foregroundColor(CosmicTheme.accentGold)
                }
                
                // Full Screen Preview button
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.fullScreenPreviewItem = item
                    }
                }) {
                    Image(systemName: "viewfinder")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(isHovered ? CosmicTheme.textSecondary : CosmicTheme.textMuted.opacity(0.4))
                        .frame(width: 22, height: 22)
                        .background(
                            Circle()
                                .fill(isHovered ? Color.white.opacity(0.06) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .help("Full screen preview")
                
                // Pin action
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                        store.togglePin(item)
                    }
                }) {
                    Image(systemName: item.isPinned ? "pin.slash.fill" : "pin")
                        .font(.system(size: 11))
                        .foregroundColor(item.isPinned ? CosmicTheme.accentGold : (isHovered ? CosmicTheme.textSecondary : CosmicTheme.textMuted.opacity(0.4)))
                        .frame(width: 22, height: 22)
                        .background(
                            Circle()
                                .fill(isHovered ? Color.white.opacity(0.06) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .help(item.isPinned ? "Unpin clip" : "Pin to top")
                
                // Delete action (✕)
                Button(action: {
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                        store.deleteItem(item)
                    }
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundColor(isHovered ? CosmicTheme.textSecondary : CosmicTheme.textMuted.opacity(0.4))
                        .frame(width: 22, height: 22)
                        .background(
                            Circle()
                                .fill(isHovered ? Color.white.opacity(0.08) : Color.clear)
                        )
                }
                .buttonStyle(.plain)
                .help("Delete clip")
            }
            .frame(height: 16)
            
            // Headline text & Copy button
            HStack(alignment: .center, spacing: 14) {
                Text(item.content)
                    .font(CosmicFonts.medium(size: 17))
                    .foregroundColor(CosmicTheme.textPrimary)
                    .lineLimit(2)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                // Copy Action Button
                Button(action: {
                    store.copyItem(item)
                }) {
                    ZStack {
                        if isCopiedRecently {
                            HStack(spacing: 4) {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("Copied")
                                    .font(CosmicFonts.medium(size: 11))
                            }
                            .foregroundColor(CosmicTheme.successGreen)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(CosmicTheme.successGreen.opacity(0.12))
                            .clipShape(Capsule())
                        } else {
                            AssetIcon(
                                name: "copy",
                                size: 15,
                                color: isHovered ? CosmicTheme.textPrimary : CosmicTheme.textMuted
                            )
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(isHovered ? Color.white.opacity(0.08) : Color.white.opacity(0.03))
                            )
                        }
                    }
                }
                .buttonStyle(.plain)
                .help("Copy to clipboard")
            }
        }
        .frame(minWidth: 0, maxWidth: .infinity)
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(isHovered ? CosmicTheme.bgCardHover : CosmicTheme.bgCard)
        )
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
            Button("Copy") { store.copyItem(item) }
            Button("Paste Directly") { store.pasteDirectly(item: item) }
            Button(item.isPinned ? "Unpin" : "Pin to Top") { store.togglePin(item) }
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
