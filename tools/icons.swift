// Run from the repository root with "swift tools/icons.swift".
import AppKit

let files = FileManager.default
let icons = URL(fileURLWithPath: "extension/icons", isDirectory: true)
let appIcon = URL(fileURLWithPath: "native/Tube2015.icns")
for directory in [icons, appIcon.deletingLastPathComponent()] {
    try files.createDirectory(at: directory, withIntermediateDirectories: true)
}

let sRGB = CGColorSpace(name: CGColorSpace.sRGB)!
func color(_ rgb: Int, _ alpha: CGFloat = 1) -> CGColor {
    let components = [16, 8, 0].map { CGFloat((rgb >> $0) & 255) / 255 }
    return CGColor(colorSpace: sRGB, components: components + [alpha])!
}

// A curved TV panel, slightly fuller at the centre than at the sides.
func panel(_ p: CGMutablePath) {
    p.move(to: CGPoint(x: 512, y: 280))
    p.addCurve(to: CGPoint(x: 826, y: 352), control1: CGPoint(x: 774, y: 280), control2: CGPoint(x: 805, y: 285))
    p.addCurve(to: CGPoint(x: 826, y: 672), control1: CGPoint(x: 846, y: 414), control2: CGPoint(x: 846, y: 610))
    p.addCurve(to: CGPoint(x: 512, y: 744), control1: CGPoint(x: 805, y: 739), control2: CGPoint(x: 774, y: 744))
    p.addCurve(to: CGPoint(x: 198, y: 672), control1: CGPoint(x: 250, y: 744), control2: CGPoint(x: 219, y: 739))
    p.addCurve(to: CGPoint(x: 198, y: 352), control1: CGPoint(x: 178, y: 610), control2: CGPoint(x: 178, y: 414))
    p.addCurve(to: CGPoint(x: 512, y: 280), control1: CGPoint(x: 219, y: 285), control2: CGPoint(x: 250, y: 280))
    p.closeSubpath()
}

func rewind(_ p: CGMutablePath, width: CGFloat, height: CGFloat, gap: CGFloat, radius: CGFloat) {
    for end in [512 - gap / 2, 512 + gap / 2 + width] {
        let tip = CGPoint(x: end - width, y: 512)
        let top = CGPoint(x: end, y: 512 + height / 2)
        let bottom = CGPoint(x: end, y: 512 - height / 2)
        let start = CGPoint(x: end, y: 512)
        p.move(to: start)
        p.addArc(tangent1End: top, tangent2End: tip, radius: radius)
        p.addArc(tangent1End: tip, tangent2End: bottom, radius: radius)
        p.addArc(tangent1End: bottom, tangent2End: start, radius: radius)
        p.closeSubpath()
    }
}

func render(_ side: Int, toolbar: Bool = false) -> Data {
    let c = CGContext(data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                      space: sRGB, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let scale = CGFloat(side) / 1024
    c.scaleBy(x: scale, y: scale)
    func plate(_ path: CGPath, bottom: CGFloat, top: CGFloat, colors: [Int], shadow: CGFloat) {
        c.saveGState()
        c.setShadow(offset: CGSize(width: 0, height: -shadow * scale), blur: shadow * 1.7 * scale,
                    color: color(0x141423, 0.29))
        c.setFillColor(color(colors.first!))
        c.addPath(path)
        c.fillPath()
        c.restoreGState()
        c.saveGState()
        c.addPath(path)
        c.clip()
        let gradient = CGGradient(colorsSpace: sRGB, colors: colors.map { color($0) } as CFArray, locations: nil)!
        c.drawLinearGradient(gradient, start: CGPoint(x: 512, y: bottom), end: CGPoint(x: 512, y: top), options: [])
        c.restoreGState()
        c.setStrokeColor(color(0, 0.12))
        c.setLineWidth(2)
        c.addPath(path)
        c.strokePath()
    }
    if toolbar {
        // The arrows are holes. Safari supplies the foreground colour in each appearance.
        let mask = CGMutablePath()
        mask.addRoundedRect(in: CGRect(x: 0, y: 128, width: 1024, height: 768), cornerWidth: 172, cornerHeight: 172)
        rewind(mask, width: 320, height: 492, gap: 20, radius: 14)
        c.addPath(mask)
        c.setFillColor(color(0))
        c.fillPath(using: .evenOdd)
    } else {
        let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                          cornerWidth: 184, cornerHeight: 184, transform: nil)
        plate(tile, bottom: 100, top: 924, colors: [0xe0e3e9, 0xf7f8fa, 0xffffff], shadow: 14)
        let screen = CGMutablePath()
        panel(screen)
        plate(screen, bottom: 280, top: 744, colors: [0xb60c17, 0xd81920, 0xf63234], shadow: 9)
        let mark = CGMutablePath()
        rewind(mark, width: 189, height: 270, gap: 11, radius: 13)
        plate(mark, bottom: 377, top: 647, colors: [0xfff8f8, 0xffffff], shadow: 5)
    }
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}

for side in [16, 32, 48, 64] {
    try render(side, toolbar: true).write(to: icons.appendingPathComponent("toolbar-\(side).png"))
}
for side in [48, 96, 128, 256, 512] {
    try render(side).write(to: icons.appendingPathComponent("icon-\(side).png"))
}
// ICNS records consist of a four-byte type, big-endian total length, and payload.
// Encode directly so the generator also works on Macs without iconutil services.
func record(_ type: String, _ payload: Data) -> Data {
    let length = UInt32(payload.count + 8).bigEndian
    return Data(type.utf8) + withUnsafeBytes(of: length) { Data($0) } + payload
}
var contents = Data()
for (type, side) in [
    ("icp4", 16), ("icp5", 32), ("ic07", 128), ("ic08", 256), ("ic09", 512),
    ("ic11", 32), ("ic12", 64), ("ic13", 256), ("ic14", 512), ("ic10", 1024)
] {
    contents.append(record(type, render(side)))
}
try record("icns", contents).write(to: appIcon, options: .atomic)
