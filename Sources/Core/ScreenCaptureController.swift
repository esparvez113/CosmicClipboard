import SwiftUI
import AppKit
import UniformTypeIdentifiers

// MARK: - Annotation Tools
enum ScreenCaptureTool: String, CaseIterable {
    case pencil
    case line
    case arrow
    case rectangle
    case triangle
    case marker
    case text
    case eyedropper
}

// MARK: - Annotation Item
enum ScreenCaptureAnnotation: Identifiable {
    case rectangle(id: UUID, rect: CGRect, color: NSColor, lineWidth: CGFloat)
    case triangle(id: UUID, rect: CGRect, color: NSColor, lineWidth: CGFloat)
    case line(id: UUID, start: CGPoint, end: CGPoint, color: NSColor, lineWidth: CGFloat)
    case arrow(id: UUID, start: CGPoint, end: CGPoint, color: NSColor, lineWidth: CGFloat)
    case pencil(id: UUID, points: [CGPoint], color: NSColor, lineWidth: CGFloat)
    case marker(id: UUID, points: [CGPoint], color: NSColor, lineWidth: CGFloat)
    case text(id: UUID, text: String, point: CGPoint, color: NSColor, fontSize: CGFloat)
    
    var id: UUID {
        switch self {
        case .rectangle(let id, _, _, _): return id
        case .triangle(let id, _, _, _): return id
        case .line(let id, _, _, _, _): return id
        case .arrow(let id, _, _, _, _): return id
        case .pencil(let id, _, _, _): return id
        case .marker(let id, _, _, _): return id
        case .text(let id, _, _, _, _): return id
        }
    }
}

// MARK: - Annotation Palette Color
struct ScreenCaptureColor: Identifiable, Equatable {
    let id: String
    let name: String
    let color: Color
    let nsColor: NSColor
    
    static let palette: [ScreenCaptureColor] = [
        ScreenCaptureColor(id: "red", name: "Red", color: Color(red: 1.0, green: 0.23, blue: 0.19), nsColor: NSColor(red: 1.0, green: 0.23, blue: 0.19, alpha: 1.0)),
        ScreenCaptureColor(id: "blue", name: "Blue", color: Color(red: 0.0, green: 0.48, blue: 1.0), nsColor: NSColor(red: 0.0, green: 0.48, blue: 1.0, alpha: 1.0)),
        ScreenCaptureColor(id: "green", name: "Green", color: Color(red: 0.20, green: 0.78, blue: 0.35), nsColor: NSColor(red: 0.20, green: 0.78, blue: 0.35, alpha: 1.0)),
        ScreenCaptureColor(id: "yellow", name: "Yellow", color: Color(red: 1.0, green: 0.80, blue: 0.0), nsColor: NSColor(red: 1.0, green: 0.80, blue: 0.0, alpha: 1.0)),
        ScreenCaptureColor(id: "orange", name: "Orange", color: Color(red: 1.0, green: 0.58, blue: 0.0), nsColor: NSColor(red: 1.0, green: 0.58, blue: 0.0, alpha: 1.0)),
        ScreenCaptureColor(id: "purple", name: "Purple", color: Color(red: 0.69, green: 0.32, blue: 0.87), nsColor: NSColor(red: 0.69, green: 0.32, blue: 0.87, alpha: 1.0)),
        ScreenCaptureColor(id: "white", name: "White", color: Color.white, nsColor: NSColor.white),
        ScreenCaptureColor(id: "black", name: "Black", color: Color.black, nsColor: NSColor.black)
    ]
}

