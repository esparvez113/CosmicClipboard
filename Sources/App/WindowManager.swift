import SwiftUI
import AppKit
import QuartzCore

private func debugLog(_ msg: String) {
    let line = "\(Date()): \(msg)\n"
    if let data = line.data(using: .utf8) {
        if let handle = FileHandle(forWritingAtPath: "/tmp/cosmic_debug.log") {
            handle.seekToEndOfFile()
            handle.write(data)
            try? handle.close()
        } else {
            try? data.write(to: URL(fileURLWithPath: "/tmp/cosmic_debug.log"))
        }
    }
}

@MainActor
class WindowManager: NSObject {
    static let shared = WindowManager()
    
    var window: NSWindow?
    var statusItem: NSStatusItem?
    var edgeDockWindow: NSWindow?
    private var store: ClipboardStore?
    private var isSmartMinimized: Bool = false
    private var hasBeenKeyOnce: Bool = false
    private let smartDockState = SmartDockState()
    private var savedWindowFrame: NSRect?
    private var globalClickMonitor: Any?
    private var lastMinimizeTime: Date = Date.distantPast
    
    func setup(store: ClipboardStore) {
        self.store = store
        
        let contentView = MainView()
            .environmentObject(store)
        
        let hostingController = NSHostingController(rootView: contentView)
        
        let defaultWidth: CGFloat = 336
        let defaultHeight: CGFloat = 576
        
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: defaultWidth, height: defaultHeight),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        window.minSize = NSSize(width: 320, height: 440)
        window.contentViewController = hostingController
        window.setFrameAutosaveName("CosmicClipboardWindow_v16")
        
