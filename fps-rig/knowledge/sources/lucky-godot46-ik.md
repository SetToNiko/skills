# Source: Lucky — Godot 4.6 inverse kinematics (https://www.youtube.com/watch?v=MbaPDWfbNLo)

Scope: Godot 4.6 IKModifier3D family, TwoBoneIK3D, chain solvers, LookAt, CopyTransform, influence blending, BoneAttachment3D, raycast foot targets.

- Godot 4.6 IK framework: IKModifier3D (base, SkeletonModifier3D) → TwoBoneIK3D, ChainIK3D → SplineIK3D, IterateIK3D → FABRIK3D, CCDIK3D, JacobianIK3D. Also LookAtModifier3D (4.4), BoneConstraint3D family (4.5): AimModifier3D, ConvertTransformModifier3D, CopyTransformModifier3D; SpringBoneSimulator3D; BoneAttachment3D.
- Deterministic flag (chain solvers): ON = same target -> same pose (gameplay-relevant poses); OFF = depends on last pose (smoother, organic).
- Each solver lists use cases/limits in docs/Create Node dialog. FABRIK: position-based, precise, simple chains w/o limits, keeps previous twist. CCDIK: rotation-based, chains with limits, smoother/stabler.
- TwoBoneIK3D = what games use most (upper/lower arm, thigh/shin). Setting: target node, pole node (bend direction: elbows back, knees forward), root bone, middle bone, end bone.
- Setup: import .glb, make local / editable children to reach Skeleton3D; IK nodes MUST be children of Skeleton3D; targets = any Node3D, Marker3D preferred (visible axes); add setting element: target, root bone, end bone.
- Mid-chain control: two settings (half chain to marker B, full chain to marker A); requires deterministic ON and angle limit (max rotation per step) 180.
- Arc Raiders-style robot: legs IK to ground targets; extra "pole" markers above keep legs bending upward; SpringArm3D pointing down = raycast that places foot targets on whatever it hits -> feet stick to terrain.
- FIRST-PERSON: arms fully IK — only the held object (stick) is animated, arms solve to it. Big time saver; also works for third person.
- Procedural walk: feet targets offset fore/aft and rotated together -> walk/back-walk emerges from IK.
- LookAtModifier3D = single-joint IK (head/spine look at target; aiming).
- Problem: IK leaves the end bone (hand) in its last rotation -> CopyTransformModifier3D (under bone constraints): setting bone = hand, reference type = Node, reference = hand marker -> hand matches held object's orientation.
- Blending: every IK/modifier node has `influence` (0..1) = mix between animation and IK. Mixamo walk + right-arm IK + spine look-at -> walk while aiming/looking.
- BoneAttachment3D: mount any node to a bone (gear, hats). IK systems can be nested (IK chain inside a BoneAttachment of another IK'd skeleton).

