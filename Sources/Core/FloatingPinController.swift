import SwiftUI
import AppKit

// MARK: - Floating Pinned Screenshot Window
@MainActor
class FloatingPinWindow: NSPanel {
    init(contentRect: NSRect, rootView: some View) {
        super.init(
            contentRect: contentRect,
            styleMask: [.nonactivatingPanel, .titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        self.isFloatingPanel = true
        self.level = .floating
        self.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        self.titleVisibility = .hidden
        self.titlebarAppearsTransparent = true
        self.isMovable = true
        self.isMovableByWindowBackground = true
        self.backgroundColor = .clear
        self.isOpaque = false
        self.hasShadow = true
        self.minSize = NSSize(width: 120, height: 80)
        
        let hosting = NSHostingView(rootView: rootView)
        self.contentView = hosting
    }
    
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

// MARK: - Floating Pin Controller
@MainActor
class FloatingPinController: ObservableObject {
    static let shared = FloatingPinController()
    
    private var pinnedWindows: [UUID: FloatingPinWindow] = [:]
    
    private init() {}
    
    func pin(image: NSImage, cropRect: CGRect) {
        let id = UUID()
        
        // Position window near center or where cropped
        let screen = NSScreen.screens.first(where: { NSPointInRect(NSEvent.mouseLocation, $0.frame) }) ?? NSScreen.main ?? NSScreen.screens.first!
        let maxW = min(image.size.width, screen.frame.width * 0.75)
        let maxH = min(image.size.height, screen.frame.height * 0.75)
        
        let initialRect = NSRect(
            x: screen.visibleFrame.midX - (maxW / 2),
            y: screen.visibleFrame.midY - (maxH / 2),
            width: maxW,
            height: maxH
        )
        
        let view = FloatingPinnedView(id: id, image: image) { [weak self] in
            self?.close(id: id)
        }
        
        let window = FloatingPinWindow(contentRect: initialRect, rootView: view)
        pinnedWindows[id] = window
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
    }
    
    func close(id: UUID) {
        if let win = pinnedWindows.removeValue(forKey: id) {
            win.orderOut(nil)
        }
    }
    
    func closeAll() {
        for (_, win) in pinnedWindows {
            win.orderOut(nil)
        }
        pinnedWindows.removeAll()
    }
}

// MARK: - Floating Pinned State
@MainActor
class FloatingPinViewState: ObservableObject {
    @Published var isHovered: Bool = false
    @Published var opacityLevel: Double = 1.0
}

// MARK: - Floating Pinned View
struct FloatingPinnedView: View {
    let id: UUID
    let image: NSImage
    let onClose: () -> Void
    @ObservedObject var state = FloatingPinViewState()
    
    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Pinned Image
            Image(nsImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .opacity(state.opacityLevel)
            
            // Obsidian Glass Border
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(state.isHovered ? 0.35 : 0.15), lineWidth: 1.5)
            
            // Hover Control Bar
            if state.isHovered {
                HStack(spacing: 6) {
                    // Pin Indicator
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10))
                        .foregroundColor(CosmicTheme.accentGold)
                        .padding(.leading, 4)
                    
                    // Opacity Toggle (100% -> 70% -> 40%)
                    Button(action: {
                        if state.opacityLevel >= 0.95 {
                            state.opacityLevel = 0.70
                        } else if state.opacityLevel >= 0.65 {
                            state.opacityLevel = 0.40
                        } else {
                            state.opacityLevel = 1.0
                        }
                    }) {
                        Text("\(Int(state.opacityLevel * 100))%")
                            .font(CosmicFonts.mono(size: 9.5))
                            .foregroundColor(.white)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Color.white.opacity(0.18))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .help("Toggle transparency")
                    
                    // Copy to Clipboard
                    Button(action: {
                        let pb = NSPasteboard.general
                        pb.clearContents()
                        pb.writeObjects([image])
                        NSSound(named: "Tink")?.play()
                    }) {
                        Image(systemName: "doc.on.doc.fill")
                            .font(.system(size: 10))
                            .foregroundColor(.white)
                            .frame(width: 20, height: 20)
                            .background(Color.white.opacity(0.18))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Copy image")
                    
                    // Close Pin
                    Button(action: {
                        onClose()
                    }) {
                        Image(systemName: "xmark")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundColor(.white)
                            .frame(width: 20, height: 20)
                            .background(CosmicTheme.accentRose.opacity(0.85))
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .help("Unpin window")
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
                .background(Color.black.opacity(0.82))
                .clipShape(Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
                .shadow(color: Color.black.opacity(0.4), radius: 4)
                .padding(8)
                .transition(.opacity.combined(with: .scale(scale: 0.95)))
            }
        }
        .background(Color.black.opacity(0.20))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .shadow(color: Color.black.opacity(0.45), radius: 10, x: 0, y: 4)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                state.isHovered = hovering
            }
        }
    }
}
