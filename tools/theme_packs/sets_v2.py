"""
ธีมชุดตกแต่งรอบ 2 (วาดด้วยโค้ดทั้งหมด = งานต้นฉบับ ใช้จำหน่ายได้)
- แก๊งแมวขี้เล่น (cat-gang) / Pixel Adventure (pixel-adventure) / Magic Sword (magic-sword)
- แต่ละธีม: ไอคอน 11 หน้าที่ (ภาพขาวพื้นใส) + พื้นหลัง/แถบหัว/แชท สว่าง-มืด + ภาพหน้าว่าง + ภาพตอนโหลด + ภาพปกในร้าน
ไอคอนต้องคงความหมายเดิม: ย้อนกลับชี้ซ้าย, ส่งชี้ขวา, บ้าน = หน้าหลัก ฯลฯ
"""
import math
import os
from contextlib import contextmanager
import random
import shutil
import sys

from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_packs as mp  # noqa: E402
from make_packs import SS, canvas, finish, rgba, save, sparkle, vertical_gradient  # noqa: E402

W = (255, 255, 255, 255)
CUT = (0, 0, 0, 0)
ICON_KEYS = ['back', 'nav_home', 'nav_shop', 'nav_group', 'nav_map', 'nav_activity',
             'search', 'chat', 'bell', 'compose', 'send']


def ic():
    img = mp.icon_canvas()
    return img, ImageDraw.Draw(img)


def line(d, pts, width=26, fill=W):
    d.line(pts, fill=fill, width=width, joint='curve')
    r = width / 2
    for x, y in (pts[0], pts[-1]):
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill)


def paw(d, cx, cy, s, fill):
    d.ellipse([cx - 34 * s, cy - 10 * s, cx + 34 * s, cy + 40 * s], fill=fill)
    for dx, dy in ((-40, -34), (-14, -56), (14, -56), (40, -34)):
        d.ellipse([cx + (dx - 13) * s, cy + (dy - 15) * s, cx + (dx + 13) * s, cy + (dy + 15) * s], fill=fill)


def ears(d, x1, x2, y, h, fill):
    w = (x2 - x1)
    d.polygon([(x1, y), (x1 + w * 0.08, y - h), (x1 + w * 0.42, y)], fill=fill)
    d.polygon([(x2, y), (x2 - w * 0.08, y - h), (x2 - w * 0.42, y)], fill=fill)


# =======================================================
# Magic Sword: ภาพเงาเต็ม + ช่องตัดรายละเอียด (อ่านง่ายตอนเล็ก)
# =======================================================

def ms_back():
    img, d = ic()
    d.polygon([(30, 192), (92, 160), (246, 160), (246, 224), (92, 224)], fill=W)
    d.line([(104, 192), (232, 192)], fill=CUT, width=10)
    d.rounded_rectangle([246, 112, 280, 272], radius=16, fill=W)
    d.rounded_rectangle([280, 168, 332, 216], radius=10, fill=W)
    d.ellipse([324, 158, 364, 226], fill=W)
    return mp.icon_finish(img)


def ms_home():
    img, d = ic()
    for x in (52, 254):
        d.rectangle([x, 120, x + 78, 330], fill=W)
        for k in range(3):
            d.rectangle([x + k * 30, 92, x + k * 30 + 18, 122], fill=W)
    d.rectangle([116, 168, 268, 330], fill=W)
    for k in range(4):
        d.rectangle([122 + k * 40, 140, 142 + k * 40, 170], fill=W)
    d.rounded_rectangle([160, 236, 224, 340], radius=30, fill=CUT)
    line(d, [(90, 92), (90, 40)], width=12)
    d.polygon([(96, 40), (140, 54), (96, 68)], fill=W)
    return mp.icon_finish(img)


def ms_shop():
    img, d = ic()
    d.ellipse([66, 142, 318, 340], fill=W)
    d.polygon([(132, 156), (252, 156), (230, 104), (154, 104)], fill=W)
    d.ellipse([120, 60, 264, 118], fill=W)
    d.line([(122, 150), (262, 150)], fill=CUT, width=14)
    d.ellipse([150, 208, 234, 292], outline=CUT, width=16)
    sparkle(d, 192, 250, 22, CUT)
    return mp.icon_finish(img)


def ms_group():
    img, d = ic()
    d.polygon([(192, 34), (334, 84), (322, 214), (192, 350), (62, 214), (50, 84)], fill=W)
    d.ellipse([158, 108, 226, 176], fill=CUT)
    d.chord([116, 188, 268, 336], 180, 360, fill=CUT)
    return mp.icon_finish(img)


def ms_map():
    img, d = ic()
    d.ellipse([86, 34, 298, 246], fill=W)
    d.polygon([(110, 196), (274, 196), (192, 350)], fill=W)
    sparkle(d, 192, 140, 78, CUT)
    d.ellipse([178, 126, 206, 154], fill=W)
    return mp.icon_finish(img)


def ms_activity():
    img, d = ic()
    d.rounded_rectangle([66, 56, 318, 334], radius=26, fill=W)
    d.line([(112, 70), (112, 320)], fill=CUT, width=12)
    d.polygon([(250, 30), (290, 30), (290, 118), (270, 100), (250, 118)], fill=W)
    d.line([(246, 56), (294, 56)], fill=CUT, width=6)
    sparkle(d, 214, 198, 70, CUT)
    return mp.icon_finish(img)


