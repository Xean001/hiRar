// Renders the app icon (rounded-rect gradient + 📦) to a 1024px PNG.
// Usage: swift make-icon.swift <output.png>
import AppKit

let size: CGFloat = 1024
let image = NSImage(size: NSSize(width: size, height: size))
image.lockFocus()

let inset: CGFloat = size * 0.09
let rect = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
let path = NSBezierPath(roundedRect: rect, xRadius: size * 0.18, yRadius: size * 0.18)
let gradient = NSGradient(
    starting: NSColor(calibratedRed: 0.30, green: 0.15, blue: 0.65, alpha: 1),
    ending: NSColor(calibratedRed: 0.62, green: 0.30, blue: 0.95, alpha: 1)
)!
gradient.draw(in: path, angle: 90)

let emoji = "📦" as NSString
let font = NSFont.systemFont(ofSize: size * 0.55)
let attrs: [NSAttributedString.Key: Any] = [.font: font]
let textSize = emoji.size(withAttributes: attrs)
emoji.draw(
    at: NSPoint(x: (size - textSize.width) / 2, y: (size - textSize.height) / 2),
    withAttributes: attrs
)

image.unlockFocus()

guard let tiff = image.tiffRepresentation,
      let rep = NSBitmapImageRep(data: tiff),
      let png = rep.representation(using: .png, properties: [:]) else {
    fatalError("no se pudo generar el PNG")
}
try png.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
