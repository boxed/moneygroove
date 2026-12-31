// Composes the App Store images from the raw simulator screenshots in
// tmp/store/raw. Run by generate.sh, from the project root.
// The headlines and the output sizes are at the bottom of this file.
import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let deck = CGColor(srgbRed: 0.086, green: 0.086, blue: 0.094, alpha: 1)
let deckDark = CGColor(srgbRed: 0.047, green: 0.047, blue: 0.055, alpha: 1)
let sleeve = NSColor(srgbRed: 0.949, green: 0.933, blue: 0.902, alpha: 1)
let muted = NSColor(srgbRed: 0.62, green: 0.61, blue: 0.60, alpha: 1)

struct Shot {
    var raw: String
    var out: String
    var headline: String
    var sub: String
}

struct Layout {
    var size: CGSize
    var margin: CGFloat
    var headlineSize: CGFloat
    var subSize: CGFloat
    var deviceWidth: CGFloat
    var cornerRatio: CGFloat   // screen corner radius as a share of the device width
    var bezel: CGFloat
}

func load(_ path: String) -> CGImage {
    let url = URL(fileURLWithPath: path)
    let source = CGImageSourceCreateWithURL(url as CFURL, nil)!
    return CGImageSourceCreateImageAtIndex(source, 0, nil)!
}

func compose(_ shot: Shot, _ l: Layout, deviceWidth: CGFloat? = nil, deviceX: CGFloat? = nil) {
    let w = Int(l.size.width), h = Int(l.size.height)
    let ctx = CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
    )!
    // Work in top-left coordinates
    ctx.translateBy(x: 0, y: l.size.height)
    ctx.scaleBy(x: 1, y: -1)
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: true)

    let gradient = CGGradient(colorsSpace: nil, colors: [deck, deckDark] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: 0, y: l.size.height), options: [])

    // Headline, shrunk until its longest line fits
    let maxWidth = l.size.width - 2 * l.margin
    var size = l.headlineSize
    var headline = NSAttributedString()
    let paragraph = NSMutableParagraphStyle()
    paragraph.lineHeightMultiple = 0.88
    while true {
        headline = NSAttributedString(string: shot.headline, attributes: [
            .font: NSFont.systemFont(ofSize: size, weight: .heavy, width: .compressed),
            .foregroundColor: sleeve,
            .paragraphStyle: paragraph,
        ])
        if headline.size().width <= maxWidth || size < 40 { break }
        size -= 4
    }
    var y = l.margin * 1.25
    headline.draw(at: CGPoint(x: l.margin, y: y))
    y += headline.size().height + l.subSize * 0.45

    let subParagraph = NSMutableParagraphStyle()
    subParagraph.lineHeightMultiple = 1.08
    let sub = NSAttributedString(string: shot.sub, attributes: [
        .font: NSFont.systemFont(ofSize: l.subSize, weight: .regular),
        .foregroundColor: muted,
        .paragraphStyle: subParagraph,
    ])
    let subRect = sub.boundingRect(with: CGSize(width: maxWidth, height: 2000), options: [.usesLineFragmentOrigin])
    sub.draw(with: CGRect(x: l.margin, y: y, width: maxWidth, height: subRect.height), options: [.usesLineFragmentOrigin])
    y += subRect.height + l.margin * 0.9

    // Device, bleeding off the bottom edge
    let image = load(shot.raw)
    let dw = deviceWidth ?? l.deviceWidth
    let dh = dw * CGFloat(image.height) / CGFloat(image.width)
    let dx = deviceX ?? (l.size.width - dw) / 2
    let radius = dw * l.cornerRatio
    let screen = CGRect(x: dx, y: y + l.bezel, width: dw, height: dh)
    let body = screen.insetBy(dx: -l.bezel, dy: -l.bezel)

    ctx.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1))
    ctx.addPath(CGPath(roundedRect: body, cornerWidth: radius + l.bezel, cornerHeight: radius + l.bezel, transform: nil))
    ctx.fillPath()
    ctx.setStrokeColor(CGColor(srgbRed: 0.30, green: 0.30, blue: 0.32, alpha: 1))
    ctx.setLineWidth(max(l.bezel * 0.16, 2))
    ctx.addPath(CGPath(roundedRect: body, cornerWidth: radius + l.bezel, cornerHeight: radius + l.bezel, transform: nil))
    ctx.strokePath()

    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: screen, cornerWidth: radius, cornerHeight: radius, transform: nil))
    ctx.clip()
    ctx.translateBy(x: screen.minX, y: screen.maxY)
    ctx.scaleBy(x: 1, y: -1)
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: dw, height: dh))
    ctx.restoreGState()

    let url = URL(fileURLWithPath: shot.out)
    try! FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, ctx.makeImage()!, nil)
    CGImageDestinationFinalize(destination)
    print("wrote \(shot.out)")
}

let copy: [(String, String, String)] = [
    ("home", "Is your balance\nwhere it should be?", "Your bank shows a number. Money Groove shows what it should be today, right on your Home Screen."),
    ("main", "One number\nfor every day", "What should be left in your account, with bills, payday and savings already counted."),
    ("scrub", "Drag to see\nwhen bills land", "Look ahead to any day before your next payday."),
    ("form", "Set it up once", "Add your income, your bills and what you want to save. Money Groove does the rest."),
]

let iphone = Layout(size: CGSize(width: 1320, height: 2868), margin: 96, headlineSize: 176, subSize: 50, deviceWidth: 1060, cornerRatio: 0.135, bezel: 20)
// iPhone with Dynamic Island (medium display): the iPhone 17 Pro's native 1206x2622
let iphoneMedium = Layout(size: CGSize(width: 1206, height: 2622), margin: 88, headlineSize: 160, subSize: 46, deviceWidth: 968, cornerRatio: 0.135, bezel: 18)
let ipad = Layout(size: CGSize(width: 2064, height: 2752), margin: 140, headlineSize: 200, subSize: 58, deviceWidth: 1700, cornerRatio: 0.026, bezel: 30)

for (i, (name, headline, sub)) in copy.enumerated() {
    compose(Shot(raw: "tmp/store/raw/iphone_\(name).png", out: "tmp/store/iphone-6.9/\(i + 1)-\(name).png", headline: headline, sub: sub), iphone)
    compose(Shot(raw: "tmp/store/raw/iphone_\(name).png", out: "tmp/store/iphone-medium/\(i + 1)-\(name).png", headline: headline, sub: sub), iphoneMedium)
    // On the iPad the widgets sit in a corner of a large Home Screen, so zoom in on them
    if name == "home" {
        compose(Shot(raw: "tmp/store/raw/ipad_\(name).png", out: "tmp/store/ipad-13/\(i + 1)-\(name).png", headline: headline, sub: sub), ipad, deviceWidth: 3600, deviceX: 170)
    }
    else {
        compose(Shot(raw: "tmp/store/raw/ipad_\(name).png", out: "tmp/store/ipad-13/\(i + 1)-\(name).png", headline: headline, sub: sub), ipad)
    }
}
