import Carbon
import AppKit

@MainActor
class HotkeyManager {
    static let shared = HotkeyManager()
    
    private var hotKeyRef: EventHotKeyRef?
    private var screenshotHotKeyRef: EventHotKeyRef?
    private var screenRecordHotKeyRef: EventHotKeyRef?
    private var textExtractorHotKeyRef: EventHotKeyRef?
    private var escEventTap: CFMachPort?
    private var escRunLoopSource: CFRunLoopSource?
    private var localMonitor: Any?
    private var globalMonitor: Any?
    private var isHandlerInstalled: Bool = false
    
    private(set) var currentClipboardShortcut: KeyShortcut = .defaultClipboard
    private(set) var currentScreenshotShortcut: KeyShortcut = .defaultScreenshot
    private(set) var currentScreenRecordShortcut: KeyShortcut = .defaultScreenRecord
    private(set) var currentTextExtractorShortcut: KeyShortcut = .defaultTextExtractor
    
    var onHotkeyPressed: (() -> Void)?
    var onScreenshotHotkeyPressed: (() -> Void)?
    var onScreenRecordHotkeyPressed: (() -> Void)?
    var onTextExtractorHotkeyPressed: (() -> Void)?
    var onEscapePressed: (() -> Void)?
    
    private init() {
        setupCarbonEventHandler()
    }
    
    private func setupCarbonEventHandler() {
        guard !isHandlerInstalled else { return }
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        
        InstallEventHandler(GetEventDispatcherTarget(), { (nextHandler, theEvent, userData) -> OSStatus in
            var hotKeyID = EventHotKeyID()
            GetEventParameter(theEvent, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil, MemoryLayout<EventHotKeyID>.size, nil, &hotKeyID)
            
            Task { @MainActor in
                if hotKeyID.id == 1 {
                    HotkeyManager.shared.onHotkeyPressed?()
                } else if hotKeyID.id == 2 {
                    HotkeyManager.shared.onScreenshotHotkeyPressed?()
                } else if hotKeyID.id == 3 {
                    HotkeyManager.shared.onScreenRecordHotkeyPressed?()
                } else if hotKeyID.id == 4 {
                    HotkeyManager.shared.onTextExtractorHotkeyPressed?()
                } else if hotKeyID.id == 99 {
                    HotkeyManager.shared.onEscapePressed?()
                }
            }
            return noErr
        }, 1, &eventType, nil, nil)
        isHandlerInstalled = true
    }
    
    func registerEscapeHotkey(action: @escaping () -> Void) {
        unregisterEscapeHotkey()
        self.onEscapePressed = action
        
        let callback: CGEventTapCallBack = { (proxy, type, event, refcon) -> Unmanaged<CGEvent>? in
            if type == .keyDown {
                let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
                if keyCode == 53 { // ESC
                    Task { @MainActor in
                        HotkeyManager.shared.onEscapePressed?()
                    }
                    return nil
                }
            }
            return Unmanaged.passRetained(event)
        }
        
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        if let tap = CGEvent.tapCreate(tap: .cghidEventTap, place: .headInsertEventTap, options: .defaultTap, eventsOfInterest: mask, callback: callback, userInfo: nil) {
            self.escEventTap = tap
            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            self.escRunLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
        }
    }
    
