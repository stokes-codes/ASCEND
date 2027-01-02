import Foundation
import CoreGraphics
import CoreText
import ImageIO
import UniformTypeIdentifiers

let baseDir = "/Users/joshuastokes/.gemini/antigravity/brain/4d10544a-5ebf-4a4e-bf4e-b6b4834f9148"
let outDir = "\(baseDir)/scratch/art16_boost_cards/out"
let fm = FileManager.default
try? fm.createDirectory(atPath: "\(outDir)/frames", withIntermediateDirectories: true)
try? fm.createDirectory(atPath: "\(outDir)/icons", withIntermediateDirectories: true)

func loadCG(_ path: String) -> CGImage {
    let url = URL(fileURLWithPath: path)
    guard let src = CGImageSourceCreateWithURL(url as CFURL, nil),
          let img = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
        fatalError("Failed to load \(path)")
    }
    return img
}

func savePNG(_ img: CGImage, _ path: String) {
    let url = URL(fileURLWithPath: path)
    guard let dst = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Failed to create PNG destination \(path)")
    }
    CGImageDestinationAddImage(dst, img, nil)
    guard CGImageDestinationFinalize(dst) else {
        fatalError("Failed to write PNG \(path)")
    }
}

func makeRGBAContext(_ w: Int, _ h: Int) -> CGContext {
    let cs = CGColorSpaceCreateDeviceRGB()
    return CGContext(
        data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
}

func hex(_ h: String, _ a: CGFloat = 1.0) -> CGColor {
    let s = h.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    let v = Int(s, radix: 16)!
    return CGColor(
        colorSpace: CGColorSpaceCreateDeviceRGB(),
        components: [CGFloat((v >> 16) & 0xFF) / 255.0, CGFloat((v >> 8) & 0xFF) / 255.0, CGFloat(v & 0xFF) / 255.0, a]
    )!
}

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

func roundedRectPath(_ rect: CGRect, r: CGFloat) -> CGPath {
    CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
}

func drawCenteredText(_ ctx: CGContext, _ text: String, font: String, size: CGFloat, cx: CGFloat, baselineY: CGFloat, color: CGColor, tracking: CGFloat = 0.0, shadow: Bool = false) {
    let f = CTFontCreateWithName(font as CFString, size, nil)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): f,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): color,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking,
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    let b = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    ctx.saveGState()
    if shadow {
        ctx.setShadow(offset: CGSize(width: 0, height: -2.5), blur: 5, color: rgb(0, 0, 0, 0.85))
    }
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: cx - b.midX, y: baselineY)
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

// ---------- 1. Enforce strict alpha=0 4px margin on all 12 Blender 3D icons ----------
struct Boost {
    let id: String
    let title: String
    let cat: String
    let hex: String
    let darkHex: String
    let bigStat: String
    let subStat: String
}

