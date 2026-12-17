# Pistol reload: first-person reference poses

Source: 10 frames from a third-party first-person shooter capture (Fire Mountain channel, weapons "GGH-22" and "ES 5.7"). Use these frames only for poses and timing. Do not copy them.

Applies to these fps-rig clips: speed reload (slide stop), speed reload (slingshot), retention reload, check ammo (all mag variants), press check.

## Rules

1. Keep the grip hand fixed on the grip for the full clip. Move the gun only with the wrist and the forearm.
2. At the start of the mag change, lift the gun high in the frame. Roll it 30–45° toward the support side. The mag well must face the support hand and be visible to the camera.
3. Keep the full mag in the frame, the extended mag too. If the mag goes past the bottom of the frame, lift the gun more. Do not shorten the mag path.
4. Move the support hand in a large arc. It goes out of the frame at the lower left (to drop or fetch a mag) and comes back from below. The forearm can cross the frame.
5. Do the slingshot rack overhand. Roll the gun about 80–90° so that the top of the slide faces the camera. Both forearms are visible.
6. To release the slide stop, use the support thumb. (This agrees with F5: the grip thumb cannot reach it in this grip.)
7. At the end, move the gun down from the high position back to the hold pose. Ease into the hold. Do not let it snap.

## Stage key poses

| Stage | Gun | Grip hand | Support hand | Frames |
|---|---|---|---|---|
| Mag out | High, rolled 30–45° to the support side, muzzle up | Fixed | Leaves the grip and sweeps to the lower left | 6 |
| Fetch | Stays high and rolled | Fixed | Off-frame or at the frame edge, open | 1 |
| Approach | Stays high and rolled | Fixed | Comes back from below with the mag; mag top points into the well | 5, 7 |
| Seat | Stays rolled; small kick on the push | Fixed | Palm on the mag base and pushes it in | 2 |
| Release (slide stop) | Starts to roll back | Fixed | Wraps the grip; thumb on the slide stop | 8 |
| Rack (slingshot) | Rolled 80–90°, slide top to the camera | Fixed | Over the slide, pulls it back | 3, 9 |
| Return | Upright, still high, then down to the hold | Fixed | Goes back to the support grip or drops out of view | 4, 10 |

Use Release or Rack, not both. Each frame set shows one of the two endings.

## Frame list

| # | File | Weapon | Stage |
|---|---|---|---|
| 1 | [img/pistol-reload/01.jpg](img/pistol-reload/01.jpg) | GGH-22 | Fetch: support hand open, gun high and rolled |
| 2 | [img/pistol-reload/02.jpg](img/pistol-reload/02.jpg) | GGH-22 | Seat: extended mag pushed in, gun rolled about 35° |
| 3 | [img/pistol-reload/03.jpg](img/pistol-reload/03.jpg) | GGH-22 | Rack: overhand, gun rolled about 90° |
| 4 | [img/pistol-reload/04.jpg](img/pistol-reload/04.jpg) | GGH-22 | Return: one hand, gun upright and high |
| 5 | [img/pistol-reload/05.jpg](img/pistol-reload/05.jpg) | GGH-22 | Approach: mag at the well, motion blur |
| 6 | [img/pistol-reload/06.jpg](img/pistol-reload/06.jpg) | ES 5.7 | Mag out: support arm sweeps low left |
| 7 | [img/pistol-reload/07.jpg](img/pistol-reload/07.jpg) | ES 5.7 | Approach: mag comes from below |
| 8 | [img/pistol-reload/08.jpg](img/pistol-reload/08.jpg) | ES 5.7 | Release: support thumb on the slide stop |
| 9 | [img/pistol-reload/09.jpg](img/pistol-reload/09.jpg) | ES 5.7 | Rack: overhand, seen from the rear |
| 10 | [img/pistol-reload/10.jpg](img/pistol-reload/10.jpg) | ES 5.7 | Return: one hand, seen from the rear |

## Checks for the animator

- Through the game camera (vertical FOV 60°), is the mag well visible from mag out until seat?
- Does every mag variant stay fully in the frame?
- Is the grip-hand offset to the gun 0.0 on every frame?
- Is the change at every stage join 0.0? (Same as the F5 check.)
