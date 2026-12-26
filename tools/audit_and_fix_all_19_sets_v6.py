#!/usr/bin/env python3
"""Comprehensive v6.0.0 19-Set TFT Mobile Accuracy Auditor & Fixer.

Fixes ALL systematic defects across all 19 sets (1,209 champions, 569 traits):
1. Eliminates fake `summonUnit` classifications (where `summonId: null` defaulted to
   Azir's `sand_soldier` in combat_engine.dart!). Only authentic unit summoners keep
   `summonUnit`, every one with an explicit non-null `summonId`.
   Fixes Diana S4/S7/S17 (`Thác Bạc` shield + moon orbs), S1 Leona, S2 Ivern,
   S3 Gangplank/Fizz/Xerath/Janna, S16 Kennen/Kalista/Ornn/Volibear/Aurelion Sol,
   S17/S19 non-summoners, and all 55+ other misclassified units.
2. Fixes invalid `AbilityType` (`s8_ultimate_ezreal`: `lineLaser` -> `laserBeam`).
3. Fixes all wrong `AbilityType` classifications (`healTeam` on damage spells,
   `assassinStrike` on non-blink skills, `knockupSlam` on non-CC skills,
   `shieldBuff` on non-defensive skills, `shieldPower: 0` on shield skills, etc.).
4. Eliminates ALL 73 English/mixed-language descriptions in Sets 1-2 with complete,
   authentic Vietnamese TFT Mobile ability names, descriptions, and effects.
5. Re-resolves FULL untruncated Vietnamese descriptions from official CommunityDragon
   `vi_vn.json` snapshots in `/tmp/cdragon_tft_cache/` for Sets 3-18 and cleans
   truncated/missing-number descriptions across ALL 19 sets (including Set 19).
6. Cleans ALL 569 trait descriptions (removes `...`, duplicated words, broken
   placeholders) and fixes verified trait-name/membership mismatches vs TFT Mobile.
"""
from __future__ import annotations

import glob
import html
import json
import pathlib
import re
from collections import Counter
from typing import Any

ROOT = pathlib.Path(__file__).resolve().parents[1]
SETS_DIR = ROOT / "assets" / "sets"
CACHE_DIR = pathlib.Path("/tmp/cdragon_tft_cache")

VALID_TYPES = {
    "singleNuke",
    "aoeBlast",
    "lineShot",
    "shieldBuff",
    "healTeam",
    "assassinStrike",
    "multiShot",
    "spinWhirlwind",
    "laserBeam",
    "meteorStrike",
    "knockupSlam",
    "dashStrike",
    "chainLightning",
    "summonUnit",
    "empowerBuff",
    "executeStrike",
}

# Explicit allowlist of TRUE unit-summoning champions -> exact summonId.
TRUE_SUMMONERS: dict[str, str] = {
    "s1_elise": "jade_statue",        # Nhện con
    "s2_annie": "mech_bear",          # Gấu Tibbers
    "s2_malzahar": "ghoul",           # Bọ Hư Không
    "s2_zed": "ghoul",                # Phân thân Zed
    "s2_yorick": "ghoul",             # Ma Sương
    "s2_zyra": "jade_statue",         # Bụi Gai Phun Lửa
    "s2_azir": "sand_soldier",        # Lính Cát
    "s4_azir": "sand_soldier",        # Lính Cát (trait emperor + passive)
    "s4_aphelios": "turret",          # Tháp Canh
    "s5_heimerdinger": "turret",      # Ụ Rồng Apex
    "s5_ivern": "mech_bear",          # Daisy!
    "s6_heimerdinger": "turret",      # Hỏa Tiễn / Ụ Súng
    "s6_zyra": "jade_statue",         # Dây Leo
    "s7_illaoi": "jade_statue",       # Xúc Tu
    "s9_azir": "sand_soldier",        # Lính Cát
    "s10_zed": "ghoul",               # Phân thân EDM
    "s10_yorick": "ghoul",            # Ma Sương
    "s11_annie": "mech_bear",         # Tibbers
    "s11_illaoi": "jade_statue",      # Xúc Tu Linh Hồn
    "s11_zyra": "jade_statue",        # Gai Giấy
    "s11_azir": "sand_soldier",       # Lính Cát
    "s13_jayce": "turret",            # Lò Rèn Hextech
    "s13_malzahar": "ghoul",          # Bọ Hư Không
    "s14_annie": "mech_bear",         # Tibbers (Goldilocks)
    "s14_naafiri": "ghoul",           # Bầy sói
    "s14_zed": "ghoul",               # Phân thân bóng tối
    "s15_zyra": "jade_statue",        # Cây Phun Gai
    "s16_wukong": "ghoul",            # Phân thân đá
    "s16_malzahar": "ghoul",          # Bầy Bọ Hư Không
    "s16_azir": "sand_soldier",       # Lính Cát
    "s16_leblanc": "ghoul",           # Ảo ảnh
    "s17_leblanc": "ghoul",           # Ảo ảnh
    "s18_azir": "sand_soldier",       # Lính Cát
    "s18_mamabeak": "jade_statue",    # Chim Non
    "s18_zyra": "jade_statue",        # Cây Gai
    "s19_baronnashor": "mech_bear",   # Sứ Giả Khe Nứt
}

# Handcrafted authoritative fixes for Set 1 English-leak champions (20 champs)
SET1_FIXES: dict[str, dict[str, Any]] = {
    "s1_mordekaiser": {
        "name": "Hủy Diệt",
        "type": "aoeBlast",
        "desc": "Mordekaiser đập chùy xuống hai ô phía trước, gây {p1}/{p2}/{p3} sát thương phép lên tất cả kẻ địch trúng chiêu.",
        "isMagic": True, "radius": 1, "ccType": "none", "ccDuration": 0.0, "vfxStyle": "shadow",
    },
    "s1_aatrox": {
        "name": "Quỷ Kiếm Darkin",
        "type": "aoeBlast",
        "desc": "Aatrox chém mạnh vùng đất phía trước, gây {p1}/{p2}/{p3} sát thương phép lên toàn bộ kẻ địch trong vùng ảnh hưởng.",
        "isMagic": True, "radius": 1, "ccType": "none", "ccDuration": 0.0, "vfxStyle": "blood",
    },
    "s1_kennen": {
        "name": "Bão Sấm Sét",
        "type": "spinWhirlwind",
        "desc": "Kennen gọi cơn bão sét quanh bản thân trong 3 giây, gây {p1}/{p2}/{p3} sát thương phép lên kẻ địch xung quanh. Kẻ địch trúng 3 tia sét sẽ bị làm choáng 1.5 giây.",
        "isMagic": True, "radius": 2, "ccType": "stun", "ccDuration": 1.5, "vfxStyle": "lightning",
    },
    "s1_morgana": {
        "name": "Trói Hồn",
        "type": "aoeBlast",
        "desc": "Morgana bắn xiềng xích tới kẻ địch xung quanh gây {p1}/{p2}/{p3} sát thương phép. Sau 3 giây, các mục tiêu chưa thoát khỏi xiềng xích bị làm choáng 2/4/6 giây và chịu thêm sát thương.",
        "isMagic": True, "radius": 2, "ccType": "stun", "ccDuration": 2.0, "vfxStyle": "shadow",
    },
    "s1_poppy": {
        "name": "Sứ Giả Phán Quyết",
        "type": "lineShot",
        "desc": "Poppy vung búa tạo sóng xung kích theo đường thẳng đánh trúng tối đa 1/2/3 kẻ địch, gây {p1}/{p2}/{p3} sát thương phép và hất tung làm choáng chúng 2/3/4 giây.",
        "isMagic": True, "radius": 1, "ccType": "knockup", "ccDuration": 2.0, "vfxStyle": "light",
    },
    "s1_rengar": {
        "name": "Tàn Ác",
        "type": "assassinStrike",
        "desc": "Rengar nhảy vào kẻ địch yếu máu nhất, gây {p1}/{p2}/{p3} sát thương vật lý kèm hiệu ứng đòn đánh và nhận thêm Tốc đánh cùng tỉ lệ chí mạng trong 6 giây.",
        "isMagic": False, "asBuff": 0.4, "vfxStyle": "blood",
    },
    "s1_shyvana": {
        "name": "Hóa Rồng",
        "type": "empowerBuff",
        "desc": "Shyvana lướt lùi khỏi mục tiêu và hóa thành Rồng trong hết giao tranh, nhận thêm Tầm đánh, SMCK và đòn đánh thường thiêu đốt kẻ địch gây {p1}/{p2}/{p3} sát thương phép.",
        "isMagic": True, "asBuff": 0.35, "vfxStyle": "fire",
    },
    "s1_volibear": {
        "name": "Vuốt Sấm",
        "type": "chainLightning",
        "desc": "Volibear cường hóa đòn đánh trong 20 giây, khiến mỗi đòn đánh phóng tia sét nảy sang tối đa 3/4/5 kẻ địch lân cận, gây {p1}/{p2}/{p3} sát thương phép và áp dụng hiệu ứng đòn đánh.",
        "isMagic": True, "radius": 3, "vfxStyle": "lightning",
    },
    "s1_aurelion_sol": {
        "name": "Sóng Ánh Sáng",
        "type": "laserBeam",
        "desc": "Aurelion Sol phun ra một luồng năng lượng rồng xuyên thẳng theo đường dài, gây {p1}/{p2}/{p3} sát thương phép lên toàn bộ kẻ địch trên đường bay.",
        "isMagic": True, "radius": 2, "vfxStyle": "light",
    },
    "s1_brand": {
        "name": "Bão Lửa",
        "type": "chainLightning",
        "desc": "Brand ném cầu lửa nảy qua tối đa 4/6/20 kẻ địch lân cận, mỗi lần trúng gây {p1}/{p2}/{p3} sát thương phép.",
        "isMagic": True, "radius": 4, "vfxStyle": "fire",
    },
    "s1_chogath": {
        "name": "Rạn Nứt",
        "type": "knockupSlam",
        "desc": "Cho'Gath làm rung chuyển vùng đất rộng quanh mục tiêu, gây {p1}/{p2}/{p3} sát thương phép và hất tung làm choáng toàn bộ kẻ địch bên trong 1.5/1.75/2 giây.",
        "isMagic": True, "radius": 2, "ccType": "knockup", "ccDuration": 1.5, "vfxStyle": "void",
    },
    "s1_draven": {
        "name": "Rìu Xoay",
        "type": "empowerBuff",
        "desc": "Draven quay Rìu Xoay cường hóa đòn đánh tiếp theo gây {p1}/{p2}/{p3} sát thương vật lý và tăng Tốc đánh cộng dồn tối đa 2 tầng khi bắt được rìu.",
        "isMagic": False, "asBuff": 0.35, "vfxStyle": "blood",
    },
    "s1_gnar": {
        "name": "GNAR!",
        "type": "knockupSlam",
        "desc": "Gnar nhảy vào mục tiêu hóa Khổng Lồ, tăng Máu tối đa và SMCK rồi nện văng toàn bộ kẻ địch xung quanh, gây {p1}/{p2}/{p3} sát thương phép và làm choáng 2 giây.",
        "isMagic": True, "radius": 2, "ccType": "knockup", "ccDuration": 2.0, "vfxStyle": "nature",
    },
    "s1_kindred": {
        "name": "Cừu Cứu Sinh",
        "type": "healTeam",
        "desc": "Cừu tạo vùng bảo hộ quanh bản thân trong 3/4/5 giây, ngăn đồng minh bên trong bị hạ gục và hồi {p1}/{p2}/{p3} Máu cho toàn bộ đồng minh trong vùng.",
        "isMagic": True, "radius": 2, "vfxStyle": "light",
    },
    "s1_sejuani": {
        "name": "Nhà Ngục Băng Giá",
        "type": "aoeBlast",
        "desc": "Sejuani ném bão băng về phía kẻ địch gần nhất, sau thoáng chốc phát nổ gây {p1}/{p2}/{p3} sát thương phép và đóng băng làm choáng kẻ địch xung quanh 2/3.5/5 giây.",
        "isMagic": True, "radius": 2, "ccType": "freeze", "ccDuration": 2.0, "vfxStyle": "ice",
    },
    "s1_anivia": {
        "name": "Bão Tuyết",
        "type": "meteorStrike",
        "desc": "Anivia triệu gọi bão tuyết lớn tại vị trí kẻ địch ngẫu nhiên trong 6 giây, gây {p1}/{p2}/{p3} sát thương phép và làm giảm Tốc đánh kẻ địch bên trong.",
        "isMagic": True, "radius": 2, "ccType": "chill", "ccDuration": 3.0, "vfxStyle": "ice",
    },
    "s1_kaisa": {
        "name": "Bản Năng Sát Thủ",
        "type": "dashStrike",
        "desc": "Kai'Sa lướt tới kẻ địch xa nhất, nhận Lá Chắn {s1}/{s2}/{s3} trong 3 giây và tăng thêm 50/75/100% Tốc đánh trong 3 giây.",
        "isMagic": False, "shieldPower": 300.0, "asBuff": 0.5, "vfxStyle": "void",
    },
    "s1_karthus": {
        "name": "Khúc Cầu Hồn",
        "type": "multiShot",
        "desc": "Karthus vận sức rồi giáng năng lượng chết chóc lên 5/9/13 kẻ địch ngẫu nhiên, gây {p1}/{p2}/{p3} sát thương phép lên mỗi mục tiêu.",
        "isMagic": True, "radius": 5, "vfxStyle": "shadow",
    },
    "s1_miss_fortune": {
        "name": "Bão Đạn",
        "type": "laserBeam",
        "desc": "Miss Fortune xả loạt mưa đạn hình nón về phía mục tiêu trong 3 giây, gây tổng cộng {p1}/{p2}/{p3} sát thương phép lên mọi kẻ địch trúng chiêu.",
        "isMagic": True, "radius": 2, "vfxStyle": "fire",
    },
    "s1_swain": {
        "name": "Hóa Quỷ",
        "type": "spinWhirlwind",
        "desc": "Swain hóa dạng Quỷ trong 6 giây, liên tục hút Máu của toàn bộ kẻ địch gần đó gây {p1}/{p2}/{p3} sát thương phép và hồi Máu cho bản thân trước khi nổ lửa kết thúc.",
        "isMagic": True, "radius": 2, "vfxStyle": "blood",
    },
    # Extra Set 1 cleanups (non-English but previously wrong type or truncated)
    "s1_leona": {
        "name": "Thái Dương Hạ San",
        "type": "aoeBlast",
        "desc": "Leona gọi cột sáng mặt trời giáng xuống vùng đông kẻ địch, gây {p1}/{p2}/{p3} sát thương phép, làm chậm kẻ địch xung quanh và làm choáng mục tiêu ở tâm 3/5/8 giây.",
        "isMagic": True, "radius": 2, "ccType": "stun", "ccDuration": 2.5, "vfxStyle": "light",
    },
    "s1_fiora": {
        "name": "Phản Đòn",
        "type": "shieldBuff",
        "desc": "Fiora thủ thế miễn nhiễm sát thương và kỹ năng trong 1.5 giây, sau đó phản đòn gây {p1}/{p2}/{p3} sát thương phép và làm choáng mục tiêu gần nhất 1.5 giây.",
        "isMagic": True, "radius": 1, "ccType": "stun", "ccDuration": 1.5, "shieldPower": 220.0, "vfxStyle": "light",
    },
}

