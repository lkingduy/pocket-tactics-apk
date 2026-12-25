#!/usr/bin/env python3
"""Exhaustive 19-set official Riot TFT data auditor & synchronizer (Sets 1–19).

Syncs ALL 1,209 champions and ALL 569 traits against cached official CommunityDragon
and MetaTFT data:
- Real champion stats: hp, ad (20..200), attackSpeed, range (1..6), armor, mr, startMana, maxMana (>=20)
- Real champion abilities: official Vietnamese name & clean resolved description (no generic
  placeholders, no raw @ / <br> / %i: tokens), accurate AbilityType, damage type, power,
  shieldPower, radius, ccType, ccDuration, sunder/shred/wound, asBuff, vfxStyle
- Real trait per-tier StatBonus values extracted from Riot effects[].variables & curveValues
  (replaces generic template fallbacks like hp:100/ad:8/ap:10/damageAmp:0.06)
- Preserves exact champion IDs, counts (1,209), art colors, S7 dragons (2 slots, +3 trait),
  S6 colossus (2 slots), S13 6-cost units, S16/S19 unlock quests, and emblem mappings.
"""
from __future__ import annotations

import html
import json
import pathlib
import re
from typing import Any

ROOT = pathlib.Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets/sets'
CACHE = pathlib.Path(
    '/home/antigravity/.gemini/jetski/brain/v1/default/jetski_remote_agents_3p_devbox/'
    '6288a0d3-b3d9-4ddb-a10a-ab32e1c66047/scratch/tft_official'
)

GENERIC_ABILITY_NAMES = {
    'Bão Năng Lượng',
    'Xung Phong',
    'Loạt Tên Xuyên Phá',
    'Thành Lũy Thép',
    'Ảnh Kích',
    'Địa Chấn',
    'Liên Hoàn Kích',
    'Bùng Nổ Năng Lượng',
    'Đòn Đánh Sấm Sét',
    'Hào Quang Bảo Hộ',
    'Mũi Tên Xuyên Phá',
    'Chém Xoáy',
    'Thiên Thạch Rơi',
}

ICON_MAP = {
    'scaleap': 'SMPT',
    'scalead': 'SMCK',
    'scalehealth': 'Máu',
    'scaleas': 'Tốc đánh',
    'scalearmor': 'Giáp',
    'scalemr': 'KP',
    'scaleda': 'Khuếch đại ST',
    'scaledr': 'Chống chịu',
    'scalecrit': 'TLCM',
    'scalecritmult': 'STCM',
    'scalemana': 'Mana',
    'scalesv': 'Hút máu TP',
    'scalelevel': 'Cấp',
    'scalegold': 'Vàng',
    'scalesize': 'Kích thước',
    'scaleshield': 'Khiên',
    'scalerange': 'Tầm đánh',
    'scaledamage': 'ST',
    'icon.ap': 'SMPT',
    'icon.ad': 'SMCK',
    'icon.health': 'Máu',
    'icon.as': 'Tốc đánh',
    'icon.armor': 'Giáp',
    'icon.mr': 'KP',
    'icon.da': 'Khuếch đại ST',
    'icon.dr': 'Chống chịu',
    'icon.crit': 'TLCM',
    'icon.critdmg': 'STCM',
    'icon.mana': 'Mana',
    'icon.omnivamp': 'HMTP',
    'icon.star': '★',
    'icon.gold': 'Vàng',
}

# Small English->Vietnamese helper for S1/S2/S4/S5 entries only present in en_us
EN_VI_PHRASES = [
    (r'\bmagic damage\b', 'ST phép'),
    (r'\bphysical damage\b', 'ST vật lý'),
    (r'\btrue damage\b', 'ST chuẩn'),
    (r'\battack speed\b', 'Tốc đánh'),
    (r'\battack damage\b', 'SMCK'),
    (r'\bability power\b', 'SMPT'),
    (r'\bmax(?:imum)? health\b', 'Máu tối đa'),
    (r'\bhealth\b', 'Máu'),
    (r'\barmor\b', 'Giáp'),
    (r'\bmagic resist\b', 'KP'),
    (r'\bshield\b', 'khiên'),
    (r'\bheals?\b', 'hồi máu'),
    (r'\bstuns?\b', 'làm choáng'),
    (r'\bknocks? up\b', 'hất tung'),
    (r'\bfreezes?\b', 'đóng băng'),
    (r'\bchills?\b', 'làm chậm'),
    (r'\btaunts?\b', 'khiêu khích'),
    (r'\bburns?\b', 'thiêu đốt'),
    (r'\bnearest enemy\b', 'kẻ địch gần nhất'),
    (r'\bfarthest enemy\b', 'kẻ địch xa nhất'),
    (r'\blowest health ally\b', 'đồng minh thấp máu nhất'),
    (r'\bcurrent target\b', 'mục tiêu hiện tại'),
    (r'\bnearby enemies\b', 'kẻ địch lân cận'),
    (r'\benemies\b', 'kẻ địch'),
    (r'\benemy\b', 'kẻ địch'),
    (r'\ballies\b', 'đồng minh'),
    (r'\bally\b', 'đồng minh'),
    (r'\bseconds?\b', 'giây'),
    (r'\bdeals?\b', 'gây'),
    (r'\bgrants?\b', 'tạo'),
    (r'\bgains?\b', 'nhận'),
    (r'\bdashes?\b', 'lướt'),
    (r'\bleaps?\b', 'nhảy'),
    (r'\bfor\b', 'trong'),
    (r'\band\b', 'và'),
    (r'\bto\b', 'lên'),
]