let boosts: [Boost] = [
    Boost(id: "boon_passive_healing", title: "HEARTH REGEN", cat: "SUSTAIN", hex: "#34D89B", darkHex: "#0B3A2E", bigStat: "+4 HP", subStat: "every 2s"),
    Boost(id: "boon_vampiric_edge", title: "SIPHON BLADE", cat: "SUSTAIN", hex: "#EC4878", darkHex: "#3E1124", bigStat: "+3 HP", subStat: "per hit"),
    Boost(id: "boon_iron_aegis", title: "IRON WARD", cat: "DEFENSE", hex: "#4E9BFF", darkHex: "#10284E", bigStat: "−20% DMG", subStat: "taken"),
    Boost(id: "boon_parry_fortress", title: "RIPOSTE CREST", cat: "DEFENSE", hex: "#56D6FF", darkHex: "#103248", bigStat: "+40%", subStat: "parry stagger"),
    Boost(id: "boon_blade_fury", title: "KEEN STEEL", cat: "OFFENSE", hex: "#FF5D3D", darkHex: "#441712", bigStat: "+18% DMG", subStat: "sword attacks"),
    Boost(id: "boon_heavy_cleave", title: "CRUSHING BLOW", cat: "OFFENSE", hex: "#FF7434", darkHex: "#421B0E", bigStat: "+30% DMG", subStat: "heavy strikes"),
    Boost(id: "boon_swift_step", title: "WINDSTEP", cat: "MOBILITY", hex: "#3CE0C8", darkHex: "#0E3838", bigStat: "+18%", subStat: "dodge reach"),
    Boost(id: "boon_arcane_flow", title: "MANA SPRING", cat: "ARCANE", hex: "#A65EFF", darkHex: "#28134A", bigStat: "+35%", subStat: "mana regen"),
    Boost(id: "boon_skill_haste", title: "QUICKENED SIGIL", cat: "ARCANE", hex: "#8B74FF", darkHex: "#1E194C", bigStat: "−25% CD", subStat: "on skills"),
    Boost(id: "boon_ember_surge", title: "CINDER SURGE", cat: "ELEMENT", hex: "#FF6B2E", darkHex: "#44190C", bigStat: "+25%", subStat: "elemental dmg"),
    Boost(id: "boon_second_wind", title: "LAST BREATH", cat: "SUSTAIN", hex: "#3CE09B", darkHex: "#0C3B2B", bigStat: "1× SAVE", subStat: "at 25% HP"),
    Boost(id: "boon_keen_focus", title: "TOWER'S EYE", cat: "ARCANE", hex: "#8ED4FF", darkHex: "#122F48", bigStat: "+20%", subStat: "crit chance"),
]

var iconImgs: [String: CGImage] = [:]
for b in boosts {
    let raw = loadCG("\(outDir)/icons/\(b.id).png")
    let c = makeRGBAContext(512, 512)
    c.clear(CGRect(x: 0, y: 0, width: 512, height: 512))
    c.interpolationQuality = .high
    // Inset slightly so every relic always keeps strict alpha=0 outer 4px margin
    c.draw(raw, in: CGRect(x: 12, y: 12, width: 488, height: 488))
    let img = c.makeImage()!
    iconImgs[b.id] = img
    savePNG(img, "\(outDir)/icons/\(b.id).png")
}

// ---------- 2. Export reusable stylized beveled metallic card frame (512x768 RGBA ct=6) ----------
let fw = 512, fh = 768
let fctx = makeRGBAContext(fw, fh)
fctx.clear(CGRect(x: 0, y: 0, width: fw, height: fh))
let outer = CGRect(x: 14, y: 14, width: CGFloat(fw - 28), height: CGFloat(fh - 28))
let outerPath = roundedRectPath(outer, r: 34)
fctx.saveGState()
fctx.addPath(outerPath)
fctx.clip()
let shellGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [hex("#48536E"), hex("#262D42"), hex("#181C2B"), hex("#2E3750")] as CFArray, locations: [0.0, 0.30, 0.72, 1.0])!
fctx.drawLinearGradient(shellGrad, start: CGPoint(x: 0, y: CGFloat(fh)), end: CGPoint(x: CGFloat(fw), y: 0), options: [])
fctx.restoreGState()

// Beveled glossy top rim & crisp outer silver-steel trim
fctx.addPath(outerPath)
fctx.setStrokeColor(hex("#A9B9D8", 0.90))
fctx.setLineWidth(5)
fctx.strokePath()
let innerFrame = outer.insetBy(dx: 14, dy: 14)
fctx.addPath(roundedRectPath(innerFrame, r: 24))
fctx.setStrokeColor(hex("#101420", 0.95))
fctx.setLineWidth(4)
fctx.strokePath()

// Punch transparent art well window so painted/3D art slots cleanly behind frame
let wellRect = CGRect(x: 42, y: 312, width: CGFloat(fw - 84), height: 392)
fctx.saveGState()
fctx.setBlendMode(.clear)
fctx.addPath(roundedRectPath(wellRect, r: 22))
fctx.fillPath()
fctx.restoreGState()
fctx.addPath(roundedRectPath(wellRect, r: 22))
fctx.setStrokeColor(hex("#9FB2D4", 0.85))
fctx.setLineWidth(4)
fctx.strokePath()

