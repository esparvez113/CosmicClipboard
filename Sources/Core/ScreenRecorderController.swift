import SwiftUI
import AppKit
import ScreenCaptureKit
import AVFoundation
import UniformTypeIdentifiers

// MARK: - Screen Extension for Display ID & Naming
extension NSScreen {
    var displayID: CGDirectDisplayID? {
        let key = NSDeviceDescriptionKey("NSScreenNumber")
        return deviceDescription[key] as? CGDirectDisplayID
    }
    
    var cleanName: String {
        let name = localizedName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !name.isEmpty { return name }
        if self == NSScreen.main {
            return "Main Display"
        }
        return "External Display"
    }
}

// MARK: - Capture Mode
enum ScreenRecordMode: String, CaseIterable {
    case section = "Specific Section"
    case window = "Specific Window"
    case fullScreen = "Entire Screen"
}

// MARK: - Window Target Representation
struct WindowRecordTarget: Identifiable, Equatable {
    let id: CGWindowID
    let window: SCWindow
    let appName: String
    let windowTitle: String
    let bundleIdentifier: String
    let frame: CGRect
    
    var displayName: String {
        if windowTitle.isEmpty {
            return appName
        }
        return "\(appName) — \(windowTitle)"
    }
    
    var appIcon: NSImage? {
        if !bundleIdentifier.isEmpty,
           let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier).first,
           let icon = app.icon {
            return icon
        }
        if let pid = window.owningApplication?.processID,
           let app = NSRunningApplication(processIdentifier: pid),
           let icon = app.icon {
            return icon
        }
        return NSWorkspace.shared.icon(for: .application)
    }
    
    static func == (lhs: WindowRecordTarget, rhs: WindowRecordTarget) -> Bool {
        return lhs.id == rhs.id && lhs.frame == rhs.frame
    }
}

// MARK: - Resolution Options
enum ScreenRecordResolution: Hashable, Equatable {
    case native
    case r4k
    case r2k
    case r1080p
    case r720p
    case r480p
    case custom(width: Int, height: Int)
    
    var title: String {
        switch self {
        case .native: return "Native"
        case .r4k: return "4K"
        case .r2k: return "2K"
        case .r1080p: return "1080p"
        case .r720p: return "720p"
        case .r480p: return "480p"
        case .custom: return "Custom"
        }
    }
}

// MARK: - Resize Handles
enum RecorderResizeHandle: CaseIterable {
    case topLeft
    case topCenter
    case topRight
    case midRight
    case bottomRight
    case bottomCenter
    case bottomLeft
    case midLeft
}

// MARK: - Recorder State
@MainActor
class ScreenRecorderState: ObservableObject {
    @Published var isSetupOpen: Bool = false
    @Published var isRecording: Bool = false
    @Published var isPaused: Bool = false
    @Published var countdownRemaining: Int = 0 // 3..1, 0 when recording
    @Published var elapsedSeconds: Int = 0
    
    // Mode & Region
    @Published var recordMode: ScreenRecordMode = .section
    @Published var sectionRect: CGRect = .zero
    @Published var isDraggingSection: Bool = false
    @Published var dragStartPoint: CGPoint? = nil
    @Published var dragCurrentPoint: CGPoint? = nil
    @Published var isResizing: Bool = false
    @Published var dragStartCropRect: CGRect = .zero
    
    // Window Mode
    @Published var availableWindows: [WindowRecordTarget] = []
    @Published var selectedWindow: WindowRecordTarget? = nil
    @Published var hoveredWindow: WindowRecordTarget? = nil
    
    // Panel Dragging
    @Published var panelOffset: CGSize = .zero
    @Published var dragStartPanelOffset: CGSize = .zero
    
    // Resolution & FPS Settings
    @Published var selectedResolution: ScreenRecordResolution = .r1080p
    @Published var selectedFPS: Int = 60
    @Published var showsCursor: Bool = true
    @Published var capturesAudio: Bool = false
    @Published var capturesMicrophone: Bool = false
    @Published var isMicMuted: Bool = false
    
    // Custom Inputs
    @Published var customWidthText: String = "1920"
    @Published var customHeightText: String = "1080"
    @Published var customFpsText: String = "60"
    @Published var isCustomResolutionActive: Bool = false
    @Published var isCustomFpsActive: Bool = false
    
    // Target Screen
    @Published var targetScreen: NSScreen = NSScreen.main ?? NSScreen.screens.first!
    
    // Completion Info
    @Published var showCompletionToast: Bool = false
    @Published var lastRecordedURL: URL? = nil
    @Published var lastDurationFormatted: String = "0:00"
    @Published var lastDimensionsFormatted: String = ""
    @Published var lastFileSizeFormatted: String = ""
    
    // Prompt & Preview Modal Info
    @Published var isPromptOpen: Bool = false
    @Published var tempVideoURL: URL? = nil
    @Published var tempThumbnail: NSImage? = nil
    @Published var tempDuration: Double = 0
    @Published var tempWidth: Int = 1920
    @Published var tempHeight: Int = 1080
    @Published var tempFPS: Int = 60
    @Published var tempFileSize: Int = 0
    
    func reset() {
        isSetupOpen = false
        isRecording = false
        isPaused = false
        countdownRemaining = 0
        elapsedSeconds = 0
        isDraggingSection = false
        dragStartPoint = nil
        dragCurrentPoint = nil
        isResizing = false
        dragStartCropRect = .zero
        availableWindows = []
        selectedWindow = nil
        hoveredWindow = nil
        panelOffset = .zero
        dragStartPanelOffset = .zero
        showCompletionToast = false
        isPromptOpen = false
        tempVideoURL = nil
        tempThumbnail = nil
        tempDuration = 0
        tempWidth = 1920
        tempHeight = 1080
        tempFPS = 60
        tempFileSize = 0
        isMicMuted = false
    }
}

