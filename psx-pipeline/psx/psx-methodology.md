# PSX / Late-90s Low-Poly Asset Workflow — Extracted Methodology

Source: "Low poly / low resolution graphics" tutorial, part 1 (summer 85). Assets built: nightstand, table lamp, landline phone. Tools: Blender + Photoshop.
Timestamps refer to the uploaded video.

---

## 0. Style pillars (what makes the look)

| Pillar | Rule from the video |
|---|---|
| Geometry | Very low poly. Cylinders with 6–8 sides. Hard, faceted silhouettes. Detail comes from the texture, not from geometry. |
| Scale | Model at real-world size in metres (nightstand body 0.5 × 0.4 × 0.35 m). |
| Hidden faces | The video deletes faces nobody will see: tops of legs, lampshade caps, back of handles. **The pipeline does not (1.10):** every shape is closed and sheet parts have a minimum thickness, because props flip, roll and open in a game (psx-pipeline:setup section 2). |
| Texture size | One small texture per asset, sized to the object: **100** (lamp), **128** (nightstand, phone), **150** (chest of drawers), **200** (armchair, TV), **256** (double bed). |
| Shading mode | Hard props are flat-shaded. **Soft objects (bedspread, upholstered armchair) use Shade Smooth** (part 2). |
| Budget example | The TV is **70 triangles** with a 200×200 texture. Most of the detail is painted. |
| Texel priority | Important faces (front, dial pad) get more UV space. Unimportant faces (sides, back, bottom) get very little. Identical faces are **stacked** on the same UV area. |
| Filtering | Image texture interpolation **Closest**, so you see crisp pixels (Linear looks like N64). |
| Shading | No reflections: **Roughness 1, Specular 0**. Shadows and AO are **painted into the texture**, not lit. |
| Lighting | Simple point lights, shadows off. Glowing objects use **Emission** materials. |
| Render | EEVEE, Film filter size **0**, compositor **Scale 0.5 → Pixelate → Scale 2** (or 0.25 → ×4 for chunkier pixels). |

---

## 1. Modeling rules (Ch.4–6, 10:41–1:14:40)

1. Start from primitives (cube, cylinder). Set **Dimensions** in the N panel, not scale by eye (11:13).
2. Snap to the grid while moving and scaling (Ctrl). That keeps geometry tidy and proportions consistent.
3. Model **one repeated part** (a leg), then use a **Mirror modifier** with the main body as the mirror object, on X and Y (16:13). Apply it before joining (24:41).
4. **Apply scale** (Ctrl+A → Scale) before UV unwrapping, or the UVs get distorted (16:59, 1:14:40).
5. Delete invisible faces (top of the leg 15:41, lampshade caps 47:40, back of the handle 35:57, top of the lamp neck 48:18).
6. Detail with a few targeted operations only:
   - **Extrude + scale** for steps and overhangs (tabletop overhang 37:39, lamp base 47:54).
   - **Loop cuts**, then scale, to profile a cylinder (lamp base 48:37).
   - **Inset** + extrude for small raised features (hook-switch buttons 1:12:20).
   - **Knife + bevel + extrude/scale** to add a flat face where a texture detail goes (dial-pad face 1:13:05).
   - **Boolean difference** to carve a recess, then clean it up (phone cradle 1:10:20).
   - **Merge vertices** and **dissolve edges** to remove extra polygons. Keep it all quads where cheap (1:11:17, 1:14:07).
7. Small add-on parts (drawer handles: 6-sided cylinder rotated 30°, 33:05) are **joined** into the main object (Ctrl+J) so each prop is one object with one material.
8. Parts that need to move separately (the phone handset) stay separate but are **parented** to the body (1:33:39).
9. Name objects and materials sensibly. Group a prop and its light into a collection.

## 2. UV unwrapping rules (17:27–25:56, 49:11–53:32, 1:14:47–1:22:50)

