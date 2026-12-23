// App Store screenshots with a headline: each raw simulator capture (1320 x 2868) set on the brand teal with a headline
// above it, the store's 6.9" size. Usage: frame-screenshots <raw dir> <out dir> [<store/picture-words.json> <language>]
// Captions by file-name prefix; brand: white words on the brand teal.
import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

let english: [String: String] = [
    "01": "A signed W-9\nin two minutes",
    "02": "The IRS's own forms,\nin plain words",
    "03": "Say who is paid.\nIt picks the right box",
    "04": "Sign with\nyour finger",
    "05": "A 1099-NEC for\nevery freelancer",
    "06": "Send it again\nany time",
    "07": "Apply for an EIN\nfrom abroad",
    "10": "Paid by a US client?\nYour W-8BEN as a PDF",
    "11": "Plain questions,\nthe right line",
]
/// The headlines of one language; a form's name (W-8BEN) never breaks at its hyphen.
let captions: [String: String] = CommandLine.arguments.count < 5 ? english : try {
    let all = try JSONDecoder().decode([String: [String: String]].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[3])))
    return all[CommandLine.arguments[4]]!.mapValues { $0.replacingOccurrences(of: "W-", with: "W\u{2011}").replacingOccurrences(of: "1099-", with: "1099\u{2011}") }
}()
let W = 1320, H = 2868
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let paper = CGColor(srgbRed: 0x0E / 255, green: 0x74 / 255, blue: 0x90 / 255, alpha: 1)
let ink = CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1)

func load(_ url: URL) -> CGImage? {
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
    return CGImageSourceCreateImageAtIndex(src, 0, nil)
}

let inDir = URL(fileURLWithPath: CommandLine.arguments[1])
let outDir = URL(fileURLWithPath: CommandLine.arguments[2])
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)
let files = try FileManager.default.contentsOfDirectory(atPath: inDir.path).filter { $0.hasSuffix(".png") }.sorted()
for name in files {
    guard let caption = captions[String(name.prefix(2))], let shot = load(inDir.appendingPathComponent(name)) else { continue }
    let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.setFillColor(paper)
    ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))

    // Headline: centred, two lines, in the system's bold face.
    let para: CTParagraphStyle = {
        var align = CTTextAlignment.center
        var spacing: CGFloat = 1.05
        let settings = [
            CTParagraphStyleSetting(spec: .alignment, valueSize: MemoryLayout<CTTextAlignment>.size, value: &align),
            CTParagraphStyleSetting(spec: .lineHeightMultiple, valueSize: MemoryLayout<CGFloat>.size, value: &spacing),
        ]
        return CTParagraphStyleCreate(settings, settings.count)
    }()
    func headline(_ size: CGFloat) -> CTFramesetter {
        CTFramesetterCreateWithAttributedString(NSAttributedString(string: caption, attributes: [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateUIFontForLanguage(.emphasizedSystem, size, nil)!,
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): ink,
            NSAttributedString.Key(kCTParagraphStyleAttributeName as String): para,
        ]))
    }
    var size: CGFloat = 104
    var setter = headline(size)
    while size > 60, CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(location: 0, length: 0), nil, CGSize(width: CGFloat(W) - 160, height: 4000), nil).height > 400 { size -= 4; setter = headline(size) }
    // The narrowest box that keeps the same number of lines, so no word is left alone on the last one.
    func lines(_ width: CGFloat) -> Int {
        let tall = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 4000), transform: nil), nil)
        return CFArrayGetCount(CTFrameGetLines(tall))
    }
    var width = CGFloat(W) - 160
    let count = lines(width)
    while width > 400, lines(width - 20) == count { width -= 20 }
    let textBox = CGRect(x: (CGFloat(W) - width) / 2, y: CGFloat(H) - 540, width: width, height: 420)
    let frame = CTFramesetterCreateFrame(setter, CFRange(location: 0, length: 0), CGPath(rect: textBox, transform: nil), nil)
    CTFrameDraw(frame, ctx)

    // The app screen below, scaled, with rounded corners and a soft shadow.
    let scale: CGFloat = 0.80
    let sw = CGFloat(shot.width) * scale * CGFloat(W) / CGFloat(shot.width) / 1.0
    let sh = CGFloat(shot.height) * sw / CGFloat(shot.width)
    let rect = CGRect(x: (CGFloat(W) - sw) / 2, y: CGFloat(H) - 600 - sh, width: sw, height: sh)
    let radius: CGFloat = 80
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 60, color: CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 0.28))
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.setFillColor(CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()
    ctx.draw(shot, in: rect)
    ctx.restoreGState()

    let out = outDir.appendingPathComponent(name)
    let dest = CGImageDestinationCreateWithURL(out as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, ctx.makeImage()!, nil)
    precondition(CGImageDestinationFinalize(dest))
    print("framed \(name)")
}
