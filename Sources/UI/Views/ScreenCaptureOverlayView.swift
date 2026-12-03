import SwiftUI
import AppKit

// MARK: - Resize Handle Types
enum ResizeHandle: CaseIterable {
    case topLeft
    case topCenter
    case topRight
    case midRight
    case bottomRight
    case bottomCenter
    case bottomLeft
    case midLeft
}

// MARK: - Overlay View
struct ScreenCaptureOverlayView: View {
    @ObservedObject var state: ScreenCaptureState
    let controller: ScreenCaptureController
    
    init(state: ScreenCaptureState, controller: ScreenCaptureController) {
        self.state = state
        self.controller = controller
    }
    
    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // 1. Full-screen Frozen Desktop Snapshot
                if let baseImage = state.baseImage {
                    Image(nsImage: baseImage)
                        .resizable()
                        .frame(width: geo.size.width, height: geo.size.height)
                }
                
                // 2. Dimmed Mask with Transparent Cutout for Selection
                let activeRect: CGRect? = {
                    if state.hasSelectedArea {
                        return state.cropRect
                    } else if let start = state.selectionDragStart, let curr = state.selectionDragCurrent {
                        return CGRect(
                            x: min(start.x, curr.x),
                            y: min(start.y, curr.y),
                            width: abs(curr.x - start.x),
                            height: abs(curr.y - start.y)
                        )
                    }
                    return nil
                }()
                
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: geo.size))
                    if let r = activeRect, r.width > 2 && r.height > 2 {
                        path.addRect(r)
                    }
                }
                .fill(Color.black.opacity(state.hasSelectedArea ? 0.45 : 0.20), style: FillStyle(eoFill: true))
                
                // 3. Selection Rectangle Border
                if let r = activeRect, r.width > 2 && r.height > 2 {
                    Rectangle()
                        .strokeBorder(
                            state.isTextExtractorMode ? Color(hex: 0xC084FC) : Color.white.opacity(0.95),
                            style: StrokeStyle(lineWidth: state.isTextExtractorMode ? 2.0 : 1.5, dash: (state.hasSelectedArea && !state.isTextExtractorMode) ? [] : [5, 4])
                        )
                        .shadow(color: state.isTextExtractorMode ? Color(hex: 0xC084FC).opacity(0.7) : Color.black.opacity(0.6), radius: state.isTextExtractorMode ? 4 : 2)
                        .frame(width: r.width, height: r.height)
                        .position(x: r.midX, y: r.midY)
                }
                
                // 4. Standalone Color Picker Mode
                if state.isColorPickerOnlyMode {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture {
                            controller.copyHoveredColor()
                        }
                    
                    // Top floating instructions banner for Color Picker
                    HStack(spacing: 8) {
                        Image(systemName: "eyedropper.halffull")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(hex: 0xA78BFA))
                        Text("Hover over any pixel • Click to copy color • Esc to cancel")
                            .font(CosmicFonts.medium(size: 12))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(Color.black.opacity(0.85))
                    .clipShape(Capsule())
                    .overlay(Capsule().stroke(Color.white.opacity(0.25), lineWidth: 1))
                    .shadow(color: Color.black.opacity(0.4), radius: 6)
                    .position(x: geo.size.width / 2, y: 44)
                    
                    // Live Color Loupe / Eyedropper Widget
                    if let mouse = state.currentMouseLocation {
                        colorLoupeView(at: mouse, geoSize: geo.size)
                    }
                }
                
                // 5. Phase 1: Initial Selection Mode (when !hasSelectedArea && !isColorPickerOnlyMode)
                if !state.hasSelectedArea && !state.isColorPickerOnlyMode {
                    // Full-screen transparent drag gesture receiver
                    Color.clear
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 1, coordinateSpace: .local)
                                .onChanged { value in
                                    if state.selectionDragStart == nil {
                                        state.selectionDragStart = value.startLocation
                                    }
                                    state.selectionDragCurrent = value.location
                                }
                                .onEnded { value in
                                    let start = state.selectionDragStart ?? value.startLocation
                                    let curr = value.location
                                    let rect = CGRect(
                                        x: min(start.x, curr.x),
                                        y: min(start.y, curr.y),
                                        width: abs(curr.x - start.x),
                                        height: abs(curr.y - start.y)
                                    )
                                    if rect.width > 5 && rect.height > 5 {
                                        state.cropRect = rect
                                        state.hasSelectedArea = true
                                        if state.isTextExtractorMode {
                                            // Windows 11 Text Extractor: instant OCR extraction & copy
                                            controller.performInstantTextExtraction(cropRect: rect)
                                            return
                                        }
                                        state.updateCroppedImage()
                                    }
                                    state.selectionDragStart = nil
                                    state.selectionDragCurrent = nil
                                }
                        )
                        .onTapGesture(count: 2) {
                            // Double-click captures entire screen
                            state.cropRect = CGRect(origin: .zero, size: geo.size)
                            state.hasSelectedArea = true
                            if state.isTextExtractorMode {
                                controller.performInstantTextExtraction(cropRect: state.cropRect)
                                return
                            }
                            state.updateCroppedImage()
                        }
                    
                    // Top floating instructions banner
                    if state.selectionDragStart == nil {
                        HStack(spacing: 8) {
                            Image(systemName: state.isTextExtractorMode ? "text.viewfinder" : "camera.viewfinder")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(state.isTextExtractorMode ? Color(hex: 0xC084FC) : .white)
                            Text(state.isTextExtractorMode ? "Drag over text to extract & copy • Space for full screen • Esc to cancel" : "Drag to select • Space for full screen • Esc to cancel")
                                .font(CosmicFonts.medium(size: 12))
                        }
                        .foregroundColor(.white)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.black.opacity(0.85))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(state.isTextExtractorMode ? Color(hex: 0xC084FC).opacity(0.6) : Color.white.opacity(0.25), lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.4), radius: 6)
                        .position(x: geo.size.width / 2, y: 44)
                    }
                    
                    // Center Spinner for Text Extractor when running
                    if state.isAnalyzingVision && state.isTextExtractorMode {
                        HStack(spacing: 8) {
                            ProgressView()
                                .controlSize(.small)
                            Text("Extracting Text...")
                                .font(CosmicFonts.semiBold(size: 13))
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.black.opacity(0.85))
                        .clipShape(Capsule())
                        .overlay(Capsule().stroke(Color(hex: 0xC084FC).opacity(0.8), lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.5), radius: 8)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    }
                    
                    // Live drag dimension badge
                    if let r = activeRect, r.width > 10 && r.height > 10 {
                        if state.isTextExtractorMode {
                            HStack(spacing: 4) {
                                Image(systemName: "text.viewfinder")
                                    .font(.system(size: 10, weight: .semibold))
                                Text("Extract Text • \(Int(r.width)) × \(Int(r.height))")
                                    .font(CosmicFonts.mono(size: 10.5))
                            }
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color(hex: 0x8B5CF6).opacity(0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                            .shadow(color: Color.black.opacity(0.4), radius: 2)
                            .position(x: max(75, min(r.minX + 75, geo.size.width - 75)),
                                      y: max(20, r.minY - 18))
                        } else {
                            dimensionBadge(width: r.width, height: r.height)
                                .position(x: max(60, min(r.minX + 60, geo.size.width - 60)),
                                          y: max(20, r.minY - 18))
                        }
                    }
                }
                
                // 5. Phase 2: Active Selected Area Mode (when hasSelectedArea)
                if state.hasSelectedArea {
                    // Interactive Canvas within the selected cropRect
                    ZStack(alignment: .topLeading) {
                        // Non-text Committed Annotations
                        ForEach(state.annotations.filter {
                            if case .text = $0 { return false }
                            return true
                        }) { annotation in
                            renderAnnotation(annotation)
                        }
                        
                        // Live In-Progress Drawing
                        renderLiveDrawing()
                        
                        // Drawing & Text Placement Gesture Overlay
                        Color.clear
                            .frame(width: state.cropRect.width, height: state.cropRect.height)
                            .contentShape(Rectangle())
                            .gesture(toolGesture(width: state.cropRect.width, height: state.cropRect.height))
                        
                        // Movable Placed Text Annotations Layer
                        ForEach(state.annotations.compactMap { ann -> (UUID, String, CGPoint, NSColor, CGFloat)? in
                            if case .text(let id, let text, let pt, let color, let fontSize) = ann {
                                return (id, text, pt, color, fontSize)
                            }
                            return nil
                        }, id: \.0) { item in
                            draggableTextAnnotation(
                                id: item.0,
                                text: item.1,
                                pt: item.2,
                                color: item.3,
                                fontSize: item.4,
                                maxWidth: state.cropRect.width,
                                maxHeight: state.cropRect.height
                            )
                        }
                        
                        // 8 Interactive Sizing Handles
                        resizeHandles(width: state.cropRect.width, height: state.cropRect.height, geoSize: geo.size)
                        
                        // Floating Text Input Card (when typing text)
                        if let textPt = state.activeTextPoint {
                            textInputField(at: textPt, maxWidth: state.cropRect.width, maxHeight: state.cropRect.height)
                        }
                    }
                    .frame(width: state.cropRect.width, height: state.cropRect.height)
                    .position(x: state.cropRect.midX, y: state.cropRect.midY)
                    
                    // Selected Area Dimension Badge
                    dimensionBadge(width: state.cropRect.width, height: state.cropRect.height)
                        .position(x: max(60, min(state.cropRect.minX + 60, geo.size.width - 60)),
                                  y: max(20, state.cropRect.minY - 18))
                    
                    // Floating Action Toolbar (Copy, Save, Re-select, Close)
                    horizontalToolbar(geoSize: geo.size)
                    
                    // Floating Annotation Tools Toolbar (Pencil, Arrow, Box, Marker, Text, Color, Undo)
                    verticalToolbar(geoSize: geo.size)
                    
                    // Live Eyedropper Loupe in Edit Mode
                    if state.activeTool == .eyedropper, let mouse = state.currentMouseLocation {
                        colorLoupeView(at: mouse, geoSize: geo.size)
                    }
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .onAppear {
                setupKeyboardMonitor()
                NSCursor.crosshair.push()
            }
            .onDisappear {
                NSCursor.pop()
            }
        }
        .ignoresSafeArea()
    }
    
    // MARK: - Dimension Badge
    @ViewBuilder
    private func dimensionBadge(width: CGFloat, height: CGFloat) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "aspectratio")
                .font(.system(size: 9))
            Text("\(Int(width)) × \(Int(height)) px")
                .font(CosmicFonts.mono(size: 11))
        }
        .foregroundColor(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Color.black.opacity(0.85))
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(Color.white.opacity(0.25), lineWidth: 0.8)
        )
    }
    
    // MARK: - Color Loupe (Eyedropper) Widget
    @ViewBuilder
    private func colorLoupeView(at point: CGPoint, geoSize: CGSize) -> some View {
        let offsetX: CGFloat = point.x + 95 > geoSize.width ? -110 : 25
        let offsetY: CGFloat = point.y + 115 > geoSize.height ? -115 : 25
        let posX = point.x + offsetX
        let posY = point.y + offsetY
        
        VStack(spacing: 4) {
            // 7x7 Magnified Pixel Grid
            if !state.loupePixels.isEmpty {
                VStack(spacing: 0.5) {
                    ForEach(0..<state.loupePixels.count, id: \.self) { row in
                        HStack(spacing: 0.5) {
                            ForEach(0..<state.loupePixels[row].count, id: \.self) { col in
                                Rectangle()
                                    .fill(state.loupePixels[row][col])
                                    .frame(width: 8, height: 8)
                                    .overlay(
                                        // Center pixel crosshair highlight
                                        row == 3 && col == 3 ?
                                        Rectangle()
                                            .stroke(Color.white, lineWidth: 1.2)
                                            .shadow(color: .black, radius: 1)
                                        : nil
                                    )
                            }
                        }
                    }
                }
                .padding(3)
                .background(Color.black.opacity(0.6))
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            
            // Hex & RGB Label
            HStack(spacing: 4) {
                let hexColor = Color(hex: UInt(state.hoveredColorHex.replacingOccurrences(of: "#", with: ""), radix: 16) ?? 0xFFFFFF)
                Circle()
                    .fill(hexColor)
                    .frame(width: 8, height: 8)
                    .overlay(Circle().stroke(Color.white.opacity(0.4), lineWidth: 0.5))
                
                Text(state.hoveredColorHex)
                    .font(CosmicFonts.mono(size: 10.5))
                    .foregroundColor(.white)
            }
            
            if state.isColorPickerOnlyMode || state.activeTool == .eyedropper {
                Text("Click to copy color")
                    .font(CosmicFonts.regular(size: 9))
                    .foregroundColor(Color.white.opacity(0.85))
            } else {
                Text("Press C to copy")
                    .font(CosmicFonts.regular(size: 9))
                    .foregroundColor(Color.white.opacity(0.7))
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: 0x141418).opacity(0.92))
                .shadow(color: Color.black.opacity(0.5), radius: 8, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.20), lineWidth: 1)
        )
        .position(x: posX, y: posY)
    }
    
    // MARK: - Point for Resize Handle
    private func pointForHandle(_ handle: ResizeHandle, width: CGFloat, height: CGFloat) -> CGPoint {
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
    
    private func cursorForHandle(_ handle: ResizeHandle) -> NSCursor {
        switch handle {
        case .midLeft, .midRight:
            return .resizeLeftRight
        case .topCenter, .bottomCenter:
            return .resizeUpDown
        case .topLeft, .bottomRight, .topRight, .bottomLeft:
            return .crosshair
        }
    }
    
    // MARK: - Resize Gesture for Handle
    private func resizeGesture(handle: ResizeHandle, geoSize: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .local)
            .onChanged { value in
                if !state.isResizing {
                    state.isResizing = true
                    state.dragStartCropRect = state.cropRect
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
                
                state.cropRect = newRect
                state.updateCroppedImage()
            }
            .onEnded { _ in
                state.isResizing = false
            }
    }
    
    // MARK: - 8 Corner / Edge Handles
    @ViewBuilder
    private func resizeHandles(width: CGFloat, height: CGFloat, geoSize: CGSize) -> some View {
        ForEach(ResizeHandle.allCases, id: \.self) { handle in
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
                .onHover { hovering in
                    if hovering {
                        cursorForHandle(handle).push()
                    } else {
                        NSCursor.pop()
                    }
                }
        }
    }
    
    // MARK: - Toolbar Positioning Helpers
    private func horizontalToolbarPosition(geoSize: CGSize) -> CGPoint {
        var estimatedWidth: CGFloat = 290
        if state.detectedQRCodes.first != nil { estimatedWidth += 90 }
        if let txt = state.recognizedText, !txt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            estimatedWidth += 95
        }
        let barWidth: CGFloat = estimatedWidth
        let barHeight: CGFloat = 36
        
        var targetY = state.cropRect.maxY + 24
        // Ensure toolbar stays above the system Dock
        let bottomSafeMargin: CGFloat = 110
        if targetY + barHeight / 2 > geoSize.height - bottomSafeMargin {
            targetY = max(60, state.cropRect.minY - 28)
        }
        if targetY - barHeight / 2 < 44 {
            targetY = geoSize.height - bottomSafeMargin
        }
        
        var targetX = state.cropRect.maxX - barWidth / 2
        targetX = max(barWidth / 2 + 10, min(targetX, geoSize.width - barWidth / 2 - 10))
        return CGPoint(x: targetX, y: targetY)
    }
    
    private func verticalToolbarPosition(geoSize: CGSize) -> CGPoint {
        let barWidth: CGFloat = 36
        let barHeight: CGFloat = 350
        
        var targetX = state.cropRect.maxX + 24
        if targetX + barWidth / 2 > geoSize.width - 10 {
            targetX = state.cropRect.minX - 24
        }
        if targetX - barWidth / 2 < 10 {
            targetX = geoSize.width - 24
        }
        
        var targetY = state.cropRect.minY + barHeight / 2
        targetY = max(barHeight / 2 + 10, min(targetY, geoSize.height - barHeight / 2 - 10))
        return CGPoint(x: targetX, y: targetY)
    }

    // MARK: - Horizontal Toolbar (Actions) Docked to CropRect
    @ViewBuilder
    private func horizontalToolbar(geoSize: CGSize) -> some View {
        let pos = horizontalToolbarPosition(geoSize: geoSize)
        
        HStack(spacing: 6) {
            // Live Vision OCR analyzing indicator
            if state.isAnalyzingVision {
                HStack(spacing: 4) {
                    ProgressView()
                        .controlSize(.mini)
                    Text("OCR...")
                        .font(CosmicFonts.mono(size: 9.5))
                        .foregroundColor(Color.white.opacity(0.85))
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.08))
                .clipShape(Capsule())
            }
            
            // Detected QR Code / Link Action (Emerald)
            if let qrPayload = state.detectedQRCodes.first {
                Button(action: {
                    controller.handleDetectedQRCode(qrPayload)
                }) {
                    HStack(spacing: 4) {
                        Image(systemName: "qrcode.viewfinder")
                            .font(.system(size: 11, weight: .bold))
                        Text(qrPayload.hasPrefix("http") ? "Open Link" : "Copy QR")
                            .font(CosmicFonts.semiBold(size: 11))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 6)
                    .background(CosmicTheme.accentEmerald)
                    .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                }
                .buttonStyle(.plain)
                .help("QR Code: \(qrPayload)")
            }
            
            // Extract Text OCR Button (Purple) - Always visible and responsive
            Button(action: {
                controller.copyExtractedText()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "text.viewfinder")
                        .font(.system(size: 11, weight: .bold))
                    Text(state.isAnalyzingVision ? "Extracting..." : "Copy Text")
                        .font(CosmicFonts.semiBold(size: 11))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(CosmicTheme.accentPurple)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help(
                (state.recognizedText?.isEmpty == false)
                    ? "Copy detected text via OCR (\(state.recognizedText!.split(whereSeparator: \.isWhitespace).count) words)"
                    : "Extract and copy text via OCR"
            )
            
            // Pin to Screen (Floating Reference Window)
            Button(action: {
                controller.pinToScreen()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "pin.fill")
                        .font(.system(size: 10, weight: .semibold))
                    Text("Pin")
                        .font(CosmicFonts.medium(size: 11.5))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Pin screenshot to screen as floating reference window")
            
            // Copy to Clipboard (Primary Blue)
            Button(action: {
                controller.copyToClipboard()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "doc.on.doc.fill")
                        .font(.system(size: 11, weight: .bold))
                    Text("Copy")
                        .font(CosmicFonts.semiBold(size: 11.5))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(CosmicTheme.accentBlue)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Copy to clipboard & history (⌘C / Enter)")
            
            // Save to File
            Button(action: {
                controller.saveToFile()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 11, weight: .semibold))
                    Text("Save")
                        .font(CosmicFonts.medium(size: 11.5))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Save PNG to disk (⌘S)")
            
            // Re-select Button
            Button(action: {
                state.hasSelectedArea = false
                state.annotations.removeAll()
                state.cropRect = .zero
                state.recognizedText = nil
                state.detectedQRCodes.removeAll()
            }) {
                HStack(spacing: 4) {
                    Image(systemName: "arrow.counterclockwise")
                        .font(.system(size: 10, weight: .bold))
                    Text("Re-select")
                        .font(CosmicFonts.medium(size: 11))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Clear selection & re-drag")
            
            // Cancel / Close
            Button(action: {
                controller.closeCapture(restoreWindow: false)
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Color.white.opacity(0.85))
                    .frame(width: 24, height: 24)
                    .background(Color.white.opacity(0.10))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .help("Cancel screenshot (Esc)")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: 0x1E1E22).opacity(0.96))
                .shadow(color: Color.black.opacity(0.4), radius: 8, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
        .fixedSize()
        .position(pos)
    }
    
    // MARK: - Vertical Toolbar (Tools) Docked to CropRect
    @ViewBuilder
    private func verticalToolbar(geoSize: CGSize) -> some View {
        let pos = verticalToolbarPosition(geoSize: geoSize)
        
        VStack(spacing: 5) {
            // Pencil (Freehand)
            toolButton(tool: .pencil, icon: "pencil", tooltip: "Pencil / Freehand")
            
            // Straight Line
            toolButton(tool: .line, icon: "line.diagonal", tooltip: "Straight Line")
            
            // Arrow (with visible tip)
            toolButton(tool: .arrow, icon: "arrow.up.right", tooltip: "Arrow Annotation")
            
            // Rectangle / Square
            toolButton(tool: .rectangle, icon: "square", tooltip: "Square / Rectangle")
            
            // Triangle
            toolButton(tool: .triangle, icon: "triangle", tooltip: "Triangle Shape")
            
            // Marker / Highlighter
            toolButton(tool: .marker, icon: "highlighter", tooltip: "Highlighter Marker")
            
            // Text Overlay
            toolButton(tool: .text, icon: "character.textbox", tooltip: "Text Overlay")
            
            // Fixed-width subtle divider
            Rectangle()
                .fill(Color.white.opacity(0.2))
                .frame(width: 22, height: 1)
                .padding(.vertical, 3)
            
            // Color Swatch Button with Popover
            Button(action: {
                withAnimation(.easeInOut(duration: 0.15)) {
                    state.showColorPicker.toggle()
                }
            }) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(state.activeColor.color)
                    .frame(width: 22, height: 22)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(Color.white, lineWidth: 1.5)
                    )
                    .shadow(color: Color.black.opacity(0.4), radius: 2)
            }
            .buttonStyle(.plain)
            .help("Choose annotation color")
            .popover(isPresented: $state.showColorPicker, arrowEdge: .leading) {
                colorPaletteView
            }
            
            // Eyedropper / Color Picker Tool
            toolButton(tool: .eyedropper, icon: "eyedropper.halffull", tooltip: "Eyedropper (Pick Color from Image)")
            
            // Undo (⌘Z)
            Button(action: {
                _ = state.annotations.popLast()
            }) {
                Image(systemName: "arrow.uturn.backward")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(state.annotations.isEmpty ? Color.white.opacity(0.3) : Color.white)
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            .disabled(state.annotations.isEmpty)
            .help("Undo last annotation (⌘Z)")
        }
        .frame(width: 36)
        .padding(.vertical, 6)
        .padding(.horizontal, 4)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: 0x1E1E22).opacity(0.96))
                .shadow(color: Color.black.opacity(0.4), radius: 8, x: 0, y: 3)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
        .fixedSize()
        .position(pos)
    }
    
    // MARK: - Tool Button Helper
    @ViewBuilder
    private func toolButton(tool: ScreenCaptureTool, icon: String, tooltip: String) -> some View {
        let isSelected = state.activeTool == tool
        Button(action: {
            if tool != .eyedropper {
                state.previousTool = tool
            }
            state.activeTool = tool
        }) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: isSelected ? .bold : .regular))
                .foregroundColor(isSelected ? state.activeColor.color : Color.white.opacity(0.85))
                .frame(width: 26, height: 26)
                .background(
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(isSelected ? Color.white.opacity(0.18) : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .help(tooltip)
    }
    
    // MARK: - Color Palette Popover
    private var colorPaletteView: some View {
        VStack(spacing: 8) {
            Text("Annotation Color")
                .font(CosmicFonts.semiBold(size: 11))
                .foregroundColor(CosmicTheme.textPrimary)
            
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(26), spacing: 6), count: 4), spacing: 6) {
                ForEach(ScreenCaptureColor.palette) { item in
                    Button(action: {
                        state.activeColor = item
                        state.showColorPicker = false
                    }) {
                        Circle()
                            .fill(item.color)
                            .frame(width: 22, height: 22)
                            .overlay(
                                Circle()
                                    .stroke(state.activeColor.id == item.id ? Color.white : Color.clear, lineWidth: 2)
                            )
                            .shadow(color: Color.black.opacity(0.3), radius: 2)
                    }
                    .buttonStyle(.plain)
                }
            }
            
            Divider()
                .background(Color.white.opacity(0.15))
            
            Button(action: {
                state.showColorPicker = false
                state.activeTool = .eyedropper
            }) {
                HStack(spacing: 6) {
                    Image(systemName: "eyedropper.halffull")
                        .font(.system(size: 11))
                    Text("Pick from Screen")
                        .font(CosmicFonts.regular(size: 11))
                }
                .foregroundColor(CosmicTheme.textPrimary)
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity)
                .background(Color.white.opacity(0.08))
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .background(CosmicTheme.bgCard)
    }
    
    // MARK: - Text Input Overlay Card (Clean Mac Markup Style)
    @ViewBuilder
    private func textInputField(at pt: CGPoint, maxWidth: CGFloat, maxHeight: CGFloat) -> some View {
        let cardW: CGFloat = 200
        let cardH: CGFloat = 34
        let clampedX = min(max(cardW / 2 + 6, pt.x + cardW / 2), maxWidth - cardW / 2 - 6)
        let clampedY = min(max(cardH / 2 + 6, pt.y + cardH / 2), maxHeight - cardH / 2 - 6)
        
        HStack(spacing: 8) {
            FloatingTextInputView(
                text: $state.activeTextContent,
                color: state.activeColor.nsColor,
                onCommit: { commitTextAnnotation() },
                onCancel: {
                    state.activeTextPoint = nil
                    state.activeTextContent = ""
                }
            )
            .frame(width: 140, height: 22)
            
            // Minimal Return key indicator
            Button(action: {
                commitTextAnnotation()
            }) {
                Image(systemName: "return")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Color.white.opacity(0.85))
                    .frame(width: 20, height: 20)
                    .background(Color.white.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .buttonStyle(.plain)
            .help("Confirm placement (Return)")
            
            Button(action: {
                state.activeTextPoint = nil
                state.activeTextContent = ""
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Color.white.opacity(0.6))
                    .frame(width: 16, height: 16)
            }
            .buttonStyle(.plain)
            .help("Cancel (Esc)")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(hex: 0x1A1A1E).opacity(0.92))
                .shadow(color: Color.black.opacity(0.4), radius: 6, x: 0, y: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.white.opacity(0.2), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
        )
        .position(x: clampedX, y: clampedY)
    }
    
    private func commitTextAnnotation() {
        guard let pt = state.activeTextPoint, !state.activeTextContent.trimmingCharacters(in: .whitespaces).isEmpty else {
            state.activeTextPoint = nil
            state.activeTextContent = ""
            return
        }
        let annotation = ScreenCaptureAnnotation.text(
            id: UUID(),
            text: state.activeTextContent,
            point: pt,
            color: state.activeColor.nsColor,
            fontSize: 16
        )
        state.annotations.append(annotation)
        state.activeTextPoint = nil
        state.activeTextContent = ""
    }
    
    // MARK: - Movable Placed Text Annotation
    @ViewBuilder
    private func draggableTextAnnotation(
        id: UUID,
        text: String,
        pt: CGPoint,
        color: NSColor,
        fontSize: CGFloat,
        maxWidth: CGFloat,
        maxHeight: CGFloat
    ) -> some View {
        let isHovered = state.hoveredTextId == id
        let isDragging = state.draggingTextId == id
        
        HStack(spacing: 5) {
            Text(text)
                .font(.system(size: fontSize, weight: .bold))
                .foregroundColor(Color(color))
                .shadow(color: Color.black.opacity(0.85), radius: 2, x: 0, y: 1)
            
            if isHovered || isDragging {
                Image(systemName: "arrow.up.and.down.and.arrow.left.and.right")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundColor(Color.white.opacity(0.9))
                    .frame(width: 14, height: 14)
                    .background(Color.black.opacity(0.7))
                    .clipShape(Circle())
            }
        }
        .padding(.horizontal, 4)
        .padding(.vertical, 2)
        .background(
            Group {
                if isHovered || isDragging {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Color.white.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [3, 2]))
                        .background(Color.black.opacity(0.2))
                }
            }
        )
        .contentShape(Rectangle())
        .offset(x: pt.x, y: pt.y)
        .gesture(
            DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { value in
                    if state.draggingTextId != id {
                        state.draggingTextId = id
                        state.dragStartTextPoint = pt
                    }
                    let clampedX = min(max(0, state.dragStartTextPoint.x + value.translation.width), maxWidth - 20)
                    let clampedY = min(max(0, state.dragStartTextPoint.y + value.translation.height), maxHeight - 20)
                    state.moveTextAnnotation(id: id, newPoint: CGPoint(x: clampedX, y: clampedY))
                }
                .onEnded { _ in
                    state.draggingTextId = nil
                }
        )
        .onTapGesture {
            // Tap confirmed text to re-edit
            if state.activeTextPoint == nil {
                state.activeTextPoint = pt
                state.activeTextContent = text
                state.annotations.removeAll(where: { $0.id == id })
            }
        }
        .onHover { hovering in
            if hovering {
                state.hoveredTextId = id
                NSCursor.openHand.push()
            } else {
                if state.hoveredTextId == id {
                    state.hoveredTextId = nil
                }
                NSCursor.pop()
            }
        }
    }
    
    // MARK: - Render Annotation Helper
    @ViewBuilder
    private func renderAnnotation(_ annotation: ScreenCaptureAnnotation) -> some View {
        switch annotation {
        case .rectangle(_, let rect, let color, let lineWidth):
            RoundedRectangle(cornerRadius: 2)
                .stroke(Color(color), lineWidth: lineWidth)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
            
        case .triangle(_, let rect, let color, let lineWidth):
            Path { path in
                path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                path.closeSubpath()
            }
            .stroke(Color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            
        case .line(_, let start, let end, let color, let lineWidth):
            Path { path in
                path.move(to: start)
                path.addLine(to: end)
            }
            .stroke(Color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            
        case .arrow(_, let start, let end, let color, let lineWidth):
            arrowCanvas(start: start, end: end, color: Color(color), lineWidth: lineWidth)
            
        case .pencil(_, let points, let color, let lineWidth):
            Path { path in
                guard let first = points.first else { return }
                path.move(to: first)
                for pt in points.dropFirst() {
                    path.addLine(to: pt)
                }
            }
            .stroke(Color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            
        case .marker(_, let points, let color, let lineWidth):
            Path { path in
                guard let first = points.first else { return }
                path.move(to: first)
                for pt in points.dropFirst() {
                    path.addLine(to: pt)
                }
            }
            .stroke(Color(color).opacity(0.35), style: StrokeStyle(lineWidth: lineWidth, lineCap: .square, lineJoin: .bevel))
            
        case .text:
            EmptyView()
        }
    }
    
    // MARK: - Render Arrow with Solid Arrowhead Tip
    @ViewBuilder
    private func arrowCanvas(start: CGPoint, end: CGPoint, color: Color, lineWidth: CGFloat) -> some View {
        Canvas { ctx, size in
            let dist = hypot(end.x - start.x, end.y - start.y)
            guard dist > 3 else { return }
            
            // Shaft Line
            var line = Path()
            line.move(to: start)
            line.addLine(to: end)
            ctx.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
            
            // Solid Arrowhead Triangle Tip
            let angle = atan2(end.y - start.y, end.x - start.x)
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
            
            var head = Path()
            head.move(to: end)
            head.addLine(to: tip1)
            head.addLine(to: tip2)
            head.closeSubpath()
            ctx.fill(head, with: .color(color))
        }
    }
    
    // MARK: - Render Live In-Progress Drawing
    @ViewBuilder
    private func renderLiveDrawing() -> some View {
        if state.isDrawing {
            if let start = state.drawingStartPoint, let current = state.drawingCurrentPoint {
                switch state.activeTool {
                case .rectangle:
                    let x = min(start.x, current.x)
                    let y = min(start.y, current.y)
                    let w = abs(current.x - start.x)
                    let h = abs(current.y - start.y)
                    RoundedRectangle(cornerRadius: 2)
                        .stroke(state.activeColor.color, lineWidth: 3)
                        .frame(width: w, height: h)
                        .position(x: x + w / 2, y: y + h / 2)
                    
                case .triangle:
                    let x = min(start.x, current.x)
                    let y = min(start.y, current.y)
                    let w = abs(current.x - start.x)
                    let h = abs(current.y - start.y)
                    let rect = CGRect(x: x, y: y, width: w, height: h)
                    Path { path in
                        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
                        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                        path.closeSubpath()
                    }
                    .stroke(state.activeColor.color, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
                    
                case .line:
                    Path { path in
                        path.move(to: start)
                        path.addLine(to: current)
                    }
                    .stroke(state.activeColor.color, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    
                case .arrow:
                    arrowCanvas(start: start, end: current, color: state.activeColor.color, lineWidth: 3.5)
                    
                case .pencil:
                    Path { path in
                        guard let first = state.drawingPoints.first else { return }
                        path.move(to: first)
                        for pt in state.drawingPoints.dropFirst() {
                            path.addLine(to: pt)
                        }
                    }
                    .stroke(state.activeColor.color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    
                case .marker:
                    Path { path in
                        guard let first = state.drawingPoints.first else { return }
                        path.move(to: first)
                        for pt in state.drawingPoints.dropFirst() {
                            path.addLine(to: pt)
                        }
                    }
                    .stroke(state.activeColor.color.opacity(0.35), style: StrokeStyle(lineWidth: 16, lineCap: .square, lineJoin: .bevel))
                    
                case .text, .eyedropper:
                    EmptyView()
                }
            }
        }
    }
    
    // MARK: - Canvas Gesture Dispatcher
    private func toolGesture(width: CGFloat, height: CGFloat) -> some Gesture {
        if state.activeTool == .text {
            return AnyGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onEnded { value in
                        guard !state.isResizing else { return }
                        if !state.activeTextContent.trimmingCharacters(in: .whitespaces).isEmpty {
                            commitTextAnnotation()
                        }
                        state.activeTextPoint = value.location
                        state.activeTextContent = ""
                    }
                    .map { _ in () }
            )
        } else if state.activeTool == .eyedropper {
            return AnyGesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        let globalPt = CGPoint(
                            x: state.cropRect.minX + value.location.x,
                            y: state.cropRect.minY + value.location.y
                        )
                        state.updateMouseLocation(globalPt)
                    }
                    .onEnded { value in
                        let globalPt = CGPoint(
                            x: state.cropRect.minX + value.location.x,
                            y: state.cropRect.minY + value.location.y
                        )
                        state.updateMouseLocation(globalPt)
                        controller.applyEyedropperSelection()
                    }
                    .map { _ in () }
            )
        } else {
            return AnyGesture(canvasDragGesture(width: width, height: height).map { _ in () })
        }
    }
    
    // MARK: - Drawing Drag Gesture
    private func canvasDragGesture(width: CGFloat, height: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2, coordinateSpace: .local)
            .onChanged { value in
                guard !state.isResizing else { return }
                let pt = value.location
                if !state.isDrawing {
                    state.isDrawing = true
                    state.drawingStartPoint = pt
                    state.drawingPoints = [pt]
                }
                state.drawingCurrentPoint = pt
                
                if state.activeTool == .pencil || state.activeTool == .marker {
                    if let last = state.drawingPoints.last, hypot(pt.x - last.x, pt.y - last.y) < 2 {
                        return
                    }
                    state.drawingPoints.append(pt)
                }
            }
            .onEnded { value in
                guard !state.isResizing else { return }
                let pt = value.location
                
                state.isDrawing = false
                
                switch state.activeTool {
                case .rectangle:
                    if let start = state.drawingStartPoint {
                        let x = min(start.x, pt.x)
                        let y = min(start.y, pt.y)
                        let w = abs(pt.x - start.x)
                        let h = abs(pt.y - start.y)
                        if w > 3 && h > 3 {
                            let item = ScreenCaptureAnnotation.rectangle(
                                id: UUID(),
                                rect: CGRect(x: x, y: y, width: w, height: h),
                                color: state.activeColor.nsColor,
                                lineWidth: 3
                            )
                            state.annotations.append(item)
                        }
                    }
                case .triangle:
                    if let start = state.drawingStartPoint {
                        let x = min(start.x, pt.x)
                        let y = min(start.y, pt.y)
                        let w = abs(pt.x - start.x)
                        let h = abs(pt.y - start.y)
                        if w > 3 && h > 3 {
                            let item = ScreenCaptureAnnotation.triangle(
                                id: UUID(),
                                rect: CGRect(x: x, y: y, width: w, height: h),
                                color: state.activeColor.nsColor,
                                lineWidth: 3
                            )
                            state.annotations.append(item)
                        }
                    }
                case .line:
                    if let start = state.drawingStartPoint, hypot(pt.x - start.x, pt.y - start.y) > 3 {
                        let item = ScreenCaptureAnnotation.line(
                            id: UUID(),
                            start: start,
                            end: pt,
                            color: state.activeColor.nsColor,
                            lineWidth: 3
                        )
                        state.annotations.append(item)
                    }
                case .arrow:
                    if let start = state.drawingStartPoint, hypot(pt.x - start.x, pt.y - start.y) > 3 {
                        let item = ScreenCaptureAnnotation.arrow(
                            id: UUID(),
                            start: start,
                            end: pt,
                            color: state.activeColor.nsColor,
                            lineWidth: 3.5
                        )
                        state.annotations.append(item)
                    }
                case .pencil:
                    if state.drawingPoints.count > 1 {
                        let item = ScreenCaptureAnnotation.pencil(
                            id: UUID(),
                            points: state.drawingPoints,
                            color: state.activeColor.nsColor,
                            lineWidth: 2.5
                        )
                        state.annotations.append(item)
                    }
                case .marker:
                    if state.drawingPoints.count > 1 {
                        let item = ScreenCaptureAnnotation.marker(
                            id: UUID(),
                            points: state.drawingPoints,
                            color: state.activeColor.nsColor,
                            lineWidth: 16
                        )
                        state.annotations.append(item)
                    }
                case .text, .eyedropper:
                    break
                }
                
                state.drawingStartPoint = nil
                state.drawingCurrentPoint = nil
                state.drawingPoints.removeAll()
            }
    }
    
    // MARK: - Keyboard Monitor
    private func setupKeyboardMonitor() {
        NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            // Esc = 53 -> Always cancels capture immediately
            if event.keyCode == 53 {
                if state.activeTextPoint != nil {
                    state.activeTextPoint = nil
                    state.activeTextContent = ""
                    return nil
                }
                if state.activeTool == .eyedropper {
                    state.activeTool = state.previousTool ?? .pencil
                    return nil
                }
                controller.closeCapture(restoreWindow: state.isColorPickerOnlyMode)
                return nil
            }
            
            // Space = 49 (when no selection active and not typing text) -> capture full screen
            if event.keyCode == 49 && !state.hasSelectedArea && state.activeTextPoint == nil {
                state.cropRect = CGRect(origin: .zero, size: state.originalImageSize)
                state.hasSelectedArea = true
                if state.isTextExtractorMode {
                    controller.performInstantTextExtraction(cropRect: state.cropRect)
                    return nil
                }
                state.updateCroppedImage()
                return nil
            }
            
            // Cmd+C = Copy
            if event.keyCode == 8 && event.modifierFlags.contains(.command) {
                if state.hasSelectedArea {
                    controller.copyToClipboard()
                }
                return nil
            }
            
            // Enter = Copy (when area selected and not typing in text field)
            if event.keyCode == 36 && state.activeTextPoint == nil {
                if state.hasSelectedArea {
                    controller.copyToClipboard()
                }
                return nil
            }
            
            // Cmd+S = Save
            if event.keyCode == 1 && event.modifierFlags.contains(.command) {
                if state.hasSelectedArea {
                    controller.saveToFile()
                }
                return nil
            }
            
            // Cmd+Z = Undo
            if event.keyCode == 6 && event.modifierFlags.contains(.command) {
                _ = state.annotations.popLast()
                return nil
            }
            
            return event
        }
    }
}

