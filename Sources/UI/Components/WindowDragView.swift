import SwiftUI
import AppKit

struct WindowDragView: NSViewRepresentable {
    func makeNSView(context: Context) -> DraggingNSView {
        return DraggingNSView()
    }
    
    func updateNSView(_ nsView: DraggingNSView, context: Context) {}
    
    class DraggingNSView: NSView {
        override var mouseDownCanMoveWindow: Bool {
            return true
        }
        
        override func mouseDown(with event: NSEvent) {
            if event.clickCount == 2 {
                window?.zoom(nil)
            } else {
                window?.performDrag(with: event)
            }
        }
    }
}
