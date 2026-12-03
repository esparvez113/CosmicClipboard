import Foundation
import Vision
import AppKit

struct VisionAnalysisResult {
    var text: String
    var qrCodes: [String]
    var wordCount: Int {
        text.split(whereSeparator: \.isWhitespace).count
    }
}

enum VisionService {
    static func analyze(image: NSImage, completion: @escaping (VisionAnalysisResult) -> Void) {
        var rect = NSRect(origin: .zero, size: image.size)
        let maybeCgImage: CGImage? = {
            if let cg = image.cgImage(forProposedRect: &rect, context: nil, hints: nil) {
                return cg
            }
            if let tiff = image.tiffRepresentation,
               let rep = NSBitmapImageRep(data: tiff),
               let cg = rep.cgImage {
                return cg
            }
            return nil
        }()
        
        guard let cgImage = maybeCgImage else {
            completion(VisionAnalysisResult(text: "", qrCodes: []))
            return
        }
        
        DispatchQueue.global(qos: .userInitiated).async {
            var recognizedStrings: [String] = []
            var detectedUrls: [String] = []
            
            // 1. Text Recognition Request
            let textRequest = VNRecognizeTextRequest { request, _ in
                guard let results = request.results as? [VNRecognizedTextObservation] else { return }
                for observation in results {
                    if let candidate = observation.topCandidates(1).first {
                        let trimmed = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty {
                            recognizedStrings.append(trimmed)
                        }
                    }
                }
            }
            textRequest.recognitionLevel = .accurate
            textRequest.usesLanguageCorrection = true
            
            // 2. Barcode & QR Code Request
            let barcodeRequest = VNDetectBarcodesRequest { request, _ in
                guard let results = request.results as? [VNBarcodeObservation] else { return }
                for observation in results {
                    if let payload = observation.payloadStringValue {
                        let trimmed = payload.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty && !detectedUrls.contains(trimmed) {
                            detectedUrls.append(trimmed)
                        }
                    }
                }
            }
            
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            try? handler.perform([textRequest, barcodeRequest])
            
            let fullText = recognizedStrings.joined(separator: "\n")
            let result = VisionAnalysisResult(text: fullText, qrCodes: detectedUrls)
            
            DispatchQueue.main.async {
                completion(result)
            }
        }
    }
}
