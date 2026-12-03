import SwiftUI
import AppKit

struct CosmicTitleBarView: View {
    @EnvironmentObject var store: ClipboardStore
    
    var body: some View {
        HStack(spacing: 0) {
            // Pass-through area for macOS standard Close, Minimize, and Zoom buttons
            Color.clear
                .frame(width: 78, height: 46)
            
            // Middle draggable space
            WindowDragView()
                .frame(minWidth: 10, maxWidth: .infinity, maxHeight: .infinity)
            
            // Clean macOS-standard Title Bar Controls (Screenshot, Smart Minimize, Pin)
            HStack(spacing: 6) {
                    // Screenshot tool button (⌘⇧0)
                    Button(action: {
                        ScreenCaptureController.shared.startCapture(store: store)
                    }) {
                        Image(systemName: "camera.viewfinder")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(CosmicTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(CosmicTheme.bgHover)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Take Screenshot (⌘⇧0)")
                    
                    // Screen Recorder tool button (⌘⇧9)
                    Button(action: {
                        ScreenRecorderController.shared.startSetup(store: store)
                    }) {
                        Image(systemName: "record.circle")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color.red.opacity(0.85))
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(CosmicTheme.bgHover)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Record Screen (⌘⇧9)")
                    
                    // Standalone Color Picker tool button
                    Button(action: {
                        ScreenCaptureController.shared.startColorPicker(store: store)
                    }) {
                        Image(systemName: "eyedropper.halffull")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color(hex: 0xA78BFA))
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(CosmicTheme.bgHover)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Pick Color from Screen")
                    
                    // Standalone Text Extractor OCR tool button (⌘⇧T)
                    Button(action: {
                        ScreenCaptureController.shared.startTextExtractor(store: store)
                    }) {
                        Image(systemName: "text.viewfinder")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color(hex: 0xC084FC))
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(CosmicTheme.bgHover)
                            )
                    }
                    .buttonStyle(.plain)
                    .help("Extract Text from Screen (\(store.settings.textExtractorShortcut.displayString))")
                    
                    // Smart Minimize toggle button
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                            store.isSmartMinimizeEnabled.toggle()
                            WindowManager.shared.handleSmartMinimizeToggled(enabled: store.isSmartMinimizeEnabled)
                            store.showToast(store.isSmartMinimizeEnabled ? "Smart Minimize Enabled" : "Smart Minimize Disabled")
                        }
                    }) {
                        Image(systemName: "arrow.right.to.line")
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundColor(store.isSmartMinimizeEnabled ? CosmicTheme.accentBlue : CosmicTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(store.isSmartMinimizeEnabled ? CosmicTheme.accentBlue.opacity(0.18) : CosmicTheme.bgHover)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(store.isSmartMinimizeEnabled ? "Smart Minimize: Enabled (Auto-docks on click outside)" : "Smart Minimize: Disabled")
                    
                    // Pin / Keep on top button
                    Button(action: {
                        withAnimation(.spring(response: 0.25, dampingFraction: 0.75)) {
                            store.isPinnedWindow.toggle()
                            updateWindowLevel()
                        }
                    }) {
                        Image(systemName: store.isPinnedWindow ? "pin.fill" : "pin")
                            .font(.system(size: 13, weight: .medium))
                            .foregroundColor(store.isPinnedWindow ? CosmicTheme.accentGold : CosmicTheme.textSecondary)
                            .rotationEffect(.degrees(store.isPinnedWindow ? 0 : 45))
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(store.isPinnedWindow ? CosmicTheme.accentGold.opacity(0.18) : CosmicTheme.bgHover)
                            )
                    }
                    .buttonStyle(.plain)
                    .help(store.isPinnedWindow ? "Always on Top is On" : "Pin Always on Top")
                }
                .fixedSize(horizontal: true, vertical: false)
                .padding(.trailing, 12)
            }
            .frame(height: 46)
        .background(CosmicTheme.bgTitleBar)
        .overlay(
            Divider().background(CosmicTheme.borderNormal),
            alignment: .bottom
        )
    }
    
    private func updateWindowLevel() {
        WindowManager.shared.window?.level = store.isPinnedWindow ? .floating : .normal
        store.showToast(store.isPinnedWindow ? "Window Pinned on Top" : "Window Unpinned")
    }
}