// Recessed dark stat plaque in lower third
let plaqueRect = CGRect(x: 44, y: 46, width: CGFloat(fw - 88), height: 222)
fctx.addPath(roundedRectPath(plaqueRect, r: 20))
fctx.setFillColor(hex("#121624", 0.95))
fctx.fillPath()
fctx.addPath(roundedRectPath(plaqueRect, r: 20))
fctx.setStrokeColor(hex("#556484", 0.80))
fctx.setLineWidth(2.5)
fctx.strokePath()

let frameImg = fctx.makeImage()!
savePNG(frameImg, "\(outDir)/frames/boon_card_frame.png")

// ---------- 3. Compose 1920x1080 Vibrant Stylized Collectible Card Sheet ----------
let W = 1920, H = 1080
let ctx = makeRGBAContext(W, H)
ctx.interpolationQuality = .high

// Rich midnight-indigo fantasy gradient (exciting, crisp, NOT muddy brown!)
let bgGrad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [hex("#232952"), hex("#12162B"), hex("#0B0D19")] as CFArray, locations: [0.0, 0.55, 1.0])!
ctx.drawRadialGradient(bgGrad, startCenter: CGPoint(x: 960, y: 690), startRadius: 80, endCenter: CGPoint(x: 960, y: 580), endRadius: 1120, options: [.drawsAfterEndLocation])

// Subtle luminous ambient motes
var seed: UInt64 = 0x51A7BEEF
for _ in 0..<70 {
    seed = seed &* 6364136223846793005 &+ 1
    let mx = CGFloat(Int((seed >> 33) % UInt64(W)))
    seed = seed &* 6364136223846793005 &+ 1
    let my = CGFloat(Int((seed >> 33) % UInt64(H)))
    seed = seed &* 6364136223846793005 &+ 1
    let rad = CGFloat(2 + Int((seed >> 20) % 5))
    ctx.setFillColor(rgb(0.66, 0.78, 1.0, 0.14))
    ctx.fillEllipse(in: CGRect(x: mx, y: my, width: rad, height: rad))
}

drawCenteredText(ctx, "CHOOSE YOUR BOOST!", font: "AvenirNext-Heavy", size: 48, cx: 960, baselineY: 1004, color: hex("#F5F8FF"), tracking: 2.0, shadow: true)
drawCenteredText(ctx, "Pick 1 of 3 — lasts for the next floor or Limitless wave only", font: "AvenirNext-DemiBold", size: 20, cx: 960, baselineY: 968, color: hex("#B2C2E4"), tracking: 0.3)