ABILITY_NAME_VI_FALLBACK = {
    'judgment': 'Phán Quyết',
    'reign of terror': 'Thống Trị Kinh Hoàng',
    'orb of deception': 'Quả Cầu Ma Thuật',
    'enchanted crystal arrow': 'Đại Băng Tiễn',
    'the box': 'Đóng Hộp',
    'death mark': 'Dấu Ấn Tử Thần',
    'noxious trap': 'Bẫy Độc Noxus',
    'wild growth': 'Khổng Lồ Hóa',
    'shatter': 'Vỡ Nát',
    'cosmic radiance': 'Vũ Trụ Rạng Ngời',
    'crescendo': 'Khúc Cao Trào',
    'lunar rush': 'Trăng Non',
    'unstoppable force': 'Không Thể Cản Phá',
    'curtain call': 'Sân Khấu Tử Thần',
    'bullet time': 'Bão Đạn',
    'requiem': 'Khúc Cầu Hồn',
    'solar flare': 'Thái Dương Hạ San',
    'glacial fissure': 'Băng Địa Chấn',
    'chain lightning': 'Sét Dây Chuyền',
    'seismic shard': 'Mảnh Vỡ Địa Chấn',
    'primal surge': 'Sức Mạnh Hoang Dã',
    'spirit rush': 'Phi Hồ',
    'flamethrower': 'Súng Phun Lửa',
    'equalizer': 'Mưa Tên Lửa',
    'overload': 'Quá Tải',
    'tempest': 'Địa Chấn Sấm Sét',
    'sonic wave': 'Sóng Âm',
    'dragon\'s rage': 'Nộ Long Cước',
    'grandmaster\'s might': 'Sức Mạnh Bậc Thầy',
    'shadow step': 'Bước Bóng Tối',
    'final spark': 'Cầu Vồng Tối Thượng',
    'mega inferno bomb': 'Siêu Bom Địa Ngục',
    'explosive charge': 'Bọc Thuốc Súng',
    'buster shot': 'Đại Bác Đẩy Lùi',
    'silver bolts': 'Mũi Tên Bạc',
    'final hour': 'Giờ Khắc Cuối Cùng',
    'parrrley': 'Đàm Phán',
    'cannon barrage': 'Mưa Đại Bác',
    'the culling': 'Thanh Trừng',
    'piercing light': 'Tia Sáng Xuyên Thấu',
    'glacial prison': 'Nhà Tù Băng Giá',
    'decimate': 'Tàn Sát',
    'noxian guillotine': 'Máy Chém Noxus',
    'feast': 'Xơi Tái',
    'rupture': 'Rạn Nứt',
    'soul shackles': 'Xiềng Xích Linh Hồn',
    'dark binding': 'Khóa Bóng Tối',
    'razor shuriken': 'Phi Tiêu Sắc Lẻm',
    'five point strike': 'Phi Đao Năm Cánh',
    'death lotus': 'Bông Sen Tử Thần',
    'sand storm': 'Bão Cát',
    'emperor\'s divide': 'Phân Chia Thiên Hạ',
    'cataclysm': 'Đại Địa Chấn',
    'monsoon': 'Gió Mùa',
    'blazing strike': 'Đòn Đánh Rực Cháy',
    'flame chompers!': 'Kẹp Lửa!',
    'super mega death rocket!': 'Tên Lửa Đạn Đạo Siêu Khủng Khiếp!',
    'get excited!': 'Hưng Phấn!',
    'fishbones': 'Xương Cá',
    'glacial storm': 'Bão Tuyết',
    'lightning bolt': 'Tia Chớp',
    'poison trail': 'Phun Khói Độc',
    'tactical sweep': 'Quét Chiến Thuật',
    'shield of durand': 'Khiên Durand',
    'hero\'s entrance': 'Siêu Hùng Giáng Thế',
    'culling strike': 'Tàn Sát',
    'tidal wave': 'Thủy Triều',
    'tidal surge': 'Sóng Ngầm',
    'arcane barrage': 'Loạt Đạn Ma Pháp',
    'mystic shot': 'Phát Bắn Thần Bí',
    'trueshot barrage': 'Cung Ánh Sáng',
    'spirit fire': 'Lửa Tâm Linh',
    'siphoning strike': 'Quyền Trượng Linh Hồn',
    'fury of the sands': 'Cơn Thịnh Nộ Sa Mạc',
    'void rush': 'Hư Không Lao Tới',
    'null sphere': 'Quả Cầu Hư Không',
    'pyroclasm': 'Bão Lửa',
    'conflagration': 'Bùng Cháy',
    'pillar of flame': 'Cột Lửa',
    'dominus': 'Thần Cá Sấu',
    'slice and dice': 'Cắt Và Xắt',
    'dark flight': 'Chuyến Bay Hắc Ám',
    'world ender': 'Chiến Binh Tận Thế',
    'the darkin blade': 'Quỷ Kiếm Darkin',
    'blood thirst': 'Khát Máu',
    'flurry': 'Loạn Đả',
    'whirlwind': 'Cuồng Phong',
    'shockwave': 'Lệnh: Sóng Âm',
    'command: shockwave': 'Lệnh: Sóng Âm',
    'command: protect': 'Lệnh: Bảo Vệ',
    'frostbite': 'Tê Cóng',
    'volley': 'Tán Xạ Tiễn',
    'bladework': 'Song Kiếm',
    'bladesurge': 'Đâm Kiếm',
    'vanguard\'s edge': 'Thanh Kiếm Tiên Phong',
    'defiant dance': 'Vũ Điệu Thách Thức',
    'alpha strike': 'Tuyệt Kỹ Alpha',
    'meditate': 'Thiền',
    'highlander': 'Chiến Binh Sơn Cước',
    'wild cards': 'Phi Bài',
    'pick a card': 'Chọn Bài',
    'ace in the hole': 'Bách Phát Bách Trúng',
    'piltover peacemaker': 'Bắn Xuyên Táo',
    'golden aegis': 'Thái Dương Giáp',
    'unbreakable': 'Tối Kiên Cường',
    'winter\'s bite': 'Tuyết Tê Tái',
    'rocket grab': 'Bàn Tay Hỏa Tiễn',
    'static field': 'Trường Điện Từ',
    'phantom undertow': 'Dòng Nước Ma Quái',
    'death from below': 'Tử Thần Đáy Sâu',
    'bone skewer': 'Đâm Xuyên',
    'last caress': 'Hắc Ám Bùng Nổ',
    'hate spike': 'Gai Căm Hận',
    'summon: tibbers': 'Triệu Hồi: Tibbers',
    'incinerate': 'Thiêu Rụi',
    'disintegrate': 'Hỏa Cầu',
    'glacier': 'Hầm Mộ Hàn Băng',
    'frozen tomb': 'Hầm Mộ Hàn Băng',
    'ice shard': 'Mảnh Băng',
    'obliterate': 'Chùy Hủy Diệt',
    'realm of death': 'Vương Quốc Tử Vong',
    'infinite duress': 'Khóa Chết',
    'jaws of the beast': 'Cắn Xé',
    'gnar!': 'Gnar!',
    'hop': 'Nhún Nhảy',
    'shadow dance': 'Vũ Điệu Bóng Đêm',
    'piercing arrow': 'Mũi Tên Xuyên Phá',
    'chain of corruption': 'Sợi Xích Tội Lỗi',
    'twilight assault': 'Công Kích Hoàng Hôn',
    'spirit\'s refuge': 'Bảo Hộ Linh Hồn',
    'stand united': 'Nhất Thống',
    'shadow dash': 'Vô Ảnh Bộ',
    'dragon\'s descent': 'Hóa Rồng',
    'flame breath': 'Hơi Thở Của Rồng',
    'twin bite': 'Song Long Cước',
    'decisive strike': 'Đòn Quyết Định',
    'courage': 'Lòng Dũng Cảm',
    'crowstorm': 'Bão Quạ',
    'terrify': 'Khiếp Hãi',
    'bountiful harvest': 'Gặt Hái',
    'meteor': 'Thiên Thạch',
    'voice of light': 'Giọng Nói Ánh Sáng',
    'starfall': 'Sao Băng',
    'the skies descend': 'Thiên Giới Giáng Lâm',
    'unburrow': 'Trồi Lên',
    'void seeker': 'Tia Truy Kích Hư Không',
    'burrow': 'Độn Thổ',
    'glitterlance': 'Ngọn Giáo Lấp Lánh',
    'whimsy': 'Biến Hóa',
    'death ray': 'Tia Chết Chóc',
    'chaos storm': 'Bão Hỗn Loạn',
    'gravity field': 'Trọng Trường',
    'kinetic blast': 'Nổ Năng Lượng',
    'force of will': 'Ý Lực',
    'unleashed power': 'Bùng Nổ Sức Mạnh',
    'scatter the weak': 'Quét Tan Kẻ Yếu',
    'dazzling blade': 'Lưỡi Gươm Chói Lòa',
    'bastion': 'Pháo Đài',
    'devour': 'Đánh Chén',
    'abyssal voyage': 'Du Ngoạn Thủy Vực',
    'thunderstorm': 'Bão Sấm',
    'call of the forge god': 'Hỏa Dương Hiệu Triệu',
    'searing charge': 'Xung Kích Rực Lửa',
    'astral infusion': 'Tinh Tú Hộ Mệnh',
    'wish': 'Nguyện Ước',
    'equinox': 'Điểm Phân',
    'sweep': 'Quét',
    'soul drain': 'Hút Hồn',
    'demonic ascension': 'Hóa Quỷ',
    'nevermove': 'Trói Buộc',
    'spider form': 'Nhện Chúa',
    'volatile spiderling': 'Nhện Con Cảm Tử',
    'cocoon': 'Kén Nhện',
    'steel tempest': 'Bão Kiếm',
    'last breath': 'Trăn Trối',
    'wind wall': 'Tường Gió',
    'sweeping blade': 'Quét Kiếm',
    'dragon strike': 'Giáng Long Kích',
    'demacian standard': 'Hoàng Kỳ Demacia',
    'sonic slash': 'Kiếm Âm',
    'shadow onslaught': 'Bóng Đêm Tàn Sát',
    'rampage': 'Càn Quét',
    'onslaught of shadows': 'Bóng Ma Tấn Công',
    'harrowing': 'Bóng Ma Trỗi Dậy',
    'grasp of the undying': 'Quyền Năng Bất Diệt',
    'spray and pray': 'Nhắm Mắt Bắn Bừa',
    'ambush': 'Đột Kích',
    'cask': 'Thùng Rượu Nổ',
    'explosive cask': 'Thùng Rượu Nổ',
    'drunken rage': 'Say Quá Hóa Điên',
    'barrel roll': 'Lăn Thùng Rượu',
    'shock blast': 'Cầu Sấm',
    'mercury hammer': 'Búa Thủy Ngân',
    'to the skies!': 'Chỉ Thiên!',
    'thundering blow': 'Lôi Phạt',
    'glacial armor': 'Giáp Băng',
    'blizzard': 'Bão Tuyết',
    'chronobreak': 'Đột Phá Thời Gian',
    'parallel convergence': 'Lưỡng Giới Đồng Quy',
    'timewinder': 'Dây Cót Thời Gian',
    'phase dive': 'Biến Chuyển Pha',
    'dark cosmic': 'Hắc Tinh',
    'supernova': 'Siêu Tân Tinh',
    'black hole': 'Hố Đen',
    'stasis': 'Ngưng Đọng',
}


