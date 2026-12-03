import Foundation

struct AppSettings: Codable, Equatable {
    var globalShortcut: String = "⇧ + Space"
    var clipboardShortcut: KeyShortcut = KeyShortcut.defaultClipboard
    var screenshotShortcut: KeyShortcut = KeyShortcut.defaultScreenshot
    var screenRecordShortcut: KeyShortcut = KeyShortcut.defaultScreenRecord
    var textExtractorShortcut: KeyShortcut = KeyShortcut.defaultTextExtractor
    var maxHistoryItems: Int = 500
    var launchAtLogin: Bool = false
    var playSoundOnCopy: Bool = true
    var keepWindowPinned: Bool = false
    var ignoreConcealedData: Bool = true // ignore 1Password, Keychain concealed copies
    var autoPasteOnSelect: Bool = false
    var syncICloud: Bool = false
    var isDarkMode: Bool = true
    var historyRetentionDays: Int = 0 // 0 = Never, 1 = 1 Day, 7 = 7 Days, 30 = 30 Days
    var autoExtractTextFromScreenshot: Bool = true
    var autoDetectQRCodes: Bool = true
    
    enum CodingKeys: String, CodingKey {
        case globalShortcut, clipboardShortcut, screenshotShortcut, screenRecordShortcut, textExtractorShortcut
        case maxHistoryItems, launchAtLogin, playSoundOnCopy
        case keepWindowPinned, ignoreConcealedData, autoPasteOnSelect
        case syncICloud, isDarkMode
        case historyRetentionDays, autoExtractTextFromScreenshot, autoDetectQRCodes
    }
    
    init() {}
    
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.globalShortcut = try container.decodeIfPresent(String.self, forKey: .globalShortcut) ?? "⇧ + Space"
        self.clipboardShortcut = try container.decodeIfPresent(KeyShortcut.self, forKey: .clipboardShortcut) ?? KeyShortcut.defaultClipboard
        self.screenshotShortcut = try container.decodeIfPresent(KeyShortcut.self, forKey: .screenshotShortcut) ?? KeyShortcut.defaultScreenshot
        self.screenRecordShortcut = try container.decodeIfPresent(KeyShortcut.self, forKey: .screenRecordShortcut) ?? KeyShortcut.defaultScreenRecord
        self.textExtractorShortcut = try container.decodeIfPresent(KeyShortcut.self, forKey: .textExtractorShortcut) ?? KeyShortcut.defaultTextExtractor
        self.maxHistoryItems = try container.decodeIfPresent(Int.self, forKey: .maxHistoryItems) ?? 500
        self.launchAtLogin = try container.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
        self.playSoundOnCopy = try container.decodeIfPresent(Bool.self, forKey: .playSoundOnCopy) ?? true
        self.keepWindowPinned = try container.decodeIfPresent(Bool.self, forKey: .keepWindowPinned) ?? false
        self.ignoreConcealedData = try container.decodeIfPresent(Bool.self, forKey: .ignoreConcealedData) ?? true
        self.autoPasteOnSelect = try container.decodeIfPresent(Bool.self, forKey: .autoPasteOnSelect) ?? false
        self.syncICloud = try container.decodeIfPresent(Bool.self, forKey: .syncICloud) ?? false
        self.isDarkMode = try container.decodeIfPresent(Bool.self, forKey: .isDarkMode) ?? true
        self.historyRetentionDays = try container.decodeIfPresent(Int.self, forKey: .historyRetentionDays) ?? 0
        self.autoExtractTextFromScreenshot = try container.decodeIfPresent(Bool.self, forKey: .autoExtractTextFromScreenshot) ?? true
        self.autoDetectQRCodes = try container.decodeIfPresent(Bool.self, forKey: .autoDetectQRCodes) ?? true
    }
}
