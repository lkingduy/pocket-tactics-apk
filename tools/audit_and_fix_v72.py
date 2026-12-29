#!/usr/bin/env python3
"""Idempotent v7.2.0 audit and repair script across all 19 TFT set JSON files."""

import glob
import json
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SETS_DIR = ROOT / "assets" / "sets"

FALSE_POSITIVE_HEAL_PATTERNS = (
    "giảm hồi máu",
    "ngăn hồi máu",
    "chặn hồi máu",
    "vết thương sâu",
    "hồi mana",
    "hồi năng lượng",
    "hồi lại năng lượng",
    "hồi chiêu",
    "hồi lại mana",
)

HEAL_REGEX = re.compile(
    r"(?<!triệu\s)\bhồi(?:\s+lại)?\s+(?:lượng\s+|thêm\s+)?(?:[\d.,/\s%]+)?(?:điểm\s+)?máu\b"
    r"|\bhồi\s+máu\b|\bhút\s+máu\b|\btự\s+hồi\s+máu\b|\bhồi\s+phục\s+(?:[\d.,/\s%]+)?máu\b"
)

CC_FIXES = {
    "s1_camille": ("stun", 2.5),
    "s2_soraka": ("chill", 3.0),
    "s6_janna": ("knockup", 1.5),
    "s7_shyvana": ("knockup", 1.5),
    "s16_lux": ("stun", 1.5),
}

IS_MAGIC_FIXES = {
    "s10_garen": False,
    "s13_steb": True,
    "s13_kogmaw": True,
    "s16_nautilus": True,
    "s16_taric": True,
    "s16_chogath": True,
    "s16_xerath": True,
}

TRUE_DMG_FIXES = {
    "s16_vayne",
    "s16_aurelionsol",
    "s16_ryze",
    "s16_yunara",
}

SUNDER_FIXES = {
    "s14_jhin",
    "s16_aatrox",
    "s19_lux",
}

EMPOWER_AS_FIXES = {
    "s3_thresh": 0.30,
    "s8_renekton": 0.35,
    "s19_bard": 0.35,
}

TRAIT_FIXES = {
    (3, "starship"): {"mechanicKey": "starship"},
    (5, "ironclad"): {"mechanicKey": None, "atom": "stat_team"},
    (5, "dragonslayer"): {
        "mechanicKey": "dragonslayer",
        "teamWide": True,
        "atom": "on_kill_team_ap",
        "trigger": "onKill",
    },
    (5, "renewer"): {"mechanicKey": "renewer"},
    (8, "prankster"): {"mechanicKey": "prankster"},
    (8, "sureshot"): {"mechanicKey": "sureshot"},
    (10, "mixmaster"): {"mechanicKey": "mixmaster"},
    (13, "machine_herald"): {"mechanicKey": "machine_herald"},
    (16, "heroic"): {"mechanicKey": "heroic"},
    (17, "dark_star"): {"mechanicKey": "s17_dark_star"},
    (19, "synthwave"): {"mechanicKey": "synthwave"},
}


def extract_star_scaling(desc: str, base_power: float) -> list[int]:
    """Extract strictly increasing X/Y/Z triple from description when plausible, else derive."""
    if desc:
        for m in re.finditer(r"(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)\s*/\s*(\d+(?:\.\d+)?)", desc):
            vals = [float(m.group(1)), float(m.group(2)), float(m.group(3))]
            if vals[0] > 0 and vals[0] < vals[1] < vals[2]:
                # Avoid tiny duration triples like 1/2/3s or % ratios below 40 when power >= 100
                if base_power >= 80 and vals[0] < 35:
                    continue
                if base_power > 0 and vals[0] > base_power * 6:
                    continue
                return [max(1, round(v)) for v in vals]
    p = float(base_power or 0)
    if p <= 0:
        return [100, 150, 225]
    return [max(1, round(p)), max(2, round(p * 1.5)), max(3, round(p * 2.25))]


def has_genuine_heal_text(desc: str) -> bool:
    if not desc:
        return False
    cleaned = desc.lower()
    for fp in FALSE_POSITIVE_HEAL_PATTERNS:
        cleaned = cleaned.replace(fp, "")
    return bool(HEAL_REGEX.search(cleaned))