| Shape | Method |
|---|---|
| Box-like body | **Cube Projection**, then rearrange the islands. |
| Parts seen from fixed angles (legs, overhang strip, handle faces) | **Project From View** in an orthographic numpad view (front, then side). Don't zoom between projections, so the scale stays consistent. Then snap the islands on top of each other. |
| Open cylinder (lampshade) | **Mark seams** on 2 hidden side edges → **Unwrap** → stack the two halves → rotate 90°. Narrow the top only after unwrapping. |
| Repeated identical facets (lamp base sides) | **Smart UV Project, angle limit 0, island margin 1** to spread them out, then snap-stack them all onto one face. |
| Complex parts (phone top) | Smart UV Project (angle about 20, margin about 0.1), then join similar islands manually. |
| A face that should get a full-detail tile (dial pad) | **Reset** (fills 0–1), then scale it into a quarter of the tile. |

General rules:
- Leave **padding** between islands and from the tile edges (21:52).
- Make important faces **larger**: front > top > sides/back. Unseen faces (the bottom) get a tiny corner (51:47, 1:16:28).
- **Rotate** islands 90° to pack better.
- **Stack** identical faces (all four legs, all lamp-base facets, the front and back overhang strips). One painted area serves all of them.
- Check **Display Stretch**: deep blue is good, green or yellow is stretched (1:15:42).
- **Export UV Layout** as the guide for painting (25:56).

## 3. Texturing rules (Photoshop in the video; 26:11–31:10, 53:39–59:25, 1:22:57–1:31:32)

1. Canvas 128×128 (or 100×100). UV layout layer on top, set to **Multiply**, with opacity about 25–50%.
2. **Photo reference** (wood, lampshade fabric, phone plastic): crop (perspective crop for the lampshade), **downscale** onto each island. Overshoot the island by **at least 1 px** to avoid white seams (27:53, 1:01:41).
3. Rotate copies to follow the grain direction per island (28:16).
4. **Unify colours** with Hue/Saturation. Make sides and legs slightly **darker** than the front (29:06).
5. **Sharpen:** duplicate the layer → Filter > Other > Custom (sharpen kernel) → layer opacity about **40%** (nightstand) or **15%** (lamp).
6. **1-px pencil details** on separate layers: drawer outlines, grooves, rings, plastic seams, frames, vent slots, speaker holes. Draw straight lines (29:47, 57:29, 1:27:36).
7. **Painted shading** (Multiply layers, gradients): darker top and bottom of the lampshade, black edge lines for contrast, a light gradient where the lamp lights the base, shadows under parts (55:45, 57:04, 1:28:59).
8. **Grime and noise:**
   - lamp base: noise layer in **Divide** mode at **15%** (58:39)
   - phone: dirt photo in **Hard Mix** at **5%**, plus a noise layer filled with the base colour in **Color Burn** at **12%** (1:30:07)
9. **Pixel-art elements** drawn by hand for crisp focal details. Phone keys: a 13×10 px button with a 1-px dark edge, a lighter rim and a soft drop shadow, in a 3×4 grid, with **4×5 px digits** (1:23:48).
10. Merge everything, save as PNG named `<asset>_<res>.png`.

### Painted AO in Blender (40:29–45:33)
Texture Paint workspace, viewport **Solid → Flat** lighting, brush blend **Multiply**, strength about **0.3**, dark grey. Use **face-select paint masking** to limit painting to one face. Paint:
- drop shadows under the drawer handles
- a gradient shadow under the tabletop overhang (Fill tool, Gradient, Line stroke)
- the same on the back. Sides inherit it because they share UV space.
- the top of the legs

Then Image > Save.

## 4. Material setup (31:19–33:05, 59:32–1:04:10)

