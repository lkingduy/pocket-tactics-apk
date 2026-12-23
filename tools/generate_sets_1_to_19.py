#!/usr/bin/env python3
"""Generates authentic TFT season JSON packs for Sets 2,3,5,8,9,11,12,13,14,15,16,17,18,19,
updates assets/art_manifest.json with zero duplicate image bloat,
and renders crisp 16-bit 640x360 pixel-art arena banners for each new season.
"""
import json
import math
import random
import re
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets/sets'
ARENAS_DIR = ROOT / 'assets/arenas'
MANIFEST_PATH = ROOT / 'assets/art_manifest.json'

ARCHETYPE_ART = {
    'knight': ('assets/portraits/paladin_gold.png', 'assets/sprites/paladin_gold.png'),
    'tank': ('assets/portraits/emerald_tank.png', 'assets/sprites/iron_jugg.png'),
    'mage': ('assets/portraits/galaxy_mage.png', 'assets/sprites/galaxy_mage.png'),
    'archer': ('assets/portraits/ashe_frost.png', 'assets/sprites/v3_ashe.png'),
    'assassin': ('assets/portraits/zed_shadow.png', 'assets/sprites/v3_zed.png'),
    'brawler': ('assets/portraits/vi_brawler.png', 'assets/sprites/vi_brawler.png'),
    'dragon': ('assets/portraits/dragon_astral.png', 'assets/sprites/v3_gnar.png'),
    'monster': ('assets/portraits/void_bug.png', 'assets/sprites/v3_khazix.png'),
    'mecha': ('assets/portraits/jayce_hex.png', 'assets/sprites/v3_jayce.png'),
    'idol': ('assets/portraits/sona_idol.png', 'assets/sprites/sona_idol.png'),
}

def norm(s):
    return re.sub(r'[^a-z0-9]', '', re.sub(r'\(.*?\)', '', s.lower()))

def guess_archetype(name):
    n = norm(name)
    if any(k in n for k in ['aurelion', 'shyvana', 'gnar', 'smolder', 'baron']):
        return 'dragon'
    if any(k in n for k in ['chogath', 'reksai', 'khazix', 'velkoz', 'belveth', 'kogmaw', 'skarner', 'zac', 'tahm', 'kobuko', 'smeech']):
        return 'monster'
    if any(k in n for k in ['ahri', 'lux', 'annie', 'annie', 'brand', 'veigar', 'syndra', 'orianna', 'viktor', 'karthus', 'lissandra', 'karma', 'lulu', 'neeko', 'malzahar', 'zyra', 'zoe', 'aurora', 'mel', 'cassiopeia', 'ryze', 'twistedfate', 'taliyah', 'hwei', 'nora', 'norra', 'renata']):
        return 'mage'
    if any(k in n for k in ['ashe', 'caitlyn', 'jinx', 'vayne', 'tristana', 'varus', 'xayah', 'aphelios', 'jhin', 'ezreal', 'kaisa', 'corki', 'lucian', 'senna', 'missfortune', 'sivir', 'twitch', 'zeri', 'smolder', 'kindred', 'draven', 'samira', 'kalista']):
        return 'archer'
    if any(k in n for k in ['zed', 'akali', 'katarina', 'khazix', 'shaco', 'talon', 'pyke', 'evelynn', 'diana', 'kayn', 'qiyana', 'briar', 'ekko', 'fizz', 'nocturne', 'viego', 'camille', 'rengar', 'naafiri']):
        return 'assassin'
    if any(k in n for k in ['vi', 'sett', 'lee', 'warwick', 'volibear', 'mundo', 'gragas', 'illaoi', 'jax', 'olaf', 'trundle', 'warwick', 'udyr', 'warwick', 'wukong', 'renekton', 'kled', 'riven', 'ambessa', 'warwick', 'urgot', 'vander', 'rumble']):
        return 'brawler'
    if any(k in n for k in ['braum', 'leona', 'taric', 'galio', 'sion', 'alistar', 'amumu', 'blitzcrank', 'malphite', 'nautilus', 'ornn', 'poppy', 'rammus', 'rell', 'shen', 'sejuani', 'tahm', 'thresh', 'ksante', 'yorick', 'mordekaiser', 'nasus', 'swain', 'maokai', 'hecarim', 'elise', 'nunu', 'singed']):
        return 'tank'
    if any(k in n for k in ['jayce', 'viktor', 'heime', 'ziggs', 'Corki', 'blitz']):
        return 'mecha'
    if any(k in n for k in ['sona', 'seraphine', 'janna', 'soraka', 'nami', 'yuumi', 'bard', 'milio', 'rakan', 'alune']):
        return 'idol'
    return 'knight'

def make_trait(tid, name, desc, color, is_origin=True, counts=(2, 4, 6), bonus_kind='balanced', em_comp=None, mech_key=None, team_wide=False):
    tiers = []
    tier_names = ['bronze', 'silver', 'gold', 'prismatic']
    for i, c in enumerate(counts):
        s = i + 1
        tname = tier_names[min(i, 3)]
        if bonus_kind == 'ad':
            bonus = {'ad': 14 * s, 'attackSpeed': round(0.08 * s, 2)}
            label = f'+{14*s} SMCK, +{8*s}% TĐ'
        elif bonus_kind == 'ap':
            bonus = {'ap': 18 * s, 'manaPerSec': s}
            label = f'+{18*s} SMPT, +{s} Mana/s'
        elif bonus_kind == 'tank':
            bonus = {'hp': 150 * s, 'armor': 16 * s, 'mr': 16 * s}
            label = f'+{150*s} Máu, +{16*s} Giáp/KP'
        elif bonus_kind == 'as':
            bonus = {'attackSpeed': round(0.16 * s, 2), 'critChance': round(0.08 * s, 2)}
            label = f'+{16*s}% TĐ, +{8*s}% CM'
        elif bonus_kind == 'crit':
            bonus = {'critChance': round(0.15 * s, 2), 'damageAmp': round(0.10 * s, 2)}
            label = f'+{15*s}% CM, +{10*s}% ST'
        elif bonus_kind == 'heal':
            bonus = {'lifesteal': round(0.12 * s, 2), 'shield': 110 * s}
            label = f'+{12*s}% HM, +{110*s} Khiên'
        else:
            bonus = {'hp': 100 * s, 'ad': 8 * s, 'ap': 10 * s, 'damageAmp': round(0.06 * s, 2)}
            label = f'+{100*s} Máu, +{8*s} SMCK, +{10*s} SMPT'
        tiers.append({'count': c, 'label': label, 'tier': tname, 'bonus': bonus})
    d = {
        'id': tid,
        'name': name,
        'description': desc,
        'color': color,
        'isOrigin': is_origin,
        'teamWide': team_wide,
        'tiers': tiers,
    }
    if em_comp:
        d['emblemComponent'] = em_comp
    if mech_key:
        d['mechanicKey'] = mech_key
    return d

def make_champ(prefix, name, cost, traits, rng, primary='#60A5FA', accent='#FACC15', unlock=None):
    arch = guess_archetype(name)
    hp_map = {1: 580, 2: 680, 3: 800, 4: 950, 5: 1120, 7: 1420}
    ad_map = {1: 42, 2: 50, 3: 58, 4: 68, 5: 80, 7: 105}
    as_map = {1: 0.68, 2: 0.72, 3: 0.76, 4: 0.82, 5: 0.90, 7: 0.98}
    is_ranged = arch in ('mage', 'archer', 'idol')
    is_magic = arch in ('mage', 'idol', 'dragon')
    rng_val = 4 if is_ranged else 1
    hp = hp_map.get(cost, 800) + rng.randint(-30, 60) + (0 if is_ranged else 90)
    ad = ad_map.get(cost, 55) + rng.randint(-3, 5)
    ab_types = {
        'mage': ('aoeBlast', 'Bão Năng Lượng', 'Gây ST phép diện rộng quanh mục tiêu.'),
        'archer': ('multiShot', 'Loạt Tên Xuyên Phá', 'Bắn nhiều mũi tên tốc độ cao vào kẻ địch.'),
        'assassin': ('assassinStrike', 'Ảnh Kích', 'Lao tới sau lưng và dồn ST chí mạng.'),
        'tank': ('shieldBuff', 'Thành Lũy Thép', 'Tạo khiên lớn và hất tung kẻ địch gần.'),
        'brawler': ('knockupSlam', 'Địa Chấn', 'Đập mạnh xuống đất gây choáng mục tiêu.'),
        'dragon': ('meteorStrike', 'Hơi Thở Long Thần', 'Trút mưa lửa thiêu rụi đội hình địch.'),
        'idol': ('healTeam', 'Khúc Ca Hộ Mệnh', 'Hồi máu & tăng sức mạnh cho đồng minh.'),
        'monster': ('executeStrike', 'Nuốt Chửng', 'Cắn xé gây ST chuẩn lên kẻ địch thấp máu.'),
        'mecha': ('laserBeam', 'Tia Hủy Diệt', 'Bắn tia laser xuyên thấu hàng kẻ địch.'),
        'knight': ('dashStrike', 'Xung Phong', 'Lướt chém gây sát thương & tạo lá chắn.'),
    }
    atype, aname, adesc = ab_types[arch]
    power_map = {1: 185, 2: 245, 3: 325, 4: 430, 5: 575, 7: 820}
    cid = f'{prefix}_{norm(name)}'
    c = {
        'id': cid,
        'name': name,
        'cost': cost,
        'shopTier': 5 if cost >= 6 else cost,
        'traits': traits,
        'hp': hp,
        'ad': ad,
        'attackSpeed': round(as_map.get(cost, 0.75) + rng.uniform(-0.03, 0.04), 2),
        'range': rng_val,
        'armor': 35 + cost * 6 - (10 if is_ranged else 0),
        'mr': 35 + cost * 5 - (8 if is_ranged else 0),
        'startMana': 25 if is_magic else 15,
        'maxMana': 75 if cost >= 5 else (85 if is_magic else 75),
        'spriteArchetype': arch,
        'primaryColor': primary,
        'secondaryColor': '#1E293B',
        'accentColor': accent,
        'ability': {
            'name': aname,
            'type': atype,
            'description': adesc,
            'power': power_map.get(cost, 260),
            'isMagic': is_magic,
            'radius': 2 if atype in ('aoeBlast', 'meteorStrike', 'multiShot', 'healTeam') else 1,
            'ccType': 'stun' if atype in ('knockupSlam', 'shieldBuff') else 'none',
            'ccDuration': 1.25 if atype in ('knockupSlam', 'shieldBuff') else 0.0,
            'sunder': False,
            'shred': False,
            'wound': atype == 'meteorStrike',
            'isTrueDamage': atype == 'executeStrike',
            'shieldPower': float(180 + cost * 55) if atype in ('shieldBuff', 'dashStrike') else 0.0,
            'asBuff': 0.25 if atype == 'healTeam' else 0.0,
            'vfxStyle': 'default',
        },
    }
    if unlock:
        ukey, utarget, udesc = unlock
        c['isUnlockable'] = True
        c['unlockKey'] = ukey
        c['unlockTarget'] = utarget
        c['unlockDesc'] = udesc
    return c

