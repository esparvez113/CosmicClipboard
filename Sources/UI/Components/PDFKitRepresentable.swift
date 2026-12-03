import SwiftUI
import AppKit
import PDFKit

// MARK: - Custom Keyboard & Context-Aware PDFView
class CosmicPDFView: PDFView {
    var onTextCopied: ((String) -> Void)?
    var onSelectionChanged: ((String) -> Void)?
    
    override init(frame: NSRect) {
        super.init(frame: frame)
        setup()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }
    
    private func setup() {
        self.autoScales = true
        self.displayMode = .singlePageContinuous
        self.displayDirection = .vertical
        self.displaysPageBreaks = true
        self.backgroundColor = NSColor.clear
        
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(pdfSelectionChanged(_:)),
            name: .PDFViewSelectionChanged,
            object: self
        )
    }
    
    deinit {
        NotificationCenter.default.removeObserver(self)
    }
    
    override var acceptsFirstResponder: Bool {
        return true
    }
    
    override func becomeFirstResponder() -> Bool {
        return true
    }
    
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        super.mouseDown(with: event)
    }
    
    @objc private func pdfSelectionChanged(_ notification: Notification) {
        let str = currentSelection?.string?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        onSelectionChanged?(str)
    }
    
    // Intercept standard macOS keyboard shortcuts (Cmd+C, Cmd+A)
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        if event.modifierFlags.contains(.command) {
            let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
            if key == "c" {
                copyCurrentSelection()
                return true
            } else if key == "a" {
                selectAll(nil)
                return true
            }
        }
        return super.performKeyEquivalent(with: event)
    }
    
    override func keyDown(with event: NSEvent) {
        if event.modifierFlags.contains(.command) {
            let key = event.charactersIgnoringModifiers?.lowercased() ?? ""
            if key == "c" {
                copyCurrentSelection()
                return
            } else if key == "a" {
                selectAll(nil)
                return
            }
        }
        super.keyDown(with: event)
    }
    
    @objc override func copy(_ sender: Any?) {
        copyCurrentSelection()
    }
    
    @objc func copyCurrentSelection() {
        if let sel = currentSelection, let str = sel.string, !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let textToCopy = str.trimmingCharacters(in: .whitespacesAndNewlines)
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(textToCopy, forType: .string)
            SoundManager.playCopyFeedback()
            onTextCopied?(textToCopy)
        } else {
            // If no text is explicitly highlighted, copy the entire document text
            copyAllDocumentText()
        }
    }
    
    @objc func copyAllDocumentText() {
        guard let doc = document else { return }
        var parts: [String] = []
        for i in 0..<doc.pageCount {
            if let page = doc.page(at: i), let s = page.string {
                let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty {
                    parts.append(trimmed)
                }
            }
        }
        let fullText = parts.joined(separator: "\n\n")
        if !fullText.isEmpty {
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.setString(fullText, forType: .string)
            SoundManager.playCopyFeedback()
            onTextCopied?(fullText)
        }
    }
    
    @objc func selectAllAction() {
        selectAll(nil)
    }
    
    @objc func zoomInAction() {
        zoomIn(nil)
    }
    
    @objc func zoomOutAction() {
        zoomOut(nil)
    }
    
    @objc func resetZoomAction() {
        scaleFactor = 1.0
        autoScales = true
    }
    
    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        
        if let sel = currentSelection, let str = sel.string, !str.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let preview = str.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24).replacingOccurrences(of: "\n", with: " ")
            let count = str.count
            let copySel = NSMenuItem(
                title: "Copy \"\(preview)...\" (\(count) chars)",
                action: #selector(copyCurrentSelection),
                keyEquivalent: "c"
            )
            copySel.target = self
            menu.addItem(copySel)
            menu.addItem(NSMenuItem.separator())
        }
        
        let copyAll = NSMenuItem(
            title: "Copy Entire Document Text",
            action: #selector(copyAllDocumentText),
            keyEquivalent: ""
        )
        copyAll.target = self
        menu.addItem(copyAll)
        
        let selectAllItem = NSMenuItem(
            title: "Select All Text",
            action: #selector(selectAllAction),
            keyEquivalent: "a"
        )
        selectAllItem.target = self
        menu.addItem(selectAllItem)
        
        menu.addItem(NSMenuItem.separator())
        
        let zoomInItem = NSMenuItem(
            title: "Zoom In (+)",
            action: #selector(zoomInAction),
            keyEquivalent: "="
        )
        zoomInItem.target = self
        menu.addItem(zoomInItem)
        
        let zoomOutItem = NSMenuItem(
            title: "Zoom Out (-)",
            action: #selector(zoomOutAction),
            keyEquivalent: "-"
        )
        zoomOutItem.target = self
        menu.addItem(zoomOutItem)
        
        let resetItem = NSMenuItem(
            title: "Reset Zoom (Fit to Width)",
            action: #selector(resetZoomAction),
            keyEquivalent: "0"
        )
        resetItem.target = self
        menu.addItem(resetItem)
        
        return menu
    }
}