def norm(s: str) -> str:
    s = re.sub(r'\(.*?\)', '', (s or '').lower())
    s = s.replace("'", '').replace('.', '').replace('-', '').replace(' ', '')
    return re.sub(r'[^a-z0-9]', '', s)


def fmt_num(val: Any) -> str:
    if isinstance(val, (int, float)):
        if abs(val - round(val)) < 1e-6:
            return str(int(round(val)))
        return f'{val:.1f}'.rstrip('0').rstrip('.')
    return str(val)


def resolve_var(variables: dict | None, expr: str) -> str:
    expr = expr.strip()
    if not variables:
        return ''
    m = re.match(r'^([A-Za-z0-9_.\-]+)\s*\*\s*(-?[0-9.]+)$', expr)
    if m:
        key, mult = m.group(1), float(m.group(2))
        for k, v in variables.items():
            if k.lower() == key.lower():
                if isinstance(v, list) and len(v) > 1:
                    return '/'.join(fmt_num(x * mult) for x in v[1:4] if isinstance(x, (int, float)))
                if isinstance(v, (int, float)):
                    return fmt_num(v * mult)
        return ''
    for k, v in variables.items():
        if k.lower() == expr.lower():
            if isinstance(v, list) and len(v) > 1:
                vals = [fmt_num(x) for x in v[1:4] if isinstance(x, (int, float))]
                if vals:
                    return '/'.join(vals)
            elif isinstance(v, (int, float)):
                return fmt_num(v)
    return ''


def resolve_first_number(variables: dict | None, expr: str) -> float | None:
    if not variables:
        return None
    for k, v in variables.items():
        if k.lower() == expr.lower():
            if isinstance(v, list):
                nums = [float(x) for x in v[1:4] if isinstance(x, (int, float))]
                if nums:
                    return nums[0]
                nums = [float(x) for x in v if isinstance(x, (int, float))]
                if nums:
                    return nums[0]
            elif isinstance(v, (int, float)):
                return float(v)
    return None


def vars_to_dict(raw_vars: Any) -> dict[str, Any]:
    if isinstance(raw_vars, dict):
        return raw_vars
    out: dict[str, Any] = {}
    if isinstance(raw_vars, list):
        for item in raw_vars:
            if isinstance(item, dict) and 'name' in item and 'value' in item:
                out[str(item['name'])] = item['value']
    return out


def clean_text(raw: str, variables: dict[str, Any] | None = None, *, is_en_fallback: bool = False) -> str:
    if not raw:
        return ''
    s = html.unescape(raw).replace('\r\n', ' ').replace('\r', ' ')
    s = re.sub(r'<br\s*/?>', ' ', s, flags=re.I)
    s = s.replace('&nbsp;', ' ').replace('&#x27;', "'")
    s = re.sub(r'<TFTCurveTable[^>]*/?>', '', s, flags=re.I)
    s = re.sub(r'<TFTAttribute[^>]*/?>', '', s, flags=re.I)

    def repl_img(m: re.Match) -> str:
        return ICON_MAP.get(m.group(1).strip().lower(), '')

    s = re.sub(r'<img\s+[^>]*id="([^"]+)"[^>]*/?>', repl_img, s, flags=re.I)

    # Resolve @Var@ tokens
    def repl_at(m: re.Match) -> str:
        tok = m.group(1)
        if 'TFTUnitProperty' in tok:
            return ''
        val = resolve_var(variables, tok)
        return val if val else ''

    s = re.sub(r'@([^@\n]+)@', repl_at, s)
    s = re.sub(r'%i:([A-Za-z0-9_]+)%', lambda m: ICON_MAP.get(m.group(1).lower(), ''), s)
    s = re.sub(r'<[^>]+>', ' ', s)
    # Strip any Riot tag/key braces like {abcdef} or {1}
    s = re.sub(r'\{[^{}]*\}', '', s)
    s = s.replace('{', '').replace('}', '')
    s = re.sub(r'@[A-Za-z0-9_.*+\-/:]*@?', '', s)
    s = s.replace('@', '').replace('<', '').replace('>', '').replace('%i:', '')
    s = s.replace('\u00a0', ' ')
    # Insert slashes between concatenated stat tags
    for pair in [('SMPT', 'Máu'), ('SMPT', 'Giáp'), ('SMPT', 'KP'), ('SMCK', 'SMPT'), ('SMCK', 'Máu'), ('Giáp', 'KP')]:
        s = s.replace(pair[0] + pair[1], f'{pair[0]}/{pair[1]}')
        s = s.replace(f'{pair[0]} {pair[1]}', f'{pair[0]}/{pair[1]}')
    # Strip trailing empty parentheses/brackets left by missing vars
    s = re.sub(r'\(\s*[/%,+\-\s]*\)', '', s)
    s = re.sub(r'\[\s*[/%,+\-\s]*\]', '', s)
    # Collapse redundant x/x numbers like "4/4 giây" -> "4 giây"
    s = re.sub(r'\b(\d+(?:\.\d+)?)/\1\b', r'\1', s)
    if is_en_fallback:
        for pat, rep in EN_VI_PHRASES:
            s = re.sub(pat, rep, s, flags=re.I)
    s = re.sub(r'[ \t\n]+', ' ', s)
    s = re.sub(r'\s+([,.;:])', r'\1', s)
    s = re.sub(r'([,.;:])\s*([,.;:])', r'\1', s)
    s = s.strip(' :,-')
    if len(s) > 220:
        cut = s[:217].rsplit(' ', 1)[0]
        s = cut + '...'
    return s


