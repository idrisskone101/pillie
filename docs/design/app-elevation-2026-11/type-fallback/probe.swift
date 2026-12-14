import Foundation
import CoreText
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers
#if canImport(UIKit)
import UIKit
#endif

// usage: probe <AlloVariable.ttf> report | render <jobs.json> <outDir>
let args = CommandLine.arguments
let alloURL = URL(fileURLWithPath: args[1]) as CFURL
var regErr: Unmanaged<CFError>?
CTFontManagerRegisterFontsForURL(alloURL, .process, &regErr)
let alloDesc = (CTFontManagerCreateFontDescriptorsFromURL(alloURL) as! [CTFontDescriptor])[0]
let wghtAxis = 0x77676874 as NSNumber, opszAxis = 0x6F70737A as NSNumber

func allo(_ size: CGFloat, _ wght: CGFloat) -> CTFont {
    var d = CTFontDescriptorCreateCopyWithVariation(alloDesc, wghtAxis, wght)
    d = CTFontDescriptorCreateCopyWithVariation(d, opszAxis, min(max(size, 9), 32))
    return CTFontCreateWithFontDescriptor(d, size, nil)
}
// Allo wght -> system weight trait
func sysWeight(_ w: CGFloat) -> CGFloat {
    switch w { case ..<350: return -0.4; case ..<450: return 0; case ..<550: return 0.23
    case ..<650: return 0.3; case ..<750: return 0.4; case ..<850: return 0.56; default: return 0.62 }
}
func system(_ size: CGFloat, weightTrait: CGFloat, rounded: Bool) -> CTFont {
    let ui = UIFont.systemFont(ofSize: size, weight: UIFont.Weight(rawValue: weightTrait))
    if rounded, let d = ui.fontDescriptor.withDesign(.rounded) {
        return UIFont(descriptor: d, size: size) as CTFont
    }
    return ui as CTFont
}
func withCascade(_ base: CTFont, _ list: [CTFontDescriptor]) -> CTFont {
    let d = CTFontDescriptorCreateCopyWithAttributes(CTFontCopyFontDescriptor(base), [kCTFontCascadeListAttribute: list] as CFDictionary)
    return CTFontCreateWithFontDescriptor(d, CTFontGetSize(base), nil)
}
/// mode: today | system | rounded | sysonly | roundedonly
func font(mode: String, size: CGFloat, wght: CGFloat, lang: String, sysTrait: CGFloat? = nil) -> CTFont {
    let a = allo(size, wght)
    let t = sysTrait ?? sysWeight(wght)
    switch mode {
    case "today":
        let code = String(lang.prefix(2))
        if ["ja", "ko", "zh"].contains(code) {
            let list = CTFontCopyDefaultCascadeListForLanguages(a, [lang] as CFArray) as? [CTFontDescriptor] ?? []
            return withCascade(a, list)
        }
        return a
    case "system", "rounded":
        let s = system(size, weightTrait: t, rounded: mode == "rounded")
        let rest = CTFontCopyDefaultCascadeListForLanguages(s, [lang] as CFArray) as? [CTFontDescriptor] ?? []
        return withCascade(a, [CTFontCopyFontDescriptor(s)] + rest)
    case "sysonly", "roundedonly":
        let s = system(size, weightTrait: t, rounded: mode == "roundedonly")
        let rest = CTFontCopyDefaultCascadeListForLanguages(s, [lang] as CFArray) as? [CTFontDescriptor] ?? []
        return withCascade(s, rest)
    default: return a
    }
}
func line(_ text: String, _ f: CTFont, lang: String, color: CGColor, tracking: CGFloat = 0) -> CTLine {
    var attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): f,
        NSAttributedString.Key(kCTLanguageAttributeName as String): lang,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color]
    if tracking != 0 { attrs[NSAttributedString.Key(kCTKernAttributeName as String)] = tracking }
    return CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
}
func runFonts(_ l: CTLine) -> [String] {
    var names: [String] = []
    for run in (CTLineGetGlyphRuns(l) as! [CTRun]) {
        let f = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName as String] as! CTFont
        let n = CTFontCopyPostScriptName(f) as String
        if !names.contains(n) { names.append(n) }
    }
    return names
}
func hex(_ s: String) -> CGColor {
    var v: UInt64 = 0; Scanner(string: s.replacingOccurrences(of: "#", with: "")).scanHexInt64(&v)
    return CGColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
}
func writePNG(_ img: CGImage, _ path: String) {
    let dest = CGImageDestinationCreateWithURL(URL(fileURLWithPath: path) as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(dest, img, nil); CGImageDestinationFinalize(dest)
}
func render(_ l: CTLine, scale: CGFloat = 3, pad: CGFloat = 2, lineHeight: CGFloat? = nil) -> (CGImage, CGFloat, CGFloat) {
    var asc: CGFloat = 0, desc: CGFloat = 0, lead: CGFloat = 0
    let w = CGFloat(CTLineGetTypographicBounds(l, &asc, &desc, &lead))
    let h = lineHeight ?? ceil(asc + desc)
    let W = ceil(w) + pad * 2, H = ceil(h) + pad * 2
    let ctx = CGContext(data: nil, width: Int(W * scale), height: Int(H * scale), bitsPerComponent: 8, bytesPerRow: 0,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.scaleBy(x: scale, y: scale)
    let baseline = pad + (h - (asc + desc)) / 2 + desc
    ctx.textPosition = CGPoint(x: pad, y: baseline)
    CTLineDraw(l, ctx)
    return (ctx.makeImage()!, W, H)
}
// stem width of a vertical-stem glyph, in 1/1000 em
func stem(_ f: CTFont, _ ch: String) -> Int {
    let size: CGFloat = 400
    let big = CTFontCreateCopyWithAttributes(f, size, nil, nil)
    let l = line(ch, big, lang: "en", color: CGColor(gray: 0, alpha: 1))
    let (img, _, _) = render(l, scale: 1, pad: 10)
    let w = img.width, h = img.height
    let data = img.dataProvider!.data! as Data
    let bpr = img.bytesPerRow
    var best: [Int: Int] = [:]
    for yFrac in [0.35, 0.45, 0.55] {
        let y = Int(Double(h) * yFrac); var count = 0
        for x in 0..<w where data[y * bpr + x * 4 + 3] > 127 { count += 1 }
        best[count, default: 0] += 1
    }
    let px = best.max { $0.value < $1.value }!.key
    return Int((CGFloat(px) / size * 1000).rounded())
}

if args[2] == "report" {
    print("== runtime ==", ProcessInfo.processInfo.operatingSystemVersionString)
    print("\n== metrics (per 1000 em): ascent descent capHeight xHeight ==")
    func m(_ n: String, _ f: CTFont) {
        let s = CTFontGetSize(f)
        print(n.padding(toLength: 26, withPad: " ", startingAt: 0),
              Int(CTFontGetAscent(f) / s * 1000), Int(CTFontGetDescent(f) / s * 1000), Int(CTFontGetCapHeight(f) / s * 1000), Int(CTFontGetXHeight(f) / s * 1000))
    }
    m("Allo 400 @17", allo(17, 400)); m("Allo 800 @42", allo(42, 800))
    m("SF @17", system(17, weightTrait: 0, rounded: false)); m("SF Rounded @17", system(17, weightTrait: 0, rounded: true))
    print("\n== stem of 'l' (per 1000 em), Allo @ opsz 17 and 32 ==")
    for w in [400, 500, 600, 700, 800, 900] as [CGFloat] {
        print("Allo \(Int(w)):", stem(allo(17, w), "l"), "/", stem(allo(32, w), "l"))
    }
    for (n, t) in [("regular", 0.0), ("medium", 0.23), ("semibold", 0.3), ("bold", 0.4), ("heavy", 0.56), ("black", 0.62)] as [(String, CGFloat)] {
        let r = system(17, weightTrait: t, rounded: true), s = system(17, weightTrait: t, rounded: false)
        print("SF Rounded \(n):", stem(r, "l"), " SF \(n):", stem(s, "l"), " ->", CTFontCopyPostScriptName(r))
    }
    let samples: [(String, String)] = [
      ("ru", "Сегодня"), ("uk", "Сьогодні"), ("el", "Σήμερα"), ("ar", "اليوم"), ("ur", "آج کی گولی"), ("th", "วันนี้"),
      ("hi", "आज"), ("mr", "आज"), ("bn", "আজ"), ("gu", "આજે"), ("pa", "ਅੱਜ"), ("or", "ଆଜି"), ("ta", "இன்று"), ("te", "ఈరోజు"),
      ("kn", "ಇಂದು"), ("ml", "ഇന്ന്"), ("ja", "今日"), ("ko", "오늘"), ("zh-Hans", "今天"), ("zh-Hant", "今天")]
    print("\n== who draws each script, by mode and Allo weight ==")
    for (lang, text) in samples {
        for mode in ["today", "system", "rounded"] {
            var out: [String] = []
            for w in [400, 600, 700, 800] as [CGFloat] {
                let l = line(text, font(mode: mode, size: 17, wght: w, lang: lang), lang: lang, color: CGColor(gray: 0, alpha: 1))
                out.append("\(Int(w)):" + runFonts(l).joined(separator: "+"))
            }
            print(lang.padding(toLength: 8, withPad: " ", startingAt: 0), mode.padding(toLength: 8, withPad: " ", startingAt: 0), out.joined(separator: "  "))
        }
    }
    print("\n== faces installed per family ==")
    for fam in ["Helvetica", "Helvetica Neue", "Geeza Pro", "Kohinoor Devanagari", "Kohinoor Bangla", "Kohinoor Gujarati", "Kohinoor Telugu",
                "Tamil Sangam MN", "Kannada Sangam MN", "Noto Sans Kannada", "Malayalam Sangam MN", "Mukta Mahee", "Gurmukhi MN", "Noto Sans Oriya",
                "Thonburi", "Hiragino Sans", "Hiragino Maru Gothic ProN", "PingFang SC", "PingFang TC", "Apple SD Gothic Neo", "Noto Nastaliq Urdu"] {
        let d = CTFontDescriptorCreateWithAttributes([kCTFontFamilyNameAttribute: fam] as CFDictionary)
        let all = (CTFontDescriptorCreateMatchingFontDescriptors(d, nil) as? [CTFontDescriptor] ?? [])
            .compactMap { CTFontDescriptorCopyAttribute($0, kCTFontNameAttribute) as? String }
        print(fam.padding(toLength: 26, withPad: " ", startingAt: 0), all.isEmpty ? "NOT INSTALLED" : all.sorted().joined(separator: ", "))
    }
    print("\n== locale number/time formatting ==")
    var comps = DateComponents(); comps.year = 2026; comps.month = 11; comps.day = 17; comps.hour = 8; comps.minute = 0
    let date = Calendar(identifier: .gregorian).date(from: comps)!
    for lang in samples.map({ $0.0 }) {
        let loc = Locale(identifier: lang)
        let tf = DateFormatter(); tf.locale = loc; tf.timeStyle = .short; tf.dateStyle = .none
        let df = DateFormatter(); df.locale = loc; df.setLocalizedDateFormatFromTemplate("EEEEMMMMd")
        let nf = NumberFormatter(); nf.locale = loc
        print(lang.padding(toLength: 8, withPad: " ", startingAt: 0), tf.string(from: date), "|", df.string(from: date), "|", nf.string(from: 17)!, "| numbering:", loc.numberingSystem.identifier)
    }
} else if args[2] == "render" {
    struct Span: Codable { var text: String; var wght: CGFloat?; var color: String? }
    struct Job: Codable { var id: String; var text: String?; var spans: [Span]?; var lang: String; var size: CGFloat; var wght: CGFloat; var mode: String
        var color: String?; var tracking: CGFloat?; var sysTrait: CGFloat?; var lineHeight: CGFloat?; var maxWidth: CGFloat?; var align: String? }
    struct Out: Codable { var id: String; var w: CGFloat; var h: CGFloat; var lines: Int; var fonts: [String] }
    func rgba(_ s: String) -> CGColor {
        var v: UInt64 = 0; let h = s.replacingOccurrences(of: "#", with: ""); Scanner(string: h).scanHexInt64(&v)
        if h.count == 8 { return CGColor(srgbRed: CGFloat((v >> 24) & 255) / 255, green: CGFloat((v >> 16) & 255) / 255, blue: CGFloat((v >> 8) & 255) / 255, alpha: CGFloat(v & 255) / 255) }
        return CGColor(srgbRed: CGFloat((v >> 16) & 255) / 255, green: CGFloat((v >> 8) & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: 1)
    }
    let jobs = try! JSONDecoder().decode([Job].self, from: Data(contentsOf: URL(fileURLWithPath: args[3])))
    let outDir = args[4]
    var outs: [Out] = []
    let padX: CGFloat = 4, padY: CGFloat = 6, scale: CGFloat = 3
    for j in jobs {
        let spans = j.spans ?? [Span(text: j.text ?? "", wght: nil, color: nil)]
        let m = NSMutableAttributedString()
        for sp in spans {
            let f = font(mode: j.mode, size: j.size, wght: sp.wght ?? j.wght, lang: j.lang, sysTrait: j.sysTrait)
            var attrs: [NSAttributedString.Key: Any] = [
                NSAttributedString.Key(kCTFontAttributeName as String): f,
                NSAttributedString.Key(kCTLanguageAttributeName as String): j.lang,
                NSAttributedString.Key(kCTForegroundColorAttributeName as String): rgba(sp.color ?? j.color ?? "#292524")]
            if let t = j.tracking, t != 0 { attrs[NSAttributedString.Key(kCTKernAttributeName as String)] = t * j.size }
            m.append(NSAttributedString(string: sp.text, attributes: attrs))
        }
        if ["ar", "ur"].contains(String(j.lang.prefix(2))) {
            // SwiftUI lays text out right to left in these languages even when a line opens with a Latin word.
            var dir = CTWritingDirection.rightToLeft
            let ps = withUnsafePointer(to: &dir) { p in
                CTParagraphStyleCreate([CTParagraphStyleSetting(spec: .baseWritingDirection, valueSize: MemoryLayout<CTWritingDirection>.size, value: p)], 1)
            }
            m.addAttribute(NSAttributedString.Key(kCTParagraphStyleAttributeName as String), value: ps, range: NSRange(location: 0, length: m.length))
        }
        let ts = CTTypesetterCreateWithAttributedString(m)
        var lines: [CTLine] = []; var startIdx = 0; let total = m.length
        while startIdx < total {
            let count = j.maxWidth != nil ? CTTypesetterSuggestLineBreak(ts, startIdx, Double(j.maxWidth!)) : total - startIdx
            lines.append(CTTypesetterCreateLine(ts, CFRange(location: startIdx, length: max(count, 1)))); startIdx += max(count, 1)
        }
        let a = allo(j.size, j.wght)
        let asc = CTFontGetAscent(a), desc = CTFontGetDescent(a)
        let lh = j.lineHeight ?? ceil(asc + desc)
        let widths = lines.map { CGFloat(CTLineGetTypographicBounds($0, nil, nil, nil)) - CGFloat(CTLineGetTrailingWhitespaceWidth($0)) }
        let boxW = ceil(j.maxWidth != nil && lines.count > 1 ? j.maxWidth! : (widths.max() ?? 0))
        let boxH = lh * CGFloat(lines.count)
        let W = boxW + padX * 2, H = boxH + padY * 2
        let ctx = CGContext(data: nil, width: Int(W * scale), height: Int(H * scale), bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: scale, y: scale)
        let rtl = ["ar", "ur"].contains(String(j.lang.prefix(2)))
        let align = j.align ?? (rtl ? "right" : "left")
        var fonts: [String] = []
        for (i, l) in lines.enumerated() {
            let x: CGFloat = align == "right" ? boxW - widths[i] : (align == "center" ? (boxW - widths[i]) / 2 : 0)
            let top = CGFloat(i) * lh
            let baselineFromTop = top + (lh - (asc + desc)) / 2 + asc
            ctx.textPosition = CGPoint(x: padX + x, y: H - padY - baselineFromTop)
            CTLineDraw(l, ctx)
            for n in runFonts(l) where !fonts.contains(n) { fonts.append(n) }
        }
        let path = "\(outDir)/\(j.id).png"
        try? FileManager.default.createDirectory(atPath: (path as NSString).deletingLastPathComponent, withIntermediateDirectories: true)
        writePNG(ctx.makeImage()!, path)
        outs.append(Out(id: j.id, w: boxW, h: boxH, lines: lines.count, fonts: fonts))
    }
    try! JSONEncoder().encode(outs).write(to: URL(fileURLWithPath: "\(outDir)/out.json"))
    print("rendered", outs.count)
}