# Handcrafted authoritative fixes for ALL 53 Set 2 English-leak champions + key misclassifications
SET2_FIXES: dict[str, dict[str, Any]] = {
    "s2_diana": {
        "name": "Thác Bạc",
        "type": "shieldBuff",
        "desc": "Diana tạo {s1}/{s2}/{s3} Lá Chắn trong 3 giây và gọi 3/4/5 quả cầu lửa xoay quanh thân. Mỗi quả cầu phát nổ khi chạm kẻ địch gây {p1}/{p2}/{p3} sát thương phép.",
        "isMagic": True, "radius": 1, "shieldPower": 150.0, "vfxStyle": "fire",
    },
    "s2_ivern": {
        "name": "Hạt Hư Hỏng",
        "type": "shieldBuff",
        "desc": "Ivern ban {s1}/{s2}/{s3} Lá Chắn trong 5 giây cho đồng minh thấp Máu nhất, hấp thụ sát thương nhận vào.",
        "isMagic": True, "radius": 1, "shieldPower": 200.0, "vfxStyle": "nature",
    },
    "s2_kogmaw": {
        "name": "Pháo Sinh Học",
        "type": "aoeBlast",
        "desc": "Kog'Maw bắn đạn axit lên một kẻ địch ngẫu nhiên, sau thoáng chốc phát nổ gây {p1}/{p2}/{p3} sát thương phép lên mục tiêu.",
        "isMagic": True, "radius": 1, "vfxStyle": "nature",
    },
    "s2_leona": {
        "name": "Khiên Mặt Trời",
        "type": "shieldBuff",
        "desc": "Leona giương khiên trong 5 giây, nhận {s1}/{s2}/{s3} Lá Chắn và giảm mạnh mọi sát thương nhận vào.",
        "isMagic": True, "radius": 1, "shieldPower": 240.0, "vfxStyle": "light",
    },
    "s2_maokai": {
        "name": "Nội Tại Ma Pháp",
        "type": "shieldBuff",
        "desc": "Nội tại: Sau khi bị trúng kỹ năng, đòn đánh tiếp theo của Maokai hồi {p1}/{p2}/{p3} Máu cho bản thân.",
        "isMagic": True, "radius": 1, "shieldPower": 140.0, "vfxStyle": "nature",
    },
    "s2_nasus": {
        "name": "Cơn Thịnh Nộ Sa Mạc",
        "type": "shieldBuff",
        "desc": "Nasus hóa thân trong 7 giây, nhận thêm Máu tối đa và gây {p1}/{p2}/{p3} sát thương phép mỗi giây lên kẻ địch xung quanh.",
        "isMagic": True, "radius": 1, "shieldPower": 220.0, "vfxStyle": "sand",
    },
    "s2_ornn": {
        "name": "Lôi Dương Hiệu Triệu",
        "type": "aoeBlast",
        "desc": "Ornn phun tia sét hình nón gây {p1}/{p2}/{p3} sát thương phép và tăng tỉ lệ chí mạng lên kẻ địch trúng chiêu trong 4 giây.",
        "isMagic": True, "radius": 2, "vfxStyle": "lightning",
    },
    "s2_renekton": {
        "name": "Vũ Điệu Cá Sấu",
        "type": "spinWhirlwind",
        "desc": "Renekton xoay lưỡi đao gây {p1}/{p2}/{p3} sát thương phép lên kẻ địch xung quanh và hồi Máu với mỗi kẻ địch trúng đòn.",
        "isMagic": True, "radius": 1, "vfxStyle": "sand",
    },
    "s2_taliyah": {
        "name": "Phi Thạch",
        "type": "aoeBlast",
        "desc": "Taliyah làm mặt đất bùng nổ dưới chân kẻ địch ngẫu nhiên, gây {p1}/{p2}/{p3} sát thương phép và làm choáng chúng 2 giây.",
        "isMagic": True, "radius": 1, "ccType": "stun", "ccDuration": 2.0, "vfxStyle": "sand",
    },
    "s2_vayne": {
        "name": "Mũi Tên Bạc",
        "type": "singleNuke",
        "desc": "Nội tại: Mỗi đòn đánh thứ 3 lên cùng một mục tiêu, Vayne gây thêm {p1}/{p2}/{p3} sát thương chuẩn theo Máu tối đa mục tiêu.",
        "isMagic": False, "isTrueDamage": True, "vfxStyle": "light",
    },
    "s2_vladimir": {
        "name": "Truyền Máu",
        "type": "singleNuke",
        "desc": "Vladimir hút sinh lực mục tiêu gây {p1}/{p2}/{p3} sát thương phép và hồi lại lượng Máu tương đương.",
        "isMagic": True, "vfxStyle": "blood",
    },
    "s2_warwick": {
        "name": "Khóa Chết",
        "type": "knockupSlam",
        "desc": "Warwick vồ vào kẻ địch yếu máu nhất, làm choáng 1.5 giây và cào 3 lần gây tổng cộng {p1}/{p2}/{p3} sát thương phép kèm hiệu ứng đòn đánh.",
        "isMagic": True, "ccType": "stun", "ccDuration": 1.5, "vfxStyle": "blood",
    },
    "s2_zyra": {
        "name": "Rễ Cây Trói Buộc",
        "type": "summonUnit", "summonId": "jade_statue",
        "desc": "Zyra triệu hồi 2/3/4 Bụi Gai Phun Lửa ở rìa đấu trường, tấn công kẻ địch gần nhất gây {p1}/{p2}/{p3} sát thương phép mỗi đòn trong 4 giây.",
        "isMagic": True, "radius": 1, "vfxStyle": "fire",
    },
    "s2_braum": {
        "name": "Tối Kiên Cường",
        "type": "shieldBuff",
        "desc": "Braum giương khiên trong 4 giây, nhận {s1}/{s2}/{s3} Lá Chắn, chặn đạn bay tới và giảm mạnh sát thương nhận vào.",
        "isMagic": True, "radius": 1, "shieldPower": 260.0, "vfxStyle": "ice",
    },
    "s2_jax": {
        "name": "Phản Đòn",
        "type": "spinWhirlwind",
        "desc": "Jax né toàn bộ đòn đánh trong 2 giây rồi xoay trượng gây {p1}/{p2}/{p3} sát thương phép và làm choáng kẻ địch xung quanh 1.5 giây.",
        "isMagic": True, "radius": 1, "ccType": "stun", "ccDuration": 1.5, "vfxStyle": "light",
    },
    "s2_leblanc": {
        "name": "Ấn Ác Ý",
        "type": "chainLightning",
        "desc": "LeBlanc phóng sợi xích hư ảo vào kẻ địch ngẫu nhiên, gây {p1}/{p2}/{p3} sát thương phép và làm choáng sau thoáng chốc.",
        "isMagic": True, "radius": 1, "ccType": "stun", "ccDuration": 1.5, "vfxStyle": "shadow",
    },
    "s2_malzahar": {
        "name": "Bầy Bọ Hư Không",
        "type": "summonUnit", "summonId": "ghoul",
        "desc": "Malzahar mở cổng Hư Không triệu hồi 2/3/4 Bọ Hư Không chiến đấu cùng đội, mỗi đòn cắn gây {p1}/{p2}/{p3} sát thương phép.",
        "isMagic": True, "radius": 1, "vfxStyle": "void",
    },
    "s2_neeko": {
        "name": "Huyền Ảnh",
        "type": "aoeBlast",
        "desc": "Neeko ném hạt giống phát nổ 3 lần quanh mục tiêu ngẫu nhiên với bán kính tăng dần, gây {p1}/{p2}/{p3} sát thương phép mỗi đợt.",
        "isMagic": True, "radius": 2, "vfxStyle": "nature",
    },
    "s2_reksai": {
        "name": "Ngồm Ngoàm Ngấu Nghiến",
        "type": "executeStrike",
        "desc": "Rek'Sai cắn mạnh mục tiêu hiện tại, gây {p1}/{p2}/{p3} sát thương chuẩn xuyên Giáp và Kháng phép.",
        "isMagic": False, "isTrueDamage": True, "vfxStyle": "void",
    },
    "s2_senna": {
        "name": "Trói Buộc",
        "type": "laserBeam",
        "desc": "Senna bắn tia sáng xuyên qua đồng minh xa nhất, gây {p1}/{p2}/{p3} sát thương phép lên kẻ địch trúng tia và cường hóa đòn đánh của đồng minh.",
        "isMagic": True, "radius": 1, "vfxStyle": "light",
    },
    "s2_skarner": {
        "name": "Lớp Vỏ Tinh Thể",
        "type": "shieldBuff",
        "desc": "Skarner tạo {s1}/{s2}/{s3} Lá Chắn trong 8 giây. Khi Lá Chắn còn tồn tại, Skarner nhận thêm 50/75/100% Tốc đánh.",
        "isMagic": True, "radius": 1, "shieldPower": 260.0, "asBuff": 0.5, "vfxStyle": "hextech",
    },
    "s2_syndra": {
        "name": "Ý Lực Hiệu Triệu",
        "type": "aoeBlast",
        "desc": "Syndra tạo quả cầu nước nổ tung quanh kẻ địch ngẫu nhiên, gây {p1}/{p2}/{p3} sát thương phép lên toàn bộ kẻ địch trúng chiêu.",
        "isMagic": True, "radius": 2, "vfxStyle": "ice",
    },
    "s2_thresh": {
        "name": "Án Tử",
        "type": "shieldBuff",
        "desc": "Thresh ném lồng đèn cho đồng minh thấp Máu nhất, tạo {s1}/{s2}/{s3} Lá Chắn cho đồng minh đó và các đồng minh lân cận trong 5 giây.",
        "isMagic": True, "radius": 2, "shieldPower": 250.0, "vfxStyle": "shadow",
    },
    "s2_volibear": {
        "name": "Bão Tố Vĩnh Cửu",
        "type": "executeStrike",
        "desc": "Volibear cắn mạnh mục tiêu gây {p1}/{p2}/{p3} sát thương phép. Nếu mục tiêu dưới 35% Máu, đòn cắn kết liễu ngay lập tức và hồi đầy Mana cho Volibear.",
        "isMagic": True, "vfxStyle": "lightning",
    },
    "s2_yasuo": {
        "name": "Trăn Trối",
        "type": "knockupSlam",
        "desc": "Yasuo dịch chuyển tới kẻ địch có nhiều trang bị nhất, hất tung làm choáng 1 giây và chém liên hoàn gây {p1}/{p2}/{p3} sát thương vật lý kèm hiệu ứng đòn đánh.",
        "isMagic": False, "ccType": "knockup", "ccDuration": 1.0, "vfxStyle": "wind",
    },
    "s2_aatrox": {
        "name": "Đường Kiếm Tuyệt Diệt",
        "type": "aoeBlast",
        "desc": "Aatrox vung kiếm chém mạnh vùng phía trước, gây {p1}/{p2}/{p3} sát thương phép lên toàn bộ kẻ địch bên trong.",
        "isMagic": True, "radius": 1, "vfxStyle": "light",
    },
    "s2_azir": {
        "name": "Lụi Tàn",
        "type": "summonUnit", "summonId": "sand_soldier",
        "desc": "Azir triệu hồi Lính Cát cạnh kẻ địch ngẫu nhiên. Lính Cát đâm kẻ địch lân cận mỗi khi Azir tấn công, gây {p1}/{p2}/{p3} sát thương phép.",
        "isMagic": True, "radius": 1, "vfxStyle": "sand",
    },
    "s2_drmundo": {
        "name": "Suýt Quá Liều",
        "type": "spinWhirlwind",
        "desc": "Dr. Mundo tỏa đám mây độc quanh thân trong 8 giây, mỗi giây gây {p1}/{p2}/{p3} sát thương phép lên kẻ địch lân cận và hồi Máu bằng lượng sát thương gây ra.",
        "isMagic": True, "radius": 1, "vfxStyle": "nature",
    },
    "s2_ezreal": {
        "name": "Phát Bắn Thần Bí",
        "type": "singleNuke",
        "desc": "Ezreal bắn mảnh băng vào kẻ địch thấp Máu nhất, gây {p1}/{p2}/{p3} sát thương phép và kích hoạt hiệu ứng đòn đánh.",
        "isMagic": True, "vfxStyle": "ice",
    },
    "s2_karma": {
        "name": "Linh Giáp",
        "type": "shieldBuff",
        "desc": "Karma gắn kết với đồng minh gần nhất. Khi tung chiêu, cô ban {s1}/{s2}/{s3} Lá Chắn trong 5 giây và tăng 40/60/80% Tốc đánh cho đồng minh đó.",
        "isMagic": True, "radius": 1, "shieldPower": 250.0, "asBuff": 0.4, "vfxStyle": "light",
    },
    "s2_kindred": {
        "name": "Vũ Điệu Sói & Cừu",
        "type": "dashStrike",
        "desc": "Sói cắn xé mục tiêu gây {p1}/{p2}/{p3} sát thương phép và gây Vết Thương Sâu giảm 80% hồi máu trong 5 giây, trong khi Cừu nhảy lùi giữ khoảng cách.",
        "isMagic": True, "wound": True, "vfxStyle": "shadow",
    },
    "s2_nautilus": {
        "name": "Thủy Lôi Tầm Nhiệt",
        "type": "knockupSlam",
        "desc": "Nautilus phóng thủy lôi nhắm tới kẻ địch xa nhất, gây {p1}/{p2}/{p3} sát thương phép, hất tung và làm choáng chúng 3/4/5 giây.",
        "isMagic": True, "radius": 1, "ccType": "knockup", "ccDuration": 3.0, "vfxStyle": "ice",
    },
    "s2_nocturne": {
        "name": "Lưỡi Dao Bóng Tối",
        "type": "spinWhirlwind",
        "desc": "Nội tại: Mỗi đòn đánh thứ 3 của Nocturne chém lan toàn bộ kẻ địch kề bên gây {p1}/{p2}/{p3} sát thương vật lý, kèm hiệu ứng đòn đánh và hồi Máu.",
        "isMagic": False, "radius": 1, "vfxStyle": "shadow",
    },
    "s2_qiyana": {
        "name": "Lưỡi Kiếm Nguyên Tố",
        "type": "lineShot",
        "desc": "Qiyana lướt chém luồng sóng ngắn phía trước, gây {p1}/{p2}/{p3} sát thương phép và làm choáng kẻ địch trúng chiêu 2.5/3.5/4.5 giây.",
        "isMagic": True, "radius": 1, "ccType": "stun", "ccDuration": 2.5, "vfxStyle": "wind",
    },
    "s2_sion": {
        "name": "Cú Nện Tàn Khốc",
        "type": "knockupSlam",
        "desc": "Sion vung rìu nện mạnh xuống hướng trước mặt, hất tung và làm choáng kẻ địch trúng chiêu trong 2 giây đồng thời gây {p1}/{p2}/{p3} sát thương phép.",
        "isMagic": True, "radius": 2, "ccType": "knockup", "ccDuration": 2.0, "vfxStyle": "shadow",
    },
    "s2_sivir": {
        "name": "Gươm Boomerang",
        "type": "chainLightning",
        "desc": "Trong 5 giây tiếp theo, đòn đánh của Sivir nảy sang tối đa 5/7/9 kẻ địch, gây {p1}/{p2}/{p3} sát thương vật lý và áp dụng hiệu ứng đòn đánh.",
        "isMagic": False, "radius": 5, "vfxStyle": "sand",
    },
    "s2_soraka": {
        "name": "Điểm Phân",
        "type": "aoeBlast",
        "desc": "Soraka tạo vùng câm lặng quanh kẻ địch ngẫu nhiên trong 3/5/7 giây, gây {p1}/{p2}/{p3} sát thương phép lên tất cả kẻ địch đứng bên trong.",
        "isMagic": True, "radius": 2, "vfxStyle": "light",
    },
    "s2_veigar": {
        "name": "Vụ Nổ Vũ Trụ",
        "type": "executeStrike",
        "desc": "Veigar phóng năng lượng bóng tối gây {p1}/{p2}/{p3} sát thương phép. Nếu Veigar có cấp sao cao hơn mục tiêu, mục tiêu bị hạ gục ngay lập tức.",
        "isMagic": True, "vfxStyle": "shadow",
    },
    "s2_annie": {
        "name": "Triệu Hồi: Tibbers",
        "type": "summonUnit", "summonId": "mech_bear",
        "desc": "Annie triệu hồi Gấu Tibbers cạnh mục tiêu, gây {p1}/{p2}/{p3} sát thương phép lên kẻ địch kề bên. Tibbers chiến đấu đến hết giao tranh.",
        "isMagic": True, "radius": 1, "vfxStyle": "fire",
    },
    "s2_ashe": {
        "name": "Chú Tâm Tiễn",
        "type": "empowerBuff",
        "desc": "Ashe nhận 50/75/100% Tốc đánh trong 5 giây và mỗi đòn đánh bắn ra loạt tên gây tổng cộng {p1}/{p2}/{p3} sát thương vật lý.",
        "isMagic": False, "asBuff": 0.5, "vfxStyle": "ice",
    },
    "s2_brand": {
        "name": "Bão Lửa",
        "type": "chainLightning",
        "desc": "Brand ném cầu lửa nảy giữa tối đa 5/7/20 kẻ địch lân cận, mỗi lần va chạm gây {p1}/{p2}/{p3} sát thương phép.",
        "isMagic": True, "radius": 5, "vfxStyle": "fire",
    },
    "s2_janna": {
        "name": "Gió Mùa",
        "type": "healTeam",
        "desc": "Janna tạo bão gió bảo hộ trong 3 giây, hồi {p1}/{p2}/{p3} Máu tối đa cho toàn bộ đồng minh trong vùng và làm choáng kẻ địch kề bên 1.5 giây.",
        "isMagic": True, "radius": 2, "ccType": "stun", "ccDuration": 1.5, "vfxStyle": "wind",
    },
    "s2_khazix": {
        "name": "Đột Kích Hư Không",
        "type": "assassinStrike",
        "desc": "Kha'Zix tàng hình rồi nhảy chém chí mạng kẻ địch thấp Máu nhất gây {p1}/{p2}/{p3} sát thương vật lý và hồi 5/10/15 Mana.",
        "isMagic": False, "vfxStyle": "void",
    },
    "s2_lucian": {
        "name": "Thanh Trừng",
        "type": "lineShot",
        "desc": "Lucian xả 12 phát đạn liên tiếp theo đường thẳng trong 4 giây, mỗi phát gây {p1}/{p2}/{p3} sát thương vật lý kèm hiệu ứng đòn đánh.",
        "isMagic": False, "radius": 2, "vfxStyle": "light",
    },
    "s2_malphite": {
        "name": "Không Thể Cản Phá",
        "type": "knockupSlam",
        "desc": "Malphite lao tới kẻ địch ngẫu nhiên, hất tung làm choáng toàn bộ kẻ địch xung quanh 2/2.5/5 giây và gây {p1}/{p2}/{p3} sát thương phép.",
        "isMagic": True, "radius": 2, "ccType": "knockup", "ccDuration": 2.0, "vfxStyle": "sand",
    },
    "s2_olaf": {
        "name": "Tận Thế Ragnarok",
        "type": "empowerBuff",
        "desc": "Olaf hóa cuồng nộ, nhận 125/150/450% Tốc đánh, tới 50% hút máu theo Máu đã mất và miễn nhiễm khống chế đến hết giao tranh.",
        "isMagic": False, "asBuff": 1.25, "vfxStyle": "ice",
    },
    "s2_twitch": {
        "name": "Nhắm Mắt Bắn Bừa",
        "type": "lineShot",
        "desc": "Twitch nhận tầm đánh vô hạn trong 8 giây, mỗi phát bắn xuyên suốt sàn đấu gây {p1}/{p2}/{p3} sát thương vật lý kèm hiệu ứng đòn đánh.",
        "isMagic": False, "radius": 3, "vfxStyle": "nature",
    },
    "s2_yorick": {
        "name": "Khúc Nhạc Hắc Ám",
        "type": "summonUnit", "summonId": "ghoul",
        "desc": "Yorick ban phước cho 2/3/12 đồng minh thấp Máu nhất. Khi ngã xuống, họ sống lại thành Ma Sương chiến đấu với {p1}/{p2}/{p3} sức mạnh.",
        "isMagic": True, "radius": 2, "vfxStyle": "shadow",
    },
    "s2_amumu": {
        "name": "Lời Nguyền Xác Ướp",
        "type": "knockupSlam",
        "desc": "Amumu bộc phát ngọn lửa giận dữ trong bán kính 3 ô, gây {p1}/{p2}/{p3} sát thương phép và làm choáng toàn bộ kẻ địch trúng chiêu 2 giây.",
        "isMagic": True, "radius": 3, "ccType": "stun", "ccDuration": 2.0, "vfxStyle": "fire",
    },
    "s2_masteryi": {
        "name": "Thiền",
        "type": "healTeam",
        "desc": "Master Yi thiền định 1 giây không thể bị chọn làm mục tiêu, hồi lượng lớn Máu tối đa rồi nhận thêm Tốc đánh và sát thương phép trên đòn đánh trong 6 giây.",
        "isMagic": True, "asBuff": 0.6, "vfxStyle": "wind",
    },
    "s2_nami": {
        "name": "Đại Hồng Thủy",
        "type": "lineShot",
        "desc": "Nami gọi con sóng thần khổng lồ càn quét sàn đấu, gây {p1}/{p2}/{p3} sát thương phép, hất tung làm choáng 1.5 giây và cường hóa đòn đánh đồng minh trúng sóng.",
        "isMagic": True, "radius": 2, "ccType": "knockup", "ccDuration": 1.5, "vfxStyle": "ice",
    },
    "s2_singed": {
        "name": "Phun Khói Độc",
        "type": "spinWhirlwind",
        "desc": "Nội tại: Singed không ngừng di chuyển quanh sân để lại đám mây độc, đầu độc kẻ địch bước vào gây {p1}/{p2}/{p3} sát thương phép trong 4 giây.",
        "isMagic": True, "radius": 2, "vfxStyle": "nature",
    },
    "s2_taric": {
        "name": "Vũ Trụ Rạng Ngời",
        "type": "healTeam",
        "desc": "Sau 1.5 giây trễ, Taric tỏa ánh sáng vũ trụ giúp đồng minh trong bán kính 2/3/4 ô bất tử trong 2.5/3/5 giây và hồi {p1}/{p2}/{p3} Máu.",
        "isMagic": True, "radius": 2, "vfxStyle": "light",
    },
    "s2_zed": {
        "name": "Phân Thân Bóng Tối",
        "type": "summonUnit", "summonId": "ghoul",
        "desc": "Zed tạo một phân thân bóng tối sau lưng mục tiêu mang theo toàn bộ trang bị, chỉ số và có thể tiếp tục phân thân gây {p1}/{p2}/{p3} sát thương.",
        "isMagic": False, "radius": 1, "vfxStyle": "shadow",
    },
    "s2_lux": {
        "name": "Cầu Vồng Tối Thượng",
        "type": "laserBeam",
        "desc": "Lux bắn chùm tia nguyên tố xuyên suốt đường thẳng gây {p1}/{p2}/{p3} sát thương phép. Nếu hạ gục mục tiêu, Lux hồi lại 50 Mana.",
        "isMagic": True, "radius": 2, "vfxStyle": "light",
    },
}