func drawHeroCard(_ b: Boost, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, keyNum: String, hovered: Bool) {
    let cx = x + w * 0.5
    let sx = w / CGFloat(fw), sy = h / CGFloat(fh)
    let acc = hex(b.hex)
    let dark = hex(b.darkHex)

    // Soft elevated glow shadow behind card
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: hovered ? -18 : -12), blur: hovered ? 42 : 24, color: hovered ? hex(b.hex, 0.65) : rgb(0, 0, 0, 0.72))
    ctx.addPath(roundedRectPath(CGRect(x: x + 14 * sx, y: y + 14 * sy, width: w - 28 * sx, height: h - 28 * sy), r: 26))
    ctx.setFillColor(dark)
    ctx.fillPath()
    ctx.restoreGState()

    // Vibrant radial sunburst well inside the art window
    let well = CGRect(x: x + 42 * sx, y: y + 312 * sy, width: CGFloat(fw - 84) * sx, height: 392 * sy)
    ctx.saveGState()
    ctx.addPath(roundedRectPath(well, r: 16))
    ctx.clip()
    let wg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [hex(b.hex, 0.85), hex(b.darkHex, 1.0)] as CFArray, locations: [0.0, 1.0])!
    ctx.drawRadialGradient(wg, startCenter: CGPoint(x: well.midX, y: well.midY), startRadius: 8, endCenter: CGPoint(x: well.midX, y: well.midY), endRadius: well.width * 0.78, options: [.drawsAfterEndLocation])
    // Crisp rotating sunburst rays
    ctx.translateBy(x: well.midX, y: well.midY)
    ctx.setFillColor(rgb(1, 1, 1, 0.08))
    for i in 0..<12 {
        ctx.saveGState()
        ctx.rotate(by: CGFloat(i) * (.pi / 6.0))
        ctx.move(to: .zero)
        ctx.addLine(to: CGPoint(x: -22, y: 260))
        ctx.addLine(to: CGPoint(x: 22, y: 260))
        ctx.closePath()
        ctx.fillPath()
        ctx.restoreGState()
    }
    ctx.restoreGState()

    // Metallic beveled frame
    ctx.draw(frameImg, in: CGRect(x: x, y: y, width: w, height: h))

    // Category colored trim highlight on hovered card
    ctx.addPath(roundedRectPath(CGRect(x: x + 14 * sx, y: y + 14 * sy, width: w - 28 * sx, height: h - 28 * sy), r: 26))
    ctx.setStrokeColor(hovered ? acc : hex(b.hex, 0.55))
    ctx.setLineWidth(hovered ? 4.5 : 2.5)
    ctx.strokePath()

    // 2.5D pop-out real Blender 5.3.1 3D relic! (Breaks gently over top bevel!)
    if let img = iconImgs[b.id] {
        let iconSz: CGFloat = well.width * 1.18
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 18, color: rgb(0, 0, 0, 0.70))
        ctx.draw(img, in: CGRect(x: cx - iconSz * 0.5, y: well.midY - iconSz * 0.46, width: iconSz, height: iconSz))
        ctx.restoreGState()
    }

    // Faceted glowing top-center category gem
    let gemY = y + h - 18 * sy
    let gp = CGMutablePath()
    gp.move(to: CGPoint(x: cx, y: gemY + 18))
    gp.addLine(to: CGPoint(x: cx + 22, y: gemY))
    gp.addLine(to: CGPoint(x: cx, y: gemY - 18))
    gp.addLine(to: CGPoint(x: cx - 22, y: gemY))
    gp.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 14, color: acc)
    ctx.addPath(gp)
    ctx.setFillColor(acc)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(gp)
    ctx.setStrokeColor(hex("#FFFFFF", 0.90))
    ctx.setLineWidth(2.0)
    ctx.strokePath()

    // Angled crisp title banner bridging art well & stat plaque
    let banW = w * 0.88, banH: CGFloat = 46
    let banY = y + 272 * sy
    let banRect = CGRect(x: cx - banW * 0.5, y: banY - banH * 0.5, width: banW, height: banH)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 10, color: rgb(0, 0, 0, 0.65))
    ctx.addPath(roundedRectPath(banRect, r: 10))
    ctx.setFillColor(dark)
    ctx.fillPath()
    ctx.restoreGState()
    ctx.addPath(roundedRectPath(banRect, r: 10))
    ctx.setStrokeColor(acc)
    ctx.setLineWidth(2.5)
    ctx.strokePath()
    drawCenteredText(ctx, b.title, font: "AvenirNext-Heavy", size: 22, cx: cx, baselineY: banY - 8, color: hex("#FFFFFF"), tracking: 0.8, shadow: true)

    // Big keyword-colored stat readout inside dark plaque
    drawCenteredText(ctx, b.bigStat, font: "AvenirNext-Heavy", size: 40, cx: cx, baselineY: y + 124 * sy, color: acc, tracking: 0.5, shadow: true)
    drawCenteredText(ctx, b.subStat, font: "AvenirNext-DemiBold", size: 19, cx: cx, baselineY: y + 92 * sy, color: hex("#DAE4F8"))

    // Clean expiry pill
    let pill = CGRect(x: cx - 102, y: y + 44 * sy, width: 204, height: 24)
    ctx.addPath(roundedRectPath(pill, r: 12))
    ctx.setFillColor(hex(b.hex, 0.16))
    ctx.fillPath()
    drawCenteredText(ctx, "NEXT FLOOR / WAVE", font: "AvenirNext-Bold", size: 11.5, cx: cx, baselineY: pill.midY - 4, color: acc, tracking: 1.0)

    // Chunky rounded keycap underneath
    let ky = y - 22
    let kr = CGRect(x: cx - 20, y: ky - 16, width: 40, height: 32)
    ctx.addPath(roundedRectPath(kr, r: 9))
    ctx.setFillColor(hovered ? acc : hex("#1D233A"))
    ctx.fillPath()
    ctx.addPath(roundedRectPath(kr, r: 9))
    ctx.setStrokeColor(hovered ? hex("#FFFFFF") : hex("#5C6C92"))
    ctx.setLineWidth(2)
    ctx.strokePath()
    drawCenteredText(ctx, keyNum, font: "AvenirNext-Heavy", size: 17, cx: cx, baselineY: ky - 6, color: hovered ? hex("#0D1220") : hex("#E6EEFF"))
}