// MARK: - AppKit Floating Text Field with Instant Keyboard Focus
struct FloatingTextInputView: NSViewRepresentable {
    @Binding var text: String
    var color: NSColor
    var onCommit: () -> Void
    var onCancel: () -> Void
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeNSView(context: Context) -> CustomOverlayTextField {
        let textField = CustomOverlayTextField()
        textField.isBordered = false
        textField.isBezeled = false
        textField.drawsBackground = false
        textField.focusRingType = .none
        textField.isEditable = true
        textField.isSelectable = true
        textField.font = NSFont.boldSystemFont(ofSize: 15)
        textField.textColor = color
        
        let placeholderAttrs: [NSAttributedString.Key: Any] = [
            .foregroundColor: color.withAlphaComponent(0.6),
            .font: NSFont.boldSystemFont(ofSize: 15)
        ]
        textField.placeholderAttributedString = NSAttributedString(string: "Type text...", attributes: placeholderAttrs)
        textField.delegate = context.coordinator
        textField.target = context.coordinator
        textField.action = #selector(Coordinator.textSubmitted(_:))
        textField.onEscape = onCancel
        
        DispatchQueue.main.async {
            textField.window?.makeKey()
            textField.window?.makeFirstResponder(textField)
            textField.selectText(nil)
        }
        
        return textField
    }
    
    func updateNSView(_ nsView: CustomOverlayTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
        nsView.textColor = color
    }
    
    class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: FloatingTextInputView
        
        init(_ parent: FloatingTextInputView) {
            self.parent = parent
        }
        
        func controlTextDidChange(_ obj: Notification) {
            if let tf = obj.object as? NSTextField {
                parent.text = tf.stringValue
            }
        }
        
        @objc func textSubmitted(_ sender: NSTextField) {
            parent.onCommit()
        }
    }
}

class CustomOverlayTextField: NSTextField {
    var onEscape: (() -> Void)?
    
    override var acceptsFirstResponder: Bool { true }
    
    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }
    
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // ESC
            cancelOperation(nil)
            return
        }
        super.keyDown(with: event)
    }
}