// MARK: - Key-Capable Borderless Overlay Window
class ScreenCaptureOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    
    override func cancelOperation(_ sender: Any?) {
        ScreenCaptureController.shared.closeCapture(restoreWindow: false)
    }
    
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // ESC
            ScreenCaptureController.shared.closeCapture(restoreWindow: false)
            return
        }
        // 'C' key (keyCode 8): Copy color under cursor when in inspection mode
        if event.keyCode == 8 && (event.modifierFlags.intersection([.command, .control, .option])).isEmpty {
            if !ScreenCaptureController.shared.state.hasSelectedArea {
                ScreenCaptureController.shared.copyHoveredColor()
                return
            }
        }
        super.keyDown(with: event)
    }
    
    override func sendEvent(_ event: NSEvent) {
        // Immediate ESC interceptor on window event stream
        if event.type == .keyDown && event.keyCode == 53 {
            ScreenCaptureController.shared.closeCapture(restoreWindow: false)
            return
        }
        // Standalone Color Picker: left click anywhere copies color and closes
        if ScreenCaptureController.shared.state.isColorPickerOnlyMode && event.type == .leftMouseUp {
            ScreenCaptureController.shared.copyHoveredColor()
            return
        }
        // Edit Mode Eyedropper: left click anywhere copies color and closes picking option
        if ScreenCaptureController.shared.state.activeTool == .eyedropper && event.type == .leftMouseUp {
            let loc = event.locationInWindow
            let screenH = self.frame.height
            let quartzY = screenH - loc.y
            ScreenCaptureController.shared.state.updateMouseLocation(CGPoint(x: loc.x, y: quartzY))
            ScreenCaptureController.shared.applyEyedropperSelection()
            return
        }
        if event.type == .mouseMoved {
            let loc = event.locationInWindow
            let screenH = self.frame.height
            let quartzY = screenH - loc.y
            ScreenCaptureController.shared.state.updateMouseLocation(CGPoint(x: loc.x, y: quartzY))
        }
        if (event.type == .leftMouseDown || event.type == .rightMouseDown) && !self.isKeyWindow {
            self.makeKey()
        }
        super.sendEvent(event)
    }
}

class ScreenCaptureHostingView<Content: View>: NSHostingView<Content> {
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }
}

// MARK: - Screen Capture Observable State
@MainActor
class ScreenCaptureState: ObservableObject {
    @Published var baseImage: NSImage? = nil
    @Published var originalImageSize: CGSize = .zero
    @Published var displayScale: CGFloat = 1.0
    @Published var isColorPickerOnlyMode: Bool = false
    @Published var isTextExtractorMode: Bool = false
    
    // Selection Phase
    @Published var hasSelectedArea: Bool = false
    @Published var selectionDragStart: CGPoint? = nil
    @Published var selectionDragCurrent: CGPoint? = nil
    
    // Interactive Crop Rect in baseImage point coordinates
    @Published var cropRect: CGRect = .zero
    @Published var dragStartCropRect: CGRect = .zero
    @Published var currentCroppedImage: NSImage? = nil
    @Published var isResizing: Bool = false
    
    // Tools & Styling
    @Published var activeTool: ScreenCaptureTool = .rectangle
    @Published var activeColor: ScreenCaptureColor = ScreenCaptureColor.palette[0] // Red
    @Published var showColorPicker: Bool = false
    @Published var annotations: [ScreenCaptureAnnotation] = []
    
    // In-Progress Live Drawing (in cropRect display coordinates)
    @Published var isDrawing: Bool = false
    @Published var drawingStartPoint: CGPoint? = nil
    @Published var drawingCurrentPoint: CGPoint? = nil
    @Published var drawingPoints: [CGPoint] = []
    
    // Text Overlay & Movable Placed Text
    @Published var activeTextPoint: CGPoint? = nil
    @Published var activeTextContent: String = ""
    @Published var draggingTextId: UUID? = nil
    @Published var dragStartTextPoint: CGPoint = .zero
    @Published var hoveredTextId: UUID? = nil
    
    // OCR & Vision Analysis
    @Published var recognizedText: String? = nil
    @Published var detectedQRCodes: [String] = []
    @Published var isAnalyzingVision: Bool = false
    
    // Eyedropper / Color Loupe
    @Published var previousTool: ScreenCaptureTool? = nil
    @Published var currentMouseLocation: CGPoint? = nil
    @Published var hoveredColorHex: String = "#FFFFFF"
    @Published var hoveredColorRGB: (r: Int, g: Int, b: Int) = (255, 255, 255)
    @Published var loupePixels: [[Color]] = []
    var cachedBitmapRep: NSBitmapImageRep? = nil
    
    func moveTextAnnotation(id: UUID, newPoint: CGPoint) {
        if let index = annotations.firstIndex(where: { $0.id == id }) {
            if case .text(_, let text, _, let color, let fontSize) = annotations[index] {
                annotations[index] = .text(id: id, text: text, point: newPoint, color: color, fontSize: fontSize)
            }
        }
    }
    
    func updateMouseLocation(_ pt: CGPoint) {
        guard !hasSelectedArea || activeTool == .eyedropper else { return }
        currentMouseLocation = pt
        samplePixelColor(at: pt)
    }
    