def ms_search():
    img, d = ic()
    d.ellipse([52, 46, 262, 256], outline=W, width=32)
    line(d, [(236, 232), (334, 330)], width=44)
    sparkle(d, 157, 151, 50, W)
    return mp.icon_finish(img)


def ms_chat():
    img, d = ic()
    d.rounded_rectangle([38, 54, 346, 262], radius=72, fill=W)
    d.polygon([(92, 236), (176, 250), (58, 344)], fill=W)
    sparkle(d, 192, 158, 56, CUT)
    return mp.icon_finish(img)


def ms_bell():
    img, d = ic()
    d.pieslice([96, 70, 288, 262], 180, 360, fill=W)
    d.rectangle([96, 164, 288, 258], fill=W)
    d.rounded_rectangle([54, 246, 330, 290], radius=22, fill=W)
    d.ellipse([164, 290, 220, 346], fill=W)
    sparkle(d, 314, 64, 36, W)
    sparkle(d, 74, 96, 24, W)
    sparkle(d, 192, 196, 34, CUT)
    return mp.icon_finish(img)


def ms_compose():
    img, d = ic()
    mp.leaf(d, 330, 40, 300, 118, math.radians(132), W)
    d.line([(328, 42), (110, 284)], fill=CUT, width=10)
    d.polygon([(118, 270), (64, 344), (142, 300)], fill=W)
    line(d, [(78, 70), (78, 150)], width=26)
    line(d, [(38, 110), (118, 110)], width=26)
    return mp.icon_finish(img)


def ms_send():
    img, d = ic()
    line(d, [(56, 192), (262, 192)], width=32)
    d.polygon([(236, 112), (356, 192), (236, 272)], fill=W)
    line(d, [(60, 192), (26, 146)], width=20)
    line(d, [(60, 192), (26, 238)], width=20)
    sparkle(d, 150, 112, 30, W)
    return mp.icon_finish(img)


# =======================================================
# แก๊งแมวขี้เล่น: ภาพเงามน ๆ + หูแมว / อุ้งเท้า
# =======================================================

def cat_back():
    img, d = ic()
    d.polygon([(40, 192), (150, 92), (150, 292)], fill=W)
    d.rounded_rectangle([130, 160, 300, 224], radius=32, fill=W)
    paw(d, 318, 300, 0.62, W)
    return mp.icon_finish(img)


def cat_home():
    img, d = ic()
    d.polygon([(40, 186), (192, 60), (344, 186)], fill=W)
    ears(d, 96, 288, 120, 70, W)
    d.rounded_rectangle([82, 170, 302, 334], radius=34, fill=W)
    d.rounded_rectangle([162, 236, 222, 334], radius=26, fill=CUT)
    return mp.icon_finish(img)


def cat_shop():
    img, d = ic()
    d.arc([120, 54, 264, 194], 200, 340, fill=W, width=26)
    d.rounded_rectangle([60, 132, 324, 334], radius=40, fill=W)
    d.ellipse([112, 200, 248, 272], fill=CUT)
    d.polygon([(240, 236), (292, 200), (292, 272)], fill=CUT)
    d.ellipse([132, 222, 150, 240], fill=W)
    return mp.icon_finish(img)


def cat_group():
    img, d = ic()
    for cx, cy, r in ((96, 212, 58), (288, 212, 58), (192, 176, 80)):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=W)
        ears(d, cx - r * 0.95, cx + r * 0.95, cy - r * 0.55, r * 0.85, W)
    for cx, cy, r in ((96, 212, 58), (288, 212, 58), (192, 176, 80)):
        for ex in (-0.38, 0.38):
            d.ellipse([cx + ex * r - r * 0.12, cy - r * 0.12, cx + ex * r + r * 0.12, cy + r * 0.12], fill=CUT)
    d.rounded_rectangle([40, 290, 344, 342], radius=26, fill=W)
    return mp.icon_finish(img)


def cat_map():
    img, d = ic()
    d.ellipse([86, 34, 298, 246], fill=W)
    d.polygon([(110, 196), (274, 196), (192, 350)], fill=W)
    paw(d, 192, 150, 0.72, CUT)
    return mp.icon_finish(img)


def cat_activity():
    img, d = ic()
    d.rounded_rectangle([56, 78, 328, 334], radius=40, fill=W)
    for x in (120, 264):
        line(d, [(x, 44), (x, 106)], width=30)
    d.rectangle([56, 128, 328, 144], fill=CUT)
    paw(d, 192, 248, 0.7, CUT)
    return mp.icon_finish(img)


def cat_search():
    img, d = ic()
    ears(d, 70, 244, 92, 70, W)
    d.ellipse([56, 60, 258, 262], outline=W, width=32)
    line(d, [(234, 238), (330, 334)], width=44)
    return mp.icon_finish(img)


def cat_chat():
    img, d = ic()
    ears(d, 56, 328, 112, 84, W)
    d.rounded_rectangle([40, 88, 344, 280], radius=80, fill=W)
    d.polygon([(100, 258), (178, 270), (70, 346)], fill=W)
    for x in (140, 244):
        d.ellipse([x - 14, 166, x + 14, 194], fill=CUT)
    return mp.icon_finish(img)


