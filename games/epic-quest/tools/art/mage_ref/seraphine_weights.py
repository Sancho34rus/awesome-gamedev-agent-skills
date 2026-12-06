"""Procedural skin weights for the original (unmodified) Lady Seraphine scan.

Pure numpy - no bpy - so it can be tested and visualised outside Blender.
Everything works in the *source-aligned* frame used by seraphine_joints.json:
the glTF scene as Blender imports it, rotated -45 deg about Z so that she
faces -Y (same convention as our 65-bone UAL rig), Z up, units of the source.

Rules (see README "Lady Seraphine - rig"):
  * head/hair -> Head, neck blend neck_01/Head
  * torso -> pelvis / spine_01..03 interpolated by height
  * arms (skin colour inside the arm capsules) -> spine_03 rigid, so the
    clasped-behind-the-back arms never move relative to the chest
  * legs: body close to a leg follows that leg (thigh/calf/foot/ball),
    the dress (far from both legs) blends between the two thighs and the
    pelvis, the further from the legs the more pelvis
"""
import numpy as np

ARM_CHAINS = {
    "l": ["upperarm_l", "lowerarm_l", "hand_l", "hand_tip_l"],
    "r": ["upperarm_r", "lowerarm_r", "hand_r", "hand_tip_r"],
}
ARM_RADIUS = [0.050, 0.045, 0.065]          # upper arm, forearm, hand
LEGS = {"l": ["thigh_l", "calf_l", "foot_l", "ball_l", "toe_l"],
        "r": ["thigh_r", "calf_r", "foot_r", "ball_r", "toe_r"]}
SPINE = ["pelvis", "spine_01", "spine_02", "spine_03"]


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def seg_dist(P, a, b):
    """distance of points P to segment a-b and the projection parameter t."""
    ab = b - a
    t = np.clip(((P - a) @ ab) / (ab @ ab), 0.0, 1.0)
    q = a + t[:, None] * ab
    return np.linalg.norm(P - q, axis=1), t


def is_skin(C):
    r, g, b = C[:, 0], C[:, 1], C[:, 2]
    rr = np.maximum(r, 1e-4)
    return (r > 0.35) & (g / rr > 0.55) & (g / rr < 0.85) & (b / rr > 0.45) & (b / rr < 0.85)


