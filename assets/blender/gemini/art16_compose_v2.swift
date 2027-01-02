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

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1.0) -> CGColor {
    CGColor(colorSpace: CGColorSpaceCreateDeviceRGB(), components: [r, g, b, a])!
}

// ---------- 1. Build alpha-masked gothic wrought-iron tarot frame (512x768 RGBA) ----------
let rawFrame = loadCG("\(baseDir)/art16_v2_card_frame_1798856024534.jpg")
let fw = 512, fh = 768
let fctx = makeRGBAContext(fw, fh)
fctx.clear(CGRect(x: 0, y: 0, width: fw, height: fh))
// Crop cleanly to the frame bounding box with 10px transparent margin
let rw = CGFloat(rawFrame.width), rh = CGFloat(rawFrame.height)
let cropRect = CGRect(x: 0.055 * rw, y: 0.038 * rh, width: 0.890 * rw, height: 0.924 * rh)
let croppedFrame = rawFrame.cropping(to: cropRect)!
fctx.draw(croppedFrame, in: CGRect(x: 10, y: 10, width: fw - 20, height: fh - 20))

let fptr = fctx.data!.assumingMemoryBound(to: UInt8.self)
func lumAt(_ x: Int, _ y: Int) -> Int {
    let p = (y * fw + x) * 4
    return Int(0.299 * Double(fptr[p]) + 0.587 * Double(fptr[p+1]) + 0.114 * Double(fptr[p+2]))
}
func floodClear(seeds: [(Int, Int)], maxLum: Int, minX: Int = 0, maxX: Int = fw - 1, minY: Int = 0, maxY: Int = fh - 1) {
    var vis = [Bool](repeating: false, count: fw * fh)
    var q: [(Int, Int)] = []
    for s in seeds where s.0 >= minX && s.0 <= maxX && s.1 >= minY && s.1 <= maxY {
        let idx = s.1 * fw + s.0
        if !vis[idx] && lumAt(s.0, s.1) <= maxLum {
            vis[idx] = true
            q.append(s)
        }
    }
    var head = 0
    while head < q.count {
        let (x, y) = q[head]; head += 1
        let p = (y * fw + x) * 4
        fptr[p] = 0; fptr[p+1] = 0; fptr[p+2] = 0; fptr[p+3] = 0
        let nb = [(x-1,y), (x+1,y), (x,y-1), (x,y+1)]
        for (nx, ny) in nb where nx >= minX && nx <= maxX && ny >= minY && ny <= maxY {
            let ni = ny * fw + nx
            if !vis[ni] && lumAt(nx, ny) <= maxLum {
                vis[ni] = true
                q.append((nx, ny))
            }
        }
    }
}
// Strip pure-black exterior background
floodClear(seeds: [(12, 12), (fw-13, 12), (12, fh-13), (fw-13, fh-13), (12, fh/2), (fw-13, fh/2)], maxLum: 16)
// Punch transparent hole inside the recessed gothic arch window (top-down row coords: y in ~72..485)
floodClear(seeds: [(fw/2, 270), (fw/2, 340)], maxLum: 29, minX: 82, maxX: fw-83, minY: 64, maxY: 492)
// Guarantee strict alpha=0 outer 4px margin on all edges
for y in 0..<fh {
    for x in 0..<fw where x < 4 || x >= fw - 4 || y < 4 || y >= fh - 4 {
        let p = (y * fw + x) * 4
        fptr[p] = 0; fptr[p+1] = 0; fptr[p+2] = 0; fptr[p+3] = 0
    }
}
let cardFrameImg = fctx.makeImage()!
savePNG(cardFrameImg, "\(outDir)/frames/boon_card_frame.png")

// ---------- 2. Export 5 finished hand-painted oil-and-ink plates (512x512 w/ subtle vignette) ----------
let paintedAssets: [(id: String, src: String, title: String, desc: String, cat: String)] = [
    ("boon_passive_healing", "\(baseDir)/art16_v2_hearth_regen_1798856023665.jpg", "HEARTH REGEN", "+4 HP every 2 seconds", "SUSTAIN"),
    ("boon_vampiric_edge", "\(baseDir)/art16_v2_siphon_blade_1798856025021.jpg", "SIPHON BLADE", "+3 HP per melee strike", "SUSTAIN"),
    ("boon_skill_haste", "\(baseDir)/art16_v2_quickened_sigil_1798856023569.jpg", "QUICKENED SIGIL", "−25% skill cooldown", "ARCANE"),
    ("boon_parry_fortress", "\(baseDir)/art16_v2_riposte_crest_1798856021367.jpg", "RIPOSTE CREST", "+40% parry stagger", "DEFENSE"),
    ("boon_blade_fury", "\(baseDir)/art16_v2_keen_steel_1798856028239.jpg", "KEEN STEEL", "+18% sword damage", "OFFENSE"),
]

