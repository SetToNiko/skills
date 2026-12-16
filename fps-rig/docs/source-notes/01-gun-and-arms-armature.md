# Source notes — David Stenfors, Blender FPS Rigging & Animation (playlist PLn8ROcXT8fZgjdv4w6FczF8ziXkavUxdu, 25 videos)

## V1–3: intro / course layout / install Blender
- Course: rig weapon -> rig arms -> animate (idle, walk, fire, reload). For game dev + rendering.
- Sections: 2 = rig & skin gun; 3 = rig & skin arms (armature, controller bones, custom bone shapes, skin, import gun into arms scene); 4 = animation (workspace setup, idle/walk/fire/...).

## V4: Rigging & skinning concepts
- Armature = object containing bones. Built-in Rigify-style presets exist but NOT used; build custom rigs from single bones.
- Build chains by extruding bones (E) -> automatic hierarchy.
- Skinning: manual vertex groups (assign selected verts to a bone's group). Automatic weights only for high-poly organic meshes. Low-poly/blocky -> manual rigid assignment "just works".

## V5: Rigging & skinning the gun
1. Model prep: select gun, Object props: location 0, rotation 0, scale 1. Ctrl+A > All Transforms if needed. Shift+S > Cursor to World Origin.
2. Shift+A > Armature (at 3D cursor). Numpad 3 side view, Tab edit mode.
3. Armature Object Data > Viewport Display: enable Names, Axes, In Front.
4. Root bone: rotate R -90 so it points forward (+Y). Scale down, place roughly at the grip/body area (gives nice rotation pivot). Set Roll = 0 so Z up, X left/right, Y forward. Name `gun_root`.
5. Shift+D duplicate root -> `slider` (slide). Duplicate root -> `mag`, rotate/align so bone direction = mag eject direction (bone axis along insertion path).
6. Pivot = bone HEAD (tail end is not pivot). Place head where rotation should happen.
7. Rename armature `gun_rig`.
8. Parent: edit mode, select slider + mag, then root last (active), Ctrl+P > Keep Offset. Verify in Bone > Relations and outliner.
9. Skin: select mesh, shift-select rig (rig active), Ctrl+P > Armature Deform With Empty Groups -> vertex groups per bone created, empty.
10. Mesh edit mode, vertex select; for each group select verts (L = select linked under cursor) and Assign. slider parts -> slider; mag parts -> mag; everything else -> gun_root. Every vertex must be in a group.
11. Test in pose mode.
12. Constraint on slider: Bone Constraints > Limit Location, check all min/max X/Y/Z, Owner Space = Local Space, then Y min = -0.15, Y max = 0 (slide only travels backward along -Y). (Gotcha: set MIN negative, not max.)

## V6: Finishing the gun rig
- Lock scale (padlock on Scale XYZ in Bone props, pose) for every bone.
- Turn off Names/Axes/In Front.
- Custom bone shapes: object mode, create 2 cubes + 1 UV sphere, scale down, Ctrl+A apply Scale. Names: `cube_shape_01`, `cube_shape_02`, `sphere_shape`. M > new collection `bone_shapes`.
- Sphere: edit mode, edge select, keep a few rings (alt+shift loop select to deselect center loops), delete rest (X > Edges) -> "atom" look.
- Shift+Z wireframe. Pose mode, Bone > Viewport Display > Custom Object.
  - gun_root -> sphere shape, scale ~10.
  - slider -> cube_shape_01, enable Wireframe display, scale up; edit the shape mesh (SX, SY) to hug the slide (updates live).
  - mag -> cube_shape_02, same fitting.
- Hide `bone_shapes` collection (keep in scene).

## V7: Arms armature
- Open arms model, verify centered/applied. Cursor at origin. Shift+A Armature -> `root` bone (engines like Unreal require root; good practice). Armature name `arms_rig`. Names/Axes/In Front on.
- Duplicate root, rotate 90, scale -> `upper_arm_L`. Extrude (E) -> `lower_arm_L`, extrude -> `hand_L`.
- Precise placement for blocky low-poly: on mesh select joint face, Shift+S Cursor to Selected; on bone select head/tail, Shift+S Selection to Cursor. Repeat per joint. (Realistic meshes: place by anatomical judgment instead.)
- Roll = 0 so Z up.
- Elbow: pull lower_arm/upper_arm joint slightly back (pre-bend) so IK bends the correct way.
- Fingers: duplicate hand, scale down -> `index_finger_01_L`, extrude `_02_L`, `_03_L`; align each joint to face centers. Duplicate chain -> middle_finger, ring_finger, little_finger, thumb (01–03, _L).
- Parenting: upper_arm_L parent = root (Bone > Relations). Each finger _01 parent = hand_L (were wrongly on lower arm). Everything under root.
- Check spelling of names. Test in pose mode.