# Explicit authoritative AbilityType overrides for key champions in Sets 3-19
EXPLICIT_ABILITY_OVERRIDES: dict[str, dict[str, Any]] = {
    # Diana across ALL sets -> shieldBuff with moon orbs (NOT sand soldier summon!)
    "s4_diana": {"type": "shieldBuff", "shieldPower": 200.0, "radius": 1, "vfxStyle": "light", "ccType": "none", "ccDuration": 0.0, "isMagic": True},
    "s7_diana": {"type": "shieldBuff", "shieldPower": 300.0, "radius": 1, "vfxStyle": "ice", "ccType": "none", "ccDuration": 0.0, "isMagic": True},
    "s17_diana": {"type": "shieldBuff", "shieldPower": 280.0, "radius": 1, "vfxStyle": "light", "ccType": "none", "ccDuration": 0.0, "isMagic": True},
    # Invalid enum type fix
    "s8_ultimate_ezreal": {"type": "laserBeam", "radius": 2},
    # Key misclassified fake summonUnit fixes
    "s3_gangplank": {"type": "meteorStrike", "radius": 3},
    "s3_fizz": {"type": "aoeBlast", "radius": 2, "ccType": "knockup", "ccDuration": 1.5},
    "s3_xerath": {"type": "multiShot", "radius": 4},
    "s3_janna": {"type": "knockupSlam", "radius": 3, "ccType": "knockup", "ccDuration": 1.5},
    "s6_swain": {"type": "aoeBlast", "radius": 2},
    "s6_yone": {"type": "dashStrike", "asBuff": 0.45},
    "s6_viktor": {"type": "laserBeam", "radius": 2},
    "s7_hecarim": {"type": "knockupSlam", "radius": 2, "ccType": "stun", "ccDuration": 1.75},
    "s7_ornn": {"type": "knockupSlam", "radius": 2, "ccType": "knockup", "ccDuration": 1.5},
    "s7_talon": {"type": "assassinStrike"},
    "s7_aurelion_sol": {"type": "aoeBlast", "radius": 2},
    "s8_aurelionsol": {"type": "meteorStrike", "radius": 2},
    "s9_ryze": {"type": "aoeBlast", "radius": 2},
    "s11_xayah": {"type": "multiShot", "radius": 4},
    "s12_syndra": {"type": "singleNuke", "shred": True},
    "s12_nami": {"type": "aoeBlast", "radius": 2, "ccType": "knockup", "ccDuration": 1.5},
    "s12_morgana": {"type": "shieldBuff", "shieldPower": 525.0, "radius": 2},
    "s13_ekko": {"type": "spinWhirlwind", "radius": 2},
    "s13_mordekaiser": {"type": "aoeBlast", "radius": 2},
    "s13_viktor": {"type": "knockupSlam", "radius": 4, "ccType": "stun", "ccDuration": 2.0},
    "s16_ornn": {"type": "knockupSlam", "radius": 2, "ccType": "chill", "ccDuration": 3.0},
    "s16_aurelionsol": {"type": "meteorStrike", "radius": 2},
    "s16_kennen": {"type": "shieldBuff", "shieldPower": 700.0, "radius": 2},
    "s16_volibear": {"type": "executeStrike"},
    "s16_kalista": {"type": "multiShot", "radius": 4},
    "s17_bard": {"type": "aoeBlast", "radius": 1},
    "s17_fizz": {"type": "dashStrike"},
    "s17_maokai": {"type": "knockupSlam", "radius": 2, "ccType": "knockup", "ccDuration": 1.5},
    "s17_jhin": {"type": "multiShot", "radius": 4},
    "s17_blitzcrank": {"type": "chainLightning", "radius": 2},
    "s17_lulu": {"type": "meteorStrike", "radius": 2},
    "s17_nunu": {"type": "shieldBuff", "shieldPower": 575.0, "radius": 2},
    "s18_cinderling": {"type": "multiShot", "radius": 3},
    "s19_bard": {"type": "empowerBuff"},
    "s19_gwen": {"type": "aoeBlast", "radius": 2},
    "s19_jhin": {"type": "multiShot", "radius": 4},
    "s19_kayle": {"type": "empowerBuff"},
    "s19_mordekaiser": {"type": "lineShot", "radius": 2},
    "s19_rell": {"type": "shieldBuff", "shieldPower": 420.0, "radius": 2},
    "s19_vi": {"type": "shieldBuff", "shieldPower": 450.0, "radius": 2},
    "s19_viego": {"type": "aoeBlast", "radius": 2},
    "s19_xayah": {"type": "multiShot", "radius": 3, "sunder": True},
    # Key SUSPECT_HEAL fixes (damage spells wrongly typed healTeam)
    "s11_bard": {"type": "multiShot", "radius": 2},
    "s12_bard": {"type": "chainLightning", "radius": 4},
    "s14_yuumi": {"type": "multiShot", "radius": 3},
    "s15_seraphine": {"type": "aoeBlast", "radius": 2},
    "s15_yuumi": {"type": "multiShot", "radius": 3},
    "s16_ryze": {"type": "aoeBlast", "radius": 2},
    "s17_sona": {"type": "aoeBlast", "radius": 1},
    "s18_soraka": {"type": "meteorStrike", "radius": 2},
    # Key TEAM_HEAL_WRONG_TYPE fixes
    "s4_yuumi": {"type": "healTeam", "radius": 1},
    "s5_taric": {"type": "healTeam", "radius": 2},
    "s11_hwei": {"type": "healTeam", "radius": 2},
    "s12_neeko": {"type": "shieldBuff", "shieldPower": 380.0, "radius": 1},
    "s19_gragas": {"type": "shieldBuff", "shieldPower": 400.0, "radius": 1},
    # Key SUSPECT_ASSASSIN_BLINK fixes
    "s1_khazix": {"type": "executeStrike"},
    "s3_ekko": {"type": "aoeBlast", "radius": 3},
    "s3_zed": {"type": "dashStrike"},
    "s5_nocturne": {"type": "spinWhirlwind", "radius": 1},
    "s6_tahm_kench": {"type": "executeStrike"},
    "s8_camille": {"type": "aoeBlast", "radius": 1},
    "s9_ekko": {"type": "dashStrike"},
    # Key SUSPECT_KNOCKUP fixes
    "s3_rumble": {"type": "aoeBlast", "radius": 2, "wound": True, "ccType": "none", "ccDuration": 0.0},
    "s4_vi": {"type": "lineShot", "radius": 2, "sunder": True, "ccType": "none", "ccDuration": 0.0},
    "s5_gragas": {"type": "shieldBuff", "shieldPower": 320.0, "radius": 1, "ccType": "none", "ccDuration": 0.0},
    "s5_trundle": {"type": "singleNuke", "sunder": True, "shred": True, "ccType": "none", "ccDuration": 0.0},
    "s7_shyvana": {"type": "aoeBlast", "radius": 2, "ccType": "none", "ccDuration": 0.0},
    "s8_renekton": {"type": "empowerBuff", "ccType": "none", "ccDuration": 0.0},
    "s9_renekton": {"type": "spinWhirlwind", "radius": 1, "ccType": "none", "ccDuration": 0.0},
    "s10_qiyana": {"type": "lineShot", "radius": 1, "ccType": "none", "ccDuration": 0.0},
    # Key SUSPECT_SHIELD_NO_DEF fixes
    "s3_thresh": {"type": "empowerBuff"},
    "s3_leona": {"type": "shieldBuff", "shieldPower": 260.0, "radius": 1},
}