var loadedPlates: [String: CGImage] = [:]
for item in paintedAssets {
    let src = loadCG(item.src)
    let sz = 512
    let pctx = makeRGBAContext(sz, sz)
    pctx.interpolationQuality = .high
    pctx.draw(src, in: CGRect(x: 0, y: 0, width: sz, height: sz))
    // Subtle dark oil-painting vignette so art recesses naturally behind stone molding
    let gcs = CGColorSpaceCreateDeviceRGB()
    let vig = CGGradient(colorsSpace: gcs, colors: [color(0,0,0,0), color(0,0,0,0.48)] as CFArray, locations: [0.58, 1.0])!
    pctx.drawRadialGradient(vig, startCenter: CGPoint(x: 256, y: 256), startRadius: 0, endCenter: CGPoint(x: 256, y: 256), endRadius: 360, options: [.drawsAfterEndLocation])
    let img = pctx.makeImage()!
    loadedPlates[item.id] = img
    savePNG(img, "\(outDir)/icons/\(item.id).png")
}

// ---------- 3. CoreText Typography Helpers (real Copperplate + Baskerville!) ----------
func drawCenteredText(_ ctx: CGContext, text: String, fontName: String, size: CGFloat, centerX: CGFloat, baselineY: CGFloat, fill: CGColor, tracking: CGFloat = 0.0) {
    let font = CTFontCreateWithName(fontName as CFString, size, nil)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): fill,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking,
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    let bounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: centerX - bounds.midX, y: baselineY)
    CTLineDraw(line, ctx)
}

func drawTextLeft(_ ctx: CGContext, text: String, fontName: String, size: CGFloat, x: CGFloat, baselineY: CGFloat, fill: CGColor, tracking: CGFloat = 0.0) {
    let font = CTFontCreateWithName(fontName as CFString, size, nil)
    let attrs: [NSAttributedString.Key: Any] = [
        NSAttributedString.Key(kCTFontAttributeName as String): font,
        NSAttributedString.Key(kCTForegroundColorAttributeName as String): fill,
        NSAttributedString.Key(kCTKernAttributeName as String): tracking,
    ]
    let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attrs))
    ctx.textMatrix = .identity
    ctx.textPosition = CGPoint(x: x, y: baselineY)
    CTLineDraw(line, ctx)
}

// ---------- 4. Compose 1920x1080 AAA Dark-Fantasy Deck Sheet ----------
let W = 1920, H = 1080
let ctx = makeRGBAContext(W, H)
ctx.interpolationQuality = .high

// Deep textured chiaroscuro obsidian background with warm center candlelight pool
ctx.setFillColor(color(0.055, 0.053, 0.062))
ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
let bgGrad = CGGradient(
    colorsSpace: CGColorSpaceCreateDeviceRGB(),
    colors: [color(0.145, 0.128, 0.118, 0.85), color(0.075, 0.072, 0.086, 0.90), color(0.025, 0.024, 0.032, 1.0)] as CFArray,
    locations: [0.0, 0.50, 1.0]
)!
ctx.drawRadialGradient(bgGrad, startCenter: CGPoint(x: 960, y: 690), startRadius: 60, endCenter: CGPoint(x: 960, y: 620), endRadius: 960, options: [.drawsAfterEndLocation])

// Subtle film-grain / stone dust speckles (deterministic PRNG)
var seed: UInt64 = 0xA5C3ED16
for _ in 0..<9000 {
    seed = seed &* 6364136223846793005 &+ 1
    let gx = CGFloat(Int((seed >> 33) % UInt64(W)))
    seed = seed &* 6364136223846793005 &+ 1
    let gy = CGFloat(Int((seed >> 33) % UInt64(H)))
    let a = CGFloat((seed >> 16) % 100) / 100.0 * 0.035
    ctx.setFillColor(color(0.82, 0.78, 0.72, a))
    ctx.fill(CGRect(x: gx, y: gy, width: 1.5, height: 1.5))
}

let ivory = color(0.90, 0.86, 0.78, 1.0)
let parchmentMuted = color(0.68, 0.64, 0.57, 1.0)
let bronze = color(0.64, 0.52, 0.36, 0.85)
let bronzeFaint = color(0.56, 0.46, 0.34, 0.35)