# Compact authentic TFT season specs for the 14 NEW seasons
SEASONS = [
    {
        'id': 'set_02_elements', 'num': 2, 'prefix': 's2',
        'name': 'Mùa 2: Nguyên Tố Trỗi Dậy', 'subtitle': 'Ô Nguyên Tố (Lửa / Nước / Gió / Đất)',
        'desc': 'Cơ chế Ô Nguyên Tố ngẫu nhiên mỗi trận, Qiyana đổi hệ linh hoạt & Lux 7 vàng Avatar!',
        'mechanic': 'elements', 'mech_desc': '2 Ô Nguyên Tố (Lửa/Nước/Gió/Đất) buff mạnh tướng đứng lên; không có Lõi (chuẩn lịch sử).',
        'primary': '#F97316', 'secondary': '#0C4A6E', 'tileA': '#2B1F1E', 'tileB': '#1F171A', 'border': '#B45309',
        'origins': [
            ('inferno', 'Hỏa Ngục', '#EF4444', 'ap'), ('ocean', 'Đại Dương', '#0EA5E9', 'ap'),
            ('cloud', 'Gió', '#5EEAD4', 'tank'), ('mountain', 'Đất', '#D97706', 'tank'),
            ('glacial', 'Băng Quốc', '#38BDF8', 'as'), ('desert', 'Cát', '#FACC15', 'ad'),
            ('shadow', 'Bóng Tối', '#9333EA', 'crit'), ('light', 'Ánh Sáng', '#FEF08A', 'heal'),
            ('electric', 'Sấm Sét', '#FDE047', 'crit'), ('woodland', 'Rừng', '#22C55E', 'tank'),
            ('poison', 'Độc', '#84CC16', 'ap'), ('steel', 'Thép', '#94A3B8', 'tank'),
            ('crystal', 'Pha Lê', '#EC4899', 'tank'),
        ],
        'classes': [
            ('mage', 'Pháp Sư', '#A855F7', 'ap'), ('ranger', 'Xạ Thủ', '#F59E0B', 'as'),
            ('assassin', 'Sát Thủ', '#6366F1', 'crit'), ('berserker', 'Cuồng Chiến', '#EF4444', 'ad'),
            ('warden', 'Hộ Vệ', '#64748B', 'tank'), ('mystic', 'Bí Ẩn', '#14B8A6', 'heal'),
            ('summoner', 'Triệu Hồi', '#22C55E', 'ap'), ('blademaster', 'Kiếm Khách', '#FBBF24', 'as'),
            ('predator', 'Mãnh Thú', '#DC2626', 'ad'), ('druid', 'Tự Nhiên', '#10B981', 'heal'),
            ('alchemist', 'Giả Kim', '#84CC16', 'ap'),
        ],
        'roster': [
            ('Diana',1),('Ivern',1),('KogMaw',1),('Maokai',1),('Nasus',1),('Ornn',1),('RekSai',1),('Renekton',1),('Taliyah',1),('Vayne',1),('Vladimir',1),('Warwick',1),('Zyra',1),
            ('Braum',2),('Jax',2),('LeBlanc',2),('Malzahar',2),('Neeko',2),('Skarner',2),('Syndra',2),('Thresh',2),('Varus',2),('Volibear',2),('Yasuo',2),('Senna',2),
            ('Aatrox',3),('Azir',3),('DrMundo',3),('Ezreal',3),('Kindred',3),('Nautilus',3),('Nocturne',3),('Qiyana',3),('Sion',3),('Sivir',3),('Soraka',3),('Veigar',3),('Karma',3),
            ('Annie',4),('Ashe',4),('Brand',4),('Janna',4),('KhaZix',4),('Malphite',4),('Olaf',4),('Twitch',4),('Yorick',4),('Amumu',4),
            ('MasterYi',5),('Nami',5),('Singed',5),('Taric',5),('Zed',5),('Lux',7),
        ],
    },
    {
        'id': 'set_03_galaxies', 'num': 3, 'prefix': 's3',
        'name': 'Mùa 3: Vô Hạn Thiên Hà', 'subtitle': '10 Thiên Hà thay đổi luật trận đấu',
        'desc': 'Khám phá Neekoverse, Trade Sector, Superdense cùng cơ chế Thiên Hà ngẫu nhiên mỗi ván!',
        'mechanic': 'galaxies', 'mech_desc': '1 trong 10 Thiên Hà biến đổi luật toàn trận (chuẩn lịch sử, không có Lõi).',
        'primary': '#38BDF8', 'secondary': '#1E1B4B', 'tileA': '#1A2038', 'tileB': '#14182D', 'border': '#4F46E5',
        'origins': [
            ('star_guardian', 'Vệ Binh Tinh Tú', '#EC4899', 'ap'), ('cybernetic', 'Siêu Công Nghệ', '#38BDF8', 'balanced'),
            ('dark_star', 'Hắc Tinh', '#9333EA', 'crit'), ('rebel', 'Nổi Loạn', '#F97316', 'heal'),
            ('chrono', 'Thời Không', '#FACC15', 'as'), ('mech_pilot', 'Phi Công', '#EF4444', 'tank'),
            ('space_pirate', 'Không Tặc', '#F59E0B', 'ad'), ('celestial', 'Vũ Trụ', '#22D3EE', 'heal'),
            ('battlecast', 'Cỗ Máy Chiến Đấu', '#84CC16', 'balanced'), ('astro', 'Phi Hành Gia', '#60A5FA', 'ap'),
            ('void', 'Hư Không', '#A855F7', 'crit'),
        ],
        'classes': [
            ('vanguard', 'Tiên Phong', '#94A3B8', 'tank'), ('brawler', 'Đấu Sĩ', '#22C55E', 'tank'),
            ('blademaster', 'Kiếm Khách', '#FACC15', 'as'), ('blaster', 'Pháo Thủ', '#EF4444', 'ad'),
            ('sniper', 'Xạ Thủ', '#38BDF8', 'crit'), ('sorcerer', 'Pháp Sư', '#A855F7', 'ap'),
            ('infiltrator', 'Mật Thám', '#6366F1', 'as'), ('protector', 'Hộ Vệ', '#14B8A6', 'heal'),
            ('mystic', 'Bí Ẩn', '#5EEAD4', 'tank'), ('starship', 'Phi Thuyền', '#F97316', 'ap'),
            ('demolitionist', 'Phá Hủy', '#DC2626', 'ap'),
        ],
        'roster': [
            ('Caitlyn',1),('Fiora',1),('Graves',1),('Jarvan',1),('KhaZix',1),('Leona',1),('Malphite',1),('Poppy',1),('TwistedFate',1),('Xayah',1),('Ziggs',1),('Zoe',1),('Illaoi',1),
            ('Ahri',2),('Annie',2),('Blitzcrank',2),('Darius',2),('KaiSa',2),('Lucian',2),('Mordekaiser',2),('Rakan',2),('Shen',2),('Sona',2),('XinZhao',2),('Yasuo',2),('Zed',2),
            ('Ashe',3),('Ezreal',3),('Jayce',3),('Karma',3),('MasterYi',3),('Neeko',3),('Rumble',3),('Shaco',3),('Syndra',3),('Vi',3),('Cassiopeia',3),('Vayne',3),
            ('ChoGath',4),('Fizz',4),('Irelia',4),('Jhin',4),('Jinx',4),('Kayle',4),('Riven',4),('Soraka',4),('VelKoz',4),('Wukong',4),('Viktor',4),
            ('AurelionSol',5),('Ekko',5),('Gangplank',5),('Janna',5),('Lulu',5),('MissFortune',5),('Thresh',5),('Urgot',5),('Xerath',5),
        ],
    },
    {
        'id': 'set_05_reckoning', 'num': 5, 'prefix': 's5',
        'name': 'Mùa 5: Ngày Phán Quyết', 'subtitle': 'Trang Bị Ánh Sáng & Hắc Ám + Phúc Lành',
        'desc': 'Kho Vũ Khí Ánh Sáng / Hắc Ám và Phúc Lành Thần Thánh khi còn dưới 40 HP!',
        'mechanic': 'reckoning', 'mech_desc': 'Kho Vũ Khí Hắc Ám (2-2/3-2), Ánh Sáng (3-6/4-2) & Phúc Lành (<40 HP).',
        'primary': '#C084FC', 'secondary': '#1E1B4B', 'tileA': '#241C36', 'tileB': '#1B152A', 'border': '#9333EA',
        'origins': [
            ('dawnbringer', 'Thần Sứ', '#38BDF8', 'heal'), ('nightbringer', 'Ma Sứ', '#EF4444', 'crit'),
            ('forgotten', 'Suy Vong', '#14B8A6', 'ad'), ('redeemed', 'Thiên Thần', '#FACC15', 'tank'),
            ('draconic', 'Long Tộc', '#22C55E', 'balanced'), ('hellion', 'Ác Quỷ', '#F97316', 'as'),
            ('abomination', 'Thây Ma', '#84CC16', 'tank'), ('coven', 'Tiên Hắc Ám', '#C084FC', 'ap'),
            ('ironclad', 'Thiết Giáp', '#94A3B8', 'tank'), ('revenant', 'Tà Thần', '#6366F1', 'heal'),
            ('sentinel', 'Vệ Binh Ánh Sáng', '#FEF08A', 'as'), ('verdant', 'Mộc Linh', '#10B981', 'heal'),
        ],
        'classes': [
            ('skirmisher', 'Chiến Binh', '#F59E0B', 'ad'), ('legionnaire', 'Quân Đoàn', '#DC2626', 'as'),
            ('spellweaver', 'Ma Pháp Sư', '#A855F7', 'ap'), ('ranger', 'Cung Thủ', '#22D3EE', 'as'),
            ('assassin', 'Sát Thủ', '#6366F1', 'crit'), ('knight', 'Hiệp Sĩ', '#CBD5E1', 'tank'),
            ('brawler', 'Đấu Sĩ', '#22C55E', 'tank'), ('cavalier', 'Kỵ Sĩ', '#64748B', 'tank'),
            ('mystic', 'Bí Ẩn', '#5EEAD4', 'heal'), ('invoker', 'Tái Tạo', '#38BDF8', 'ap'),
            ('cannoneer', 'Pháo Thủ', '#F97316', 'ad'),
        ],
        'roster': [
            ('Aatrox',1),('Gragas',1),('Kalista',1),('KhaZix',1),('Kled',1),('Leona',1),('Poppy',1),('Udyr',1),('Vayne',1),('Vladimir',1),('Warwick',1),('Ziggs',1),('Olaf',1),
            ('Brand',2),('Hecarim',2),('Kennen',2),('LeBlanc',2),('Nautilus',2),('Sejuani',2),('Sett',2),('Soraka',2),('Syndra',2),('Thresh',2),('Trundle',2),('Varus',2),('Viktor',2),
            ('Katarina',3),('LeeSin',3),('Lulu',3),('Lux',3),('Morgana',3),('Nidalee',3),('Nocturne',3),('Nunu',3),('Pantheon',3),('Riven',3),('Yasuo',3),('Zyra',3),('MissFortune',3),
            ('Aphelios',4),('Diana',4),('Draven',4),('Ivern',4),('Jax',4),('Karma',4),('Mordekaiser',4),('Rell',4),('Ryze',4),('Taric',4),('VelKoz',4),('Galio',4),('Lucian',4),
            ('Darius',5),('Garen',5),('Heimerdinger',5),('Kayle',5),('Kindred',5),('Teemo',5),('Viego',5),('Volibear',5),('Akshan',5),('Gwen',5),
        ],
    },
    {
        'id': 'set_08_monsters', 'num': 8, 'prefix': 's8',
        'name': 'Mùa 8: Quái Vật Tấn Công!', 'subtitle': 'Lõi Anh Hùng (Hero Augments) & Hiểm Họa',
        'desc': 'Siêu nhân, Vệ Binh Tinh Tú, Kaiju Hiểm Họa và hệ thống Lõi Anh Hùng cường hóa tướng chủ lực!',
        'mechanic': 'heroAugments', 'mech_desc': 'Lõi Anh Hùng độc quyền (Chủ Lực/Hỗ Trợ) + 3 vòng Lõi + Kho Đồ Ánh Sáng.',
        'primary': '#EF4444', 'secondary': '#1E293B', 'tileA': '#1F2937', 'tileB': '#17202C', 'border': '#DC2626',
        'origins': [
            ('anima_squad', 'Siêu Thú', '#EC4899', 'balanced'), ('star_guardian', 'Vệ Binh Tinh Tú', '#F472B6', 'ap'),
            ('mecha_prime', 'Thần Giáp', '#F59E0B', 'tank'), ('laser_corps', 'Quân Đoàn Laser', '#38BDF8', 'ad'),
            ('ox_force', 'Ngưu Binh', '#EF4444', 'tank'), ('underground', 'Đạo Chích', '#FACC15', 'balanced'),
            ('threat', 'Hiểm Họa', '#9333EA', 'crit'), ('gadgeteen', 'Thần Đồng', '#22C55E', 'ap'),
            ('admin', 'A.D.M.I.N', '#06B6D4', 'as'), ('civilian', 'Thường Dân', '#CBD5E1', 'heal'),
            ('supers', 'Siêu Nhân', '#F97316', 'ad'),
        ],
        'classes': [
            ('duelist', 'Song Đấu', '#FACC15', 'as'), ('sureshot', 'Xạ Kích', '#EF4444', 'ad'),
            ('spellslinger', 'Ma Pháp Sư', '#A855F7', 'ap'), ('recon', 'Đặc Nhiệm', '#22D3EE', 'crit'),
            ('brawler', 'Đấu Sĩ', '#22C55E', 'tank'), ('aegis', 'Hộ Công', '#38BDF8', 'tank'),
            ('defender', 'Vệ Quân', '#94A3B8', 'tank'), ('hacker', 'Tin Tặc', '#6366F1', 'crit'),
            ('heart', 'Tình Nhân', '#EC4899', 'ap'), ('mascot', 'Linh Vật', '#10B981', 'heal'),
            ('renegade', 'Ngoại Đạo', '#DC2626', 'ad'), ('prankster', 'Siêu Lừa', '#F472B6', 'as'),
        ],
        'roster': [
            ('Ashe',1),('Blitzcrank',1),('Galio',1),('Gangplank',1),('Kayle',1),('Lulu',1),('Lux',1),('Nasus',1),('Poppy',1),('Renekton',1),('Sylas',1),('Talon',1),('Wukong',1),
            ('Annie',2),('Camille',2),('Draven',2),('Ezreal',2),('Fiora',2),('Jinx',2),('LeeSin',2),('Malphite',2),('Rell',2),('Sivir',2),('Vi',2),('Yasuo',2),('Yuumi',2),
            ('Alistar',3),('ChoGath',3),('Jax',3),('KaiSa',3),('LeBlanc',3),('Nilah',3),('Rammus',3),('Riven',3),('Senna',3),('Sona',3),('Vayne',3),('VelKoz',3),('Zoe',3),
            ('AurelionSol',4),('BelVeth',4),('Ekko',4),('MissFortune',4),('Samira',4),('Sejuani',4),('Sett',4),('Soraka',4),('Taliyah',4),('Viego',4),('Zac',4),('Zed',4),
            ('Aphelios',5),('Fiddlesticks',5),('Janna',5),('Leona',5),('Mordekaiser',5),('Nunu',5),('Syndra',5),('Urgot',5),
        ],
    },
    {
        'id': 'set_09_runeterra', 'num': 9, 'prefix': 's9',
        'name': 'Mùa 9: Runeterra Tái Hợp', 'subtitle': '12 Cổng Vùng Đất & 8 Huyền Thoại',
        'desc': 'Chọn Huyền Thoại (Urf/Ornn/Ezreal/ASol/TF...) & Cổng Vùng Đất Runeterra để định hình trận đấu!',
        'mechanic': 'legends', 'mech_desc': '8 Huyền Thoại định hình cột Lõi 1 + 12 Cổng Vùng Đất + Lò Rèn Ornn/Ánh Sáng.',
        'primary': '#FACC15', 'secondary': '#0F172A', 'tileA': '#1E2A3A', 'tileB': '#17212E', 'border': '#D97706',
        'origins': [
            ('demacia', 'Demacia', '#FEF08A', 'tank'), ('noxus', 'Noxus', '#EF4444', 'ad'),
            ('ionia', 'Ionia', '#F472B6', 'as'), ('piltover', 'Piltover', '#38BDF8', 'balanced'),
            ('zaun', 'Zaun', '#84CC16', 'as'), ('shurima', 'Shurima', '#FACC15', 'heal'),
            ('freljord', 'Freljord', '#22D3EE', 'tank'), ('shadow_isles', 'Quần Đảo Bóng Đêm', '#14B8A6', 'heal'),
            ('targon', 'Targon', '#60A5FA', 'heal'), ('yordle', 'Yordle', '#22C55E', 'ap'),
            ('void', 'Hư Không', '#A855F7', 'crit'), ('darkin', 'Darkin', '#B91C1C', 'ad'),
        ],
        'classes': [
            ('bastion', 'Can Trường', '#94A3B8', 'tank'), ('bruiser', 'Đấu Sĩ', '#22C55E', 'tank'),
            ('challenger', 'Thách Đấu', '#F59E0B', 'as'), ('deadeye', 'Thiện Xạ', '#EF4444', 'ad'),
            ('gunner', 'Bắn Tỉa', '#F97316', 'ad'), ('invoker', 'Hiệu Triệu', '#38BDF8', 'ap'),
            ('juggernaut', 'Dũng Sĩ', '#D97706', 'tank'), ('multicaster', 'Đa Chú', '#C084FC', 'ap'),
            ('rogue', 'Vô Pháp', '#6366F1', 'crit'), ('slayer', 'Đồ Tể', '#DC2626', 'crit'),
            ('sorcerer', 'Pháp Sư', '#A855F7', 'ap'), ('strategist', 'Quân Sư', '#FACC15', 'balanced'),
        ],
        'roster': [
            ('Cassiopeia',1),('ChoGath',1),('Irelia',1),('Jhin',1),('Kayle',1),('Malzahar',1),('Maokai',1),('Orianna',1),('Poppy',1),('Renekton',1),('Samira',1),('Tristana',1),('Viego',1),
            ('Ashe',2),('Galio',2),('Jinx',2),('Kassadin',2),('Kled',2),('Sett',2),('Soraka',2),('Swain',2),('Taliyah',2),('Teemo',2),('Vi',2),('Warwick',2),('Zed',2),
            ('Akshan',3),('Darius',3),('Ekko',3),('Garen',3),('Jayce',3),('Kalista',3),('Karma',3),('Katarina',3),('Lissandra',3),('RekSai',3),('Sona',3),('Taric',3),('VelKoz',3),
            ('Aphelios',4),('Azir',4),('Gwen',4),('Jarvan',4),('KaiSa',4),('Lux',4),('Nasus',4),('Sejuani',4),('Shen',4),('Urgot',4),('Yasuo',4),('Zeri',4),
            ('Aatrox',5),('Ahri',5),('BelVeth',5),('Heimerdinger',5),('KSante',5),('Ryze',5),('Senna',5),('Sion',5),
        ],
    },
    {
        'id': 'set_11_inkborn', 'num': 11, 'prefix': 's11',
        'name': 'Mùa 11: Họa Thế Chi Linh', 'subtitle': '24 Kỳ Ngộ & Hình Xăm Mặc Ảnh',
        'desc': '24 cuộc gặp gỡ bất ngờ (Encounters) thay đổi luật giữa trận cùng 6 Hình Xăm Mặc Ảnh độc quyền!',
        'mechanic': 'encounters', 'mech_desc': 'Kỳ Ngộ (Encounters) ở Stage 2-3/3-3/4-5 + Hình Xăm Mặc Ảnh + Lõi + Kho Tạo Tác/Ánh Sáng.',
        'primary': '#10B981', 'secondary': '#064E3B', 'tileA': '#1A2D28', 'tileB': '#142420', 'border': '#059669',
        'origins': [
            ('storyweaver', 'Sử Gia', '#FACC15', 'balanced'), ('inkshadow', 'Mặc Ảnh', '#10B981', 'ad'),
            ('fated', 'Định Mệnh', '#EC4899', 'ap'), ('mythic', 'Thần Thoại', '#38BDF8', 'tank'),
            ('heavenly', 'Thiên Cung', '#FEF08A', 'balanced'), ('porcelain', 'Sứ Thanh Hoa', '#60A5FA', 'as'),
            ('ghostly', 'U Hồn', '#14B8A6', 'crit'), ('umbral', 'Hắc Nguyệt', '#A855F7', 'crit'),
            ('dragonlord', 'Long Vương', '#F97316', 'as'), ('fortune', 'Thần Tài', '#EF4444', 'balanced'),
            ('dryad', 'Thần Rừng', '#22C55E', 'tank'), ('sage', 'Hiền Giả', '#F59E0B', 'ap'),
        ],
        'classes': [
            ('warden', 'Cảnh Vệ', '#94A3B8', 'tank'), ('bruiser', 'Đấu Sĩ', '#22C55E', 'tank'),
            ('behemoth', 'Khổng Lồ', '#64748B', 'tank'), ('arcanist', 'Pháp Sư', '#A855F7', 'ap'),
            ('invoker', 'Thuật Sĩ', '#38BDF8', 'ap'), ('duelist', 'Song Đấu', '#FACC15', 'as'),
            ('reaper', 'Tử Thần', '#DC2626', 'crit'), ('sniper', 'Bắn Tỉa', '#EF4444', 'ad'),
            ('trickshot', 'Xạ Thuật', '#F97316', 'ad'), ('altruist', 'Quý Nhân', '#34D399', 'heal'),
            ('exalted', 'Cao Quý', '#FEF08A', 'balanced'),
        ],
        'roster': [
            ('Ahri',1),('Caitlyn',1),('ChoGath',1),('Darius',1),('Garen',1),('Jax',1),('KhaZix',1),('Kobuko',1),('KogMaw',1),('Malphite',1),('RekSai',1),('Sivir',1),('Yasuo',1),
            ('Aatrox',2),('Gnar',2),('Janna',2),('Kindred',2),('Lux',2),('Neeko',2),('Qiyana',2),('Riven',2),('Senna',2),('Shen',2),('Teemo',2),('Yorick',2),('Zyra',2),
            ('Alune',3),('Amumu',3),('Aphelios',3),('Bard',3),('Diana',3),('Illaoi',3),('Soraka',3),('TahmKench',3),('Thresh',3),('Tristana',3),('Volibear',3),('Yone',3),('Zoe',3),
            ('Annie',4),('Ashe',4),('Galio',4),('KaiSa',4),('Kayn',4),('LeeSin',4),('Lillia',4),('Morgana',4),('Nautilus',4),('Ornn',4),('Sylas',4),('Syndra',4),
            ('Azir',5),('Hwei',5),('Irelia',5),('Lissandra',5),('Rakan',5),('Sett',5),('Udyr',5),('Wukong',5),('Xayah',5),
        ],
    },
    {
        'id': 'set_12_magic', 'num': 12, 'prefix': 's12',
        'name': 'Mùa 12: Hỗn Loạn Huyền Diệu', 'subtitle': '28 Bùa (Charms) & Chảo Vàng',
        'desc': 'Mua Bùa phép thuật trực tiếp trong Cửa Hàng mỗi vòng và ghép Chảo Vàng tạo Ấn Hệ mới!',
        'mechanic': 'charms', 'mech_desc': '28 Bùa (Charms) xuất hiện trong Shop (mua 1/vòng) + Chảo Vàng + 3 vòng Lõi.',
        'primary': '#EC4899', 'secondary': '#3B0764', 'tileA': '#2B193D', 'tileB': '#211330', 'border': '#DB2777',
        'origins': [
            ('portal', 'Thông Đạo', '#38BDF8', 'ap'), ('eldritch', 'Kỳ Quái', '#9333EA', 'tank'),
            ('honeymancy', 'Ong Mật', '#FACC15', 'balanced'), ('faerie', 'Tiên Linh', '#F472B6', 'heal'),
            ('witchcraft', 'Hắc Thuật', '#A855F7', 'ap'), ('frost', 'Băng Giá', '#22D3EE', 'ad'),
            ('pyro', 'Hỏa', '#EF4444', 'as'), ('sugarcraft', 'Bánh Ngọt', '#EC4899', 'balanced'),
            ('chrono', 'Thời Không', '#60A5FA', 'ap'), ('dragon', 'Rồng', '#F97316', 'crit'),
            ('arcana', 'Ẩn Chính', '#FEF08A', 'balanced'),
        ],
        'classes': [
            ('bastion', 'Can Trường', '#94A3B8', 'tank'), ('vanguard', 'Tiên Phong', '#64748B', 'tank'),
            ('shapeshifter', 'Hóa Hình', '#22C55E', 'tank'), ('mage', 'Pháp Sư', '#A855F7', 'ap'),
            ('scholar', 'Học Giả', '#38BDF8', 'ap'), ('blaster', 'Pháo Thủ', '#EF4444', 'ad'),
            ('hunter', 'Thợ Săn', '#F97316', 'ad'), ('multistriker', 'Liên Hoàn', '#FACC15', 'as'),
            ('warrior', 'Chiến Binh', '#DC2626', 'crit'), ('preserver', 'Bảo Hộ', '#34D399', 'heal'),
            ('incantor', 'Thần Chú', '#C084FC', 'ap'),
        ],
        'roster': [
            ('Ashe',1),('Blitzcrank',1),('Elise',1),('Jax',1),('Jayce',1),('Lillia',1),('Nomsy',1),('Poppy',1),('Seraphine',1),('Soraka',1),('Twitch',1),('Warwick',1),('Ziggs',1),('Zoe',1),
            ('Ahri',2),('Akali',2),('Cassiopeia',2),('Galio',2),('Kassadin',2),('KogMaw',2),('Nilah',2),('Nunu',2),('Rumble',2),('Shyvana',2),('Syndra',2),('Tristana',2),('Zilean',2),
            ('Bard',3),('Ezreal',3),('Hecarim',3),('Hwei',3),('Jinx',3),('Katarina',3),('Mordekaiser',3),('Neeko',3),('Shen',3),('Swain',3),('Veigar',3),('Vex',3),('Wukong',3),
            ('Fiora',4),('Gwen',4),('Kalista',4),('Karma',4),('Nami',4),('Nasus',4),('Olaf',4),('Rakan',4),('Ryze',4),('TahmKench',4),('Taric',4),('Varus',4),
            ('Briar',5),('Camille',5),('Diana',5),('Milio',5),('Morgana',5),('Norra',5),('Smolder',5),('Xerath',5),
        ],
    },
    {
        'id': 'set_13_arcane', 'num': 13, 'prefix': 's13',
        'name': 'Mùa 13: Bước Vào Arcane', 'subtitle': 'Dị Thường 4-6 & Trang Bị Hóa Chủ',
        'desc': 'Kỳ Ngộ Mở Màn Arcane, vòng Dị Thường 4-6 (xoay 1g chọn 1/24 tiến hóa vĩnh viễn) & đồ Hóa Chủ!',
        'mechanic': 'anomaly', 'mech_desc': 'Dị Thường 4-6 (tiến hóa vĩnh viễn 1 tướng) + Kỳ Ngộ Mở Màn + Trang bị Hóa Chủ.',
        'primary': '#84CC16', 'secondary': '#1F2937', 'tileA': '#1F2A24', 'tileB': '#161F1B', 'border': '#65A30D',
        'origins': [
            ('chem_baron', 'Hóa Chủ', '#84CC16', 'balanced'), ('enforcer', 'Cảnh Binh', '#38BDF8', 'tank'),
            ('rebel', 'Nổi Loạn', '#EC4899', 'as'), ('black_rose', 'Hoa Hồng Đen', '#9333EA', 'ap'),
            ('conqueror', 'Chinh Phục', '#EF4444', 'ad'), ('academy', 'Học Viện', '#FACC15', 'balanced'),
            ('firelight', 'Ánh Lửa', '#22C55E', 'heal'), ('scrap', 'Tái Chế', '#F97316', 'tank'),
            ('family', 'Gia Đình', '#F472B6', 'balanced'), ('automata', 'Cỗ Máy Tự Động', '#06B6D4', 'tank'),
            ('experiment', 'Thí Nghiệm', '#10B981', 'heal'), ('emissary', 'Sứ Giả', '#FEF08A', 'balanced'),
        ],
        'classes': [
            ('bruiser', 'Đấu Sĩ', '#22C55E', 'tank'), ('sentinel', 'Vệ Binh', '#94A3B8', 'tank'),
            ('watcher', 'Giám Sát', '#64748B', 'tank'), ('sorcerer', 'Pháp Sư', '#A855F7', 'ap'),
            ('visionary', 'Tiên Tri', '#38BDF8', 'ap'), ('dominator', 'Thống Trị', '#84CC16', 'ap'),
            ('artillerist', 'Pháo Binh', '#F97316', 'ad'), ('sniper', 'Bắn Tỉa', '#EF4444', 'ad'),
            ('quickstriker', 'Cực Tốc', '#FACC15', 'as'), ('ambusher', 'Phục Kích', '#6366F1', 'crit'),
            ('pit_fighter', 'Võ Sĩ Lồng Sắt', '#DC2626', 'heal'), ('form_swapper', 'Song Hình', '#EC4899', 'balanced'),
        ],
        'roster': [
            ('Amumu',1),('Darius',1),('Draven',1),('Irelia',1),('Lux',1),('Maddie',1),('Morgana',1),('Powder',1),('Singed',1),('Steb',1),('Trundle',1),('Vex',1),('Violet',1),('Zyra',1),
            ('Akali',2),('Camille',2),('Leona',2),('Nocturne',2),('Rell',2),('RenataGlasc',2),('Sett',2),('Tristana',2),('Urgot',2),('Vander',2),('Vladimir',2),('Zeri',2),('Ziggs',2),
            ('Blitzcrank',3),('Cassiopeia',3),('Ezreal',3),('Gangplank',3),('KogMaw',3),('Loris',3),('Nami',3),('Nunu',3),('Renni',3),('Scar',3),('Smeech',3),('Swain',3),('TwistedFate',3),
            ('Ambessa',4),('Corki',4),('DrMundo',4),('Ekko',4),('Elise',4),('Garen',4),('Heimerdinger',4),('Illaoi',4),('Silco',4),('Twitch',4),('Vi',4),('Zoe',4),
            ('Caitlyn',5),('Jayce',5),('Jinx',5),('LeBlanc',5),('Malzahar',5),('Mordekaiser',5),('Rumble',5),('Sevika',5),('Mel',5),('Viktor',5),
        ],
    },
    {
        'id': 'set_14_cyber', 'num': 14, 'prefix': 's14',
        'name': 'Mùa 14: Thành Phố Công Nghệ', 'subtitle': 'Biến Cố Hack & Trang Bị Exotech',
        'desc': 'Hệ thống Biến Cố Hack (Shop 2★, Shop May Mắn, Trứng Hack, Lõi Hack) cùng 6 đồ Exotech!',
        'mechanic': 'hacks', 'mech_desc': 'Biến Cố Hack biến đổi Shop/Lõi/Trứng + 6 Trang bị Exotech + 3 vòng Lõi.',
        'primary': '#06B6D4', 'secondary': '#0F172A', 'tileA': '#162436', 'tileB': '#101B29', 'border': '#0891B2',
        'origins': [
            ('exotech', 'Exotech', '#06B6D4', 'balanced'), ('street_demon', 'Ác Quỷ Đường Phố', '#EF4444', 'crit'),
            ('anima_squad', 'Siêu Thú', '#EC4899', 'as'), ('cyberboss', 'Trùm Cyber', '#A855F7', 'ap'),
            ('cypher', 'Mật Mã', '#FACC15', 'balanced'), ('divinicorp', 'Thần Doanh', '#FEF08A', 'balanced'),
            ('golden_ox', 'Kim Ngưu', '#F59E0B', 'ad'), ('syndicate', 'Băng Đảng', '#6366F1', 'tank'),
            ('nitro', 'Nitro', '#F97316', 'as'), ('boombot', 'BoomBot', '#84CC16', 'ap'),
        ],
        'classes': [
            ('bastion', 'Can Trường', '#94A3B8', 'tank'), ('bruiser', 'Đấu Sĩ', '#22C55E', 'tank'),
            ('vanguard', 'Tiên Phong', '#64748B', 'tank'), ('techie', 'Chuyên Viên', '#38BDF8', 'ap'),
            ('strategist', 'Quân Sư', '#FACC15', 'ap'), ('marksman', 'Xạ Thủ', '#EF4444', 'ad'),
            ('rapidfire', 'Liên Xạ', '#F97316', 'as'), ('slayer', 'Đồ Tể', '#DC2626', 'crit'),
            ('executioner', 'Đao Phủ', '#EC4899', 'crit'), ('dynamo', 'Năng Động', '#22D3EE', 'ap'),
        ],
        'roster': [
            ('Alistar',1),('DrMundo',1),('Jax',1),('Kindred',1),('KogMaw',1),('Morgana',1),('Nidalee',1),('Poppy',1),('Seraphine',1),('Shaco',1),('Sylas',1),('Vi',1),('Zyra',1),
            ('Darius',2),('Ekko',2),('Graves',2),('Illaoi',2),('Jhin',2),('LeBlanc',2),('Naafiri',2),('Rhaast',2),('Shyvana',2),('Skarner',2),('TwistedFate',2),('Vayne',2),('Veigar',2),
            ('Braum',3),('Draven',3),('Elise',3),('Fiddlesticks',3),('Galio',3),('Gragas',3),('Jarvan',3),('Jinx',3),('Mordekaiser',3),('Rengar',3),('Senna',3),('Varus',3),('Yuumi',3),
            ('Annie',4),('Aphelios',4),('Brand',4),('Chogath',4),('Leona',4),('MissFortune',4),('Neeko',4),('Sejuani',4),('Vex',4),('Xayah',4),('Zed',4),('Zeri',4),('Ziggs',4),
            ('Aurora',5),('Garen',5),('Kobuko',5),('Renekton',5),('Samira',5),('Urgot',5),('Viego',5),('Zac',5),
        ],
    },
    {
        'id': 'set_15_coliseum', 'num': 15, 'prefix': 's15',
        'name': 'Mùa 15: Đấu Trường K.O.', 'subtitle': 'Thức Tỉnh Anime (Power Snax / Power Ups)',
        'desc': 'Sử dụng Bánh Power Snax để Thức Tỉnh tuyệt kỹ Anime cho bất kỳ tướng nào — tháo chuyển tự do!',
        'mechanic': 'powerUps', 'mech_desc': 'Power Snax mở kho 24 Tuyệt Kỹ Thức Tỉnh (gắn/tháo chuyển tự do) + 3 vòng Lõi.',
        'primary': '#F97316', 'secondary': '#450A0A', 'tileA': '#2E1B1A', 'tileB': '#241414', 'border': '#EA580C',
        'origins': [
            ('soul_fighter', 'Tinh Võ Sư', '#EF4444', 'ad'), ('star_guardian', 'Vệ Binh Tinh Tú', '#EC4899', 'ap'),
            ('crystal_gambit', 'Pha Lê', '#C084FC', 'balanced'), ('mighty_mech', 'Đại Giáp', '#F59E0B', 'tank'),
            ('battle_academia', 'Học Viện Chiến Binh', '#38BDF8', 'balanced'), ('supreme_cells', 'Tối Thượng', '#22D3EE', 'crit'),
            ('the_crew', 'Biệt Đội', '#FACC15', 'as'), ('mentor', 'Sư Phụ', '#10B981', 'heal'),
            ('wraith', 'Hồn Ma', '#6366F1', 'crit'), ('luchador', 'Đô Vật', '#F97316', 'tank'),
        ],
        'classes': [
            ('bastion', 'Can Trường', '#94A3B8', 'tank'), ('protector', 'Hộ Vệ', '#22C55E', 'tank'),
            ('heavyweight', 'Hạng Nặng', '#64748B', 'tank'), ('juggernaut', 'Dũng Sĩ', '#D97706', 'tank'),
            ('sorcerer', 'Pháp Sư', '#A855F7', 'ap'), ('prodigy', 'Thần Đồng', '#38BDF8', 'ap'),
            ('sniper', 'Xạ Thủ', '#EF4444', 'ad'), ('duelist', 'Song Đấu', '#FACC15', 'as'),
            ('executioner', 'Đao Phủ', '#EC4899', 'crit'), ('edgelord', 'Thích Khách', '#9333EA', 'ad'),
            ('strategist', 'Quân Sư', '#14B8A6', 'ap'),
        ],
        'roster': [
            ('Aatrox',1),('Ezreal',1),('Garen',1),('Gnar',1),('Kalista',1),('Kayle',1),('Kennen',1),('Lucian',1),('Malphite',1),('Naafiri',1),('Rell',1),('Sivir',1),('Syndra',1),('Zac',1),
            ('DrMundo',2),('Gangplank',2),('Janna',2),('Jhin',2),('KaiSa',2),('Katarina',2),('Kobuko',2),('Lux',2),('Rakan',2),('Shen',2),('Vi',2),('Xayah',2),('XinZhao',2),
            ('Ahri',3),('Caitlyn',3),('Darius',3),('Jayce',3),('KogMaw',3),('Malzahar',3),('Neeko',3),('Rammus',3),('Senna',3),('Smolder',3),('Swain',3),('Udyr',3),('Viego',3),('Yasuo',3),('Ziggs',3),
            ('Akali',4),('Ashe',4),('Jinx',4),('Karma',4),('KSante',4),('Leona',4),('Poppy',4),('Ryze',4),('Samira',4),('Sett',4),('Volibear',4),('Yuumi',4),('Jarvan',4),
            ('Braum',5),('Gwen',5),('LeeSin',5),('Seraphine',5),('TwistedFate',5),('Varus',5),('Yone',5),('Zyra',5),
        ],
    },
    {
        'id': 'set_16_lore', 'num': 16, 'prefix': 's16',
        'name': 'Mùa 16: Truyền Thuyết & Huyền Sử', 'subtitle': 'Cơ chế Mở Khóa Tướng (Unlockables)',
        'desc': 'Bộ tướng đồ sộ với 16 Tướng Huyền Thoại cần hoàn thành nhiệm vụ mini để Mở Khóa ngay trong trận!',
        'mechanic': 'unlockables', 'mech_desc': 'Hoàn thành điều kiện mini để Mở Khóa tướng mới (đảm bảo xuất hiện ở shop kế tiếp!).',
        'primary': '#A855F7', 'secondary': '#17153B', 'tileA': '#1F1B3A', 'tileB': '#17142E', 'border': '#7C3AED',
        'origins': [
            ('demacia', 'Demacia', '#FEF08A', 'tank'), ('noxus', 'Noxus', '#EF4444', 'ad'),
            ('ionia', 'Ionia', '#F472B6', 'as'), ('bilgewater', 'Bilgewater', '#F97316', 'balanced'),
            ('shurima', 'Shurima', '#FACC15', 'heal'), ('freljord', 'Freljord', '#38BDF8', 'tank'),
            ('piltover', 'Piltover', '#06B6D4', 'ap'), ('zaun', 'Zaun', '#84CC16', 'as'),
            ('targon', 'Targon', '#60A5FA', 'heal'), ('shadow_isles', 'Đảo Bóng Đêm', '#14B8A6', 'crit'),
            ('void', 'Hư Không', '#9333EA', 'ap'),
        ],
        'classes': [
            ('defender', 'Vệ Quân', '#94A3B8', 'tank'), ('bruiser', 'Đấu Sĩ', '#22C55E', 'tank'),
            ('warden', 'Cảnh Vệ', '#64748B', 'tank'), ('arcanist', 'Pháp Sư', '#A855F7', 'ap'),
            ('invoker', 'Hiệu Triệu', '#38BDF8', 'ap'), ('longshot', 'Xạ Thủ', '#EF4444', 'ad'),
            ('gunslinger', 'Pháo Thủ', '#F97316', 'ad'), ('quickstriker', 'Cực Tốc', '#FACC15', 'as'),
            ('slayer', 'Đồ Tể', '#DC2626', 'crit'), ('vanquisher', 'Chinh Phạt', '#EC4899', 'crit'),
        ],
        'roster': [
            ('Anivia',1),('Blitzcrank',1),('Briar',1),('Caitlyn',1),('Illaoi',1),('Jarvan',1),('Jhin',1),('KogMaw',1),('Lulu',1),('Qiyana',1),('Rumble',1),('Shen',1),('Sona',1),('Viego',1),
            ('Aphelios',2),('Ashe',2),('ChoGath',2),('Ekko',2),('Neeko',2),('Poppy',2),('RekSai',2),('Sion',2),('Teemo',2),('Tristana',2),('TwistedFate',2),('Vi',2),('XinZhao',2),('Yasuo',2),
            ('Ahri',3),('Darius',3),('DrMundo',3),('Draven',3),('Gangplank',3),('Gwen',3),('Jinx',3),('LeBlanc',3),('Leona',3),('Malzahar',3),('Milio',3),('Nautilus',3),('Sejuani',3),('Vayne',3),
            ('Ambessa',4),('BelVeth',4),('Braum',4),('Fizz',4),('Garen',4),('KaiSa',4),('Kalista',4),('Lissandra',4),('Lux',4),('MissFortune',4),('Nasus',4),('Renekton',4),('Swain',4),('Taric',4),
            # 16 Unlockable Legends!
            ('Orianna',2,('items',2,'Trang bị 2 món đồ bất kỳ')),
            ('Graves',2,('goldSpent',18,'Chi tiêu 18 Vàng')),
            ('Bard',2,('rerolls',4,'Đổi cửa hàng 4 lần')),
            ('Kobuko',3,('level',5,'Đạt Cấp 5')),
            ('Yorick',3,('traits',3,'Kích hoạt 3 Tộc/Hệ')),
            ('Warwick',3,('items',3,'Trang bị 3 món đồ')),
            ('Skarner',4,('level',6,'Đạt Cấp 6')),
            ('Singed',4,('stage',3,'Đến Stage 3')),
            ('Nidalee',4,('traits',4,'Kích hoạt 4 Tộc/Hệ')),
            ('Diana',4,('rerolls',8,'Đổi cửa hàng 8 lần')),
            ('Yone',4,('goldSpent',45,'Chi tiêu 45 Vàng')),
            ('Thresh',5,('level',7,'Đạt Cấp 7')),
            ('Azir',5,('stage',4,'Đến Stage 4')),
            ('Zilean',5,('traits',5,'Kích hoạt 5 Tộc/Hệ')),
            ('Volibear',5,('items',6,'Trang bị 6 món đồ')),
            ('AurelionSol',5,('level',8,'Đạt Cấp 8')),
        ],
    },
    {
        'id': 'set_17_spacegods', 'num': 17, 'prefix': 's17',
        'name': 'Mùa 17: Thần Không Gian', 'subtitle': 'Cõi Chư Thần (thay thế Vòng Đi Chợ!)',
        'desc': '9 Vị Thần Không Gian (Ahri, ASol, Ekko, Evelynn, Kayle, Soraka, Thresh, Varus, Yasuo) ban lễ vật & Thần Ân 4-7!',
        'mechanic': 'spaceGods', 'mech_desc': '2/9 Thần Không Gian thay Vòng Đi Chợ! Bỏ phiếu lễ vật để nhận Thần Ân tối thượng ở 4-4/4-7.',
        'primary': '#60A5FA', 'secondary': '#0C1445', 'tileA': '#161F45', 'tileB': '#101634', 'border': '#3B82F6',
        'origins': [
            ('space_groove', 'Nhịp Điệu Vũ Trụ', '#EC4899', 'as'), ('astral', 'Tinh Tú Cổ', '#38BDF8', 'ap'),
            ('mecha_galaxy', 'Thiên Giáp', '#F59E0B', 'tank'), ('fateweaver', 'Dệt Mệnh', '#C084FC', 'balanced'),
            ('stargazer', 'Chiêm Tinh', '#FACC15', 'ap'), ('void_born', 'Hư Không Cổ', '#9333EA', 'crit'),
            ('nova', 'Siêu Tân Tinh', '#EF4444', 'ad'), ('celestial_guard', 'Thiên Vệ', '#22C55E', 'tank'),
            ('time_rift', 'Khe Thời Gian', '#22D3EE', 'as'), ('solar', 'Thái Dương', '#FDE047', 'heal'),
        ],
        'classes': [
            ('vanguard', 'Tiên Phong', '#94A3B8', 'tank'), ('bastion', 'Can Trường', '#64748B', 'tank'),
            ('brawler', 'Đấu Sĩ', '#22C55E', 'tank'), ('oracle', 'Tiên Tri', '#38BDF8', 'ap'),
            ('arcanist', 'Pháp Sư', '#A855F7', 'ap'), ('marksman', 'Xạ Thủ', '#EF4444', 'ad'),
            ('sniper', 'Thiện Xạ', '#F97316', 'crit'), ('reaper', 'Tử Thần', '#DC2626', 'crit'),
            ('duelist', 'Song Đấu', '#FACC15', 'as'), ('conduit', 'Dẫn Năng', '#5EEAD4', 'heal'),
        ],
        'roster': [
            ('Aatrox',1),('Briar',1),('Caitlyn',1),('ChoGath',1),('Ezreal',1),('Leona',1),('Lissandra',1),('Nasus',1),('Poppy',1),('RekSai',1),('Talon',1),('Teemo',1),('TwistedFate',1),('Veigar',1),
            ('Akali',2),('BelVeth',2),('Gragas',2),('Gwen',2),('Jax',2),('Jinx',2),('Meepsie',2),('Milio',2),('Mordekaiser',2),('Pantheon',2),('Pyke',2),('Zoe',2),
            ('Aurora',3),('Diana',3),('Fizz',3),('Illaoi',3),('KaiSa',3),('Lulu',3),('Maokai',3),('MissFortune',3),('Ornn',3),('Rhaast',3),('Samira',3),('Urgot',3),('Viktor',3),
            ('Corki',4),('Karma',4),('Kindred',4),('LeBlanc',4),('MasterYi',4),('Nami',4),('Nunu',4),('Rammus',4),('Riven',4),('TahmKench',4),('Xayah',4),('Zac',4),
            ('Bard',5),('Blitzcrank',5),('Fiora',5),('Graves',5),('Jhin',5),('Morgana',5),('Shen',5),('Sona',5),('Vex',5),('Zed',5),
        ],
    },
    {
        'id': 'set_18_wilds', 'num': 18, 'prefix': 's18',
        'name': 'Mùa 18: Rừng Già Huyền Bí', 'subtitle': 'Tinh Linh Rừng (Wisps) & Tộc Ẩn',
        'desc': 'Bước vào khu rừng cổ đại với 24 Tinh Linh Rừng (Wisps) mua 1 lần/vòng trong Shop & Tộc Ẩn!',
        'mechanic': 'wisps', 'mech_desc': '24 Tinh Linh Rừng (Chiến Đấu/Kinh Tế/Biến Hóa) trong Shop + Chảo Vàng + 3 vòng Lõi.',
        'primary': '#22C55E', 'secondary': '#052E16', 'tileA': '#152E20', 'tileB': '#102419', 'border': '#16A34A',
        'origins': [
            ('elderwood', 'Thần Rừng Cổ', '#22C55E', 'tank'), ('fae', 'Tiên Linh', '#F472B6', 'ap'),
            ('coven', 'Tiên Hắc Ám', '#A855F7', 'ap'), ('blackthorn', 'Gai Đen', '#6366F1', 'crit'),
            ('inferno', 'Rừng Lửa', '#EF4444', 'ad'), ('bloom', 'Hoa Dại', '#EC4899', 'heal'),
            ('mossbound', 'Rêu Phong', '#10B981', 'tank'), ('sprykin', 'Tinh Quái', '#FACC15', 'as'),
            ('wildheart', 'Hoang Dã', '#F97316', 'ad'), ('moonlit', 'Ánh Trăng', '#38BDF8', 'ap'),
        ],
        'classes': [
            ('warden', 'Hộ Vệ', '#94A3B8', 'tank'), ('brawler', 'Đấu Sĩ', '#22C55E', 'tank'),
            ('guardian', 'Vệ Thần', '#64748B', 'tank'), ('hunter', 'Thợ Săn', '#EF4444', 'ad'),
            ('ranger', 'Cung Thủ', '#F97316', 'as'), ('summoner', 'Triệu Hồi', '#10B981', 'ap'),
            ('mystic', 'Bí Ẩn', '#5EEAD4', 'heal'), ('druid', 'Tự Nhiên', '#84CC16', 'heal'),
            ('skirmisher', 'Chiến Binh', '#FACC15', 'ad'), ('mage', 'Pháp Sư', '#C084FC', 'ap'),
        ],
        'roster': [
            ('Amumu',1),('Gnar',1),('Ivern',1),('Kennen',1),('KogMaw',1),('Lillia',1),('Maokai',1),('Neeko',1),('Nidalee',1),('Poppy',1),('Teemo',1),('Warwick',1),('Zyra',1),
            ('Ahri',2),('Braum',2),('Elise',2),('Kindred',2),('LeBlanc',2),('Nami',2),('Rakan',2),('RekSai',2),('Soraka',2),('Swain',2),('Tristana',2),('Xayah',2),('Yuumi',2),
            ('Ashe',3),('Bard',3),('Cassiopeia',3),('Evelynn',3),('Hecarim',3),('Karma',3),('Lulu',3),('Malphite',3),('Morgana',3),('Nunu',3),('Ornn',3),('Sivir',3),('Veigar',3),
            ('Aatrox',4),('Annie',4),('Diana',4),('Fiddlesticks',4),('Gragas',4),('Jax',4),('Jhin',4),('Kayle',4),('Rengar',4),('Sejuani',4),('Syndra',4),('Volibear',4),
            ('Azir',5),('Hwei',5),('Janna',5),('Milio',5),('Norra',5),('Taric',5),('Thresh',5),('Udyr',5),('Wukong',5),
        ],
    },
    {
        'id': 'set_19_prismatic', 'num': 19, 'prefix': 's19',
        'name': 'Mùa 19: Prismatic Tour', 'subtitle': 'Mở Khóa 2.0 • Tướng 7g • Collab • Nhiệm Vụ KC',
        'desc': 'Siêu lễ hội âm nhạc 2026: K/DA, HEARTSTEEL, Pentakill, True Damage, Ionic Spark, Mở Khóa tướng 7 Vàng & Tộc Collab động!',
        'mechanic': 'prismaticTour', 'mech_desc': 'Mở Khóa tướng 7g (Baron Nashor, Sona, Smeech, Rakan) + Tộc Collab động + 5 Lõi Nhiệm Vụ KC!',
        'primary': '#E879F9', 'secondary': '#1E1B4B', 'tileA': '#26183D', 'tileB': '#1C1230', 'border': '#C084FC',
        'origins': [
            ('kda', 'K/DA', '#F472B6', 'ap'), ('heartsteel', 'HEARTSTEEL', '#EF4444', 'balanced'),
            ('pentakill', 'Pentakill', '#DC2626', 'ad'), ('true_damage', 'True Damage', '#38BDF8', 'crit'),
            ('ionic_spark', 'Ionic Spark', '#FACC15', 'ap'), ('jazz', 'Jazz', '#F59E0B', 'balanced'),
            ('hyperpop', 'Hyperpop', '#EC4899', 'as'), ('beach_pop', 'Beach Pop', '#22D3EE', 'heal'),
            ('rock', 'Rock', '#94A3B8', 'tank'), ('classical', 'Classical', '#FEF08A', 'ap'),
            ('collab', 'Collab', '#C084FC', 'balanced'),
        ],
        'classes': [
            ('juggernaut', 'Dũng Sĩ', '#22C55E', 'tank'), ('bodyguard', 'Vệ Sĩ', '#64748B', 'tank'),
            ('slayer', 'Đồ Tể', '#EF4444', 'crit'), ('swiftstriker', 'Thần Tốc', '#FACC15', 'as'),
            ('trickshot', 'Xạ Thuật', '#F97316', 'ad'), ('caster', 'Pháp Sư', '#A855F7', 'ap'),
            ('prodigy', 'Thần Đồng', '#38BDF8', 'ap'), ('renegade', 'Nổi Loạn', '#EC4899', 'crit'),
            ('marksman', 'Xạ Thủ', '#DC2626', 'ad'), ('manager', 'Quản Lý', '#10B981', 'heal'),
        ],
        'roster': [
            ('Elise',1),('Gnar',1),('Katarina',1),('Kayn',1),('Kennen',1),('Lillia',1),('Neeko',1),('Olaf',1),('Sett',1),('Taric',1),('Varus',1),('Ziggs',1),('Zoe',1),
            ('Annie',2),('Camille',2),('Ezreal',2),('Gragas',2),('Illaoi',2),('Jax',2),('Karthus',2),('Lucian',2),('Lux',2),('Nasus',2),('Qiyana',2),('RenataGlasc',2),('Renekton',2),
            ('Amumu',3),('Bard',3),('Braum',3),('Briar',3),('Draven',3),('Ekko',3),('Galio',3),('KaiSa',3),('KSante',3),('Malzahar',3),('Senna',3),('Swain',3),('Syndra',3),('Viego',3),
            ('Ahri',4),('Aurora',4),('Garen',4),('Graves',4),('Jhin',4),('Leona',4),('Mel',4),('Shyvana',4),('Xayah',4),('Yorick',4),('Yuumi',4),
            ('Akali',5),('DrMundo',5),('MissFortune',5),('Nidalee',5),('Nunu',5),('Rell',5),('TwistedFate',5),('Vi',5),('Zeri',5),
            # 16 Unlockable Prismatic Tour Artists including 4 x 7-cost headliners!
            ('Kobuko',1,('items',1,'Gắn 1 trang bị cho tướng')),
            ('Ashe',2,('items',2,'Gắn 2 trang bị cho tướng')),
            ('Lulu',2,('rerolls',3,'Đổi cửa hàng 3 lần')),
            ('Samira',2,('goldSpent',14,'Chi tiêu 14 Vàng')),
            ('Seraphine',2,('rerolls',4,'Đổi cửa hàng 4 lần')),
            ('Tristana',2,('level',4,'Đạt Cấp 4')),
            ('Evelynn',3,('traits',3,'Kích hoạt 3 Tộc/Hệ')),
            ('Alistar',4,('level',6,'Đạt Cấp 6')),
            ('Jinx',4,('items',4,'Trang bị 4 món đồ')),
            ('Kayle',4,('traits',4,'Kích hoạt 4 Tộc/Hệ')),
            ('Thresh',4,('stage',3,'Đến Stage 3')),
            ('Vayne',4,('rerolls',8,'Đổi cửa hàng 8 lần')),
            ('Wukong',4,('goldSpent',40,'Chi tiêu 40 Vàng')),
            ('Yasuo',4,('level',7,'Đạt Cấp 7')),
            ('Zac',4,('items',5,'Trang bị 5 món đồ')),
            ('Aphelios',5,('level',8,'Đạt Cấp 8')),
            ('Gwen',5,('traits',5,'Kích hoạt 5 Tộc/Hệ')),
            ('Janna',5,('stage',4,'Đến Stage 4')),
            ('LeeSin',5,('goldSpent',60,'Chi tiêu 60 Vàng')),
            ('Mordekaiser',5,('items',7,'Trang bị 7 món đồ')),
            ('Pyke',5,('rerolls',12,'Đổi cửa hàng 12 lần')),
            ('Taliyah',5,('level',8,'Đạt Cấp 8')),
            ('Teemo',5,('stage',4,'Đến Stage 4')),
            ('Vladimir',5,('traits',6,'Kích hoạt 6 Tộc/Hệ')),
            ('BaronNashor',7,('level',9,'Mở khóa Boss 7g: Đạt Cấp 9')),
            ('Sona',7,('traits',6,'Mở khóa 7g: Kích hoạt 6 Tộc/Hệ')),
            ('Smeech',7,('rerolls',16,'Mở khóa 7g: Đổi shop 16 lần')),
            ('Rakan',7,('goldSpent',85,'Mở khóa 7g: Chi tiêu 85 Vàng')),
        ],
    },
]

