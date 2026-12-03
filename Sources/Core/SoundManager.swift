import AppKit
import AudioToolbox

enum SoundManager {
    static func playCopyFeedback() {
        NSSound(named: "Tink")?.play()
    }
}
