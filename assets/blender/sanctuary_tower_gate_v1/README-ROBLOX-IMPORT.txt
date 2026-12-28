ASCEND: The Forsaken Tower - Sanctuary Tower Gate v1 (sanctuary_tower_gate_v1)
Built in headless Blender 4.3 by ASCEND Art & World Builder.

STATUS: Built, UV-unwrapped, baked and rendered in headless Blender only.
NOT imported into Roblox Studio, NOT playtested, NOT committed to GitHub.
The renders are Blender Cycles renders, not Studio screenshots.

TRIANGLE COUNT
  2,342 triangles (budget <= 2,500). One mesh object: sanctuary_tower_gate_v1.
  Two material slots share the same four maps: GateSlate and GateGold.

SCALE / AXES
  1 Blender unit = 1 Roblox stud.
  Blender is Z-up. Local gate origin is bottom-center (0, 0, 0), object location (0, 0, 0), scale 1.
  The player-facing front of the gate is -Y in Blender.
  GLB is exported Y-up (glTF). Verified GLB bounds, studs:
    X [-5.970, 5.970]   width 11.940
    Y [0.000, 17.820]   height 17.820   (Y is up)
    Z [-1.050, 1.120]   depth 2.170
  FBX is exported with axis_up Y, axis_forward -Z. Blender's FBX importer converts
  back to Z-up and reports the same stud bounds: X +/-5.970, Y [-1.120, 1.050], Z [0, 17.820].
  In Studio's 3D Importer keep scale 1.0.

DIMENSIONS (studs, local gate coordinates)
  Overall width            11.940   (includes side pinnacles; greybox lintel is 9.5 wide)
  Overall depth             2.170   (within the ~1.5-2.2 north-wall thickness)
  Overall height           17.820   (crown, within the ~16-18 allowance)
  Greybox posts            1.5 x 11 x 1.5, centers X = +/-4, inner faces X = +/-3.25
  Greybox lintel           9.5 x 1.5 x 1.5, bottom Y = 10.95, top Y = 12.45
  Clear opening width       6.500   between the post inner faces (X = -3.25 to +3.25)
  Post center-to-center     8.000   (the "8-stud opening" phrasing is this spacing, not the clear gap)
  Clear opening height     10.950   floor to lintel bottom
  Checked: 0 triangles enter the volume |X| < 3.25 and Z < 10.95.
  Lowest geometry on the centerline is the lintel bottom at Z = 10.95.
  Decorative arch, pinnacles, crest and finials sit above the lintel.
  Pier bases, capitals and front trim project outward or forward, not inward past X = +/-3.25.
  Mesh is manifold (0 non-manifold edges).

VISUAL
  Weathered dark slate around #26242A, tarnished gold trim around #C4963E.
  Pointed gothic arch crown, side pinnacles, apex finial, crest medallion,
  gold archivolt rib, capital bands, and small carved gold rune marks on the piers.
  No emissive materials and no combat-tell gold (#EBC86E).

PBR MAPS (1024 x 1024 PNG)
  textures/sanctuary_tower_gate_v1_Color.png
  textures/sanctuary_tower_gate_v1_Normal.png      OpenGL tangent space, +Y up
  textures/sanctuary_tower_gate_v1_Roughness.png
  textures/sanctuary_tower_gate_v1_Metalness.png
  UV atlas: coverage 41.7% of the 1024 map, 0 overlapping pixels, 0 triangles outside 0-1.
  Measured on UV-covered texels:
    Slate color mean RGB (38, 36, 43), near #26242A
    Gold color mean RGB (166, 133, 69), tarnished relative to #C4963E (196, 150, 62)
    Slate roughness mean 0.854, p5-p95 0.835-0.902 (target 0.78-0.92)
    Gold roughness 0.396-0.463 (target 0.35-0.50)
    Slate metalness mean 0.020 (max 0.031)
    Gold metalness mean 0.733, p5-p95 0.667-0.765 (target 0.65-0.85; a few crack texels dip to 0.56)
    Normal is non-flat: blue-channel median about 252, with stone grain and course relief

SURFACEAPPEARANCE SETUP
  1. Import exports/sanctuary_tower_gate_v1.glb with the 3D Importer.
     Color, Normal, and a packed metallic-roughness image are embedded in the GLB.
     The FBX embeds copies under exports/sanctuary_tower_gate_v1.fbm/. Prefer the GLB,
     or upload the four PNGs separately.
  2. Upload the four PNGs as Images in Asset Manager if the importer does not assign them.
  3. On the imported MeshPart add a SurfaceAppearance:
       ColorMap     = sanctuary_tower_gate_v1_Color
       NormalMap    = sanctuary_tower_gate_v1_Normal
       RoughnessMap = sanctuary_tower_gate_v1_Roughness
       MetalnessMap = sanctuary_tower_gate_v1_Metalness
     AlphaMode = Opaque. Leave MeshPart.Color white.
  4. Do not set Material = Neon. This gate is not a light source and must not read as a tell.

PLACEMENT
  Sanctuary origin is (0, 100, 0). The greybox Tower Gate is on the north wall:
    posts at origin + (+/-4, 5.5, -19), lintel at origin + (0, 11.7, -19).
  Place this mesh so its bottom-center pivot sits at origin + (0, 0, -19),
  with the front (-Y in Blender, which becomes +Z or -Z depending on importer yaw)
  facing south toward the spawn pad. Rotate 180 degrees about Y if the carved front faces the wall.
  Keep the existing greybox TowerGate parts for collision. Either:
    (a) leave them visible only if you want the gold greybox, otherwise set their
        Transparency = 1 and keep CanCollide = true, and parent this mesh as a
        non-colliding visual overlay (CanCollide = false, CanQuery = false, CanTouch = false), or
    (b) use the mesh as visual only and do not delete or resize the greybox parts.
  Do not change post size, lintel size, the clear opening, or collision bounds.
  The crown rises to 17.82 studs, slightly above the 16-stud north wall. It is decorative
  and must stay non-colliding. It stays within about 2.17 studs of depth.

FILES
  exports/sanctuary_tower_gate_v1.glb
  exports/sanctuary_tower_gate_v1.fbx
  exports/sanctuary_tower_gate_v1.blend   (textures packed)
  textures/sanctuary_tower_gate_v1_Color.png
  textures/sanctuary_tower_gate_v1_Normal.png
  textures/sanctuary_tower_gate_v1_Roughness.png
  textures/sanctuary_tower_gate_v1_Metalness.png
  renders/sanctuary_tower_gate_v1_preview.png   1280x720 Cycles
  renders/sanctuary_tower_gate_v1_sheet.png     1280x720 front + side + silhouette
  scripts/ build, bake, export/render, clearance check
