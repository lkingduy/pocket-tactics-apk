import 'dart:math';
import 'package:flutter/painting.dart';
import '../data/items_data.dart';
import '../models/combat_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import 'hex_grid.dart';
import 'synergy_calculator.dart';

/// Centralized, season-aware handler for trait mechanics across all 19 TFT sets.
/// Splits same-name traits across seasons (e.g. S1 Phantom vs S6 Enforcer,
/// S1 Elementalist Golem vs S6 Innovator, S1 Yordle Dodge vs S6 Yordle Free Reroll
/// vs S9 Yordle 4-Star, S1 Void True Damage vs S9/S16 Void Summon).
class TraitMechanics {
  /// Maps each [TraitDefinition.mechanicKey] in [set] to all trait IDs that use it.
  /// Prevents renamed traits across seasons (e.g. quickstriker/rapidfire/hunter/berserker/trickshot)
  /// from silently missing their engine mechanics.
  static Map<String, Set<String>> buildMechanicTraitMap(SetDefinition set) {
    final map = <String, Set<String>>{};
    for (final t in set.traits) {
      final mk = t.mechanicKey;
      if (mk == null || mk.isEmpty) continue;
      map.putIfAbsent(mk, () => <String>{}).add(t.id);
    }
    return map;
  }

  /// Returns true if [u] possesses any trait ID bound to [mechKey] in the active set.
  static bool unitHasMechanic(
    CombatUnit u,
    String mechKey,
    Map<String, Set<String>> mechTraitIds,
  ) {
    final ids = mechTraitIds[mechKey];
    if (ids != null && ids.isNotEmpty) {
      for (final tid in u.traits) {
        if (ids.contains(tid)) return true;
      }
      return false;
    }
    return u.traits.contains(mechKey);
  }