def cat_bell():
    img, d = ic()
    ears(d, 96, 288, 118, 76, W)
    d.pieslice([96, 76, 288, 268], 180, 360, fill=W)
    d.rectangle([96, 170, 288, 262], fill=W)
    d.rounded_rectangle([60, 250, 324, 292], radius=21, fill=W)
    d.ellipse([166, 292, 218, 344], fill=W)
    return mp.icon_finish(img)


def cat_compose():
    img, d = ic()
    d.polygon([(110, 330), (60, 344), (74, 294)], fill=W)
    line(d, [(110, 300), (300, 110)], width=64)
    d.line([(118, 292), (292, 118)], fill=CUT, width=8)
    line(d, [(84, 60), (84, 150)], width=26)
    line(d, [(40, 105), (128, 105)], width=26)
    paw(d, 300, 300, 0.42, W)
    return mp.icon_finish(img)


def cat_send():
    img, d = ic()
    d.polygon([(40, 80), (350, 192), (40, 304), (92, 192)], fill=W)
    d.polygon([(92, 192), (206, 192), (60, 270)], fill=CUT)
    return mp.icon_finish(img)


# =======================================================
# Pixel Adventure: ภาพพิกเซล 16x16 (คมชัด ไม่เบลอ)
# =======================================================

PX = {
    'back': [
        '................', '................', '................', '.....##.........',
        '....###.........', '...####.........', '..#############.', '.##############.',
        '.##############.', '..#############.', '...####.........', '....###.........',
        '.....##.........', '................', '................', '................'],
    'nav_home': [
        '................', '.......##.......', '......####......', '.....######.....',
        '....########....', '...##########...', '..############..', '.##############.',
        '...##########...', '...##########...', '...###....###...', '...###....###...',
        '...###....###...', '...###....###...', '...##########...', '................'],
    'nav_shop': [
        '................', '................', '...##########...', '..############..',
        '.##############.', '.##############.', '.######..######.', '................',
        '.######..######.', '.##############.', '.##############.', '.##############.',
        '.##############.', '.##############.', '................', '................'],
    'nav_group': [
        '................', '.......##.......', '......####......', '..##..####..##..',
        '.####..##..####.', '.####......####.', '..##..####..##..', '.....######.....',
        '.###.######.###.', '####.######.####', '####.######.####', '####........####',
        '................', '................', '................', '................'],
    'nav_map': [
        '................', '.....######.....', '....########....', '...####..####...',
        '...###....###...', '...###....###...', '...####..####...', '....########....',
        '....########....', '.....######.....', '......####......', '......####......',
        '.......##.......', '.......##.......', '................', '................'],
    'nav_activity': [
        '................', '..############..', '..#..........#..', '..#.########.#..',
        '..#..........#..', '..#.########.#..', '..#..........#..', '..#.#######..#..',
        '..#..........#..', '..#.######...#..', '..#..........#..', '..############..',
        '..##########....', '................', '................', '................'],
    'search': [
        '................', '....######......', '...########.....', '..###....###....',
        '..##......##....', '..##......##....', '..##......##....', '..###....###....',
        '...########.....', '....#######.....', '.........###....', '..........###...',
        '...........###..', '............##..', '................', '................'],
    'chat': [
        '................', '................', '.##############.', '.##############.',
        '.###........###.', '.##..######..##.', '.###........###.', '.##..####....##.',
        '.###........###.', '.##############.', '.##############.', '...###..........',
        '...##...........', '...#............', '................', '................'],
    'bell': [
        '.......##.......', '......####......', '.....######.....', '....########....',
        '....########....', '...##########...', '...##########...', '...##########...',
        '...##########...', '..############..', '.##############.', '.##############.',
        '................', '......####......', '.......##.......', '................'],
    'compose': [
        '................', '..##........###.', '..##.......####.', '######....####..',
        '######...####...', '..##....####....', '..##...####.....', '......####......',
        '.....####.......', '....####........', '...####.........', '..###...........',
        '..##............', '.##.............', '................', '................'],
    'send': [
        '................', '................', '................', '.........##.....',
        '.........###....', '.........####...', '.#############..', '.##############.',
        '.##############.', '.#############..', '.........####...', '.........###....',
        '.........##.....', '................', '................', '................'],
}


