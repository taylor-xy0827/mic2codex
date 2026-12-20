import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let destination = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)

func color(_ red: CGFloat, _ green: CGFloat, _ blue: CGFloat, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(red: red, green: green, blue: blue, alpha: alpha)
}

func rounded(_ rect: CGRect, _ radius: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func drawPNG(name: String, width: Int, height: Int, draw: (CGContext) -> Void) {
    let canvas = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                           bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                           bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(canvas)
    let output = destination.appendingPathComponent(name)
    let writer = CGImageDestinationCreateWithURL(output as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(writer, canvas.makeImage()!, nil)
    CGImageDestinationFinalize(writer)
}

func line(_ context: CGContext, points: [CGPoint], color: CGColor, width: CGFloat) {
    context.setStrokeColor(color)
    context.setLineWidth(width)
    context.setLineCap(.round)
    context.setLineJoin(.round)
    context.addLines(between: points)
    context.strokePath()
}

func microphone(_ context: CGContext, ink: CGColor, recording: Bool) {
    // All dimensions are in an 18-point menu-bar coordinate system.
    context.setFillColor(ink)
    context.addPath(rounded(CGRect(x: 6, y: 7, width: 5, height: 9), 2.5))
    if recording {
        context.fillPath()
    } else {
        context.setStrokeColor(ink)
        context.setLineWidth(1.5)
        context.strokePath()
    }
    context.setStrokeColor(ink)
    context.setLineWidth(1.5)
    context.setLineCap(.round)
    context.addArc(center: CGPoint(x: 8.5, y: 8), radius: 4.5, startAngle: .pi, endAngle: 0, clockwise: false)
    context.strokePath()
    line(context, points: [CGPoint(x: 8.5, y: 3.4), CGPoint(x: 8.5, y: 1.5)], color: ink, width: 1.5)
    line(context, points: [CGPoint(x: 6.2, y: 1.5), CGPoint(x: 10.8, y: 1.5)], color: ink, width: 1.5)
    line(context, points: [CGPoint(x: 15, y: 10.8), CGPoint(x: 18.2, y: 8.2), CGPoint(x: 15, y: 5.6)], color: ink, width: 1.7)
}

func appIcon(_ context: CGContext, size: CGFloat) {
    context.scaleBy(x: size / 1024, y: size / 1024)
    let tile = CGRect(x: 80, y: 80, width: 864, height: 864)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -20), blur: 44, color: color(0, 0, 0, 0.32))
    context.setFillColor(color(0.055, 0.14, 0.17))
    context.addPath(rounded(tile, 190))
    context.fillPath()
    context.restoreGState()
    context.saveGState()
    context.addPath(rounded(tile, 190))
    context.clip()
    let colors = [color(0.035, 0.12, 0.20), color(0.035, 0.34, 0.37), color(0.11, 0.54, 0.45)] as CFArray
    let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 0.62, 1])!
    context.drawLinearGradient(gradient, start: CGPoint(x: 130, y: 95), end: CGPoint(x: 930, y: 910), options: [])
    context.restoreGState()
    context.setStrokeColor(color(1, 1, 1, 0.13))
    context.setLineWidth(4)
    context.addPath(rounded(tile.insetBy(dx: 3, dy: 3), 187))
    context.strokePath()

    // The mark combines a microphone and a terminal-style prompt chevron.
    context.saveGState()
    context.translateBy(x: 222, y: 232)
    context.scaleBy(x: 30, y: 30)
    microphone(context, ink: color(0.95, 0.99, 0.98), recording: true)
    context.restoreGState()
    context.setFillColor(color(0.43, 0.98, 0.72))
    context.fillEllipse(in: CGRect(x: 748, y: 732, width: 78, height: 78))
}

for size in [16, 32, 64, 128, 256, 512, 1024] {
    drawPNG(name: "icon-\(size).png", width: size, height: size) {
        appIcon($0, size: CGFloat(size))
    }
}

for (name, recording) in [("MenuIcon", false), ("MenuIconRecording", true)] {
    drawPNG(name: "\(name).png", width: 44, height: 36) { context in
        context.scaleBy(x: 2, y: 2)
        microphone(context, ink: color(0, 0, 0), recording: recording)
    }
}