def hex_to_rgb(h):
    h = h.lstrip('#')
    return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

def render_arena(path, primary_hex, secondary_hex, border_hex, seed):
    rng = random.Random(seed)
    w, h = 160, 90  # low-res 16-bit base, scaled x4 nearest -> 640x360!
    img = Image.new('RGB', (w, h))
    dr = ImageDraw.Draw(img)
    p = hex_to_rgb(primary_hex)
    s = hex_to_rgb(secondary_hex)
    b = hex_to_rgb(border_hex)
    for y in range(h):
        t = y / (h - 1)
        r = int(s[0] * (1 - t * 0.65) + p[0] * t * 0.28)
        g = int(s[1] * (1 - t * 0.65) + p[1] * t * 0.28)
        bl = int(s[2] * (1 - t * 0.65) + p[2] * t * 0.28)
        dr.line([(0, y), (w, y)], fill=(max(0,min(255,r)), max(0,min(255,g)), max(0,min(255,bl))))
    # Perspective pixel horizon & decorative pillars
    dr.rectangle([0, 24, w, 25], fill=b)
    for i in range(10):
        px = i * 18 + rng.randint(-2, 2)
        ph = rng.randint(10, 26)
        dr.rectangle([px, 24 - ph, px + 6, 24], fill=tuple(max(0, c - 25) for c in b))
        dr.rectangle([px + 2, 24 - ph + 3, px + 3, 24 - ph + 5], fill=p)
    # Atmospheric floating pixel sparkles/runes
    for _ in range(38):
        x = rng.randint(2, w - 3)
        y = rng.randint(2, h - 3)
        col = p if rng.random() < 0.6 else (255, 255, 240)
        dr.point((x, y), fill=col)
        if rng.random() < 0.28:
            dr.rectangle([x, y, x + 1, y + 1], fill=col)
    # Subtle glowing center arena oval
    dr.ellipse([26, 30, w - 26, h - 8], outline=p, width=1)
    dr.ellipse([36, 36, w - 36, h - 14], outline=b, width=1)
    img.resize((640, 360), Image.NEAREST).save(path)