- Principled BSDF: Base Color ← Image Texture (**interpolation: Closest**), **Roughness 1**, **Specular 0**.
- Share one material across parts with Link Materials (Ctrl+L, 34:04).
- **Glowing parts** (lampshade): replace the BSDF with **Emission** + the same texture. Add a **Mix Shader** driven by **Geometry → Backfacing**. The front face uses emission strength 1, the inside (backface) uses a duplicate emission at strength **7**, so the inside glows brighter (1:02:39).
- Put a point light inside the lamp, **shadow off** (1:01:17). Make the world colour darker for mood.
- Fixing seams: if white lines show at the island edges, move the UV verts inward or extend the paint past the island (1:01:41).
- Reload textures quickly with Alt+R in the image editor, or use the Auto Reload add-on.

## 5. Render setup (1:34:52–1:40:18)

1. Engine **EEVEE**. A couple of point lights. Snap the camera to the view (Ctrl+Alt+Numpad0).
2. Output **1080×1080** (square).
3. Compositor: Render Layers → **Scale (Relative 0.5)** → **Pixelate** → **Scale (Relative 2)** → Composite. For chunkier pixels use **0.25 → Pixelate → 4**.
4. Render Properties > Film > **Filter Size 0** (sharper, aliased edges).

## 6. Per-asset recipes (reference values)

**Nightstand:** body cube 0.5×0.4×0.35 m at z = 0.375. Leg 0.05×0.05×0.2, bottom face scaled down and offset (tapered, splayed), top face deleted, mirrored X+Y onto the body. Tabletop overhang: extrude the top 1 grid step → scale out → extrude 2 steps. Handles: 6-sided cylinder, rotated 90° then 30°, back face deleted, duplicated for a second drawer. 128 px wood texture, painted AO.

**Table lamp:** base is a 6-sided cylinder, top extruded and tapered into a neck, 2 loop cuts scaled to profile it. Shade is an 8-sided open cylinder (caps deleted) with seams on hidden side edges, narrowed at the top after unwrapping. 100 px texture. Emission shade with brighter backfacing interior, point light inside with no shadows.

**Phone:** body made of 2 stacked cubes. The top one is extruded and tapered. The handset is a cube profiled with loop cuts and extrusions, then used as a Boolean cutter for the cradle. Hook-switch buttons are inset + extruded. Dial-pad face is made with knife + bevel. 128 px texture with pixel-art keypad (13×10 px keys, 4×5 px digits). The handset is parented to the body.

---

# PART 2 — bed, armchair, chest of drawers, TV (+ remote)

## 7. New modeling techniques
- **Delete hidden faces right away** on big blocks (bed base: bottom and back faces, 1:27).
- **Bridge Faces** between two posts to make a headboard (3:39). Add loop cuts, then raise the top section to shape the silhouette.
- **Apply scale before beveling**, or the bevel is uneven. With scale applied, it goes 45° evenly (4:28).
- **Origin to Geometry** after applying a mirror (2:56). Move the origin when a mirror modifier uses that object as its pivot, e.g. to pull the armchair legs back (33:38).
- **Half-modeling:** delete half, add a **Mirror with Clipping**, and model with vertex extrudes from the top view and **grid-step slopes** (move a vertex N grid steps to get consistent angles) (28:07–29:21).
- **Shape by moving edges along faces** (GG / edge slide) and **knife cuts snapped to midpoints**. This adds a silhouette edge without new parts (seat line, rounded back) (30:03–30:48).
- **Reduce the polycount continuously:** turn on Statistics, **Auto Merge**, dissolve edges, connect with J. Optional, but it's the spirit of the style (30:48–32:14).
- **Shade Smooth** for soft objects (bedspread 6:10, armchair 41:42). Dissolve unnecessary centre edges after smoothing.
- **Alt+D linked duplicates** for repeated props: the second nightstand and lamp share mesh and light data, so edits apply to both (24:22).
- **Floating decal plane:** duplicate a face, separate it, move it slightly forward, origin to geometry, scale it to the logo, project from view onto the logo pixels, join (TV logo 1:20:04).
- **Small props share the parent's texture.** The TV remote is a cube that links the TV material and is UV-mapped onto a remote painted in the TV texture's free space (1:21:28).