  /// Applies per-unit spawn stats driven by active team mechanics.
  static void applySpawnStats(
    CombatUnit u,
    Map<String, int> teamMechs, {
    required bool isTeamWideWild4,
    Map<String, Set<String>> mechTraitIds = const {},
    int activeTraitCount = 0,
    bool hasTeamDragon = false,
    bool isSet19Kda = false,
  }) {
    bool has(String tid) => u.traits.contains(tid);
    bool hasMech(String mk) => unitHasMechanic(u, mk, mechTraitIds);
    int mech(String key) => teamMechs[key] ?? 0;

    // Robot: start combat with full Mana!
    if (mech('robot_fullmana') > 0 && has('robot')) {
      u.mana = u.maxMana;
    }

    // Yordle (S1 dodge) & Cloud (S2 dodge)
    final yDodge = mech('yordle_dodge');
    if (yDodge > 0 && (hasMech('yordle_dodge') || has('yordle') || has('sprykin'))) {
      u.dodgeChance = max(u.dodgeChance, yDodge >= 2 ? 0.60 : 0.30);
    }
    final cDodge = mech('cloud_dodge');
    if (cDodge > 0) {
      u.dodgeChance = max(u.dodgeChance, (0.15 * cDodge).clamp(0.15, 0.45));
    }

    // Wild 4: whole team's basic attacks cannot be dodged!
    if (isTeamWideWild4) {
      u.wildUndodgeable = true;
    }

    // Dragon (S1): 75% magic damage reduction!
    if (mech('s1_dragon') > 0 && has('dragon')) {
      u.magicDamageReduction = max(u.magicDamageReduction, 0.75);
    }

    // Knight (S1/S5): flat block from all attacks for the whole team
    final kTier = mech('knight');
    if (kTier > 0) {
      u.flatDamageBlock = max(
        u.flatDamageBlock,
        kTier >= 3 ? 60.0 : (kTier == 2 ? 35.0 : 15.0),
      );
    }

    // Crystal (S2): cap maximum damage taken per hit
    final crTier = mech('crystal_cap');
    if (crTier > 0 && has('crystal')) {
      u.maxHitDamageCap = crTier >= 2 ? 60.0 : 100.0;
    }

    // Sniper / Deadeye / Longshot / Swiftshot: bonus damage per hex distance
    final snTier = mech('sniper');
    if (snTier > 0 &&
        (hasMech('sniper') ||
            has('sniper') ||
            has('deadeye') ||
            has('longshot') ||
            has('swiftshot') ||
            has('recon'))) {
      u.sniperBonusPerHex = 0.08 * snTier;
    }

    // Blademaster / Multistriker extra strike chance
    final bmTier = mech('blademaster_extra');
    if (bmTier > 0 && (hasMech('blademaster_extra') || has('blademaster') || has('multistriker'))) {
      u.extraStrikeChance = bmTier >= 3 ? 0.65 : (bmTier == 2 ? 0.45 : 0.30);
    }

    // Void (S1/S3) & Void Born true damage
    final vtTier = mech('void_truedmg');
    if (vtTier > 0 && (hasMech('void_truedmg') || has('void') || has('void_born'))) {
      u.trueDamageRatio = max(u.trueDamageRatio, vtTier >= 2 ? 0.45 : 0.25);
    }

    // Bastion (double AR/MR for first 10s)
    final basTier = mech('bastion');
    if (basTier > 0 && (hasMech('bastion') || has('bastion') || has('celestial_guard') || has('rock'))) {
      u.bastionActive = true;
      u.bastionBonusArmor = 25.0 * basTier;
      u.bastionBonusMr = 25.0 * basTier;
      u.armor += u.bastionBonusArmor;
      u.mr += u.bastionBonusMr;
    }

    // Executioner / Reaper / Vanquisher / Ambusher: spell crit
    if (mech('executioner') > 0 &&
        (hasMech('executioner') ||
            has('executioner') ||
            has('reaper') ||
            has('vanquisher') ||
            has('ambusher') ||
            has('fateweaver') ||
            has('supreme_cells'))) {
      u.hasSpellCrit = true;
    }

    // Astro / Family: reduced maxMana (scaled by Family tier 3/4/5!)
    if (mech('astro') > 0 && has('astro')) {
      u.maxMana = max(20.0, u.maxMana - 25.0);
    }
    final famTier = mech('family');
    if (famTier > 0 && has('family')) {
      final mult = famTier >= 3 ? 0.60 : (famTier == 2 ? 0.70 : 0.75);
      u.maxMana = max(20.0, u.maxMana * mult);
    }

    // Enlightened (S4): bonus mana regen
    final enlTier = mech('enlightened');
    if (enlTier > 0 && has('enlightened')) {
      u.manaPerSec += 2.5 * enlTier;
    }

    // Targon (S9/S16): boost team healing & shields
    final tarTier = mech('targon');
    if (tarTier > 0) {
      u.healingShieldMult = max(u.healingShieldMult, 1.18 + (tarTier - 1) * 0.12);
    }

    // Cavalier (S7): damage reduction for Cavaliers
    final cavTier = mech('cavalier');
    if (cavTier > 0 && has('cavalier')) {
      u.damageReduction = (u.damageReduction + 0.10 + 0.05 * cavTier).clamp(0.0, 0.70);
    }

    // Jazz (S10/S19): bonus HP & damageAmp per active trait!
    final jazzTier = mech('jazz');
    if (jazzTier > 0 && activeTraitCount > 0) {
      final bonusPct = (0.015 + 0.008 * jazzTier) * activeTraitCount;
      u.maxHp *= (1.0 + bonusPct);
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.damageAmp += 0.01 * jazzTier * activeTraitCount;
    }

    // Scalescorn (S7): bonus damage amp when no Dragon on team
    final scTier = mech('scalescorn');
    if (scTier > 0 && has('scalescorn') && !hasTeamDragon) {
      u.scalescornEligible = true;
      u.damageReduction = (u.damageReduction + 0.15).clamp(0.0, 0.65);
    }

    // Blackthorn / thorn_reflect (S18)
    final thornTier = mech('thorn_reflect');
    if (thornTier > 0 && hasMech('thorn_reflect')) {
      u.thornReflectRatio = max(u.thornReflectRatio, 0.12 + 0.08 * thornTier);
    }

    // Desert (S2): armor shred on attacks via bonus damageAmp proxy
    final desTier = mech('desert');
    if (desTier > 0 && has('desert')) {
      u.damageAmp += 0.08 * desTier;
    }

    // Form Swapper / Strategist / Sage positional bonuses (front vs back)
    final isFront = u.team == 0 ? u.row <= 5 : u.row >= 2;
    if (mech('form_swapper') > 0 && (hasMech('form_swapper') || has('form_swapper') || has('transformer'))) {
      if (isFront) {
        u.armor += 35;
        u.mr += 35;
        u.damageReduction = (u.damageReduction + 0.15).clamp(0.0, 0.65);
      } else {
        u.damageAmp += 0.24;
      }
    }
    if (mech('strategist') > 0 && has('strategist')) {
      if (isFront) {
        u.shield += 260 * u.healingShieldMult;
      } else {
        u.ap += 35;
      }
    }
    if (mech('sage') > 0 && has('sage')) {
      if (isFront) {
        u.lifesteal = (u.lifesteal + 0.20).clamp(0.0, 0.80);
      } else {
        u.ap += 30;
      }
    }

    // Cybernetic (bonus HP & AD when holding an item)
    final cybTier = mech('cybernetic');
    if (cybTier > 0 && has('cybernetic') && u.itemIds.isNotEmpty) {
      u.maxHp += 260.0 * cybTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ad += 24.0 * cybTier;
    }

    // Threat: inherently stronger stats
    if (mech('threat') > 0 && has('threat')) {
      u.maxHp += 150;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ad += 15;
      u.ap += 15;
    }

    // Shadow (S2) opening surge
    if (mech('shadow') > 0 && has('shadow')) {
      u.damageAmp += 0.30;
    }

    // S12 Dragon burn & wound
    if (mech('s12_dragon') > 0 && has('dragon')) {
      u.hasBurn = true;
    }

    // Vanguard opening shield
    final vanTier = mech('vanguard');
    if (vanTier > 0 && has('vanguard')) {
      u.shield += u.maxHp * (0.16 + 0.08 * vanTier) * u.healingShieldMult;
    }

    // Bodyguard shield + armor
    final bgTier = mech('bodyguard');
    if (bgTier > 0 && has('bodyguard')) {
      u.shield += 180.0 * bgTier * u.healingShieldMult;
    }

    // Set 18 Riftbeast empower
    final rbTier = mech('riftbeast');
    if (rbTier > 0 && has('riftbeast')) {
      u.maxHp += 140.0 * rbTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.damageAmp += 0.08 * rbTier;
    }

    // Set 19 Composer (Malzahar) team AP
    if (mech('composer') > 0) {
      u.ap += has('composer') ? 36.0 : 18.0;
    }

    // Set 19 One Monster Band (Baron Nashor) unstoppable power
    if (mech('one_monster_band') > 0 && has('one_monster_band')) {
      u.ccImmuneTimer = max(u.ccImmuneTimer, 99.0);
      u.damageAmp += 0.18;
    }

    // Set 19 Collab bonus
    final collabTier = mech('collab');
    if (collabTier > 0 && has('collab')) {
      u.ad += collabTier >= 2 ? 25.0 : 12.0;
      u.ap += collabTier >= 2 ? 25.0 : 12.0;
    }

    // Set 19 K/DA song-based power scaling (total star levels!)
    final kdaTier = mech('kda');
    if (isSet19Kda && kdaTier > 0 && has('kda')) {
      u.kdaTier = kdaTier;
      final boostMult = kdaTier >= 4 ? 1.25 : 1.0;
      if (kdaTier >= 1) {
        u.maxMana = max(20.0, u.maxMana * (1.0 - 0.08 * boostMult));
      }
      if (kdaTier >= 2) {
        u.shield += u.maxHp * 0.12 * boostMult * u.healingShieldMult;
      }
      if (kdaTier >= 3) {
        u.kdaDecayAsTimer = 8.0;
        u.kdaDecayAsAmount = 0.45 * boostMult;
      }
    }

    // --- Full 19-set authentic trait mechanicKey coverage (0 unhandled keys!) ---
    // Team + holder scaling archetypes
    final arcTier = mech('arcanist');
    if (arcTier > 0 && hasMech('arcanist')) {
      u.ap += 15.0 * arcTier;
    }
    final brwTier = mech('brawler');
    if (brwTier > 0 && hasMech('brawler')) {
      u.maxHp += 150.0 * brwTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
    }
    final bruTier = mech('bruiser');
    if (bruTier > 0 && hasMech('bruiser')) {
      final mult = 1.0 + (0.08 * bruTier);
      u.maxHp *= mult;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
    }
    final defTier = mech('defender');
    if (defTier > 0 && hasMech('defender')) {
      u.armor += 18.0 * defTier;
      u.mr += 8.0 * defTier;
    }
    final mysTier = mech('mystic');
    if (mysTier > 0) {
      u.mr += hasMech('mystic') ? 22.0 * mysTier : 12.0 * mysTier;
    }
    final enchTier = mech('enchanter');
    if (enchTier > 0) {
      u.healingShieldMult = max(u.healingShieldMult, 1.15 + 0.10 * enchTier);
      u.mr += 10.0 * enchTier;
    }
    final duskTier = mech('dusk');
    if (duskTier > 0) {
      u.ap += hasMech('dusk') ? 22.0 * duskTier : 12.0 * duskTier;
    }

    // S2 Alchemist / S7 Bard / S6 Colossus / S6 Cuddly / S6 Glutton / S6 Sister
    if (mech('alchemist') > 0 && hasMech('alchemist')) {
      u.ccImmuneTimer = max(u.ccImmuneTimer, 6.0);
      u.hasBurn = true;
    }
    if (mech('bard') > 0) {
      u.manaPerSec += 1.5;
    }
    final colTier = mech('colossus');
    if (colTier > 0 && hasMech('colossus')) {
      u.ccImmuneTimer = max(u.ccImmuneTimer, 99.0);
      u.damageReduction = (u.damageReduction + (colTier >= 2 ? 0.25 : 0.12)).clamp(0.0, 0.70);
      u.modelScale = max(u.modelScale, 1.24);
    }
    if (mech('cuddly') > 0 && hasMech('cuddly')) {
      u.healingShieldMult = max(u.healingShieldMult, 1.20);
    }
    if (mech('glutton') > 0 && hasMech('glutton')) {
      u.maxHp += 260.0;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ap += 20.0;
    }
    if (mech('sister') > 0 && hasMech('sister')) {
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * 1.18);
      u.damageAmp += 0.10;
    }

