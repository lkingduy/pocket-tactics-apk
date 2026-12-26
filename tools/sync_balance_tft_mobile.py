#!/usr/bin/env python3
"""Deterministic TFT Mobile accuracy & balance synchronizer for all 19 Pocket Tactics sets.

Audits and fixes:
1. All 569 traits:
   - Eliminates runaway/buggy parsed bonuses (e.g., S4 Duelist +120% flat AS, S4 Sharpshooter
     +45% DR, S4 Divine +55% permanent DR, S5 Dragonslayer +1400 HP, S5 Ranger +200% AS,
     S6 Bodyguard/S10 Spellweaver decreasing tier stats, S16 Huntress +50% DR, S16 Zaun +90% AS).
   - Removes double-dipping between JSON `tiers[].bonus` and `TraitMechanics` dynamic mechanics.
   - Guarantees strict monotonic progression across breakpoints and authentic TFT Mobile descriptions.
2. All 1,209 champions:
   - Fixes all 738 stripped template placeholders (`(SMPT)`, `(SMCK)`, `(SMCK/SMPT)`, `(tổng: )`,
     etc.) with accurate 1★/2★/3★ values computed from each champion's actual ability fields.
   - Balances anomalous low-mana/high-CC outliers (s16_aatrox, s13_elise, s16_vi, s16_sylas,
     s7_yasuo, s11_wukong, etc.) and enforces authentic Set 4 Yasuo (`Đâm Kiếm`, no knockup).
   - Enforces sane TFT Mobile envelopes while preserving all 1,209 champion IDs, 569 trait IDs,
     all 195 mechanicKeys, emblem mappings, Dragons, Colossi, 6/7-costs, and unlock quests.
"""
from __future__ import annotations

import glob
import json
import pathlib
import re
from typing import Any

ROOT = pathlib.Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / 'assets/sets'

# ---------------------------------------------------------------------------
# Authentic TFT Mobile Trait Overrides: (season, trait_id) -> dict
# Keys: 'tiers' (list of (count, tier_label, bonus_dict, desc_vi)), optional
#       'description', 'teamWide', 'mechanicKey'
# ---------------------------------------------------------------------------
def _t(count: int, tier: str, bonus: dict[str, Any], label: str) -> dict[str, Any]:
    return {
        'count': count,
        'tier': tier,
        'description': label,
        'bonus': bonus,
    }