def main():
    manifest = json.loads(MANIFEST_PATH.read_text(encoding='utf-8'))
    # Index existing portraits & chibis by normalized LoL champion name (reuse existing art!)
    art_by_name = {}
    for p in sorted(SETS_DIR.glob('set_*.json')):
        if p.name.startswith(('set_01_', 'set_04_', 'set_06_', 'set_07_', 'set_10_')):
            data = json.loads(p.read_text(encoding='utf-8'))
            for ch in data['champions']:
                cid = ch['id']
                if cid in manifest:
                    key = norm(ch['name'])
                    art_by_name.setdefault(key, manifest[cid])

    total_new_champs = 0
    for spec in SEASONS:
        rng = random.Random(spec['num'] * 1337)
        traits = []
        comps = ['sword', 'bow', 'rod', 'tear', 'vest', 'cloak', 'belt', 'glove']
        for i, (tid, tname, tcol, bkind) in enumerate(spec['origins']):
            traits.append(make_trait(
                tid, tname, f'Tộc {tname} đặc trưng của {spec["name"]}.', tcol,
                is_origin=True, counts=(2, 4, 6), bonus_kind=bkind,
                em_comp=comps[i % len(comps)], mech_key=tid, team_wide=(i == 0),
            ))
        for i, (tid, tname, tcol, bkind) in enumerate(spec['classes']):
            traits.append(make_trait(
                tid, tname, f'Hệ {tname} đặc trưng của {spec["name"]}.', tcol,
                is_origin=False, counts=(2, 4, 6), bonus_kind=bkind,
                em_comp=comps[(i + 3) % len(comps)], mech_key=tid, team_wide=False,
            ))

        origin_ids = [o[0] for o in spec['origins']]
        class_ids = [c[0] for c in spec['classes']]
        champions = []
        for idx, entry in enumerate(spec['roster']):
            if len(entry) == 3:
                cname, cost, unlock = entry
            else:
                cname, cost = entry
                unlock = None
            oid = origin_ids[idx % len(origin_ids)]
            cid_t = class_ids[(idx * 3 + cost) % len(class_ids)]
            # Special S19 Collab tag not hardcoded; dynamic per match in GameController!
            ch = make_champ(
                spec['prefix'], cname, cost, [oid, cid_t], rng,
                primary=spec['primary'], accent='#FACC15', unlock=unlock,
            )
            champions.append(ch)

            # Reuse existing LoL portrait/chibi whenever available!
            nk = norm(cname)
            if nk in art_by_name:
                manifest[ch['id']] = dict(art_by_name[nk])
            else:
                p_path, c_path = ARCHETYPE_ART.get(ch['spriteArchetype'], ARCHETYPE_ART['knight'])
                manifest[ch['id']] = {'portrait': p_path, 'chibi': c_path}

        # Deduplicate champion IDs if any
        seen = set()
        dedup = []
        for ch in champions:
            if ch['id'] not in seen:
                seen.add(ch['id'])
                dedup.append(ch)

        set_json = {
            'id': spec['id'],
            'seasonNumber': spec['num'],
            'name': spec['name'],
            'subtitle': spec['subtitle'],
            'description': spec['desc'],
            'mechanic': spec['mechanic'],
            'mechanicDescription': spec['mech_desc'],
            'themePrimary': spec['primary'],
            'themeSecondary': spec['secondary'],
            'boardTileA': spec['tileA'],
            'boardTileB': spec['tileB'],
            'boardBorder': spec['border'],
            'traits': traits,
            'champions': dedup,
        }
        out_path = SETS_DIR / f"{spec['id']}.json"
        out_path.write_text(json.dumps(set_json, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
        render_arena(ARENAS_DIR / f"{spec['id']}.png", spec['primary'], spec['secondary'], spec['border'], spec['num'] * 99)
        total_new_champs += len(dedup)
        print(f"Generated {spec['id']}: {len(traits)} traits, {len(dedup)} champs ({sum(1 for c in dedup if c.get('isUnlockable'))} unlockable)")

    MANIFEST_PATH.write_text(json.dumps(manifest, indent=2, ensure_ascii=False) + '\n', encoding='utf-8')
    print(f"Done! Total new champions: {total_new_champs}; Total manifest entries: {len(manifest)}")

if __name__ == '__main__':
    main()