// Header (CoreGraphics Y-up: top is y=1080)
drawCenteredText(ctx, text: "CHOOSE  A  BOON", fontName: "Copperplate-Bold", size: 38, centerX: 960, baselineY: 1008, fill: ivory, tracking: 7.0)
drawCenteredText(ctx, text: "Granted for the next floor or Limitless wave only", fontName: "Baskerville-Italic", size: 19, centerX: 960, baselineY: 974, fill: parchmentMuted, tracking: 0.5)
// Engraved tapered bronze hairline under header
ctx.setStrokeColor(bronze)
ctx.setLineWidth(1.2)
ctx.move(to: CGPoint(x: 640, y: 958))
ctx.addLine(to: CGPoint(x: 1280, y: 958))
ctx.strokePath()
ctx.setFillColor(bronze)
ctx.saveGState()
ctx.translateBy(x: 960, y: 958)
ctx.rotate(by: .pi / 4.0)
ctx.fill(CGRect(x: -4, y: -4, width: 8, height: 8))
ctx.restoreGState()

// Draw 3 Hero Tarot Cards (Hearth Regen, Siphon Blade [hovered/elevated], Quickened Sigil)
let cardW: CGFloat = 384, cardH: CGFloat = 576
let spacing: CGFloat = 86
let startX: CGFloat = (CGFloat(W) - (3 * cardW + 2 * spacing)) * 0.5
let baseY: CGFloat = 354

func drawTarotCard(_ item: (id: String, src: String, title: String, desc: String, cat: String), x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, keyLabel: String, elevated: Bool) {
    ctx.saveGState()
    // Realistic soft drop shadow (warmer & deeper on elevated hovered card)
    ctx.setShadow(offset: CGSize(width: 0, height: elevated ? -20 : -12), blur: elevated ? 46 : 26, color: elevated ? color(0.45, 0.30, 0.16, 0.55) : color(0, 0, 0, 0.78))
    // Fill dark backing behind arched window
    ctx.setFillColor(color(0.05, 0.05, 0.06, 1.0))
    ctx.fill(CGRect(x: x + w * 0.12, y: y + h * 0.12, width: w * 0.76, height: h * 0.78))
    ctx.restoreGState()

    // Paint hand-crafted oil-and-ink relic plate inside the arch window region (CoreGraphics Y-up)
    if let plate = loadedPlates[item.id] {
        // Window is roughly x=[0.18..0.82], y_bottom=0.355..y_top=0.895 inside card rect
        let artRect = CGRect(x: x + w * 0.17, y: y + h * 0.352, width: w * 0.66, height: h * 0.555)
        ctx.saveGState()
        ctx.clip(to: artRect)
        ctx.draw(plate, in: CGRect(x: artRect.midX - artRect.height * 0.5, y: artRect.minY, width: artRect.height, height: artRect.height))
        // Realistic inner shadow cast onto artwork by upper stone arch & sides
        let topSh = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(0,0,0,0.62), color(0,0,0,0)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(topSh, start: CGPoint(x: artRect.midX, y: artRect.maxY), end: CGPoint(x: artRect.midX, y: artRect.maxY - 65), options: [])
        let botSh = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [color(0,0,0,0.52), color(0,0,0,0)] as CFArray, locations: [0, 1])!
        ctx.drawLinearGradient(botSh, start: CGPoint(x: artRect.midX, y: artRect.minY), end: CGPoint(x: artRect.midX, y: artRect.minY + 46), options: [])
        ctx.restoreGState()
    }

    // Draw carved stone & wrought-iron gothic tarot frame OVER the recessed artwork
    ctx.draw(cardFrameImg, in: CGRect(x: x, y: y, width: w, height: h))

    // Typography inside the lower worn slate-vellum plaque (CoreGraphics Y-up: plaque center ~ y + h * 0.205)
    let cx = x + w * 0.5
    drawCenteredText(ctx, text: item.cat, fontName: "Copperplate", size: 11.5, centerX: cx, baselineY: y + h * 0.281, fill: bronze, tracking: 3.5)
    drawCenteredText(ctx, text: item.title, fontName: "Copperplate-Bold", size: 21.5, centerX: cx, baselineY: y + h * 0.232, fill: ivory, tracking: 1.5)

    // Delicate divider rule
    ctx.setStrokeColor(bronzeFaint)
    ctx.setLineWidth(1.0)
    ctx.move(to: CGPoint(x: cx - 72, y: y + h * 0.214))
    ctx.addLine(to: CGPoint(x: cx + 72, y: y + h * 0.214))
    ctx.strokePath()

    drawCenteredText(ctx, text: item.desc, fontName: "Baskerville-SemiBold", size: 17.5, centerX: cx, baselineY: y + h * 0.168, fill: color(0.84, 0.80, 0.74), tracking: 0.2)
    drawCenteredText(ctx, text: "Next floor or wave only", fontName: "Baskerville-Italic", size: 13.5, centerX: cx, baselineY: y + h * 0.132, fill: color(0.56, 0.52, 0.46), tracking: 0.2)

    // Small forged-iron keycap seal underneath card
    let ky = y - 22
    ctx.setFillColor(color(0.09, 0.088, 0.105, 1.0))
    ctx.fillEllipse(in: CGRect(x: cx - 15, y: ky - 15, width: 30, height: 30))
    ctx.setStrokeColor(elevated ? bronze : bronzeFaint)
    ctx.setLineWidth(1.3)
    ctx.strokeEllipse(in: CGRect(x: cx - 15, y: ky - 15, width: 30, height: 30))
    drawCenteredText(ctx, text: keyLabel, fontName: "Copperplate", size: 14, centerX: cx, baselineY: ky - 5, fill: elevated ? ivory : parchmentMuted)
}

