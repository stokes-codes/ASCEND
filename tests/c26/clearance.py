"""Offline placement checks for #101 and #104. Positions in Roblox studs."""
from math import cos, sin, radians, hypot

# Snapshot of #101 278a0e3 and #104 37d43af including the Floor 2 alternatives.
SLOTS = {
    "muted_nave_v1": [(-6,0,14), (6,0,14), (-8,2,-35), (6,2,-35),
                      (-6,0,-14), (6,0,-14), (-6,0,25), (6,0,25), (0,0,36)],
    "reliquary_span_v1": [(-22,0,0), (22,0,0), (0,0,0)],
    "hollow_choir_v1": [(-5,0,17), (5,0,17), (-28,3,0), (28,3,0), (0,0,-12)],
    "sentinel_well_v1": [(0,0,-18)],
}


def clearance(proxies, feet):
    """Nearest horizontal obstacle above the feet, plus flat support margin."""
    x, y, z = feet
    support = float("-inf")
    nearest = (float("inf"), "")
    for p in proxies:
        cx, cy, cz = p["centerRoblox"]
        sx, sy, sz = p["sizeRoblox"]
        shape = p.get("shape", "box")
        angle = radians(float(shape[8:])) if shape.startswith("box_rot_") else 0
        # Undo Blender Z rotation after the (X,Z,-Y) axis conversion.
        dx = abs((x-cx)*cos(angle) - (z-cz)*sin(angle)) - sx/2
        dz = abs((x-cx)*sin(angle) + (z-cz)*cos(angle)) - sz/2
        top = cy + sy/2
        if abs(top-y) < .001 and shape == "box":
            support = max(support, min(-dx, -dz))
        elif top > y and cy-sy/2 < y+6:
            # Ramp bounding boxes are conservative. No spawn may sit on a slope.
            nearest = min(nearest, (hypot(max(0, dx), max(0, dz)), p["name"]))
    return support, nearest


def check_slots(manifest):
    proxies = manifest["collisionProxies"]
    for feet in SLOTS[manifest["assetId"]]:
        support, (space, obstacle) = clearance(proxies, feet)
        if support < 3 or space < 3:
            raise ValueError(f"{feet}: support {support:.2f}, gap {space:.2f} to {obstacle}")