    func unregisterEscapeHotkey() {
        if let tap = escEventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
            if let src = escRunLoopSource {
                CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
                escRunLoopSource = nil
            }
            CFMachPortInvalidate(tap)
            escEventTap = nil
        }
        self.onEscapePressed = nil
    }
    
    func registerDefaultHotkey() {
        registerHotkeys(
            clipboard: .defaultClipboard,
            screenshot: .defaultScreenshot,
            screenRecord: .defaultScreenRecord,
            textExtractor: .defaultTextExtractor
        )
    }
    
    func registerHotkeys(
        clipboard: KeyShortcut,
        screenshot: KeyShortcut,
        screenRecord: KeyShortcut = .defaultScreenRecord,
        textExtractor: KeyShortcut = .defaultTextExtractor
    ) {
        unregister()
        setupCarbonEventHandler()
        
        self.currentClipboardShortcut = clipboard
        self.currentScreenshotShortcut = screenshot
        self.currentScreenRecordShortcut = screenRecord
        self.currentTextExtractorShortcut = textExtractor
        
        // 1. Carbon Global Hotkeys:
        // Hotkey 1: Clipboard Window
        let hotKeyID = EventHotKeyID(signature: OSType(0x434F534D), id: 1) // 'COSM'
        RegisterEventHotKey(clipboard.keyCode, clipboard.modifiers, hotKeyID, GetEventDispatcherTarget(), 0, &hotKeyRef)
        
        // Hotkey 2: Custom Screenshot Tool
        let shotHotKeyID = EventHotKeyID(signature: OSType(0x434F534D), id: 2)
        RegisterEventHotKey(screenshot.keyCode, screenshot.modifiers, shotHotKeyID, GetEventDispatcherTarget(), 0, &screenshotHotKeyRef)
        
        // Hotkey 3: Screen Record Tool
        let recHotKeyID = EventHotKeyID(signature: OSType(0x434F534D), id: 3)
        RegisterEventHotKey(screenRecord.keyCode, screenRecord.modifiers, recHotKeyID, GetEventDispatcherTarget(), 0, &screenRecordHotKeyRef)
        
        // Hotkey 4: Text Extractor Tool
        let ocrHotKeyID = EventHotKeyID(signature: OSType(0x434F534D), id: 4)
        RegisterEventHotKey(textExtractor.keyCode, textExtractor.modifiers, ocrHotKeyID, GetEventDispatcherTarget(), 0, &textExtractorHotKeyRef)
        
        // 2. NSEvent Local Monitor (when app has focus)
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return event }
            let flags = event.modifierFlags.intersection([.shift, .command, .control, .option])
            if UInt32(event.keyCode) == self.currentClipboardShortcut.keyCode && flags == self.currentClipboardShortcut.cocoaModifiers {
                self.onHotkeyPressed?()
                return nil
            }
            if UInt32(event.keyCode) == self.currentScreenshotShortcut.keyCode && flags == self.currentScreenshotShortcut.cocoaModifiers {
                self.onScreenshotHotkeyPressed?()
                return nil
            }
            if UInt32(event.keyCode) == self.currentScreenRecordShortcut.keyCode && flags == self.currentScreenRecordShortcut.cocoaModifiers {
                self.onScreenRecordHotkeyPressed?()
                return nil
            }
            if UInt32(event.keyCode) == self.currentTextExtractorShortcut.keyCode && flags == self.currentTextExtractorShortcut.cocoaModifiers {
                self.onTextExtractorHotkeyPressed?()
                return nil
            }
            return event
        }
        
        // 3. NSEvent Global Monitor (when another app has focus)
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self = self else { return }
            let flags = event.modifierFlags.intersection([.shift, .command, .control, .option])
            if UInt32(event.keyCode) == self.currentClipboardShortcut.keyCode && flags == self.currentClipboardShortcut.cocoaModifiers {
                self.onHotkeyPressed?()
            }
            if UInt32(event.keyCode) == self.currentScreenshotShortcut.keyCode && flags == self.currentScreenshotShortcut.cocoaModifiers {
                self.onScreenshotHotkeyPressed?()
            }
            if UInt32(event.keyCode) == self.currentScreenRecordShortcut.keyCode && flags == self.currentScreenRecordShortcut.cocoaModifiers {
                self.onScreenRecordHotkeyPressed?()
            }
            if UInt32(event.keyCode) == self.currentTextExtractorShortcut.keyCode && flags == self.currentTextExtractorShortcut.cocoaModifiers {
                self.onTextExtractorHotkeyPressed?()
            }
        }
    }
    
    func unregister() {
        unregisterEscapeHotkey()
        if let ref = hotKeyRef {
            UnregisterEventHotKey(ref)
            hotKeyRef = nil
        }
        if let ref = screenshotHotKeyRef {
            UnregisterEventHotKey(ref)
            screenshotHotKeyRef = nil
        }
        if let ref = screenRecordHotKeyRef {
            UnregisterEventHotKey(ref)
            screenRecordHotKeyRef = nil
        }
        if let ref = textExtractorHotKeyRef {
            UnregisterEventHotKey(ref)
            textExtractorHotKeyRef = nil
        }
        if let mon = localMonitor {
            NSEvent.removeMonitor(mon)
            localMonitor = nil
        }
        if let mon = globalMonitor {
            NSEvent.removeMonitor(mon)
            globalMonitor = nil
        }
    }
}