// MARK: - Screen CaptureKit Pipeline
class ScreenRecorderPipeline: NSObject, SCStreamOutput, SCStreamDelegate {
    private var stream: SCStream?
    private var assetWriter: AVAssetWriter?
    private var videoInput: AVAssetWriterInput?
    private var audioInput: AVAssetWriterInput?
    private var micInput: AVAssetWriterInput?
    
    private var isSessionStarted: Bool = false
    private var isPaused: Bool = false
    private var pauseStartTime: CMTime = .zero
    private var totalPausedDuration: CMTime = .zero
    private var isMicMuted: Bool = false
    
    let outputURL: URL
    let targetWidth: Int
    let targetHeight: Int
    let fps: Int
    let showsCursor: Bool
    let capturesAudio: Bool
    let capturesMicrophone: Bool
    
    private let processingQueue = DispatchQueue(label: "com.cosmic.recorder.pipeline", qos: .userInteractive)
    
    init(outputURL: URL, targetWidth: Int, targetHeight: Int, fps: Int, showsCursor: Bool, capturesAudio: Bool, capturesMicrophone: Bool) {
        self.outputURL = outputURL
        self.targetWidth = targetWidth
        self.targetHeight = targetHeight
        self.fps = fps
        self.showsCursor = showsCursor
        self.capturesAudio = capturesAudio
        self.capturesMicrophone = capturesMicrophone
        super.init()
    }
    
    func startCapture(display: SCDisplay, sourceRect: CGRect?, excludedWindows: [SCWindow]) async throws {
        let filter = SCContentFilter(display: display, excludingWindows: excludedWindows)
        try await startStream(filter: filter, sourceRect: sourceRect)
    }
    
    func startWindowCapture(filter: SCContentFilter) async throws {
        try await startStream(filter: filter, sourceRect: nil)
    }
    
    private func startStream(filter: SCContentFilter, sourceRect: CGRect?) async throws {
        let config = SCStreamConfiguration()
        if let rect = sourceRect {
            config.sourceRect = rect
        }
        config.width = targetWidth
        config.height = targetHeight
        config.minimumFrameInterval = CMTime(value: 1, timescale: CMTimeScale(fps))
        config.showsCursor = showsCursor
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.capturesAudio = capturesAudio
        
        if capturesMicrophone {
            if #available(macOS 15.0, *) {
                config.captureMicrophone = true
                // Leaving microphoneCaptureDeviceID as nil automatically uses the system default microphone
                config.microphoneCaptureDeviceID = nil
            }
        }
        
        try? FileManager.default.removeItem(at: outputURL)
        
        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
        
        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: targetWidth,
            AVVideoHeightKey: targetHeight,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: max(2_000_000, targetWidth * targetHeight * fps / 10),
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel
            ]
        ]
        
        let vInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        vInput.expectsMediaDataInRealTime = true
        writer.add(vInput)
        
        if capturesAudio {
            let audioSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48000,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 128000
            ]
            let aInput = AVAssetWriterInput(mediaType: .audio, outputSettings: audioSettings)
            aInput.expectsMediaDataInRealTime = true
            writer.add(aInput)
            self.audioInput = aInput
        }
        
        if capturesMicrophone {
            let micSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48000,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 128000
            ]
            let mInput = AVAssetWriterInput(mediaType: .audio, outputSettings: micSettings)
            mInput.expectsMediaDataInRealTime = true
            writer.add(mInput)
            self.micInput = mInput
        }
        
        writer.startWriting()
        self.assetWriter = writer
        self.videoInput = vInput
        
        let stream = SCStream(filter: filter, configuration: config, delegate: self)
        try stream.addStreamOutput(self, type: .screen, sampleHandlerQueue: processingQueue)
        if capturesAudio {
            try? stream.addStreamOutput(self, type: .audio, sampleHandlerQueue: processingQueue)
        }
        if capturesMicrophone {
            if #available(macOS 15.0, *) {
                try? stream.addStreamOutput(self, type: .microphone, sampleHandlerQueue: processingQueue)
            }
        }
        
        try await stream.startCapture()
        self.stream = stream
    }
    
    func setPaused(_ paused: Bool) {
        processingQueue.async { [weak self] in
            guard let self = self else { return }
            if paused && !self.isPaused {
                self.isPaused = true
                self.pauseStartTime = CMClockGetTime(CMClockGetHostTimeClock())
            } else if !paused && self.isPaused {
                self.isPaused = false
                let now = CMClockGetTime(CMClockGetHostTimeClock())
                let diff = CMTimeSubtract(now, self.pauseStartTime)
                self.totalPausedDuration = CMTimeAdd(self.totalPausedDuration, diff)
            }
        }
    }
    
    func setMicMuted(_ muted: Bool) {
        processingQueue.async { [weak self] in
            self?.isMicMuted = muted
        }
    }
    
    private func adjustBufferTimingIfNeeded(_ sampleBuffer: CMSampleBuffer) -> CMSampleBuffer {
        guard totalPausedDuration > .zero else { return sampleBuffer }
        let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
        let adjustedPTS = CMTimeSubtract(pts, totalPausedDuration)
        var timing = CMSampleTimingInfo(
            duration: CMSampleBufferGetDuration(sampleBuffer),
            presentationTimeStamp: adjustedPTS,
            decodeTimeStamp: CMSampleBufferGetDecodeTimeStamp(sampleBuffer)
        )
        var newBuffer: CMSampleBuffer?
        if CMSampleBufferCreateCopyWithNewTiming(
            allocator: kCFAllocatorDefault,
            sampleBuffer: sampleBuffer,
            sampleTimingEntryCount: 1,
            sampleTimingArray: &timing,
            sampleBufferOut: &newBuffer
        ) == noErr, let validBuffer = newBuffer {
            return validBuffer
        }
        return sampleBuffer
    }
    
    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard sampleBuffer.isValid else { return }
        
        if type == .screen {
            guard let input = videoInput, input.isReadyForMoreMediaData else { return }
            
            guard let attachments = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
                  let attachment = attachments.first,
                  let statusRaw = attachment[.status] as? Int,
                  let status = SCFrameStatus(rawValue: statusRaw),
                  status == .complete else {
                return
            }
            
            let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            
            if !isSessionStarted {
                assetWriter?.startSession(atSourceTime: pts)
                isSessionStarted = true
            }
            
            if isPaused { return }
            
            let bufferToAppend = adjustBufferTimingIfNeeded(sampleBuffer)
            input.append(bufferToAppend)
        } else if type == .audio {
            guard capturesAudio, let input = audioInput, input.isReadyForMoreMediaData, isSessionStarted, !isPaused else { return }
            let adjusted = adjustBufferTimingIfNeeded(sampleBuffer)
            input.append(adjusted)
        } else {
            if #available(macOS 15.0, *) {
                if type == .microphone {
                    guard capturesMicrophone, !isMicMuted, let input = micInput, input.isReadyForMoreMediaData, isSessionStarted, !isPaused else { return }
                    let adjusted = adjustBufferTimingIfNeeded(sampleBuffer)
                    input.append(adjusted)
                }
            }
        }
    }
    
    func stop() async -> URL? {
        try? await stream?.stopCapture()
        stream = nil
        
        videoInput?.markAsFinished()
        audioInput?.markAsFinished()
        micInput?.markAsFinished()
        await assetWriter?.finishWriting()
        assetWriter = nil
        
        return outputURL
    }
}

