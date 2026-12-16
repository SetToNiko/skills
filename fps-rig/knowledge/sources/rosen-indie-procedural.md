# Source: David Rosen (Wolfire) — An Indie Approach to Procedural Animation, GDC (https://www.youtube.com/watch?v=LNidsMesxSE)

Scope: gameplay-first animation, few key poses + spring-damper transitions, distance-driven gait, impact springs, IK only where needed, per-bone softness, staged interruptible FP gun manipulation (Receiver).
- Goal: 2-person team -> abstract animation work into curves/overlapping systems instead of keyframes.
- Responsiveness vs detail trade-off (Mario input=acceleration vs Prince of Persia rotoscoped, input ignored during transitions). Vehicle analogy (Halo Warthog: responsive + secondary motion).
- "Hippocratic oath": animation does no harm to gameplay. Physics/controller first (input = acceleration, bumper sphere + weight sphere), animation draped on top, never interferes.
- Steps: idle pose on physics sphere; rotate toward ACTUAL velocity; acceleration tilt; 2 run keyframes (pass + reach) driven by a "surveyor wheel" (distance travelled) so feet never slide; walk = smaller wheel; synchronized blend walk<->run by speed (blend poses AND stride); bounce amplitude derived from gravity (faster = flatter).
- Interpolation: weighted average -> velocity jumps; cubic interpolation (position + velocity continuity). Linear looks bad for organic motion, avoid it especially in transitions.
- Spring-damper (stiffness, damping) between stand/crouch poses gives ease-in + follow-through, decoupled from the poses -> works for any stand/crouch pose or animation. Landing = extra downward force on the crouch spring (no landing animation).
- Flips/rolls: rotation curve with anticipation; un-tuck synced with exit; roll pose interpolated between forward/side tuck by direction. ~13 keyframes total for all locomotion; new variation (carrying a spear) = redo 13 poses.
- Refinement: IK (simple 2-bone trig), ledge climb from ONE keyframe + IK; look-at for awareness; per-bone "softness" secondary physics in every animation (helps every transition); profiling mindset: find what looks stupidest, fix that (wall slide -> wall run).
- Ragdolls: delayed ragdoll, active ragdoll (pose matching, animation matching, flail/protect keyframes).
- FIRST PERSON (Receiver): gun manipulation split into small stages (rack slide, eject mag...), spring interpolation between 2-3 key poses, interruptible at any time; rotational spring on the gun for recoil, footsteps, mag in/out slams. Decomposed stages -> random variation (stuck round, partial fill, spin).
- Others: Shadow of the Colossus (IK + 2-part pendulum when grip lost), Rain World (tilt, IK to surfaces, simulated tail), Gang Beasts (always active ragdoll).
- Future: code offloads repeated animator tasks (e.g. an "overshoot curve" applied to a single key).
- Q&A: physics in-betweens lose intentional in-betweens -> abstract the authored transition so it applies to many transitions (avoid combinatorial explosion). Use IK only when really needed: prefer authored extremes (small ball / big ball) + interpolation, or an additive layer — IK-only authoring = "animating in a text editor".