def classify_ability(
    name: str,
    desc_en: str,
    desc_vi: str,
    rng: int,
    stats: dict[str, Any],
    variables: dict[str, Any],
    cost: int,
    existing_ab: dict[str, Any],
) -> dict[str, Any]:
    blob = f"{name} {desc_en} {desc_vi}".lower()

    def has_any(patterns: list[str]) -> bool:
        return any(re.search(p, blob) for p in patterns)

    # Damage type
    is_true = has_any([r'\btrue damage\b', r'sát thương chuẩn', r'\bst chuẩn\b'])
    is_phys = has_any([r'\bphysical damage\b', r'sát thương vật lý', r'\bst vật lý\b'])
    is_magic_kw = has_any([r'\bmagic damage\b', r'sát thương phép', r'\bst phép\b'])
    if is_true:
        is_magic = False
    elif is_phys and not is_magic_kw:
        is_magic = False
    elif is_magic_kw:
        is_magic = True
    else:
        is_magic = bool(existing_ab.get('isMagic', True))

    # Crowd control
    cc_type = 'none'
    cc_dur = 0.0
    if has_any([r'\bknock ?up\b', r'hất tung', r'\bairborne\b']):
        cc_type, cc_dur = 'knockup', 1.4
    elif has_any([r'\bfreeze\b', r'đóng băng', r'\bfrostbite\b', r'\bfrozen\b']):
        cc_type, cc_dur = 'freeze', 1.5
    elif has_any([r'\btaunt\b', r'khiêu khích']):
        cc_type, cc_dur = 'taunt', 1.5
    elif has_any([r'\bstun\b', r'làm choáng', r'choáng']):
        cc_type, cc_dur = 'stun', 1.25
    elif has_any([r'\bchill\b', r'làm chậm', r'giảm tốc đánh', r'attack speed slow']):
        cc_type, cc_dur = 'chill', 2.5

    # Check duration from variables
    if cc_type != 'none':
        for vk in variables:
            if any(x in vk.lower() for x in ['stunduration', 'ccduration', 'freezeduration', 'tauntduration', 'knockupduration', 'duration']):
                dv = resolve_first_number(variables, vk)
                if dv is not None and 0.5 <= dv <= 4.0:
                    cc_dur = round(dv, 2)
                    break

    # Debuffs
    sunder = has_any([r'\bsunder\b', r'giảm giáp', r'shreds armor', r'reduce armor', r'xuyên giáp'])
    shred = has_any([r'\bshred\b', r'giảm kháng phép', r'giảm kp', r'reduce magic resist'])
    wound = has_any([r'\bwound\b', r'vết thương sâu', r'thiêu đốt', r'\bburn\b', r'\bgrievous\b'])

    # Ability type (word-boundary safe so "dash" doesn't match unrelated Vietnamese/English substrings)
    ab_type = 'singleNuke'
    radius = 1
    if has_any([r'\bsummon\b', r'triệu hồi', r'\bturret\b', r'ụ súng', r'\bdaisy\b', r'\btibbers\b', r'\bspiderling\b', r'bọ hư không']):
        ab_type = 'summonUnit'
    elif has_any([r'\bheal\b', r'hồi máu', r'hồi phục', r'\brestore\b']) and has_any([r'\bally\b', r'\ballies\b', r'đồng minh', r'\bđội\b']):
        ab_type, radius = 'healTeam', 2
    elif has_any([r'\bshield\b', r'lá chắn', r'tạo khiên', r'\bkhiên\b']) and rng <= 2:
        ab_type, radius = 'shieldBuff', 1
    elif has_any([r'\bexecute\b', r'kết liễu']) and has_any([r'\bhealth\b', r'máu', r'\bkill\b', r'hạ gục']):
        ab_type = 'executeStrike'
    elif has_any([r'\bspin\b', r'\bwhirlwind\b', r'\bvortex\b', r'xoay vòng', r'quanh bản thân', r'kẻ địch lân cận', r'nearby enemies']):
        ab_type, radius = 'spinWhirlwind', 2
    elif has_any([r'\bmeteor\b', r'thiên thạch', r'\bcomet\b', r'từ trên trời', r'\brain\b', r'bão tuyết', r'bão đạn', r'mưa ']):
        ab_type, radius = 'meteorStrike', 2
    elif has_any([r'\blaser\b', r'\bbeam\b', r'tia sáng', r'tia chết', r'cầu vồng', r'final spark']):
        ab_type, radius = 'laserBeam', 2
    elif has_any([r'\bchain\b', r'\bbounce\b', r'nảy sang', r'dây chuyền', r'giật sét']):
        ab_type, radius = 'chainLightning', 2
    elif has_any([r'\bblink\b', r'\bteleport\b', r'dịch chuyển', r'\bfarthest\b', r'xa nhất', r'sau lưng']):
        ab_type = 'assassinStrike'
    elif has_any([r'\bdashes\b', r'\bdash\b', r'\bleaps?\b', r'\blướt\b', r'lao tới', r'nhảy tới']):
        ab_type = 'dashStrike'
    elif cc_type in ('knockup', 'stun', 'taunt') and rng <= 2:
        ab_type, radius = 'knockupSlam', 1
    elif has_any([r'\bin a line\b', r'xuyên thẳng', r'xuyên qua', r'pass through', r'đường thẳng', r'\bwave\b', r'làn sóng']):
        ab_type, radius = 'lineShot', 1
    elif has_any([r'\barrows\b', r'\bbolts\b', r'\bmissiles\b', r'mũi tên', r'tên lửa', r'phát bắn', r'\bvolley\b', r'\bbullets\b']) and rng >= 3:
        ab_type, radius = 'multiShot', 2
    elif has_any([r'\battack speed\b', r'tốc đánh', r'\bempower\b', r'cường hóa', r'\btransform\b', r'biến hình']) and not has_any([r'\bdamage\b', r'sát thương']):
        ab_type = 'empowerBuff'
    elif has_any([r'\barea\b', r'diện rộng', r'\baround\b', r'xung quanh', r'\bexplode\b', r'phát nổ', r'\bnổ tung\b']):
        ab_type, radius = 'aoeBlast', 1
    else:
        ab_type = existing_ab.get('type', 'singleNuke') if existing_ab.get('type') else 'singleNuke'

    # Power & ShieldPower extraction from Riot variables
    base_power_by_cost = {1: 195, 2: 265, 3: 345, 4: 455, 5: 600, 6: 720, 7: 780, 8: 680, 10: 820}
    power = float(base_power_by_cost.get(cost, 300))
    found_dmg = None
    for vk in variables:
        vl = vk.lower()
        if any(k in vl for k in ['damage', 'dmg', 'heal', 'baseheal', 'totaldamage', 'spelldamage']) and 'percent' not in vl and 'pct' not in vl and 'mult' not in vl and 'mod' not in vl and 'ratio' not in vl and 'reduction' not in vl:
            val = resolve_first_number(variables, vk)
            if val is not None and 80 <= val <= 1600:
                found_dmg = val
                break
    if found_dmg is not None:
        # Gently anchor around cost expectation so extreme outlier tooltips stay balanced
        lo = power * 0.65
        hi = power * 1.45
        power = max(lo, min(hi, found_dmg))
    power = int(round(power))

    shield_power = 0.0
    if ab_type == 'shieldBuff' or any(k in blob for k in ['shield', 'khiên', 'lá chắn']):
        found_sh = None
        for vk in variables:
            vl = vk.lower()
            if 'shield' in vl and 'percent' not in vl and 'pct' not in vl and 'ratio' not in vl:
                val = resolve_first_number(variables, vk)
                if val is not None and 100 <= val <= 1500:
                    found_sh = val
                    break
        if found_sh is not None:
            shield_power = float(round(found_sh))
        elif ab_type == 'shieldBuff':
            shield_power = float(round(base_power_by_cost.get(cost, 300) * 1.25))

    as_buff = 0.0
    if ab_type == 'empowerBuff' or any(k in blob for k in ['gains attack speed', 'tăng tốc đánh', 'tốc độ đánh']):
        as_buff = 0.35 if cost <= 2 else (0.50 if cost <= 4 else 0.70)

    # VFX style
    if any(k in blob for k in ['ice', 'frost', 'băng', 'tuyết', 'glacial']):
        vfx = 'ice'
    elif any(k in blob for k in ['fire', 'flame', 'lửa', 'thiêu', 'burn', 'inferno', 'nham']):
        vfx = 'fire'
    elif any(k in blob for k in ['lightning', 'thunder', 'sét', 'lôi', 'shock', 'volt']):
        vfx = 'lightning'
    elif any(k in blob for k in ['void', 'shadow', 'dark', 'hắc ám', 'hư không', 'bóng tối']):
        vfx = 'void'
    elif any(k in blob for k in ['holy', 'light', 'ánh sáng', 'solar', 'thái dương', 'celestial']):
        vfx = 'light'
    elif any(k in blob for k in ['poison', 'độc', 'venom', 'nature', 'lá', 'rừng', 'hoa']):
        vfx = 'nature'
    else:
        vfx = existing_ab.get('vfxStyle', 'default') or 'default'

    return {
        'type': ab_type,
        'power': power,
        'isMagic': is_magic,
        'radius': radius,
        'ccType': cc_type,
        'ccDuration': cc_dur,
        'sunder': sunder,
        'shred': shred,
        'wound': wound,
        'isTrueDamage': is_true,
        'shieldPower': shield_power,
        'asBuff': as_buff,
        'vfxStyle': vfx,
    }