// MARK: - Windows
class ScreenRecorderOverlayWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
    
    override func cancelOperation(_ sender: Any?) {
        ScreenRecorderController.shared.cancelRecording()
        ScreenRecorderController.shared.closeSetup()
    }
    
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // ESC
            ScreenRecorderController.shared.cancelRecording()
            ScreenRecorderController.shared.closeSetup()
            return
        }
        super.keyDown(with: event)
    }
    
    override func sendEvent(_ event: NSEvent) {
        if (event.type == .leftMouseDown || event.type == .rightMouseDown) && !self.isKeyWindow {
            self.makeKey()
        }
        super.sendEvent(event)
    }
}

class ScreenRecorderHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        return true
    }
}

class ScreenRecordingBarWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

class ScreenRecordingFrameWindow: NSWindow {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

class ScreenRecordingPromptWindow: NSWindow {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - Main Screen Recorder Controller
@MainActor
class ScreenRecorderController {
    static let shared = ScreenRecorderController()
    
    let state = ScreenRecorderState()
    private weak var store: ClipboardStore?
    
    private var overlayWindows: [NSWindow] = []
    private var barWindow: NSWindow?
    private var frameWindow: NSWindow?
    private var promptWindow: NSWindow?
    private var promptKeyMonitor: Any?
    private var setupEscLocalMonitor: Any?
    private var setupEscGlobalMonitor: Any?
    
    private var pipeline: ScreenRecorderPipeline?
    private var elapsedTimer: Timer?
    private var countdownTimer: Timer?
    
    private init() {}
    
    // MARK: - Open Setup Overlay
    func startSetup(store: ClipboardStore) {
        self.store = store
        if state.isRecording || state.countdownRemaining > 0 { return }
        closeSetup()
        
        // Hide Cosmic Clipboard main window
        WindowManager.shared.hideWindow()
        
        // Check Screen Capture Permissions
        if !CGPreflightScreenCaptureAccess() {
            CGRequestScreenCaptureAccess()
            store.showToast("Please allow Screen Recording in System Settings")
            if let settingsURL = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
                NSWorkspace.shared.open(settingsURL)
            }
            return
        }
        
        // Start ESC monitors immediately across the entire system via Carbon
        HotkeyManager.shared.registerEscapeHotkey { [weak self] in
            self?.cancelRecording()
            self?.closeSetup()
        }
        
        setupEscLocalMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                self?.cancelRecording()
                self?.closeSetup()
                return nil
            }
            return event
        }
        setupEscGlobalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // ESC
                DispatchQueue.main.async {
                    self?.cancelRecording()
                    self?.closeSetup()
                }
            }
        }
        
        // Query running windows immediately so user can record a specific window
        refreshAvailableWindows()
        
        // Identify target screen where mouse currently is
        let mouseLoc = NSEvent.mouseLocation
        let targetScreen = NSScreen.screens.first(where: { NSPointInRect(mouseLoc, $0.frame) })
            ?? NSScreen.main
            ?? NSScreen.screens.first!
        
        state.targetScreen = targetScreen
        
        // Default section: 800x500 centered on target screen
        let screenW = targetScreen.frame.width
        let screenH = targetScreen.frame.height
        let defaultW: CGFloat = min(960, screenW - 100)
        let defaultH: CGFloat = min(540, screenH - 120)
        state.sectionRect = CGRect(
            x: (screenW - defaultW) / 2,
            y: (screenH - defaultH) / 2,
            width: defaultW,
            height: defaultH
        )
        
        state.isSetupOpen = true
        state.countdownRemaining = 0
        state.isRecording = false
        state.isPaused = false
        state.elapsedSeconds = 0
        
        // Present Setup Windows on EVERY connected display so user can drag on ANY monitor
        var windows: [NSWindow] = []
        for screen in NSScreen.screens {
            let window = ScreenRecorderOverlayWindow(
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
            
            let view = ScreenRecorderOverlayView(state: state, controller: self, screen: screen)
            window.contentView = ScreenRecorderHostingView(rootView: view)
            window.orderFrontRegardless()
            windows.append(window)
        }
        self.overlayWindows = windows
        
        if let targetWin = windows.first(where: { $0.frame == targetScreen.frame }) {
            targetWin.makeKeyAndOrderFront(nil)
        }
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
        NSApp.activate(ignoringOtherApps: true)
    }
    
    func closeSetup() {
        HotkeyManager.shared.unregisterEscapeHotkey()
        if let m = setupEscLocalMonitor {
            NSEvent.removeMonitor(m)
            setupEscLocalMonitor = nil
        }
        if let gm = setupEscGlobalMonitor {
            NSEvent.removeMonitor(gm)
            setupEscGlobalMonitor = nil
        }
        for win in overlayWindows {
            win.orderOut(nil)
        }
        overlayWindows.removeAll()
        state.isSetupOpen = false
    }
    
    // MARK: - Window Helpers
    func refreshAvailableWindows() {
        Task { @MainActor [weak self] in
            guard let self = self else { return }
            do {
                let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                let myPID = ProcessInfo.processInfo.processIdentifier
                let ignoredApps = ["Dock", "Window Server", "Notification Center", "SystemUIServer", "Control Center"]
                
                let filtered = content.windows.compactMap { w -> WindowRecordTarget? in
                    guard let app = w.owningApplication,
                          app.processID != myPID,
                          !app.applicationName.isEmpty,
                          w.windowLayer == 0,
                          w.frame.width > 50,
                          w.frame.height > 50 else {
                        return nil
                    }
                    if ignoredApps.contains(app.applicationName) {
                        return nil
                    }
                    return WindowRecordTarget(
                        id: w.windowID,
                        window: w,
                        appName: app.applicationName,
                        windowTitle: w.title ?? "",
                        bundleIdentifier: app.bundleIdentifier,
                        frame: w.frame
                    )
                }
                self.state.availableWindows = filtered
                if self.state.selectedWindow == nil || !filtered.contains(where: { $0.id == self.state.selectedWindow?.id }) {
                    self.state.selectedWindow = filtered.first
                }
            } catch {
                print("Failed to fetch available windows:", error)
            }
        }
    }
    
    func selectWindow(_ target: WindowRecordTarget) {
        state.selectedWindow = target
        if let scr = findScreen(for: target) {
            switchTargetScreen(to: scr, resetSection: false)
        }
    }
    
    func findScreen(for target: WindowRecordTarget) -> NSScreen? {
        var bestScreen: NSScreen? = nil
        var maxArea: CGFloat = 0
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        
        for s in NSScreen.screens {
            let sQuartzOriginX = s.frame.origin.x
            let sQuartzOriginY = primaryH - (s.frame.origin.y + s.frame.height)
            let sQuartzRect = CGRect(x: sQuartzOriginX, y: sQuartzOriginY, width: s.frame.width, height: s.frame.height)
            let inter = sQuartzRect.intersection(target.frame)
            if !inter.isNull {
                let area = inter.width * inter.height
                if area > maxArea {
                    maxArea = area
                    bestScreen = s
                }
            }
        }
        return bestScreen ?? NSScreen.main
    }
    
    static func localRect(for windowFrame: CGRect, on screen: NSScreen) -> CGRect {
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        let sQuartzOriginX = screen.frame.origin.x
        let sQuartzOriginY = primaryH - (screen.frame.origin.y + screen.frame.height)
        let localX = windowFrame.origin.x - sQuartzOriginX
        let localY = windowFrame.origin.y - sQuartzOriginY
        return CGRect(x: localX, y: localY, width: windowFrame.width, height: windowFrame.height)
    }
    
    // MARK: - Multi-Monitor Switching
    func switchTargetScreen(to screen: NSScreen, resetSection: Bool = true) {
        if state.targetScreen.displayID == screen.displayID && state.targetScreen.frame == screen.frame {
            return
        }
        state.targetScreen = screen
        state.panelOffset = .zero
        state.dragStartPanelOffset = .zero
        
        // Recalculate default section for the new monitor only if requested
        if resetSection {
            let screenW = screen.frame.width
            let screenH = screen.frame.height
            let defaultW: CGFloat = min(960, screenW - 100)
            let defaultH: CGFloat = min(540, screenH - 120)
            state.sectionRect = CGRect(
                x: (screenW - defaultW) / 2,
                y: (screenH - defaultH) / 2,
                width: defaultW,
                height: defaultH
            )
        }
        
        // Make the selected screen's window key
        if let targetWin = overlayWindows.first(where: {
            if let wID = $0.screen?.displayID, let sID = screen.displayID { return wID == sID }
            return $0.frame == screen.frame
        }) {
            targetWin.makeKeyAndOrderFront(nil)
        }
    }
    
    // MARK: - Start Recording with Countdown
    func initiateRecording() {
        state.countdownRemaining = 3
        
        countdownTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self = self else {
                    timer.invalidate()
                    return
                }
                if self.state.countdownRemaining > 1 {
                    self.state.countdownRemaining -= 1
                    NSSound(named: "Tink")?.play()
                } else {
                    timer.invalidate()
                    self.countdownTimer = nil
                    self.state.countdownRemaining = 0
                    self.beginRecording()
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.countdownTimer = timer
    }
    
    private func beginRecording() {
        closeSetup()
        
        Task { [weak self] in
            guard let self = self else { return }
            do {
                if self.state.recordMode == .window {
                    guard let target = self.state.selectedWindow else {
                        self.store?.showToast("Please select a window to record")
                        self.closeRecordingWindows()
                        return
                    }
                    
                    let content = try await SCShareableContent.excludingDesktopWindows(true, onScreenWindowsOnly: true)
                    guard let liveWindow = content.windows.first(where: { $0.windowID == target.id }) else {
                        self.store?.showToast("Selected window is no longer available")
                        self.closeRecordingWindows()
                        return
                    }
                    
                    let (outW, outH) = self.calculateOutputDimensions(
                        sourceRect: CGRect(origin: .zero, size: liveWindow.frame.size),
                        resolution: self.state.selectedResolution,
                        screen: self.state.targetScreen
                    )
                    
                    let tempDir = FileManager.default.temporaryDirectory
                    let tempFilename = "cosmic_rec_\(UUID().uuidString).mp4"
                    let outputURL = tempDir.appendingPathComponent(tempFilename)
                    
                    let pipeline = ScreenRecorderPipeline(
                        outputURL: outputURL,
                        targetWidth: outW,
                        targetHeight: outH,
                        fps: self.state.selectedFPS,
                        showsCursor: self.state.showsCursor,
                        capturesAudio: self.state.capturesAudio,
                        capturesMicrophone: self.state.capturesMicrophone
                    )
                    
                    let filter = SCContentFilter(desktopIndependentWindow: liveWindow)
                    try await pipeline.startWindowCapture(filter: filter)
                    
                    await MainActor.run {
                        self.pipeline = pipeline
                        self.state.isRecording = true
                        self.state.isPaused = false
                        self.state.elapsedSeconds = 0
                        
                        self.elapsedTimer?.invalidate()
                        let eTimer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
                            Task { @MainActor [weak self] in
                                guard let self = self, self.state.isRecording, !self.state.isPaused else { return }
                                self.state.elapsedSeconds += 1
                            }
                        }
                        RunLoop.main.add(eTimer, forMode: .common)
                        self.elapsedTimer = eTimer
                        
                        self.presentRecordingBar()
                        self.presentWindowFrame(rect: liveWindow.frame)
                        NSSound(named: "Pop")?.play()
                    }
                    return
                }
                
                // Specific Section or Entire Screen
                let content = try await SCShareableContent.current
                
                // Match display by targetScreen displayID for exact multi-monitor support
                let targetDisplayID = self.state.targetScreen.displayID
                let display = content.displays.first(where: { $0.displayID == targetDisplayID })
                    ?? content.displays.first!
                
                // Calculate output dimensions
                let sourceRect: CGRect? = (self.state.recordMode == .section) ? self.state.sectionRect : nil
                let (outW, outH) = self.calculateOutputDimensions(
                    sourceRect: sourceRect ?? CGRect(x: 0, y: 0, width: CGFloat(display.width), height: CGFloat(display.height)),
                    resolution: self.state.selectedResolution,
                    screen: self.state.targetScreen
                )
                
                // Exclude Cosmic Clipboard windows so controls never appear in video
                let myWindows = content.windows.filter {
                    $0.owningApplication?.processID == ProcessInfo.processInfo.processIdentifier
                }
                
                // Record to temporary file first (only moved to permanent storage when user copies or saves!)
                let tempDir = FileManager.default.temporaryDirectory
                let tempFilename = "cosmic_rec_\(UUID().uuidString).mp4"
                let outputURL = tempDir.appendingPathComponent(tempFilename)
                
                let pipeline = ScreenRecorderPipeline(
                    outputURL: outputURL,
                    targetWidth: outW,
                    targetHeight: outH,
                    fps: self.state.selectedFPS,
                    showsCursor: self.state.showsCursor,
                    capturesAudio: self.state.capturesAudio,
                    capturesMicrophone: self.state.capturesMicrophone
                )
                
                try await pipeline.startCapture(
                    display: display,
                    sourceRect: sourceRect,
                    excludedWindows: myWindows
                )
                
                await MainActor.run {
                    self.pipeline = pipeline
                    self.state.isRecording = true
                    self.state.isPaused = false
                    self.state.elapsedSeconds = 0
                    
                    // Start elapsed timer on common RunLoop mode so it never stalls during tracking
                    self.elapsedTimer?.invalidate()
                    let eTimer = Timer(timeInterval: 1.0, repeats: true) { [weak self] _ in
                        Task { @MainActor [weak self] in
                            guard let self = self, self.state.isRecording, !self.state.isPaused else { return }
                            self.state.elapsedSeconds += 1
                        }
                    }
                    RunLoop.main.add(eTimer, forMode: .common)
                    self.elapsedTimer = eTimer
                    
                    // Show floating recording bar & section frame
                    self.presentRecordingBar()
                    if self.state.recordMode == .section {
                        self.presentSectionFrame(rect: self.state.sectionRect)
                    }
                    
                    NSSound(named: "Pop")?.play()
                }
            } catch {
                let errStr = "Failed to start recording: \(error.localizedDescription) details: \(error)\n"
                try? errStr.write(to: URL(fileURLWithPath: "/tmp/cosmic_rec_error.log"), atomically: true, encoding: .utf8)
                print("Failed to start recording:", error)
                await MainActor.run {
                    self.store?.showToast("Failed to start screen recording")
                    self.closeRecordingWindows()
                }
            }
        }
    }
    
    // MARK: - Dimension Calculation
    func calculateOutputDimensions(sourceRect: CGRect, resolution: ScreenRecordResolution, screen: NSScreen) -> (width: Int, height: Int) {
        if state.isCustomResolutionActive,
           let customW = Int(state.customWidthText),
           let customH = Int(state.customHeightText),
           customW > 10, customH > 10 {
            return (max(2, (customW / 2) * 2), max(2, (customH / 2) * 2))
        }
        
        switch resolution {
        case .native:
            let w = Int(sourceRect.width)
            let h = Int(sourceRect.height)
            return (max(2, (w / 2) * 2), max(2, (h / 2) * 2))
            
        case .r4k:
            let maxDimW: CGFloat = 3840
            let maxDimH: CGFloat = 2160
            let aspect = sourceRect.width / max(1, sourceRect.height)
            var w = maxDimW
            var h = w / aspect
            if h > maxDimH {
                h = maxDimH
                w = h * aspect
            }
            return (max(2, (Int(w) / 2) * 2), max(2, (Int(h) / 2) * 2))
            
        case .r2k:
            let maxDimW: CGFloat = 2560
            let maxDimH: CGFloat = 1440
            let aspect = sourceRect.width / max(1, sourceRect.height)
            var w = maxDimW
            var h = w / aspect
            if h > maxDimH {
                h = maxDimH
                w = h * aspect
            }
            return (max(2, (Int(w) / 2) * 2), max(2, (Int(h) / 2) * 2))
            
        case .r1080p:
            let maxDimW: CGFloat = 1920
            let maxDimH: CGFloat = 1080
            let aspect = sourceRect.width / max(1, sourceRect.height)
            var w = maxDimW
            var h = w / aspect
            if h > maxDimH {
                h = maxDimH
                w = h * aspect
            }
            return (max(2, (Int(w) / 2) * 2), max(2, (Int(h) / 2) * 2))
            
        case .r720p:
            let maxDimW: CGFloat = 1280
            let maxDimH: CGFloat = 720
            let aspect = sourceRect.width / max(1, sourceRect.height)
            var w = maxDimW
            var h = w / aspect
            if h > maxDimH {
                h = maxDimH
                w = h * aspect
            }
            return (max(2, (Int(w) / 2) * 2), max(2, (Int(h) / 2) * 2))
            
        case .r480p:
            let maxDimW: CGFloat = 854
            let maxDimH: CGFloat = 480
            let aspect = sourceRect.width / max(1, sourceRect.height)
            var w = maxDimW
            var h = w / aspect
            if h > maxDimH {
                h = maxDimH
                w = h * aspect
            }
            return (max(2, (Int(w) / 2) * 2), max(2, (Int(h) / 2) * 2))
            
        case .custom(let w, let h):
            return (max(2, (w / 2) * 2), max(2, (h / 2) * 2))
        }
    }
    
    // MARK: - Toggle Pause / Resume
    func togglePause() {
        guard state.isRecording else { return }
        state.isPaused.toggle()
        pipeline?.setPaused(state.isPaused)
    }
    
    // MARK: - Toggle Microphone
    func toggleMicrophone() {
        let status = AVCaptureDevice.authorizationStatus(for: .audio)
        switch status {
        case .authorized:
            state.capturesMicrophone.toggle()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
                DispatchQueue.main.async {
                    guard let self = self else { return }
                    if granted {
                        self.state.capturesMicrophone = true
                    } else {
                        self.state.capturesMicrophone = false
                    }
                }
            }
        case .denied, .restricted:
            showMicrophonePermissionAlert()
        @unknown default:
            break
        }
    }
    
    // MARK: - Toggle Mic Mute During Recording
    func toggleMicMute() {
        guard state.capturesMicrophone, state.isRecording else { return }
        state.isMicMuted.toggle()
        pipeline?.setMicMuted(state.isMicMuted)
    }
    
    // MARK: - Microphone Permission Alert
    func showMicrophonePermissionAlert() {
        let alert = NSAlert()
        alert.messageText = "Microphone Permission Needed"
        alert.informativeText = "Cosmic Clipboard needs microphone permission to record your voice during screen recordings.\n\nPlease enable Microphone in System Settings > Privacy & Security > Microphone."
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Open System Settings")
        alert.addButton(withTitle: "Cancel")
        let response = alert.runModal()
        if response == .alertFirstButtonReturn {
            if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
                NSWorkspace.shared.open(url)
            }
        }
    }
    
    // MARK: - Stop Recording
    func stopRecording() {
        guard state.isRecording else { return }
        
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        
        closeRecordingWindows()
        
        Task { [weak self] in
            guard let self = self else { return }
            guard let pipeline = self.pipeline, let videoURL = await pipeline.stop() else {
                self.state.reset()
                return
            }
            self.pipeline = nil
            self.state.isRecording = false
            
            // Generate thumbnail & metadata
            let duration = Self.getVideoDuration(for: videoURL)
            let thumbnail = Self.generateThumbnail(for: videoURL) ?? NSImage()
            let sizeBytes = (try? FileManager.default.attributesOfItem(atPath: videoURL.path)[.size] as? Int) ?? 0
            
            let durationFormatted = String(format: "%d:%02d", Int(duration) / 60, Int(duration) % 60)
            let fileSizeFormatted = ByteCountFormatter.string(fromByteCount: Int64(sizeBytes), countStyle: .file)
            let dimsFormatted = "\(pipeline.targetWidth)×\(pipeline.targetHeight) • \(pipeline.fps)fps"
            
            self.state.tempVideoURL = videoURL
            self.state.tempThumbnail = thumbnail
            self.state.tempDuration = duration
            self.state.tempWidth = pipeline.targetWidth
            self.state.tempHeight = pipeline.targetHeight
            self.state.tempFPS = pipeline.fps
            self.state.tempFileSize = sizeBytes
            
            self.state.lastRecordedURL = videoURL
            self.state.lastDurationFormatted = durationFormatted
            self.state.lastDimensionsFormatted = dimsFormatted
            self.state.lastFileSizeFormatted = fileSizeFormatted
            
            NSSound(named: "Pop")?.play()
            
            // Present Prompt Window instead of automatically saving!
            self.presentRecordingPrompt()
        }
    }
    
    // MARK: - Cancel / Discard Recording
    func cancelRecording() {
        elapsedTimer?.invalidate()
        elapsedTimer = nil
        
        closeRecordingWindows()
        
        Task { [weak self] in
            guard let self = self else { return }
            if let pipeline = self.pipeline {
                let url = await pipeline.stop()
                if let u = url {
                    try? FileManager.default.removeItem(at: u)
                }
                self.pipeline = nil
            }
            self.state.reset()
            self.store?.showToast("Recording discarded")
        }
    }
    
    // MARK: - Copy Recorded Video to Clipboard (Single Copy with Preview in History)
    func copyRecordedVideoToClipboard() {
        guard let tempURL = state.tempVideoURL,
              let thumbnail = state.tempThumbnail else {
            closeRecordingPrompt()
            return
        }
        
        // Output destination folder ~/Movies/Cosmic Recordings
        let moviesDir = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let recordingsDir = moviesDir.appendingPathComponent("Cosmic Recordings")
        try? FileManager.default.createDirectory(at: recordingsDir, withIntermediateDirectories: true)
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let filename = "Screen Recording \(dateFormatter.string(from: Date())).mp4"
        let destURL = recordingsDir.appendingPathComponent(filename)
        
        try? FileManager.default.removeItem(at: destURL)
        do {
            try FileManager.default.moveItem(at: tempURL, to: destURL)
        } catch {
            try? FileManager.default.copyItem(at: tempURL, to: destURL)
            try? FileManager.default.removeItem(at: tempURL)
        }
        
        // Suppress clipboard monitor from duplicating this clip as a generic doc card!
        store?.isSelfCopying = true
        
        // Write video file URL to NSPasteboard.general
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.writeObjects([destURL as NSURL])
        
        // Add ONE single visual video clip (with thumbnail, play button, badge) to Cosmic Clipboard store
        store?.addVideoRecordingClip(
            videoURL: destURL,
            thumbnail: thumbnail,
            durationSeconds: state.tempDuration,
            width: state.tempWidth,
            height: state.tempHeight,
            fps: state.tempFPS
        )
        
        store?.showToast("Recording copied to clipboard")
        NSSound(named: "Tink")?.play()
        
        // Reset suppression after a short delay
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 800_000_000)
            self?.store?.isSelfCopying = false
        }
        
        closeRecordingPrompt()
        state.reset()
    }
    
    // MARK: - Save Recorded Video to File
    func saveRecordedVideoToFile() {
        guard let tempURL = state.tempVideoURL,
              let thumbnail = state.tempThumbnail else {
            closeRecordingPrompt()
            state.reset()
            return
        }
        
        let dateFormatter = DateFormatter()
        dateFormatter.dateFormat = "yyyy-MM-dd 'at' HH.mm.ss"
        let defaultName = "Screen Recording \(dateFormatter.string(from: Date())).mp4"
        
        let savePanel = NSSavePanel()
        savePanel.allowedContentTypes = [UTType.mpeg4Movie]
        savePanel.nameFieldStringValue = defaultName
        savePanel.directoryURL = FileManager.default.urls(for: .moviesDirectory, in: .userDomainMask).first
            ?? FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask).first
        savePanel.canCreateDirectories = true
        savePanel.isExtensionHidden = false
        
        NSApp.activate(ignoringOtherApps: true)
        
        savePanel.begin { [weak self] response in
            guard let self = self else { return }
            if response == .OK, let destURL = savePanel.url {
                try? FileManager.default.removeItem(at: destURL)
                do {
                    try FileManager.default.copyItem(at: tempURL, to: destURL)
                    try? FileManager.default.removeItem(at: tempURL)
                } catch {
                    print("Failed to save recording to file:", error)
                }
                
                // Add ONE single visual video clip to Cosmic Clipboard Store
                self.store?.addVideoRecordingClip(
                    videoURL: destURL,
                    thumbnail: thumbnail,
                    durationSeconds: self.state.tempDuration,
                    width: self.state.tempWidth,
                    height: self.state.tempHeight,
                    fps: self.state.tempFPS
                )
                
                self.store?.showToast("Saved recording to \(destURL.lastPathComponent)")
                NSSound(named: "Tink")?.play()
                self.closeRecordingPrompt()
                self.state.reset()
            }
        }
    }
    
    // MARK: - Discard Recorded Video
    func discardRecordedVideo() {
        if let tempURL = state.tempVideoURL {
            try? FileManager.default.removeItem(at: tempURL)
        }
        closeRecordingPrompt()
        state.reset()
        store?.showToast("Recording discarded")
    }
    
    // MARK: - Present Prompt Window
    func presentRecordingPrompt() {
        closeRecordingPrompt()
        state.isPromptOpen = true
        
        // Listen for ESC to discard recording via Carbon hotkey
        HotkeyManager.shared.registerEscapeHotkey { [weak self] in
            self?.discardRecordedVideo()
        }
        
        let mouseLoc = NSEvent.mouseLocation
        let screen = NSScreen.screens.first(where: { NSPointInRect(mouseLoc, $0.frame) })
            ?? state.targetScreen
        let promptW: CGFloat = 540
        let promptH: CGFloat = 430
        
        let targetX = screen.frame.origin.x + (screen.frame.width - promptW) / 2
        let targetY = screen.frame.origin.y + (screen.frame.height - promptH) / 2
        
        let window = ScreenRecordingPromptWindow(
            contentRect: CGRect(x: targetX, y: targetY, width: promptW, height: promptH),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.level = .floating
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        let view = ScreenRecordingPromptView(state: state, controller: self)
        window.contentView = NSHostingView(rootView: view)
        
        // Keyboard event monitor
        promptKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self, self.state.isPromptOpen, !event.isARepeat else { return event }
            // Esc (53) -> Discard
            if event.keyCode == 53 {
                self.discardRecordedVideo()
                return nil
            }
            // Cmd+C (8) or Cmd+Return (36) -> Copy
            if (event.keyCode == 8 && event.modifierFlags.contains(.command)) ||
               (event.keyCode == 36 && event.modifierFlags.contains(.command)) {
                self.copyRecordedVideoToClipboard()
                return nil
            }
            // Cmd+S (1) -> Save
            if event.keyCode == 1 && event.modifierFlags.contains(.command) {
                self.saveRecordedVideoToFile()
                return nil
            }
            return event
        }
        
        self.promptWindow = window
        window.makeKeyAndOrderFront(nil)
        NSRunningApplication.current.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
        NSApp.activate(ignoringOtherApps: true)
    }
    
    func closeRecordingPrompt() {
        HotkeyManager.shared.unregisterEscapeHotkey()
        if let monitor = promptKeyMonitor {
            NSEvent.removeMonitor(monitor)
            promptKeyMonitor = nil
        }
        promptWindow?.orderOut(nil)
        promptWindow = nil
        state.isPromptOpen = false
    }
    
    private func closeRecordingWindows() {
        barWindow?.orderOut(nil)
        barWindow = nil
        frameWindow?.orderOut(nil)
        frameWindow = nil
    }
    
    // MARK: - Present Floating Recording Bar
    private func presentRecordingBar() {
        let screen = state.targetScreen
        let barW: CGFloat = state.capturesMicrophone ? 395 : 360
        let barH: CGFloat = 46
        let vis = screen.visibleFrame
        
        let centerX = vis.minX + (vis.width - barW) / 2
        
        // Position intelligently so it is NEVER hidden under the Dock or Notch:
        // On macOS:
        // vis.maxY is immediately below the menu bar and camera notch.
        // vis.minY is immediately above the Dock.
        var startY: CGFloat = 0
        if state.recordMode == .section && state.sectionRect.height > 40 {
            // Convert sectionRect to screen coordinates
            let sectionScreenMinY = screen.frame.origin.y + (screen.frame.height - state.sectionRect.origin.y - state.sectionRect.height)
            let sectionScreenMaxY = screen.frame.origin.y + (screen.frame.height - state.sectionRect.origin.y)
            
            // If section is near the top (above midY), place bar safely above the Dock
            if sectionScreenMinY > vis.midY {
                startY = max(vis.minY + 20, min(sectionScreenMinY - barH - 16, vis.maxY - barH - 20))
            } else {
                // Section is near the bottom: place bar safely below the Menu Bar & Notch
                startY = min(vis.maxY - barH - 20, max(sectionScreenMaxY + 16, vis.minY + 20))
            }
        } else if state.recordMode == .window, let target = state.selectedWindow {
            let primaryH = NSScreen.screens.first?.frame.height ?? 0
            let winAppKitY = primaryH - (target.frame.origin.y + target.frame.height)
            let winAppKitMaxY = primaryH - target.frame.origin.y
            if winAppKitY > vis.midY {
                startY = max(vis.minY + 20, min(winAppKitY - barH - 16, vis.maxY - barH - 20))
            } else {
                startY = min(vis.maxY - barH - 20, max(winAppKitMaxY + 16, vis.minY + 20))
            }
        } else {
            // Entire Screen: Place 20pt below the Menu Bar & Notch (100% visible, far above the Dock)
            startY = vis.maxY - barH - 20
        }
        
        let window = ScreenRecordingBarWindow(
            contentRect: CGRect(x: centerX, y: startY, width: barW, height: barH),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.level = .floating
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.isMovableByWindowBackground = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        let view = ScreenRecordingBarView(state: state, controller: self)
        window.contentView = NSHostingView(rootView: view)
        
        self.barWindow = window
        window.makeKeyAndOrderFront(nil)
    }
    
    // MARK: - Present Window Border Frame
    private func presentWindowFrame(rect: CGRect) {
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        let frameRect = CGRect(
            x: rect.origin.x,
            y: primaryH - (rect.origin.y + rect.height),
            width: rect.width,
            height: rect.height
        )
        
        let window = ScreenRecordingFrameWindow(
            contentRect: frameRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.level = .floating
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        let borderView = ScreenRecordingFrameView()
        window.contentView = NSHostingView(rootView: borderView)
        
        self.frameWindow = window
        window.orderFront(nil)
    }
    
    // MARK: - Present Section Border Frame
    private func presentSectionFrame(rect: CGRect) {
        let screen = state.targetScreen
        // Convert screen-local rect to AppKit screen coordinates
        let frameRect = CGRect(
            x: screen.frame.origin.x + rect.origin.x,
            y: screen.frame.origin.y + (screen.frame.height - rect.origin.y - rect.height),
            width: rect.width,
            height: rect.height
        )
        
        let window = ScreenRecordingFrameWindow(
            contentRect: frameRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        window.level = .floating
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        let borderView = ScreenRecordingFrameView()
        window.contentView = NSHostingView(rootView: borderView)
        
        self.frameWindow = window
        window.orderFront(nil)
    }
    
    // MARK: - Video Helpers
    static func generateThumbnail(for videoURL: URL) -> NSImage? {
        let asset = AVURLAsset(url: videoURL)
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 800, height: 600)
        let time = CMTime(seconds: 0.5, preferredTimescale: 600)
        if let cgImage = try? generator.copyCGImage(at: time, actualTime: nil) {
            return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
        }
        return nil
    }
    
    static func getVideoDuration(for videoURL: URL) -> Double {
        let asset = AVURLAsset(url: videoURL)
        return CMTimeGetSeconds(asset.duration)
    }
}