def compute(P, C, J):
    """P (n,3) positions, C (n,3) base colour 0..1, J joint dict -> (bones, W (n,len(bones)))."""
    J = {k: np.asarray(v, float) for k, v in J.items()}
    n = len(P)
    z = P[:, 2]
    bones = SPINE + ["neck_01", "Head"] + LEGS["l"][:4] + LEGS["r"][:4]
    bi = {b: i for i, b in enumerate(bones)}
    W = np.zeros((n, len(bones)))

    # ---------------- torso / head (column rule by height)
    heights = [J[b][2] for b in SPINE] + [J["neck_01"][2], J["Head"][2]]
    names = SPINE + ["neck_01", "Head"]
    T = np.zeros((n, len(names)))
    zc = np.clip(z, heights[0], heights[-1])
    for k in range(len(names) - 1):
        a, b = heights[k], heights[k + 1]
        m = (zc >= a) & (zc <= b)
        t = smoothstep(a, b, zc[m])
        T[m, k] += 1 - t
        T[m, k + 1] += t
    T /= np.maximum(T.sum(1, keepdims=True), 1e-9)
    # shoulders (off the neck column) stay on the chest instead of the neck
    rad = np.hypot(P[:, 0] - J["neck_01"][0], P[:, 1] - J["neck_01"][1])
    off = smoothstep(0.075, 0.105, rad) * (z < J["Head"][2] + 0.01)
    to_chest = (T[:, 4] + T[:, 5]) * off
    T[:, 3] += to_chest
    T[:, 4] *= 1 - off
    T[:, 5] *= 1 - off
    torso = np.zeros((n, len(bones)))
    for k, nm in enumerate(names):
        torso[:, bi[nm]] = T[:, k]

    # ---------------- legs
    legW = {}
    dleg = {}
    for side, ch in LEGS.items():
        segs = [(J[ch[i]], J[ch[i + 1]]) for i in range(4)]       # thigh, calf, foot, ball
        D = np.stack([seg_dist(P, a, b)[0] for a, b in segs], 1)
        # the stiletto heel belongs to the foot bone too
        D[:, 2] = np.minimum(D[:, 2], seg_dist(P, J[ch[2]], J["heel_" + side])[0])
        dleg[side] = D.min(1)
        # bone split along the leg: soft nearest-segment with a small temperature
        tau = 0.012
        E = np.exp(-(D - D.min(1, keepdims=True)) / tau)
        E /= E.sum(1, keepdims=True)
        legW[side] = E
    dmin = np.minimum(dleg["l"], dleg["r"])
    # left/right split: sharp near a leg (body), soft far away (dress)
    tau_lr = 0.006 + 0.07 * smoothstep(0.05, 0.16, dmin)
    el = np.exp(-(dleg["l"] - dmin) / tau_lr)
    er = np.exp(-(dleg["r"] - dmin) / tau_lr)
    sl = el / (el + er)
    sr = 1 - sl
    # dress far from the leg: calf/foot share moves to the thigh
    far = smoothstep(0.045, 0.11, dmin)
    # ...but never for the shoes (wide toe box / sole far from the bone lines)
    ank = min(J["foot_l"][2], J["foot_r"][2])
    far *= smoothstep(ank + 0.0, ank + 0.08, z)
    legs = np.zeros((n, len(bones)))
    for side, s in (("l", sl), ("r", sr)):
        E = legW[side].copy()
        moved = (E[:, 1] + E[:, 2] + E[:, 3]) * far
        E[:, 0] += moved
        E[:, 1:] *= (1 - far)[:, None]
        for k, nm in enumerate(LEGS[side][:4]):
            legs[:, bi[nm]] += E[:, k] * s[:, None].ravel()
    # pelvis share: hips/crotch by height, plus the dress volume far from the legs
    hipz = 0.5 * (J["thigh_l"][2] + J["thigh_r"][2])
    ps = np.maximum(smoothstep(hipz - 0.13, hipz + 0.06, z),
                    0.6 * smoothstep(0.07, 0.20, dmin) * smoothstep(-0.95, hipz, z) ** 0.5
                    * smoothstep(-0.90, -0.80, z))
    legs *= (1 - ps)[:, None]
    legs[:, bi["pelvis"]] += ps

    # ---------------- combine torso <-> legs around the hips
    mix = smoothstep(hipz + 0.01, hipz + 0.11, z)
    W = legs * (1 - mix)[:, None] + torso * mix[:, None]

    # ---------------- arms: rigid to the chest
    skin = is_skin(C)
    arm = np.zeros(n)
    for side, ch in ARM_CHAINS.items():
        for i in range(3):
            d, _ = seg_dist(P, J[ch[i]], J[ch[i + 1]])
            arm = np.maximum(arm, 1 - smoothstep(ARM_RADIUS[i], ARM_RADIUS[i] + 0.012, d))
    # the upper arm capsule overlaps the chest near the shoulder - that is chest anyway
    arm *= skin
    # hands: rings / nails / whatever the colour test misses inside the fist
    for side, ch in ARM_CHAINS.items():
        d, _ = seg_dist(P, J[ch[2]], J[ch[3]])
        arm = np.maximum(arm, 1 - smoothstep(0.045, 0.055, d))
    W *= (1 - arm)[:, None]
    W[:, bi["spine_03"]] += arm
    return bones, W, {"arm": arm, "dmin": dmin, "skin": skin}


def smooth(W, F, P, iters=4, factor=0.5, weld=1e-5):
    """Laplacian smoothing over triangle edges; vertices at the same position
    (glTF primitive splits / UV seams) are welded so they stay identical."""
    import scipy.sparse as sp
    n = len(W)
    key = np.round(P / weld).astype(np.int64)
    _, inv = np.unique(key, axis=0, return_inverse=True)
    inv = inv.ravel()
    m = inv.max() + 1
    Fw = inv[F]
    e = np.concatenate([Fw[:, [0, 1]], Fw[:, [1, 2]], Fw[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    A = sp.coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(m, m)).tocsr()
    A.data[:] = 1.0
    deg = np.asarray(A.sum(1)).ravel()
    Dinv = sp.diags(1.0 / np.maximum(deg, 1))
    L = Dinv @ A
    # average welded copies
    G = sp.coo_matrix((np.ones(n), (inv, np.arange(n))), shape=(m, n)).tocsr()
    cnt = np.asarray(G.sum(1)).ravel()
    Wm = (G @ W) / cnt[:, None]
    for _ in range(iters):
        Wm = (1 - factor) * Wm + factor * (L @ Wm)
    return Wm[inv]


def limit(W, k=4, eps=0.003):
    idx = np.argsort(-W, axis=1)[:, :k]
    out = np.zeros_like(W)
    rows = np.arange(len(W))[:, None]
    out[rows, idx] = W[rows, idx]
    out[out < eps] = 0
    out /= np.maximum(out.sum(1, keepdims=True), 1e-9)
    return out