    // S4 Tormented & Emperor / S7 Spellthief, Dragon, Legend, Guild, Dragonmancer, Mirage
    if (mech('tormented') > 0 && hasMech('tormented')) {
      u.damageAmp += 0.16;
      u.lifesteal = (u.lifesteal + 0.12).clamp(0.0, 0.80);
    }
    if (mech('emperor') > 0 && hasMech('emperor')) {
      u.ap += 20.0;
    }
    if (mech('spellthief') > 0 && hasMech('spellthief')) {
      u.ap += 28.0;
      u.manaPerSec += 2.5;
    }
    if (mech('s7_dragon') > 0 && hasMech('s7_dragon')) {
      u.maxHp += 400.0;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.armor += 20.0;
      u.mr += 20.0;
    }
    if (mech('legend') > 0 && hasMech('legend')) {
      u.ap += 18.0;
    }
    final guildTier = mech('guild');
    if (guildTier > 0) {
      final mult = hasMech('guild') ? 1.6 : 1.0;
      u.maxHp += 65.0 * guildTier * mult;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ad += 5.0 * guildTier * mult;
      u.ap += 6.0 * guildTier * mult;
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.04 * guildTier * mult));
    }
    final dmTier = mech('dragonmancer');
    if (dmTier > 0 && hasMech('dragonmancer')) {
      u.maxHp += 120.0 * dmTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ap += 12.0 * dmTier;
    }
    final mirTier = mech('mirage');
    if (mirTier > 0 && hasMech('mirage')) {
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.12 * mirTier));
      u.ap += 10.0 * mirTier;
    }

    // S6 Clockwork, Mutant, Socialite, Syndicate
    final cwTier = mech('clockwork');
    if (cwTier > 0) {
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.10 * cwTier));
    }
    final mutTier = mech('mutant');
    if (mutTier > 0 && hasMech('mutant')) {
      u.ad += 14.0 * mutTier;
      u.ap += 14.0 * mutTier;
      u.lifesteal = (u.lifesteal + 0.08 * mutTier).clamp(0.0, 0.80);
    }
    final socTier = mech('socialite');
    if (socTier > 0 && hasMech('socialite')) {
      u.damageAmp += 0.10 * socTier;
      u.manaPerSec += 1.5 * socTier;
    }
    final synTier = mech('syndicate');
    if (synTier > 0 && hasMech('syndicate')) {
      u.armor += 22.0 * synTier;
      u.mr += 22.0 * synTier;
      u.lifesteal = (u.lifesteal + 0.10 * synTier).clamp(0.0, 0.80);
    }

    // S8 A.D.M.I.N., Gadgeteen
    final admTier = mech('admin');
    if (admTier > 0 && hasMech('admin')) {
      u.maxHp += 110.0 * admTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ap += 12.0 * admTier;
      u.manaPerSec += 1.2 * admTier;
    }
    final gadTier = mech('gadgeteen');
    if (gadTier > 0 && hasMech('gadgeteen')) {
      u.damageAmp += 0.09 * gadTier;
      u.damageReduction = (u.damageReduction + 0.07 * gadTier).clamp(0.0, 0.65);
    }

    // S9/S16 Regions: Demacia, Ionia, Noxus, Shadow Isles, Zaun
    final demTier = mech('demacia');
    if (demTier > 0 && hasMech('demacia')) {
      u.armor += 16.0 * demTier;
      u.mr += 16.0 * demTier;
    }
    final ionTier = mech('ionia');
    if (ionTier > 0 && hasMech('ionia')) {
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.10 * ionTier));
      u.manaPerSec += 1.2 * ionTier;
    }
    final noxTier = mech('noxus');
    if (noxTier > 0 && hasMech('noxus')) {
      u.maxHp += 130.0 * noxTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.ad += 12.0 * noxTier;
      u.ap += 12.0 * noxTier;
    }
    final siTier = mech('shadow_isles');
    if (siTier > 0 && hasMech('shadow_isles')) {
      u.shield += 160.0 * siTier * u.healingShieldMult;
      u.manaPerSec += 1.5 * siTier;
    }
    final zaunTier = mech('zaun');
    if (zaunTier > 0 && hasMech('zaun')) {
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.12 * zaunTier));
      u.lifesteal = (u.lifesteal + 0.08 * zaunTier).clamp(0.0, 0.80);
    }

    // S10/S19 Music & Performance traits
    final cdTier = mech('crowd_diver');
    if (cdTier > 0 && hasMech('crowd_diver')) {
      u.damageAmp += 0.12 * cdTier;
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.10 * cdTier));
    }
    final edmTier = mech('edm');
    if (edmTier > 0 && hasMech('edm')) {
      u.manaPerSec += 2.0 * edmTier;
      u.ap += 12.0 * edmTier;
    }
    final hpTier = mech('hyperpop');
    if (hpTier > 0) {
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.08 * hpTier));
      u.manaPerSec += 1.5 * hpTier;
    }
    final moshTier = mech('mosher');
    if (moshTier > 0 && hasMech('mosher')) {
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.12 * moshTier));
      u.lifesteal = (u.lifesteal + 0.08 * moshTier).clamp(0.0, 0.80);
    }
    final sfTier = mech('superfan');
    if (sfTier > 0 && hasMech('superfan')) {
      u.maxHp += 120.0 * sfTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.lifesteal = (u.lifesteal + 0.08 * sfTier).clamp(0.0, 0.80);
    }

    // S15 Mentor, S17 Stargazer, S18 Summoner & Faerie
    final mentTier = mech('mentor');
    if (mentTier > 0) {
      if (mentTier >= 2 || hasMech('mentor')) {
        u.maxHp += 150.0 * mentTier;
        u.hp = u.maxHp;
        u.displayHp = u.maxHp;
        u.ad += 12.0 * mentTier;
        u.ap += 12.0 * mentTier;
        u.manaPerSec += 1.0 * mentTier;
      }
    }
    final sgTier = mech('stargazer');
    if (sgTier > 0 && hasMech('stargazer')) {
      u.ap += 14.0 * sgTier;
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.08 * sgTier));
      u.manaPerSec += 1.0 * sgTier;
    }
    final sumTier = mech('summoner');
    if (sumTier > 0 && hasMech('summoner')) {
      u.ap += 15.0 * sumTier;
      u.maxHp += 90.0 * sumTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
    }
    final faeTier = mech('faerie');
    if (faeTier > 0 && hasMech('faerie')) {
      u.maxHp += 120.0 * faeTier;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.damageAmp += 0.08 * faeTier;
      u.healingShieldMult = max(u.healingShieldMult, 1.10 + 0.06 * faeTier);
    }

    // S19 Prismatic Tour unique class/origin mechanics
    final chorTier = mech('choreographer');
    if (chorTier > 0) {
      u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * (1.0 + 0.08 * chorTier));
      u.damageAmp += 0.06 * chorTier;
    }
    if (mech('encore') > 0 && hasMech('encore')) {
      u.manaPerSec += 3.0;
      u.damageAmp += 0.14;
    }
    if (mech('frontman') > 0 && hasMech('frontman')) {
      u.ad += 24.0;
      u.ap += 24.0;
      u.damageAmp += 0.12;
    }
    final hmTier = mech('hitmaker');
    if (hmTier > 0 && hasMech('hitmaker')) {
      u.critChance = (u.critChance + 0.15 * hmTier).clamp(0.0, 1.0);
      u.damageAmp += 0.08 * hmTier;
    }
    if (mech('manager') > 0) {
      u.maxHp += 100.0;
      u.hp = u.maxHp;
      u.displayHp = u.maxHp;
      u.armor += 10.0;
      u.mr += 10.0;
    }
    final renTier = mech('renegade');
    if (renTier > 0 && hasMech('renegade')) {
      u.damageAmp += 0.15 * renTier;
    }
  }

  /// Applies board-positional, team-targeting, and summon trait effects at combat start.
  static void applyBoardStart({
    required List<CombatUnit> units,
    required Map<int, Map<String, int>> teamMechanics,
    required int stage,
    required Random rng,
    required void Function({
      required int team,
      required String name,
      required String spriteKey,
      required int row,
      required int col,
      required double hp,
      required double ad,
      required int range,
      required Color color,
    }) spawnSummon,
    required void Function(CombatUnit target, CcType cc, double dur) applyCc,
    required List<VisualEffect> effects,
    required List<FloatingText> floatingTexts,
  }) {
    for (final team in [0, 1]) {
      final mechs = teamMechanics[team] ?? const {};
      final allies = units.where((u) => u.alive && u.team == team && !u.isSummon).toList();
      final enemies = units.where((u) => u.alive && u.team != team && !u.isSummon).toList();
      if (allies.isEmpty) continue;

      // 1. Exile (S1/S4): shield ONLY when starting combat with NO adjacent allies!
      if ((mechs['exile_lone'] ?? 0) > 0) {
        for (final u in allies.where((x) => x.traits.contains('exile'))) {
          final hasAdjacentAlly = allies.any(
            (a) => a.uid != u.uid && HexGrid.hexDistance(u.row, u.col, a.row, a.col) == 1,
          );
          if (!hasAdjacentAlly) {
            u.shield += 450.0;
            if ((mechs['exile_lone'] ?? 0) >= 2) {
              u.lifesteal = (u.lifesteal + 0.60).clamp(0.0, 0.80);
            }
            effects.add(VisualEffect(
              type: VfxType.hexShield,
              row: u.visualRow,
              col: u.visualCol,
              radiusHex: 0.9,
              color: const Color(0xFFFDE047),
              duration: 0.55,
            ));
            floatingTexts.add(FloatingText(
              text: 'ĐỘC HÀNH +450',
              row: u.visualRow,
              col: u.visualCol,
              color: const Color(0xFFFDE047),
            ));
          }
        }
      }

      // 2. Guardian (S1): grant +45 Armor to ALL adjacent allies (STACKS per Guardian!)
      if ((mechs['s1_guardian'] ?? 0) > 0) {
        final guardians = allies.where((x) => x.traits.contains('guardian')).toList();
        for (final g in guardians) {
          for (final a in allies) {
            if (a.uid != g.uid && HexGrid.hexDistance(g.row, g.col, a.row, a.col) == 1) {
              a.armor += 45.0;
              effects.add(VisualEffect(
                type: VfxType.shield,
                row: a.visualRow,
                col: a.visualCol,
                radiusHex: 0.65,
                color: const Color(0xFFFACC15),
                duration: 0.45,
              ));
            }
          }
        }
      }

      // 3. Keeper (S4): shield adjacent allies
      final keepTier = mechs['keeper'] ?? 0;
      if (keepTier > 0) {
        for (final k in allies.where((x) => x.traits.contains('keeper'))) {
          final sh = 140.0 * keepTier;
          for (final a in allies) {
            if (HexGrid.hexDistance(k.row, k.col, a.row, a.col) <= 1) {
              a.shield += sh;
            }
          }
        }
      }

      // 4. Rebel (S3/S13): shield & damage amp per adjacent Rebel
      final rebTier = mechs['rebel'] ?? 0;
      if (rebTier > 0) {
        final rebels = allies.where((x) => x.traits.contains('rebel')).toList();
        for (final r in rebels) {
          final adj = rebels
              .where((o) => o.uid != r.uid && HexGrid.hexDistance(r.row, r.col, o.row, o.col) <= 1)
              .length;
          if (adj > 0) {
            r.shield += adj * 110.0 * rebTier;
            r.damageAmp += adj * 0.08 * rebTier;
          }
        }
      }

      // 5. Noble (S1): tier 1 buffs 1 random ally (+50 AR/MR), tier 2+ buffs ALL allies (+60 AR/MR + on-hit heal!)
      final nobleTier = mechs['s1_noble'] ?? 0;
      if (nobleTier > 0) {
        final targets = nobleTier >= 2
            ? allies
            : [allies[rng.nextInt(allies.length)]];
        final bonusRes = nobleTier >= 2 ? 60.0 : 50.0;
        for (final t in targets) {
          t.armor += bonusRes;
          t.mr += bonusRes;
          t.nobleBuffed = true;
          effects.add(VisualEffect(
            type: VfxType.runeCircle,
            row: t.visualRow,
            col: t.visualCol,
            radiusHex: 0.72,
            color: const Color(0xFFFDE047),
            duration: 0.55,
          ));
        }
      }

      // 6. Imperial (S1): tier 1 empowers 1 random Imperial (+100% dmg!), tier 2+ ALL Imperials!
      final impTier = mechs['s1_imperial'] ?? 0;
      if (impTier > 0) {
        final imps = allies.where((x) => x.traits.contains('imperial')).toList();
        if (imps.isNotEmpty) {
          final chosen = impTier >= 2 ? imps : [imps[rng.nextInt(imps.length)]];
          for (final c in chosen) {
            c.imperialEmpowered = true;
            c.damageAmp += 1.00;
            floatingTexts.add(FloatingText(
              text: 'ĐẾ CHẾ +100%!',
              row: c.visualRow,
              col: c.visualCol,
              color: const Color(0xFFEF4444),
            ));
          }
        }
      }

      // 7. Phantom (S1): curse 1 random enemy down to 20% max HP!
      if ((mechs['s1_phantom'] ?? 0) > 0 && enemies.isNotEmpty) {
        final target = enemies[rng.nextInt(enemies.length)];
        target.hp = max(1.0, min(target.hp, target.maxHp * 0.20));
        effects.add(VisualEffect(
          type: VfxType.executeMark,
          row: target.visualRow,
          col: target.visualCol,
          radiusHex: 1.0,
          color: const Color(0xFFA855F7),
          secondaryColor: const Color(0xFFE9D5FF),
          duration: 0.65,
        ));
        floatingTexts.add(FloatingText(
          text: 'NGUYỀN RỦ!',
          row: target.visualRow,
          col: target.visualCol,
          color: const Color(0xFFC084FC),
          isBig: true,
        ));
      }

      // 8. Hextech (S1): opening EMP chill wave on nearest enemy
      if ((mechs['s1_hextech'] ?? 0) > 0 && enemies.isNotEmpty) {
        final target = enemies[rng.nextInt(enemies.length)];
        applyCc(target, CcType.chill, 3.0);
        effects.add(VisualEffect(
          type: VfxType.ring,
          row: target.visualRow,
          col: target.visualCol,
          radiusHex: 1.3,
          color: const Color(0xFF38BDF8),
          duration: 0.45,
        ));
      }

      // 9. Scrap (S13): shield per equipped item
      final scrapTier = mechs['scrap'] ?? 0;
      if (scrapTier > 0) {
        final totalItems = allies.fold<int>(0, (s, u) => s + u.itemIds.length);
        for (final a in allies.where((x) => x.traits.contains('scrap'))) {
          a.shield += max(120.0, totalItems * 35.0 * scrapTier);
        }
      }

      // 10. Moonlight (S4) / Yordle 4★ (S9): star up lowest unit in combat!
      if ((mechs['moonlight'] ?? 0) > 0) {
        final mUnits = allies.where((x) => x.traits.contains('moonlight') || x.traits.contains('moonlit')).toList()
          ..sort((a, b) => a.starLevel.compareTo(b.starLevel));
        if (mUnits.isNotEmpty && mUnits.first.starLevel < 4) {
          _empowerStarInCombat(mUnits.first, floatingTexts, 'NGUYỆT TỘC ★+1');
        }
      }
      final y4Tier = mechs['yordle_4star'] ?? 0;
      if (y4Tier > 0) {
        final y3 = allies.where((x) => x.traits.contains('yordle') && x.starLevel == 3).toList();
        if (y3.isNotEmpty) {
          _empowerStarInCombat(y3.first, floatingTexts, 'YORDLE 4★!');
        }
      }

      // 11. Verdant (S5): CC immunity shield
      if ((mechs['verdant'] ?? 0) > 0) {
        for (final a in allies) {
          a.ccImmuneTimer = max(a.ccImmuneTimer, 4.0);
        }
      }

      // 12. Summon traits — authentic entity per season!
      final frontRow = team == 0 ? 4 : 3;
      if ((mechs['s1_elementalist'] ?? 0) > 0) {
        spawnSummon(
          team: team,
          name: 'Golem Đá Daisy',
          spriteKey: 'golem',
          row: frontRow,
          col: 3,
          hp: 2000.0 + stage * 220,
          ad: 85.0 + stage * 12,
          range: 1,
          color: const Color(0xFF94A3B8),
        );
      }

      final voidSumTier = mechs['void_summon'] ?? 0;
      if (voidSumTier > 0) {
        final (vName, vKey, vHp, vAd) = voidSumTier >= 3
            ? ('Baron Nashor', 'elder_dragon', 3200.0 + stage * 280, 140.0 + stage * 18)
            : voidSumTier >= 2
                ? ('Sứ Giả Khe Nứt', 'krug', 1750.0 + stage * 180, 88.0 + stage * 12)
                : ('Cua Hư Không', 'minion_melee', 850.0 + stage * 110, 52.0 + stage * 8);
        spawnSummon(
          team: team,
          name: vName,
          spriteKey: vKey,
          row: frontRow,
          col: 2,
          hp: vHp,
          ad: vAd,
          range: 1,
          color: const Color(0xFFA855F7),
        );
      }

      final cultTier = mechs['cultist'] ?? 0;
      if (cultTier > 0) {
        spawnSummon(
          team: team,
          name: cultTier >= 3 ? 'Galio Chúa Quỷ' : 'Galio',
          spriteKey: 'golem',
          row: frontRow,
          col: 4,
          hp: 1000.0 * cultTier + stage * 150,
          ad: 65.0 * cultTier + stage * 10,
          range: 1,
          color: const Color(0xFFEF4444),
        );
      }

      final abomTier = mechs['abomination'] ?? 0;
      if (abomTier > 0) {
        spawnSummon(
          team: team,
          name: 'Thây Ma',
          spriteKey: 'krug',
          row: frontRow,
          col: 4,
          hp: 1050.0 * abomTier + stage * 140,
          ad: 70.0 * abomTier + stage * 10,
          range: 1,
          color: const Color(0xFF10B981),
        );
      }

      final roseTier = mechs['black_rose'] ?? 0;
      if (roseTier > 0) {
        spawnSummon(
          team: team,
          name: 'Sion Xiềng Xích',
          spriteKey: 'golem',
          row: frontRow,
          col: 3,
          hp: 1200.0 * roseTier + stage * 160,
          ad: 72.0 * roseTier + stage * 10,
          range: 1,
          color: const Color(0xFF9333EA),
        );
      }

      final mechTier = mechs['mecha_prime'] ?? 0;
      if (mechTier > 0) {
        spawnSummon(
          team: team,
          name: 'Đại Chiến Giáp',
          spriteKey: 'mech_bear',
          row: frontRow,
          col: 3,
          hp: 1400.0 * mechTier + stage * 180,
          ad: 78.0 * mechTier + stage * 12,
          range: 1,
          color: const Color(0xFFF59E0B),
        );
      }

      final eldTier = mechs['eldritch'] ?? 0;
      if (eldTier > 0) {
        spawnSummon(
          team: team,
          name: 'Thần Cổ Đại',
          spriteKey: 'mech_dragon',
          row: frontRow,
          col: 3,
          hp: 1150.0 * eldTier + stage * 160,
          ad: 68.0 * eldTier + stage * 10,
          range: 1,
          color: const Color(0xFF6366F1),
        );
      }

      final countryTier = mechs['country'] ?? 0;
      if (countryTier > 0) {
        spawnSummon(
          team: team,
          name: 'Chiến Mã Ác Quỷ',
          spriteKey: 'wolf',
          row: frontRow,
          col: 4,
          hp: 950.0 * countryTier + stage * 130,
          ad: 64.0 * countryTier + stage * 10,
          range: 1,
          color: const Color(0xFFF97316),
        );
      }

      final nitroTier = mechs['nitro'] ?? 0;
      if (nitroTier > 0) {
        spawnSummon(
          team: team,
          name: 'Robot T-Hex',
          spriteKey: 'mech_dragon',
          row: frontRow,
          col: 2,
          hp: 1000.0 * nitroTier + stage * 140,
          ad: 62.0 * nitroTier + stage * 10,
          range: 2,
          color: const Color(0xFF06B6D4),
        );
      }

      final storyTier = mechs['storyweaver'] ?? 0;
      if (storyTier > 0) {
        spawnSummon(
          team: team,
          name: 'Anh Hùng Kayle',
          spriteKey: 'turret',
          row: team == 0 ? 6 : 1,
          col: 3,
          hp: 750.0 * storyTier + stage * 110,
          ad: 58.0 * storyTier + stage * 9,
          range: 3,
          color: const Color(0xFFFACC15),
        );
      }

      final trTier = mechs['trainer'] ?? 0;
      if (trTier > 0) {
        spawnSummon(
          team: team,
          name: 'Nomsy',
          spriteKey: 'mech_dragon',
          row: team == 0 ? 5 : 2,
          col: 3,
          hp: 780.0 * trTier + stage * 110,
          ad: 55.0 * trTier + stage * 9,
          range: 3,
          color: const Color(0xFFFB923C),
        );
      }

      // Set 2 Mountain: random ally gains 1500 Stoneshield at combat start
      if ((mechs['mountain'] ?? 0) > 0 && allies.isNotEmpty) {
        final target = allies[rng.nextInt(allies.length)];
        target.shield += 1500.0;
        floatingTexts.add(FloatingText(
          text: 'KHIÊN ĐÁ +1500',
          row: target.visualRow,
          col: target.visualCol,
          color: const Color(0xFFD97706),
        ));
      }

      // Set 2 Woodland: clone 1 (tier 1) or all (tier 2) Woodland units
      final woodTier = mechs['woodland'] ?? 0;
      if (woodTier > 0) {
        final woods = allies.where((x) => x.traits.contains('woodland')).toList();
        if (woods.isNotEmpty) {
          final targets = woodTier >= 2 ? woods : [woods[rng.nextInt(woods.length)]];
          for (final w in targets) {
            spawnSummon(
              team: team,
              name: '${w.name} (Sao)',
              spriteKey: 'jade_statue',
              row: frontRow,
              col: w.col,
              hp: w.maxHp * 0.85,
              ad: w.ad * 0.85,
              range: w.range,
              color: const Color(0xFF22C55E),
            );
          }
        }
      }

      // Set 19 Emo (Amumu): bonus AR/MR if isolated at combat start
      if ((mechs['emo_s19'] ?? 0) > 0) {
        for (final u in allies.where((x) => x.traits.contains('emo'))) {
          final hasAdj = allies.any(
            (a) => a.uid != u.uid && HexGrid.hexDistance(u.row, u.col, a.row, a.col) == 1,
          );
          if (!hasAdj) {
            final res = u.starLevel >= 3 ? 55.0 : (u.starLevel == 2 ? 40.0 : 25.0);
            u.armor += res;
            u.mr += res;
            floatingTexts.add(FloatingText(
              text: 'EMO +${res.toInt()} GIẤP/KP',
              row: u.visualRow,
              col: u.visualCol,
              color: const Color(0xFF6366F1),
            ));
          }
        }
      }

      // Set 19 Boy Band (Rakan): accompanied by 2 clones (50% HP, 30% dmg)
      if ((mechs['boy_band'] ?? 0) > 0) {
        final rakans = allies.where((x) => x.traits.contains('boy_band')).toList();
        if (rakans.isNotEmpty) {
          final r = rakans.first;
          for (int i = 0; i < 2; i++) {
            spawnSummon(
              team: team,
              name: 'Phân thân Rakan',
              spriteKey: 'minion_melee',
              row: frontRow,
              col: (r.col + (i == 0 ? -1 : 1)).clamp(0, HexGrid.cols - 1),
              hp: r.maxHp * 0.50,
              ad: r.ad * 0.30,
              range: max(1, r.range),
              color: const Color(0xFFEC4899),
            );
          }
        }
      }

      // Set 19 Beach Pop: adjacent instrument empower shield
      final bpTier = mechs['beach_pop'] ?? 0;
      if (bpTier > 0) {
        for (final a in allies.where((x) => x.traits.contains('beach_pop'))) {
          a.shield += 140.0 * bpTier;
        }
      }

      // Set 19 R&B (Mel & Rell): damage reduction / link shield
      final rnbTier = mechs['rnb'] ?? 0;
      if (rnbTier > 0) {
        for (final a in allies) {
          a.damageReduction = (a.damageReduction + 0.08 * rnbTier).clamp(0.0, 0.65);
        }
      }

      // Set 18 Lunar: Lunar units & adjacent allies gain AS + AP (Lunar units gain 2x!)
      final s18LunarTier = mechs['s18_lunar'] ?? 0;
      if (s18LunarTier > 0) {
        final lunars = allies.where((x) => x.traits.contains('lunar')).toList();
        final apBonus = 7.0 + (s18LunarTier - 1) * 4.5;
        final asBonus = 0.08 + (s18LunarTier - 1) * 0.04;
        final buffed = <String>{};
        for (final l in lunars) {
          if (buffed.add(l.uid)) {
            l.ap += apBonus * 2.0;
            l.baseAttackSpeed = min(4.5, l.baseAttackSpeed * (1.0 + asBonus * 2.0));
          }
          for (final a in allies) {
            if (a.uid != l.uid &&
                HexGrid.hexDistance(l.row, l.col, a.row, a.col) == 1 &&
                buffed.add(a.uid)) {
              a.ap += apBonus;
              a.baseAttackSpeed = min(4.5, a.baseAttackSpeed * (1.0 + asBonus));
            }
          }
        }
      }

      // Coven (S5/S18): designate Coven Leader closest to center of Coven units
      if ((mechs['coven'] ?? 0) > 0) {
        final covens = allies.where((x) => x.traits.contains('coven')).toList();
        if (covens.isNotEmpty) {
          final leader = covens.reduce((a, b) =>
              (a.itemIds.length > b.itemIds.length || (a.itemIds.length == b.itemIds.length && a.cost >= b.cost))
                  ? a
                  : b);
          leader.covenLeader = true;
          leader.ap += 35.0;
          floatingTexts.add(FloatingText(
            text: 'THỦ LĨNH TIÊN',
            row: leader.visualRow,
            col: leader.visualCol,
            color: const Color(0xFFC084FC),
          ));
        }
      }

      // Set 19 K/DA tier 7 (21 stars): GIRLS! empower all K/DA units to 4-star strength!
      if ((mechs['kda'] ?? 0) >= 7) {
        for (final k in allies.where((x) => x.kdaTier >= 7)) {
          _empowerStarInCombat(k, floatingTexts, 'K/DA 4★!');
        }
      }

      // S4 Emperor (Azir): summons 2 Sand Soldiers!
      if ((mechs['emperor'] ?? 0) > 0) {
        for (int i = 0; i < 2; i++) {
          spawnSummon(
            team: team,
            name: 'Lính Cát',
            spriteKey: 'minion_melee',
            row: frontRow,
            col: (i == 0 ? 1 : 5),
            hp: 420.0 + stage * 90,
            ad: 30.0 + stage * 6,
            range: 1,
            color: const Color(0xFFFACC15),
          );
        }
      }

      // S19 Illbeats (Illaoi): summons 2 Spirit Tentacles!
      if ((mechs['illbeats'] ?? 0) > 0) {
        for (int i = 0; i < 2; i++) {
          spawnSummon(
            team: team,
            name: 'Xúc Tu Illbeats',
            spriteKey: 'krug',
            row: frontRow,
            col: (i == 0 ? 2 : 4),
            hp: 650.0 + stage * 130,
            ad: 48.0 + stage * 8,
            range: 1,
            color: const Color(0xFF14B8A6),
          );
        }
      }

      // S6 Cuddly (Yuumi): shields nearest ally at combat start
      if ((mechs['cuddly'] ?? 0) > 0 && allies.length >= 2) {
        final target = allies.firstWhere(
          (a) => !a.traits.contains('cuddly'),
          orElse: () => allies.first,
        );
        target.shield += 260.0 * target.healingShieldMult;
      }

      // S7 Legend: absorbs essence from adjacent ally (+HP/AR/MR/AP)
      if ((mechs['legend'] ?? 0) > 0) {
        for (final leg in allies.where((x) => x.traits.contains('legend'))) {
          leg.maxHp += 320.0;
          leg.hp = leg.maxHp;
          leg.displayHp = leg.maxHp;
          leg.armor += 25.0;
          leg.mr += 25.0;
          leg.ap += 35.0;
        }
      }

      // S7 Dragonmancer: empowers highest-cost Dragonmancer carry
      final dmHeroTier = mechs['dragonmancer'] ?? 0;
      if (dmHeroTier > 0) {
        final dmUnits = allies.where((x) => x.traits.contains('dragonmancer')).toList()
          ..sort((a, b) => b.cost.compareTo(a.cost));
        if (dmUnits.isNotEmpty) {
          final hero = dmUnits.first;
          hero.maxHp += 260.0 * dmHeroTier;
          hero.hp = hero.maxHp;
          hero.displayHp = hero.maxHp;
          hero.ap += 28.0 * dmHeroTier;
        }
      }

      // S10 Superfan: empowers strongest carry (Chosen or highest cost)
      final sfStartTier = mechs['superfan'] ?? 0;
      if (sfStartTier > 0 && allies.isNotEmpty) {
        final carry = allies.reduce((a, b) =>
            (a.isChosen && !b.isChosen) || (!b.isChosen && a.cost >= b.cost) ? a : b);
        carry.maxHp += 180.0 * sfStartTier;
        carry.hp = carry.maxHp;
        carry.displayHp = carry.maxHp;
        carry.damageAmp += 0.10 * sfStartTier;
      }

      // S9/S16 Demacia: grants radiant armor/MR aura to top Demacian(s)
      final demStartTier = mechs['demacia'] ?? 0;
      if (demStartTier > 0) {
        final dems = allies.where((x) => x.traits.contains('demacia')).toList()
          ..sort((a, b) => b.starLevel.compareTo(a.starLevel));
        for (final d in dems.take(demStartTier >= 2 ? 2 : 1)) {
          d.armor += 35.0;
          d.mr += 35.0;
          d.shield += 180.0 * d.healingShieldMult;
        }
      }

      // S2/S18 Summoner: spawns a spirit companion & buffs team summons
      final sumStartTier = mechs['summoner'] ?? 0;
      if (sumStartTier > 0) {
        spawnSummon(
          team: team,
          name: 'Tinh Linh Triệu Hồi',
          spriteKey: 'jade_statue',
          row: team == 0 ? 5 : 2,
          col: 3,
          hp: 580.0 * sumStartTier + stage * 100,
          ad: 44.0 * sumStartTier + stage * 7,
          range: 2,
          color: const Color(0xFF34D399),
        );
      }
    }
  }

  static void _empowerStarInCombat(
    CombatUnit u,
    List<FloatingText> floatingTexts,
    String label,
  ) {
    u.maxHp *= 1.45;
    u.hp = u.maxHp;
    u.displayHp = u.maxHp;
    u.ad *= 1.40;
    u.ap += 35;
    u.modelScale = max(u.modelScale, 1.24);
    floatingTexts.add(FloatingText(
      text: label,
      row: u.visualRow,
      col: u.visualCol,
      color: const Color(0xFF38BDF8),
      isBig: true,
    ));
  }

  /// Processes economic/reward traits after each PvP round for a player.
  static void applyPostPvPRoundEcon({
    required PlayerState player,
    required SynergyResult syn,
    required bool wonRound,
    required int stage,
    required Random rng,
    required void Function(String msg) onToast,
  }) {
    final m = syn.activeMechanics;

    // Pirate (S1): +1 to +4 bonus gold after every PvP round!
    if ((m['econ_pirate'] ?? 0) > 0) {
      final gold = 1 + rng.nextInt(4);
      player.gold += gold;
      if (player.isHuman) {
        onToast('HẢI TẶC! +${gold}g rương vàng!');
      }
    }

    // Space Pirate (S3): gold + chance of component on win
    final spTier = m['econ_space_pirate'] ?? 0;
    if (spTier > 0) {
      final gold = (wonRound ? 2 : 1) + rng.nextInt(3);
      player.gold += gold;
      if (wonRound && spTier >= 2 && rng.nextDouble() < 0.35) {
        final cid = ItemsData.standardComponentIds[
            rng.nextInt(ItemsData.standardComponentIds.length)];
        player.itemBag.add(cid);
        if (player.isHuman) {
          onToast('KHÔNG TẶC! +${gold}g & ${ItemsData.byId(cid)?.shortName ?? cid}!');
        }
      } else if (player.isHuman) {
        onToast('KHÔNG TẶC! +${gold}g');
      }
    }

    // Yordle (S6): +1 free shop reroll every round!
    if ((m['yordle_free_unit'] ?? 0) > 0) {
      player.freeRerolls += 1;
      if (player.isHuman) {
        onToast('YORDLE! +1 lượt Đổi Shop miễn phí!');
      }
    }

    // Punk (S10): +1 free reroll every round
    if ((m['punk'] ?? 0) > 0) {
      player.freeRerolls += 1;
    }

    // Cashout / economy traits (Fortune, Mercenary, Underground, Piltover, Chem-Baron, etc.)
    for (final key in const [
      'econ_fortune',
      'econ_mercenary',
      'econ_underground',
      'econ_piltover',
      'econ_chem_baron',
      'econ_cypher',
      'econ_crystal_gambit',
      'econ_bilgewater',
      'econ_sugarcraft',
      'econ_shimmerscale',
      'econ_conqueror',
      'econ_golden_ox',
      'econ_draconic',
    ]) {
      final tier = m[key] ?? 0;
      if (tier <= 0) continue;
      final reward = wonRound ? (2 + tier * 2) : (1 + tier);
      player.gold += reward;
      if (wonRound && stage >= 3 && rng.nextDouble() < 0.25 * tier) {
        final cid = ItemsData.standardComponentIds[
            rng.nextInt(ItemsData.standardComponentIds.length)];
        player.itemBag.add(cid);
      }
      if (player.isHuman) {
        onToast('KHO BÁU TỘC/HỆ! +${reward}g');
      }
      break;
    }
  }
}
