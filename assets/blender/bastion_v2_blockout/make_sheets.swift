import AppKit
import Foundation

let dir = URL(fileURLWithPath: CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : ".")
let rendersDir = dir.appendingPathComponent("renders")
let layoutURL = dir.appendingPathComponent("bastion_v2_layout.json")
let layoutData = try Data(contentsOf: layoutURL)
let layout = try JSONSerialization.jsonObject(with: layoutData) as! [String: Any]

func color(_ hex: String, alpha: CGFloat = 1.0) -> NSColor {
    let h = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
    var val: UInt64 = 0
    Scanner(string: h).scanHexInt64(&val)
    return NSColor(
        srgbRed: CGFloat((val >> 16) & 0xFF) / 255.0,
        green: CGFloat((val >> 8) & 0xFF) / 255.0,
        blue: CGFloat(val & 0xFF) / 255.0,
        alpha: alpha
    )
}

let BG = color("#141821")
let CARD = color("#1D2330")
let BORDER = color("#3A4358")
let TEXT = color("#EEF1F7")
let MUTED = color("#A2ACC2")
let AMBER = color("#E09F52")
let PURPLE = color("#7C5CE6")
let CRIMSON = color("#C83246")
let MOSS = color("#425D48")

final class Canvas {
    let width: Int
    let height: Int
    let rep: NSBitmapImageRep
    let ctx: NSGraphicsContext

    init(width: Int, height: Int) {
        self.width = width
        self.height = height
        self.rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width, pixelsHigh: height,
            bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0
        )!
        self.ctx = NSGraphicsContext(bitmapImageRep: rep)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = ctx
        BG.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
    }

    func rect(_ x: CGFloat, _ topY: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
        return NSRect(x: x, y: CGFloat(height) - topY - h, width: w, height: h)
    }

    func pt(_ x: CGFloat, _ topY: CGFloat) -> NSPoint {
        return NSPoint(x: x, y: CGFloat(height) - topY)
    }

    func fillRounded(_ x: CGFloat, _ topY: CGFloat, _ w: CGFloat, _ h: CGFloat, radius: CGFloat, fill: NSColor, stroke: NSColor? = nil, lineWidth: CGFloat = 2) {
        let p = NSBezierPath(roundedRect: rect(x, topY, w, h), xRadius: radius, yRadius: radius)
        fill.setFill(); p.fill()
        if let st = stroke {
            st.setStroke(); p.lineWidth = lineWidth; p.stroke()
        }
    }

    func fillOval(cx: CGFloat, topCY: CGFloat, r: CGFloat, fill: NSColor, stroke: NSColor? = nil, lineWidth: CGFloat = 2) {
        let p = NSBezierPath(ovalIn: rect(cx - r, topCY - r, r * 2, r * 2))
        fill.setFill(); p.fill()
        if let st = stroke {
            st.setStroke(); p.lineWidth = lineWidth; p.stroke()
        }
    }

    func line(_ x1: CGFloat, _ topY1: CGFloat, _ x2: CGFloat, _ topY2: CGFloat, stroke: NSColor, width: CGFloat = 2) {
        let p = NSBezierPath()
        p.move(to: pt(x1, topY1))
        p.line(to: pt(x2, topY2))
        stroke.setStroke(); p.lineWidth = width; p.stroke()
    }

    func text(_ s: String, x: CGFloat, topY: CGFloat, size: CGFloat, bold: Bool = false, col: NSColor = TEXT, maxWidth: CGFloat? = nil) {
        let font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byWordWrapping
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: col, .paragraphStyle: style]
        let ns = NSAttributedString(string: s, attributes: attrs)
        let bounds = maxWidth.map { ns.boundingRect(with: NSSize(width: $0, height: 400), options: [.usesLineFragmentOrigin, .usesFontLeading]) }
            ?? ns.boundingRect(with: NSSize(width: 2400, height: 200), options: [.usesLineFragmentOrigin])
        let h = ceil(bounds.height) + 2
        let w = maxWidth ?? ceil(bounds.width) + 4
        ns.draw(with: rect(x, topY, w, h), options: [.usesLineFragmentOrigin, .usesFontLeading])
    }

    func image(_ url: URL, x: CGFloat, topY: CGFloat, w: CGFloat, h: CGFloat) {
        guard let img = NSImage(contentsOf: url) else { return }
        img.draw(in: rect(x, topY, w, h), from: .zero, operation: .sourceOver, fraction: 1.0)
    }

    func save(_ url: URL) throws {
        NSGraphicsContext.restoreGraphicsState()
        let data = rep.representation(using: .png, properties: [:])!
        try data.write(to: url)
        print("[ART-17 V2.1] Saved \(url.path)")
    }
}