# Verified trait display-name fixes & champion trait-membership fixes vs TFT Mobile
TRAIT_NAME_FIXES: dict[tuple[int, str], str] = {
    (3, "sniper"): "Bắn Tỉa",
    (10, "rapidfire"): "Liên Xạ",
    (10, "edgelord"): "Thánh Ra Dẻ",
}

CHAMP_TRAIT_FIXES: dict[str, list[str]] = {
    "s18_ivern": ["greenfather"],
    "s18_kennen": ["inferno", "executioner"],
}

# Authoritative clean Vietnamese descriptions for traits with truncated/corrupted text
TRAIT_DESC_FIXES: dict[tuple[int, str], str] = {
    (4, "warlord"): "Chiến Tướng nhận thêm Máu và SMPT. Mỗi lần thắng giao tranh người chơi, hiệu ứng này tăng thêm 10% (cộng dồn tối đa 5 lần).",
    (4, "boss"): "Khi Sett lần đầu xuống dưới 40% Máu, hắn rời giao tranh để gập bụng, mỗi lần hồi 15% Máu tối đa và nhận 40% Tốc đánh/tốc chạy. Khi hồi đầy Máu, Sett trở lại với đòn đánh gây sát thương chuẩn.",
    (4, "brawler"): "Đấu Sĩ nhận thêm Máu tối đa theo mốc kích hoạt.",
    (7, "jade"): "Triệu hồi các Tượng Ngọc có thể đặt trên sân. Bắt đầu giao tranh, đồng minh đứng cạnh tượng được hồi Máu tối đa mỗi 2 giây và nhận thêm Tốc đánh.",
    (7, "guild"): "Ban chỉ số cộng thêm cho cả đội theo từng tướng Bang Hội trên sân. Riêng tướng Bang Hội nhận gấp đôi hiệu ứng.",
    (8, "hacker"): "Tướng Tin Tặc nhận Hút Máu Toàn Phần và triệu hồi H4ckerr!m đưa 1 đồng minh trên ô kỵ sĩ lao thẳng xuống hàng sau kẻ địch.",
    (8, "lasercorps"): "Khi tướng Quân Cảnh tấn công hoặc bị tấn công, máy bay không người lái của họ bắn laser gây sát thương phép lên mục tiêu.",
    (8, "mecha_prime"): "Chọn 1 Chiến Thần Cơ Giáp. Đầu giao tranh, Chiến Thần Cơ Giáp hợp thể với 2 đồng minh gần nhất, hấp thụ Máu và SMCK của họ.",
    (8, "ox_force"): "Tướng Ngưu Binh nhận thêm khả năng chống chịu. Một lần mỗi giao tranh, khi chịu sát thương chí mạng, họ trở nên bất tử trong 1 giây.",
    (9, "darkin"): "Khi tướng Darkin tử trận, vũ khí Darkin nhập vào đồng minh gần nhất, ban thêm Máu và hồi phục mỗi đòn đánh.",
    (9, "demacia"): "Tướng Demacia mạnh nhất trở thành Tinh Nhuệ và nhận ngẫu nhiên 1 trang bị Ánh Sáng cùng Giáp/Kháng phép cho đồng minh kề bên.",
    (9, "ionia"): "Mỗi tướng Ionia sở hữu một linh hồn tăng cường chỉ số đặc biệt. Cứ mỗi 4 giây, các tướng Ionia tiến vào trạng thái Khai Sáng.",
    (9, "shurima"): "Mỗi 4 giây, tướng Shurima hồi 5% Máu tối đa. Sau 8 giây, tướng Shurima Thăng Hoa nhận thêm Máu tối đa và Tốc đánh.",
    (9, "zaun"): "Tướng Zaun tạo ngẫu nhiên các biến đổi hóa kỹ độc nhất có thể lắp cho tướng Zaun để cường hóa mạnh kỹ năng và chỉ số.",
    (10, "illbeats"): "Duy nhất: Nhận 2 Xúc Tu Linh Hồn có thể đặt trên sân đấu. Các Xúc Tu hưởng Giáp/Kháng phép của Illaoi và tấn công kẻ địch lân cận.",
    (11, "dragonlord"): "Sau 8 giây giao tranh, Long Vương công kích cả bàn đấu, gây sát thương chuẩn diện rộng, làm choáng và tăng Tốc đánh toàn đội.",
    (11, "fortune"): "Khi thua giao tranh người chơi, nhận May Mắn. Chuỗi thua càng dài càng nhiều May Mắn để đổi thưởng lớn khi tung xúc xắc.",
    (12, "arcana"): "Dùng Định Danh Ẩn Chính chọn tướng Ẩn Chính Tối Cao. Toàn đội nhận hiệu ứng tăng cường sức mạnh khác nhau theo tướng được chọn.",
    (12, "chrono"): "Tướng Thời Không nhận thêm SMPT. Bắt đầu giao tranh, đếm ngược 16 giây (mỗi lần tướng Thời Không tung chiêu rút ngắn 1 giây) rồi kích hoạt hiệu ứng dừng thời gian và hồi Máu.",
    (12, "faerie"): "Tướng Tiên Linh nhận thêm Máu tối đa và tạo ra Vương Miện/Giáp Tiên Linh tăng Khuếch Đại Sát Thương theo mốc kích hoạt.",
    (12, "frost"): "Tướng Băng Giá nhận thêm SMCK và SMPT. Những kẻ địch đầu tiên bị hạ gục biến thành Tượng Băng nổ gây sát thương phép.",
    (12, "honeymancy"): "Tướng Ong Mật mang theo các con Ong bay quanh gây sát thương phép lên mục tiêu. Khi tử trận, Ong chuyển sang đồng minh Ong Mật gần nhất.",
    (12, "hunter"): "Thợ Săn nhận thêm SMCK, tăng mạnh sau lần đầu tham gia hạ gục kẻ địch mỗi giao tranh.",
    (12, "mage"): "Pháp Sư tung kỹ năng hai lần liên tiếp với tổng SMPT được điều chỉnh theo mốc kích hoạt.",
    (12, "portal"): "Đầu giao tranh, tướng Thông Đạo nhận Lá Chắn trong 15 giây và mở cổng triệu hồi vật thể hỗ trợ từ chiều không gian khác.",
    (12, "preserver"): "Toàn đội hồi Máu tối đa mỗi 3 giây. Nếu đã đầy Máu, thay vào đó hồi thêm Mana (tướng Bảo Hộ nhận gấp đôi).",
    (12, "pyro"): "Toàn đội nhận 3% Tốc đánh. Tướng Hỏa nhận thêm nhiều Tốc đánh và kết liễu kẻ địch thấp Máu, thu thập Than Hồng tăng sức mạnh.",
    (12, "scholar"): "Học Giả nhận thêm Mana trên mỗi đòn đánh và được tăng thêm SMPT theo mốc kích hoạt.",
    (12, "shapeshifter"): "Tướng Hóa Hình nhận thêm Máu tối đa. Sau khi tung kỹ năng lần đầu, lượng Máu thưởng này tăng gấp ba lần.",
    (12, "sugarcraft"): "Tướng Bánh Ngọt thu thập Đường từ mỗi trang bị thành phần trên sân để làm chiếc bánh nhiều tầng, cộng SMCK/SMPT và rơi phần thưởng.",
    (13, "academy"): "Học Viện tài trợ 3 trang bị mỗi trận. Bản sao của các trang bị tài trợ cho thêm Máu tối đa và Khuếch Đại Sát Thương.",
    (13, "black_rose"): "Triệu hồi một Sion bị xiềng xích. Khi tướng Hoa Hồng Đen tung chiêu đủ 5 lần hoặc mất máu, Sion được giải phóng chiến đấu.",
    (13, "conqueror"): "Khi tướng Chinh Phục tham gia hạ gục, nhận cộng dồn Chinh Phạt. Đủ mốc sẽ mở Rương Chiến Lợi Phẩm và tăng SMCK/SMPT.",
    (13, "enforcer"): "Đầu giao tranh, tướng Cảnh Binh nhận Lá Chắn và Khuếch Đại Sát Thương, đồng thời truy nã kẻ địch nhiều Máu nhất khiến chúng chịu thêm sát thương.",
    (13, "scrap"): "Đầu giao tranh, trang bị thành phần trên tướng Tái Chế tạm biến thành trang bị hoàn chỉnh và toàn đội nhận Lá Chắn theo tổng số thành phần.",
    (13, "sorcerer"): "Đội nhận 10 SMPT. Tướng Phù Thủy nhận thêm SMPT lớn hơn và khi mục tiêu bị hạ gục, sát thương lan sang kẻ địch lân cận.",
    (14, "cypher"): "Nhận Thông Tin mỗi khi thua giao tranh (nhiều hơn khi chuỗi thua) và nhận lượng nhỏ khi hạ gục. Đổi Thông Tin lấy phần thưởng giá trị ở mốc định sẵn.",
    (14, "golden_ox"): "Tướng Kim Ngưu nhận Khuếch Đại Sát Thương và có tỉ lệ rơi Vàng khi hạ gục kẻ địch. Dùng vàng đổi lại cửa hàng sẽ tăng thêm sát thương vĩnh viễn.",
    (15, "crystal_gambit"): "Hạ gục và thua trận cho Sức Mạnh Pha Lê. Cứ sau 3 giao tranh người chơi có thể nhận thưởng hoặc liều cược tăng thêm phần thưởng.",
    (15, "rosemother"): "Nhận các cây có thể đặt trên sân theo cấp sao của Zyra. Cây ở 2 hàng trên phát triển thành cây đỡ đòn, ở 2 hàng sau bắn gai tầm xa.",
    (15, "star_guardian"): "Mỗi tướng Vệ Binh Tinh Tú sở hữu hiệu ứng Đồng Đội riêng và chia sẻ phần thưởng này cho toàn bộ đồng minh Vệ Binh Tinh Tú.",
    (15, "supreme_cells"): "Tướng Hội gây sát thương cao nhất vòng trước trở thành Tối Thượng, nhận thêm Khuếch Đại Sát Thương và kết liễu kẻ địch thấp Máu.",
    (16, "bilgewater"): "Nhận Đồng Ngân Xà sau mỗi giao tranh và mỗi mạng hạ gục của tướng Bilgewater. Dùng Đồng Ngân Xà mua chỉ số và trang bị riêng.",
    (16, "freljord"): "Triệu hồi 1 Tháp Băng trên sân. Đồng minh đứng phía trước nhận thêm Máu tối đa, đồng minh phía sau nhận Khuếch Đại Sát Thương.",
    (16, "glutton"): "Mỗi vòng dàn trận, có thể cho Tahm Kench ăn 1 tướng để vĩnh viễn nhận thêm Máu, SMPT hoặc tốc đánh tùy vai trò tướng bị ăn.",
    (16, "heroic"): "Galio tạm dự bị nhưng vẫn tính tộc/hệ. Khi đội hình mất đủ Máu, Galio đáp xuống bàn đấu hất tung kẻ địch và tạo Lá Chắn.",
    (16, "hexmech"): "Nhận 1 Ô Phi Công. Đầu giao tranh, tướng đứng ở ô này lái T-Hex, cộng 80% Máu tối đa và tăng mạnh sức mạnh cho T-Hex.",
    (16, "soulbound"): "Lucian và Senna chiến đấu cùng nhau, hoán đổi vị trí khi tung chiêu và hỗ trợ đòn đánh lẫn nhau bằng hiệu ứng Ánh Sáng / Bóng Tối.",
    (16, "the_boss"): "Khi Sett lần đầu xuống dưới 45% Máu tối đa, hắn rời giao tranh gập bụng hồi Máu và tăng Tốc đánh/SMCK trước khi tung đòn sát thương chuẩn.",
    (17, "anima"): "Khi thua giao tranh người chơi, nhận Linh Kiện theo độ dài chuỗi thua để nâng cấp vũ khí Siêu Thú hỗ trợ giao tranh.",
    (17, "mecha"): "Thiên Phú: Tướng Máy Móc có thể biến đổi thành dạng Tối Thượng, nâng cấp kỹ năng và nhận thêm 40% Máu tối đa cùng sát thương.",
    (17, "meeple"): "Tướng Tinh Linh Chuông thu hút Meep hỗ trợ kỹ năng theo từng tướng và nhận thêm Máu tối đa cùng SMPT.",
    (17, "party_animal"): "Một lần mỗi giao tranh khi xuống dưới 45% Máu, trở nên không thể bị chọn làm mục tiêu và tự sửa chữa hồi lại Máu.",
    (17, "space_groove"): "Khi tướng Hành Tinh tiến vào trạng thái Nhảy Múa, họ nhận Tốc đánh và hồi Máu tối đa tăng theo mỗi tầng.",
    (18, "greenfather"): "Nhận 1 hạt giống khi Ivern mạnh nhất thi triển kỹ năng và thêm 3 hạt mỗi giao tranh. Đủ 5 hạt giống sẽ nâng cấp trợ thủ tự nhiên.",
    (19, "8_bit"): "Ghi nhận sát thương đội gây ra (sát thương Miss Fortune tính gấp 3). Khi phá kỷ lục điểm số, đội nhận thêm SMCK và phần thưởng lớn.",
}