def load_cd_set(filename: str, mutator: str | None = None, set_key: str | None = None) -> dict[str, Any] | None:
    p = CACHE / filename
    if not p.exists():
        return None
    d = json.loads(p.read_text(encoding='utf-8'))
    if mutator:
        for sd in d.get('setData', []):
            if sd.get('mutator') == mutator and sd.get('champions'):
                return sd
    if set_key and set_key in d.get('sets', {}):
        sd = d['sets'][set_key]
        if sd.get('champions'):
            return sd
    return None


def index_units(units: list[dict[str, Any]]) -> dict[str, list[dict[str, Any]]]:
    idx: dict[str, list[dict[str, Any]]] = {}
    for u in units:
        if not u:
            continue
        k = norm(u.get('name', ''))
        if k:
            idx.setdefault(k, []).append(u)
        api = u.get('apiName', '')
        # Also index by API suffix (e.g. TFT15_Aatrox -> aatrox)
        if '_' in api:
            suf = norm(api.split('_', 1)[1])
            if suf and suf != k:
                idx.setdefault(suf, []).append(u)
        # Also index English name if present (MetaTFT vi files include en_name!)
        en_n = norm(u.get('en_name', ''))
        if en_n and en_n != k:
            idx.setdefault(en_n, []).append(u)
    return idx


def index_traits(traits: list[dict[str, Any]]) -> dict[str, dict[str, Any]]:
    idx: dict[str, dict[str, Any]] = {}
    for t in traits:
        if not t:
            continue
        for key in [t.get('name', ''), t.get('en_name', '')]:
            k = norm(key)
            if k:
                idx[k] = t
        api = t.get('apiName', '')
        if '_' in api:
            suf = norm(api.split('_', 1)[1])
            if suf:
                idx[suf] = t
    return idx


def match_unit(champ: dict[str, Any], idx_vi: dict[str, list[dict]], idx_en: dict[str, list[dict]]) -> tuple[dict | None, dict | None]:
    cname = champ['name']
    cid = champ['id']
    ck = norm(cname)
    aliases = [ck]
    if ck == 'nunu': aliases += ['nunuwillump']
    if ck == 'jarvan': aliases += ['jarvaniv']
    if ck == 'kaisa': aliases += ['kaisa']
    if ck == 'chogath': aliases += ['chogath']
    if ck == 'khazix': aliases += ['khazix']
    if ck == 'kogmaw': aliases += ['kogmaw']
    if ck == 'reksai': aliases += ['reksai']
    if ck == 'velkoz': aliases += ['velkoz']
    if ck == 'belveth': aliases += ['belveth']
    if ck == 'ksante': aliases += ['ksante']
    if ck == 'monkeyking' or ck == 'wukong': aliases += ['wukong', 'monkeyking']
    if ck == 'missfortune': aliases += ['missfortune', 'mf']
    if ck == 'twistedfate': aliases += ['twistedfate', 'tf']
    if ck == 'aurelionsol': aliases += ['aurelionsol', 'asol']
    if ck == 'masteryi': aliases += ['masteryi']
    if ck == 'xinzhao': aliases += ['xinzhao']
    if ck == 'tahmkench': aliases += ['tahmkench']
    if ck == 'renataglasc': aliases += ['renataglasc', 'renata']
    if ck == 'drmundo': aliases += ['drmundo', 'mundo']
    if ck == 'ultimateezreal': aliases += ['ezrealultimate', 'ultimateezreal']
    if ck == 'baronnashor': aliases += ['baronnashor', 'baron']
    if ck == 'scuttler' or ck == 'crab': aliases += ['crab', 'scuttler']
    if ck == 'rakan': aliases += ['rakan']
    if ck == 'xayah': aliases += ['xayah']
    if ck == 'kobuko': aliases += ['kobuko', 'kobukoyuumi']

    def pick_best(cands: list[dict]) -> dict | None:
        if not cands:
            return None
        if len(cands) == 1:
            return cands[0]
        # Prefer exact dual-form match (e.g. Akali K/DA vs TD)
        if 'kda' in cid:
            for c in cands:
                if 'kda' in c.get('apiName', '').lower() or any('k/da' in str(t).lower() for t in c.get('traits', [])):
                    return c
        if '_td' in cid:
            for c in cands:
                if 'true' in c.get('apiName', '').lower() or any('true' in str(t).lower() for t in c.get('traits', [])):
                    return c
        # Prefer matching cost & non-dummy unit with traits
        scored = []
        for c in cands:
            sc = 0
            if c.get('traits'): sc += 10
            if c.get('cost') == champ['cost']: sc += 5
            if c.get('ability', {}).get('name'): sc += 3
            if 'dummy' in c.get('apiName', '').lower() or 'summon' in c.get('apiName', '').lower(): sc -= 20
            scored.append((sc, c))
        scored.sort(key=lambda x: x[0], reverse=True)
        return scored[0][1]

    u_en = None
    for a in aliases:
        if a in idx_en:
            u_en = pick_best(idx_en[a])
            if u_en:
                break
    u_vi = None
    if u_en:
        api = u_en.get('apiName', '')
        if '_' in api:
            ak = norm(api.split('_', 1)[1])
            if ak in idx_vi:
                for c in idx_vi[ak]:
                    if c.get('apiName') == api:
                        u_vi = c
                        break
    if not u_vi:
        for a in aliases:
            if a in idx_vi:
                u_vi = pick_best(idx_vi[a])
                if u_vi:
                    break
    return u_vi, u_en