let heroIds = [0, 2, 8] // Hearth Regen (Emerald), Iron Ward (Sapphire, hovered!), Quickened Sigil (Violet)
let cardW: CGFloat = 356, cardH: CGFloat = 534, gap: CGFloat = 76
let sx0 = (CGFloat(W) - (3 * cardW + 2 * gap)) * 0.5
for (i, bi) in heroIds.enumerated() {
    drawHeroCard(boosts[bi], x: sx0 + CGFloat(i) * (cardW + gap), y: 392 + (i == 1 ? 18 : 0), w: cardW, h: cardH, keyNum: "\(i + 1)", hovered: i == 1)
}

// ---------- 4. Bottom 6x2 Gallery of ALL 12/12 Real Blender 5.3.1 3D Relics ----------
drawCenteredText(ctx, "ALL 12 BLENDER 5.3.1 3D BOOST RELICS — 12 / 12 COMPLETE", font: "AvenirNext-Bold", size: 16, cx: 960, baselineY: 322, color: hex("#9FB0D4"), tracking: 2.0)

let tw: CGFloat = 292, th: CGFloat = 128, gx: CGFloat = 20, gy: CGFloat = 16
for (i, b) in boosts.enumerated() {
    let col = i % 6, row = i / 6
    let tx = 34 + CGFloat(col) * (tw + gx)
    let ty = 174 - CGFloat(row) * (th + gy)
    let rect = CGRect(x: tx, y: ty, width: tw, height: th)
    let acc = hex(b.hex)

    ctx.saveGState()
    ctx.addPath(roundedRectPath(rect, r: 16))
    ctx.clip()
    let mg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [hex(b.darkHex, 1.0), hex("#14192C", 1.0)] as CFArray, locations: [0.0, 1.0])!
    ctx.drawLinearGradient(mg, start: CGPoint(x: rect.minX, y: rect.midY), end: CGPoint(x: rect.maxX, y: rect.midY), options: [])
    ctx.restoreGState()

    ctx.addPath(roundedRectPath(rect, r: 16))
    ctx.setStrokeColor(hex(b.hex, 0.72))
    ctx.setLineWidth(2.0)
    ctx.strokePath()

    // Left 3D relic badge well
    let iw: CGFloat = 112
    if let img = iconImgs[b.id] {
        ctx.draw(img, in: CGRect(x: tx + 6, y: ty + 8, width: iw, height: iw))
    }

    // Right crisp typography
    let tcx = tx + 196
    drawCenteredText(ctx, b.cat, font: "AvenirNext-Bold", size: 10.5, cx: tcx, baselineY: ty + 90, color: acc, tracking: 1.5)
    drawCenteredText(ctx, b.title, font: "AvenirNext-Heavy", size: 14.5, cx: tcx, baselineY: ty + 68, color: hex("#FFFFFF"), shadow: true)
    drawCenteredText(ctx, "\(b.bigStat) \(b.subStat)", font: "AvenirNext-DemiBold", size: 12.5, cx: tcx, baselineY: ty + 44, color: hex("#C8D6F2"))
}

let finalImg = ctx.makeImage()!
savePNG(finalImg, "\(outDir)/art16_boost_cards_sheet.png")
print("ART16_V3_SWIFT_DONE: \(outDir)/art16_boost_cards_sheet.png")