        // Ensure default layout width is 336 pt and height 576 pt matching design
        var f = window.frame
        if f.size.width < 320 || f.size.width > 420 || f.size.height < 440 {
            f.size.width = defaultWidth
            f.size.height = defaultHeight
            window.setFrame(f, display: true)
        }
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.isMovable = true
        window.isMovableByWindowBackground = true
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isOpaque = false
        window.level = store.isPinnedWindow ? .floating : .normal
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.fullScreenPrimary]
        window.animationBehavior = .utilityWindow
        window.appearance = NSAppearance(named: store.isDarkMode ? .darkAqua : .aqua)
        
        // Ensure standard macOS close, minimize, and zoom/fullscreen buttons are active and responsive
        window.standardWindowButton(.closeButton)?.isHidden = false
        if let minBtn = window.standardWindowButton(.miniaturizeButton) {
            minBtn.isHidden = false
            minBtn.target = self
            minBtn.action = #selector(miniaturizeButtonClicked)
        }
        window.standardWindowButton(.zoomButton)?.isHidden = false
        
        self.window = window
        store.windowWidth = window.frame.width
        store.isSqueezed = window.frame.width < 320
        
        setupStatusItem()
        setupSmartMinimizeObserver()
    }
    
    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "sparkles.rectangle.stack.fill", accessibilityDescription: "Cosmic Clipboard")
            button.target = self
            button.action = #selector(statusItemClicked(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
    }
    
    @objc private func statusItemClicked(_ sender: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp {
            showContextMenu()
        } else {
            toggleWindow()
        }
    }
    
    private func showContextMenu() {
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Open Cosmic Clipboard (⇧Space)", action: #selector(showWindow), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Preferences...", action: #selector(openPreferences), keyEquivalent: ","))
        menu.addItem(NSMenuItem(title: "Clear History", action: #selector(clearHistoryAction), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit Cosmic Clipboard", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        
        statusItem?.menu = menu
        statusItem?.button?.performClick(nil)
        statusItem?.menu = nil
    }
    
    private var lastToggleTime: Date = Date.distantPast
    
    @objc func toggleWindow() {
        let now = Date()
        if now.timeIntervalSince(lastToggleTime) < 0.25 {
            return
        }
        lastToggleTime = now
        
        if isSmartMinimized {
            restoreFromSmartMinimize()
            return
        }
        
        guard let window = window else { return }
        if window.isVisible && window.isKeyWindow {
            if store?.isSmartMinimizeEnabled == true {
                minimizeToSmartDock()
            } else {
                window.orderOut(nil)
            }
        } else {
            showWindow()
        }
    }
    
    @objc func showWindow() {
        if isSmartMinimized {
            restoreFromSmartMinimize()
            return
        }
        guard let window = window else { return }
        
        // Ensure window is on a connected screen
        let intersectsAny = NSScreen.screens.contains(where: { $0.frame.intersects(window.frame) })
        if !intersectsAny {
            let activeScreen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main ?? NSScreen.screens.first!
            let defaultW: CGFloat = 336
            let defaultH: CGFloat = 576
            let newX = activeScreen.visibleFrame.maxX - defaultW - 20
            let newY = activeScreen.visibleFrame.midY - (defaultH / 2)
            window.setFrame(NSRect(x: newX, y: newY, width: defaultW, height: defaultH), display: true)
        }
        
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }
    
    @objc func hideWindow() {
        window?.orderOut(nil)
    }
    
    func updateAppearance(isDark: Bool) {
        window?.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
    }
    
    @objc func openPreferences() {
        store?.isSettingsOpen = true
        showWindow()
    }
    
    @objc func clearHistoryAction() {
        store?.clearAll()
    }
    
    // MARK: - Smart Minimize Implementation
    private func setupSmartMinimizeObserver() {
        debugLog("setupSmartMinimizeObserver called")
        NSWorkspace.shared.notificationCenter.addObserver(
            self,
            selector: #selector(workspaceAppActivated(_:)),
            name: NSWorkspace.didActivateApplicationNotification,
            object: nil
        )
        
        // Global monitor: when Smart Minimize is enabled, automatically minimize whenever
        // the user clicks any other window, application, or background desktop
        if globalClickMonitor == nil {
            globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
                let mouse = NSEvent.mouseLocation
                debugLog("globalClickMonitor fired at \(mouse)")
                Task { @MainActor in
                    guard let self = self else { return }
                    guard let store = self.store, store.isSmartMinimizeEnabled else {
                        debugLog("globalClickMonitor ignored: store isSmartMinimizeEnabled is false")
                        return
                    }
                    guard let win = self.window, win.isVisible, !self.isSmartMinimized else {
                        debugLog("globalClickMonitor ignored: win.isVisible=\(self.window?.isVisible ?? false), isSmartMinimized=\(self.isSmartMinimized)")
                        return
                    }
                    if store.isDraggingInternalCard || store.showingClearConfirmation { return }
                    
                    let clickLoc = NSEvent.mouseLocation
                    if !win.frame.contains(clickLoc) {
                        debugLog("globalClickMonitor minimizing! winFrame=\(win.frame), clickLoc=\(clickLoc)")
                        self.minimizeToSmartDock()
                    } else {
                        debugLog("globalClickMonitor click inside winFrame")
                    }
                }
            }
            debugLog("globalClickMonitor registered: \(globalClickMonitor != nil)")
        }
    }
    
    @objc private func workspaceAppActivated(_ notification: Notification) {
        guard let frontApp = notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
        debugLog("workspaceAppActivated: \(frontApp.bundleIdentifier ?? "")")
        if frontApp.bundleIdentifier != Bundle.main.bundleIdentifier {
            if store?.isSmartMinimizeEnabled == true {
                debugLog("workspaceAppActivated calling minimizeToSmartDock")
                minimizeToSmartDock()
            }
        }
    }
    
    func handleSmartMinimizeToggled(enabled: Bool) {
        debugLog("handleSmartMinimizeToggled: \(enabled)")
        if !enabled && isSmartMinimized {
            restoreFromSmartMinimize()
        }
    }
    
    func minimizeToSmartDock() {
        debugLog("minimizeToSmartDock called. isSmartMinimized=\(isSmartMinimized)")
        guard let store = store, store.isSmartMinimizeEnabled else {
            debugLog("minimizeToSmartDock aborted: store is nil or isSmartMinimizeEnabled is false")
            return
        }
        guard !isSmartMinimized else {
            debugLog("minimizeToSmartDock aborted: already isSmartMinimized")
            return
        }
        guard let win = window, win.isVisible else {
            debugLog("minimizeToSmartDock aborted: window is nil or not visible (win=\(String(describing: window)), isVisible=\(window?.isVisible ?? false))")
            return
        }
        if store.isDraggingInternalCard || store.showingClearConfirmation {
            debugLog("minimizeToSmartDock aborted: dragging or showingClearConfirmation")
            return
        }
        debugLog("minimizeToSmartDock proceeding with screen frame calculation")
        
        lastMinimizeTime = Date()
        savedWindowFrame = win.frame
        
        let screen: NSScreen
        if let winScreen = win.screen {
            screen = winScreen
        } else {
            let mouseLoc = NSEvent.mouseLocation
            screen = NSScreen.screens.first(where: { $0.frame.contains(mouseLoc) }) ?? NSScreen.main ?? NSScreen.screens.first!
        }
        
        let dockW: CGFloat = 34
        let dockH: CGFloat = 70
        let dockX = screen.visibleFrame.maxX - dockW
        let dockY = screen.visibleFrame.midY - (dockH / 2)
        let dockRect = NSRect(x: dockX, y: dockY, width: dockW, height: dockH)
        
        if edgeDockWindow == nil {
            let dockWin = NSWindow(
                contentRect: dockRect,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            dockWin.level = .statusBar
            dockWin.isOpaque = false
            dockWin.backgroundColor = .clear
            dockWin.hasShadow = false
            dockWin.ignoresMouseEvents = false
            dockWin.acceptsMouseMovedEvents = true
            dockWin.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            
            let dockView = SmartMinimizeDockView(state: smartDockState) { [weak self] in
                self?.restoreFromSmartMinimize()
            }
            let hosting = SmartDockHostingView(rootView: dockView)
            hosting.onHoverEntered = { [weak self] in
                self?.restoreFromSmartMinimize()
            }
            hosting.onHoverChanged = { [weak self] isHovered in
                self?.smartDockState.isHovered = isHovered
            }
            dockWin.contentView = hosting
            self.edgeDockWindow = dockWin
        }
        
        guard let dockWin = edgeDockWindow else { 
            debugLog("minimizeToSmartDock aborted: edgeDockWindow is nil")
            return 
        }
        debugLog("minimizeToSmartDock showing dockWin and ordering out main window")
        dockWin.level = .statusBar
        dockWin.setFrame(dockRect, display: true)
        dockWin.alphaValue = 1.0
        dockWin.orderFrontRegardless()
        win.orderOut(nil)
        isSmartMinimized = true
        debugLog("minimizeToSmartDock complete. isSmartMinimized is now true")
    }
    
    func restoreFromSmartMinimize() {
        debugLog("restoreFromSmartMinimize called. isSmartMinimized=\(isSmartMinimized)")
        guard isSmartMinimized else { return }
        if Date().timeIntervalSince(lastMinimizeTime) < 0.25 {
            debugLog("restoreFromSmartMinimize aborted: too soon (<0.25s) after minimize (\(Date().timeIntervalSince(lastMinimizeTime))s)")
            return
        }
        isSmartMinimized = false
        edgeDockWindow?.orderOut(nil)
        guard let win = window else { return }
        
        // Ensure restored window is on a visible screen
        var targetFrame = savedWindowFrame ?? win.frame
        let intersectsAny = NSScreen.screens.contains(where: { $0.frame.intersects(targetFrame) })
        if !intersectsAny {
            let activeScreen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) }) ?? NSScreen.main ?? NSScreen.screens.first!
            let defaultW: CGFloat = 336
            let defaultH: CGFloat = 576
            let newX = activeScreen.visibleFrame.maxX - defaultW - 20
            let newY = activeScreen.visibleFrame.midY - (defaultH / 2)
            targetFrame = NSRect(x: newX, y: newY, width: defaultW, height: defaultH)
        }
        
        win.setFrame(targetFrame, display: true)
        win.alphaValue = 1.0
        win.makeKeyAndOrderFront(nil)
        win.orderFrontRegardless()
        NSApp.activate(ignoringOtherApps: true)
    }
    
    @objc private func miniaturizeButtonClicked() {
        minimizeToSmartDock()
    }
}

