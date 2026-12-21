// Exports the brand mark's raster master from the vector source of
// truth, `assets/icons/logo.svg`, into `tool/app_icon/logo_2.png` at
// 1024×1024 on transparency — the input `tool/app_icon/generate.dart`
// builds every platform icon from.
//
// The mark declares width/height="1024" so NSImage decodes it natively
// at the master's size — nothing is upscaled — and the bitmap starts
// fully transparent, keeping the disc's corners empty. (ImageIO cannot
// read SVG at all on this system, and QuickLook's thumbnailer —
// qlmanage — flattens transparency onto an opaque white page, so
// neither can stand in for this step.)
//
// Run from the repository root:
//
//     swift tool/app_icon/export_logo.swift \
//         assets/icons/logo.svg tool/app_icon/logo_2.png

import AppKit

/// The raster master's edge — the size every platform icon is
/// downscaled from (the largest, iOS's 1024 marketing icon, at 1:1).
let size = 1024

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

let args = CommandLine.arguments
guard args.count == 3 else {
    fail("usage: export_logo.swift <logo.svg> <logo_2.png>")
}
let sourceURL = URL(fileURLWithPath: args[1])
let outputURL = URL(fileURLWithPath: args[2])

guard let logo = NSImage(contentsOf: sourceURL) else {
    fail("cannot load SVG: \(sourceURL.path)")
}

guard
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )
else {
    fail("cannot create the \(size)×\(size) bitmap")
}
// Point-sized, so the 1024-px bitmap draws the 1024-pt decode at 1:1.
rep.size = NSSize(width: size, height: size)

NSGraphicsContext.saveGraphicsState()
guard
    let context = NSGraphicsContext(bitmapImageRep: rep)
else {
    fail("cannot draw into the bitmap")
}
NSGraphicsContext.current = context
// Aspect-fit the decode into the square canvas: a no-op while the
// mark declares a square 1024 intrinsic size, a guard if a future
// revision changes the viewBox's aspect.
let fit = min(CGFloat(size) / logo.size.width, CGFloat(size) / logo.size.height)
let width = logo.size.width * fit
let height = logo.size.height * fit
logo.draw(
    in: NSRect(
        x: (CGFloat(size) - width) / 2,
        y: (CGFloat(size) - height) / 2,
        width: width,
        height: height
    )
)
NSGraphicsContext.restoreGraphicsState()

guard
    let png = rep.representation(using: .png, properties: [:])
else {
    fail("encoding PNG failed")
}
do {
    try png.write(to: outputURL)
} catch {
    fail("writing PNG failed: \(outputURL.path) — \(error)")
}
print("wrote \(outputURL.path) (\(size)×\(size))")
