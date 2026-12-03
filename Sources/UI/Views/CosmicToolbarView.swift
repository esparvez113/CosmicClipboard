import SwiftUI

struct CosmicToolbarView: View {
    @EnvironmentObject var store: ClipboardStore
    @Namespace private var tabNamespace
    
    private func countForTab(_ tab: ContentTab) -> Int {
        switch tab {
        case .allTypes: return store.items.count
        case .text: return store.items.filter { $0.type == .text || $0.type == .url || $0.type == .table }.count
        case .images: return store.items.filter { $0.type == .image }.count
        case .docs: return store.items.filter { $0.type == .doc }.count
        }
    }
    
    var body: some View {
        HStack(spacing: 0) {
            // Category Filter Section (Left)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 5) {
                    ForEach(ContentTab.allCases, id: \.self) { tab in
                        let isSelected = store.selectedTab == tab
                        let count = countForTab(tab)
                        
                        Button(action: {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                                store.selectedTab = tab
                            }
                        }) {
                            HStack(spacing: 4) {
                                tabIcon(for: tab, isSelected: isSelected)
                                
                                if count > 0 {
                                    Text("\(count)")
                                        .font(CosmicFonts.mono(size: 10))
                                        .foregroundColor(isSelected ? CosmicTheme.textPrimary : CosmicTheme.textMuted.opacity(0.7))
                                }
                            }
                            .padding(.horizontal, count > 0 ? 8 : 7)
                            .frame(height: 26)
                            .foregroundColor(isSelected ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
                            .background(
                                Group {
                                    if isSelected {
                                        Capsule()
                                            .fill(CosmicTheme.bgElevated)
                                            .matchedGeometryEffect(id: "activeTabCapsule", in: tabNamespace)
                                            .shadow(color: Color.black.opacity(0.12), radius: 3, x: 0, y: 1)
                                    } else {
                                        Capsule()
                                            .fill(CosmicTheme.bgHover)
                                    }
                                }
                            )
                        }
                        .buttonStyle(.plain)
                        .help(tabTooltip(for: tab))
                    }
                }
            }
            
            Spacer(minLength: 6)
            
            // Search Icon & Dark/Light Mode Toggle (Aligned on Right)
            HStack(spacing: 6) {
                if store.isSearchExpanded || !store.searchText.isEmpty {
                    // Inline Expanded Search Field
                    HStack(spacing: 5) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundColor(CosmicTheme.textMuted)
                        
                        TextField("Search...", text: $store.searchText)
                            .textFieldStyle(.plain)
                            .font(CosmicFonts.regular(size: 11))
                            .foregroundColor(CosmicTheme.textPrimary)
                        
                        Button(action: {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                                store.searchText = ""
                                store.isSearchExpanded = false
                            }
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 10))
                                .foregroundColor(CosmicTheme.textMuted)
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 7)
                    .frame(width: 104, height: 26)
                    .background(CosmicTheme.bgElevated)
                    .clipShape(Capsule())
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                } else {
                    // Search Icon Button
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                            store.isSearchExpanded = true
                        }
                    }) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundColor(CosmicTheme.textSecondary)
                            .frame(width: 26, height: 26)
                            .background(
                                Circle()
                                    .fill(CosmicTheme.bgHover)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Search clips (⌘F)")
                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                }
                
                // Dark / Light Mode Toggle Button
                Button(action: {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                        store.toggleAppearance()
                    }
                }) {
                    Image(systemName: store.isDarkMode ? "moon.fill" : "sun.max.fill")
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundColor(store.isDarkMode ? Color(hex: 0x5C8DEF) : Color(hex: 0xF59E0B))
                        .frame(width: 26, height: 26)
                        .background(
                            Circle()
                                    .fill(CosmicTheme.bgHover)
                        )
                }
                .buttonStyle(.plain)
                .help(store.isDarkMode ? "Switch to Light Mode" : "Switch to Dark Mode")
            }
            .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(CosmicTheme.bgBase)
        .overlay(
            Divider().background(CosmicTheme.borderNormal),
            alignment: .bottom
        )
    }
    
    private func tabTooltip(for tab: ContentTab) -> String {
        switch tab {
        case .allTypes: return "All Types"
        case .text: return "Text Clips"
        case .images: return "Images"
        case .docs: return "Documents"
        }
    }
    
    @ViewBuilder
    private func tabIcon(for tab: ContentTab, isSelected: Bool) -> some View {
        switch tab {
        case .allTypes:
            Image(systemName: "sparkles")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(isSelected ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
        case .text:
            Image(systemName: "text.alignleft")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(isSelected ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
        case .images:
            Image(systemName: "photo")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(isSelected ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
        case .docs:
            Image(systemName: "doc.text")
                .font(.system(size: 11.5, weight: .medium))
                .foregroundColor(isSelected ? CosmicTheme.textPrimary : CosmicTheme.textMuted)
        }
    }
}
