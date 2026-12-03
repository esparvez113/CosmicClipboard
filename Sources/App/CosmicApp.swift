import AppKit
import SwiftUI

@main
class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: ClipboardStore!
    private var monitor: ClipboardMonitor!
    
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.run()
    }
    
    @MainActor
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        setupMainMenu()
        
        // Wire up custom AppIcon for runtime dialogs, notifications, and task switcher
        if let iconUrl = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
           let iconImg = NSImage(contentsOf: iconUrl) {
            NSApplication.shared.applicationIconImage = iconImg
        }
        
        store = ClipboardStore()
        
        monitor = ClipboardMonitor(store: store)
        monitor.startMonitoring()
        
        WindowManager.shared.setup(store: store)
        WindowManager.shared.showWindow()
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.parvez.CosmicClipboard.openPreferences"),
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                WindowManager.shared.openPreferences()
            }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.parvez.CosmicClipboard.toggleWindow"),
            object: nil,
            queue: .main
        ) { _ in
            Task { @MainActor in
                WindowManager.shared.toggleWindow()
            }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.parvez.CosmicClipboard.startScreenshotCapture"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let store = self?.store else { return }
                ScreenCaptureController.shared.startCapture(store: store)
            }
        }
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.parvez.CosmicClipboard.startColorPicker"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let store = self?.store else { return }
                ScreenCaptureController.shared.startColorPicker(store: store)
            }
        }
        
        DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name("com.parvez.CosmicClipboard.startTextExtractor"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let store = self?.store else { return }
                ScreenCaptureController.shared.startTextExtractor(store: store)
            }
        }
        
        ScreenshotWatcher.shared.startWatching(store: store)
        
        HotkeyManager.shared.onHotkeyPressed = {
            WindowManager.shared.toggleWindow()
        }
        HotkeyManager.shared.onScreenshotHotkeyPressed = { [weak self] in
            guard let store = self?.store else { return }
            ScreenCaptureController.shared.startCapture(store: store)
        }
        HotkeyManager.shared.onScreenRecordHotkeyPressed = { [weak self] in
            guard let store = self?.store else { return }
            let recorder = ScreenRecorderController.shared
            if recorder.state.isRecording {
                recorder.stopRecording()
            } else if recorder.state.isSetupOpen || recorder.state.countdownRemaining > 0 {
                recorder.cancelRecording()
                recorder.closeSetup()
            } else if recorder.state.isPromptOpen {
                // If prompt is open, ignore
            } else {
                recorder.startSetup(store: store)
            }
        }
        HotkeyManager.shared.onTextExtractorHotkeyPressed = { [weak self] in
            guard let store = self?.store else { return }
            ScreenCaptureController.shared.startTextExtractor(store: store)
        }
        HotkeyManager.shared.registerHotkeys(
            clipboard: store.settings.clipboardShortcut,
            screenshot: store.settings.screenshotShortcut,
            screenRecord: store.settings.screenRecordShortcut,
            textExtractor: store.settings.textExtractorShortcut
        )
    }
    
    @MainActor
    func applicationWillTerminate(_ notification: Notification) {
        monitor?.stopMonitoring()
        ScreenshotWatcher.shared.stopWatching()
        HotkeyManager.shared.unregister()
    }
    
    @MainActor
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            WindowManager.shared.showWindow()
        }
        return true
    }
    
    private func setupMainMenu() {
        let mainMenu = NSMenu()
        
        // Application Menu
        let appMenuItem = NSMenuItem()
        let appMenu = NSMenu()
        appMenu.addItem(withTitle: "About Cosmic Clipboard", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Preferences...", action: #selector(WindowManager.openPreferences), keyEquivalent: ",")
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(withTitle: "Quit Cosmic Clipboard", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        appMenuItem.submenu = appMenu
        mainMenu.addItem(appMenuItem)
        
        // Edit Menu (Standard macOS Copy/Cut/Paste/Select All/Undo/Redo for text and PDF views)
        let editMenuItem = NSMenuItem()
        let editMenu = NSMenu(title: "Edit")
        editMenu.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        editMenu.addItem(withTitle: "Redo", action: Selector(("redo:")), keyEquivalent: "Z")
        editMenu.addItem(NSMenuItem.separator())
        editMenu.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        editMenu.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        editMenu.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        editMenu.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editMenuItem.submenu = editMenu
        mainMenu.addItem(editMenuItem)
        
        NSApp.mainMenu = mainMenu
    }
}
