ASCEND: The Forsaken Tower - Hooded Sanctuary Keeper (keeper_npc_v1)
Static visual prototype by ASCEND Art & World Builder.

STATUS
Built and rendered in headless Blender 4.3 only. NOT imported into Roblox Studio,
NOT playtested, and NOT committed to GitHub. The preview and sheet are Blender
Cycles renders that use the baked PBR maps, not Studio screenshots.
Static visual prototype only: no rig, no ProximityPrompt, no remotes, no gameplay
logic. Joshua's ART-01 choice between keeping the purple marker and using a hooded
Keeper is still open.

WHAT IT IS
Tall, solemn hooded Keeper. Dark-slate / charcoal cloak with vertical folds, a
layered shoulder mantle, a deep shadowed hood with no face, tarnished-gold trim
on the hood edge, stole, cuffs and hem, a small mantle clasp, and a gothic
lantern held at the waist. The lantern glass is a separate mesh, LanternCore.
It reads as an upright robed NPC, not the hunched, clawed HollowStalker.

SCALE / AXES
- 1 Blender unit = 1 Roblox stud.
- Blender is Z-up. The Keeper faces -Y (the lantern is on the -Y side).
- Local origin is bottom-center on the floor: lowest vertex Z = 0.000.
- GLB is exported Y-up. FBX is exported Y-up, -Z forward.
- GLB position bounds confirm the axis conversion: X -0.960..0.960,
  Y (up) 0.000..5.986, Z -0.925..0.925.
- In Studio's 3D Importer keep scale 1.0.

VERIFIED DIMENSIONS (Blender world, studs)
  Combined bounds:
    X  -0.960 ..  0.960   width  1.920   (limit <= 2.0)
    Y  -0.925 ..  0.925   depth  1.850   (limit <= 2.0)
    Z   0.000 ..  5.986   height 5.986   (target about 5.8-6.0)
  Keeper mesh:      1.920 x 1.850 x 5.986
  LanternCore mesh: 0.217 x 0.250 x 0.470, sitting at
                    X -0.108..0.108, Y -0.835..-0.585, Z 2.380..2.850
  Fits inside the existing 2 x 6 x 2 purple Sanctuary Keeper marker.

TRIANGLES (evaluated, triangulated)
  Keeper       2,385
  LanternCore     56
  Total        2,441   (budget <= 2,500)
  GLB triangle count matches 2,441.

OBJECTS
  Keeper       one mesh, one material slot: KeeperPBR
  LanternCore  separate mesh, material slot: LanternCore
  Both origins are at (0, 0, 0).

TEXTURES (1024 x 1024 PNG, one shared atlas for Keeper + LanternCore)
  textures/keeper_npc_v1_Color.png
  textures/keeper_npc_v1_Normal.png
  textures/keeper_npc_v1_Roughness.png
  textures/keeper_npc_v1_Metalness.png
  textures/_keeper_npc_v1_Height.png is the intermediate height bake used to
  derive the normal map. Do not upload it as a SurfaceAppearance map.

UV CHECK
  Atlas coverage 0.499, triangles outside 0-1 UV: 0, overlap pixels: 95
  (a very small overlap, about 0.01% of the atlas).

PBR MAP CHECK (occupied texels, values 0-1 unless noted)
  Color      occupied mean RGB 8-bit (53.5, 47.3, 46.5); fabric mean about
             (39.8, 37.6, 44.1), dark slate/charcoal. Gold median 8-bit
             (152, 117, 57), tarnished gold near #C4963E. Not blank.
  Normal     occupied mean (0.500, 0.501, 0.965), blue dominant, tangent space.
             OpenGL convention (+Y up), which is what Roblox expects.
             Note: thin gold-trim islands show some cross-band normal variation
             from the height-to-normal conversion. It reads as slight speckle
             on the trim in close renders, not as a broken map.
  Roughness  occupied range 0.004-0.961, median 0.878.
             Fabric percentiles 1/50/99: 0.871 / 0.878 / 0.961 (target 0.82-0.94;
             the high tail is the near-black hood void at about 0.96).
             Gold percentiles 5/50/95: 0.412 / 0.431 / 0.447 (target 0.35-0.50).
             A few edge texels fall outside those bands.
  Metalness  occupied range 0.000-0.800. Fabric near 0.
             Gold percentiles 5/50/95: 0.729 / 0.753 / 0.776 (target 0.65-0.85).

SURFACEAPPEARANCE SETUP
  1. Import exports/keeper_npc_v1.glb with the 3D Importer. The GLB embeds the
     baked maps: Color, Normal, and one packed metallic-roughness image.
     The FBX embeds copies of the textures; prefer the GLB, or upload the PNGs.
  2. Upload the four PNGs listed above as Images.
  3. On the Keeper MeshPart add a SurfaceAppearance and set:
       ColorMap     = keeper_npc_v1_Color
       NormalMap    = keeper_npc_v1_Normal
       RoughnessMap = keeper_npc_v1_Roughness
       MetalnessMap = keeper_npc_v1_Metalness
     AlphaMode = Overlay or Opaque. Leave MeshPart.Color white.
  4. LanternCore can use the same SurfaceAppearance, or skip it and use Neon.

LANTERNCORE NEON NOTE
  LanternCore is a separate mesh so Studio can optionally make the glass glow.
  For a soft glow: Material = Neon, Color about #C3A2F0 (soft violet) or a
  muted hearth amber such as #C9A06A. Keep it dim. Do not use bright combat-tell
  gold (#FFB040 / ember tell colors), so the Keeper is never read as an attack cue.
  Optional: a small PointLight, low brightness, violet or warm amber.
  The baked core color already runs from warm hearth amber to soft violet.

SANCTUARY PLACEMENT
  Place the visual at origin + (-9, 0, -8), bottom-center on the floor, as a
  visual-only overlay for the existing purple 2 x 6 x 2 marker whose center is
  origin + (-9, 3, -8).
  Do not change the marker's size, collision, or any gameplay binding.
  If the imported model faces the wrong way, rotate it 180 degrees about Y.
  Turn collision off on the art meshes if the marker should keep its collision.

FILES
  exports/keeper_npc_v1.glb    baked PBR maps embedded
  exports/keeper_npc_v1.fbx
  exports/keeper_npc_v1.blend  textures packed
  textures/keeper_npc_v1_Color.png
  textures/keeper_npc_v1_Normal.png
  textures/keeper_npc_v1_Roughness.png
  textures/keeper_npc_v1_Metalness.png
  renders/keeper_npc_v1_preview.png   1280x720 Cycles, 3/4 view, warm hearth key
                                      + violet Sanctuary rim
  renders/keeper_npc_v1_sheet.png     1280x720, front, side profile, black silhouette
  scripts/build_keeper_npc_v1.py, bake_keeper_npc_v1.py,
  scripts/export_render_keeper.py, uv_check.py
