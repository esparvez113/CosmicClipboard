import Foundation
import AppKit

public struct KeyShortcut: Codable, Equatable, Hashable {
    public var keyCode: UInt32
    public var modifiers: UInt32
    public var displayString: String
    
    public static let carbonCmdKey: UInt32 = 0x0100
    public static let carbonShiftKey: UInt32 = 0x0200
    public static let carbonOptionKey: UInt32 = 0x0800
    public static let carbonControlKey: UInt32 = 0x1000
    
    public init(keyCode: UInt32, modifiers: UInt32, displayString: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.displayString = displayString
    }
    
    public static let defaultClipboard = KeyShortcut(
        keyCode: 49, // Space
        modifiers: carbonShiftKey,
        displayString: "⇧ + Space"
    )
    
    public static let defaultScreenshot = KeyShortcut(
        keyCode: 29, // 0
        modifiers: carbonCmdKey | carbonShiftKey,
        displayString: "⌘ + ⇧ + 0"
    )
    
    public static let defaultScreenRecord = KeyShortcut(
        keyCode: 25, // 9
        modifiers: carbonCmdKey | carbonShiftKey,
        displayString: "⌘ + ⇧ + 9"
    )
    
    public static let defaultTextExtractor = KeyShortcut(
        keyCode: 17, // T
        modifiers: carbonCmdKey | carbonShiftKey,
        displayString: "⌘ + ⇧ + T"
    )
    
    // Preset shortcuts for quick 1-click selection
    public static let clipboardPresets: [KeyShortcut] = [
        KeyShortcut(keyCode: 49, modifiers: carbonShiftKey, displayString: "⇧ + Space"),
        KeyShortcut(keyCode: 9, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + V"),
        KeyShortcut(keyCode: 49, modifiers: carbonOptionKey, displayString: "⌥ + Space"),
        KeyShortcut(keyCode: 9, modifiers: carbonOptionKey, displayString: "⌥ + V"),
        KeyShortcut(keyCode: 42, modifiers: carbonCmdKey, displayString: "⌘ + \\")
    ]
    
    public static let screenshotPresets: [KeyShortcut] = [
        KeyShortcut(keyCode: 29, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + 0"),
        KeyShortcut(keyCode: 1, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + S"),
        KeyShortcut(keyCode: 21, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + 4"),
        KeyShortcut(keyCode: 1, modifiers: carbonOptionKey, displayString: "⌥ + S"),
        KeyShortcut(keyCode: 18, modifiers: carbonOptionKey, displayString: "⌥ + 1")
    ]
    
    public static let screenRecordPresets: [KeyShortcut] = [
        KeyShortcut(keyCode: 25, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + 9"),
        KeyShortcut(keyCode: 15, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + R"),
        KeyShortcut(keyCode: 20, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + 3"),
        KeyShortcut(keyCode: 15, modifiers: carbonOptionKey, displayString: "⌥ + R"),
        KeyShortcut(keyCode: 19, modifiers: carbonOptionKey, displayString: "⌥ + 2")
    ]
    
    public static let textExtractorPresets: [KeyShortcut] = [
        KeyShortcut(keyCode: 17, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + T"),
        KeyShortcut(keyCode: 17, modifiers: carbonOptionKey, displayString: "⌥ + T"),
        KeyShortcut(keyCode: 28, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + 8"),
        KeyShortcut(keyCode: 26, modifiers: carbonCmdKey | carbonShiftKey, displayString: "⌘ + ⇧ + 7"),
        KeyShortcut(keyCode: 20, modifiers: carbonOptionKey, displayString: "⌥ + 3")
    ]
    
    public var cocoaModifiers: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if (modifiers & KeyShortcut.carbonCmdKey) != 0 { flags.insert(.command) }
        if (modifiers & KeyShortcut.carbonShiftKey) != 0 { flags.insert(.shift) }
        if (modifiers & KeyShortcut.carbonOptionKey) != 0 { flags.insert(.option) }
        if (modifiers & KeyShortcut.carbonControlKey) != 0 { flags.insert(.control) }
        return flags
    }
    
    public static func from(event: NSEvent) -> KeyShortcut? {
        let modifierKeyCodes: Set<UInt16> = [54, 55, 56, 57, 58, 59, 60, 61, 62, 63]
        if modifierKeyCodes.contains(event.keyCode) {
            return nil
        }
        
        let flags = event.modifierFlags.intersection([.command, .shift, .option, .control])
        guard !flags.isEmpty else { return nil }
        
        var carbonMods: UInt32 = 0
        var displayParts: [String] = []
        
        if flags.contains(.control) {
            carbonMods |= KeyShortcut.carbonControlKey
            displayParts.append("⌃")
        }
        if flags.contains(.option) {
            carbonMods |= KeyShortcut.carbonOptionKey
            displayParts.append("⌥")
        }
        if flags.contains(.shift) {
            carbonMods |= KeyShortcut.carbonShiftKey
            displayParts.append("⇧")
        }
        if flags.contains(.command) {
            carbonMods |= KeyShortcut.carbonCmdKey
            displayParts.append("⌘")
        }
        
        let keyStr = keyString(for: event.keyCode)
        displayParts.append(keyStr)
        
        return KeyShortcut(
            keyCode: UInt32(event.keyCode),
            modifiers: carbonMods,
            displayString: displayParts.joined(separator: " + ")
        )
    }
    
    public static func keyString(for keyCode: UInt16) -> String {
        switch keyCode {
        case 49: return "Space"
        case 36: return "Return"
        case 48: return "Tab"
        case 53: return "Esc"
        case 51: return "Delete"
        case 123: return "←"
        case 124: return "→"
        case 125: return "↓"
        case 126: return "↑"
        case 0: return "A"
        case 1: return "S"
        case 2: return "D"
        case 3: return "F"
        case 4: return "H"
        case 5: return "G"
        case 6: return "Z"
        case 7: return "X"
        case 8: return "C"
        case 9: return "V"
        case 11: return "B"
        case 12: return "Q"
        case 13: return "W"
        case 14: return "E"
        case 15: return "R"
        case 16: return "Y"
        case 17: return "T"
        case 18: return "1"
        case 19: return "2"
        case 20: return "3"
        case 21: return "4"
        case 22: return "6"
        case 23: return "5"
        case 24: return "="
        case 25: return "9"
        case 26: return "7"
        case 27: return "-"
        case 28: return "8"
        case 29: return "0"
        case 30: return "]"
        case 31: return "O"
        case 32: return "U"
        case 33: return "["
        case 34: return "I"
        case 35: return "P"
        case 37: return "L"
        case 38: return "J"
        case 39: return "'"
        case 40: return "K"
        case 41: return ";"
        case 42: return "\\"
        case 43: return ","
        case 44: return "/"
        case 45: return "N"
        case 46: return "M"
        case 47: return "."
        case 50: return "`"
        default: return "Key(\(keyCode))"
        }
    }
}