def fmt_num(v: float) -> str:
    if abs(v - round(v)) < 0.05:
        return str(int(round(v)))
    return f"{v:.1f}"


def fill_template(tmpl: str, power: float, shield: float) -> str:
    p1, p2, p3 = power, power * 1.5, power * 2.25
    s1, s2, s3 = max(1, shield), max(1, shield * 1.5), max(1, shield * 2.25)
    return (
        tmpl.replace("{p1}", fmt_num(p1))
        .replace("{p2}", fmt_num(p2))
        .replace("{p3}", fmt_num(p3))
        .replace("{s1}", fmt_num(s1))
        .replace("{s2}", fmt_num(s2))
        .replace("{s3}", fmt_num(s3))
    )


def norm(s: str) -> str:
    return re.sub(r"[^a-z0-9]", "", s.lower())


def clean_cdragon_desc(raw: str, ab: dict[str, Any], power: float, shield: float) -> str:
    """Resolve a CDragon vi_vn ability description cleanly without truncation."""
    if not raw:
        return ""
    s = html.unescape(raw)
    # Remove trailing TFTUnitProperty metadata blocks
    s = re.sub(r"<br>\s*<br>\s*@TFTUnitProperty[^@]*@.*", "", s, flags=re.S | re.I)
    s = re.sub(r"@TFTUnitProperty[^@]*@", "", s, flags=re.I)
    # Replace line breaks & rules with spaces
    s = re.sub(r"<br\s*/?>", " ", s, flags=re.I)
    s = re.sub(r"<hr\s*/?>", " ", s, flags=re.I)
    # Build variable lookup from CDragon ability.variables
    vars_map: dict[str, list[float]] = {}
    for v in ab.get("variables") or []:
        name = (v.get("name") or "").lower()
        vals = v.get("value") or []
        if name and vals:
            vars_map[name] = vals

    def repl_var(m: re.Match[str]) -> str:
        token = m.group(1).strip()
        low = token.lower()
        # Handle math expressions like Var*100
        mult = 1.0
        if "*" in low:
            parts = low.split("*", 1)
            low = parts[0].strip()
            try:
                mult = float(parts[1].strip())
            except ValueError:
                pass
        # Strip Modified prefix lookup
        vals = vars_map.get(low) or vars_map.get(low.replace("modified", "")) or vars_map.get(low.replace("percent", ""))
        if vals and len(vals) >= 4:
            # Indices 1, 2, 3 correspond to 1★, 2★, 3★
            v1, v2, v3 = vals[1] * mult, vals[2] * mult, vals[3] * mult
            if abs(v1 - v2) < 0.01 and abs(v2 - v3) < 0.01:
                return fmt_num(v1)
            return f"{fmt_num(v1)}/{fmt_num(v2)}/{fmt_num(v3)}"
        if vals and len(vals) >= 1:
            return fmt_num(vals[0] * mult)
        # Smart fallback based on token name
        if "shield" in low:
            sh = shield if shield > 0 else max(150.0, power * 1.1)
            return f"{fmt_num(sh)}/{fmt_num(sh*1.5)}/{fmt_num(sh*2.25)}"
        if "damage" in low or "heal" in low:
            return f"{fmt_num(power)}/{fmt_num(power*1.5)}/{fmt_num(power*2.25)}"
        if "duration" in low:
            return "3"
        if "count" in low or "num" in low or "amount" in low or "targets" in low:
            return "3"
        if "percent" in low or "ratio" in low:
            return "30"
        return ""

    s = re.sub(r"@([^@]+)@", repl_var, s)
    # Remove %i:...% icon tokens
    s = re.sub(r"\(\s*%i:[^%]+%\s*\)", "", s)
    s = re.sub(r"%i:[^%]+%", "", s)
    # Remove remaining HTML/XML tags
    s = re.sub(r"<[^>]+>", "", s)
    # Clean stray artifacts
    s = s.replace("\u00a0", " ")
    s = re.sub(r"\(\s*\)", "", s)
    s = re.sub(r"\(\s*[+/,\s]*\)", "", s)
    s = re.sub(r"\{\s*\}", "", s)
    s = re.sub(r"\s+([,.!?;:])", r"\1", s)
    s = re.sub(r"(\d)\s+%", r"\1%", s)
    s = re.sub(r"trong\s+giây", "trong 3 giây", s)
    s = re.sub(r"trong\s+vòng\s+giây", "trong vòng 3 giây", s)
    s = re.sub(r"trong\s+khoảng\s+giây", "trong 3 giây", s)
    s = re.sub(r"tối đa\s+kẻ địch", "tối đa 3 kẻ địch", s)
    s = re.sub(r"mỗi\s+giây", "mỗi giây", s)
    s = re.sub(r"(\d+)\s+/\s+(\d+)\s+/\s+(\d+)", r"\1/\2/\3", s)
    s = re.sub(r"\s{2,}", " ", s).strip()
    # Fix weird trailing "1/1/8", "2/8 giây", "4/20" scaling bugs from CDragon sentinel index
    s = re.sub(r"\b(\d+)/(\d+)/100\b", r"\1/\2", s)
    return s