def main() -> None:
    counts = {
        "starScaling": 0,
        "healEffect": 0,
        "cc": 0,
        "isMagic": 0,
        "trueDmg": 0,
        "sunder": 0,
        "empowerAs": 0,
        "manaDrain": 0,
        "manaGrant": 0,
        "traits": 0,
    }

    for path in sorted(SETS_DIR.glob("set_*.json")):
        with path.open("r", encoding="utf-8") as f:
            data = json.load(f)
        season = data.get("seasonNumber")
        changed = False

        # Trait fixes
        for trait in data.get("traits", []):
            key = (season, trait.get("id"))
            if key in TRAIT_FIXES:
                patch = TRAIT_FIXES[key]
                for field, val in patch.items():
                    if trait.get(field) != val:
                        if val is None and field in trait:
                            trait[field] = None
                        else:
                            trait[field] = val
                        counts["traits"] += 1
                        changed = True

        # Champion fixes
        for champ in data.get("champions", []):
            cid = champ.get("id")
            ab = champ.get("ability")
            if not isinstance(ab, dict):
                continue
            desc = ab.get("description") or ""

            # 1. Missing starScaling
            ss = ab.get("starScaling")
            if not ss or (isinstance(ss, list) and len(ss) == 0):
                ab["starScaling"] = extract_star_scaling(desc, ab.get("power", 0))
                counts["starScaling"] += 1
                changed = True

            # 2. Heal descriptions without heal mechanic
            effects = ab.get("effects")
            if effects is None:
                effects = []
            has_heal_eff = ab.get("type") == "healTeam" or any(
                isinstance(e, dict) and e.get("type") in ("selfHeal", "allyHeal")
                for e in effects
            )
            if not has_heal_eff and has_genuine_heal_text(desc):
                if "đồng minh" in desc.lower():
                    effects.append({"type": "allyHeal", "count": 2, "ratio": 0.15})
                else:
                    effects.append({"type": "selfHeal", "ratio": 0.18})
                ab["effects"] = effects
                counts["healEffect"] += 1
                changed = True

            # 3. Missing CC (explicitly never touch s4_yasuo)
            if cid in CC_FIXES:
                cc_type, cc_dur = CC_FIXES[cid]
                if ab.get("ccType") != cc_type or ab.get("ccDuration") != cc_dur:
                    ab["ccType"] = cc_type
                    ab["ccDuration"] = cc_dur
                    counts["cc"] += 1
                    changed = True
                if cid == "s2_soraka":
                    md = next((e for e in effects if isinstance(e, dict) and e.get("type") == "manaDrain"), None)
                    if md is None:
                        effects.append({"type": "manaDrain", "value": 18})
                        ab["effects"] = effects
                        counts["manaDrain"] += 1
                        changed = True
                    elif "amount" in md or md.get("value") is None:
                        md.pop("amount", None)
                        md["value"] = 18
                        counts["manaDrain"] += 1
                        changed = True

            # 4. Wrong isMagic
            if cid in IS_MAGIC_FIXES:
                want = IS_MAGIC_FIXES[cid]
                if ab.get("isMagic") != want:
                    ab["isMagic"] = want
                    counts["isMagic"] += 1
                    changed = True

            # 5. Missing true damage (Set 16)
            if cid in TRUE_DMG_FIXES and not ab.get("isTrueDamage"):
                ab["isTrueDamage"] = True
                counts["trueDmg"] += 1
                changed = True

            # 6. Missing sunder
            if cid in SUNDER_FIXES and not ab.get("sunder"):
                ab["sunder"] = True
                counts["sunder"] += 1
                changed = True

            # 7. empowerBuff with zero asBuff
            if cid in EMPOWER_AS_FIXES:
                want_as = EMPOWER_AS_FIXES[cid]
                if (ab.get("asBuff") or 0) <= 0:
                    ab["asBuff"] = want_as
                    counts["empowerAs"] += 1
                    changed = True
                if cid == "s3_thresh":
                    mg = next((e for e in effects if isinstance(e, dict) and e.get("type") == "manaGrant"), None)
                    if mg is None:
                        effects.append({"type": "manaGrant", "value": 25, "targetMode": "ally", "count": 2})
                        ab["effects"] = effects
                        counts["manaGrant"] += 1
                        changed = True
                    elif "amount" in mg or mg.get("value") is None or mg.get("targetMode") != "ally":
                        mg.pop("amount", None)
                        mg["value"] = 25
                        mg["targetMode"] = "ally"
                        mg["count"] = 2
                        counts["manaGrant"] += 1
                        changed = True

        if changed:
            with path.open("w", encoding="utf-8") as f:
                json.dump(data, f, ensure_ascii=False, indent=2)
                f.write("\n")

    print("v7.2.0 JSON audit fixes applied:", json.dumps(counts, ensure_ascii=False))


if __name__ == "__main__":
    main()