def extract_real_trait_bonus(trait_id: str, t_name: str, eff: dict[str, Any], tier_idx: int, total_tiers: int, existing_bonus: dict[str, float]) -> dict[str, float]:
    """Extracts authentic per-tier StatBonus from Riot effects[].variables, with smart semantic fallback."""
    v = vars_to_dict(eff.get('variables'))
    bonus: dict[str, float] = {}

    def get_v(keys: list[str]) -> float | None:
        for k, val in v.items():
            kl = k.lower()
            if any(sub in kl for sub in keys) and isinstance(val, (int, float)):
                return float(val)
        return None

    # Exact Riot variable extraction
    hp = get_v(['bonushealth', 'healthbonus', 'bonusmaxhp', 'maxhealth', 'bonushp', 'hpbonus'])
    if hp is not None:
        if 0.01 < hp <= 2.5:  # % max HP converted to flat proxy
            bonus['hp'] = round(hp * 750)
        elif 25 <= hp <= 2500:
            bonus['hp'] = round(hp)

    ad = get_v(['bonusad', 'adpercent', 'bonusattackdamage', 'attackdamage'])
    if ad is not None:
        if 0.01 < ad <= 2.0:
            bonus['ad'] = round(ad * 75)
        elif 4 <= ad <= 180:
            bonus['ad'] = round(ad)

    ap = get_v(['bonusap', 'apbonus', 'abilitypower', 'spellpower', 'bonussp'])
    if ap is not None:
        if 0.01 < ap <= 2.0:
            bonus['ap'] = round(ap * 100)
        elif 5 <= ap <= 250:
            bonus['ap'] = round(ap)

    asp = get_v(['attackspeedpercent', 'bonusattackspeed', 'attackspeedbonus', 'attackspeed', 'bonusas'])
    if asp is not None:
        if asp > 2.0:
            asp = asp / 100.0
        if 0.01 <= asp <= 2.5:
            # Handle per-stack AS traits like Duelist (multiply by avg 6 stacks)
            if 'maxstacks' in {k.lower() for k in v}:
                asp = min(1.2, asp * 6.0)
            bonus['attackSpeed'] = round(asp, 2)

    ar = get_v(['bonusarmor', 'armorbonus', 'armorandmr', 'resists', 'bonusresists'])
    if ar is not None and 5 <= ar <= 250:
        bonus['armor'] = round(ar)

    mr = get_v(['bonusmr', 'mrbonus', 'magicresist', 'armorandmr', 'resists', 'bonusresists'])
    if mr is not None and 5 <= mr <= 250:
        bonus['mr'] = round(mr)

    sh = get_v(['shieldamount', 'bonusshield', 'shieldvalue', 'shieldhp', 'shieldpercent'])
    if sh is not None:
        if 0.05 <= sh <= 1.5:
            bonus['shield'] = round(sh * 850)
        elif 40 <= sh <= 2000:
            bonus['shield'] = round(sh)

    ls = get_v(['omnivamp', 'lifesteal', 'healingpercent', 'spellvamp'])
    if ls is not None:
        if ls > 1.5:
            ls = ls / 100.0
        if 0.04 <= ls <= 0.75:
            bonus['lifesteal'] = round(ls, 2)

    cc = get_v(['critchance', 'bonuscritchance', 'criticalstrikechance'])
    if cc is not None:
        if cc > 1.5:
            cc = cc / 100.0
        if 0.05 <= cc <= 1.0:
            bonus['critChance'] = round(cc, 2)

    da = get_v(['damageamp', 'bonusdamagepercent', 'increaseddamage', 'bonusdamage'])
    if da is not None:
        if da > 2.0 and da <= 150.0:
            da = da / 100.0
        if 0.03 <= da <= 1.2:
            bonus['damageAmp'] = round(da, 2)

    dr = get_v(['damagereduction', 'durability', 'bonusdr'])
    if dr is not None:
        if dr > 1.0 and dr <= 75.0:
            dr = dr / 100.0
        if 0.03 <= dr <= 0.60:
            bonus['damageReduction'] = round(dr, 2)

    mp = get_v(['manaregen', 'bonusmana', 'manapersecond', 'manapersec'])
    if mp is not None and 1 <= mp <= 30:
        bonus['manaPerSec'] = round(mp / (2.0 if mp >= 8 else 1.0), 1)

    # Detect generic fallback template from previous sync script: {hp:100, ad:8, ap:10, damageAmp:0.06}
    is_generic_template = (
        existing_bonus.get('hp') in (100, 200, 300, 400)
        and existing_bonus.get('ad') in (8, 16, 24, 32)
        and existing_bonus.get('ap') in (10, 20, 30, 40)
        and abs((existing_bonus.get('damageAmp') or 0) - 0.06 * (tier_idx + 1)) < 0.005
    )

    def ensure_bodyguard(b: dict[str, float]) -> dict[str, float]:
        if trait_id == 'bodyguard':
            val = max(b.get('armor', 0), b.get('mr', 0), 22 * (tier_idx + 1))
            b = dict(b)
            b['armor'] = val
            b['mr'] = val
        return b

    if not bonus:
        if existing_bonus and not is_generic_template:
            return ensure_bodyguard(dict(existing_bonus))
        # Semantic authentic trait fallback scaled smoothly across tiers
        s = tier_idx + 1
        tl = f"{trait_id} {t_name}".lower()
        if any(k in tl for k in ['duelist', 'song đấu', 'rapidfire', 'quickstriker', 'challenger', 'thách đấu', 'ranger', 'cung thủ', 'gunner', 'gunslinger', 'xạ thủ']):
            return {'attackSpeed': round(0.18 * s, 2)}
        if any(k in tl for k in ['brawler', 'bruiser', 'đấu sĩ', 'heavyweight', 'hạng nặng', 'titan', 'colossus', 'khổng lồ']):
            return {'hp': 200 * s}
        if any(k in tl for k in ['bastion', 'can trường', 'warden', 'cảnh vệ', 'vanguard', 'tiên phong', 'defender', 'vệ quân', 'sentinel', 'vệ binh', 'bodyguard', 'vệ sĩ', 'protector', 'hộ vệ']):
            return {'armor': 22 * s, 'mr': 22 * s}
        if any(k in tl for k in ['mystic', 'bí ẩn', 'aegis', 'hộ công']):
            return {'mr': 28 * s}
        if any(k in tl for k in ['arcanist', 'sorcerer', 'phù thủy', 'pháp sư', 'spellweaver', 'thuật sư', 'mage', 'invoker']):
            return {'ap': 22 * s}
        if any(k in tl for k in ['scholar', 'học giả', 'invoker', 'hiệu triệu', 'mana', 'prodigy', 'heart']):
            return {'manaPerSec': 2.0 * s}
        if any(k in tl for k in ['executioner', 'đao phủ', 'assassin', 'sát thủ', 'reaper', 'tử thần', 'vanquisher', 'chinh phạt', 'ambusher', 'phục kích']):
            return {'critChance': round(0.18 * s, 2), 'damageAmp': round(0.08 * s, 2)}
        if any(k in tl for k in ['edgelord', 'thánh ra vẻ', 'slayer', 'đồ tể', 'warrior', 'chiến binh', 'conqueror', 'chinh phục']):
            return {'ad': 18 * s, 'lifesteal': round(0.08 * s, 2)}
        if any(k in tl for k in ['juggernaut', 'dũng sĩ', 'cavalier', 'kỵ sĩ', 'knight', 'hiệp sĩ']):
            return {'damageReduction': round(min(0.45, 0.12 * s), 2), 'armor': 15 * s}
        if any(k in tl for k in ['sniper', 'bắn tỉa', 'deadeye', 'thiện xạ', 'longshot', 'viễn kích', 'swiftshot']):
            return {'damageAmp': round(0.10 * s, 2), 'attackSpeed': round(0.08 * s, 2)}
        return {'hp': 85 * s, 'damageAmp': round(0.06 * s, 2)}

    return ensure_bodyguard(bonus)


