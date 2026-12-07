"""side-by-side comparison cards: Seraphine | Lisa in identical poses and cameras."""
import os
from PIL import Image, ImageDraw, ImageFont

V9 = "/home/user/work/ser/v9"
LI = "/home/user/work/ser/v9/lisa"
PA = "/home/user/work/ser/pairs"
OUT = "/home/user/awesome-gamedev-agent-skills/previews/pairs"
os.makedirs(OUT, exist_ok=True)
FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FR = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BG = (21, 19, 27)
GOLD = (255, 222, 160)
NAMES = ("Серафина · маг", "Лиза · охотница")
COLS = ((120, 140, 255), (235, 90, 80))
RU = {"Idle": "Ожидание", "Walking_A": "Ходьба", "Running_A": "Бег", "Jump_Full_Short": "Прыжок",
      "Dodge_Forward": "Кувырок вперёд", "Spellcasting": "Чтение заклинания", "Spellcast_Raise": "Заклинание: руки вверх",
      "Spellcast_Shoot": "Заклинание: выстрел", "2H_Melee_Attack_Chop": "Удар двумя руками", "Hit_A": "Получает удар",
      "Death_A": "Смерть", "Cheer": "Радость", "Look_Around": "Осматривается"}
CLIPS = [("Idle", 20, 45), ("Walking_A", 8, 24), ("Running_A", 6, 16), ("Jump_Full_Short", 20, 32),
         ("Dodge_Forward", 12, 20), ("Spellcasting", 25, 40), ("Spellcast_Raise", 20, 30), ("Spellcast_Shoot", 15, 28),
         ("2H_Melee_Attack_Chop", 14, 24), ("Hit_A", 4, 7), ("Death_A", 50, 30), ("Cheer", 25, 45), ("Look_Around", 40, 70)]


def font(sz, bold=True):
    return ImageFont.truetype(FB if bold else FR, sz)


def fit(path, h):
    im = Image.open(path).convert("RGB")
    return im.resize((int(im.width * h / im.height), h), Image.LANCZOS)


def card(out, title, rows, h, sub=None, row_labels=None):
    """rows: list of (left_path, right_path); every row is one Seraphine|Lisa pair."""
    ims = [(fit(a, h), fit(b, h)) for a, b in rows]
    gap = 10
    W = max(a.width + b.width for a, b in ims) + gap * 3
    th = 64 if sub is None else 92
    nh = 38
    H = th + nh + len(ims) * (h + gap) + gap
    o = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(o)
    d.text((gap + 4, 12), title, fill=GOLD, font=font(34))
    if sub:
        d.text((gap + 6, 56), sub, fill=(190, 185, 200), font=font(20, False))
    lw = ims[0][0].width
    for k, (nm, c) in enumerate(zip(NAMES, COLS)):
        x = gap + (0 if k == 0 else lw + gap)
        d.rectangle([x, th, x + (lw if k == 0 else ims[0][1].width), th + nh - 6], fill=(34, 31, 44))
        d.rectangle([x, th, x + 8, th + nh - 6], fill=c)
        d.text((x + 18, th + 4), nm, fill=(240, 240, 240), font=font(22))
    y = th + nh
    for r, (a, b) in enumerate(ims):
        o.paste(a, (gap, y))
        o.paste(b, (gap * 2 + a.width, y))
        if row_labels:
            lab = row_labels[r]
            f = font(20)
            tw = d.textlength(lab, font=f)
            d.rectangle([gap, y, gap + tw + 16, y + 30], fill=(20, 20, 30))
            d.text((gap + 8, y + 3), lab, fill=GOLD, font=f)
        y += h + gap
    o.save(os.path.join(OUT, out), quality=86, optimize=True)
    print(out, o.size)


def lineup(out, src, title, sub):
    im = Image.open(src).convert("RGB")
    W, H = im.size
    o = Image.new("RGB", (W, H + 64), BG)
    o.paste(im, (0, 64))
    d = ImageDraw.Draw(o)
    d.text((14, 12), title, fill=GOLD, font=font(34))
    tw = d.textlength(title, font=font(34))
    d.text((24 + tw, 22), sub, fill=(190, 185, 200), font=font(20, False))
    f = font(24)
    for k, (nm, c) in enumerate(zip(NAMES, COLS)):
        x = 30 if k == 0 else W - 30 - int(d.textlength(nm, font=f)) - 26
        d.rectangle([x, H + 64 - 50, x + int(d.textlength(nm, font=f)) + 26, H + 64 - 12], fill=(20, 20, 30))
        d.rectangle([x, H + 64 - 50, x + 7, H + 64 - 12], fill=c)
        d.text((x + 16, H + 64 - 47), nm, fill=(240, 240, 240), font=f)
    o.save(os.path.join(OUT, out), quality=86, optimize=True)
    print(out, o.size)