## 8. New UV techniques
- **Mirror-stack symmetric halves:** with UV sticky selection set to *Disabled* you can move faces independently, then **Mirror X** and snap the half onto its twin (7:37).
- **Seams for clean, stretch-free unwraps** on curved pieces. Light blue in Display Stretch is acceptable; green or yellow is not (9:13–10:06).
- **Seams also define paint regions:** with seams marked, **L** selects a whole region (seat, armrest, back). Use that as the paint mask later (34:39, 44:51).
- **Unwrap with the mirror modifier still live**, so both halves share UVs. Then apply the mirror and **re-unwrap only the centre parts**, so a pattern isn't mirrored in the most visible area (36:38–37:42).
- **Texture-first workflow** (chest of drawers): paint the front design first, **UV Reset** the front face to the full tile, then drag its verts onto the painted area. Cube-project the rest (56:15–57:05).
- **Correct Face Attributes** (Options) when extruding or moving faces after UVs exist. It stops texture stretching. Then unwrap the new faces and **scale them to the same pixel size** (57:42–58:27).
- **Patterned fabric:** be aware of mirroring at the centre line and pattern breaks at seams. Use **unpatterned textures** where seams are visible (21:57–24:00).
- **Back faces get their own UV space only if they need detail** (inputs on a TV back). Otherwise they get a tiny corner (1:05:08).

## 9. New texturing techniques
- **Separating parts on a single face:** polygonal-lasso selection + **soft brush (5 px), dark, Multiply**. Separates a headboard's side posts and top board without geometry (14:48–15:52). Then add **1-px carving lines**, and **light-brown highlights beside dark lines** for volume (16:42).
- **Calm the wood:** Hue/Sat, saturation and lightness about −25 (16:25).
- **Fabric folds** on the hanging bedspread: triangle selections filled with a dark gradient, **Gaussian blur about 2.5**, duplicated along the edge, **Multiply** (19:09–19:55). Add a contact shadow where it meets the headboard, and a thin **gold trim line** (20:24).
- **Patterned fabric:** Brightness/Contrast (contrast +70), Hue/Sat, **Smart Sharpen** (22:19–22:45).
- **Upholstery base** (armchair 200 px): solid colour fill + fabric photo in **Soft Light** + Smart Sharpen + a white **noise 20%** layer in **Multiply** (39:28–40:43). Leg wood is copied from the nightstand texture, so related props reuse pixels.
- **Shadows on a separate texture** (armchair 42:24–49:32): add a paint slot `<asset>_shadows`, transparent, same resolution, Closest. In the shader: **Mix (Multiply)** between the base texture and the BSDF, **factor = shadow alpha**. Paint black→transparent gradients at strength about 0.3, masked to seam regions (L + paint mask), with brush X-symmetry for the non-mirrored back. This lets you swap the base fabric without repainting the AO.
- **Drawn instead of modeled:** drawer outlines with a **2-px black pencil at 50%**, inner **1-px highlight lines in Linear Dodge at 15%**, **handles drawn as metal-rimmed pills** with a dark fill and a shadow below, softened with 40%-opacity transition pixels (50:42–54:29).
- **TV front (200 px, the hero face):**
  - fill the base plastic, and make the back and sides a darker copy (lightness −25)
  - **speaker grilles:** a repeating 1-px black dot pattern at 40%
  - **screen:** near-black (+12 lightness), a 2-px frame, and a **blurred lighter centre (Gaussian 15)** for the CRT glow
  - **buttons as 1-px drawings lit from above:** highlight above, shadow below. Duplicate the pattern 1 px down with lighter values to fake depth
  - a green LED pixel
  - a 4-px decorative strip, with the logo downscaled to 50 px and toned down
  - side panel seam lines and vent lines
  (1:06:37–1:13:21)