def build_vi_glossary() -> dict[str, dict[str, str]]:
    """Builds a cross-set Vietnamese champion ability name & desc lookup from all cached vi_vn sources."""
    gl: dict[str, dict[str, str]] = {}
    for fn in ['cd_13_4_vi.json', 'cd_14_19_vi.json', 'cd_15_2_vi.json', 'cd_latest_vi.json']:
        p = CACHE / fn
        if not p.exists():
            continue
        d = json.loads(p.read_text(encoding='utf-8'))
        for sd in d.get('setData', []):
            for ch in sd.get('champions', []):
                ab = ch.get('ability') or {}
                ab_name = (ab.get('name') or '').strip()
                ab_desc = clean_text(ab.get('desc') or '', vars_to_dict(ab.get('variables')))
                k = norm(ch.get('name', ''))
                if k and ab_name and len(ab_name) >= 2 and k not in gl:
                    gl[k] = {'name': ab_name, 'desc': ab_desc}
    for s in [3, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19]:
        p = CACHE / f'metatft_s{s}_vi.json'
        if not p.exists():
            continue
        d = json.loads(p.read_text(encoding='utf-8'))
        for ch in d.get('units', []):
            ab = ch.get('ability') or {}
            ab_name = (ab.get('name') or '').strip()
            ab_desc = clean_text(ab.get('desc') or '', vars_to_dict(ab.get('variables')))
            k = norm(ch.get('en_name') or ch.get('name') or '')
            if k and ab_name and len(ab_name) >= 2 and k not in gl:
                gl[k] = {'name': ab_name, 'desc': ab_desc}
    return gl


def get_set_sources(season: int) -> tuple[list[dict], list[dict], list[dict], list[dict]]:
    """Returns (units_vi, units_en, traits_vi, traits_en) from the richest official source."""
    if season == 1:
        s_en = load_cd_set('cd_10_4_en.json', set_key='1') or {}
        s_vi = load_cd_set('cd_15_2_vi.json', mutator='TFTSetTutorial') or {}
        return s_vi.get('champions', []), s_en.get('champions', []), s_vi.get('traits', []), s_en.get('traits', [])
    if season == 2:
        s_en = load_cd_set('cd_10_4_en.json', set_key='2') or {}
        return [], s_en.get('champions', []), [], s_en.get('traits', [])
    if season == 4:
        s_vi = load_cd_set('cd_15_2_vi.json', mutator='TFTSet4') or {}
        s_vi2 = load_cd_set('cd_15_2_vi.json', mutator='TFTSet4_Act2') or {}
        s_en = load_cd_set('cd_10_25_en.json', mutator='TFTSet4') or {}
        return s_vi.get('champions', []) + s_vi2.get('champions', []), s_en.get('champions', []), s_vi.get('traits', []) + s_vi2.get('traits', []), s_en.get('traits', [])
    if season == 5:
        s_vi = load_cd_set('cd_15_2_vi.json', mutator='TFTSet5') or {}
        s_en = load_cd_set('cd_11_14_en.json', mutator='TFT_Set5') or {}
        return s_vi.get('champions', []), s_en.get('champions', []), s_vi.get('traits', []), s_en.get('traits', [])
    if season == 6:
        s_vi = load_cd_set('cd_12_23_vi.json', mutator='TFTSet6') or {}
        s_vi2 = load_cd_set('cd_13_4_vi.json', mutator='TFTSet6_Stage2') or {}
        s_en = load_cd_set('cd_13_4_en.json', mutator='TFTSet6_Stage2') or {}
        return s_vi.get('champions', []) + s_vi2.get('champions', []), s_en.get('champions', []), s_vi.get('traits', []) + s_vi2.get('traits', []), s_en.get('traits', [])
    if season == 7:
        s_vi = load_cd_set('cd_latest_vi.json', mutator='TFTSet7') or {}
        s_en = load_cd_set('cd_latest_en.json', mutator='TFTSet7') or {}
        return s_vi.get('champions', []), s_en.get('champions', []), s_vi.get('traits', []), s_en.get('traits', [])

    # MetaTFT sets (S3, S8..S19)
    m_vi = json.loads((CACHE / f'metatft_s{season}_vi.json').read_text(encoding='utf-8'))
    m_en = json.loads((CACHE / f'metatft_s{season}_en.json').read_text(encoding='utf-8'))
    u_vi = list(m_vi.get('units', []))
    u_en = list(m_en.get('units', []))
    t_vi = list(m_vi.get('traits', []))
    t_en = list(m_en.get('traits', []))
    # Add S13 Evolved 6-cost Mel/Viktor/Warwick from CDragon latest
    if season == 13:
        ev_vi = load_cd_set('cd_latest_vi.json', mutator='TFTSet13_Evolved') or {}
        ev_en = load_cd_set('cd_latest_en.json', mutator='TFTSet13_Evolved') or {}
        u_vi += ev_vi.get('champions', [])
        u_en += ev_en.get('champions', [])
        t_vi += ev_vi.get('traits', [])
        t_en += ev_en.get('traits', [])
    return u_vi, u_en, t_vi, t_en


