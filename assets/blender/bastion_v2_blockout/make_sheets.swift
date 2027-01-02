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
let MOSS = color("#4B6352")

// Use unflipped AppKit NSGraphicsContext coordinates so ALL text and images draw upright!
// Convert top-down coordinates via topRect() / topY().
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
        print("[ART-17] Saved \(url.path)")
    }
}

let budgets = layout["budgets"] as! [String: Any]
let maxGate = budgets["maxGateWalkSeconds"] as! Double
let maxSvc = budgets["maxServiceWalkSeconds"] as! Double
let activeLights = budgets["activeLights"] as! Int
let maxLights = budgets["maxLights"] as! Int
let sharedMats = budgets["sharedMaterials"] as! Int
let maxMats = budgets["maxSharedMaterials"] as! Int

// 1. 2x2 Labeled Blender EEVEE Blockout Sheet
do {
    let W = 1920, H = 1180
    let pad: CGFloat = 28, headerH: CGFloat = 94
    let c = Canvas(width: W, height: H)

    c.text("ASCEND — CLIFFSIDE BASTION LOBBY V2  |  BLENDER EEVEE BLOCKOUT", x: pad, topY: 18, size: 30, bold: true)
    c.text(
        String(format: "116 × 92 studs  •  Gates %.2fs (target ≤ 8s)  •  Services %.2fs (target ≤ 12s)  •  %d/%d lights  •  %d/%d materials  •  Step-free",
               maxGate, maxSvc, activeLights, maxLights, sharedMats, maxMats),
        x: pad, topY: 58, size: 16.5, col: MUTED
    )
    c.fillRounded(CGFloat(W) - 472, 26, 444, 38, radius: 6, fill: color("#2A2136"), stroke: PURPLE, lineWidth: 2)
    c.text("BLENDER EEVEE BLOCKOUT — NOT STUDIO SCREENSHOT", x: CGFloat(W) - 456, topY: 36, size: 13.5, bold: true)

    let panels: [(String, String, String)] = [
        ("01_spawn_eye_level.png", "1. Spawn Eye-Level Vista (z = +32 → -Z)", "Unobstructed avenue framing Waystone, both gates & Forsaken Tower"),
        ("02_overhead_plan.png", "2. Elevated 3/4 Plan (116 × 92 studs)", "Compact gothic bastion above cloud sea — zero flat empty square"),
        ("03_portals_and_bays.png", "3. Campaign & Limitless Gatehouses + 8 Party Bays", "Purple Campaign (left) & crimson Limitless (right), 1–4 pip bays"),
        ("04_shop_and_practice.png", "4. Shop & Forge (Left)  •  Practice Yard (Right)", "Both service alcoves 2.49s from spawn along cross avenue"),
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

// 2. Roblox-Native Reference Board & Exact Scale Circulation Diagram
do {
    let W = 1600, H = 960
    let c = Canvas(width: W, height: H)

    c.text("ASCEND BASTION V2 — ROBLOX REFERENCE BOARD & CIRCULATION DIAGRAM", x: 32, topY: 20, size: 28, bold: true)
    c.text("Primary anchors: proven Roblox game lobbies  •  Walk times computed at 16 studs/s  •  Scale 1:1 from bastion_v2_layout.json",
           x: 32, topY: 58, size: 15, col: MUTED)

    let lx: CGFloat = 32, lw: CGFloat = 570
    let refs: [(String, NSColor, String)] = [
        ("Tower Defense Simulator (TDS)", PURPLE, "Central spawn fans straight to clearly signed themed wings with physical adjacent matchmaking bays & party-size markers."),
        ("Dungeon Quest", AMBER, "Tight gear-to-run loop: portals straight ahead, Shop / Forge immediately left, Practice Yard immediately right."),
        ("World // Zero", color("#6E85B7"), "Strong central landmark anchors orientation & sightlines toward distant horizon towers; chunky stylized gothic stalls."),
        ("DOORS", CRIMSON, "Crisp, readable rectangular sightlines so every party entrance & status light reads instantly from spawn — zero maze."),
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
    c.text("Approved Palette (Zero Banned Yellow-Gold Hexes)", x: lx + 20, topY: ry + 18, size: 17.5, bold: true)
    let pal = layout["paletteHexes"] as! [String: String]
    let order = ["slatePrimary", "slateDeep", "flagstoneLight", "ironDark", "lanternAmber", "campaignPurple", "limitlessCrimson", "mossAccent"]
    let shortNames = ["Slate", "Deep", "Flagstone", "Iron", "Amber", "Purple", "Crimson", "Moss"]
    for (i, key) in order.enumerated() {
        let hx = pal[key]!
        let col = CGFloat(i % 4), row = CGFloat(i / 4)
        let sx = lx + 20 + col * 136
        let sy = ry + 56 + row * 52
        c.fillRounded(sx, sy, 34, 34, radius: 6, fill: color(hx), stroke: TEXT, lineWidth: 1)
        c.text(shortNames[i], x: sx + 42, topY: sy + 1, size: 12.5, bold: true)
        c.text(hx, x: sx + 42, topY: sy + 18, size: 11.5, col: MUTED)
    }

    // Budgets box
    let by = ry + 182
    c.fillRounded(lx, by, lw, 134, radius: 10, fill: CARD, stroke: BORDER, lineWidth: 2)
    c.text("Verified Budgets & Safety Rules", x: lx + 20, topY: by + 14, size: 17.5, bold: true)
    c.text("•  Playable terrace: 116 × 92 studs (step-free, parapet 4.5 studs)", x: lx + 20, topY: by + 48, size: 13.5, col: MUTED)
    c.text("•  Central avenue: 22 studs  •  Branch aisles: ≥ 14 studs (20 players)", x: lx + 20, topY: by + 73, size: 13.5, col: MUTED)
    c.text("•  Lights: \(activeLights)/\(maxLights) max  •  Materials: \(sharedMats)/\(maxMats) max  •  Distant collide: false", x: lx + 20, topY: by + 98, size: 13.5, col: MUTED)

    // Right column: Top-down exact scale map
    let rx0: CGFloat = 632, ry0: CGFloat = 104, rw: CGFloat = 936, rh: CGFloat = 824
    c.fillRounded(rx0, ry0, rw, rh, radius: 12, fill: color("#19202E"), stroke: BORDER, lineWidth: 2)
    c.text("Top-Down Scale Map — North (-Z) Faces Forsaken Tower", x: rx0 + 24, topY: ry0 + 18, size: 18.5, bold: true)

    let cx = rx0 + rw / 2, cy = ry0 + 440
    let scale: CGFloat = 6.2
    func w2c(_ wx: Double, _ wz: Double) -> (CGFloat, CGFloat) {
        return (cx + CGFloat(wx) * scale, cy + CGFloat(wz) * scale)
    }

    // Tower spire arrow
    let (tx, ty) = w2c(0, -49)
    let tri = NSBezierPath()
    tri.move(to: c.pt(tx, ty - 20))
    tri.line(to: c.pt(tx - 14, ty + 4))
    tri.line(to: c.pt(tx + 14, ty + 4))
    tri.close()
    PURPLE.setFill(); tri.fill()
    TEXT.setStroke(); tri.lineWidth = 1.5; tri.stroke()
    c.text("Forsaken Tower Spire (0, -110) — non-collidable", x: tx + 22, topY: ty - 14, size: 13)

    // Playable terrace
    let pb = layout["playableBounds"] as! [String: Double]
    let (p1x, p1y) = w2c(pb["minX"]!, pb["minZ"]!)
    let (p2x, p2y) = w2c(pb["maxX"]!, pb["maxZ"]!)
    c.fillRounded(p1x, p1y, p2x - p1x, p2y - p1y, radius: 12, fill: color("#2A3140"), stroke: color("#62697A"), lineWidth: 5)

    // Central avenue + cross avenue
    let (a1x, a1y) = w2c(-11, -34), (a2x, a2y) = w2c(11, 38)
    color("#3B4354").setFill()
    c.rect(a1x, a1y, a2x - a1x, a2y - a1y).fill()
    let (c1x, c1y) = w2c(-38, 8), (c2x, c2y) = w2c(38, 22)
    c.rect(c1x, c1y, c2x - c1x, c2y - c1y).fill()

    // Spawn sightlines + walk time pills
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

    // Service walk lines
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

    // Gate boxes
    for g in gates {
        let at = g["at"] as! [Double]
        let col = (g["world"] as! String) == "Tower" ? PURPLE : CRIMSON
        let (ax, ay) = w2c(at[0] - 10, at[1] - 4), (bx, by2) = w2c(at[0] + 10, at[1] + 4)
        c.fillRounded(ax, ay, bx - ax, by2 - ay, radius: 6, fill: col, stroke: TEXT, lineWidth: 2)
        c.text(g["label"] as! String, x: ax + 24, topY: ay + 16, size: 13, bold: true)
    }

    // 8 party bays
    let bayReach = layout["bayReach"] as! Double
    let br = CGFloat(bayReach) * scale
    let bays = layout["bays"] as! [[String: Any]]
    for bay in bays {
        let at = bay["at"] as! [Double]
        let (bx, bby) = w2c(at[0], at[1])
        let col = (bay["world"] as! String) == "Tower" ? PURPLE : CRIMSON
        c.fillOval(cx: bx, topCY: bby, r: br, fill: color("#202636"), stroke: col, lineWidth: 3)
        c.text("\(bay["size"] as! Int)", x: bx - 4, topY: bby - 8, size: 13, bold: true)
    }

    // Shop & Practice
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

    // Waystone (label centered cleanly ABOVE the circle — zero pill overlap!)
    let ws = layout["centralLandmark"] as! [String: Any]
    let wsAt = ws["at"] as! [Double]
    let (wsX, wsY) = w2c(wsAt[0], wsAt[1])
    let wr = CGFloat(ws["plinthRadius"] as! Double) * scale
    c.fillOval(cx: wsX, topCY: wsY, r: wr, fill: AMBER, stroke: TEXT, lineWidth: 2)
    c.text("Waystone", x: wsX - 30, topY: wsY - wr - 24, size: 12.5, bold: true)
    c.text("(0, 4)", x: wsX - 18, topY: wsY + wr + 6, size: 11.5, col: MUTED)

    // Overlooks
    for ov in (layout["socialOverlooks"] as! [[String: Any]]) {
        let at = ov["at"] as! [Double]
        let (ox, oy) = w2c(at[0], at[1])
        c.fillRounded(ox - 42, oy - 20, 84, 40, radius: 5, fill: color("#2A3A36"), stroke: MOSS, lineWidth: 2)
        c.text("Overlook", x: ox - 28, topY: oy - 8, size: 12, bold: true)
    }

    // Spawn circle
    c.fillOval(cx: spx, topCY: spy, r: 26, fill: color("#4A5A75"), stroke: TEXT, lineWidth: 3)
    c.text("SPAWN", x: spx - 22, topY: spy - 7, size: 11.5, bold: true)

    c.text("Legend:  ● Purple = Campaign (1–4)   ● Crimson = Limitless (1–4)   ● Amber = Services / Waystone   ● Green = Social Overlooks",
           x: rx0 + 24, topY: ry0 + rh - 34, size: 13, col: MUTED)

    try c.save(rendersDir.appendingPathComponent("bastion_v2_reference_board.png"))
}