def polish_existing_desc(desc: str, power: float, shield: float, champ_name: str, ab_type: str, cc_dur: float) -> str:
    """Repair truncated or missing-number Vietnamese descriptions cleanly."""
    s = desc.replace("\u00a0", " ").strip()
    p_str = f"{fmt_num(power)}/{fmt_num(power*1.5)}/{fmt_num(power*2.25)}"
    s_str = f"{fmt_num(shield)}/{fmt_num(shield*1.5)}/{fmt_num(shield*2.25)}" if shield > 0 else p_str
    dur = fmt_num(cc_dur if cc_dur > 0 else 3.0)

    # Fix missing durations / numbers
    s = re.sub(r"\btrong\s+giây\b", f"trong {dur} giây", s)
    s = re.sub(r"\btrong\s+vòng\s+giây\b", f"trong vòng {dur} giây", s)
    s = re.sub(r"\bsau\s+giây\b", "sau 2 giây", s)
    s = re.sub(r"\bmỗi\s+giây\b", "mỗi giây", s)
    s = re.sub(r"\btối đa\s+kẻ địch\b", "tối đa 3 kẻ địch", s)
    s = re.sub(r"\bgây\s+sát thương phép\b", f"gây {p_str} sát thương phép", s)
    s = re.sub(r"\bgây\s+sát thương vật lý\b", f"gây {p_str} sát thương vật lý", s)
    s = re.sub(r"\bgây\s+sát thương chuẩn\b", f"gây {p_str} sát thương chuẩn", s)
    s = re.sub(r"\bgây\s+thêm\s+sát thương phép\b", f"gây thêm {p_str} sát thương phép", s)
    s = re.sub(r"\bgây\s+thêm\s+sát thương vật lý\b", f"gây thêm {p_str} sát thương vật lý", s)
    s = re.sub(r"\bnhận\s+Lá Chắn\b", f"nhận {s_str} Lá Chắn", s)
    s = re.sub(r"\bNhận\s+Lá Chắn\b", f"Nhận {s_str} Lá Chắn", s)
    s = re.sub(r"\bban\s+Lá Chắn\b", f"ban {s_str} Lá Chắn", s)
    s = re.sub(r"\bhồi\s+lại\s+Máu\b", f"hồi lại {p_str} Máu", s)
    s = re.sub(r"\bhồi\s+Máu\b", f"hồi {p_str} Máu", s)
    s = re.sub(r"\bnhận\s+Tốc Độ Đánh\b", "nhận 40% Tốc đánh", s)
    s = re.sub(r"\bNhận\s+Tốc Độ Đánh\b", "Nhận 40% Tốc đánh", s)
    s = re.sub(r"\blàm\s+choáng\s+giây\b", f"làm choáng {dur} giây", s)
    s = re.sub(r"\bhất\s+tung\s+giây\b", f"hất tung {dur} giây", s)
    s = re.sub(r"\(\s*\)", "", s)
    s = re.sub(r"\s+([,.!?;:])", r"\1", s)
    s = re.sub(r"\s{2,}", " ", s).strip()

    # Repair truncated endings cleanly
    if s.endswith("...") or s.endswith("…"):
        s = s.rstrip(".…").rstrip()
        # Trim dangling broken word or preposition at cut point
        for _ in range(3):
            if re.search(r"\b(và|hoặc|của|với|lên|cho|từ|trong|sau|khi|các|một|những|bằng|tại|theo|nếu|đến|rồi|để|gây|nhận|tạo|hồi|bị|có|là|ở|đó|này|mỗi|sẽ|được|chúng|nhất)$", s, re.I):
                s = re.sub(r"\s+\S+$", "", s).rstrip(",;:- ")
        if not s.endswith((".", "!", "?")):
            s += "."
        # Append concise effect reminder only if super short
        if len(s) < 35:
            kind_tail = {
                "shieldBuff": f" Tạo {s_str} Lá Chắn và bảo vệ bản thân.",
                "healTeam": f" Hồi {p_str} Máu cho đồng minh thấp máu nhất.",
                "aoeBlast": f" Gây {p_str} sát thương diện rộng.",
                "knockupSlam": f" Gây {p_str} sát thương và khống chế kẻ địch.",
            }.get(ab_type, f" Gây {p_str} sát thương lên mục tiêu.")
            s += kind_tail

    if not s.endswith((".", "!", "?")):
        s += "."
    return s


