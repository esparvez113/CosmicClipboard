import SwiftUI
import AppKit

struct ScreenRecorderOverlayView: View {
    @ObservedObject var state: ScreenRecorderState
    let controller: ScreenRecorderController
    let screen: NSScreen
    
    init(state: ScreenRecorderState, controller: ScreenRecorderController, screen: NSScreen) {
        self.state = state
        self.controller = controller
        self.screen = screen
    }
    
    private var isCurrentTargetScreen: Bool {
        if let targetID = state.targetScreen.displayID, let thisID = screen.displayID {
            return targetID == thisID
        }
        return state.targetScreen.frame == screen.frame
    }
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // MARK: - Layer 1: Semi-translucent Backdrop & Badges
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: geo.size))
                    if state.recordMode == .section && isCurrentTargetScreen && state.sectionRect.width > 2 && state.sectionRect.height > 2 {
                        path.addRect(state.sectionRect)
                    } else if state.recordMode == .window, let sel = state.selectedWindow {
                        let selLocal = ScreenRecorderController.localRect(for: sel.frame, on: screen)
                        if CGRect(origin: .zero, size: geo.size).intersects(selLocal) {
                            path.addRect(selLocal)
                        }
                    }
                }
                .fill(Color.black.opacity(state.recordMode == .fullScreen ? 0.25 : 0.38), style: FillStyle(eoFill: true))
                .allowsHitTesting(false)
                
                if !isCurrentTargetScreen && state.recordMode != .window {
                    VStack(spacing: 8) {
                        Image(systemName: "cursorarrow.rays")
                            .font(.system(size: 26, weight: .light))
                            .foregroundColor(Color.white.opacity(0.75))
                        Text("Drag or click here to record \(screen.cleanName)")
                            .font(CosmicFonts.medium(size: 13))
                            .foregroundColor(Color.white.opacity(0.88))
                    }
                    .padding(.horizontal, 22)
                    .padding(.vertical, 14)
                    .background(Color(hex: 0x16161A).opacity(0.88))
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .allowsHitTesting(false)
                }
                
                // MARK: - Layer 2: Interactive Receiver
                // Always have full-screen click absorber (prevents ANY click from leaking to underlying apps)
                Color.black.opacity(0.001)
                    .frame(width: geo.size.width, height: geo.size.height)
                    .contentShape(Rectangle())
                    .onTapGesture {
                        // Absorb clicks on empty space; keep overlay active
                    }
                
                if state.recordMode == .window {
                    // Windows interactive hover & click
                    ForEach(state.availableWindows) { target in
                        let targetLocal = ScreenRecorderController.localRect(for: target.frame, on: screen)
                        if CGRect(origin: .zero, size: geo.size).intersects(targetLocal) {
                            let isSelected = state.selectedWindow?.id == target.id
                            let isHovered = state.hoveredWindow?.id == target.id
                            
                            // Hover preview dashed border & badge
                            if isHovered && !isSelected {
                                RoundedRectangle(cornerRadius: 6)
                                    .strokeBorder(Color.cyan.opacity(0.85), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                                    .frame(width: targetLocal.width, height: targetLocal.height)
                                    .position(x: targetLocal.midX, y: targetLocal.midY)
                                    .allowsHitTesting(false)
                                
                                HStack(spacing: 5) {
                                    Image(systemName: "cursorarrow.click.2")
                                        .font(.system(size: 9))
                                    Text("Click to record \(target.appName)")
                                        .font(CosmicFonts.medium(size: 10.5))
                                }
                                .foregroundColor(.white)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 4)
                                .background(Color.black.opacity(0.85))
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(Color.cyan.opacity(0.6), lineWidth: 1))
                                .position(x: targetLocal.midX, y: max(22, targetLocal.minY - 14))
                                .allowsHitTesting(false)
                            }
                            
                            // Selected window border & badge
                            if isSelected {
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(CosmicTheme.accentBlue, lineWidth: 3)
                                    .shadow(color: CosmicTheme.accentBlue.opacity(0.6), radius: 8)
                                    .frame(width: targetLocal.width, height: targetLocal.height)
                                    .position(x: targetLocal.midX, y: targetLocal.midY)
                                    .allowsHitTesting(false)
                                
                                HStack(spacing: 6) {
                                    if let icon = target.appIcon {
                                        Image(nsImage: icon)
                                            .resizable()
                                            .frame(width: 14, height: 14)
                                    }
                                    Text(target.appName)
                                        .font(CosmicFonts.semiBold(size: 11))
                                        .foregroundColor(.white)
                                    if !target.windowTitle.isEmpty {
                                        Text("• \(target.windowTitle)")
                                            .font(CosmicFonts.regular(size: 10))
                                            .foregroundColor(Color.white.opacity(0.8))
                                            .lineLimit(1)
                                    }
                                    Text("(\(Int(target.frame.width)) × \(Int(target.frame.height)) px)")
                                        .font(CosmicFonts.mono(size: 10))
                                        .foregroundColor(CosmicTheme.accentBlue)
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(Color.black.opacity(0.90))
                                .clipShape(Capsule())
                                .overlay(Capsule().stroke(CosmicTheme.accentBlue.opacity(0.6), lineWidth: 1))
                                .position(x: max(140, min(targetLocal.midX, geo.size.width - 140)), y: max(22, targetLocal.minY - 14))
                                .allowsHitTesting(false)
                            }
                            
                            // Hit receiver for hover & tap
                            Color.black.opacity(0.001)
                                .frame(width: targetLocal.width, height: targetLocal.height)
                                .position(x: targetLocal.midX, y: targetLocal.midY)
                                .contentShape(Rectangle())
                                .onHover { h in
                                    if h {
                                        state.hoveredWindow = target
                                    } else if state.hoveredWindow?.id == target.id {
                                        state.hoveredWindow = nil
                                    }
                                }
                                .onTapGesture {
                                    controller.selectWindow(target)
                                }
                        }
                    }
                } else {
                    // Specific Section / Entire Screen: Continuous Drag Receiver
                    Color.black.opacity(0.001)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                                .onChanged { value in
                                    guard !state.isResizing else { return }
                                    
                                    // Seamlessly switch target screen to this monitor without resetting section
                                    if !isCurrentTargetScreen {
                                        controller.switchTargetScreen(to: screen, resetSection: false)
                                    }
                                    
                                    if state.recordMode == .section {
                                        if state.dragStartPoint == nil {
                                            state.dragStartPoint = value.startLocation
                                        }
                                        let start = state.dragStartPoint ?? value.startLocation
                                        let curr = value.location
                                        let w = abs(curr.x - start.x)
                                        let h = abs(curr.y - start.y)
                                        if w > 2 && h > 2 {
                                            state.sectionRect = CGRect(
                                                x: min(start.x, curr.x),
                                                y: min(start.y, curr.y),
                                                width: w,
                                                height: h
                                            )
                                        }
                                    }
                                }
                                .onEnded { value in
                                    guard !state.isResizing else { return }
                                    if !isCurrentTargetScreen {
                                        controller.switchTargetScreen(to: screen, resetSection: false)
                                    }
                                    state.dragStartPoint = nil
                                    state.dragCurrentPoint = nil
                                    
                                    if state.recordMode == .section {
                                        if state.sectionRect.width < 50 || state.sectionRect.height < 50 {
                                            let defaultW: CGFloat = min(960, geo.size.width - 100)
                                            let defaultH: CGFloat = min(540, geo.size.height - 120)
                                            state.sectionRect = CGRect(
                                                x: (geo.size.width - defaultW) / 2,
                                                y: (geo.size.height - defaultH) / 2,
                                                width: defaultW,
                                                height: defaultH
                                            )
                                        }
                                    }
                                }
                        )
                }
                
                // MARK: - Layer 3: Controls & Active Overlays (Only rendered on target screen)
                if isCurrentTargetScreen {
                    // Full-screen Mode Border & Banner
                    if state.recordMode == .fullScreen {
                        Rectangle()
                            .strokeBorder(Color.red.opacity(0.85), lineWidth: 3)
                            .frame(width: geo.size.width, height: geo.size.height)
                            .position(x: geo.size.width / 2, y: geo.size.height / 2)
                            .allowsHitTesting(false)
                        
                        HStack(spacing: 8) {
                            Image(systemName: "display")
                                .font(.system(size: 13, weight: .bold))
                            Text("Entire Screen Recording Area (\(Int(geo.size.width)) × \(Int(geo.size.height)) px)")
                                .font(CosmicFonts.semiBold(size: 12))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 7)
                        .background(Color.black.opacity(0.85))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .position(x: geo.size.width / 2, y: 44)
                        .allowsHitTesting(false)
                    }
                    
                    // Section Mode Cutout Border, Handles & Dimension Badge
                    if state.recordMode == .section && state.sectionRect.width > 20 && state.sectionRect.height > 20 {
                        // Dashed Border
                        Rectangle()
                            .strokeBorder(Color.red.opacity(0.9), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                            .frame(width: state.sectionRect.width, height: state.sectionRect.height)
                            .position(x: state.sectionRect.midX, y: state.sectionRect.midY)
                            .allowsHitTesting(false)
                        
                        // 8 Resize Handles
                        resizeHandles(width: state.sectionRect.width, height: state.sectionRect.height, geoSize: geo.size)
                            .frame(width: state.sectionRect.width, height: state.sectionRect.height)
                            .position(x: state.sectionRect.midX, y: state.sectionRect.midY)
                        
                        // Dimension Badge
                        HStack(spacing: 5) {
                            Image(systemName: "aspectratio")
                                .font(.system(size: 9))
                            Text("\(Int(state.sectionRect.width)) × \(Int(state.sectionRect.height)) px")
                                .font(CosmicFonts.mono(size: 11))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous).stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .position(
                            x: max(60, min(state.sectionRect.minX + 60, geo.size.width - 60)),
                            y: max(20, state.sectionRect.minY - 18)
                        )
                        .allowsHitTesting(false)
                    }
                    
                    // Floating Setup Configuration Panel
                    if state.countdownRemaining == 0 {
                        setupControlPanel(geoSize: geo.size)
                    }
                    
                    // Countdown Overlay (3, 2, 1)
                    if state.countdownRemaining > 0 {
                        VStack(spacing: 12) {
                            Text("\(state.countdownRemaining)")
                                .font(.system(size: 72, weight: .black, design: .rounded))
                                .foregroundColor(.white)
                                .shadow(color: Color.black.opacity(0.8), radius: 10)
                            
                            Text("Recording starts soon...")
                                .font(CosmicFonts.medium(size: 14))
                                .foregroundColor(Color.white.opacity(0.85))
                        }
                        .padding(30)
                        .background(Color.black.opacity(0.85))
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).stroke(Color.white.opacity(0.2), lineWidth: 1))
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                        .allowsHitTesting(false)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear {
                setupKeyboardMonitor()
            }
        }
        .ignoresSafeArea()
    }
    
    // MARK: - Setup Control Panel
    @ViewBuilder
    private func setupControlPanel(geoSize: CGSize) -> some View {
        let panelW: CGFloat = 440
        let panelH: CGFloat = {
            if state.recordMode == .window {
                return 475
            } else if state.recordMode == .fullScreen && NSScreen.screens.count > 1 {
                return 465
            } else {
                return 405
            }
        }()
        
        let baseX = geoSize.width / 2
        let baseY = geoSize.height / 2
        let posX = min(max(panelW / 2 + 10, baseX + state.panelOffset.width), geoSize.width - panelW / 2 - 10)
        let posY = min(max(panelH / 2 + 10, baseY + state.panelOffset.height), geoSize.height - panelH / 2 - 10)
        
        VStack(alignment: .leading, spacing: 14) {
            // Header (Draggable)
            HStack {
                HStack(spacing: 8) {
                    Circle()
                        .fill(Color.red)
                        .frame(width: 12, height: 12)
                    Text("Screen Recorder")
                        .font(CosmicFonts.semiBold(size: 14))
                        .foregroundColor(CosmicTheme.textPrimary)
                }
                
                Spacer()
                
                Button(action: {
                    controller.cancelRecording()
                    controller.closeSetup()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color.white.opacity(0.7))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.1))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Cancel (Esc)")
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture()
                    .onChanged { v in
                        state.panelOffset = CGSize(
                            width: state.dragStartPanelOffset.width + v.translation.width,
                            height: state.dragStartPanelOffset.height + v.translation.height
                        )
                    }
                    .onEnded { _ in
                        state.dragStartPanelOffset = state.panelOffset
                    }
            )
            
            Divider()
                .background(Color.white.opacity(0.12))
            
            // 1. Recording Area Mode
            VStack(alignment: .leading, spacing: 6) {
                Text("RECORDING AREA")
                    .font(CosmicFonts.mono(size: 10))
                    .foregroundColor(CosmicTheme.textMuted)
                
                HStack(spacing: 6) {
                    modeButton(mode: .section, icon: "rectangle.dashed", title: "Specific Section")
                    modeButton(mode: .window, icon: "macwindow", title: "Specific Window")
                    modeButton(mode: .fullScreen, icon: "display", title: "Entire Screen")
                }
            }
            
            // 2. Target Window Selector (ONLY for Window Mode)
            if state.recordMode == .window {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("TARGET WINDOW")
                            .font(CosmicFonts.mono(size: 10))
                            .foregroundColor(CosmicTheme.textMuted)
                        Spacer()
                        if let sel = state.selectedWindow {
                            Text("\(Int(sel.frame.width)) × \(Int(sel.frame.height)) px")
                                .font(CosmicFonts.mono(size: 10))
                                .foregroundColor(CosmicTheme.accentBlue)
                        }
                    }
                    
                    Menu {
                        ForEach(state.availableWindows) { win in
                            Button(action: {
                                controller.selectWindow(win)
                            }) {
                                HStack {
                                    Text(win.displayName)
                                }
                            }
                        }
                    } label: {
                        HStack(spacing: 8) {
                            if let sel = state.selectedWindow {
                                if let icon = sel.appIcon {
                                    Image(nsImage: icon)
                                        .resizable()
                                        .frame(width: 16, height: 16)
                                } else {
                                    Image(systemName: "macwindow")
                                        .font(.system(size: 13))
                                }
                                
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(sel.appName)
                                        .font(CosmicFonts.semiBold(size: 11))
                                        .foregroundColor(.white)
                                    if !sel.windowTitle.isEmpty {
                                        Text(sel.windowTitle)
                                            .font(CosmicFonts.regular(size: 10))
                                            .foregroundColor(CosmicTheme.textMuted)
                                            .lineLimit(1)
                                    }
                                }
                            } else {
                                Image(systemName: "macwindow")
                                    .foregroundColor(CosmicTheme.textMuted)
                                Text("Select a window...")
                                    .font(CosmicFonts.regular(size: 11))
                                    .foregroundColor(CosmicTheme.textMuted)
                            }
                            
                            Spacer()
                            
                            Image(systemName: "chevron.up.chevron.down")
                                .font(.system(size: 9))
                                .foregroundColor(CosmicTheme.textMuted)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color.white.opacity(0.08))
                        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                        .overlay(
                            RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color.white.opacity(0.15), lineWidth: 1)
                        )
                    }
                    .menuStyle(.borderlessButton)
                    
                    Text("Tip: Click any window on your desktop to select it")
                        .font(CosmicFonts.regular(size: 10))
                        .foregroundColor(CosmicTheme.textMuted.opacity(0.75))
                        .padding(.top, 1)
                }
            }
            
            // 2. Monitor / Display Selector (ONLY for Entire Screen Mode on Multi-Monitor Setups)
            if state.recordMode == .fullScreen && NSScreen.screens.count > 1 {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("TARGET MONITOR")
                            .font(CosmicFonts.mono(size: 10))
                            .foregroundColor(CosmicTheme.textMuted)
                        Spacer()
                        Text("\(Int(state.targetScreen.frame.width)) × \(Int(state.targetScreen.frame.height)) px")
                            .font(CosmicFonts.mono(size: 10))
                            .foregroundColor(CosmicTheme.accentBlue)
                    }
                    
                    HStack(spacing: 6) {
                        ForEach(NSScreen.screens.indices, id: \.self) { idx in
                            let s = NSScreen.screens[idx]
                            let isSelected: Bool = {
                                if let tid = state.targetScreen.displayID, let sid = s.displayID {
                                    return tid == sid
                                }
                                return state.targetScreen.frame == s.frame
                            }()
                            Button(action: {
                                controller.switchTargetScreen(to: s, resetSection: true)
                            }) {
                                HStack(spacing: 5) {
                                    Image(systemName: idx == 0 ? "laptopcomputer" : "display")
                                        .font(.system(size: 11, weight: isSelected ? .bold : .regular))
                                    Text(s.cleanName)
                                        .font(CosmicFonts.medium(size: 11))
                                        .lineLimit(1)
                                }
                                .foregroundColor(isSelected ? .white : CosmicTheme.textMuted)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(isSelected ? CosmicTheme.accentBlue : Color.white.opacity(0.10))
                                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            
            // 2. Resolution Selector (with 4K and 2K support)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("RESOLUTION")
                        .font(CosmicFonts.mono(size: 10))
                        .foregroundColor(CosmicTheme.textMuted)
                    Spacer()
                    if state.isCustomResolutionActive {
                        Text("\(state.customWidthText) × \(state.customHeightText)")
                            .font(CosmicFonts.mono(size: 10))
                            .foregroundColor(CosmicTheme.accentBlue)
                    }
                }
                
                HStack(spacing: 5) {
                    resolutionPill(title: "Native", res: .native)
                    resolutionPill(title: "4K", res: .r4k)
                    resolutionPill(title: "2K", res: .r2k)
                    resolutionPill(title: "1080p", res: .r1080p)
                    resolutionPill(title: "720p", res: .r720p)
                    resolutionPill(title: "480p", res: .r480p)
                    
                    Button(action: {
                        state.isCustomResolutionActive.toggle()
                        if state.isCustomResolutionActive {
                            state.selectedResolution = .custom(width: Int(state.customWidthText) ?? 1920, height: Int(state.customHeightText) ?? 1080)
                        } else {
                            state.selectedResolution = .r1080p
                        }
                    }) {
                        Text("Custom")
                            .font(CosmicFonts.medium(size: 11))
                            .foregroundColor(state.isCustomResolutionActive ? .white : CosmicTheme.textMuted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(state.isCustomResolutionActive ? CosmicTheme.accentBlue : Color.white.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                
                // Custom Width & Height Inputs
                if state.isCustomResolutionActive {
                    HStack(spacing: 6) {
                        Text("W:")
                            .font(CosmicFonts.mono(size: 11))
                            .foregroundColor(CosmicTheme.textMuted)
                        TextField("Width", text: $state.customWidthText)
                            .textFieldStyle(.plain)
                            .font(CosmicFonts.mono(size: 11))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .frame(width: 60)
                        
                        Text("H:")
                            .font(CosmicFonts.mono(size: 11))
                            .foregroundColor(CosmicTheme.textMuted)
                        TextField("Height", text: $state.customHeightText)
                            .textFieldStyle(.plain)
                            .font(CosmicFonts.mono(size: 11))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .frame(width: 60)
                    }
                    .padding(.top, 2)
                }
            }
            
            // 3. FPS Selector (with 120 FPS and 90 FPS support)
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("FRAME RATE")
                        .font(CosmicFonts.mono(size: 10))
                        .foregroundColor(CosmicTheme.textMuted)
                    Spacer()
                    if state.isCustomFpsActive {
                        Text("\(state.customFpsText) FPS")
                            .font(CosmicFonts.mono(size: 10))
                            .foregroundColor(CosmicTheme.accentBlue)
                    }
                }
                
                HStack(spacing: 5) {
                    fpsPill(fps: 120, label: "120 FPS")
                    fpsPill(fps: 90, label: "90 FPS")
                    fpsPill(fps: 60, label: "60 FPS")
                    fpsPill(fps: 30, label: "30 FPS")
                    
                    Button(action: {
                        state.isCustomFpsActive.toggle()
                        if state.isCustomFpsActive {
                            state.selectedFPS = Int(state.customFpsText) ?? 60
                        } else {
                            state.selectedFPS = 60
                        }
                    }) {
                        Text("Custom")
                            .font(CosmicFonts.medium(size: 11))
                            .foregroundColor(state.isCustomFpsActive ? .white : CosmicTheme.textMuted)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(state.isCustomFpsActive ? CosmicTheme.accentBlue : Color.white.opacity(0.1))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                
                if state.isCustomFpsActive {
                    HStack(spacing: 6) {
                        Text("FPS:")
                            .font(CosmicFonts.mono(size: 11))
                            .foregroundColor(CosmicTheme.textMuted)
                        TextField("FPS", text: $state.customFpsText)
                            .textFieldStyle(.plain)
                            .font(CosmicFonts.mono(size: 11))
                            .foregroundColor(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Color.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                            .frame(width: 50)
                    }
                    .padding(.top, 2)
                }
            }
            
            // 4. Options (Audio, Cursor & Mic)
            HStack(spacing: 8) {
                Button(action: {
                    state.showsCursor.toggle()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: state.showsCursor ? "cursorarrow.rays" : "cursorarrow")
                            .font(.system(size: 11))
                        Text("Cursor")
                            .font(CosmicFonts.regular(size: 11))
                    }
                    .foregroundColor(state.showsCursor ? CosmicTheme.accentBlue : CosmicTheme.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(state.showsCursor ? CosmicTheme.accentBlue.opacity(0.15) : Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("Include cursor in recording")
                
                Button(action: {
                    state.capturesAudio.toggle()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: state.capturesAudio ? "speaker.wave.2.fill" : "speaker.slash.fill")
                            .font(.system(size: 11))
                        Text(state.capturesAudio ? "Audio On" : "Mute")
                            .font(CosmicFonts.regular(size: 11))
                    }
                    .foregroundColor(state.capturesAudio ? Color.green : CosmicTheme.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(state.capturesAudio ? Color.green.opacity(0.15) : Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("Capture system audio")
                
                Button(action: {
                    controller.toggleMicrophone()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: state.capturesMicrophone ? "mic.fill" : "mic.slash.fill")
                            .font(.system(size: 11))
                        Text(state.capturesMicrophone ? "Mic On" : "Mic Off")
                            .font(CosmicFonts.regular(size: 11))
                    }
                    .foregroundColor(state.capturesMicrophone ? Color.orange : CosmicTheme.textMuted)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(state.capturesMicrophone ? Color.orange.opacity(0.15) : Color.white.opacity(0.08))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("Capture microphone input")
            }
            
            Spacer()
            
            // 5. Start Recording Button
            Button(action: {
                if state.isCustomFpsActive, let f = Int(state.customFpsText), f > 0 {
                    state.selectedFPS = f
                }
                controller.initiateRecording()
            }) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 9, height: 9)
                    Text("Start Recording")
                        .font(CosmicFonts.semiBold(size: 13))
                        .foregroundColor(.white)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 36)
                .background(Color.red)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .shadow(color: Color.red.opacity(0.4), radius: 6, x: 0, y: 2)
            }
            .buttonStyle(.plain)
            .help("Start recording (Return)")
        }
        .padding(18)
        .frame(width: panelW, height: panelH)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(hex: 0x1A1A1E).opacity(0.96))
                .shadow(color: Color.black.opacity(0.5), radius: 16, x: 0, y: 6)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
        .position(x: posX, y: posY)
    }
    
    // MARK: - Area Mode Button
    @ViewBuilder
    private func modeButton(mode: ScreenRecordMode, icon: String, title: String) -> some View {
        let isSelected = state.recordMode == mode
        Button(action: {
            state.recordMode = mode
            if mode == .window {
                controller.refreshAvailableWindows()
            }
        }) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: isSelected ? .bold : .regular))
                Text(title)
                    .font(CosmicFonts.medium(size: 10.5))
                    .lineLimit(1)
            }
            .foregroundColor(isSelected ? .white : CosmicTheme.textMuted)
            .frame(maxWidth: .infinity)
            .frame(height: 30)
            .background(isSelected ? CosmicTheme.accentBlue : Color.white.opacity(0.10))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - Resolution Pill
    @ViewBuilder
    private func resolutionPill(title: String, res: ScreenRecordResolution) -> some View {
        let isSelected = !state.isCustomResolutionActive && state.selectedResolution == res
        Button(action: {
            state.isCustomResolutionActive = false
            state.selectedResolution = res
        }) {
            Text(title)
                .font(CosmicFonts.medium(size: 11))
                .foregroundColor(isSelected ? .white : CosmicTheme.textMuted)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(isSelected ? CosmicTheme.accentBlue : Color.white.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - FPS Pill
    @ViewBuilder
    private func fpsPill(fps: Int, label: String) -> some View {
        let isSelected = !state.isCustomFpsActive && state.selectedFPS == fps
        Button(action: {
            state.isCustomFpsActive = false
            state.selectedFPS = fps
        }) {
            Text(label)
                .font(CosmicFonts.medium(size: 11))
                .foregroundColor(isSelected ? .white : CosmicTheme.textMuted)
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(isSelected ? CosmicTheme.accentBlue : Color.white.opacity(0.10))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .buttonStyle(.plain)
    }
    
    // MARK: - 8 Resize Handles
    @ViewBuilder
    private func resizeHandles(width: CGFloat, height: CGFloat, geoSize: CGSize) -> some View {
        ForEach(RecorderResizeHandle.allCases, id: \.self) { handle in
            Color.clear
                .frame(width: 20, height: 20)
                .overlay(
                    Rectangle()
                        .fill(Color.white)
                        .frame(width: 7, height: 7)
                        .overlay(Rectangle().stroke(Color.black.opacity(0.85), lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.4), radius: 1)
                )
                .contentShape(Rectangle())
                .position(pointForHandle(handle, width: width, height: height))
                .gesture(resizeGesture(handle: handle, geoSize: geoSize))
        }
    }
    
    private func pointForHandle(_ handle: RecorderResizeHandle, width: CGFloat, height: CGFloat) -> CGPoint {
        switch handle {
        case .topLeft: return CGPoint(x: 0, y: 0)
        case .topCenter: return CGPoint(x: width / 2, y: 0)
        case .topRight: return CGPoint(x: width, y: 0)
        case .midRight: return CGPoint(x: width, y: height / 2)
        case .bottomRight: return CGPoint(x: width, y: height)
        case .bottomCenter: return CGPoint(x: width / 2, y: height)
        case .bottomLeft: return CGPoint(x: 0, y: height)
        case .midLeft: return CGPoint(x: 0, y: height / 2)
        }
    }
    
    private func resizeGesture(handle: RecorderResizeHandle, geoSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .local)
            .onChanged { value in
                if !state.isResizing {
                    state.isResizing = true
                    state.dragStartCropRect = state.sectionRect
                }
                
                let orig = state.dragStartCropRect
                let maxW = geoSize.width
                let maxH = geoSize.height
                let dx = value.translation.width
                let dy = value.translation.height
                
                var newRect = orig
                
                switch handle {
                case .topLeft:
                    let newX = max(0, min(orig.maxX - 40, orig.minX + dx))
                    let newY = max(0, min(orig.maxY - 40, orig.minY + dy))
                    newRect = CGRect(x: newX, y: newY, width: orig.maxX - newX, height: orig.maxY - newY)
                case .topCenter:
                    let newY = max(0, min(orig.maxY - 40, orig.minY + dy))
                    newRect = CGRect(x: orig.minX, y: newY, width: orig.width, height: orig.maxY - newY)
                case .topRight:
                    let newY = max(0, min(orig.maxY - 40, orig.minY + dy))
                    let newW = max(40, min(maxW - orig.minX, orig.width + dx))
                    newRect = CGRect(x: orig.minX, y: newY, width: newW, height: orig.maxY - newY)
                case .midRight:
                    let newW = max(40, min(maxW - orig.minX, orig.width + dx))
                    newRect = CGRect(x: orig.minX, y: orig.minY, width: newW, height: orig.height)
                case .bottomRight:
                    let newW = max(40, min(maxW - orig.minX, orig.width + dx))
                    let newH = max(40, min(maxH - orig.minY, orig.height + dy))
                    newRect = CGRect(x: orig.minX, y: orig.minY, width: newW, height: newH)
                case .bottomCenter:
                    let newH = max(40, min(maxH - orig.minY, orig.height + dy))
                    newRect = CGRect(x: orig.minX, y: orig.minY, width: orig.width, height: newH)
                case .bottomLeft:
                    let newX = max(0, min(orig.maxX - 40, orig.minX + dx))
                    let newH = max(40, min(maxH - orig.minY, orig.height + dy))
                    newRect = CGRect(x: newX, y: orig.minY, width: orig.maxX - newX, height: newH)
                case .midLeft:
                    let newX = max(0, min(orig.maxX - 40, orig.minX + dx))
                    newRect = CGRect(x: newX, y: orig.minY, width: orig.maxX - newX, height: orig.height)
                }
                
                state.sectionRect = newRect
            }
            .onEnded { _ in
                state.isResizing = false
            }
    }
    
    // MARK: - Keyboard Monitor
    private func setupKeyboardMonitor() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Esc = 53
            if event.keyCode == 53 {
                controller.cancelRecording()
                controller.closeSetup()
                return nil
            }
            
            // Return = 36
            if event.keyCode == 36 && state.countdownRemaining == 0 {
                if state.isCustomFpsActive, let f = Int(state.customFpsText), f > 0 {
                    state.selectedFPS = f
                }
                controller.initiateRecording()
                return nil
            }
            
            return event
        }
    }
}