for idx in 0..<3 {
    let x = startX + CGFloat(idx) * (cardW + spacing)
    let isCenter = idx == 1
    drawTarotCard(paintedAssets[idx], x: x, y: baseY + (isCenter ? 16 : 0), w: cardW, h: cardH, keyLabel: "\(idx + 1)", elevated: isCenter)
}

// ---------- 5. Bottom Archive Strip: All 5 Completed Hand-Painted Plates + Quota Note ----------
ctx.setStrokeColor(bronzeFaint)
ctx.setLineWidth(1.0)
ctx.move(to: CGPoint(x: 96, y: 274))
ctx.addLine(to: CGPoint(x: CGFloat(W) - 96, y: 274))
ctx.strokePath()

drawTextLeft(ctx, text: "PAINTED  RELIC  PLATES  (V2  OIL  &  INK  —  5  OF  12  COMPLETE)", fontName: "Copperplate", size: 15, x: 96, baselineY: 244, fill: parchmentMuted, tracking: 2.5)

let thumbSz: CGFloat = 152
let thumbGap: CGFloat = 26
let stripY: CGFloat = 72
for (i, item) in paintedAssets.enumerated() {
    let tx = 96 + CGFloat(i) * (thumbSz + thumbGap)
    let rect = CGRect(x: tx, y: stripY, width: thumbSz, height: thumbSz)
    ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 10, color: color(0, 0, 0, 0.7))
    ctx.draw(loadedPlates[item.id]!, in: rect)
    ctx.setShadow(offset: .zero, blur: 0, color: nil)
    ctx.setStrokeColor(bronze)
    ctx.setLineWidth(1.2)
    ctx.stroke(rect)
    drawCenteredText(ctx, text: item.title, fontName: "Copperplate", size: 12, centerX: rect.midX, baselineY: stripY - 22, fill: ivory, tracking: 1.0)
    drawCenteredText(ctx, text: item.cat, fontName: "Baskerville-Italic", size: 11.5, centerX: rect.midX, baselineY: stripY - 40, fill: parchmentMuted)
}

// Clean right-hand status plaque for remaining 7 paintings awaiting quota reset (NO programmer-art filler!)
let noteX = 96 + CGFloat(5) * (thumbSz + thumbGap) + 12
let noteW = CGFloat(W) - 96 - noteX
let noteRect = CGRect(x: noteX, y: stripY, width: noteW, height: thumbSz)
ctx.setFillColor(color(0.08, 0.078, 0.092, 0.92))
ctx.fill(noteRect)
ctx.setStrokeColor(bronzeFaint)
ctx.setLineWidth(1.2)
ctx.stroke(noteRect)
drawTextLeft(ctx, text: "REMAINING  7  PLATES  PENDING  IMAGE  QUOTA  RESET", fontName: "Copperplate-Bold", size: 15, x: noteX + 28, baselineY: stripY + 114, fill: ivory, tracking: 1.6)
drawTextLeft(ctx, text: "Iron Ward  ·  Crushing Blow  ·  Windstep  ·  Mana Spring  ·  Cinder Surge  ·  Last Breath  ·  Tower's Eye", fontName: "Baskerville", size: 16, x: noteX + 28, baselineY: stripY + 80, fill: parchmentMuted)
drawTextLeft(ctx, text: "Will be painted in the exact same oil-and-ink style when image quota resets (~3h) — zero flat placeholder icons mixed in.", fontName: "Baskerville-Italic", size: 14.5, x: noteX + 28, baselineY: stripY + 50, fill: color(0.56, 0.52, 0.46))

let finalImg = ctx.makeImage()!
savePNG(finalImg, "\(outDir)/art16_boost_cards_sheet.png")
print("ART16_V2_SWIFT_DONE: \(outDir)/art16_boost_cards_sheet.png")