if __name__ == "__main__":
    # rest pose, four views
    for i, (v, ru) in enumerate((("front", "спереди"), ("threeq", "3/4"), ("side", "сбоку"), ("back", "сзади"))):
        card("pair_%02d_rest_%s.jpg" % (i + 1, v), "Стойка — " + ru,
             [(f"{V9}/v9g_rest_0_{v}.png", f"{LI}/lg_rest_0_{v}.png")], 900,
             sub="одинаковая камера, свет и рост 1.80 м")
    card("pair_05_face.jpg", "Лицо крупно", [(f"{V9}/v9ff_rest_0_face.png", f"{LI}/lf_rest_0_face.png")], 640,
         sub="одна и та же камера на высоте глаз")
    card("pair_06_hands.jpg", "Руки", [(f"{V9}/v9hl_rest_0_front.png", f"{LI}/lh_rest_0_front.png"),
                                       (f"{V9}/v9hl_rest_0_side.png", f"{LI}/lh_rest_0_side.png")], 520,
         row_labels=["спереди", "сбоку"])
    for i, (c, f1, f2) in enumerate(CLIPS):
        card("pair_%02d_%s.jpg" % (i + 7, c), RU[c],
             [(f"{V9}/v9c_{c}_{f1}_threeq.png", f"{LI}/lc_{c}_{f1}_threeq.png"),
              (f"{PA}/sa_{c}_{f2}_lthreeq.png", f"{PA}/la_{c}_{f2}_lthreeq.png")], 760,
             sub=f"клип {c}: кадр {f1} справа-спереди и кадр {f2} слева-спереди",
             row_labels=[f"кадр {f1}", f"кадр {f2}"])
    card("pair_20_walk.jpg", "Цикл ходьбы сбоку",
         [(f"{V9}/v9w_Walking_A_{f}_side.png", f"{LI}/lw_Walking_A_{f}_side.png") for f in (0, 8, 16, 24)], 560,
         row_labels=[f"кадр {f}" for f in (0, 8, 16, 24)])
    # lineups (both in the same scene)
    LN = [("rest_0_front", "Рядом — спереди", "одна сцена"), ("rest_0_threeq", "Рядом — 3/4", "одна сцена"),
          ("rest_0_back", "Рядом — сзади", "одна сцена"), ("Idle_20_front", "Рядом — ожидание", "Idle, кадр 20"),
          ("Spellcast_Shoot_15_threeq", "Рядом — заклинание", "Spellcast_Shoot, кадр 15"),
          ("Cheer_25_front", "Рядом — радость", "Cheer, кадр 25"),
          ("2H_Melee_Attack_Chop_14_threeq", "Рядом — удар", "2H_Melee_Attack_Chop, кадр 14"),
          ("Running_A_6_lthreeq", "Рядом — бег", "Running_A, кадр 6")]
    for i, (k, t, s) in enumerate(LN):
        p = f"{PA}/ln_{k}.png"
        if os.path.exists(p):
            lineup("lineup_%02d_%s.jpg" % (i + 1, k.lower()), p, t, s)