// MARK: - SwiftUI Representable Wrapper
struct PDFKitRepresentable: NSViewRepresentable {
    let url: URL
    var onTextCopied: ((String) -> Void)? = nil
    var onSelectionChanged: ((String) -> Void)? = nil
    
    func makeNSView(context: Context) -> CosmicPDFView {
        let pdfView = CosmicPDFView()
        pdfView.document = PDFDocument(url: url)
        pdfView.onTextCopied = onTextCopied
        pdfView.onSelectionChanged = onSelectionChanged
        return pdfView
    }
    
    func updateNSView(_ pdfView: CosmicPDFView, context: Context) {
        if pdfView.document?.documentURL != url {
            pdfView.document = PDFDocument(url: url)
            pdfView.autoScales = true
        }
        pdfView.onTextCopied = onTextCopied
        pdfView.onSelectionChanged = onSelectionChanged
    }
}

// MARK: - Enhanced Interactive PDF Viewer Container
struct CosmicPDFViewer: View {
    let url: URL
    let fullText: String
    @EnvironmentObject var store: ClipboardStore
    
    var body: some View {
        ZStack(alignment: .bottom) {
            PDFKitRepresentable(
                url: url,
                onTextCopied: { copiedText in
                    store.showToast("Copied \(copiedText.count) characters")
                },
                onSelectionChanged: { sel in
                    store.pdfSelectedText = sel
                }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            
            // Floating interactive copy bar whenever text is selected in the PDF
            if !store.pdfSelectedText.isEmpty {
                Button(action: {
                    let pb = NSPasteboard.general
                    pb.clearContents()
                    pb.setString(store.pdfSelectedText, forType: .string)
                    SoundManager.playCopyFeedback()
                    store.pdfCopiedRecently = true
                    store.showToast("Copied \(store.pdfSelectedText.count) characters")
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                        store.pdfCopiedRecently = false
                    }
                }) {
                    HStack(spacing: 7) {
                        Image(systemName: store.pdfCopiedRecently ? "checkmark.circle.fill" : "doc.on.doc.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text(store.pdfCopiedRecently ? "Copied to Clipboard!" : "Copy Selected Text (\(store.pdfSelectedText.count) chars)")
                            .font(CosmicFonts.medium(size: 11))
                    }
                    .foregroundColor(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .background(
                        Capsule()
                            .fill(store.pdfCopiedRecently ? CosmicTheme.successGreen : CosmicTheme.accentBlue)
                            .shadow(color: Color.black.opacity(0.45), radius: 8, x: 0, y: 3)
                    )
                }
                .buttonStyle(.plain)
                .padding(.bottom, 12)
                .transition(.asymmetric(
                    insertion: .scale(scale: 0.9).combined(with: .opacity).combined(with: .move(edge: .bottom)),
                    removal: .scale(scale: 0.95).combined(with: .opacity)
                ))
            }
        }
    }
}