def pixel_image(rows, color, size):
    """ภาพพิกเซล 16x16 ขยายแบบไม่เบลอ (size ควรเป็นพหุคูณของ 16)"""
    img = Image.new('RGBA', (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch == '#':
                img.putpixel((x, y), color)
    return img.resize((size, size), Image.NEAREST)


def pixel_icon(rows):
    return pixel_image(rows, W, 96)


# =======================================================
# ภาพตกแต่ง
# =======================================================

@contextmanager
def over(img):
    """วาดบนชั้นโปร่งใสแยกแล้วค่อยผสมลงภาพ
    (ImageDraw บนภาพ RGBA จะแทนที่พิกเซลรวมค่าโปร่งใส ไม่ผสมสี → ลายสีจางจะกลายเป็นรูโหว่)"""
    layer = Image.new('RGBA', img.size, (0, 0, 0, 0))
    yield ImageDraw.Draw(layer)
    img.alpha_composite(layer)


def tile_pattern(w, h, base, draw_one, step, seed):
    img = canvas(w, h, base)
    rnd = random.Random(seed)
    with over(img) as d:
        for y in range(0, h * SS + step * SS, step * SS):
            for x in range(0, w * SS + step * SS, step * SS):
                ox = rnd.uniform(-0.3, 0.3) * step * SS
                oy = rnd.uniform(-0.3, 0.3) * step * SS
                draw_one(d, x + ox, y + oy, rnd)
    return img


def castle_silhouette(d, cx, base_y, s, color, window=None):
    for x in (-110, 60):
        d.rectangle([cx + x * s, base_y - 120 * s, cx + (x + 50) * s, base_y], fill=color)
        for k in range(3):
            d.rectangle([cx + (x + k * 19) * s, base_y - 136 * s, cx + (x + k * 19 + 11) * s, base_y - 118 * s], fill=color)
    d.rectangle([cx - 66 * s, base_y - 90 * s, cx + 66 * s, base_y], fill=color)
    for k in range(5):
        d.rectangle([cx + (-62 + k * 27) * s, base_y - 104 * s, cx + (-50 + k * 27) * s, base_y - 88 * s], fill=color)
    d.polygon([(cx - 92 * s, base_y - 136 * s), (cx - 85 * s, base_y - 170 * s), (cx - 78 * s, base_y - 136 * s)], fill=color)
    if window:
        for wx, wy in ((-85, -92), (85, -92), (-34, -58), (34, -58)):
            d.rounded_rectangle([cx + (wx - 6) * s, base_y + (wy - 12) * s, cx + (wx + 6) * s, base_y + (wy + 8) * s], radius=5 * s, fill=window)
        d.rounded_rectangle([cx - 18 * s, base_y - 40 * s, cx + 18 * s, base_y], radius=16 * s, fill=window)


def crystal(d, cx, cy, h, color, edge):
    pts = [(cx, cy - h), (cx + h * 0.42, cy - h * 0.25), (cx + h * 0.3, cy + h * 0.6), (cx, cy + h), (cx - h * 0.3, cy + h * 0.6), (cx - h * 0.42, cy - h * 0.25)]
    d.polygon(pts, fill=color)
    d.line([(cx, cy - h), (cx, cy + h)], fill=edge, width=max(2, int(h * 0.05)))


def sword(d, x1, y1, x2, y2, blade, guard, s):
    """ดาบ: ปลายแหลมที่ (x1, y1) ด้ามที่ (x2, y2)"""
    ang = math.atan2(y2 - y1, x2 - x1)
    ux, uy = math.cos(ang), math.sin(ang)
    px, py = -uy, ux
    bw = 15 * s
    gx, gy = x1 + (x2 - x1) * 0.76, y1 + (y2 - y1) * 0.76
    sx, sy = x1 + ux * 44 * s, y1 + uy * 44 * s
    d.polygon([(x1, y1), (sx + px * bw, sy + py * bw), (gx + px * bw, gy + py * bw),
               (gx - px * bw, gy - py * bw), (sx - px * bw, sy - py * bw)], fill=blade)
    d.line([(gx - px * 62 * s, gy - py * 62 * s), (gx + px * 62 * s, gy + py * 62 * s)], fill=guard, width=int(22 * s))
    d.line([(gx, gy), (x2, y2)], fill=guard, width=int(16 * s))
    d.ellipse([x2 - 20 * s, y2 - 20 * s, x2 + 20 * s, y2 + 20 * s], fill=guard)


def magic_sword_assets(folder):
    files = {}
    modes = {
        'light': dict(bg=rgba('#F3F1EA'), bg2=rgba('#E8E3D3'), ink=(47, 79, 168, 40), gold=(212, 162, 58, 255), sil=(47, 79, 168, 70), crystal=(120, 150, 230, 150)),
        'dark': dict(bg=rgba('#0E1424'), bg2=rgba('#151E36'), ink=(143, 168, 255, 34), gold=(231, 185, 90, 255), sil=(143, 168, 255, 60), crystal=(143, 168, 255, 120)),
    }
    for mode, c in modes.items():
        # พื้นหลังหน้า: ประกายจาง + ปราสาท/คริสตัลมุมล่าง (เนื้อหาหลักอยู่บนการ์ด ไม่บังตัวอักษร)
        w, h = 1080, 1920
        img = canvas(w, h)
        img.alpha_composite(vertical_gradient(w * SS, h * SS, c['bg'], c['bg2']))
        rnd = random.Random(31)
        with over(img) as d:
            for _ in range(70):
                sparkle(d, rnd.uniform(0, w) * SS, rnd.uniform(0, h) * SS, rnd.uniform(6, 13) * SS, c['ink'])
        with over(img) as d:
            castle_silhouette(d, 840 * SS, 1920 * SS, 2.2 * SS, c['sil'])
            crystal(d, 170 * SS, 1780 * SS, 110 * SS, c['crystal'], c['ink'])
        files['bg_' + mode] = save(finish(img, w, h), folder, 'bg_%s.webp' % mode)
        # แถบหัว: ของตกแต่งอยู่ช่องกลาง x 470..690 เท่านั้น
        w, h = 1080, 420
        img = canvas(w, h)
        img.alpha_composite(vertical_gradient(w * SS, h * SS, c['bg2'][:3] + (230,), c['bg'][:3] + (0,)))
        with over(img) as d:
            castle_silhouette(d, 580 * SS, 236 * SS, 0.9 * SS, c['sil'][:3] + (130,))
            sparkle(d, 486 * SS, 56 * SS, 16 * SS, c['gold'])
            sparkle(d, 676 * SS, 150 * SS, 11 * SS, c['gold'])
        files['header_' + mode] = save(finish(img, w, h), folder, 'header_%s.webp' % mode)
        w, h = 1080, 1920
        img = tile_pattern(w, h, c['bg'], lambda dd, x, y, r: sparkle(dd, x, y, r.uniform(7, 12) * SS, c['ink']), 150, 7)
        files['chat_' + mode] = save(finish(img, w, h), folder, 'chat_%s.webp' % mode)
    w, h = 600, 420
    img = canvas(w, h)
    d = ImageDraw.Draw(img)
    d.polygon([(300 * SS, 70 * SS), (420 * SS, 110 * SS), (408 * SS, 250 * SS), (300 * SS, 360 * SS), (192 * SS, 250 * SS), (180 * SS, 110 * SS)], fill=rgba('#2F4FA8'))
    d.polygon([(300 * SS, 100 * SS), (390 * SS, 130 * SS), (380 * SS, 240 * SS), (300 * SS, 326 * SS), (220 * SS, 240 * SS), (210 * SS, 130 * SS)], outline=rgba('#D4A23A'), width=8 * SS)
    sword(d, 120 * SS, 380 * SS, 470 * SS, 60 * SS, rgba('#C9D3E6'), rgba('#D4A23A'), SS)
    crystal(d, 300 * SS, 200 * SS, 52 * SS, rgba('#8FA8FF'), rgba('#E3E8F7'))
    files['empty'] = save(finish(img, w, h), folder, 'empty.webp')
    img = canvas(w, h)
    d = ImageDraw.Draw(img)
    crystal(d, 300 * SS, 200 * SS, 120 * SS, rgba('#8FA8FF'), rgba('#E3E8F7'))
    for k in range(8):
        a = k * math.pi / 4
        sparkle(d, (300 + 175 * math.cos(a)) * SS, (200 + 150 * math.sin(a)) * SS, 14 * SS, rgba('#D4A23A'))
    files['loading'] = save(finish(img, w, h), folder, 'loading.webp')
    return files


def magic_sword_cover():
    w, h = 1080, 540
    img = canvas(w, h)
    img.alpha_composite(vertical_gradient(w * SS, h * SS, rgba('#1B2A5C'), rgba('#2F4FA8')))
    rnd = random.Random(5)
    with over(img) as d:
        for _ in range(40):
            sparkle(d, rnd.uniform(0, w) * SS, rnd.uniform(0, h) * SS, rnd.uniform(5, 12) * SS, (231, 185, 90, 200))
    with over(img) as d:
        castle_silhouette(d, 790 * SS, 540 * SS, 2.0 * SS, rgba('#121A33'), window=rgba('#E7B95A'))
    with over(img) as d:
        sword(d, 150 * SS, 500 * SS, 470 * SS, 90 * SS, rgba('#E3E8F7'), rgba('#E7B95A'), 1.4 * SS)
        crystal(d, 560 * SS, 300 * SS, 70 * SS, (143, 168, 255, 230), rgba('#E3E8F7'))
    return finish(img, w, h)


def cat_face(d, cx, cy, r, fur, inner, eye):
    d.ellipse([cx - r, cy - r * 0.9, cx + r, cy + r * 0.9], fill=fur)
    ears(d, cx - r * 0.95, cx + r * 0.95, cy - r * 0.45, r * 0.8, fur)
    for ex in (-0.38, 0.38):
        d.ellipse([cx + ex * r - r * 0.1, cy - r * 0.18, cx + ex * r + r * 0.1, cy + r * 0.05], fill=eye)
    d.polygon([(cx - r * 0.08, cy + r * 0.12), (cx + r * 0.08, cy + r * 0.12), (cx, cy + r * 0.22)], fill=inner)
    for side in (-1, 1):
        for k in (-1, 0, 1):
            d.line([(cx + side * r * 0.25, cy + r * 0.2 + k * r * 0.07), (cx + side * r * 0.8, cy + r * 0.12 + k * r * 0.12)], fill=eye, width=max(2, int(r * 0.03)))


def fish(d, cx, cy, s, color, eye):
    d.ellipse([cx - 60 * s, cy - 30 * s, cx + 40 * s, cy + 30 * s], fill=color)
    d.polygon([(cx + 30 * s, cy), (cx + 78 * s, cy - 32 * s), (cx + 78 * s, cy + 32 * s)], fill=color)
    d.ellipse([cx - 40 * s, cy - 10 * s, cx - 26 * s, cy + 4 * s], fill=eye)


def yarn(d, cx, cy, r, color, line_color):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color)
    for k in range(5):
        d.arc([cx - r + k * r * 0.1, cy - r + k * r * 0.15, cx + r - k * r * 0.1, cy + r - k * r * 0.15], 20, 300, fill=line_color, width=max(2, int(r * 0.07)))


def cat_gang_assets(folder):
    files = {}
    modes = {
        'light': dict(bg=rgba('#FFF8F1'), paw=(224, 122, 79, 30), fur=rgba('#F2A36F'), inner=rgba('#E07A4F'), eye=rgba('#3A2A22')),
        'dark': dict(bg=rgba('#1C1512'), paw=(255, 167, 122, 26), fur=rgba('#C9784A'), inner=rgba('#FFA77A'), eye=rgba('#1C1512')),
    }
    for mode, c in modes.items():
        # พื้นหลังเรียบ อ่านง่าย: รอยเท้าแมวจาง ๆ + แมวมุมล่าง
        w, h = 1080, 1920
        img = tile_pattern(w, h, c['bg'], lambda dd, x, y, r: paw(dd, x, y, r.uniform(0.35, 0.5) * SS, c['paw']), 260, 3)
        with over(img) as d:
            cat_face(d, 900 * SS, 1840 * SS, 150 * SS, c['fur'][:3] + (90,), c['inner'][:3] + (90,), c['eye'][:3] + (90,))
        files['bg_' + mode] = save(finish(img, w, h), folder, 'bg_%s.webp' % mode)
        w, h = 1080, 420
        img = canvas(w, h)
        img.alpha_composite(vertical_gradient(w * SS, h * SS, c['bg'][:3] + (240,), c['bg'][:3] + (0,)))
        with over(img) as d:
            cat_face(d, 580 * SS, 150 * SS, 62 * SS, c['fur'], c['inner'], c['eye'])
            paw(d, 492 * SS, 60 * SS, 0.32 * SS, c['inner'][:3] + (150,))
            paw(d, 668 * SS, 220 * SS, 0.26 * SS, c['inner'][:3] + (150,))
        files['header_' + mode] = save(finish(img, w, h), folder, 'header_%s.webp' % mode)
        w, h = 1080, 1920
        img = tile_pattern(w, h, c['bg'], lambda dd, x, y, r: paw(dd, x, y, r.uniform(0.3, 0.42) * SS, c['paw']), 200, 9)
        files['chat_' + mode] = save(finish(img, w, h), folder, 'chat_%s.webp' % mode)
    # หน้าว่าง: แมวหลับ
    w, h = 600, 420
    img = canvas(w, h)
    d = ImageDraw.Draw(img)
    d.ellipse([140 * SS, 300 * SS, 460 * SS, 380 * SS], fill=(224, 122, 79, 50))
    d.ellipse([170 * SS, 170 * SS, 430 * SS, 350 * SS], fill=rgba('#F2A36F'))
    cat_face(d, 300 * SS, 170 * SS, 90 * SS, rgba('#F2A36F'), rgba('#E07A4F'), rgba('#3A2A22'))
    for ex in (-0.38, 0.38):
        d.rectangle([(300 + ex * 90 - 12) * SS, 150 * SS, (300 + ex * 90 + 12) * SS, 168 * SS], fill=rgba('#F2A36F'))
        d.arc([(300 + ex * 90 - 12) * SS, 148 * SS, (300 + ex * 90 + 12) * SS, 172 * SS], 0, 180, fill=rgba('#3A2A22'), width=4 * SS)
    for k, (x, y) in enumerate(((440, 110), (470, 80), (500, 50))):
        d.ellipse([(x - 8 - k * 2) * SS, (y - 8 - k * 2) * SS, (x + 8 + k * 2) * SS, (y + 8 + k * 2) * SS], outline=rgba('#E07A4F'), width=3 * SS)
    files['empty'] = save(finish(img, w, h), folder, 'empty.webp')
    # กำลังโหลด: แมว + ไหมพรม
    img = canvas(w, h)
    d = ImageDraw.Draw(img)
    yarn(d, 420 * SS, 280 * SS, 60 * SS, rgba('#F2B05E'), rgba('#E07A4F'))
    cat_face(d, 230 * SS, 220 * SS, 95 * SS, rgba('#F2A36F'), rgba('#E07A4F'), rgba('#3A2A22'))
    files['loading'] = save(finish(img, w, h), folder, 'loading.webp')
    return files


def cat_gang_cover():
    w, h = 1080, 540
    img = canvas(w, h, rgba('#FFE9DC'))
    rnd = random.Random(2)
    with over(img) as d:
        for _ in range(18):
            paw(d, rnd.uniform(0, w) * SS, rnd.uniform(0, h) * SS, rnd.uniform(0.4, 0.7) * SS, (224, 122, 79, 60))
    with over(img) as d:
        fish(d, 920 * SS, 110 * SS, 1.3 * SS, rgba('#5B9BD5'), rgba('#FFFFFF'))
        yarn(d, 120 * SS, 440 * SS, 70 * SS, rgba('#F2B05E'), rgba('#E07A4F'))
        for k, (cx, fur) in enumerate(((330, '#F2A36F'), (560, '#E9C39B'), (790, '#8A7466'))):
            cat_face(d, cx * SS, (340 - (k % 2) * 34) * SS, 118 * SS, rgba(fur), rgba('#E07A4F'), rgba('#3A2A22'))
    return finish(img, w, h)


def px_block(d, x, y, s, color):
    d.rectangle([x, y, x + s - 1, y + s - 1], fill=color)


def pixel_cloud(d, x, y, s, color):
    for dx, dy, cw in ((2, 0, 4), (1, 1, 7), (0, 2, 10), (0, 3, 10)):
        for k in range(cw):
            px_block(d, x + (dx + k) * s, y + dy * s, s, color)


COIN = ['................', '.....######.....', '...##########...', '..####....####..', '..###..##..###..', '.###..###...###.',
        '.###..###...###.', '.###..###...###.', '.###..###...###.', '.###..###...###.', '..###..##..###..', '..####....####..',
        '...##########...', '.....######.....', '................', '................']

CHEST = ['................', '................', '....########....', '...##########...', '..############..', '..############..',
         '..######..####..', '................', '..#####.##.###..', '..#####....###..', '..############..', '..############..',
         '..############..', '................', '................', '................']


def pixel_adventure_assets(folder):
    files = {}
    modes = {
        'light': dict(top=rgba('#BFE3FF'), bottom=rgba('#F4F1E6'), cloud=(255, 255, 255, 220), grass=rgba('#7CC46A'), dirt=rgba('#C9A26A'), star=None, coin=rgba('#F2B233'), house=rgba('#B0643A')),
        'dark': dict(top=rgba('#0B1020'), bottom=rgba('#111622'), cloud=(90, 110, 160, 120), grass=rgba('#2F6B3A'), dirt=rgba('#4A3A28'), star=(255, 240, 180, 200), coin=rgba('#F7C548'), house=rgba('#6B4A2E')),
    }
    for mode, c in modes.items():
        # พื้นหลัง: ฟ้า เมฆ พื้นหญ้า บ้านพิกเซลมุมล่าง
        w, h = 1080, 1920
        img = Image.new('RGBA', (w, h))
        img.alpha_composite(vertical_gradient(w, h, c['top'], c['bottom']))
        rnd = random.Random(12)
        with over(img) as d:
            if c['star']:
                for _ in range(80):
                    px_block(d, rnd.randrange(0, w, 8), rnd.randrange(0, 1300, 8), 8, c['star'])
            for _ in range(6):
                pixel_cloud(d, rnd.randrange(0, w - 200, 8), rnd.randrange(80, 1100, 8), 16, c['cloud'])
            for x in range(0, w, 24):
                hgt = 1820 + (8 if (x // 24) % 3 == 0 else 0)
                d.rectangle([x, hgt, x + 23, 1860], fill=c['grass'])
            d.rectangle([0, 1860, w, h], fill=c['dirt'])
        img.alpha_composite(pixel_image(PX['nav_home'], c['house'], 128), (56, 1700))
        files['bg_' + mode] = save(img, folder, 'bg_%s.webp' % mode, quality=90)
        w, h = 1080, 420
        img = Image.new('RGBA', (w, h), (0, 0, 0, 0))
        img.alpha_composite(vertical_gradient(w, h, c['top'][:3] + (235,), c['top'][:3] + (0,)))
        with over(img) as d:
            pixel_cloud(d, 496, 40, 12, c['cloud'])
        img.alpha_composite(pixel_image(COIN, c['coin'], 80), (604, 146))
        files['header_' + mode] = save(img, folder, 'header_%s.webp' % mode, quality=90)
        w, h = 1080, 1920
        img = Image.new('RGBA', (w, h), c['bottom'])
        with over(img) as d:
            dot = c['grass'][:3] + (40,)
            for y in range(0, h, 64):
                for x in range((y // 64) % 2 * 32, w, 64):
                    px_block(d, x, y, 8, dot)
        files['chat_' + mode] = save(img, folder, 'chat_%s.webp' % mode, quality=90)
    img = Image.new('RGBA', (600, 420), (0, 0, 0, 0))
    img.alpha_composite(pixel_image(CHEST, rgba('#B07A3A'), 288), (156, 80))
    d = ImageDraw.Draw(img)
    for x, y in ((120, 120), (470, 90), (500, 300), (90, 330)):
        d.rectangle([x, y, x + 23, y + 23], fill=rgba('#F2B233'))
    files['empty'] = save(img, folder, 'empty.webp', quality=90)
    img = Image.new('RGBA', (600, 420), (0, 0, 0, 0))
    img.alpha_composite(pixel_image(COIN, rgba('#F2B233'), 288), (156, 60))
    files['loading'] = save(img, folder, 'loading.webp', quality=90)
    return files


def pixel_adventure_cover():
    w, h = 1080, 540
    img = Image.new('RGBA', (w, h))
    img.alpha_composite(vertical_gradient(w, h, rgba('#8FD3FF'), rgba('#DDF3FF')))
    with over(img) as d:
        for x, y in ((80, 60), (420, 30), (760, 90)):
            pixel_cloud(d, x, y, 16, (255, 255, 255, 240))
        d.rectangle([0, 420, w, 440], fill=rgba('#7CC46A'))
        d.rectangle([0, 440, w, h], fill=rgba('#C9A26A'))
    img.alpha_composite(pixel_image(PX['nav_home'], rgba('#B0643A'), 192), (90, 236))
    img.alpha_composite(pixel_image(CHEST, rgba('#B07A3A'), 240), (430, 220))
    img.alpha_composite(pixel_image(PX['nav_activity'], rgba('#3A5BA8'), 128), (800, 300))
    for x in (300, 360, 700, 760):
        img.alpha_composite(pixel_image(COIN, rgba('#F2B233'), 48), (x, 330))
    return img


# =======================================================
# รายการชุด
# =======================================================

ICONS = {
    'magic-sword': dict(zip(ICON_KEYS, [ms_back, ms_home, ms_shop, ms_group, ms_map, ms_activity, ms_search, ms_chat, ms_bell, ms_compose, ms_send])),
    'cat-gang': dict(zip(ICON_KEYS, [cat_back, cat_home, cat_shop, cat_group, cat_map, cat_activity, cat_search, cat_chat, cat_bell, cat_compose, cat_send])),
    'pixel-adventure': {k: (lambda key=k: pixel_icon(PX[key])) for k in ICON_KEYS},
}

COVERS = {'magic-sword': magic_sword_cover, 'cat-gang': cat_gang_cover, 'pixel-adventure': pixel_adventure_cover}


def maker(slug, assets):
    def build(folder):
        files = assets(folder)
        for key, fn in ICONS[slug].items():
            files['icon_' + key] = save(fn(), folder, 'icons/%s.png' % key)
        return files
    return build


def decor(f):
    return {
        'background': {'light': f['bg_light'], 'dark': f['bg_dark']},
        'header': {'light': f['header_light'], 'dark': f['header_dark']},
        'empty': f['empty'],
        'loading': f['loading'],
        'chat_background': {'light': f['chat_light'], 'dark': f['chat_dark']},
    }


def icon_files(f):
    return {k[5:]: v for k, v in f.items() if k.startswith('icon_')}


PACKS = [
    {
        'slug': 'magic-sword', 'version': 1, 'name': 'Magic Sword', 'maker': maker('magic-sword', magic_sword_assets),
        'modes': {
            'light': dict(primary='#2F4FA8', primary_dark='#233D86', secondary='#B8862B', background='#F3F1EA', surface='#FFFFFF', fill='#EEEBE0', border='#E2DCCB', soft_primary='#E3E8F7', soft_secondary='#F7EBCF', text='#1C2233', text_muted='#6A6F80', text_subtle='#3A4157', market='#B7791F', warning='#C9952F', soft_warning='#F7EBCF'),
            'dark': dict(primary='#8FA8FF', primary_dark='#6E8BF0', secondary='#E7B95A', background='#0E1424', surface='#161E33', fill='#1E2742', border='#2A3554', soft_primary='#1F2C55', soft_secondary='#3A2F14', text='#EEF1FA', text_muted='#9AA3BD', text_subtle='#CCD3E6', market='#E7B95A', on_primary='#0B1020', warning='#E7B95A', soft_warning='#3A2F14'),
        },
        'shape': {'corner_scale': 0.9}, 'icon_style': 'sharp', 'icons': icon_files, 'decor': decor,
    },
    {
        'slug': 'cat-gang', 'version': 1, 'name': 'แก๊งแมวขี้เล่น', 'maker': maker('cat-gang', cat_gang_assets),
        'modes': {
            'light': dict(primary='#D96A3D', primary_dark='#BF5730', secondary='#E89A3C', background='#FFF8F1', surface='#FFFFFF', fill='#FBEFE4', border='#F2E2D2', soft_primary='#FFE9DC', soft_secondary='#FFF1D9', text='#3A2A22', text_muted='#8A7466', text_subtle='#5C4638', market='#C9622A'),
            'dark': dict(primary='#FFA77A', primary_dark='#F08C5C', secondary='#FFCB80', background='#1C1512', surface='#261D18', fill='#31261F', border='#3D3027', soft_primary='#43281B', soft_secondary='#3E2F1A', text='#FBEFE6', text_muted='#BFA898', text_subtle='#E6D3C6', market='#FFB27A', on_primary='#2A140A'),
        },
        'shape': {'corner_scale': 1.3}, 'icon_style': 'rounded', 'icons': icon_files, 'decor': decor,
    },
    {
        'slug': 'pixel-adventure', 'version': 1, 'name': 'Pixel Adventure', 'maker': maker('pixel-adventure', pixel_adventure_assets),
        'modes': {
            'light': dict(primary='#2F7F33', primary_dark='#25682A', secondary='#C98A12', background='#F4F1E6', surface='#FFFDF6', fill='#ECE7D6', border='#DCD5BE', soft_primary='#E3F1DC', soft_secondary='#FBEFC9', text='#2B2A22', text_muted='#6F6A58', text_subtle='#47443A', market='#B87A0E'),
            'dark': dict(primary='#7CD67F', primary_dark='#5BBF5F', secondary='#F7C548', background='#111622', surface='#1A2030', fill='#222A3C', border='#2E3850', soft_primary='#1F3A25', soft_secondary='#3B3216', text='#EFF3EA', text_muted='#9FA8B8', text_subtle='#CDD5C4', market='#F7C548', on_primary='#0E1F10'),
        },
        'shape': {'corner_scale': 0.55}, 'icon_style': 'sharp', 'icons': icon_files, 'decor': decor,
    },
]


# =======================================================
# ภาพในร้าน: ปก (cover.webp) + ไอคอนตามหน้าที่ (icon_<หน้าที่>.png) → resources/themes/previews/<slug>/
# =======================================================

PREVIEWS = os.path.join(mp.ROOT, 'family_api', 'resources', 'themes', 'previews')


def build_previews(pack):
    folder = os.path.join(PREVIEWS, pack['slug'])
    os.makedirs(folder, exist_ok=True)
    save(COVERS[pack['slug']](), folder, 'cover.webp', quality=86)
    icons = os.path.join(mp.OUT, pack['slug'], 'v%d' % pack['version'], 'icons')
    for key in ICON_KEYS:
        shutil.copyfile(os.path.join(icons, key + '.png'), os.path.join(folder, 'icon_%s.png' % key))


if __name__ == '__main__':
    only = sys.argv[1:]
    for pack in PACKS:
        if not only or pack['slug'] in only:
            mp.build(pack)
            build_previews(pack)