let budgets = layout["budgets"] as! [String: Any]
let maxGate = budgets["maxGateWalkSeconds"] as! Double
let maxSvc = budgets["maxServiceWalkSeconds"] as! Double
let activeLights = budgets["activeLights"] as! Int
let maxLights = budgets["maxLights"] as! Int
let sharedMats = budgets["sharedMaterials"] as! Int
let maxMats = budgets["maxSharedMaterials"] as! Int
let exports = (layout["modularExports"] as? [[String: Any]]) ?? []
let totalTris = exports.reduce(0) { $0 + (($1["triangles"] as? Int) ?? 0) }

// 1. 2x2 Labeled Blender EEVEE V2.1 Sheet
do {
    let W = 1920, H = 1180
    let pad: CGFloat = 28, headerH: CGFloat = 94
    let c = Canvas(width: W, height: H)

    c.text("ASCEND — CLIFFSIDE BASTION LOBBY V2.2  |  DARK-GOTHIC REVISION & ROBLOX DRAFT", x: pad, topY: 18, size: 28, bold: true)
    c.text(
        String(format: "116×92 studs  •  Gates %.2fs (≤8s)  •  Services %.2fs (≤12s)  •  %d/%d lights  •  %d/%d PBR mats  •  %d modular GLBs (%d tris)",
               maxGate, maxSvc, activeLights, maxLights, sharedMats, maxMats, exports.count, totalTris),
        x: pad, topY: 58, size: 15.5, col: MUTED
    )
    c.fillRounded(CGFloat(W) - 472, 26, 444, 38, radius: 6, fill: color("#2A2136"), stroke: PURPLE, lineWidth: 2)
    c.text("BLENDER EEVEE V2.2 — NOT STUDIO SCREENSHOT", x: CGFloat(W) - 450, topY: 36, size: 13.5, bold: true)

    let panels: [(String, String, String)] = [
        ("01_spawn_eye_level.png", "1. Spawn Eye-Level Vista (z = +32 → -Z)", "Keeper's Waystone framing gothic arches & monumental cloud-veiled Forsaken Tower"),
        ("02_overhead_plan.png", "2. Elevated 3/4 Plan (116 × 92 studs)", "Sculpted cliff crags, recessed gothic parapets, varied turrets & billowing cloud abyss"),
        ("03_portals_and_bays.png", "3. Intact Campaign vs. Fractured Limitless + Dark Cores", "Dimensional dark-core swirling energy, fractured keystone & matte banners"),
        ("04_shop_and_practice.png", "4. Medieval Forge (Left)  •  Practice Yard (Right)", "Gabled slate roof, timber trusses, weapon racks, armor stands & armored dummies"),
    ]
    let cellW = (CGFloat(W) - pad * 3) / 2
    let cellH = (CGFloat(H) - headerH - pad * 3) / 2
    let imgH = cellH - 68

    for (idx, p) in panels.enumerated() {
        let col = CGFloat(idx % 2), row = CGFloat(idx / 2)
        let x0 = pad + col * (cellW + pad)
        let y0 = headerH + pad + row * (cellH + pad)
        c.fillRounded(x0, y0, cellW, cellH, radius: 10, fill: CARD, stroke: BORDER, lineWidth: 2)
        c.image(rendersDir.appendingPathComponent(p.0), x: x0 + 8, topY: y0 + 8, w: cellW - 16, h: imgH - 8)
        c.text(p.1, x: x0 + 16, topY: y0 + imgH + 9, size: 18.5, bold: true)
        c.text(p.2, x: x0 + 16, topY: y0 + imgH + 36, size: 14, col: MUTED)
    }
    try c.save(rendersDir.appendingPathComponent("bastion_v2_blockout_sheet.png"))
}