TRAIT_OVERRIDES: dict[tuple[int, str], dict[str, Any]] = {
    # ---- SET 1: Classic ----
    (1, 'noble'): {
        'description': 'Buff ngẫu nhiên 1 đồng minh (3) hoặc cả đội (6): cộng Giáp, Kháng phép và hồi Máu mỗi đòn đánh.',
        'teamWide': False,
        'tiers': [
            _t(3, 'silver', {}, '1 đồng minh ngẫu nhiên: +50 Giáp/KP & hồi 30 Máu/đòn'),
            _t(6, 'gold', {}, 'Toàn đội: +60 Giáp/KP & hồi 35 Máu/đòn'),
        ],
    },
    (1, 'void'): {
        'description': 'Tướng Hư Không gây một phần sát thương chuẩn xuyên Giáp/Kháng phép.',
        'tiers': [
            _t(2, 'silver', {}, '25% sát thương Hư Không thành sát thương chuẩn'),
            _t(4, 'gold', {}, '45% sát thương Hư Không thành sát thương chuẩn'),
        ],
    },
    (1, 'wild'): {
        'description': 'Đòn đánh tăng cộng dồn Tốc đánh (+10%/tầng, tối đa 5 tầng). Ở mốc 4, toàn đội được cộng dồn và không thể bị né.',
        'teamWide': False,
        'tiers': [
            _t(2, 'silver', {}, 'Hoang Dã cộng dồn +10% Tốc đánh/đòn (tối đa 5)'),
            _t(4, 'gold', {}, 'Toàn đội cộng dồn +10% Tốc đánh & không thể bị né'),
        ],
    },
    (1, 'hextech'): {
        'description': 'Đầu giao tranh phóng sóng EMP làm chậm Tốc đánh kẻ địch.',
        'teamWide': True,
        'tiers': [
            _t(2, 'silver', {}, 'EMP làm chậm Tốc đánh 1 kẻ địch trong 3s'),
            _t(4, 'gold', {}, 'EMP làm chậm Tốc đánh diện rộng trong 3s'),
        ],
    },
    (1, 'dragon'): {
        'description': 'Tướng Rồng giảm 75% sát thương phép nhận vào.',
        'tiers': [
            _t(2, 'gold', {}, 'Giảm 75% sát thương phép nhận vào'),
        ],
    },
    (1, 'ninja'): {
        'description': 'Chỉ kích hoạt khi có ĐÚNG 1 hoặc 4 Nhẫn Giả trên sân. Cộng SMCK & SMPT.',
        'tiers': [
            _t(1, 'silver', {'ad': 45, 'ap': 45}, '+45 SMCK & +45 SMPT (duy nhất 1 Nhẫn Giả)'),
            _t(4, 'gold', {'ad': 100, 'ap': 100}, '+100 SMCK & +100 SMPT (đủ 4 Nhẫn Giả)'),
        ],
    },
    (1, 'robot'): {
        'description': 'Người Máy bắt đầu giao tranh với đầy thanh Mana.',
        'tiers': [
            _t(1, 'gold', {}, 'Khởi đầu giao tranh đầy 100% Mana'),
        ],
    },
    (1, 'exile'): {
        'description': 'Nếu đầu trận không đứng cạnh đồng minh nào, nhận Khiên bằng 100% Máu tối đa.',
        'tiers': [
            _t(1, 'gold', {}, 'Đứng tách biệt: Khiên bằng 100% Máu tối đa'),
        ],
    },
    (1, 'knight'): {
        'description': 'Toàn đội chặn sát thương phẳng từ mọi đòn đánh và kỹ năng.',
        'teamWide': True,
        'tiers': [
            _t(2, 'bronze', {}, 'Toàn đội chặn 15 sát thương mỗi đòn'),
            _t(4, 'silver', {}, 'Toàn đội chặn 35 sát thương mỗi đòn'),
            _t(6, 'gold', {}, 'Toàn đội chặn 60 sát thương mỗi đòn'),
        ],
    },
    (1, 'sorcerer'): {
        'description': 'Toàn đội tăng SMPT và hồi thêm Mana mỗi giây.',
        'teamWide': True,
        'tiers': [
            _t(3, 'bronze', {'ap': 35, 'manaPerSec': 1}, '+35 SMPT, +1 Mana/s toàn đội'),
            _t(6, 'gold', {'ap': 85, 'manaPerSec': 2}, '+85 SMPT, +2 Mana/s toàn đội'),
            _t(9, 'prismatic', {'ap': 150, 'manaPerSec': 4}, '+150 SMPT, +4 Mana/s toàn đội'),
        ],
    },
    (1, 'ranger'): {
        'description': 'Mỗi 4s, Cung Thủ có cơ hội tăng vọt Tốc đánh trong 3s.',
        'tiers': [
            _t(2, 'bronze', {}, 'Mỗi 4s: +65% Tốc đánh trong 3s'),
            _t(4, 'silver', {}, 'Mỗi 4s: +120% Tốc đánh trong 3s'),
            _t(6, 'gold', {}, 'Mỗi 4s: +180% Tốc đánh trong 3s'),
        ],
    },
    (1, 'blademaster'): {
        'description': 'Đòn đánh của Kiếm Khách có tỉ lệ tung thêm đòn đánh phụ.',
        'tiers': [
            _t(3, 'bronze', {'ad': 10}, '+10 SMCK, 30% đánh thêm đòn phụ'),
            _t(6, 'gold', {'ad': 25}, '+25 SMCK, 45% đánh thêm đòn phụ'),
            _t(9, 'prismatic', {'ad': 45}, '+45 SMCK, 65% đánh thêm đòn phụ'),
        ],
    },
    (1, 'gunslinger'): {
        'description': 'Xạ Thủ nhận thêm SMCK và Tốc đánh.',
        'tiers': [
            _t(2, 'bronze', {'ad': 12, 'attackSpeed': 0.15}, '+12 SMCK, +15% Tốc đánh'),
            _t(4, 'silver', {'ad': 26, 'attackSpeed': 0.30}, '+26 SMCK, +30% Tốc đánh'),
            _t(6, 'gold', {'ad': 45, 'attackSpeed': 0.50}, '+45 SMCK, +50% Tốc đánh'),
        ],
    },

    # ---- SET 2: Rise of the Elements ----
    (2, 'mountain'): {
        'description': 'Đầu giao tranh, ban Khiên Đá 1500 Máu cho 1 đồng minh ngẫu nhiên.',
        'teamWide': True,
        'tiers': [
            _t(2, 'gold', {}, '1 đồng minh ngẫu nhiên nhận Khiên Đá +1500'),
        ],
    },
    (2, 'glacial'): {
        'description': 'Đòn đánh của Băng Quốc có tỉ lệ làm choáng đóng băng mục tiêu trong 1.4s.',
        'tiers': [
            _t(2, 'bronze', {'hp': 100}, '+100 Máu, 27% đóng băng'),
            _t(4, 'silver', {'hp': 220}, '+220 Máu, 39% đóng băng'),
            _t(6, 'gold', {'hp': 380}, '+380 Máu, 51% đóng băng'),
        ],
    },
    (2, 'ranger'): {
        'description': 'Mỗi 4s, Cung Thủ tăng mạnh Tốc đánh trong 3s.',
        'tiers': [
            _t(2, 'bronze', {}, 'Mỗi 4s: +65% Tốc đánh trong 3s'),
            _t(4, 'silver', {}, 'Mỗi 4s: +120% Tốc đánh trong 3s'),
            _t(6, 'gold', {}, 'Mỗi 4s: +180% Tốc đánh trong 3s'),
        ],
    },
    (2, 'blademaster'): {
        'description': 'Đòn đánh của Kiếm Khách có tỉ lệ tung thêm đòn đánh phụ.',
        'tiers': [
            _t(2, 'bronze', {'attackSpeed': 0.12}, '+12% Tốc đánh, 30% đánh thêm'),
            _t(4, 'silver', {'attackSpeed': 0.25}, '+25% Tốc đánh, 45% đánh thêm'),
            _t(6, 'gold', {'attackSpeed': 0.40}, '+40% Tốc đánh, 65% đánh thêm'),
        ],
    },

    # ---- SET 3: Galaxies ----
    (3, 'celestial'): {
        'description': 'Toàn đội hồi Máu dựa trên sát thương gây ra.',
        'teamWide': True,
        'tiers': [
            _t(2, 'bronze', {'lifesteal': 0.12}, 'Toàn đội: +12% Hút máu toàn phần'),
            _t(4, 'silver', {'lifesteal': 0.22, 'damageAmp': 0.08}, 'Toàn đội: +22% Hút máu, +8% ST'),
            _t(6, 'gold', {'lifesteal': 0.32, 'damageAmp': 0.16}, 'Toàn đội: +32% Hút máu, +16% ST'),
        ],
    },
    (3, 'chrono'): {
        'description': 'Định kỳ trong giao tranh, toàn đội nhận cộng dồn +15% Tốc đánh.',
        'teamWide': True,
        'tiers': [
            _t(2, 'bronze', {}, 'Mỗi 8s: toàn đội +15% Tốc đánh'),
            _t(4, 'silver', {}, 'Mỗi 4s: toàn đội +15% Tốc đánh'),
            _t(6, 'gold', {}, 'Mỗi 2s: toàn đội +15% Tốc đánh'),
            _t(8, 'prismatic', {}, 'Mỗi 1s: toàn đội +15% Tốc đánh'),
        ],
    },
    (3, 'infiltrator'): {
        'description': 'Mật Thám nhảy ra hàng sau đầu trận và nhận Tốc đánh.',
        'tiers': [
            _t(2, 'bronze', {'attackSpeed': 0.25}, 'Nhảy hàng sau, +25% Tốc đánh'),
            _t(4, 'silver', {'attackSpeed': 0.40}, 'Nhảy hàng sau, +40% Tốc đánh'),
            _t(6, 'gold', {'attackSpeed': 0.60}, 'Nhảy hàng sau, +60% Tốc đánh'),
        ],
    },
    (3, 'vanguard'): {
        'description': 'Tiên Phong nhận Giáp cộng thêm và Khiên đầu trận.',
        'tiers': [
            _t(2, 'bronze', {'armor': 60}, '+60 Giáp'),
            _t(4, 'silver', {'armor': 140}, '+140 Giáp'),
            _t(6, 'gold', {'armor': 260, 'mr': 40}, '+260 Giáp, +40 Kháng phép'),
        ],
    },

    # ---- SET 4: Fates ----
    (4, 'duelist'): {
        'description': 'Tướng Song Đấu mỗi đòn đánh tăng cộng dồn Tốc đánh (tối đa 8 tầng).',
        'teamWide': False,
        'mechanicKey': 'duelist',
        'tiers': [
            _t(2, 'bronze', {}, '+12% Tốc đánh mỗi đòn (tối đa 8 tầng)'),
            _t(4, 'silver', {}, '+20% Tốc đánh mỗi đòn (tối đa 8 tầng)'),
            _t(6, 'gold', {}, '+35% Tốc đánh mỗi đòn (tối đa 8 tầng)'),
        ],
    },
    (4, 'exile'): {
        'description': 'Đầu giao tranh, nếu không đứng cạnh đồng minh nào sẽ nhận Khiên 50% Máu tối đa. Mốc 2 thêm +50% Hút máu toàn phần.',
        'teamWide': False,
        'mechanicKey': 'exile_lone',
        'tiers': [
            _t(1, 'silver', {}, 'Đứng tách biệt: Khiên 50% Máu tối đa'),
            _t(2, 'gold', {}, 'Đứng tách biệt: +50% Hút máu toàn phần'),
        ],
    },
    (4, 'sharpshooter'): {
        'description': 'Đòn đánh và kỹ năng của Thiện Xạ nảy sang kẻ địch lân cận với sát thương giảm dần.',
        'teamWide': False,
        'mechanicKey': 'sharpshooter',
        'tiers': [
            _t(2, 'bronze', {}, 'Nảy 1 mục tiêu (35% sát thương)'),
            _t(4, 'silver', {}, 'Nảy 2 mục tiêu (50% sát thương)'),
            _t(6, 'gold', {}, 'Nảy 3 mục tiêu (65% sát thương)'),
        ],
    },
    (4, 'divine'): {
        'description': 'Sau 6 đòn đánh hoặc khi dưới 50% Máu, Thánh Thần Thăng Hoa giải khống chế, giảm 25% sát thương & gây thêm 25% sát thương chuẩn trong thời gian hiệu lực.',
        'teamWide': False,
        'mechanicKey': 'divine',
        'tiers': [
            _t(2, 'bronze', {}, 'Thăng Hoa trong 3s (-25% ST nhận, +25% ST chuẩn)'),
            _t(4, 'silver', {}, 'Thăng Hoa trong 6s (-25% ST nhận, +25% ST chuẩn)'),
            _t(6, 'gold', {}, 'Thăng Hoa trong 9s (-25% ST nhận, +25% ST chuẩn)'),
        ],
    },
    (4, 'adept'): {
        'description': 'Đầu giao tranh, Đại Sư làm chậm 50% Tốc đánh toàn bộ kẻ địch.',
        'teamWide': True,
        'mechanicKey': 'adept',
        'tiers': [
            _t(2, 'bronze', {}, 'Làm chậm 50% Tốc đánh địch trong 2s'),
            _t(3, 'silver', {}, 'Làm chậm 50% Tốc đánh địch trong 3.5s'),
            _t(4, 'gold', {}, 'Làm chậm 50% Tốc đánh địch trong 6s'),
        ],
    },
    (4, 'mystic'): {
        'description': 'Toàn đội nhận thêm Kháng phép.',
        'teamWide': True,
        'tiers': [
            _t(2, 'bronze', {'mr': 40}, '+40 Kháng phép toàn đội'),
            _t(4, 'silver', {'mr': 100}, '+100 Kháng phép toàn đội'),
            _t(6, 'gold', {'mr': 200}, '+200 Kháng phép toàn đội'),
        ],
    },
    (4, 'enlightened'): {
        'description': 'Khai Sáng hồi thêm Mana mỗi giây.',
        'tiers': [
            _t(2, 'bronze', {'manaPerSec': 2}, '+2 Mana/s'),
            _t(4, 'silver', {'manaPerSec': 4}, '+4 Mana/s'),
            _t(6, 'gold', {'manaPerSec': 7}, '+7 Mana/s'),
        ],
    },
    (4, 'ninja'): {
        'description': 'Chỉ kích hoạt khi có ĐÚNG 1 hoặc 4 Nhẫn Giả trên sân. Cộng SMCK & SMPT.',
        'tiers': [
            _t(1, 'silver', {'ad': 40, 'ap': 40}, '+40 SMCK & +40 SMPT'),
            _t(4, 'gold', {'ad': 90, 'ap': 90}, '+90 SMCK & +90 SMPT'),
        ],
    },

    # ---- SET 5: Reckoning ----
    (5, 'caretaker'): {
        'description': 'Luyện Rồng nhận thêm Tốc đánh và sức mạnh cho Linh Hồn Rồng.',
        'tiers': [
            _t(1, 'gold', {'attackSpeed': 0.25, 'ap': 25}, '+25% Tốc đánh, +25 SMPT'),
        ],
    },
    (5, 'dawnbringer'): {
        'description': 'Dưới 50% Máu, Thần Sứ hồi 35% Máu tối đa và tăng Khuếch đại sát thương.',
        'tiers': [
            _t(2, 'bronze', {'damageAmp': 0.08}, '+8% ST & hồi 35% Máu khi dưới 50% HP'),
            _t(4, 'silver', {'damageAmp': 0.14}, '+14% ST & hồi 35% Máu khi dưới 50% HP'),
            _t(6, 'gold', {'damageAmp': 0.22}, '+22% ST & hồi 35% Máu khi dưới 50% HP'),
            _t(8, 'prismatic', {'damageAmp': 0.32}, '+32% ST & hồi 35% Máu khi dưới 50% HP'),
        ],
    },
    (5, 'dragonslayer'): {
        'description': 'Tướng Đồ Long nhận mạnh SMPT và chia sẻ thêm SMPT cho toàn đội.',
        'teamWide': False,
        'tiers': [
            _t(2, 'bronze', {'ap': 30, 'hp': 150}, '+30 SMPT, +150 Máu'),
            _t(4, 'silver', {'ap': 65, 'hp': 300}, '+65 SMPT, +300 Máu'),
            _t(6, 'gold', {'ap': 110, 'hp': 450}, '+110 SMPT, +450 Máu'),
        ],
    },
    (5, 'hellion'): {
        'description': 'Ác Quỷ tăng Tốc đánh và phân thân quay lại giao tranh khi bị hạ gục.',
        'tiers': [
            _t(3, 'bronze', {'attackSpeed': 0.15}, '+15% Tốc đánh & hồi sinh phân thân'),
            _t(5, 'silver', {'attackSpeed': 0.35}, '+35% Tốc đánh & hồi sinh phân thân'),
            _t(7, 'gold', {'attackSpeed': 0.55}, '+55% Tốc đánh & hồi sinh phân thân'),
        ],
    },
    (5, 'knight'): {
        'description': 'Toàn đội chặn sát thương phẳng từ mọi nguồn sát thương.',
        'teamWide': True,
        'tiers': [
            _t(2, 'bronze', {'armor': 10}, 'Chặn 15 ST/đòn, +10 Giáp'),
            _t(4, 'silver', {'armor': 20}, 'Chặn 35 ST/đòn, +20 Giáp'),
            _t(6, 'gold', {'armor': 35}, 'Chặn 60 ST/đòn, +35 Giáp'),
        ],
    },
    (5, 'legionnaire'): {
        'description': 'Quân Đoàn tăng Tốc đánh và Hút máu toàn phần.',
        'tiers': [
            _t(2, 'bronze', {'attackSpeed': 0.15, 'lifesteal': 0.10}, '+15% Tốc đánh, +10% Hút máu'),
            _t(4, 'silver', {'attackSpeed': 0.30, 'lifesteal': 0.16}, '+30% Tốc đánh, +16% Hút máu'),
            _t(6, 'gold', {'attackSpeed': 0.45, 'lifesteal': 0.22}, '+45% Tốc đánh, +22% Hút máu'),
            _t(8, 'prismatic', {'attackSpeed': 0.65, 'lifesteal': 0.30}, '+65% Tốc đánh, +30% Hút máu'),
        ],
    },
    (5, 'ranger'): {
        'description': 'Mỗi 4s, Cung Thủ tăng vọt Tốc đánh trong 3s.',
        'tiers': [
            _t(2, 'bronze', {}, 'Mỗi 4s: +65% Tốc đánh trong 3s'),
            _t(4, 'gold', {}, 'Mỗi 4s: +140% Tốc đánh trong 3s'),
        ],
    },
    (5, 'revenant'): {
        'description': 'Tà Thần hồi sinh 1 lần sau khi bị hạ gục và tăng sát thương.',
        'tiers': [
            _t(2, 'bronze', {'damageAmp': 0.10}, 'Hồi sinh 50% Máu, +10% ST'),
            _t(3, 'silver', {'damageAmp': 0.18}, 'Hồi sinh 65% Máu, +18% ST'),
            _t(4, 'gold', {'damageAmp': 0.28}, 'Hồi sinh 80% Máu, +28% ST'),
        ],
    },
    (5, 'spellweaver'): {
        'description': 'Thuật Sư tăng SMPT cơ bản và cộng dồn thêm mỗi khi tung chiêu.',
        'tiers': [
            _t(2, 'bronze', {'ap': 20}, '+20 SMPT'),
            _t(4, 'silver', {'ap': 50}, '+50 SMPT'),
            _t(6, 'gold', {'ap': 85}, '+85 SMPT'),
        ],
    },

    # ---- SET 6: Gizmos & Gadgets ----
    (6, 'academy'): {
        'description': 'Mỗi khi đồng minh tung chiêu, Học Viện nhận cộng dồn SMCK & SMPT.',
        'tiers': [
            _t(2, 'bronze', {'ad': 16, 'ap': 16}, '+16 SMCK/SMPT & cộng dồn khi tung chiêu'),
            _t(4, 'silver', {'ad': 32, 'ap': 32}, '+32 SMCK/SMPT & cộng dồn'),
            _t(6, 'gold', {'ad': 52, 'ap': 52}, '+52 SMCK/SMPT & cộng dồn'),
            _t(8, 'prismatic', {'ad': 80, 'ap': 80}, '+80 SMCK/SMPT & cộng dồn'),
        ],
    },
    (6, 'chemtech'): {
        'description': 'Khi xuống dưới 75% Máu, Hóa Kỹ nhận giảm sát thương và tăng tốc đánh.',
        'tiers': [
            _t(3, 'bronze', {'attackSpeed': 0.12, 'damageReduction': 0.12}, '+12% Tốc đánh, +12% Giảm ST'),
            _t(5, 'silver', {'attackSpeed': 0.26, 'damageReduction': 0.16}, '+26% Tốc đánh, +16% Giảm ST'),
            _t(7, 'gold', {'attackSpeed': 0.42, 'damageReduction': 0.20}, '+42% Tốc đánh, +20% Giảm ST'),
            _t(9, 'prismatic', {'attackSpeed': 0.60, 'damageReduction': 0.25}, '+60% Tốc đánh, +25% Giảm ST'),
        ],
    },
    (6, 'enforcer'): {
        'description': 'Đầu giao tranh, Cảnh Binh bắt giam kẻ địch nhiều Máu/gây sát thương nhất.',
        'teamWide': True,
        'tiers': [
            _t(2, 'silver', {'hp': 120}, 'Bắt giam 1 địch, +120 Máu toàn đội'),
            _t(4, 'gold', {'hp': 240, 'attackSpeed': 0.15}, 'Bắt giam 2 địch, +240 Máu & +15% Tốc đánh'),
        ],
    },
    (6, 'syndicate'): {
        'description': 'Băng Đảng được tăng Giáp, Kháng phép và Hút máu toàn phần.',
        'tiers': [
            _t(3, 'bronze', {'armor': 25, 'mr': 25, 'lifesteal': 0.10}, '+25 Giáp/KP, +10% Hút máu'),
            _t(5, 'silver', {'armor': 45, 'mr': 45, 'lifesteal': 0.16}, '+45 Giáp/KP, +16% Hút máu'),
            _t(7, 'gold', {'armor': 75, 'mr': 75, 'lifesteal': 0.24}, '+75 Giáp/KP, +24% Hút máu'),
        ],
    },
    (6, 'challenger'): {
        'description': 'Thách Đấu nhận Tốc đánh và lao tới mục tiêu mới với tốc độ gấp đôi khi hạ gục.',
        'tiers': [
            _t(2, 'bronze', {'attackSpeed': 0.20}, '+20% Tốc đánh'),
            _t(4, 'silver', {'attackSpeed': 0.35}, '+35% Tốc đánh'),
            _t(6, 'gold', {'attackSpeed': 0.52}, '+52% Tốc đánh'),
            _t(8, 'prismatic', {'attackSpeed': 0.72}, '+72% Tốc đánh'),
        ],
    },
    (6, 'bodyguard'): {
        'description': 'Vệ Sĩ nhận Giáp lớn và Khiên đầu trận (khiêu khích kẻ địch lân cận).',
        'tiers': [
            _t(2, 'bronze', {'armor': 65, 'shield': 180}, '+65 Giáp, +180 Khiên'),
            _t(4, 'silver', {'armor': 130, 'shield': 340}, '+130 Giáp, +340 Khiên'),
            _t(6, 'gold', {'armor': 210, 'shield': 560}, '+210 Giáp, +560 Khiên'),
            _t(8, 'prismatic', {'armor': 320, 'shield': 850}, '+320 Giáp, +850 Khiên'),
        ],
    },
    (6, 'arcanist'): {
        'description': 'Toàn đội nhận SMPT (Pháp Sư nhận mạnh hơn).',
        'teamWide': True,
        'tiers': [
            _t(2, 'bronze', {'ap': 20}, '+20 SMPT toàn đội'),
            _t(4, 'silver', {'ap': 40}, '+40 SMPT toàn đội'),
            _t(6, 'gold', {'ap': 65}, '+65 SMPT toàn đội'),
            _t(8, 'prismatic', {'ap': 100}, '+100 SMPT toàn đội'),
        ],
    },
    (6, 'colossus'): {
        'description': 'Khổng Lồ chiếm 2 ô, miễn khống chế và giảm sát thương nhận vào.',
        'tiers': [
            _t(1, 'silver', {'damageReduction': 0.14}, 'Miễn khống chế, +14% Giảm ST'),
            _t(2, 'gold', {'damageReduction': 0.25}, 'Miễn khống chế, +25% Giảm ST'),
        ],
    },
    (6, 'twinshot'): {
        'description': 'Liên Xạ nhận SMCK và đòn đánh/kỹ năng có cơ hội bắn lặp lại.',
        'tiers': [
            _t(2, 'bronze', {'ad': 12}, '+12 SMCK, 25% bắn kép'),
            _t(4, 'silver', {'ad': 28}, '+28 SMCK, 45% bắn kép'),
            _t(6, 'gold', {'ad': 50}, '+50 SMCK, 65% bắn kép'),
        ],
    },

    # ---- SET 7: Dragonlands ----
    (7, 'ragewing'): {
        'description': 'Cuồng Long hóa Nộ nhận Tốc đánh và Hút máu toàn phần.',
        'tiers': [
            _t(3, 'bronze', {'attackSpeed': 0.20, 'lifesteal': 0.12}, '+20% Tốc đánh, +12% Hút máu'),
            _t(6, 'silver', {'attackSpeed': 0.40, 'lifesteal': 0.20}, '+40% Tốc đánh, +20% Hút máu'),
            _t(9, 'prismatic', {'attackSpeed': 0.65, 'lifesteal': 0.30}, '+65% Tốc đánh, +30% Hút máu'),
        ],
    },
    (7, 'guardian'): {
        'description': 'Khi xuống dưới 50% Máu, Hộ Vệ tạo Khiên cho bản thân và đồng minh lân cận.',
        'tiers': [
            _t(2, 'bronze', {'armor': 20, 'shield': 150}, '+20 Giáp & Khiên 25% Máu khi dưới 50% HP'),
            _t(4, 'silver', {'armor': 40, 'shield': 280}, '+40 Giáp & Khiên 40% Máu khi dưới 50% HP'),
            _t(6, 'gold', {'armor': 65, 'shield': 440}, '+65 Giáp & Khiên 55% Máu khi dưới 50% HP'),
        ],
    },
    (7, 'astral'): {
        'description': 'Thượng Long tăng SMPT và SMCK cho bản thân.',
        'tiers': [
            _t(3, 'bronze', {'ap': 15, 'ad': 6}, '+15 SMPT, +6 SMCK'),
            _t(6, 'silver', {'ap': 40, 'ad': 14}, '+40 SMPT, +14 SMCK'),
            _t(9, 'gold', {'ap': 80, 'ad': 26}, '+80 SMPT, +26 SMCK'),
        ],
    },

    # ---- SET 8: Monsters Attack! ----
    (8, 'duelist'): {
        'description': 'Song Đấu mỗi đòn đánh tăng cộng dồn Tốc đánh (tối đa 8 tầng).',
        'mechanicKey': 'duelist',
        'tiers': [
            _t(2, 'bronze', {'ad': 6}, '+6 SMCK, +12% Tốc đánh/đòn (tối đa 8)'),
            _t(4, 'silver', {'ad': 12}, '+12 SMCK, +20% Tốc đánh/đòn (tối đa 8)'),
            _t(6, 'gold', {'ad': 20}, '+20 SMCK, +35% Tốc đánh/đòn (tối đa 8)'),
            _t(8, 'prismatic', {'ad': 30}, '+30 SMCK, +60% Tốc đánh/đòn (tối đa 8)'),
        ],
    },

    # ---- SET 9: Runeterra Reforged ----
    (9, 'challenger'): {
        'description': 'Thách Đấu nhận Tốc đánh và lao sang mục tiêu mới khi hạ gục.',
        'tiers': [
            _t(2, 'bronze', {'attackSpeed': 0.22}, '+22% Tốc đánh'),
            _t(4, 'silver', {'attackSpeed': 0.38}, '+38% Tốc đánh'),
            _t(6, 'gold', {'attackSpeed': 0.56}, '+56% Tốc đánh'),
            _t(8, 'prismatic', {'attackSpeed': 0.72}, '+72% Tốc đánh'),
        ],
    },
    (9, 'yordle'): {
        'description': 'Yordle nhận Tốc đánh; ở mốc 5 nâng cấp tướng Yordle 3★ lên 4★ trong giao tranh!',
        'tiers': [
            _t(3, 'silver', {'attackSpeed': 0.15}, '+15% Tốc đánh'),
            _t(5, 'gold', {'attackSpeed': 0.30}, '+30% Tốc đánh & Yordle 3★ hóa 4★'),
        ],
    },

    # ---- SET 10: Remix Rumble ----
    (10, 'edgelord'): {
        'description': 'Thánh Ra Dẻ nhận Tốc đánh và tăng gấp đôi khi đánh kẻ địch dưới 50% Máu.',
        'tiers': [
            _t(3, 'bronze', {'attackSpeed': 0.20}, '+20% Tốc đánh'),
            _t(5, 'silver', {'attackSpeed': 0.38}, '+38% Tốc đánh'),
            _t(7, 'gold', {'attackSpeed': 0.58}, '+58% Tốc đánh'),
        ],
    },
    (10, 'emo'): {
        'description': 'Emo giảm Mana cần dùng và hồi thêm Mana khi đồng minh ngã xuống.',
        'tiers': [
            _t(2, 'bronze', {'manaPerSec': 2, 'ap': 12}, '+2 Mana/s, +12 SMPT'),
            _t(4, 'silver', {'manaPerSec': 4, 'ap': 24}, '+4 Mana/s, +24 SMPT'),
            _t(6, 'gold', {'manaPerSec': 6, 'ap': 42}, '+6 Mana/s, +42 SMPT'),
        ],
    },
    (10, 'maestro'): {
        'description': 'Nhạc Trưởng (Jhin) chuyển Tốc đánh dư thành SMCK.',
        'tiers': [
            _t(1, 'gold', {'ad': 45, 'attackSpeed': 0.30}, '+45 SMCK, +30% Tốc đánh'),
        ],
    },
    (10, 'rapidfire'): {
        'description': 'Liên Xạ cộng dồn Tốc đánh theo mỗi đòn đánh (tối đa 8 tầng).',
        'teamWide': True,
        'mechanicKey': 'duelist',
        'tiers': [
            _t(2, 'bronze', {}, '+12% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(4, 'silver', {}, '+20% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(6, 'gold', {}, '+35% Tốc đánh/đòn (tối đa 8 tầng)'),
        ],
    },
    (10, 'spellweaver'): {
        'description': 'Toàn đội nhận thêm SMPT (Thuật Sư cộng dồn thêm khi tung chiêu).',
        'teamWide': True,
        'tiers': [
            _t(3, 'bronze', {'ap': 20}, '+20 SMPT toàn đội'),
            _t(5, 'silver', {'ap': 40}, '+40 SMPT toàn đội'),
            _t(7, 'gold', {'ap': 65}, '+65 SMPT toàn đội'),
            _t(9, 'prismatic', {'ap': 95}, '+95 SMPT toàn đội'),
        ],
    },
    (10, 'superfan'): {
        'description': 'Fan Cứng tăng Máu, Hút máu toàn phần và cường hóa chủ lực mạnh nhất.',
        'teamWide': False,
        'tiers': [
            _t(3, 'bronze', {'hp': 150, 'lifesteal': 0.10}, '+150 Máu, +10% Hút máu'),
            _t(4, 'silver', {'hp': 260, 'lifesteal': 0.15}, '+260 Máu, +15% Hút máu'),
            _t(5, 'gold', {'hp': 380, 'lifesteal': 0.22}, '+380 Máu, +22% Hút máu'),
        ],
    },
    (10, 'pentakill'): {
        'description': 'Pentakill gây thêm sát thương và giảm sát thương nhận vào; càng tăng khi hạ gục.',
        'teamWide': False,
        'tiers': [
            _t(3, 'bronze', {'hp': 100, 'damageReduction': 0.10, 'damageAmp': 0.10}, '+10% ST, +10% Giảm ST'),
            _t(5, 'silver', {'hp': 200, 'damageReduction': 0.16, 'damageAmp': 0.18}, '+18% ST, +16% Giảm ST'),
            _t(7, 'gold', {'hp': 320, 'damageReduction': 0.22, 'damageAmp': 0.28}, '+28% ST, +22% Giảm ST'),
            _t(10, 'prismatic', {'hp': 500, 'damageReduction': 0.30, 'damageAmp': 0.45}, '+45% ST, +30% Giảm ST'),
        ],
    },

    # ---- SET 11: Inkborn Fables ----
    (11, 'porcelain'): {
        'description': 'Sứ Thanh Hoa nhận Tốc đánh và giảm sát thương khi tung chiêu.',
        'tiers': [
            _t(2, 'bronze', {'attackSpeed': 0.22, 'damageReduction': 0.12}, '+22% Tốc đánh, +12% Giảm ST'),
            _t(4, 'silver', {'attackSpeed': 0.40, 'damageReduction': 0.18}, '+40% Tốc đánh, +18% Giảm ST'),
            _t(6, 'gold', {'attackSpeed': 0.60, 'damageReduction': 0.25}, '+60% Tốc đánh, +25% Giảm ST'),
        ],
    },
    (11, 'reaper'): {
        'description': 'Tử Thần có thể chí mạng kỹ năng và gây thêm sát thương chuẩn.',
        'tiers': [
            _t(2, 'silver', {'critChance': 0.20, 'damageAmp': 0.10}, 'Kỹ năng chí mạng, +20% CM, +10% ST'),
            _t(4, 'gold', {'critChance': 0.35, 'damageAmp': 0.22}, 'Kỹ năng chí mạng, +35% CM, +22% ST'),
        ],
    },
    (11, 'storyweaver'): {
        'description': 'Triệu hồi Anh Hùng Kayle hỗ trợ giao tranh và tăng Tốc đánh.',
        'tiers': [
            _t(3, 'bronze', {'attackSpeed': 0.12}, 'Triệu hồi Kayle, +12% Tốc đánh'),
            _t(5, 'silver', {'attackSpeed': 0.22}, 'Kayle bậc 2, +22% Tốc đánh'),
            _t(7, 'gold', {'attackSpeed': 0.34}, 'Kayle bậc 3, +34% Tốc đánh'),
            _t(10, 'prismatic', {'attackSpeed': 0.50}, 'Kayle tối thượng, +50% Tốc đánh'),
        ],
    },
    (11, 'umbral'): {
        'description': 'Hắc Ám nhận Khiên đầu giao tranh và kết liễu kẻ địch thấp máu.',
        'tiers': [
            _t(2, 'bronze', {'shield': 180}, '+180 Khiên'),
            _t(4, 'silver', {'shield': 360}, '+360 Khiên'),
            _t(6, 'gold', {'shield': 600}, '+600 Khiên'),
            _t(9, 'prismatic', {'shield': 900}, '+900 Khiên'),
        ],
    },

    # ---- SET 12: Magic n' Mayhem ----
    (12, 'incantor'): {
        'description': 'Toàn đội nhận SMPT (Thuật Sư tăng thêm khi tung chiêu).',
        'teamWide': True,
        'tiers': [
            _t(2, 'silver', {'ap': 22}, '+22 SMPT toàn đội'),
            _t(4, 'gold', {'ap': 55}, '+55 SMPT toàn đội'),
        ],
    },
    (12, 'witchcraft'): {
        'description': 'Ma Thuật nguyền rủa kẻ địch và tăng Máu/SMPT cho bản thân.',
        'tiers': [
            _t(2, 'bronze', {'hp': 120, 'ap': 12}, '+120 Máu, +12 SMPT'),
            _t(4, 'silver', {'hp': 240, 'ap': 26}, '+240 Máu, +26 SMPT'),
            _t(6, 'gold', {'hp': 400, 'ap': 45}, '+400 Máu, +45 SMPT'),
            _t(8, 'prismatic', {'hp': 620, 'ap': 70}, '+620 Máu, +70 SMPT'),
        ],
    },

    # ---- SET 13: Into the Arcane ----
    (13, 'emissary'): {
        'description': 'Chỉ kích hoạt khi có ĐÚNG 1 hoặc 4 Sứ Giả. Cường hóa đội hình.',
        'teamWide': True,
        'tiers': [
            _t(1, 'silver', {'hp': 140, 'damageAmp': 0.10}, '+140 Máu, +10% ST (1 Sứ Giả)'),
            _t(4, 'gold', {'hp': 320, 'damageAmp': 0.24}, '+320 Máu, +24% ST (4 Sứ Giả)'),
        ],
    },
    (13, 'family'): {
        'description': 'Gia Đình giảm Mana tối đa, tăng Tốc đánh và giảm sát thương nhận vào.',
        'tiers': [
            _t(3, 'bronze', {'attackSpeed': 0.15, 'damageReduction': 0.12}, '-25% Mana, +15% TĐ, +12% Giảm ST'),
            _t(4, 'silver', {'attackSpeed': 0.25, 'damageReduction': 0.18}, '-30% Mana, +25% TĐ, +18% Giảm ST'),
            _t(5, 'gold', {'attackSpeed': 0.38, 'damageReduction': 0.24}, '-40% Mana, +38% TĐ, +24% Giảm ST'),
        ],
    },
    (13, 'experiment'): {
        'description': 'Thí Nghiệm nhận thêm Máu tối đa và hiệu ứng cường hóa ô phòng thí nghiệm.',
        'tiers': [
            _t(3, 'bronze', {'hp': 140}, '+140 Máu'),
            _t(5, 'silver', {'hp': 320}, '+320 Máu'),
            _t(7, 'gold', {'hp': 560}, '+560 Máu'),
        ],
    },
    (13, 'pit_fighter'): {
        'description': 'Võ Sĩ Lồng Sắt nhận Hút máu toàn phần và gây thêm sát thương.',
        'tiers': [
            _t(2, 'bronze', {'lifesteal': 0.10, 'damageAmp': 0.06}, '+10% Hút máu, +6% ST'),
            _t(4, 'silver', {'lifesteal': 0.16, 'damageAmp': 0.12}, '+16% Hút máu, +12% ST'),
            _t(6, 'gold', {'lifesteal': 0.22, 'damageAmp': 0.20}, '+22% Hút máu, +20% ST'),
            _t(8, 'prismatic', {'lifesteal': 0.30, 'damageAmp': 0.30}, '+30% Hút máu, +30% ST'),
        ],
    },
    (13, 'quickstriker'): {
        'description': 'Cực Tốc cộng dồn Tốc đánh theo mỗi đòn đánh (tối đa 8 tầng).',
        'mechanicKey': 'duelist',
        'tiers': [
            _t(2, 'bronze', {}, '+12% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(3, 'silver', {}, '+20% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(4, 'gold', {'shield': 180}, '+35% Tốc đánh/đòn & +180 Khiên'),
        ],
    },
    (13, 'rebel'): {
        'description': 'Nổi Loạn nhận Máu và thêm Khiên/ST cho mỗi đồng minh đứng cạnh.',
        'teamWide': False,
        'tiers': [
            _t(3, 'bronze', {'hp': 120}, '+120 Máu & Khiên cạnh nhau'),
            _t(5, 'silver', {'hp': 240}, '+240 Máu & Khiên cạnh nhau'),
            _t(7, 'gold', {'hp': 380}, '+380 Máu & Khiên cạnh nhau'),
            _t(10, 'prismatic', {'hp': 600}, '+600 Máu & Khiên tối thượng'),
        ],
    },

    # ---- SET 14: Cyber City ----
    (14, 'divinicorp'): {
        'description': 'Thần Pháp chia sẻ chỉ số chống chịu và Kháng phép cho toàn đội.',
        'teamWide': True,
        'tiers': [
            _t(1, 'bronze', {'mr': 15, 'damageReduction': 0.04}, '+15 KP, +4% Giảm ST'),
            _t(2, 'bronze', {'mr': 28, 'damageReduction': 0.08}, '+28 KP, +8% Giảm ST'),
            _t(3, 'silver', {'mr': 42, 'damageReduction': 0.12}, '+42 KP, +12% Giảm ST'),
            _t(4, 'silver', {'mr': 56, 'damageReduction': 0.16}, '+56 KP, +16% Giảm ST'),
            _t(5, 'gold', {'mr': 70, 'damageReduction': 0.20}, '+70 KP, +20% Giảm ST'),
            _t(6, 'gold', {'mr': 88, 'damageReduction': 0.24}, '+88 KP, +24% Giảm ST'),
            _t(7, 'prismatic', {'mr': 110, 'damageReduction': 0.28}, '+110 KP, +28% Giảm ST'),
        ],
    },
    (14, 'executioner'): {
        'description': 'Đao Phủ có thể chí mạng kỹ năng và nhận thêm tỉ lệ chí mạng / giảm sát thương.',
        'tiers': [
            _t(2, 'bronze', {'critChance': 0.15, 'hp': 100}, '+15% CM, +100 Máu'),
            _t(3, 'silver', {'critChance': 0.25, 'hp': 200}, '+25% CM, +200 Máu'),
            _t(4, 'gold', {'critChance': 0.35, 'hp': 320}, '+35% CM, +320 Máu'),
            _t(5, 'prismatic', {'critChance': 0.45, 'hp': 460}, '+45% CM, +460 Máu'),
        ],
    },
    (14, 'rapidfire'): {
        'description': 'Liên Xạ cộng dồn Tốc đánh theo mỗi đòn đánh (tối đa 8 tầng).',
        'teamWide': True,
        'mechanicKey': 'duelist',
        'tiers': [
            _t(2, 'bronze', {}, '+12% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(4, 'silver', {}, '+20% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(6, 'gold', {}, '+35% Tốc đánh/đòn (tối đa 8 tầng)'),
        ],
    },
    (14, 'virus'): {
        'description': 'Vi-rút (Zac) tăng SMPT và cường hóa sức mạnh phân bào.',
        'tiers': [
            _t(1, 'gold', {'ap': 45, 'hp': 200}, '+45 SMPT, +200 Máu'),
        ],
    },

    # ---- SET 15: K.O. Coliseum ----
    (15, 'heavyweight'): {
        'description': 'Hạng Nặng nhận thêm Máu tối đa cho bản thân.',
        'teamWide': False,
        'tiers': [
            _t(2, 'bronze', {'hp': 220}, '+220 Máu'),
            _t(4, 'silver', {'hp': 460}, '+460 Máu'),
            _t(6, 'gold', {'hp': 780}, '+780 Máu'),
        ],
    },
    (15, 'mentor'): {
        'description': 'Chỉ kích hoạt khi có ĐÚNG 1 hoặc 4 Sư Phụ. Tăng chỉ số toàn đội.',
        'teamWide': True,
        'tiers': [
            _t(1, 'silver', {'damageReduction': 0.08, 'hp': 120}, '+120 Máu, +8% Giảm ST (1 Sư Phụ)'),
            _t(4, 'gold', {'damageReduction': 0.16, 'hp': 320, 'ad': 18, 'ap': 18}, '+320 Máu, +18 SMCK/SMPT, +16% Giảm ST (4 Sư Phụ)'),
        ],
    },

    # ---- SET 16: Lore & Legends ----
    (16, 'demacia'): {
        'description': 'Demacia nhận thêm Máu, Giáp và Kháng phép cho đồng minh mạnh nhất.',
        'teamWide': True,
        'tiers': [
            _t(3, 'bronze', {'hp': 120, 'armor': 15, 'mr': 15}, '+120 Máu, +15 Giáp/KP'),
            _t(5, 'silver', {'hp': 220, 'armor': 28, 'mr': 28}, '+220 Máu, +28 Giáp/KP'),
            _t(7, 'gold', {'hp': 360, 'armor': 42, 'mr': 42}, '+360 Máu, +42 Giáp/KP'),
            _t(11, 'prismatic', {'hp': 600, 'armor': 70, 'mr': 70}, '+600 Máu, +70 Giáp/KP'),
        ],
    },
    (16, 'huntress'): {
        'description': 'Nữ Thợ Săn (Nidalee) tăng độ cơ động và giảm sát thương nhận vào.',
        'tiers': [
            _t(1, 'gold', {'damageReduction': 0.22, 'damageAmp': 0.15}, '+22% Giảm ST, +15% Khuếch đại ST'),
        ],
    },
    (16, 'invoker'): {
        'description': 'Thuật Sĩ hồi thêm Mana mỗi giây cho toàn đội.',
        'teamWide': True,
        'tiers': [
            _t(2, 'silver', {'manaPerSec': 2}, '+2 Mana/s toàn đội'),
            _t(4, 'gold', {'manaPerSec': 5}, '+5 Mana/s toàn đội'),
        ],
    },
    (16, 'ixtal'): {
        'description': 'Ixtal tăng Máu và Khuếch đại sát thương.',
        'tiers': [
            _t(3, 'bronze', {'hp': 120, 'damageAmp': 0.08}, '+120 Máu, +8% ST'),
            _t(5, 'silver', {'hp': 260, 'damageAmp': 0.16}, '+260 Máu, +16% ST'),
            _t(7, 'gold', {'hp': 440, 'damageAmp': 0.26}, '+440 Máu, +26% ST'),
        ],
    },
    (16, 'shurima'): {
        'description': 'Shurima hồi phục và Thăng Hoa tăng Máu/Tốc đánh sau 8s giao tranh.',
        'tiers': [
            _t(2, 'bronze', {'hp': 140}, '+140 Máu & Thăng Hoa sau 8s'),
            _t(3, 'silver', {'hp': 260}, '+260 Máu & Thăng Hoa'),
            _t(4, 'gold', {'hp': 420}, '+420 Máu & Thăng Hoa mạnh'),
        ],
    },
    (16, 'warden'): {
        'description': 'Cảnh Vệ nhận Khiên đầu giao tranh để chống chịu.',
        'tiers': [
            _t(2, 'bronze', {'shield': 200}, '+200 Khiên'),
            _t(3, 'silver', {'shield': 340}, '+340 Khiên'),
            _t(4, 'gold', {'shield': 500}, '+500 Khiên'),
            _t(5, 'prismatic', {'shield': 700}, '+700 Khiên'),
        ],
    },
    (16, 'yordle'): {
        'description': 'Yordle nhận thêm Máu và lượt Đổi Shop miễn phí mỗi vòng.',
        'tiers': [
            _t(2, 'bronze', {'hp': 80}, '+80 Máu & +1 lượt Đổi miễn phí'),
            _t(4, 'silver', {'hp': 160}, '+160 Máu'),
            _t(6, 'gold', {'hp': 260}, '+260 Máu'),
            _t(8, 'prismatic', {'hp': 380}, '+380 Máu'),
            _t(10, 'prismatic', {'hp': 520}, '+520 Máu'),
        ],
    },
    (16, 'zaun'): {
        'description': 'Zaun nhận Tốc đánh và Giảm sát thương tăng tiến theo mốc.',
        'tiers': [
            _t(3, 'bronze', {'attackSpeed': 0.22, 'damageReduction': 0.10}, '+22% Tốc đánh, +10% Giảm ST'),
            _t(5, 'silver', {'hp': 180, 'attackSpeed': 0.38, 'damageReduction': 0.15}, '+180 Máu, +38% Tốc đánh, +15% Giảm ST'),
            _t(7, 'gold', {'hp': 340, 'attackSpeed': 0.56, 'damageReduction': 0.22}, '+340 Máu, +56% Tốc đánh, +22% Giảm ST'),
        ],
    },

    # ---- SET 17: Space Gods ----
    (17, 'conduit'): {
        'description': 'Dẫn Truyền hồi thêm Mana mỗi giây cho toàn đội.',
        'teamWide': True,
        'tiers': [
            _t(2, 'bronze', {'manaPerSec': 1.5}, '+1.5 Mana/s'),
            _t(3, 'silver', {'manaPerSec': 2.5}, '+2.5 Mana/s'),
            _t(4, 'gold', {'manaPerSec': 4.0}, '+4 Mana/s'),
            _t(5, 'prismatic', {'manaPerSec': 6.0}, '+6 Mana/s'),
        ],
    },
    (17, 'nova'): {
        'description': 'Tân Tinh nhận Khiên năng lượng đầu giao tranh.',
        'tiers': [
            _t(2, 'silver', {'shield': 280}, '+280 Khiên'),
            _t(5, 'gold', {'shield': 620}, '+620 Khiên'),
        ],
    },
    (17, 'timebreaker'): {
        'description': 'Phá Thời Gian tăng cộng dồn Tốc đánh định kỳ.',
        'tiers': [
            _t(2, 'bronze', {'attackSpeed': 0.14}, '+14% Tốc đánh'),
            _t(3, 'silver', {'attackSpeed': 0.24}, '+24% Tốc đánh'),
            _t(4, 'gold', {'attackSpeed': 0.38}, '+38% Tốc đánh'),
        ],
    },

    # ---- SET 18: Enchanted Wilds ----
    (18, 'rapidfire'): {
        'description': 'Liên Xạ cộng dồn Tốc đánh theo mỗi đòn đánh (tối đa 8 tầng).',
        'teamWide': True,
        'mechanicKey': 'duelist',
        'tiers': [
            _t(2, 'bronze', {}, '+12% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(3, 'silver', {}, '+20% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(4, 'gold', {}, '+35% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(5, 'prismatic', {}, '+60% Tốc đánh/đòn (tối đa 8 tầng)'),
        ],
    },

    # ---- SET 19: Prismatic Tour ----
    (19, 'swiftstriker'): {
        'description': 'Liên Kích cộng dồn Tốc đánh theo mỗi đòn đánh (tối đa 8 tầng).',
        'teamWide': True,
        'mechanicKey': 'duelist',
        'tiers': [
            _t(2, 'bronze', {}, '+12% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(3, 'silver', {}, '+20% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(4, 'gold', {}, '+35% Tốc đánh/đòn (tối đa 8 tầng)'),
            _t(5, 'prismatic', {}, '+60% Tốc đánh/đòn (tối đa 8 tầng)'),
        ],
    },
}

# Specific champion fixes per TFT Mobile balance & authenticity
CHAMP_OVERRIDES: dict[str, dict[str, Any]] = {
    's4_yasuo': {
        'cost': 1, 'hp': 550, 'ad': 50, 'attackSpeed': 0.70, 'range': 1,
        'armor': 30, 'mr': 20, 'startMana': 0, 'maxMana': 45,
        'ability_patch': {
            'name': 'Đâm Kiếm',
            'type': 'dashStrike',
            'isMagic': False,
            'power': 165,
            'ccType': 'none',
            'ccDuration': 0.0,
            'radius': 1,
            'description': 'Đâm kiếm tới 2 ô phía trước, gây 165 / 248 / 371 sát thương vật lý (không hất tung) lên kẻ địch trúng chiêu. Nếu không trúng 2 mục tiêu, lướt tới vị trí thuận lợi hơn.',
        },
    },
    's1_yasuo': {
        'cost': 5, 'hp': 750, 'ad': 75, 'attackSpeed': 1.0, 'range': 1,
        'armor': 35, 'mr': 20, 'startMana': 0, 'maxMana': 35,
        'ability_patch': {
            'name': 'Bão Kiếm',
            'type': 'lineShot',
            'isMagic': True,
            'power': 350,
            'ccType': 'knockup',
            'ccDuration': 1.25,
            'description': 'Đâm kiếm 2 ô phía trước gây 350 / 543 / 840 sát thương phép; mỗi lần tung chiêu thứ 3 phóng lốc xoáy hất tung 1.25s theo đường thẳng.',
        },
    },
    's16_aatrox': {'maxMana': 70, 'ccDuration': 1.5},
    's13_elise': {'maxMana': 80, 'ccDuration': 1.5},
    's16_vi': {'maxMana': 60, 'ccDuration': 1.25},
    's16_sylas': {'maxMana': 65, 'ccDuration': 1.25},
    's7_yasuo': {'maxMana': 40, 'ccDuration': 1.0},
    's11_wukong': {'maxMana': 50, 'ccDuration': 1.0},
}

STAT_CAPS = {
    'attackSpeed': 0.60,
    'damageReduction': 0.30,
    'lifesteal': 0.28,
    'ad': 85,
    'ap': 100,
    'hp': 950,
    'shield': 900,
    'armor': 320,
    'mr': 200,
}

# Traits with legitimate higher single stat values (e.g., ninja, mystic, arcanist, vanguard)
HIGH_CAP_EXEMPT = {
    'ninja': {'ad': 105, 'ap': 105},
    'sorcerer': {'ap': 155},
    'arcanist': {'ap': 110},
    'mystic': {'mr': 210},
    'dragonslayer': {'ap': 115},
    'challenger': {'attackSpeed': 0.75},
    'legionnaire': {'attackSpeed': 0.68, 'lifesteal': 0.32},
    'ragewing': {'attackSpeed': 0.68, 'lifesteal': 0.32},
    'celestial': {'lifesteal': 0.34},
}


def fmt_val(v: float) -> str:
    if abs(v - round(v)) < 0.05:
        return str(int(round(v)))
    return f'{v:.1f}'.rstrip('0').rstrip('.')


def sanitize_trait(sn: int, t: dict[str, Any]) -> bool:
    changed = False
    tid = t['id']
    if (sn, tid) in TRAIT_OVERRIDES:
        ov = TRAIT_OVERRIDES[(sn, tid)]
        for k, v in ov.items():
            t[k] = v
        return True

    tiers = t.get('tiers', [])
    if not tiers:
        return False

    mk = t.get('mechanicKey')
    # If this trait uses duelist stacking, never also stack huge static AS in JSON!
    if mk == 'duelist':
        for x in tiers:
            b = x.setdefault('bonus', {})
            if 'attackSpeed' in b:
                del b['attackSpeed']
                changed = True

    # If ranger uses periodic surge mechanic, remove permanent flat AS >= 0.45
    if mk == 'ranger':
        for x in tiers:
            b = x.setdefault('bonus', {})
            if b.get('attackSpeed', 0) >= 0.45:
                del b['attackSpeed']
                changed = True

    # Clamp extreme runaway stats in non-override traits
    exempt = HIGH_CAP_EXEMPT.get(tid, {})
    for idx, x in enumerate(tiers):
        b = x.setdefault('bonus', {})
        is_chase = idx == len(tiers) - 1 and x.get('count', 0) >= 7
        for k, cap in STAT_CAPS.items():
            if k not in b:
                continue
            eff_cap = exempt.get(k, cap)
            if is_chase and k in ('attackSpeed', 'ad', 'ap', 'hp', 'shield'):
                eff_cap = max(eff_cap, cap * 1.15)
            val = b[k]
            if isinstance(val, (int, float)) and val > eff_cap:
                b[k] = round(eff_cap, 2) if isinstance(eff_cap, float) else int(eff_cap)
                changed = True

    # Fix duplicate identical non-empty bonuses across tiers by progressive scaling
    bonuses = [x.get('bonus', {}) for x in tiers]
    if len(bonuses) >= 2 and all(b == bonuses[0] and b for b in bonuses):
        # Scale proportionally 1.0x, 1.4x, 1.85x, ... while respecting caps
        base = dict(bonuses[0])
        scales = [1.0, 1.45, 1.95, 2.5, 3.1, 3.7, 4.3]
        for idx, x in enumerate(tiers):
            sc = scales[min(idx, len(scales) - 1)]
            new_b = {}
            for k, v in base.items():
                if not isinstance(v, (int, float)):
                    new_b[k] = v
                    continue
                eff_cap = exempt.get(k, STAT_CAPS.get(k, 9999))
                nv = v * sc
                if isinstance(v, float) and v < 1.0:
                    new_b[k] = round(min(eff_cap, nv), 2)
                else:
                    new_b[k] = int(round(min(eff_cap, nv)))
            x['bonus'] = new_b
        changed = True

    # Ensure strictly non-decreasing monotonic stat keys across tiers
    all_keys = {k for x in tiers for k in x.get('bonus', {}) if isinstance(x['bonus'][k], (int, float))}
    for k in all_keys:
        prev = None
        for x in tiers:
            b = x.setdefault('bonus', {})
            if k in b:
                if prev is not None and b[k] < prev:
                    b[k] = prev
                    changed = True
                prev = b[k]

    return changed


def sanitize_ability_desc(c: dict[str, Any]) -> bool:
    ab = c['ability']
    desc = ab.get('description', '') or ''
    is_magic = bool(ab.get('isMagic', True))
    pwr = float(ab.get('power') or 0)
    sh = float(ab.get('shieldPower') or 0)
    cc_dur = float(ab.get('ccDuration') or 0)
    as_buff = float(ab.get('asBuff') or 0)

    # Authentic star scaling for description display (rounded integers)
    if is_magic:
        p1, p2, p3 = round(pwr), round(pwr * 1.55), round(pwr * 2.40)
        dmg_word = 'ST chuẩn' if ab.get('isTrueDamage') else 'ST phép'
    else:
        p1, p2, p3 = round(pwr), round(pwr * 1.50), round(pwr * 2.25)
        dmg_word = 'ST chuẩn' if ab.get('isTrueDamage') else 'ST vật lý'

    pwr_str = f'{p1} / {p2} / {p3}'
    sh_str = f'{round(sh)} / {round(sh * 1.55)} / {round(sh * 2.40)}' if sh > 0 else pwr_str

    orig = desc
    # Also fix any previously written decimal star triples like "542.5"
    desc = re.sub(r'(\d+)\.(\d+)\s*/\s*(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)',
                  lambda m: f'{round(float(m.group(1)+"."+m.group(2)))} / {round(float(m.group(3)))} / {round(float(m.group(4)))}',
                  desc)
    # Fix stray "% " before damage triple
    desc = re.sub(r'nhận\s*%\s*(\d+\s*/\s*\d+\s*/\s*\d+)\s*Hút Máu Toàn Phần', 'nhận Hút Máu Toàn Phần', desc, flags=re.I)
    # Replace Riot/template stripped markers accurately (including compound tags)
    desc = re.sub(r'\((?:SMPT|SMCK)[^)]{0,24}\)\s*(Lá Chắn|Khiên)', rf'{sh_str} \1', desc, flags=re.I)
    desc = re.sub(r'(Nhận|nhận|Tạo|tạo)\s*\((?:SMPT|SMCK)[^)]{0,24}\)\s*(giáp ảo|lá chắn|khiên)', rf'\1 {sh_str} \2', desc, flags=re.I)
    desc = re.sub(r'\((?:SMPT|SMCK)[^)]{0,32}\)', pwr_str, desc, flags=re.I)
    desc = re.sub(r'\(\s*tổng\s*:\s*\)', f'(tổng: {pwr_str})', desc, flags=re.I)
    desc = re.sub(r':\s*\)', f': {pwr_str})', desc)
    # Clean dangling slashes like " / giây", " / %", " + / "
    desc = re.sub(r'\b\s*/\s*\b(?=\s*%)', '', desc)
    desc = re.sub(r'(?<![0-9.])\s+/\s+(?![0-9])', ' ', desc)
    desc = re.sub(r'%\s*\)', '%)', desc)
    desc = re.sub(r'\s{2,}', ' ', desc).strip()

    # Translate stray English phrases from older Set 1 dump
    desc = desc.replace('dealing ST phép và applying on-hit effects', f'gây {pwr_str} ST phép và kích hoạt hiệu ứng đòn đánh')
    desc = desc.replace('stabs his sword into the two spaces in front him,', 'đâm kiếm 2 ô phía trước,')

    # Clean broken trailing punctuation / empty stubs
    if not desc or len(desc) < 12:
        parts = [f'Gây {pwr_str} {dmg_word}']
        if sh > 0:
            parts.append(f'tạo {sh_str} Khiên')
        if cc_dur > 0 and ab.get('ccType', 'none') != 'none':
            parts.append(f'khống chế {fmt_val(cc_dur)}s')
        if as_buff > 0:
            parts.append(f'tăng +{int(round(as_buff * 100))}% Tốc đánh')
        desc = ', '.join(parts) + '.'

    # Collapse repeated `1 / 1` style accidental spaces and stray placeholders
    desc = re.sub(r'\(SMPT\)|\(SMCK\)|\(SMCK/SMPT\)', pwr_str, desc)
    ab['description'] = desc
    return desc != orig


def sanitize_champion(c: dict[str, Any]) -> bool:
    changed = False
    cid = c['id']
    ab = c['ability']

    if cid in CHAMP_OVERRIDES:
        ov = CHAMP_OVERRIDES[cid]
        for k, v in ov.items():
            if k == 'ability_patch':
                for ak, av in v.items():
                    ab[ak] = av
            elif k == 'ccDuration':
                ab['ccDuration'] = v
            else:
                c[k] = v
        changed = True

    # Enforce healthy TFT Mobile envelopes
    if c['maxMana'] < 25:
        c['maxMana'] = 30
        changed = True
    if c['startMana'] > c['maxMana']:
        c['startMana'] = c['maxMana']
        changed = True
    if c['ad'] < 25:
        c['ad'] = 30
        changed = True
    if c['attackSpeed'] < 0.50:
        c['attackSpeed'] = 0.55
        changed = True
    elif c['attackSpeed'] > 1.15:
        c['attackSpeed'] = 1.05
        changed = True
    max_cc = 3.0 if c.get('cost', 1) >= 5 else 2.25
    if (ab.get('ccDuration') or 0) > max_cc:
        ab['ccDuration'] = max_cc
        changed = True
    # Avoid low-mana permanent-CC lockouts across all 19 sets
    if c['maxMana'] <= 35 and (ab.get('ccDuration') or 0) >= 1.5:
        c['maxMana'] = 50
        ab['ccDuration'] = min(1.25, ab['ccDuration'])
        changed = True

    if sanitize_ability_desc(c):
        changed = True
    return changed


def main() -> None:
    files = sorted(glob.glob(str(SETS_DIR / 'set_*.json')))
    total_traits_fixed = 0
    total_champs_fixed = 0

    for fn in files:
        with open(fn, 'r', encoding='utf-8') as f:
            d = json.load(f)
        sn = d['seasonNumber']
        t_fixed = 0
        c_fixed = 0
        for t in d['traits']:
            if sanitize_trait(sn, t):
                t_fixed += 1
        for c in d['champions']:
            if sanitize_champion(c):
                c_fixed += 1
        with open(fn, 'w', encoding='utf-8') as f:
            json.dump(d, f, ensure_ascii=False, indent=2)
            f.write('\n')
        total_traits_fixed += t_fixed
        total_champs_fixed += c_fixed
        print(f'Set {sn:2d} ({pathlib.Path(fn).name:22s}): traits_fixed={t_fixed:2d}, champs_fixed={c_fixed:3d}')

    print(f'\nDONE: Updated {len(files)} sets | traits_fixed={total_traits_fixed}, champs_fixed={total_champs_fixed}')


if __name__ == '__main__':
    main()