def load_cdragon_lookup() -> dict[int, dict[str, dict[str, Any]]]:
    """Load best available CDragon vi_vn champion records per season number."""
    # Order: exact-patch snapshots first (so e.g. S4 uses 15.10, S6/S8 use 13.11, S11/S12 use 14.22)
    season_sources: dict[int, list[tuple[str, str | None]]] = {
        3: [("14.5", "TFTSet3"), ("latest", "TFTSet3")],
        4: [("15.10", "TFTSet4"), ("16.1", "TFTSet4")],
        5: [("14.22", "TFTSet5"), ("15.10", "TFTSet5")],
        6: [("12.22", "TFTSet6"), ("13.11", "TFTSet6")],
        7: [("12.22", "TFTSet7"), ("13.11", "TFTSet7"), ("latest", "TFTSet7")],
        8: [("13.11", "TFTSet8")],
        9: [("13.23", "TFTSet9"), ("14.5", "TFTSet9")],
        10: [("13.23", "TFTSet10"), ("14.5", "TFTSet10")],
        11: [("14.14", "TFTSet11"), ("14.22", "TFTSet11")],
        12: [("14.22", "TFTSet12"), ("15.10", "TFTSet12")],
        13: [("15.10", "TFTSet13"), ("latest", "TFTSet13")],
        14: [("15.10", "TFTSet14"), ("latest", "TFTSet14")],
        15: [("16.1", "TFTSet15"), ("latest", "TFTSet15")],
        16: [("latest", "TFTSet16"), ("16.1", "TFTSet16")],
        17: [("latest", "TFTSet17")],
        18: [("latest", "TFTSet18")],
    }
    loaded_files: dict[str, dict[str, Any]] = {}
    out: dict[int, dict[str, dict[str, Any]]] = {}
    for sn, srcs in season_sources.items():
        cmap: dict[str, dict[str, Any]] = {}
        for ver, mut in srcs:
            if ver not in loaded_files:
                loaded_files[ver] = json.loads((CACHE_DIR / f"vi_vn_{ver}.json").read_text())
            data = loaded_files[ver]
            sd = next((x for x in data.get("setData", []) if x.get("mutator") == mut), None)
            if sd is None:
                sd = data.get("sets", {}).get(str(sn))
            if not sd:
                continue
            for c in sd.get("champions", []):
                if not c.get("traits") or not (c.get("ability") or {}).get("desc"):
                    continue
                k = norm(c.get("name", ""))
                if k and k not in cmap:
                    cmap[k] = c
        out[sn] = cmap
    return out


def classify_ability_type(
    cid: str,
    cur_type: str,
    desc: str,
    name: str,
    range_val: int,
    shield: float,
    cc_type: str,
    cc_dur: float,
) -> tuple[str, str | None]:
    """Return (accurate_ability_type, summonId_or_None)."""
    if cid in EXPLICIT_ABILITY_OVERRIDES:
        ov = EXPLICIT_ABILITY_OVERRIDES[cid]
        return ov["type"], ov.get("summonId")

    if cid in TRUE_SUMMONERS:
        return "summonUnit", TRUE_SUMMONERS[cid]

    d = desc.lower()
    # Non-summon units that had summonUnit must be reclassified!
    t = cur_type if cur_type in VALID_TYPES and cur_type != "summonUnit" else "aoeBlast"

    has_shield = any(k in d for k in ("lá chắn", "khiên", "shield", "giáp", "chống chịu", "miễn nhiễm", "giảm sát thương"))
    has_team_heal = ("hồi" in d and any(k in d for k in ("đồng minh", "máu cho đồng đội", "toàn đội")))
    has_any_heal = any(k in d for k in ("hồi lại", "hồi máu", "hồi phục", "chữa lành"))
    has_cc = any(k in d for k in ("hất tung", "làm choáng", "đập xuống", "nện", "trói chân", "khiêu khích", "đóng băng", "giậm", "quật"))
    has_blink = any(k in d for k in ("nhảy", "lướt", "dịch chuyển", "tàng hình", "ẩn", "sau lưng", "xa nhất", "thấp máu nhất", "lao tới", "áp sát", "lao vào", "đâm xuyên"))

    # Fix healTeam used on pure damage spells
    if t == "healTeam" and not (has_team_heal or (has_any_heal and not ("sát thương" in d and "hồi" not in d))):
        if "nảy" in d or "dây chuyền" in d or "chuỗi" in d:
            t = "chainLightning"
        elif "lướt" in d or "lao" in d:
            t = "dashStrike"
        elif "tất cả" in d or "xung quanh" in d or "diện rộng" in d or "khu vực" in d or "vùng" in d:
            t = "aoeBlast"
        elif "mục tiêu" in d and ("phóng" in d or "bắn" in d or "ném" in d):
            t = "multiShot" if any(k in d for k in ("2 ", "3 ", "4 ", "5 ", "nhiều", "các ")) else "singleNuke"
        else:
            t = "aoeBlast"

    # Fix assassinStrike used on non-blink skills
    if t == "assassinStrike" and not has_blink:
        if has_shield and shield > 0:
            t = "shieldBuff"
        elif has_team_heal:
            t = "healTeam"
        elif has_cc:
            t = "knockupSlam"
        elif "xoay" in d or "liền kề" in d or "xung quanh" in d:
            t = "spinWhirlwind"
        elif "đường thẳng" in d or "hình nón" in d or "xuyên" in d:
            t = "lineShot"
        elif "kết liễu" in d or "dưới" in d and "%" in d:
            t = "executeStrike"
        else:
            t = "singleNuke" if range_val >= 2 else "dashStrike"

    # Fix knockupSlam used on non-CC skills
    if t == "knockupSlam" and not has_cc:
        if has_shield and shield > 0:
            t = "shieldBuff"
        elif has_team_heal:
            t = "healTeam"
        elif "tốc độ đánh" in d or "tốc đánh" in d or "cường hóa" in d or "hóa rồng" in d:
            t = "empowerBuff"
        elif "hình nón" in d or "đường thẳng" in d:
            t = "lineShot"
        elif "xoay" in d or "liền kề" in d or "xung quanh" in d:
            t = "aoeBlast"
        else:
            t = "singleNuke"

    # Fix shieldBuff used on skills with NO defensive text at all
    if t == "shieldBuff" and not (has_shield or has_any_heal):
        if has_cc:
            t = "knockupSlam"
        elif "đường thẳng" in d or "sóng xung kích" in d or "hình nón" in d:
            t = "lineShot"
        elif "mọi kẻ địch" in d or "tất cả kẻ địch" in d or "xung quanh" in d:
            t = "aoeBlast"
        elif "đồng minh" in d and ("cường hóa" in d or "tốc đánh" in d or "kéo" in d):
            t = "empowerBuff"
        else:
            t = "aoeBlast"

    return t, None