- **Remote control painted into the free UV space**, with a **1-px outside stroke, black at about 20%** (1:13:29–1:15:40).
- **Never resample pixel art:** flip and rotate with exact transforms (Edit > Transform > Flip / 90°), not free transform (1:14:54).
- **Grime:** noise 20% fill in **Darken** at about 7% + a dirt photo in **Hard Mix** at about 1% (1:17:05–1:17:45).
- **Real-world references for pixel details** (photos, eBay listings, your own remote). A photo of a whole TV at this resolution is blurry, so hand-drawn pixels read better (1:10:22).
- Keep the layered source (PSD) so you can swap a material later. In our pipeline, keep the paint script.

## 10. Part 2 asset reference values
| Asset | Geometry | Texture |
|---|---|---|
| Bed | Base 1.5 × 2 × 0.4 m, raised one grid step, bottom and back faces deleted. Headboard posts 0.06 × 0.06 × 0.8, mirrored, bridged into a board with a raised top section. Bedspread block with a pillow-area extrude, beveled top, shade smooth. | 256 px. Wood (headboard) + fabric (velvet or floral), folds, trim. |
| Armchair | Half-modelled from a 0.5 × 0.5 × 0.2 block with mirror + clipping, extruded to arms and back with consistent slopes. Legs 0.04 cubes, tapered, top face deleted, mirrored X+Y around the chair origin. | 200 px fabric + separate `armchair_shadows` 200 px. Legs reuse the nightstand wood. |
| Chest of drawers | Cube 1 × 0.5 × 0.5, raised one step. Front reset-UV onto the painted design. Legs from a knife cut + bevel + extrude to the floor (Correct Face Attributes on). | 150 px, texture painted first. Specular 0, roughness left default. |
| TV | Box, front face inset for the screen, back extruded and scaled twice (CRT tube), base cut + bevel + extrude to the tabletop as a stand. About 70 tris. | 200 px, fully pixel-drawn front, logo decal plane, remote in free space. |
| Remote | Cube, links the TV material, top project-from-view, side loop cube-projected. | Shares the TV texture. |

---

# PART 3 — wardrobe, floor lamp, coffee table, radio, plant, doors, room, curtains, lighting