def strip_card(out, title, left, right, labels, h, sub=None):
    """two rows (Seraphine row, Lisa row) of matching frames."""
    A = [fit(p, h) for p in left]; B = [fit(p, h) for p in right]
    gap = 8; lab = 230
    W = lab + sum(i.width for i in A) + gap * (len(A) + 1)
    th = 64 if sub is None else 92
    H = th + 34 + 2 * (h + gap) + gap
    o = Image.new("RGB", (W, H), BG); d = ImageDraw.Draw(o)
    d.text((gap + 4, 12), title, fill=GOLD, font=font(34))
    if sub:
        d.text((gap + 6, 56), sub, fill=(190, 185, 200), font=font(20, False))
    x = lab + gap
    for im, t in zip(A, labels):
        d.text((x + 6, th + 4), t, fill=GOLD, font=font(20)); x += im.width + gap
    for r, (row, nm, c) in enumerate(((A, NAMES[0], COLS[0]), (B, NAMES[1], COLS[1]))):
        y = th + 34 + r * (h + gap)
        d.rectangle([gap, y, lab - 4, y + h], fill=(34, 31, 44)); d.rectangle([gap, y, gap + 8, y + h], fill=c)
        for k, word in enumerate(nm.split(" · ")):
            d.text((gap + 20, y + h // 2 - 30 + k * 34), word, fill=(240, 240, 240), font=font(26 if k == 0 else 20, k == 0))
        x = lab + gap
        for im in row:
            o.paste(im, (x, y)); x += im.width + gap
    o.save(os.path.join(OUT, out), quality=86, optimize=True); print(out, o.size)


def overview(out):
    """all 13 clips: one Seraphine|Lisa pair per cell."""
    h = 300; cells = []
    for c, f1, f2 in CLIPS:
        a = fit(f"{V9}/v9c_{c}_{f1}_threeq.png", h); b = fit(f"{LI}/lc_{c}_{f1}_threeq.png", h)
        cell = Image.new("RGB", (a.width + b.width + 4, h + 34), BG)
        cell.paste(a, (0, 34)); cell.paste(b, (a.width + 4, 34))
        dd = ImageDraw.Draw(cell); dd.text((4, 4), RU[c], fill=GOLD, font=font(20))
        dd.rectangle([0, 34, 5, h + 34], fill=COLS[0]); dd.rectangle([cell.width - 6, 34, cell.width, h + 34], fill=COLS[1])
        cells.append(cell)
    cols = 5; cw, ch = cells[0].size; g = 10
    rows = (len(cells) + cols - 1) // cols
    o = Image.new("RGB", (cols * (cw + g) + g, 70 + rows * (ch + g) + g), BG); d = ImageDraw.Draw(o)
    d.text((g + 4, 14), "Все клипы парами: слева Серафина (синяя метка), справа Лиза (красная метка)", fill=GOLD, font=font(30))
    for k, cell in enumerate(cells):
        o.paste(cell, (g + (k % cols) * (cw + g), 70 + (k // cols) * (ch + g)))
    o.save(os.path.join(OUT, out), quality=86, optimize=True); print(out, o.size)


if __name__ == "__main__":
    os.remove(os.path.join(OUT, "pair_20_walk.jpg")) if os.path.exists(os.path.join(OUT, "pair_20_walk.jpg")) else None
    fr = (0, 8, 16, 24)
    strip_card("pair_20_walk.jpg", "Цикл ходьбы сбоку", [f"{V9}/v9w_Walking_A_{f}_side.png" for f in fr],
               [f"{LI}/lw_Walking_A_{f}_side.png" for f in fr], [f"кадр {f}" for f in fr], 520,
               sub="Walking_A, одинаковые кадры и камера")
    overview("pairs_00_overview.jpg")


def wide_clip(out, c, f1, f2):
    """landscape variant (for slides): S f1 | L f1 || S f2 | L f2."""
    h = 820; g = 10
    ims = [fit(f"{V9}/v9c_{c}_{f1}_threeq.png", h), fit(f"{LI}/lc_{c}_{f1}_threeq.png", h),
           fit(f"{PA}/sa_{c}_{f2}_lthreeq.png", h), fit(f"{PA}/la_{c}_{f2}_lthreeq.png", h)]
    W = sum(i.width for i in ims) + g * 6
    o = Image.new("RGB", (W, h + 120), BG); d = ImageDraw.Draw(o)
    d.text((g + 4, 12), RU[c], fill=GOLD, font=font(36))
    d.text((g + 10 + d.textlength(RU[c], font=font(36)) + 14, 24), f"клип {c}", fill=(190, 185, 200), font=font(22, False))
    x = g
    for k, im in enumerate(ims):
        if k == 2: x += g * 2
        nm, col = NAMES[k % 2], COLS[k % 2]
        d.rectangle([x, 70, x + im.width, 108], fill=(34, 31, 44)); d.rectangle([x, 70, x + 7, 108], fill=col)
        d.text((x + 16, 76), f"{nm.split(' · ')[0]} · кадр {(f1, f2)[k // 2]}", fill=(240, 240, 240), font=font(20))
        o.paste(im, (x, 112)); x += im.width + g
    os.makedirs(os.path.join(OUT, "wide"), exist_ok=True)
    o.save(os.path.join(OUT, "wide", out), quality=86, optimize=True); print(out, o.size)


if __name__ == "__main__":
    for i, (c, f1, f2) in enumerate(CLIPS):
        wide_clip("wide_%02d_%s.jpg" % (i + 7, c), c, f1, f2)
