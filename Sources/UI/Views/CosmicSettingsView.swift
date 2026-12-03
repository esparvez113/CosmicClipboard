import SwiftUI

struct CosmicSettingsView: View {
    @EnvironmentObject var store: ClipboardStore
    
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            // Preferences Header
            HStack(spacing: 8) {
                if let iconUrl = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
                   let iconImg = NSImage(contentsOf: iconUrl) {
                    Image(nsImage: iconImg)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                }
                
                Text("Preferences")
                    .font(CosmicFonts.semiBold(size: 16))
                    .foregroundColor(CosmicTheme.textPrimary)
                
                Spacer()
                
                Button(action: {
                    store.stopRecordingShortcut()
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.8)) {
                        store.isSettingsOpen = false
                    }
                }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 16))
                        .foregroundColor(CosmicTheme.textMuted)
                }
                .buttonStyle(.plain)
                .help("Close Preferences")
            }
            .padding(.bottom, 2)
            
            Divider().background(CosmicTheme.borderNormal)
            
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 14) {
                    // GLOBAL SHORTCUTS SECTION
                    settingsSection(title: "GLOBAL SHORTCUTS") {
                        settingRow(title: "Clipboard Popup") {
                            shortcutControl(
                                title: "Clipboard",
                                shortcut: store.settings.clipboardShortcut,
                                target: .clipboard,
                                presets: KeyShortcut.clipboardPresets,
                                defaultShortcut: .defaultClipboard
                            )
                        }
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        settingRow(title: "Screenshot Tool") {
                            shortcutControl(
                                title: "Screenshot",
                                shortcut: store.settings.screenshotShortcut,
                                target: .screenshot,
                                presets: KeyShortcut.screenshotPresets,
                                defaultShortcut: .defaultScreenshot
                            )
                        }
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        settingRow(title: "Screen Recorder") {
                            shortcutControl(
                                title: "Recorder",
                                shortcut: store.settings.screenRecordShortcut,
                                target: .screenRecord,
                                presets: KeyShortcut.screenRecordPresets,
                                defaultShortcut: .defaultScreenRecord
                            )
                        }
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        settingRow(title: "Text Extractor (OCR)") {
                            shortcutControl(
                                title: "Extractor",
                                shortcut: store.settings.textExtractorShortcut,
                                target: .textExtractor,
                                presets: KeyShortcut.textExtractorPresets,
                                defaultShortcut: .defaultTextExtractor
                            )
                        }
                    }
                    
                    // GENERAL SECTION
                    settingsSection(title: "GENERAL") {
                        Toggle(isOn: Binding(
                            get: { store.settings.launchAtLogin },
                            set: { newVal in store.setLaunchAtLogin(newVal) }
                        )) {
                            Text("Launch at Startup")
                                .font(CosmicFonts.medium(size: 12))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(SwitchToggleStyle(tint: CosmicTheme.accentBlue))
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        Toggle(isOn: Binding(
                            get: { store.isDarkMode },
                            set: { _ in store.toggleAppearance() }
                        )) {
                            Text("Dark Mode")
                                .font(CosmicFonts.medium(size: 12))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(SwitchToggleStyle(tint: CosmicTheme.accentBlue))
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        Toggle(isOn: $store.settings.playSoundOnCopy) {
                            Text("Audio Feedback")
                                .font(CosmicFonts.medium(size: 12))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(SwitchToggleStyle(tint: CosmicTheme.accentBlue))
                        .onChange(of: store.settings.playSoundOnCopy) { _, _ in
                            store.saveSettings()
                        }
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        Toggle(isOn: $store.settings.keepWindowPinned) {
                            Text("Float on Top by Default")
                                .font(CosmicFonts.medium(size: 12))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(SwitchToggleStyle(tint: CosmicTheme.accentBlue))
                        .onChange(of: store.settings.keepWindowPinned) { _, val in
                            store.isPinnedWindow = val
                            store.saveSettings()
                        }
                    }
                    
                    // SCREENSHOT & OCR
                    settingsSection(title: "SCREENSHOT & OCR") {
                        Toggle(isOn: $store.settings.autoExtractTextFromScreenshot) {
                            Text("Extract Text with OCR")
                                .font(CosmicFonts.medium(size: 12))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(SwitchToggleStyle(tint: CosmicTheme.accentBlue))
                        .onChange(of: store.settings.autoExtractTextFromScreenshot) { _, _ in
                            store.saveSettings()
                        }
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        Toggle(isOn: $store.settings.autoDetectQRCodes) {
                            Text("Auto-Detect QR Codes & Links")
                                .font(CosmicFonts.medium(size: 12))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(SwitchToggleStyle(tint: CosmicTheme.accentBlue))
                        .onChange(of: store.settings.autoDetectQRCodes) { _, _ in
                            store.saveSettings()
                        }
                    }
                    
                    // HISTORY & STORAGE
                    settingsSection(title: "HISTORY & STORAGE") {
                        settingRow(title: "Maximum Items Kept") {
                            Picker("", selection: $store.settings.maxHistoryItems) {
                                Text("100").tag(100)
                                Text("250").tag(250)
                                Text("500").tag(500)
                                Text("1,000").tag(1000)
                            }
                            .frame(width: 82)
                            .onChange(of: store.settings.maxHistoryItems) { _, _ in
                                store.saveSettings()
                            }
                        }
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        settingRow(title: "Auto-Delete Unpinned") {
                            Picker("", selection: $store.settings.historyRetentionDays) {
                                Text("Never").tag(0)
                                Text("After 1 Day").tag(1)
                                Text("After 7 Days").tag(7)
                                Text("After 30 Days").tag(30)
                            }
                            .frame(width: 110)
                            .onChange(of: store.settings.historyRetentionDays) { _, _ in
                                store.saveSettings()
                                store.purgeExpiredHistory()
                            }
                        }
                        
                        Divider().background(CosmicTheme.borderSubtle)
                        
                        HStack {
                            Text("Clear Unpinned History")
                                .font(CosmicFonts.medium(size: 12))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            
                            Button(action: {
                                store.showingClearConfirmation = true
                            }) {
                                Text("Clear Unpinned")
                                    .font(CosmicFonts.medium(size: 10.5))
                                    .foregroundColor(CosmicTheme.accentRose)
                                    .padding(.horizontal, 9)
                                    .padding(.vertical, 4)
                                    .background(CosmicTheme.accentRose.opacity(0.12))
                                    .clipShape(Capsule())
                            }
                            .buttonStyle(.plain)
                            .alert(isPresented: $store.showingClearConfirmation) {
                                Alert(
                                    title: Text("Clear Clipboard History?"),
                                    message: Text("This will permanently remove all unpinned clips."),
                                    primaryButton: .destructive(Text("Clear History")) {
                                        store.clearAll()
                                    },
                                    secondaryButton: .cancel()
                                )
                            }
                        }
                    }
                    
                    // PRIVACY & SECURITY
                    settingsSection(title: "PRIVACY & SECURITY") {
                        Toggle(isOn: $store.settings.ignoreConcealedData) {
                            Text("Ignore Sensitive Data")
                                .font(CosmicFonts.medium(size: 12))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .toggleStyle(SwitchToggleStyle(tint: CosmicTheme.accentBlue))
                        .onChange(of: store.settings.ignoreConcealedData) { _, _ in
                            store.saveSettings()
                        }
                    }
                    
                    // ABOUT SECTION
                    VStack(spacing: 6) {
                        if let iconUrl = Bundle.main.url(forResource: "AppIcon", withExtension: "icns"),
                           let iconImg = NSImage(contentsOf: iconUrl) {
                            Image(nsImage: iconImg)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 48, height: 48)
                                .shadow(color: Color.black.opacity(0.18), radius: 4, x: 0, y: 2)
                        }
                        Text("Cosmic Clipboard")
                            .font(CosmicFonts.semiBold(size: 13))
                            .foregroundColor(CosmicTheme.textPrimary)
                        Text("Version 1.0.0 (Build 1)")
                            .font(CosmicFonts.regular(size: 10))
                            .foregroundColor(CosmicTheme.textMuted)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
                    .padding(.bottom, 12)
                }
                .padding(.top, 2)
                .padding(.bottom, 24)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(CosmicTheme.bgBase)
    }
    
    // MARK: - Shortcut Control Component
    @ViewBuilder
    private func shortcutControl(
        title: String,
        shortcut: KeyShortcut,
        target: ShortcutTarget,
        presets: [KeyShortcut],
        defaultShortcut: KeyShortcut
    ) -> some View {
        let isRecording = store.recordingShortcutTarget == target
        
        HStack(spacing: 5) {
            Button(action: {
                if isRecording {
                    store.stopRecordingShortcut()
                } else {
                    store.startRecordingShortcut(target: target)
                }
            }) {
                HStack(spacing: 4) {
                    if isRecording {
                        Circle()
                            .fill(CosmicTheme.accentBlue)
                            .frame(width: 6, height: 6)
                        Text("Press keys...")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(CosmicTheme.accentBlue)
                    } else {
                        ForEach(shortcut.displayString.components(separatedBy: " + "), id: \.self) { part in
                            Text(part)
                                .font(.system(size: part.count == 1 ? 11 : 10, weight: .bold, design: .rounded))
                                .foregroundColor(CosmicTheme.textPrimary)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 2)
                                .background(Color.white.opacity(0.08))
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        }
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 3.5)
                .background(isRecording ? CosmicTheme.accentBlue.opacity(0.15) : CosmicTheme.bgElevated)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(isRecording ? CosmicTheme.accentBlue : CosmicTheme.borderSubtle, lineWidth: isRecording ? 1.5 : 0.8)
                )
            }
            .buttonStyle(.plain)
            .help(isRecording ? "Press Esc to cancel" : "Click to record a new shortcut")
            
            // Presets Dropdown Menu
            Menu {
                Section("Popular Presets") {
                    ForEach(presets, id: \.displayString) { preset in
                        Button(action: {
                            store.applyShortcut(preset, for: target)
                        }) {
                            HStack {
                                Text(preset.displayString)
                                if preset == shortcut {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                }
                
                Divider()
                
                Button("Record Custom Shortcut...") {
                    store.startRecordingShortcut(target: target)
                }
                
                Button("Reset to Default (\(defaultShortcut.displayString))") {
                    store.applyShortcut(defaultShortcut, for: target)
                }
            } label: {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundColor(CosmicTheme.textMuted)
                    .frame(width: 18, height: 22)
                    .background(Color.white.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help("Select a preset shortcut")
        }
    }
    
    private func settingsSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(CosmicFonts.semiBold(size: 10))
                .tracking(0.6)
                .foregroundColor(CosmicTheme.textMuted)
                .padding(.leading, 3)
            
            VStack(alignment: .leading, spacing: 10) {
                content()
            }
            .padding(12)
            .background(CosmicTheme.bgCard)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(CosmicTheme.borderSubtle, lineWidth: 0.8)
            )
        }
    }
    
    private func settingRow<Content: View>(title: String, subtitle: String? = nil, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 8) {
            Text(title)
                .font(CosmicFonts.medium(size: 12))
                .foregroundColor(CosmicTheme.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            
            content()
        }
    }
}
