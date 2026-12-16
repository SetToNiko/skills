# Source: t3ssel8r — Giving Personality to Procedural Animations using Math (https://www.youtube.com/watch?v=KPoeNZZ6H4s)

Scope: keyframe-free inertia/anticipation/overshoot via second-order dynamics (f, zeta, r), semi-implicit Euler, stability (T_crit, k2 clamp, pole-zero matching), gameplay modulation.

- Keyframe curves give inertia/anticipation/overshoot; procedural systems have no keys -> need a keyframe-free equivalent.
- Second-order system: y + k1·ẏ + k2·ÿ = x + k3·ẋ  (x = input from game, y = output that tracks it; at rest y→x).
- Artist parameters: f (natural frequency Hz: speed + vibration frequency), ζ zeta (damping: 0 undamped, 0..1 underdamped/bouncy, 1 critical = Unity SmoothDamp, >1 sluggish), r (initial response: 0 eases in, >0 immediate, >1 overshoot, <0 anticipation; mechanical ≈ 2).
  k1 = ζ/(πf), k2 = 1/(2πf)², k3 = r·ζ/(2πf).
- Step response = standard visualisation of a parameter set.
- Examples: robot body ζ 0.5, r −2 (anticipation); body orientation ζ 1, r 0 (smooth); head same with smaller f -> lags = secondary motion; body tilts toward target to show intent.
- Semi-implicit Euler per frame (T = dt):
  if ẋ unknown: xd = (x − x_prev)/T
  y += T·yd
  yd += T·(x + k3·xd − y − k1·yd)/k2
- Stability: unstable when f high vs frame rate (lag spikes). T_crit = sqrt(4k2 + k1²) − k1.
  Option 1: sub-step when T > T_crit (costs compute).
  Option 2 (cheap): clamp k2_stable = max(k2, T²/2 + T·k1/2, T·k1) (not physically exact, prevents blow-up).
  Jitter at high f comes from negative eigenvalues (extra constraint possible).
  Option 3 (accurate, costlier): pole-zero matching per frame:
    w = 2πf, d = w·sqrt(|ζ²−1|);
    if w·T < ζ: k1s = k1, k2s = max(k2, T²/2 + T·k1/2, T·k1)
    else: t1 = exp(−ζwT); α = 2·t1·(ζ≤1 ? cos(T·d) : cosh(T·d)); β = t1²; t2 = T/(1+β−α); k1s = (1−β)·t2; k2s = T·t2
- Modulate f/ζ/r from gameplay state (awareness, health, status effects) to communicate through motion cheaply.