    func samplePixelColor(at point: CGPoint) {
        guard let rep = cachedBitmapRep ?? getCachedRep() else { return }
        
        let origW = originalImageSize.width > 0 ? originalImageSize.width : CGFloat(rep.pixelsWide)
        let origH = originalImageSize.height > 0 ? originalImageSize.height : CGFloat(rep.pixelsHigh)
        
        let scaleX = CGFloat(rep.pixelsWide) / origW
        let scaleY = CGFloat(rep.pixelsHigh) / origH
        
        let px = Int(point.x * scaleX)
        let py = Int(point.y * scaleY)
        
        guard px >= 0 && px < rep.pixelsWide && py >= 0 && py < rep.pixelsHigh else { return }
        guard let color = rep.colorAt(x: px, y: py) else { return }
        
        let r = Int(color.redComponent * 255.0)
        let g = Int(color.greenComponent * 255.0)
        let b = Int(color.blueComponent * 255.0)
        
        hoveredColorRGB = (r, g, b)
        hoveredColorHex = String(format: "#%02X%02X%02X", r, g, b)
        
        // 7x7 Grid for Loupe Magnifier
        var grid: [[Color]] = []
        for dy in -3...3 {
            var row: [Color] = []
            for dx in -3...3 {
                let sx = max(0, min(rep.pixelsWide - 1, px + dx))
                let sy = max(0, min(rep.pixelsHigh - 1, py + dy))
                if let c = rep.colorAt(x: sx, y: sy) {
                    row.append(Color(nsColor: c))
                } else {
                    row.append(.clear)
                }
            }
            grid.append(row)
        }
        loupePixels = grid
    }
    
    func getCachedRep() -> NSBitmapImageRep? {
        if let rep = cachedBitmapRep { return rep }
        guard let base = baseImage,
              let tiff = base.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff) else { return nil }
        self.cachedBitmapRep = rep
        return rep
    }
    
    func reset() {
        baseImage = nil
        cachedBitmapRep = nil
        originalImageSize = .zero
        displayScale = 1.0
        hasSelectedArea = false
        selectionDragStart = nil
        selectionDragCurrent = nil
        cropRect = .zero
        dragStartCropRect = .zero
        currentCroppedImage = nil
        isResizing = false
        annotations.removeAll()
        isDrawing = false
        drawingStartPoint = nil
        drawingCurrentPoint = nil
        drawingPoints.removeAll()
        activeTextPoint = nil
        activeTextContent = ""
        draggingTextId = nil
        dragStartTextPoint = .zero
        hoveredTextId = nil
        showColorPicker = false
        isColorPickerOnlyMode = false
        isTextExtractorMode = false
        activeTool = .rectangle
        activeColor = ScreenCaptureColor.palette[0]
        recognizedText = nil
        detectedQRCodes.removeAll()
        isAnalyzingVision = false
        currentMouseLocation = nil
        hoveredColorHex = "#FFFFFF"
        hoveredColorRGB = (255, 255, 255)
        loupePixels.removeAll()
    }
    
    func updateCroppedImage() {
        guard let base = baseImage else {
            currentCroppedImage = nil
            return
        }
        guard cropRect.width > 2 && cropRect.height > 2 else {
            currentCroppedImage = base
            return
        }
        
        let cropped = NSImage(size: cropRect.size)
        cropped.lockFocus()
        let sourceRect = CGRect(
            x: cropRect.origin.x,
            y: base.size.height - (cropRect.origin.y + cropRect.size.height),
            width: cropRect.size.width,
            height: cropRect.size.height
        )
        base.draw(in: CGRect(origin: .zero, size: cropRect.size), from: sourceRect, operation: .copy, fraction: 1.0)
        cropped.unlockFocus()
        self.currentCroppedImage = cropped
        
        // Trigger background Vision OCR & Barcode analysis
        isAnalyzingVision = true
        VisionService.analyze(image: cropped) { [weak self] result in
            self?.isAnalyzingVision = false
            self?.recognizedText = result.text.isEmpty ? nil : result.text
            self?.detectedQRCodes = result.qrCodes
        }
    }
}

// MARK: - Screen Capture Controller
@MainActor
class ScreenCaptureController {
    static let shared = ScreenCaptureController()
    
    let state = ScreenCaptureState()
    private var overlayWindow: NSWindow?
    private weak var store: ClipboardStore?
    private var captureProcess: Process?
    private var escLocalMonitor: Any?
    private var escGlobalMonitor: Any?
    private var isCaptureCancelled: Bool = false
    
    private init() {}
    
