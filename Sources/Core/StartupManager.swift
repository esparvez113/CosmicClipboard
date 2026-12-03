import Foundation
import AppKit
import ServiceManagement

public final class StartupManager {
    public static let shared = StartupManager()
    
    private init() {}
    
    public var isEnabled: Bool {
        if #available(macOS 13.0, *) {
            let status = SMAppService.mainApp.status
            if status == .enabled {
                return true
            }
        }
        return isLoginItemPresent()
    }
    
    @discardableResult
    public func setEnabled(_ enable: Bool) -> Bool {
        var smSuccess = false
        if #available(macOS 13.0, *) {
            do {
                if enable {
                    if SMAppService.mainApp.status != .enabled {
                        try SMAppService.mainApp.register()
                    }
                    smSuccess = (SMAppService.mainApp.status == .enabled)
                } else {
                    try SMAppService.mainApp.unregister()
                    smSuccess = (SMAppService.mainApp.status != .enabled)
                }
            } catch {
                print("[StartupManager] SMAppService failed (\(error.localizedDescription)), falling back to AppleScript.")
            }
        }
        
        if smSuccess {
            return true
        }
        
        // Robust fallback using macOS System Events Login Items
        return setLoginItemAppleScript(enable)
    }
    
    private func isLoginItemPresent() -> Bool {
        let appName = Bundle.main.bundleURL.deletingPathExtension().lastPathComponent
        let script = "tell application \"System Events\" to return exists (first login item whose name is \"\(appName)\")"
        var err: NSDictionary?
        if let appleScript = NSAppleScript(source: script) {
            let result = appleScript.executeAndReturnError(&err)
            return result.booleanValue
        }
        return false
    }
    
    private func setLoginItemAppleScript(_ enable: Bool) -> Bool {
        let appPath = Bundle.main.bundlePath
        let appName = Bundle.main.bundleURL.deletingPathExtension().lastPathComponent
        
        let script: String
        if enable {
            script = """
            tell application "System Events"
                if not (exists (first login item whose name is "\(appName)")) then
                    make new login item at end of login items with properties {path:"\(appPath)", hidden:false, name:"\(appName)"}
                end if
            end tell
            """
        } else {
            script = """
            tell application "System Events"
                if exists (first login item whose name is "\(appName)") then
                    delete (first login item whose name is "\(appName)")
                end if
            end tell
            """
        }
        
        var err: NSDictionary?
        if let appleScript = NSAppleScript(source: script) {
            appleScript.executeAndReturnError(&err)
            return err == nil
        }
        return false
    }
}
