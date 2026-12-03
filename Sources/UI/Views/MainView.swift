import SwiftUI
import UniformTypeIdentifiers

struct MainView: View {
    @EnvironmentObject var store: ClipboardStore
    
    private var isWindowDropTargeted: Bool {
        store.isWindowDropTargeted
    }
    
    var body: some View {
        ZStack(alignment: .topLeading) {
            // Clean, minimal macOS obsidian canvas
            CosmicTheme.bgBase.ignoresSafeArea()
            
            VStack(spacing: 0) {
                // Window Title Bar
                CosmicTitleBarView()
                
                // Main Content
                VStack(spacing: 0) {
                    if store.isSettingsOpen {
                        CosmicSettingsView()
                            .transition(.opacity)
                    } else {
                        // Toolbar (Segmented Tabs + Search Icon + Dark/Light Toggle)
                        CosmicToolbarView()
                        
                        // Scrollable Cards List
                        CosmicClipboardListView()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            
            // Floating Liquid Glass Settings Button in Bottom-Left Corner
            if !store.isSettingsOpen {
                VStack {
                    Spacer()
                    HStack {
                        liquidGlassSettingsButton
                            .padding(.leading, 14)
                            .padding(.bottom, 14)
                        Spacer()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                .transition(.scale(scale: 0.85).combined(with: .opacity))
                .zIndex(50)
            }
            
            // Full Screen Preview Modal Overlay
            if let previewItem = store.fullScreenPreviewItem {
                FullScreenPreviewModal(item: previewItem)
                    .transition(.opacity.combined(with: .scale(scale: 0.98)))
                    .zIndex(100)
            }
            
            // Minimalist Toast Notification Overlay
            if let toast = store.toastMessage {
                VStack {
                    Spacer()
                    ToastView(message: toast)
                        .padding(.bottom, 22)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.92).combined(with: .opacity).combined(with: .move(edge: .bottom)),
                            removal: .opacity.combined(with: .scale(scale: 0.96))
                        ))
                }
                .animation(.spring(response: 0.3, dampingFraction: 0.75), value: store.toastMessage)
                .zIndex(200)
            }
        }
        .frame(minWidth: 320, maxWidth: .infinity, minHeight: 440, maxHeight: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(isWindowDropTargeted ? Color(red: 0.26, green: 0.52, blue: 0.96) : CosmicTheme.borderNormal, lineWidth: isWindowDropTargeted ? 2 : 1)
        )
        .onDrop(of: [.fileURL, .url], isTargeted: $store.isWindowDropTargeted) { providers in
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
                }
            }
            return handled
        }
        .ignoresSafeArea()
        .preferredColorScheme(store.isDarkMode ? .dark : .light)
    }
    
    // MARK: - Liquid Glass Settings Button
    @ViewBuilder
    private var liquidGlassSettingsButton: some View {
        Button(action: {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.8)) {
                store.isSettingsOpen.toggle()
            }
        }) {
            ZStack {
                // Liquid glass refraction / blur background
                Circle()
                    .fill(Color(hex: 0x1E1E24).opacity(0.82))
                    .background(
                        Circle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        Color.white.opacity(0.24),
                                        Color.white.opacity(0.05)
                                    ],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                    )
                    .shadow(color: Color.black.opacity(0.4), radius: 8, x: 0, y: 3)
                
                // Liquid glass specular border highlight
                Circle()
                    .stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.42),
                                Color.white.opacity(0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                
                Image(systemName: "gearshape")
                    .font(.system(size: 13.5, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.92))
            }
            .frame(width: 32, height: 32)
        }
        .buttonStyle(.plain)
        .help("Preferences (,)")
    }
}