// MARK: - Smart Minimize Dock State & View
@MainActor
class SmartDockState: ObservableObject {
    @Published var isHovered: Bool = false
}

struct SmartMinimizeDockView: View {
    @ObservedObject var state: SmartDockState
    var onRestore: () -> Void
    
    var body: some View {
        Button(action: onRestore) {
            HStack(spacing: 0) {
                Spacer(minLength: 0)
                
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(state.isHovered ? CosmicTheme.accentBlue : Color.white.opacity(0.85))
                    .offset(x: state.isHovered ? -1.5 : 0)
                    .frame(width: state.isHovered ? 24 : 22, height: 54)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(hex: 0x1E1E22).opacity(0.96))
                            .shadow(color: Color.black.opacity(state.isHovered ? 0.4 : 0.25), radius: 5, x: -2, y: 0)
                    )
            }
            .frame(width: 34, height: 70)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .animation(.spring(response: 0.18, dampingFraction: 0.8), value: state.isHovered)
        .onHover { hovering in
            state.isHovered = hovering
            if hovering {
                onRestore()
            }
        }
    }
}

// MARK: - Smart Dock Hosting View with Always-Active Tracking Area
class SmartDockHostingView: NSHostingView<SmartMinimizeDockView> {
    var onHoverEntered: (() -> Void)?
    var onHoverChanged: ((Bool) -> Void)?
    private var trackingArea: NSTrackingArea?
    
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: bounds,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        self.trackingArea = area
    }
    
    override func mouseEntered(with event: NSEvent) {
        super.mouseEntered(with: event)
        onHoverChanged?(true)
        onHoverEntered?()
    }
    
    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        onHoverChanged?(false)
    }
    
    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        onHoverEntered?()
    }
}

extension WindowManager: NSWindowDelegate {
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        sender.orderOut(nil)
        return false
    }
    
    func windowDidResize(_ notification: Notification) {
        guard let win = window else { return }
        store?.windowWidth = win.frame.width
        store?.isSqueezed = win.frame.width < 320
    }
    
    func windowDidBecomeKey(_ notification: Notification) {
        hasBeenKeyOnce = true
    }
    
    func windowDidResignKey(_ notification: Notification) {
        debugLog("windowDidResignKey. isSmartMinimizeEnabled=\(store?.isSmartMinimizeEnabled ?? false)")
        if store?.isSmartMinimizeEnabled == true {
            minimizeToSmartDock()
        }
    }
}