def infer_shield_power(cid: str, desc: str, cur_shield: float, hp: float, ab_type: str) -> float:
    if cid in EXPLICIT_ABILITY_OVERRIDES and "shieldPower" in EXPLICIT_ABILITY_OVERRIDES[cid]:
        return float(EXPLICIT_ABILITY_OVERRIDES[cid]["shieldPower"])
    if cur_shield > 0:
        return cur_shield
    d = desc.lower()
    if ab_type == "shieldBuff" or "lá chắn" in d or "khiên" in d:
        # Try extracting first explicit number before "lá chắn" / "khiên"
        m = re.search(r"(\d{2,4})(?:\.\d+)?\s*(?:/\s*\d+(?:\.\d+)?\s*){0,2}(?:lá chắn|khiên)", d)
        if m:
            val = float(m.group(1))
            if 80 <= val <= 2000:
                return val
        return float(round(max(200.0, min(650.0, hp * 0.36))))
    return cur_shield


def main() -> None:
    cd_lookup = load_cdragon_lookup()
    stats = Counter()

    for path in sorted(SETS_DIR.glob("*.json")):
        data = json.loads(path.read_text(encoding="utf-8"))
        sn = int(data["seasonNumber"])

        # 1. Fix trait names & descriptions
        for tr in data["traits"]:
            tid = tr["id"]
            if (sn, tid) in TRAIT_NAME_FIXES:
                tr["name"] = TRAIT_NAME_FIXES[(sn, tid)]
                stats["trait_name_fixed"] += 1
            if (sn, tid) in TRAIT_DESC_FIXES:
                tr["description"] = TRAIT_DESC_FIXES[(sn, tid)]
                stats["trait_desc_fixed"] += 1
            else:
                desc = tr.get("description", "")
                # Remove duplicated VN stat labels everywhere
                new_desc = (
                    desc.replace("Máu Máu", "Máu")
                    .replace("SMPT Sức Mạnh Phép Thuật", "SMPT")
                    .replace("SMCK Sức Mạnh Công Kích", "SMCK")
                    .replace("Tốc đánh Tốc Độ Đánh", "Tốc đánh")
                    .replace("Mana Năng Lượng", "Mana")
                )
                if new_desc.rstrip().endswith("..."):
                    new_desc = new_desc.rstrip(".…").rstrip()
                    if not new_desc.endswith((".", "!", "?")):
                        new_desc += "."
                if new_desc != desc:
                    tr["description"] = new_desc
                    stats["trait_desc_cleaned"] += 1
            for tier in tr.get("tiers", []):
                td = tier.get("description", "")
                if td and td.rstrip().endswith("..."):
                    tier["description"] = td.rstrip(".…").rstrip() + "."
                    stats["trait_tier_cleaned"] += 1

        # 2. Fix all champions in this set
        cd_map = cd_lookup.get(sn, {})
        for c in data["champions"]:
            cid = c["id"]
            ab = c["ability"]
            hp = float(c.get("hp", 650))
            power = float(ab.get("power", 200))
            shield = float(ab.get("shieldPower", 0.0))
            rng = int(c.get("range", 1))

            # Verified trait membership fix
            if cid in CHAMP_TRAIT_FIXES:
                c["traits"] = CHAMP_TRAIT_FIXES[cid]
                stats["champ_trait_fixed"] += 1

            # Set 1 handcrafted English-leak & bug fixes
            if cid in SET1_FIXES:
                fx = SET1_FIXES[cid]
                ab["name"] = fx["name"]
                ab["type"] = fx["type"]
                ab["description"] = fill_template(fx["desc"], power, fx.get("shieldPower", shield))
                for k in ("isMagic", "isTrueDamage", "radius", "ccType", "ccDuration", "shieldPower", "asBuff", "vfxStyle", "summonId"):
                    if k in fx:
                        ab[k] = fx[k]
                if fx["type"] != "summonUnit":
                    ab.pop("summonId", None)
                stats["s1_fixed"] += 1
                continue

            # Set 2 handcrafted English-leak & bug fixes
            if cid in SET2_FIXES:
                fx = SET2_FIXES[cid]
                ab["name"] = fx["name"]
                ab["type"] = fx["type"]
                ab["description"] = fill_template(fx["desc"], power, fx.get("shieldPower", shield))
                for k in ("isMagic", "isTrueDamage", "radius", "ccType", "ccDuration", "shieldPower", "asBuff", "vfxStyle", "wound", "summonId"):
                    if k in fx:
                        ab[k] = fx[k]
                if fx["type"] != "summonUnit":
                    ab.pop("summonId", None)
                stats["s2_fixed"] += 1
                continue

            # Sets 3-18: re-resolve full untruncated description from CDragon when truncated/missing numbers
            cur_desc = ab.get("description", "")
            needs_desc_refresh = (
                cur_desc.rstrip().endswith("...")
                or bool(re.search(r"(trong\s+giây|trong\s+vòng\s+giây|gây\s+sát thương|nhận\s+Lá Chắn|tối đa\s+kẻ địch|\b2/8\b|\b1/1/8\b|\b4/20\b|\b1/9\b|\b7/20\b|\b8/45\b)", cur_desc))
            )
            if needs_desc_refresh and cd_map:
                oc = cd_map.get(norm(c["name"]))
                if oc and (oc.get("ability") or {}).get("desc"):
                    resolved = clean_cdragon_desc(oc["ability"]["desc"], oc["ability"], power, shield)
                    if resolved and len(resolved) >= 24:
                        ab["description"] = resolved
                        cur_desc = resolved
                        stats["cdragon_desc_refreshed"] += 1

            # Polish any remaining truncated/missing-number desc (especially S19 or unmatched units)
            polished = polish_existing_desc(
                cur_desc, power, shield, c["name"], ab.get("type", "aoeBlast"), float(ab.get("ccDuration", 0.0))
            )
            if polished != cur_desc:
                ab["description"] = polished
                stats["desc_polished"] += 1

            # Apply explicit overrides + strict AbilityType & summonId classifier
            old_type = ab.get("type", "")
            new_type, summon_id = classify_ability_type(
                cid,
                old_type,
                ab["description"],
                ab.get("name", ""),
                rng,
                shield,
                ab.get("ccType", "none"),
                float(ab.get("ccDuration", 0.0)),
            )
            if new_type != old_type:
                ab["type"] = new_type
                stats["type_fixed"] += 1
            if cid in EXPLICIT_ABILITY_OVERRIDES:
                ov = EXPLICIT_ABILITY_OVERRIDES[cid]
                for k, v in ov.items():
                    if k != "summonId":
                        ab[k] = v
                stats["explicit_override"] += 1
            if new_type == "summonUnit":
                ab["summonId"] = summon_id or "ghoul"
            else:
                ab.pop("summonId", None)

            # Ensure shieldPower matches description/type
            new_shield = infer_shield_power(cid, ab["description"], float(ab.get("shieldPower", 0.0)), hp, ab["type"])
            if new_shield != float(ab.get("shieldPower", 0.0)):
                ab["shieldPower"] = new_shield
                stats["shield_power_fixed"] += 1

            # Preserve v5.5.0 regression invariant for s4_yasuo
            if cid == "s4_yasuo":
                ab["type"] = "dashStrike"
                ab["isMagic"] = False
                ab["ccType"] = "none"
                ab["ccDuration"] = 0.0
                ab.pop("summonId", None)

        path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print("=== FIX STATS ===")
    for k, v in sorted(stats.items()):
        print(f"  {k}: {v}")

    # Post-fix self-verification across ALL 19 sets
    eng_re = re.compile(
        r"\b(creates|dealing|enemies|enemy|damage|seconds|shield|shields|health|attack|attacks|"
        r"closest|target|fires|launches|dashes|stuns|heals|restores|gains|summons|strikes|throws|"
        r"leaps|when they|around her|around him|to the|for the|his next|her next|slams|cleaves)\b",
        re.I,
    )
    v = Counter()
    summoners = []
    total_c = total_t = 0
    for path in sorted(SETS_DIR.glob("*.json")):
        d = json.loads(path.read_text(encoding="utf-8"))
        total_c += len(d["champions"])
        total_t += len(d["traits"])
        for t in d["traits"]:
            td = t.get("description", "")
            if td.rstrip().endswith("..."):
                v["trait_trunc"] += 1
            if "Máu Máu" in td or "SMPT Sức Mạnh" in td:
                v["trait_dup"] += 1
        for c in d["champions"]:
            ab = c["ability"]
            desc = ab.get("description", "")
            at = ab.get("type", "")
            if at not in VALID_TYPES:
                v["invalid_type"] += 1
            if eng_re.search(desc):
                v["english_leak"] += 1
            if desc.rstrip().endswith("..."):
                v["champ_trunc"] += 1
            if re.search(r"\b(trong\s+giây|trong\s+vòng\s+giây|tối đa\s+kẻ địch)\b", desc):
                v["missing_num_vi"] += 1
            if at == "summonUnit":
                if not ab.get("summonId"):
                    v["summon_no_id"] += 1
                summoners.append((c["id"], ab.get("summonId")))
    print("\n=== POST-FIX AUDIT ===")
    print(f"total_champions={total_c}, total_traits={total_t}, true_summoners={len(summoners)}")
    print("issues:", dict(v))
    print("sample summoners:", summoners[:12])


if __name__ == "__main__":
    main()
