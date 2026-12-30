import Foundation
import ImageIO

// Standalone Simulator integration check. Pass real portrait and landscape DNG files.
@main
struct VerifyRAWRendering {
    static func dimensions(_ data: Data) -> (Int, Int) {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(source) as String? == "public.jpeg",
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            fatalError("Failed to decode JPEG")
        }
        return (image.width, image.height)
    }

    static func main() throws {
        precondition(CommandLine.arguments.count > 1)
        for file in CommandLine.arguments.dropFirst() {
            try autoreleasepool {
                let url = URL(fileURLWithPath: file)
                let inspection = try RAWImageRenderer.inspect(url: url)
                let version = inspection.decoderVersion
                var settings = inspection.defaultAdjustments
                settings.exposure += 0.5
                let preview = try RAWImageRenderer.renderPreview(
                    url: url, adjustments: settings, decoderVersion: version
                )
                precondition(dimensions(preview) == dimensions(inspection.previewJPEG))
                precondition(preview != inspection.previewJPEG, "Exposure adjustment had no effect")
                let export = try RAWImageRenderer.renderExport(
                    url: url, adjustments: settings, decoderVersion: version
                )
                precondition(dimensions(export) == (inspection.pixelWidth, inspection.pixelHeight))
                let legacy = try RAWImageRenderer.renderPreview(
                    url: url, adjustments: settings, decoderVersion: nil
                )
                precondition(dimensions(legacy) == dimensions(preview))
                print(url.lastPathComponent, "decoder", version, "preview", dimensions(preview),
                      "adjusted export", dimensions(export), "legacy reopen OK")
            }
        }
    }
}
