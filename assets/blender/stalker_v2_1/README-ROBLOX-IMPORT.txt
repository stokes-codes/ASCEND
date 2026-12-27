ASCEND: The Forsaken Tower - HollowStalker v2.1 (stalker_v2_1)
Blender polish of stalker_v2 by ASCEND Art & World Builder.
Lean high-detail prototype (Joshua's ART-01 lean-vs-chunky choice is still open).

STATUS: Built and rendered in headless Blender 4.3 only. NOT imported into Roblox
Studio, NOT playtested, NOT committed to GitHub. The renders are Blender Cycles
renders, not Studio screenshots. stalker_v2 files were left untouched.

WHAT CHANGED FROM v2
1. Shoulder gaps closed. Each arm now has a rounded shoulder cap centered near the
   shoulder pivot and tucked inward into the torso (cap inner edge reaches about
   X = +/-0.90, inside the torso shoulder). Front, 3/4, side and silhouette checks
   show no daylight between arm and torso at rest.
2. Hip notch closed. Upper thighs and hip balls are raised into the pelvis, and a
   pelvis bridge fills the crotch notch. Silhouette checks show no daylight there.
3. Stray horizontal spike removed. The backward forearm blade crest (the fin that
   stuck out behind the elbow/forearm in the 3/4 and side views, reaching Y = +0.88)
   and the small elbow crest spike were deleted on BOTH arms, so the forearms match.
4. Chest crystal reshaped and recessed. It is now a narrow, uneven, vertical
   ember-gold shard (about 0.17 x 0.07 x 0.64 studs) sitting inside the rib cavity.
   Its front face is at Y = -0.371; the rib fronts reach about Y = -0.51, so the
   ribs stand in front of it and cage it.
5. The glowing chest object is named Chest (not ChestCore).

SCALE / AXES
- 1 Blender unit = 1 Roblox stud.
- Blender is Z-up; the Stalker faces -Y. Feet rest at Z = 0 (lowest vertex Z = 0.011).
- GLB is exported Y-up (glTF convention). FBX is exported Y-up, -Z forward.
- In Studio's 3D Importer keep scale 1.0 and check the model faces the same way
  as the greybox (greybox front is -Z in Roblox).
- Roblox position from Blender position: (X, Z, -Y).

OBJECTS (7 separate MeshParts, names preserved in .glb / .fbx / .blend)
  Torso, Head, LeftArm, RightArm, LeftLeg, RightLeg, Chest
  stalker_v2_1_Chest.glb / .fbx contain only Chest.

TRIANGLES (evaluated, triangulated)
  Torso 980, Head 602, LeftArm 466, RightArm 466, LeftLeg 430, RightLeg 430,
  Chest 86. Total 3,460 (budget <= 3,500). GLB triangle count matches 3,460.

PIVOTS (object origins, Blender world coords, studs)
  Torso      (0.00,  0.00, 3.00)  torso / pelvis-spine root, root reference height 3
  Head       (0.00, -0.20, 4.50)  neck base
  LeftArm    (-1.45, 0.00, 4.10)  shoulder joint
  RightArm   ( 1.45, 0.00, 4.10)  shoulder joint
  LeftLeg    (-0.43, 0.00, 2.00)  hip joint
  RightLeg   ( 0.43, 0.00, 2.00)  hip joint
  Chest      (0.00, -0.34, 3.48)  shard center (recessed; v2 ChestCore was at Y -0.50)

BOUNDING BOXES (Blender world, studs) and mesh centers
  Part      size X x Y x Z          min                         max                        center
  Torso     2.331 x 1.164 x 3.015   (-1.165, -0.506, 1.700)     ( 1.166, 0.658, 4.715)     ( 0.000,  0.076, 3.207)
  Head      1.688 x 1.736 x 1.448   (-0.844, -0.794, 4.477)     ( 0.844, 0.942, 5.925)     ( 0.000,  0.074, 5.201)
  LeftArm   0.980 x 0.953 x 3.481   (-1.880, -0.553, 1.019)     (-0.900, 0.400, 4.500)     (-1.390, -0.077, 2.759)
  RightArm  0.980 x 0.953 x 3.481   ( 0.900, -0.553, 1.019)     ( 1.880, 0.400, 4.500)     ( 1.390, -0.077, 2.759)
  LeftLeg   0.720 x 0.824 x 2.349   (-0.760, -0.462, 0.011)     (-0.040, 0.361, 2.360)     (-0.400, -0.051, 1.185)
  RightLeg  0.720 x 0.824 x 2.349   ( 0.040, -0.462, 0.011)     ( 0.760, 0.361, 2.360)     ( 0.400, -0.051, 1.185)
  Chest     0.175 x 0.074 x 0.640   (-0.087, -0.371, 3.160)     ( 0.087, -0.297, 3.800)     ( 0.000, -0.334, 3.480)

PIVOT OFFSETS FOR StalkerBody.luau
  IMPORTANT CAVEAT: StalkerBody.luau welds each greybox part by its CENTER.
  These meshes use JOINT pivots, so they will NOT drop in without an offset.
  The implementer must either (a) set each MeshPart pivot / weld so the joint
  lands where the greybox joint is, or (b) re-origin the meshes to part centers.
  Offset = mesh center minus joint pivot, in Roblox axes (X, Y up, Z), studs:
    Torso     center - pivot = ( 0.000,  0.207, -0.076)
    Head      center - pivot = ( 0.000,  0.701, -0.274)
    LeftArm   center - pivot = ( 0.060, -1.341,  0.077)
    RightArm  center - pivot = (-0.060, -1.341,  0.077)
    LeftLeg   center - pivot = ( 0.030, -0.815,  0.051)
    RightLeg  center - pivot = (-0.030, -0.815,  0.051)
    Chest     center - pivot = ( 0.000,  0.000, -0.006)   (pivot is the shard center)
  Greybox reference sizes were Torso ~2x2.4x1, Head ~1.1x1.2x1.1,
  arms ~0.7x3x0.7, legs ~0.75x2x0.9, chest ~0.7x0.7x0.2. The sculpted bounds
  above are larger because of shoulder caps, horns, claws and the tucked joints.
  Keep collision on the existing greybox parts or simple hulls; the art meshes
  should be visual only so hitboxes and arena logic stay unchanged.

POSE CLEARANCE (Blender BVH check using StalkerPose.luau pose values)
  Idle, StalkerSwipe (arm spread 70), StalkerLunge, StalkerRecover (arm raise 80)
  and Stagger (leg spread 37) were applied.
  Arms still overlap the torso in every pose (Swipe overlap triangle pairs:
  LeftArm 12, RightArm 14), so the shoulder joint stays connected while spreading.
  Legs still overlap the torso in Stagger. Head does not hit the arms.
  Rest-pose leg/torso overlap depth is about 0.08 studs.
  Stagger lowest foot Z = -0.094 (slightly below the floor plane, from the pose
  sink in the check, not from a mesh change). Not verified in Studio.

MATERIALS
  StalkerPBR  - body, uses the 4 baked maps
  Forearm     - forearm, gauntlet and claw faces on LeftArm/RightArm, same 4 maps,
                kept as its own slot so code can tint or glow the forearms gold
                during the StalkerSwipe wind-up
  EmberEyes   - narrow emissive eye slits (no texture). In Studio set Material = Neon,
                Color about #FFB347
  EmberCore   - Chest only. In Studio set Material = Neon, Color about #FFB040
                (or #EBC86E to match the tell gold if preferred).

SURFACEAPPEARANCE SETUP (body MeshParts)
  1. Import exports/stalker_v2_1.glb with the 3D Importer. The GLB embeds the baked
     maps (Color, Normal, and a packed metallic-roughness image). The FBX copies
     textures beside it, so prefer the GLB, or upload the PNGs separately.
  2. Upload textures/stalker_v2_1_Color.png, stalker_v2_1_Normal.png,
     stalker_v2_1_Roughness.png and stalker_v2_1_Metalness.png as Images.
  3. For each body MeshPart (Torso, Head, LeftArm, RightArm, LeftLeg, RightLeg) add a
     SurfaceAppearance and set:
       ColorMap     = stalker_v2_1_Color
       NormalMap    = stalker_v2_1_Normal   (OpenGL tangent space, +Y up, as Roblox expects)
       RoughnessMap = stalker_v2_1_Roughness
       MetalnessMap = stalker_v2_1_Metalness
     AlphaMode = Overlay or Opaque. Leave MeshPart.Color white unless tinting forearms.
  4. Chest: no SurfaceAppearance, Material = Neon. Rename is already Chest.

PBR MAP CHECK (1024x1024, occupied UV texels, 0-1)
  Color      mean RGB about (0.207, 0.188, 0.193); dark obsidian/ash, not blank
  Normal     mean about (0.502, 0.501, 0.943); tangent-space, blue dominant
  Roughness  occupied 0.012-0.863; non-metal mean 0.819 (body target 0.75-0.90)
             metal-accent mean 0.429 (accent target 0.35-0.50)
             a small dark set (~0.4% of occupied texels) falls below those bands
  Metalness  occupied 0.000-0.792; body near 0, bronze/iron accents higher

FILES
  exports/stalker_v2_1.glb, .fbx, .blend (textures packed in the .blend)
  exports/stalker_v2_1_Chest.glb, .fbx
  textures/stalker_v2_1_Color.png, _Normal.png, _Roughness.png, _Metalness.png
  renders/stalker_v2_1_preview.png, stalker_v2_1_sheet.png (1280x720 Blender renders)
  scripts/build_stalker_v2_1.py, bake_stalker_v2_1.py, export_render_v2_1.py, pose_check.py
