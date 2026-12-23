// Draws the App Store icon (1024 px, opaque, full bleed: iOS rounds the corners itself): a sheet of paper with "W-9" and a signature on its line,
// on the teal of llcformation.cc.
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
let teal = CGColor(srgbRed: 0x0E / 255, green: 0x74 / 255, blue: 0x90 / 255, alpha: 1)
let deep = CGColor(srgbRed: 0x0A / 255, green: 0x4F / 255, blue: 0x63 / 255, alpha: 1)
let white = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)
ctx.setFillColor(teal)
ctx.fill(CGRect(x: 0, y: 0, width: size, height: size))

// The sheet, its top right corner turned down.
let sheet = CGRect(x: 212, y: 132, width: 600, height: 760), fold: CGFloat = 150, r: CGFloat = 44
let paper = CGMutablePath()
paper.move(to: CGPoint(x: sheet.minX + r, y: sheet.minY))
paper.addArc(tangent1End: CGPoint(x: sheet.maxX, y: sheet.minY), tangent2End: CGPoint(x: sheet.maxX, y: sheet.maxY), radius: r)
paper.addLine(to: CGPoint(x: sheet.maxX, y: sheet.maxY - fold))
paper.addLine(to: CGPoint(x: sheet.maxX - fold, y: sheet.maxY))
paper.addArc(tangent1End: CGPoint(x: sheet.minX, y: sheet.maxY), tangent2End: CGPoint(x: sheet.minX, y: sheet.minY), radius: r)
paper.addArc(tangent1End: CGPoint(x: sheet.minX, y: sheet.minY), tangent2End: CGPoint(x: sheet.maxX, y: sheet.minY), radius: r)
paper.closeSubpath()
ctx.addPath(paper); ctx.setFillColor(white); ctx.fillPath()
let corner = CGMutablePath()
corner.move(to: CGPoint(x: sheet.maxX - fold, y: sheet.maxY))
corner.addLine(to: CGPoint(x: sheet.maxX - fold, y: sheet.maxY - fold + 30))
corner.addArc(tangent1End: CGPoint(x: sheet.maxX - fold, y: sheet.maxY - fold), tangent2End: CGPoint(x: sheet.maxX, y: sheet.maxY - fold), radius: 30)
corner.addLine(to: CGPoint(x: sheet.maxX, y: sheet.maxY - fold))
corner.closeSubpath()
ctx.addPath(corner); ctx.setFillColor(CGColor(srgbRed: 0xBF / 255, green: 0xDD / 255, blue: 0xE6 / 255, alpha: 1)); ctx.fillPath()

// "W-9", as wide as the sheet allows.
let font = CTFontCreateWithName("HelveticaNeue-CondensedBlack" as CFString, 268, nil)
let line = CTLineCreateWithAttributedString(NSAttributedString(string: "W-9", attributes: [
    NSAttributedString.Key(kCTFontAttributeName as String): font, NSAttributedString.Key(kCTForegroundColorAttributeName as String): deep]))
let box = CTLineGetImageBounds(line, ctx)
ctx.textPosition = CGPoint(x: sheet.midX - box.width / 2 - box.minX, y: 480)
CTLineDraw(line, ctx)

// The line to sign on, and a signature.
ctx.setStrokeColor(CGColor(srgbRed: 0x9A / 255, green: 0xA8 / 255, blue: 0xAE / 255, alpha: 1)); ctx.setLineWidth(12); ctx.setLineCap(.round)
ctx.move(to: CGPoint(x: 292, y: 250)); ctx.addLine(to: CGPoint(x: 732, y: 250)); ctx.strokePath()
ctx.setStrokeColor(teal); ctx.setLineWidth(26); ctx.setLineJoin(.round)
ctx.move(to: CGPoint(x: 316, y: 292))
ctx.addCurve(to: CGPoint(x: 432, y: 300), control1: CGPoint(x: 380, y: 480), control2: CGPoint(x: 440, y: 440))
ctx.addCurve(to: CGPoint(x: 540, y: 316), control1: CGPoint(x: 424, y: 200), control2: CGPoint(x: 500, y: 420))
ctx.addCurve(to: CGPoint(x: 706, y: 356), control1: CGPoint(x: 576, y: 236), control2: CGPoint(x: 610, y: 330))
ctx.strokePath()

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
precondition(CGImageDestinationFinalize(dest), "could not write \(out.path)")
print("wrote \(out.path)")