    func startCapture(store: ClipboardStore) {
        self.store = store
        closeCapture(restoreWindow: false)
        isCaptureCancelled = false
        
        // Listen for ESC immediately via Carbon global hotkey (works 100% reliably regardless of system focus!)
        HotkeyManager.shared.registerEscapeHotkey { [weak self] in
            guard let self = self else { return }
            if self.state.activeTextPoint != nil {
                self.state.activeTextPoint = nil
                self.state.activeTextContent = ""
            } else {
                self.closeCapture(restoreWindow: false)
            }
        }
        
        // Also listen via NSEvent monitors as an additional local fallback
        escLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                guard let self = self else { return nil }
                if self.state.activeTextPoint != nil {
                    self.state.activeTextPoint = nil
                    self.state.activeTextContent = ""
                } else {
                    self.closeCapture(restoreWindow: false)
                }
                return nil
            }
            return event
        }
        escGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    if self.state.activeTextPoint != nil {
                        self.state.activeTextPoint = nil
                        self.state.activeTextContent = ""
                    } else {
                        self.closeCapture(restoreWindow: false)
                    }
                }
            }
        }
        
        // 1. Check Screen Capture permissions via CoreGraphics
        if !CGPreflightScreenCaptureAccess() {
            CGRequestScreenCaptureAccess()
            store.showToast("Please allow Screen Recording in System Settings")
            if let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(settingsURL)
            }
            return
        }
        
        // 2. Temporarily hide CosmicClipboard window so user can capture underlying workspace
        WindowManager.shared.hideWindow()
        
        // 3. Briefly allow window hide transition to finish, then capture active screen instantly
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard let self = self, !self.isCaptureCancelled else { return }
            
            let mouseLoc = NSEvent.mouseLocation
            let screenIndex = NSScreen.screens.firstIndex(where: { NSPointInRect(mouseLoc, $0.frame) }) ?? 0
            let targetScreen = NSScreen.screens[screenIndex]
            let displayID = screenIndex + 1
            
            let tempPath = "/tmp/cosmic_shot_\(UUID().uuidString).png"
            
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-x", "-D", "\(displayID)", tempPath]
            self.captureProcess = process
            
            DispatchQueue.global(qos: .userInteractive).async {
                do {
                    try process.run()
                    process.waitUntilExit()
                } catch {
                    print("screencapture error: \(error)")
                }
                
                DispatchQueue.main.async {
                    self.captureProcess = nil
                    
                    guard !self.isCaptureCancelled else {
                        try? FileManager.default.removeItem(atPath: tempPath)
                        return
                    }
                    
                    guard FileManager.default.fileExists(atPath: tempPath),
                          let image = NSImage(contentsOfFile: tempPath) else {
                        try? FileManager.default.removeItem(atPath: tempPath)
                        return
                    }
                    
                    try? FileManager.default.removeItem(atPath: tempPath)
                    self.presentFreezeOverlay(image: image, screen: targetScreen)
                }
            }
        }
    }
    
    func presentFreezeOverlay(image: NSImage, screen: NSScreen, isColorPickerOnly: Bool = false, isTextExtractorOnly: Bool = false) {
        state.reset()
        state.baseImage = image
        state.originalImageSize = image.size
        state.displayScale = 1.0
        state.hasSelectedArea = false
        state.isColorPickerOnlyMode = isColorPickerOnly
        state.isTextExtractorMode = isTextExtractorOnly
        _ = state.getCachedRep()
        
        let window = ScreenCaptureOverlayWindow(
            contentRect: screen.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.setFrame(screen.frame, display: true)
        window.level = .screenSaver
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = false
        window.acceptsMouseMovedEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        let overlayView = ScreenCaptureOverlayView(state: state, controller: self)
        let hostingView = ScreenCaptureHostingView(rootView: overlayView)
        window.contentView = hostingView
        
        self.overlayWindow = window
        NSApp.setActivationPolicy(.regular)
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless()
        window.makeFirstResponder(hostingView)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    // MARK: - Standalone Color Picker
    func startColorPicker(store: ClipboardStore) {
        self.store = store
        closeCapture(restoreWindow: false)
        isCaptureCancelled = false
        
        HotkeyManager.shared.registerEscapeHotkey { [weak self] in
            self?.closeCapture(restoreWindow: true)
        }
        
        escLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                self?.closeCapture(restoreWindow: true)
                return nil
            }
            return event
        }
        escGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                DispatchQueue.main.async {
                    self?.closeCapture(restoreWindow: true)
                }
            }
        }
        
        if !CGPreflightScreenCaptureAccess() {
            CGRequestScreenCaptureAccess()
            store.showToast("Please allow Screen Recording in System Settings")
            if let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(settingsURL)
            }
            return
        }
        
        WindowManager.shared.hideWindow()
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard let self = self, !self.isCaptureCancelled else { return }
            
            let mouseLoc = NSEvent.mouseLocation
            let screenIndex = NSScreen.screens.firstIndex(where: { NSPointInRect(mouseLoc, $0.frame) }) ?? 0
            let targetScreen = NSScreen.screens[screenIndex]
            let displayID = screenIndex + 1
            
            let tempPath = "/tmp/cosmic_color_\(UUID().uuidString).png"
            
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-x", "-D", "\(displayID)", tempPath]
            self.captureProcess = process
            
            DispatchQueue.global(qos: .userInteractive).async {
                do {
                    try process.run()
                    process.waitUntilExit()
                } catch {
                    print("screencapture error: \(error)")
                }
                
                DispatchQueue.main.async {
                    self.captureProcess = nil
                    
                    guard !self.isCaptureCancelled else {
                        try? FileManager.default.removeItem(atPath: tempPath)
                        return
                    }
                    
                    guard FileManager.default.fileExists(atPath: tempPath),
                          let image = NSImage(contentsOfFile: tempPath) else {
                        try? FileManager.default.removeItem(atPath: tempPath)
                        return
                    }
                    
                    try? FileManager.default.removeItem(atPath: tempPath)
                    self.presentFreezeOverlay(image: image, screen: targetScreen, isColorPickerOnly: true)
                }
            }
        }
    }
    
    // MARK: - Standalone Text Extractor (Windows 11 Text Extractor Style)
    func startTextExtractor(store: ClipboardStore) {
        self.store = store
        closeCapture(restoreWindow: false)
        isCaptureCancelled = false
        
        HotkeyManager.shared.registerEscapeHotkey { [weak self] in
            self?.closeCapture(restoreWindow: false)
        }
        
        escLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                self?.closeCapture(restoreWindow: false)
                return nil
            }
            return event
        }
        
        // 1. Check Screen Capture permissions
        if !CGPreflightScreenCaptureAccess() {
            CGRequestScreenCaptureAccess()
            store.showToast("Please allow Screen Recording in System Settings")
            if let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(settingsURL)
            }
            return
        }
        
        // 2. Hide CosmicClipboard window
        WindowManager.shared.hideWindow()
        
        // 3. Capture active screen instantly
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) { [weak self] in
            guard let self = self, !self.isCaptureCancelled else { return }
            
            let mouseLoc = NSEvent.mouseLocation
            let screenIndex = NSScreen.screens.firstIndex(where: { NSPointInRect(mouseLoc, $0.frame) }) ?? 0
            let targetScreen = NSScreen.screens[screenIndex]
            let displayID = screenIndex + 1
            
            let tempPath = "/tmp/cosmic_text_\(UUID().uuidString).png"
            
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            process.arguments = ["-x", "-D", "\(displayID)", tempPath]
            self.captureProcess = process
            
            DispatchQueue.global(qos: .userInteractive).async {
                do {
                    try process.run()
                    process.waitUntilExit()
                } catch {
                    print("screencapture error: \(error)")
                }
                
                DispatchQueue.main.async {
                    self.captureProcess = nil
                    
                    guard !self.isCaptureCancelled else {
                        try? FileManager.default.removeItem(atPath: tempPath)
                        return
                    }
                    
                    guard FileManager.default.fileExists(atPath: tempPath),
                          let image = NSImage(contentsOfFile: tempPath) else {
                        try? FileManager.default.removeItem(atPath: tempPath)
                        return
                    }
                    
                    try? FileManager.default.removeItem(atPath: tempPath)
                    self.presentFreezeOverlay(image: image, screen: targetScreen, isColorPickerOnly: false, isTextExtractorOnly: true)
                }
            }
        }
    }
    
    func closeCapture(restoreWindow: Bool = false) {
        isCaptureCancelled = true
        HotkeyManager.shared.unregisterEscapeHotkey()
        if let proc = captureProcess, proc.isRunning {
            proc.terminate()
            captureProcess = nil
        }
        if let m = escLocalMonitor {
            NSEvent.removeMonitor(m)
            escLocalMonitor = nil
        }
        if let gm = escGlobalMonitor {
            NSEvent.removeMonitor(gm)
            escGlobalMonitor = nil
        }
        overlayWindow?.orderOut(nil)
        overlayWindow = nil
        NSApp.setActivationPolicy(.accessory)
        state.reset()
        if restoreWindow {
            WindowManager.shared.showWindow()
        }
    }
    
    // MARK: - Final Compositing
    func renderCompositedImage() -> NSImage? {
        guard let baseImage = state.baseImage else { return nil }
        let crop = state.cropRect
        guard crop.width > 2 && crop.height > 2 else { return nil }
        
        let finalImage = NSImage(size: crop.size)
        finalImage.lockFocus()
        
        // 1. Draw cropped base image
        let sourceRect = CGRect(
            x: crop.origin.x,
            y: baseImage.size.height - (crop.origin.y + crop.size.height),
            width: crop.size.width,
            height: crop.size.height
        )
        baseImage.draw(in: CGRect(origin: .zero, size: crop.size), from: sourceRect, operation: .copy, fraction: 1.0)
        
        guard let ctx = NSGraphicsContext.current?.cgContext else {
            finalImage.unlockFocus()
            return finalImage
        }
        
        let invScale = 1.0 / max(0.001, state.displayScale)
        
        // In lockFocus coordinates: (0,0) is bottom-left.
        // Flip context vertically so drawing matches top-left coordinate system:
        ctx.saveGState()
        ctx.translateBy(x: 0, y: crop.size.height)
        ctx.scaleBy(x: invScale, y: -invScale)
        
        for annotation in state.annotations {
            switch annotation {
            case .rectangle(_, let rect, let color, let lineWidth):
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineWidth(lineWidth * invScale)
                ctx.stroke(rect)
                
            case .triangle(_, let rect, let color, let lineWidth):
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineWidth(lineWidth * invScale)
                ctx.setLineCap(.round)
                ctx.setLineJoin(.round)
                ctx.beginPath()
                ctx.move(to: CGPoint(x: rect.midX, y: rect.minY))
                ctx.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                ctx.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                ctx.closePath()
                ctx.strokePath()
                
            case .line(_, let start, let end, let color, let lineWidth):
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineWidth(lineWidth * invScale)
                ctx.setLineCap(.round)
                ctx.beginPath()
                ctx.move(to: start)
                ctx.addLine(to: end)
                ctx.strokePath()
                
            case .arrow(_, let start, let end, let color, let lineWidth):
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineWidth(lineWidth * invScale)
                ctx.setLineCap(.round)
                ctx.beginPath()
                ctx.move(to: start)
                ctx.addLine(to: end)
                ctx.strokePath()
                
                // Solid Arrowhead
                let dx = end.x - start.x
                let dy = end.y - start.y
                let angle = atan2(dy, dx)
                let headLen: CGFloat = max(14, lineWidth * 4.5)
                let headAngle: CGFloat = .pi / 6
                let tip1 = CGPoint(
                    x: end.x - headLen * cos(angle - headAngle),
                    y: end.y - headLen * sin(angle - headAngle)
                )
                let tip2 = CGPoint(
                    x: end.x - headLen * cos(angle + headAngle),
                    y: end.y - headLen * sin(angle + headAngle)
                )
                
                ctx.setFillColor(color.cgColor)
                ctx.beginPath()
                ctx.move(to: end)
                ctx.addLine(to: tip1)
                ctx.addLine(to: tip2)
                ctx.closePath()
                ctx.fillPath()
                
            case .pencil(_, let points, let color, let lineWidth):
                guard points.count > 1 else { continue }
                ctx.setStrokeColor(color.cgColor)
                ctx.setLineWidth(lineWidth * invScale)
                ctx.setLineCap(.round)
                ctx.setLineJoin(.round)
                ctx.beginPath()
                ctx.move(to: points[0])
                for pt in points.dropFirst() {
                    ctx.addLine(to: pt)
                }
                ctx.strokePath()
                
            case .marker(_, let points, let color, let lineWidth):
                guard points.count > 1 else { continue }
                ctx.setStrokeColor(color.withAlphaComponent(0.35).cgColor)
                ctx.setLineWidth(lineWidth * invScale)
                ctx.setLineCap(.square)
                ctx.setLineJoin(.bevel)
                ctx.beginPath()
                ctx.move(to: points[0])
                for pt in points.dropFirst() {
                    ctx.addLine(to: pt)
                }
                ctx.strokePath()
                
            case .text(_, let text, let pt, let color, let fontSize):
                ctx.restoreGState()
                
                let scaledFontSize = fontSize * invScale
                let font = NSFont.boldSystemFont(ofSize: scaledFontSize)
                let shadow = NSShadow()
                shadow.shadowColor = NSColor.black.withAlphaComponent(0.8)
                shadow.shadowOffset = NSSize(width: 0, height: -1 * invScale)
                shadow.shadowBlurRadius = 2 * invScale
                
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color,
                    .shadow: shadow
                ]
                let str = NSAttributedString(string: text, attributes: attrs)
                let strSize = str.size()
                
                let appKitY = crop.size.height - (pt.y * invScale) - strSize.height
                let appKitX = pt.x * invScale
                str.draw(at: CGPoint(x: appKitX, y: appKitY))
                
                ctx.saveGState()
                ctx.translateBy(x: 0, y: crop.size.height)
                ctx.scaleBy(x: invScale, y: -invScale)
            }
        }
        
        ctx.restoreGState()
        finalImage.unlockFocus()
        return finalImage
    }
    
    // MARK: - Copy Image to Clipboard
    func copyToClipboard() {
        guard let finalImage = renderCompositedImage() else {
            closeCapture(restoreWindow: false)
            return
        }
        
        // Suppress clipboard monitor from duplicating this clip
        store?.isSelfCopying = true
        
        // Write to general pasteboard
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([finalImage])
        
        if let tiff = finalImage.tiffRepresentation,
           let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            pb.setData(png, forType: .png)
        }
        
        // Save directly to Cosmic Clipboard store once
        let title = "Custom Screenshot (\(Int(state.cropRect.width))×\(Int(state.cropRect.height)))"
        store?.addScreenshotClip(
            image: finalImage,
            title: title,
            extractedText: state.recognizedText,
            detectedUrls: state.detectedQRCodes
        )
        store?.showToast("Screenshot copied to clipboard")
        
        NSSound(named: "Tink")?.play()
        
        // Reset suppression after a short delay
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 600_000_000)
            self.store?.isSelfCopying = false
        }
        
        closeCapture(restoreWindow: false)
    }
    
    // MARK: - Save Image to File
    func saveToFile() {
        guard let finalImage = renderCompositedImage() else {
            closeCapture(restoreWindow: false)
            return
        }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let defaultName = "Screenshot \(dateFormatter.string(from: Date())).png"
        
        overlayWindow?.orderOut(nil)
        
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [UTType.png]
        savePanel.nameFieldStringValue = defaultName
        savePanel.directoryURL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        savePanel.canCreateDirectories = true
        savePanel.isExtensionHidden = false
        
        NSApp.activate(ignoringOtherApps: true)
        
        savePanel.begin { [weak self] response in
            guard let self = self else { return }
            if response == .OK, let url = savePanel.url {
                if let tiff = finalImage.tiffRepresentation,
                   let rep = NSBitmapImageRep(data: tiff),
                   let png = rep.representation(using: .png, properties: [:]) {
                    try? png.write(to: url)
                    self.store?.showToast("Saved screenshot to \(url.lastPathComponent)")
                }
                let title = "Saved Screenshot (\(Int(self.state.cropRect.width))×\(Int(self.state.cropRect.height)))"
                self.store?.addScreenshotClip(
                    image: finalImage,
                    title: title,
                    extractedText: self.state.recognizedText,
                    detectedUrls: self.state.detectedQRCodes
                )
            }
            self.closeCapture(restoreWindow: false)
        }
    }
    
    // MARK: - Pin Screenshot to Floating Window
    func pinToScreen() {
        guard let finalImage = renderCompositedImage() else {
            closeCapture(restoreWindow: false)
            return
        }
        
        let crop = state.cropRect
        closeCapture(restoreWindow: false)
        FloatingPinController.shared.pin(image: finalImage, cropRect: crop)
        store?.showToast("Screenshot pinned to screen")
    }
    
    // MARK: - Copy Extracted Text (OCR)
    func copyExtractedText() {
        if let text = state.recognizedText, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            performCopyText(text)
            return
        }
        
        guard let cropped = state.currentCroppedImage else {
            store?.showToast("No text detected in selection")
            return
        }
        
        state.isAnalyzingVision = true
        VisionService.analyze(image: cropped) { [weak self] result in
            guard let self = self else { return }
            self.state.isAnalyzingVision = false
            self.state.recognizedText = result.text.isEmpty ? nil : result.text
            let trimmed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                self.performCopyText(trimmed)
            } else {
                self.store?.showToast("No text detected in selected area")
            }
        }
    }
    
    private func performCopyText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(trimmed, forType: .string)
        
        let words = trimmed.split(whereSeparator: \.isWhitespace).count
        store?.addClip(
            type: .text,
            title: "Extracted Text (\(words) words)",
            content: trimmed,
            previewText: trimmed,
            sourceAppName: "Screenshot OCR",
            sourceAppBundleId: "com.cosmic.ocr"
        )
        store?.showToast("Copied \(words) words to clipboard")
        NSSound(named: "Tink")?.play()
        
        closeCapture(restoreWindow: false)
    }
    
    // MARK: - Instant Text Extraction (Windows 11 Text Extractor Style)
    func performInstantTextExtraction(cropRect: CGRect) {
        guard let base = state.baseImage else {
            closeCapture(restoreWindow: false)
            return
        }
        guard cropRect.width > 4 && cropRect.height > 4 else {
            closeCapture(restoreWindow: false)
            return
        }
        
        let cropped = NSImage(size: cropRect.size)
        cropped.lockFocus()
        let sourceRect = CGRect(
            x: cropRect.origin.x,
            y: base.size.height - (cropRect.origin.y + cropRect.size.height),
            width: cropRect.size.width,
            height: cropRect.size.height
        )
        base.draw(in: CGRect(origin: .zero, size: cropRect.size), from: sourceRect, operation: .copy, fraction: 1.0)
        cropped.unlockFocus()
        
        state.isAnalyzingVision = true
        
        VisionService.analyze(image: cropped) { [weak self] result in
            guard let self = self else { return }
            self.state.isAnalyzingVision = false
            let trimmed = result.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                let pb = NSPasteboard.general
                pb.clearContents()
                pb.setString(trimmed, forType: .string)
                
                let words = trimmed.split(whereSeparator: \.isWhitespace).count
                self.store?.addClip(
                    type: .text,
                    title: "Extracted Text (\(words) words)",
                    content: trimmed,
                    previewText: trimmed,
                    sourceAppName: "Text Extractor",
                    sourceAppBundleId: "com.cosmic.text-extractor"
                )
                self.store?.showToast("Copied \(words) words to clipboard")
                NSSound(named: "Tink")?.play()
            } else {
                self.store?.showToast("No text detected in selected area")
            }
            self.closeCapture(restoreWindow: false)
        }
    }
    
    // MARK: - Handle Detected QR Code / Link
    func handleDetectedQRCode(_ payload: String) {
        if let url = URL(string: payload), payload.hasPrefix("http://") || payload.hasPrefix("https://") {
            NSWorkspace.shared.open(url)
            store?.showToast("Opened link in browser")
        } else {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(payload, forType: .string)
            store?.showToast("Copied QR data to clipboard")
        }
        
        store?.addClip(
            type: payload.hasPrefix("http") ? .url : .text,
            title: "QR Code Data",
            content: payload,
            previewText: payload,
            sourceAppName: "QR Scanner",
            sourceAppBundleId: "com.cosmic.qr"
        )
        NSSound(named: "Tink")?.play()
        closeCapture(restoreWindow: false)
    }
    
    // MARK: - Copy Eyedropper Color (Standalone Mode)
    func copyHoveredColor() {
        let hex = state.hoveredColorHex
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(hex, forType: .string)
        
        store?.addColorClip(hex: hex)
        store?.showToast("Copied \(hex) to clipboard")
        NSSound(named: "Tink")?.play()
        
        closeCapture(restoreWindow: true)
    }
    
    // MARK: - Apply Eyedropper Selection (Copy Color & Close Picker Option)
    func applyEyedropperSelection() {
        let hex = state.hoveredColorHex
        let rgb = state.hoveredColorRGB
        
        // 1. Copy color hex to system pasteboard
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(hex, forType: .string)
        
        // 2. Add to ClipboardStore history
        store?.addColorClip(hex: hex)
        
        // 3. Set as active annotation color
        let nsColor = NSColor(
            srgbRed: CGFloat(rgb.r) / 255.0,
            green: CGFloat(rgb.g) / 255.0,
            blue: CGFloat(rgb.b) / 255.0,
            alpha: 1.0
        )
        let color = Color(nsColor: nsColor)
        
        let customColor = ScreenCaptureColor(
            id: "custom_\(hex)",
            name: hex,
            color: color,
            nsColor: nsColor
        )
        state.activeColor = customColor
        
        // 4. Close the picking option: switch back to previous drawing tool or default to pencil
        state.activeTool = state.previousTool ?? .pencil
        
        store?.showToast("Copied & selected \(hex)")
        NSSound(named: "Tink")?.play()
    }
}