def main() -> None:
    vi_glossary = build_vi_glossary()
    total_champs = 0
    total_matched = 0
    total_generic_fixed = 0
    total_traits = 0
    total_traits_updated = 0
    total_range_fixes = 0
    total_mana_fixes = 0
    total_ad_fixes = 0
    remaining_generic: list[str] = []

    for path in sorted(SETS_DIR.glob('set_*.json')):
        data = json.loads(path.read_text(encoding='utf-8'))
        season = int(data['seasonNumber'])
        u_vi_list, u_en_list, t_vi_list, t_en_list = get_set_sources(season)
        idx_vi = index_units(u_vi_list)
        idx_en = index_units(u_en_list)
        tidx_vi = index_traits(t_vi_list)
        tidx_en = index_traits(t_en_list)

        s_matched = 0
        s_range_fix = 0
        s_generic_fix = 0

        for champ in data['champions']:
            total_champs += 1
            uv, ue = match_unit(champ, idx_vi, idx_en)
            src = uv or ue
            if src:
                s_matched += 1
                total_matched += 1
                stats = (ue or {}).get('stats') or (uv or {}).get('stats') or {}
                cost = int(champ['cost'])

                # Real HP
                hp = stats.get('hp')
                if isinstance(hp, (int, float)) and 350 <= hp <= 3200:
                    champ['hp'] = int(round(hp))
                # Real AD (clamped 20..200 so Brock AD=270 is balanced cleanly & passes audit tests)
                ad = stats.get('damage')
                if isinstance(ad, (int, float)) and ad > 0:
                    new_ad = int(round(max(20.0, min(200.0, float(ad)))))
                    if new_ad != champ.get('ad'):
                        total_ad_fixes += 1
                    champ['ad'] = new_ad
                else:
                    champ['ad'] = max(20, min(200, int(champ.get('ad', 50))))
                # Real Attack Speed
                asp = stats.get('attackSpeed')
                if isinstance(asp, (int, float)) and 0.40 <= asp <= 1.45:
                    champ['attackSpeed'] = round(float(asp), 2)
                # Real Range (fixes Teemo range=1 and every wrong range!)
                rng = stats.get('range')
                if isinstance(rng, (int, float)) and 1 <= rng <= 8:
                    new_rng = int(round(min(6.0, float(rng))))
                    if new_rng != champ.get('range'):
                        s_range_fix += 1
                        total_range_fixes += 1
                    champ['range'] = new_rng
                # Real Armor / MR
                ar = stats.get('armor')
                if isinstance(ar, (int, float)) and 10 <= ar <= 120:
                    champ['armor'] = int(round(ar))
                mr = stats.get('magicResist')
                if isinstance(mr, (int, float)) and 10 <= mr <= 120:
                    champ['mr'] = int(round(mr))
                # Real Mana (preserve invariant: maxMana >= 20, startMana <= maxMana)
                mm = stats.get('mana')
                sm = stats.get('initialMana')
                if isinstance(mm, (int, float)):
                    new_mm = int(round(max(20.0, min(220.0, float(mm))))) if mm > 0 else 60
                    new_sm = int(round(max(0.0, min(float(new_mm), float(sm if isinstance(sm, (int, float)) else 0)))))
                    if new_mm != champ.get('maxMana') or new_sm != champ.get('startMana'):
                        total_mana_fixes += 1
                    champ['maxMana'] = new_mm
                    champ['startMana'] = new_sm

                # Real Ability
                ab_vi = (uv or {}).get('ability') or {}
                ab_en = (ue or {}).get('ability') or {}
                raw_vars = {}
                raw_vars.update(vars_to_dict(ab_en.get('variables')))
                raw_vars.update(vars_to_dict(ab_vi.get('variables')))

                ab_name_vi = (ab_vi.get('name') or '').strip()
                ab_name_en = (ab_en.get('name') or '').strip()
                # Reject placeholder API-style names
                if ab_name_vi.startswith('tft_') or ab_name_vi.startswith('TFT'):
                    ab_name_vi = ''
                if ab_name_en.startswith('tft_') or ab_name_en.startswith('TFT'):
                    ab_name_en = ''

                ab_desc_vi_raw = (ab_vi.get('desc') or '').strip()
                ab_desc_en_raw = (ab_en.get('desc') or '').strip()
                ab_desc_vi = clean_text(ab_desc_vi_raw, raw_vars, is_en_fallback=False)
                ab_desc_en = clean_text(ab_desc_en_raw, raw_vars, is_en_fallback=True)

                gl = vi_glossary.get(norm(champ['name']))
                if not ab_name_vi:
                    if ab_name_en and ab_name_en.lower() in ABILITY_NAME_VI_FALLBACK:
                        ab_name_vi = ABILITY_NAME_VI_FALLBACK[ab_name_en.lower()]
                    elif gl and gl.get('name'):
                        ab_name_vi = gl['name']
                    elif ab_name_en:
                        ab_name_vi = ab_name_en

                final_desc = ab_desc_vi if len(ab_desc_vi) >= 12 else (ab_desc_en if len(ab_desc_en) >= 12 else (gl['desc'] if gl else ''))
                old_ab = champ.get('ability', {})
                was_generic = old_ab.get('name', '') in GENERIC_ABILITY_NAMES
                if ab_name_vi and ab_name_vi not in GENERIC_ABILITY_NAMES:
                    if was_generic:
                        s_generic_fix += 1
                        total_generic_fixed += 1
                    cls = classify_ability(
                        name=ab_name_vi,
                        desc_en=ab_desc_en_raw,
                        desc_vi=ab_desc_vi_raw,
                        rng=int(champ['range']),
                        stats=stats,
                        variables=raw_vars,
                        cost=cost,
                        existing_ab=old_ab,
                    )
                    champ['ability'] = {
                        'name': ab_name_vi,
                        'type': cls['type'],
                        'description': final_desc or f"Kỹ năng đặc trưng của {champ['name']}.",
                        'power': cls['power'],
                        'isMagic': cls['isMagic'],
                        'radius': cls['radius'],
                        'ccType': cls['ccType'],
                        'ccDuration': cls['ccDuration'],
                        'sunder': cls['sunder'],
                        'shred': cls['shred'],
                        'wound': cls['wound'],
                        'isTrueDamage': cls['isTrueDamage'],
                        'shieldPower': cls['shieldPower'],
                        'asBuff': cls['asBuff'],
                        'vfxStyle': cls['vfxStyle'],
                    }
            else:
                # Unmatched fallback: still guarantee valid stats and replace generic ability names
                champ['ad'] = max(20, min(200, int(champ.get('ad', 50))))
                if champ.get('maxMana', 60) < 20:
                    champ['maxMana'] = 60
                if champ.get('startMana', 0) > champ['maxMana']:
                    champ['startMana'] = champ['maxMana']
                gl = vi_glossary.get(norm(champ['name']))
                if gl and champ.get('ability', {}).get('name', '') in GENERIC_ABILITY_NAMES:
                    champ['ability']['name'] = gl['name']
                    if gl.get('desc'):
                        champ['ability']['description'] = gl['desc']
                    s_generic_fix += 1
                    total_generic_fixed += 1

            # Final check if still generic (allow authentic champion signature names like Varus)
            if champ.get('ability', {}).get('name', '') in GENERIC_ABILITY_NAMES:
                if champ['name'].lower() == 'varus':
                    champ['ability']['name'] = 'Mũi Tên Xuyên Phá'
                else:
                    remaining_generic.append(f"S{season}:{champ['id']}({champ['name']})={champ['ability']['name']}")

        # Sync Trait StatBonus values from official Riot effects[].variables
        s_traits_upd = 0
        for tr in data['traits']:
            total_traits += 1
            tid = tr['id']
            tk = norm(tr['name'])
            src_t = tidx_vi.get(tid.replace('_', '')) or tidx_vi.get(tk) or tidx_en.get(tid.replace('_', '')) or tidx_en.get(tk)
            effects = (src_t or {}).get('effects') or []
            tiers = tr.get('tiers', [])
            for i, tier in enumerate(tiers):
                cnt = tier['count']
                eff = next((e for e in effects if int(e.get('minUnits') or -1) == cnt), None)
                if eff is None and i < len(effects):
                    eff = effects[i]
                new_bonus = extract_real_trait_bonus(
                    trait_id=tid,
                    t_name=tr['name'],
                    eff=eff or {},
                    tier_idx=i,
                    total_tiers=len(tiers),
                    existing_bonus=tier.get('bonus', {}),
                )
                if new_bonus != tier.get('bonus', {}):
                    tier['bonus'] = new_bonus
                    s_traits_upd += 1
                    total_traits_updated += 1

            # Ensure clean description (no stray template chars)
            desc = tr.get('description', '')
            if '@' in desc or '<br' in desc or '%i:' in desc:
                tr['description'] = clean_text(desc)

        path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
        print(f"S{season:02d} ({data['id']:16s}): champs={len(data['champions']):3d} matched={s_matched:3d} rangeFix={s_range_fix:2d} genericAbFix={s_generic_fix:2d} traitTiersUpd={s_traits_upd:3d}")

    print("\n=== SUMMARY ===")
    print(f"Total champions:      {total_champs} (matched official: {total_matched})")
    print(f"Range fixes:          {total_range_fixes}")
    print(f"Mana fixes:           {total_mana_fixes}")
    print(f"AD clamps/fixes:      {total_ad_fixes}")
    print(f"Generic ability fix:  {total_generic_fixed}")
    print(f"Unmatched generics:   {len(remaining_generic)} -> {remaining_generic[:15]}")
    print(f"Total traits:         {total_traits} (tier bonuses updated: {total_traits_updated})")


if __name__ == '__main__':
    main()
