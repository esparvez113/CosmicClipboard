import SwiftUI
import AppKit
import AVKit

// MARK: - Screen Recording Completion & Preview Prompt View
struct ScreenRecordingPromptView: View {
    @ObservedObject var state: ScreenRecorderState
    let controller: ScreenRecorderController
    
    var body: some View {
        VStack(spacing: 0) {
            // MARK: - Header Bar
            HStack(spacing: 12) {
                // Video Icon Badge
                HStack(spacing: 7) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(
                                colors: [Color.red.opacity(0.8), Color.purple.opacity(0.8)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            .frame(width: 24, height: 24)
                        
                        Image(systemName: "video.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.white)
                    }
                    
                    Text("Screen Recording Ready")
                        .font(CosmicFonts.semiBold(size: 13.5))
                        .foregroundColor(CosmicTheme.textPrimary)
                }
                
                Spacer()
                
                // Metadata Capsule Badge
                HStack(spacing: 6) {
                    Text(state.lastDurationFormatted)
                        .font(CosmicFonts.mono(size: 11))
                        .bold()
                        .foregroundColor(.white)
                    
                    Text("•")
                        .font(CosmicFonts.regular(size: 10))
                        .foregroundColor(Color.white.opacity(0.4))
                    
                    Text("\(state.tempWidth)×\(state.tempHeight)")
                        .font(CosmicFonts.mono(size: 10.5))
                        .foregroundColor(Color.white.opacity(0.85))
                    
                    Text("•")
                        .font(CosmicFonts.regular(size: 10))
                        .foregroundColor(Color.white.opacity(0.4))
                    
                    Text("\(state.tempFPS)fps")
                        .font(CosmicFonts.mono(size: 10.5))
                        .foregroundColor(Color.white.opacity(0.85))
                    
                    Text("•")
                        .font(CosmicFonts.regular(size: 10))
                        .foregroundColor(Color.white.opacity(0.4))
                    
                    Text(state.lastFileSizeFormatted)
                        .font(CosmicFonts.mono(size: 10.5))
                        .foregroundColor(Color.white.opacity(0.75))
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4.5)
                .background(Color.white.opacity(0.08))
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(Color.white.opacity(0.12), lineWidth: 1)
                )
                
                // Close / Dismiss (Discard)
                Button(action: {
                    controller.discardRecordedVideo()
                }) {
                    Image(systemName: "xmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Color.white.opacity(0.6))
                        .frame(width: 22, height: 22)
                        .background(Color.white.opacity(0.08))
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .help("Discard recording (Esc)")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(hex: 0x1F1F24).opacity(0.95))
            
            Divider()
                .background(Color.white.opacity(0.12))
            
            // MARK: - Video Player Area
            ZStack {
                Color(hex: 0x0E0E12)
                
                if let url = state.tempVideoURL {
                    VideoPlayerPreviewView(url: url)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if let thumb = state.tempThumbnail {
                    Image(nsImage: thumb)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "film")
                            .font(.system(size: 32))
                            .foregroundColor(CosmicTheme.textMuted)
                        Text("No video available")
                            .font(CosmicFonts.regular(size: 12))
                            .foregroundColor(CosmicTheme.textMuted)
                    }
                }
            }
            .frame(height: 310)
            .clipped()
            
            Divider()
                .background(Color.white.opacity(0.12))
            
            // MARK: - Action Buttons Footer
            HStack(spacing: 10) {
                // Discard Button (Esc)
                Button(action: {
                    controller.discardRecordedVideo()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "trash")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Discard")
                            .font(CosmicFonts.medium(size: 12))
                        Text("Esc")
                            .font(CosmicFonts.mono(size: 9))
                            .foregroundColor(Color.white.opacity(0.45))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1.5)
                            .background(Color.white.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .foregroundColor(Color(hex: 0xFF6B6B))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color(hex: 0xFF6B6B).opacity(0.12))
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(Color(hex: 0xFF6B6B).opacity(0.25), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help("Discard recording without saving (Esc)")
                
                Spacer()
                
                // Save to File... Button (⌘S)
                Button(action: {
                    controller.saveRecordedVideoToFile()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.down")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Save to File...")
                            .font(CosmicFonts.medium(size: 12))
                        Text("⌘S")
                            .font(CosmicFonts.mono(size: 9))
                            .foregroundColor(Color.white.opacity(0.55))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1.5)
                            .background(Color.white.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .foregroundColor(Color.white.opacity(0.95))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.white.opacity(0.10))
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 7, style: .continuous)
                            .stroke(Color.white.opacity(0.16), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .help("Save MP4 video to custom location (⌘S)")
                
                // Copy to Clipboard (Primary Blue Button, ⌘C / Return)
                Button(action: {
                    controller.copyRecordedVideoToClipboard()
                }) {
                    HStack(spacing: 5) {
                        Image(systemName: "doc.on.doc.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("Copy to Clipboard")
                            .font(CosmicFonts.semiBold(size: 12))
                        Text("⌘C")
                            .font(CosmicFonts.mono(size: 9))
                            .foregroundColor(Color.white.opacity(0.75))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1.5)
                            .background(Color.white.opacity(0.18))
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(CosmicTheme.accentBlue)
                    .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                    .shadow(color: CosmicTheme.accentBlue.opacity(0.4), radius: 6, x: 0, y: 2)
                }
                .buttonStyle(.plain)
                .help("Save video & copy file to clipboard (⌘C / Return)")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(hex: 0x1A1A1E).opacity(0.96))
        }
        .frame(width: 540, height: 430)
        .background(Color(hex: 0x16161A))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.18), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.55), radius: 24, x: 0, y: 12)
    }
}

// MARK: - Native AppKit AVPlayerView Representable
struct VideoPlayerPreviewView: NSViewRepresentable {
    let url: URL
    
    func makeNSView(context: Context) -> AVPlayerView {
        let playerView = AVPlayerView()
        playerView.controlsStyle = .inline
        playerView.showsFullScreenToggleButton = false
        playerView.videoGravity = .resizeAspect
        
        let asset = AVURLAsset(url: url)
        let playerItem = AVPlayerItem(asset: asset)
        
        // Ensure all audio tracks (system audio and mic) play simultaneously
        Task {
            if let tracks = try? await asset.loadTracks(withMediaType: .audio), tracks.count > 1 {
                let audioMix = AVMutableAudioMix()
                var inputParams: [AVMutableAudioMixInputParameters] = []
                for track in tracks {
                    let params = AVMutableAudioMixInputParameters(track: track)
                    params.setVolume(1.0, at: .zero)
                    inputParams.append(params)
                }
                audioMix.inputParameters = inputParams
                await MainActor.run {
                    playerItem.audioMix = audioMix
                }
            }
        }
        
        let player = AVPlayer(playerItem: playerItem)
        playerView.player = player
        player.play()
        
        // Loop video automatically when it reaches the end
        NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: playerItem,
            queue: .main
        ) { [weak player] _ in
            player?.seek(to: .zero)
            player?.play()
        }
        
        return playerView
    }
    
    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        // No update needed
    }
    
    static func dismantleNSView(_ nsView: AVPlayerView, coordinator: ()) {
        nsView.player?.pause()
        nsView.player = nil
    }
}