## 11. Workflow & set-building principles
- **Texture-first is the norm for flat-fronted props** (wardrobe, radio, plant, doors, curtains). Paint first, then fit the UVs to the painting. Reasonable when you know what you want (7:34).
- **Build furniture as a set:** the wardrobe reuses the chest-of-drawers wood and **handle pixels** from its layered file. The door reuses the **nightstand handle mesh**. Shared parts make the props look like one family (1:05, 2:40, 1:08:32).
- **Texture variants from one source file:** door 1 and door 2 come from the same layered file. Change the base colour, toggle the lock, add a window, export twice (1:05:44).
- **Non-square textures are fine:** 150×220 (wardrobe), 100×200 (door).
- **Match painted shading to the scene light:** the door UV is mirrored on X because the light is to its left (1:07:58).
- **Join vs parent:** if parts may animate (radio handle, antenna, knobs; the plant's leaves), **parent** them (Ctrl+P, active = main object) instead of joining. Duplicate parented assets with **Select Hierarchy** (40:37, 1:12:22).
- **Separate animatable texture bits:** the radio's tuning indicator is painted in a separate spot so it can be animated later (31:52).

## 12. New modeling techniques
- **Floor lamp:** 8-sided cylinders. Base plate Ø0.3 × 0.02 on the floor, top **inset** then extruded up into the pole. Shade: caps deleted, **seams marked on two side edges right away**, apply scale (5:16–7:26).
- **Fringe via alpha:** the painted fringe band has a transparent background. Extrude the shade's bottom rim **down with Correct Face Attributes on**, so the UVs extend onto the fringe band, and the alpha cut-out makes tassels (15:37). Then scale the top ring *with it off*.
- **Coffee table:** 8-sided top 0.66 × 0.02, one leg (0.05 × 0.05 × 0.5, bottom narrowed and splayed) mirrored on Y around the top. **Rotate the top 45°** so the mirror pivot puts legs at the other corners (18:57–20:30).
- **Radio:**
  - body cube
  - handle: a duplicate with 2 loop cuts scaled to the body width, bottom faces extruded down into a U
  - antenna: a thin box
  - knobs: 8-sided cylinders Ø0.05 × 0.015, rotated X 90° then **Y 22.5°** so a flat sits on top, with a smaller duplicate knob
  - dial cover: a floating separated face
  - optional recessed dial: inset + extrude inward with Correct Face Attributes on
  (33:19–40:28)
- **Plant:**
  - pot: 8-sided, bottom scaled in, top inset + extruded down as the soil level, raised 2 grid steps
  - stand: a cube piece rotated and scaled into a slanted leg, mirrored around the pot, joined, duplicated and rotated 90°, then the whole stand rotated 45°
  - **leaf:** plane 0.2 × 0.6 with 1 vertical and 6 horizontal cuts, top merged to a point, segment widths scaled into a leaf shape, rotated upright, **bent** (Shift+W bend or vertex rotations), centre edge moved for a crease, one stem segment extruded, origin at the stem base, apply scale and rotation
  (45:41–50:36)
- **Auto smooth at 60°** for organic low poly (leaf, pot). Plain Shade Smooth looks wrong on angular shapes (55:04).
- **Bush:** duplicate the leaf, rotate it around Z, **tilt on its local Y (R Y Y)**, vary the scale. Parent every leaf to the pot (56:01–59:06).
- **Door:** plane 1 × 2 m stood upright, extruded −0.04 for thickness, origin to geometry. Handle copied from the nightstand, then parented. Door 2 is a duplicate with a new material, rotated 180°, handle moved to the other side (1:07:03–1:10:19).
- **Room shell:** floor plane 4.8 × 3.6 m extruded up **2.5 m**, apply scale. **Separate the ceiling and floor** into their own objects. **Skirting:** a loop cut near the bottom, a **second material slot**, and the loop assigned to it (1:10:41–1:18:03).
- **Curtains:** duplicate a wall face slightly inward and separate it. Make three panels (left, right mirrored on X, middle set back) using a curtain texture (1:22:19–1:24:07).

## 13. New texturing techniques
- **Wardrobe** (150×220): wood tiled to fill, sharpen, **2-px divider lines** (one vertical, one horizontal at ¼ height), highlights in **Linear Dodge**, handles copied from the chest and rotated (1:15–3:11).
- **Floor lamp** (100 px):
  - shade photo perspective-cropped to a rectangle, custom sharpen on a duplicate layer
  - dark gradients at the bottom and top
  - **black frame lines splitting it into 4** in Multiply at reduced opacity
  - **fringe drawn with a 2-px pencil on a transparent background**
  - pole: a dark strip with a gradient
  - **octagonal base plate:** dark 8-gon + a smaller, lighter, blurred 8-gon at 60% + a 3-px outside stroke
  - background layer hidden so the PNG keeps its alpha
  (7:42–12:43)
- **Coffee table** (150 px): sharpened wood + a **1-px decorative ring following the octagonal top** at 60% + light shadows at the top and bottom of the leg (22:00–23:19).
- **Radio** (128 px, texture-first):
  - wood with free space below
  - a 1-px frame **3 px from the edges** plus an inner rectangle, with a dark grey inner fill
  - wood darkened
  - **dial:** a light fill, a coloured middle line, a stroke, a Multiply gradient so it looks **recessed**, **repeated tiny glyphs in 2 rows** for the frequency numbers, and a lighter line underneath for depth
  - **speaker:** 2-px lines split into 4 by grey bars
  - **knob face** from a reference circle, darkened, with a **side strip** with a gradient for the cylinder side
  - antenna as a light grey strip with metallic gradients
  - a handle strip and the tuning indicator
  - grime: a texture in **Hard Light ~10%** + another in **Hard Mix ~4%**
  (24:32–33:04)
- **Plant** (128 px): pot photo + a Multiply colour layer, darkened and sharpened soil with a **circular soft shadow**, a leaf photo muted and sharpened, and wood for the stand (42:28–44:57).
- **Door** (100×200):
  - dark blue fill
  - a 1-px frame and hinges at 40%
  - **recessed panels:** dark lines on two sides at 20% and white on the other two at 6%, then an inner ring with reversed values at 3% / 12%, duplicated with exact flips and 90° rotations
  - lit edge highlights
  - **lock:** a base rectangle, a black keyhole at 45%, a shadow left and below, and lighter pixels on top
  - wood texture desaturated in **Divide at ~11%** for subtle grain
  - variant 2: different colour, no lock, a window with a soft shadow
  (59:53–1:06:44)
- **Floor and walls** use seamless textures scaled freely on the UVs, so they tile past 0–1. A separate skirting texture (1:14:39–1:18:03).
- **Curtains** (200 px): a red folds photo hue-shifted to **dark green**, Multiply gradient shadows, a second sample flipped and combined, shadows painted as if a window is behind (1:19:02–1:21:30).

## 14. Materials & lighting (part 3)
- **Emission with alpha clip** (floor lamp shade): emission strength **0.7** on the front, a backfacing mix at **5** inside. Texture alpha → material alpha, blend mode **Alpha Clip** (EEVEE Next: dithered) (14:39–17:14).
- **The emission texture doesn't light other objects.** Always add a point light inside, shadow off, parented to the lamp (17:23).
- **Room lighting** (an evening mood; the author allows dynamic lights even though purists use only painted or vertex lighting):
  - **main point light** near the ceiling at room centre, **80 W, warm**
  - the table lamps adjusted to match
  - a **cold, shadowless window light**
  - small accent lights **1–2 W, radius 0.1** to pick out a prop (radio)
  - a light in front of the TV
  - **world colour V ≈ 0.1**
  (1:24:51–1:27:46)
- Viewport tip: turn off *World Space Lighting* in Solid mode so the back of the room isn't black while you work. Walk navigation (gravity on, view height 1.4) for checking the room at eye level.

## 15. Part 3 asset reference values
| Asset | Geometry | Texture |
|---|---|---|
| Wardrobe | Cube 1.2 × 0.5 × 2.0, cube projection scaled to the tile width, side loop rotated | 150×220, reuses the chest wood and handles |
| Floor lamp | 8-sided; base Ø0.3 × 0.02, pole inset + extrude, shade ~1.1 m up, caps deleted, fringe extruded with UV carry | 100 px with alpha fringe; emission 0.7 / 5 inside; inner point light |
| Coffee table | 8-sided top 0.66 × 0.02; 4 splayed legs 0.05 × 0.05 × 0.5 via mirror + 45° pivot | 150 px wood + 1-px ring |
| Radio | Body box (~0.22 × 0.07 wide/deep), U handle, box antenna, 8-sided knobs at 22.5°, dial decal; parts parented | 128 px, texture-first |
| Plant | 8-sided tapered pot, 4-leg stand, ~10 leaves from one bent leaf; auto smooth 60°; all parented to the pot | 128 px (pot, soil, leaf, wood) |
| Doors | Plane 1 × 2 m, −0.04 thickness, reused handle; 2 material variants | 100×200 |
| Room | 4.8 × 3.6 × 2.5 m; separate floor and ceiling; skirting loop with 2nd material | Seamless carpet, wall, skirting |
| Curtains | Three wall-face duplicates (left, right mirrored, middle recessed) | 200 px |

---

### Not covered in the series
Vertex snapping/jitter, affine (non-perspective) texture warping, colour-depth reduction/dithering, and vertex-colour lighting are not covered. The look comes from low poly counts, small Closest-filtered textures, painted lighting and the pixelating compositor. (The author's N-panel shows a "PSX Vertex Snap" tab, so he likely uses an add-on for jitter, but the series never shows it.)
