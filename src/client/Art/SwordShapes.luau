--!strict
-- The swords as plain boxes, in studs. The hand holds the sword at zero and the blade goes up along Y.
-- Stand-ins until Gemini's models may be uploaded. Never the yellow of an enemy warning.
-- One box: x, y, z, width (thin), height, depth (the cutting edge looks along -Z), paint, tilt in degrees.
export type Box = { any }
export type Paint = { r: number, g: number, b: number, material: string }
export type Shape = { boxes: { Box }, paints: { [string]: Paint }, length: number }

local function paint(r: number, g: number, b: number, material: string): Paint
    return { r = r, g = g, b = b, material = material }
end

local function shape(boxes: { Box }, paints: { [string]: Paint }): Shape
    local length = 0
    for _, box in boxes do
        length = math.max(length, box[2] + box[5] / 2)
    end
    return { boxes = boxes, paints = paints, length = length }
end

local shapes: { [string]: Shape } = {
    -- A short, broad blade with an ember line.
    cinder_edge = shape({
        { 0, 0, 0, 0.2, 1, 0.2, "grip" }, { 0, -0.58, 0, 0.3, 0.2, 0.3, "trim" },
        { 0, 0.58, 0, 0.26, 0.2, 1.05, "trim" },
        { 0, 1.7, 0, 0.12, 2.1, 0.5, "blade" }, { 0, 1.7, 0, 0.15, 1.9, 0.09, "glow" },
        { 0, 2.8, 0, 0.1, 0.36, 0.36, "blade", 45 },
    }, {
        grip = paint(44, 34, 34, "Fabric"), trim = paint(98, 74, 62, "CorrodedMetal"),
        blade = paint(92, 88, 98, "Metal"), glow = paint(214, 74, 48, "Neon"),
    }),
    -- A straight knight's sword with a violet stone.
    keepers_oath = shape({
        { 0, 0, 0, 0.2, 1.1, 0.2, "grip" }, { 0, -0.66, 0, 0.3, 0.3, 0.3, "glow", 45 },
        { 0, 0.62, 0, 0.26, 0.18, 1.5, "trim" }, { 0, 0.62, 0.78, 0.3, 0.34, 0.16, "trim" },
        { 0, 0.62, -0.78, 0.3, 0.34, 0.16, "trim" }, { 0, 0.62, 0, 0.32, 0.28, 0.28, "glow", 45 },
        { 0, 2.06, 0, 0.12, 2.7, 0.42, "blade" }, { 0, 2, 0, 0.15, 2.5, 0.07, "trim" },
        { 0, 3.46, 0, 0.1, 0.3, 0.3, "blade", 45 },
    }, {
        grip = paint(50, 42, 66, "Fabric"), trim = paint(146, 160, 178, "Metal"),
        blade = paint(196, 202, 216, "Metal"), glow = paint(168, 112, 232, "Neon"),
    }),
    -- A long dark fang with teeth along the back.
    hollowfang = shape({
        { 0, 0, 0, 0.22, 1.3, 0.22, "grip" }, { 0, -0.78, 0, 0.34, 0.34, 0.34, "trim", 45 },
        { 0, 0.76, -0.3, 0.28, 0.24, 0.9, "trim", 24 }, { 0, 0.76, 0.3, 0.28, 0.24, 0.9, "trim", -24 },
        { 0, 2.3, 0, 0.16, 3, 0.56, "blade" }, { 0, 2.3, -0.26, 0.18, 2.8, 0.08, "glow" },
        { 0, 1.6, 0.3, 0.12, 0.34, 0.34, "blade", 45 }, { 0, 2.3, 0.3, 0.12, 0.34, 0.34, "blade", 45 },
        { 0, 3, 0.3, 0.12, 0.34, 0.34, "blade", 45 }, { 0, 3.86, -0.12, 0.12, 0.7, 0.36, "blade", 20 },
    }, {
        grip = paint(30, 27, 38, "Fabric"), trim = paint(90, 85, 104, "Metal"),
        blade = paint(46, 42, 58, "Metal"), glow = paint(120, 160, 255, "Neon"),
    }),
    -- A slab of dressed stone that gets wider towards the end, like a keystone, with light in its seams.
    vaultsplitter = shape({
        { 0, 0, 0, 0.24, 1.5, 0.24, "grip" }, { 0, -0.88, 0, 0.4, 0.34, 0.46, "trim" }, { 0, -0.88, 0, 0.44, 0.1, 0.5, "glow" },
        { 0, 0.86, 0, 0.36, 0.3, 1.3, "trim" }, { 0, 1.06, 0.56, 0.3, 0.42, 0.22, "trim", -14 }, { 0, 1.06, -0.56, 0.3, 0.42, 0.22, "trim", 14 },
        { 0, 1.62, 0, 0.2, 1.2, 0.62, "blade" }, { 0, 2.24, 0, 0.23, 0.08, 0.66, "glow" },
        { 0, 2.82, 0, 0.2, 1.1, 0.76, "blade" }, { 0, 3.4, 0, 0.23, 0.08, 0.8, "glow" },
        { 0, 3.96, 0, 0.2, 1.06, 0.92, "blade" }, { 0, 3, -0.43, 0.1, 2.9, 0.1, "trim", -3 },
        { 0, 4.52, 0.2, 0.16, 0.3, 0.44, "blade", 28 }, { 0, 4.52, -0.2, 0.16, 0.3, 0.44, "blade", -28 },
    }, {
        grip = paint(38, 42, 54, "Fabric"), trim = paint(120, 132, 150, "Metal"),
        blade = paint(64, 72, 88, "Slate"), glow = paint(64, 200, 255, "Neon"),
    }),
    -- Tall, thin and pale. Its guard is a crown somebody broke in two, and the middle of the blade is open and lit.
    crownless = shape({
        { 0, 0, 0, 0.18, 1.5, 0.2, "grip" }, { 0, -0.86, 0, 0.26, 0.26, 0.26, "glow", 45 }, { 0, -0.7, 0, 0.28, 0.1, 0.34, "trim" },
        { 0, 0.84, 0, 0.3, 0.16, 1.5, "trim" },
        { 0, 1.16, 0.7, 0.16, 0.6, 0.16, "trim", 10 }, { 0, 1.08, 0.44, 0.16, 0.42, 0.14, "trim", 4 },
        { 0, 1.16, -0.7, 0.16, 0.6, 0.16, "trim", -10 }, { 0, 1.08, -0.44, 0.16, 0.42, 0.14, "trim", -4 },
        { 0, 2.5, 0.17, 0.11, 3.2, 0.16, "blade" }, { 0, 2.5, -0.17, 0.11, 3.2, 0.16, "blade" }, { 0, 2.4, 0, 0.07, 2.9, 0.14, "glow" },
        { 0, 4.28, 0, 0.11, 0.6, 0.42, "blade" }, { 0, 4.62, 0, 0.1, 0.42, 0.42, "blade", 45 }, { 0, 4.86, 0, 0.08, 0.4, 0.16, "blade" },
    }, {
        grip = paint(46, 30, 42, "Fabric"), trim = paint(112, 104, 126, "Metal"),
        blade = paint(222, 218, 232, "Metal"), glow = paint(255, 60, 150, "Neon"),
    }),
}

return table.freeze({ shapes = table.freeze(shapes) })