// 2. Roblox-Native Reference Board & Scale Circulation Diagram
do {
    let W = 1600, H = 960
    let c = Canvas(width: W, height: H)

    c.text("ASCEND BASTION V2.1 — ROBLOX REFERENCE BOARD & MODULAR GLB SPECS", x: 32, topY: 20, size: 28, bold: true)
    c.text("Primary anchors: Dungeon Quest, World // Zero, TDS, Swordburst 3  •  Layout preserved (8/10)  •  Visuals upgraded to Gothic V2.1",
           x: 32, topY: 58, size: 15, col: MUTED)

    let lx: CGFloat = 32, lw: CGFloat = 570
    let refs: [(String, NSColor, String)] = [
        ("Dungeon Quest", AMBER, "Compact loadout-to-dungeon hub: portals ahead, recognizable medieval Forge & armor racks left, Practice Yard right."),
        ("World // Zero", color("#6E85B7"), "Warm-vs-cool stylized fantasy craft, strong central reliquary landmark framing a monumental distant Tower."),
        ("Tower Defense Simulator (TDS)", PURPLE, "Clearly signed themed wings (Campaign / Limitless) with physical adjacent 1–4 pip party bays & off-route overlooks."),
        ("Swordburst 3", CRIMSON, "Layered gothic fortress masonry, pointed arches, varied rooflines, matte heraldic banners & dramatic cliff/cloud vista."),
    ]
    var ry: CGFloat = 104
    for r in refs {
        c.fillRounded(lx, ry, lw, 112, radius: 10, fill: CARD, stroke: BORDER, lineWidth: 2)
        r.1.setFill()
        c.rect(lx, ry + 10, 7, 92).fill()
        c.text(r.0, x: lx + 22, topY: ry + 14, size: 18.5, bold: true)
        c.text(r.2, x: lx + 22, topY: ry + 45, size: 14, col: MUTED, maxWidth: lw - 38)
        ry += 126
    }

    // Palette box
    c.fillRounded(lx, ry + 6, lw, 162, radius: 10, fill: CARD, stroke: BORDER, lineWidth: 2)
    c.text("V2.1 Material Palette (Warm Ashlar, Slate, Oak, Matte Cloth)", x: lx + 20, topY: ry + 18, size: 16.5, bold: true)
    let pal = layout["paletteHexes"] as! [String: String]
    let order = ["flagstoneWarm", "gothicSlate", "cliffRock", "timberOak", "ironForged", "lanternAmber", "campaignPurple", "limitlessCrimson"]
    let shortNames = ["Ashlar", "Slate", "Cliff", "Oak", "Iron", "Amber", "Campaign", "Limitless"]
    for (i, key) in order.enumerated() {
        let hx = pal[key]!
        let col = CGFloat(i % 4), row = CGFloat(i / 4)
        let sx = lx + 20 + col * 136
        let sy = ry + 56 + row * 52
        c.fillRounded(sx, sy, 34, 34, radius: 6, fill: color(hx), stroke: TEXT, lineWidth: 1)
        c.text(shortNames[i], x: sx + 42, topY: sy + 1, size: 12.5, bold: true)
        c.text(hx, x: sx + 42, topY: sy + 18, size: 11.5, col: MUTED)
    }

    // Modular GLB Exports box
    let by = ry + 182
    c.fillRounded(lx, by, lw, 134, radius: 10, fill: CARD, stroke: BORDER, lineWidth: 2)
    c.text("Modular Visual-Overlay Exports (canCollide = false)", x: lx + 20, topY: by + 12, size: 17, bold: true)
    var lineY = by + 40
    for ex in exports.prefix(5) {
        let id = ex["id"] as! String
        let tris = ex["triangles"] as! Int
        let bud = ex["budget"] as! Int
        c.text("•  \(id).glb  —  \(tris) / \(bud) tris", x: lx + 20, topY: lineY, size: 12.5, col: MUTED)
        lineY += 18
    }

    // Right column: Top-down exact scale map
    let rx0: CGFloat = 632, ry0: CGFloat = 104, rw: CGFloat = 936, rh: CGFloat = 824
    c.fillRounded(rx0, ry0, rw, rh, radius: 12, fill: color("#19202E"), stroke: BORDER, lineWidth: 2)
    c.text("Top-Down Scale Map — Preserved 8/10 Layout (North -Z)", x: rx0 + 24, topY: ry0 + 18, size: 18.5, bold: true)

    let cx = rx0 + rw / 2, cy = ry0 + 440
    let scale: CGFloat = 6.2
    func w2c(_ wx: Double, _ wz: Double) -> (CGFloat, CGFloat) {
        return (cx + CGFloat(wx) * scale, cy + CGFloat(wz) * scale)
    }

    let (tx, ty) = w2c(0, -49)
    let tri = NSBezierPath()
    tri.move(to: c.pt(tx, ty - 20))
    tri.line(to: c.pt(tx - 14, ty + 4))
    tri.line(to: c.pt(tx + 14, ty + 4))
    tri.close()
    PURPLE.setFill(); tri.fill()
    TEXT.setStroke(); tri.lineWidth = 1.5; tri.stroke()
    c.text("Forsaken Tower Citadel (0, -118) — Cloud-veiled, non-collidable", x: tx + 22, topY: ty - 14, size: 12.5)

    let pb = layout["playableBounds"] as! [String: Double]
    let (p1x, p1y) = w2c(pb["minX"]!, pb["minZ"]!)
    let (p2x, p2y) = w2c(pb["maxX"]!, pb["maxZ"]!)
    c.fillRounded(p1x, p1y, p2x - p1x, p2y - p1y, radius: 12, fill: color("#2A3140"), stroke: color("#62697A"), lineWidth: 5)

    let (a1x, a1y) = w2c(-11, -34), (a2x, a2y) = w2c(11, 38)
    color("#3B4354").setFill()
    c.rect(a1x, a1y, a2x - a1x, a2y - a1y).fill()
    let (c1x, c1y) = w2c(-38, 8), (c2x, c2y) = w2c(38, 22)
    c.rect(c1x, c1y, c2x - c1x, c2y - c1y).fill()

    let spawnAt = (layout["spawn"] as! [String: Any])["at"] as! [Double]
    let (spx, spy) = w2c(spawnAt[0], spawnAt[1])
    let gates = layout["gates"] as! [[String: Any]]
    for g in gates {
        let at = g["at"] as! [Double]
        let (gx, gy) = w2c(at[0], at[1])
        let col = (g["world"] as! String) == "Tower" ? PURPLE : CRIMSON
        let secs = g["walkTimeSeconds"] as! Double
        c.line(spx, spy, gx, gy, stroke: col, width: 3)
        let mx = (spx + gx) / 2, my = (spy + gy) / 2
        c.fillRounded(mx - 34, my - 12, 68, 24, radius: 5, fill: BG, stroke: col, lineWidth: 2)
        c.text(String(format: "%.2fs", secs), x: mx - 18, topY: my - 8, size: 12, bold: true)
    }

    let services = layout["services"] as! [String: Any]
    for key in ["shop", "practiceYard"] {
        let svc = services[key] as! [String: Any]
        let at = svc["at"] as! [Double]
        let (vx, vy) = w2c(at[0], at[1])
        let secs = svc["walkTimeSeconds"] as! Double
        c.line(spx, spy, vx, vy, stroke: AMBER, width: 2)
        let mx = (spx + vx) / 2, my = (spy + vy) / 2
        c.fillRounded(mx - 30, my - 11, 60, 22, radius: 4, fill: BG, stroke: AMBER, lineWidth: 1.5)
        c.text(String(format: "%.2fs", secs), x: mx - 18, topY: my - 7, size: 11.5, bold: true)
    }

    for g in gates {
        let at = g["at"] as! [Double]
        let col = (g["world"] as! String) == "Tower" ? PURPLE : CRIMSON
        let (ax, ay) = w2c(at[0] - 10, at[1] - 4), (bx, by2) = w2c(at[0] + 10, at[1] + 4)
        c.fillRounded(ax, ay, bx - ax, by2 - ay, radius: 6, fill: col, stroke: TEXT, lineWidth: 2)
        c.text(g["label"] as! String, x: ax + 24, topY: ay + 16, size: 13, bold: true)
    }

    let bayReach = layout["bayReach"] as! Double
    let br = CGFloat(bayReach) * scale
    for bay in (layout["bays"] as! [[String: Any]]) {
        let at = bay["at"] as! [Double]
        let (bx, bby) = w2c(at[0], at[1])
        let col = (bay["world"] as! String) == "Tower" ? PURPLE : CRIMSON
        c.fillOval(cx: bx, topCY: bby, r: br, fill: color("#202636"), stroke: col, lineWidth: 3)
        c.text("\(bay["size"] as! Int)", x: bx - 4, topY: bby - 8, size: 13, bold: true)
    }

    let shop = services["shop"] as! [String: Any]
    let shAt = shop["at"] as! [Double]
    let (shX, shY) = w2c(shAt[0], shAt[1])
    let sr = CGFloat(shop["radius"] as! Double) * scale
    c.fillRounded(shX - sr, shY - sr + 8, sr * 2, sr * 2 - 16, radius: 8, fill: color("#38302A"), stroke: AMBER, lineWidth: 3)
    c.text("SHOP & FORGE", x: shX - 48, topY: shY - 8, size: 12, bold: true)

    let yard = services["practiceYard"] as! [String: Any]
    let yAt = yard["at"] as! [Double]
    let (yx, yy) = w2c(yAt[0], yAt[1])
    let yr = CGFloat(yard["radius"] as! Double) * scale
    c.fillOval(cx: yx, topCY: yy, r: yr, fill: color("#2D333F"), stroke: AMBER, lineWidth: 3)
    c.text("PRACTICE", x: yx - 32, topY: yy - 38, size: 12, bold: true)
    for d in (services["dummies"] as! [[Double]]) {
        let (dx, dy) = w2c(d[0], d[1])
        c.fillOval(cx: dx, topCY: dy, r: 8, fill: AMBER, stroke: BG, lineWidth: 2)
    }

    let ws = layout["centralLandmark"] as! [String: Any]
    let wsAt = ws["at"] as! [Double]
    let (wsX, wsY) = w2c(wsAt[0], wsAt[1])
    let wr = CGFloat(ws["plinthRadius"] as! Double) * scale
    c.fillOval(cx: wsX, topCY: wsY, r: wr, fill: AMBER, stroke: TEXT, lineWidth: 2)
    c.text("Waystone", x: wsX - 30, topY: wsY - wr - 24, size: 12.5, bold: true)
    c.text("(0, 4)", x: wsX - 18, topY: wsY + wr + 6, size: 11.5, col: MUTED)

    for ov in (layout["socialOverlooks"] as! [[String: Any]]) {
        let at = ov["at"] as! [Double]
        let (ox, oy) = w2c(at[0], at[1])
        c.fillRounded(ox - 42, oy - 20, 84, 40, radius: 5, fill: color("#2A3A36"), stroke: MOSS, lineWidth: 2)
        c.text("Overlook", x: ox - 28, topY: oy - 8, size: 12, bold: true)
    }

    c.fillOval(cx: spx, topCY: spy, r: 26, fill: color("#4A5A75"), stroke: TEXT, lineWidth: 3)
    c.text("SPAWN", x: spx - 22, topY: spy - 7, size: 11.5, bold: true)

    c.text("Legend:  ● Purple = Campaign (1–4)   ● Crimson = Limitless (1–4)   ● Amber = Forge / Yard / Waystone   ● Green = Overlooks",
           x: rx0 + 24, topY: ry0 + rh - 34, size: 13, col: MUTED)

    try c.save(rendersDir.appendingPathComponent("bastion_v2_reference_board.png"))
}
