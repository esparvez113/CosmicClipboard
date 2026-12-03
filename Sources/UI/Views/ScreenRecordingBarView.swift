import SwiftUI
import AppKit

// MARK: - Floating Recording Control Pill Bar
struct ScreenRecordingBarView: View {
    @ObservedObject var state: ScreenRecorderState
    let controller: ScreenRecorderController
    
    init(state: ScreenRecorderState, controller: ScreenRecorderController) {
        self.state = state
        self.controller = controller
    }
    
    private var formattedTime: String {
        let minutes = state.elapsedSeconds / 60
        let seconds = state.elapsedSeconds % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }
    
    var body: some View {
        HStack(spacing: 10) {
            // Drag Handle Indicator
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(Color.white.opacity(0.35))
                .frame(width: 14)
                .help("Drag to reposition control bar")

            // Flashing Red Recording Indicator
            HStack(spacing: 6) {
                Circle()
                    .fill(Color.red)
                    .frame(width: 10, height: 10)
                    .opacity(state.isPaused ? 0.4 : 1.0)
                
                Text(formattedTime)
                    .font(CosmicFonts.mono(size: 13))
                    .bold()
                    .foregroundColor(.white)
            }
            .padding(.leading, 2)
            
            // Mode / Resolution / FPS Badge
            Text("\(state.selectedResolution.title) • \(state.selectedFPS)fps")
                .font(CosmicFonts.mono(size: 10))
                .foregroundColor(Color.white.opacity(0.65))
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(Color.white.opacity(0.10))
                .clipShape(Capsule())
            
            // Subtle Divider
            Rectangle()
                .fill(Color.white.opacity(0.20))
                .frame(width: 1, height: 16)
            
            // Pause / Resume Button
            Button(action: {
                controller.togglePause()
            }) {
                Image(systemName: state.isPaused ? "play.fill" : "pause.fill")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(state.isPaused ? Color.green : Color.white.opacity(0.9))
                    .frame(width: 26, height: 26)
                    .background(Color.white.opacity(0.10))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .help(state.isPaused ? "Resume recording" : "Pause recording")
            
            // Microphone Mute / Unmute Button (if microphone is enabled)
            if state.capturesMicrophone {
                Button(action: {
                    controller.toggleMicMute()
                }) {
                    Image(systemName: state.isMicMuted ? "mic.slash.fill" : "mic.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(state.isMicMuted ? Color.red : Color.orange)
                        .frame(width: 26, height: 26)
                        .background(state.isMicMuted ? Color.red.opacity(0.18) : Color.orange.opacity(0.18))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help(state.isMicMuted ? "Unmute microphone" : "Mute microphone")
            }
            
            // Stop & Review Button (Red)
            Button(action: {
                controller.stopRecording()
            }) {
                HStack(spacing: 5) {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("Stop")
                        .font(CosmicFonts.semiBold(size: 11.5))
                }
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.red)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                .shadow(color: Color.red.opacity(0.35), radius: 4)
            }
            .buttonStyle(.plain)
            .help("Stop recording & review (⌘⇧9)")
            
            // Discard / Cancel Button
            Button(action: {
                controller.cancelRecording()
            }) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundColor(Color.white.opacity(0.6))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
            .help("Discard recording without saving")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(height: 44)
        .background(
            ZStack {
                WindowDragView()
                Capsule()
                    .fill(Color(hex: 0x18181C).opacity(0.96))
            }
            .shadow(color: Color.black.opacity(0.45), radius: 10, x: 0, y: 4)
        )
        .overlay(
            Capsule()
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
    }
}

// MARK: - Section Frame Overlay (Passthrough red outline)
struct ScreenRecordingFrameView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 4)
                .strokeBorder(Color.red.opacity(0.85), style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
                .ignoresSafeArea()
        }
        .background(Color.clear)
    }
}

// MARK: - Floating Completion Toast
struct ScreenRecordingToastView: View {
    @ObservedObject var state: ScreenRecorderState
    let onDismiss: () -> Void
    
    var body: some View {
        HStack(spacing: 12) {
            // Video Icon
            ZStack {
                Circle()
                    .fill(Color.green.opacity(0.2))
                    .frame(width: 34, height: 34)
                Image(systemName: "video.fill")
                    .font(.system(size: 15))
                    .foregroundColor(Color.green)
            }
            
            // Info Column
            VStack(alignment: .leading, spacing: 2) {
                Text("Recording Saved")
                    .font(CosmicFonts.semiBold(size: 12))
                    .foregroundColor(CosmicTheme.textPrimary)
                
                Text("\(state.lastDurationFormatted) • \(state.lastDimensionsFormatted) • \(state.lastFileSizeFormatted)")
                    .font(CosmicFonts.mono(size: 10))
                    .foregroundColor(CosmicTheme.textMuted)
            }
            
            Spacer()
            
            // Quick Actions
            HStack(spacing: 6) {
                if let url = state.lastRecordedURL {
                    // Open Video Button
                    Button(action: {
                        NSWorkspace.shared.open(url)
                        onDismiss()
                    }) {
                        Text("Open")
                            .font(CosmicFonts.medium(size: 11))
                            .foregroundColor(.white)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(CosmicTheme.accentBlue)
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Open in default video player")
                    
                    // Reveal in Finder Button
                    Button(action: {
                        NSWorkspace.shared.activateFileViewerSelecting([url])
                        onDismiss()
                    }) {
                        Image(systemName: "folder")
                            .font(.system(size: 11))
                            .foregroundColor(Color.white.opacity(0.85))
                            .padding(5)
                            .background(Color.white.opacity(0.12))
                            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .help("Reveal file in Finder")
                }
                
                // Dismiss Button
                Button(action: {
                    onDismiss()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color.white.opacity(0.5))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(width: 360, height: 62)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(hex: 0x1A1A1E).opacity(0.96))
                .shadow(color: Color.black.opacity(0.4), radius: 10, x: 0, y: 4)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
    }
}
