import 'dart:math';
import '../data/anomalies_powerups_data.dart';
import '../data/augments_data.dart';
import '../data/encounters_data.dart';
import '../data/items_data.dart';
import '../models/augment.dart';
import '../models/combat_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import 'combat_engine.dart';
import 'synergy_calculator.dart';

/// Breakdown of a single stat showing base, equipped-item bonus, and other bonuses.
class StatValue {
  final double base;
  final double itemBonus;
  final double otherBonus;

  const StatValue({
    required this.base,
    this.itemBonus = 0,
    this.otherBonus = 0,
  });

  double get total => base + itemBonus + otherBonus;
  double get totalBonus => itemBonus + otherBonus;
  bool get hasItemBonus => itemBonus.abs() >= 0.005;
  bool get hasAnyBonus => totalBonus.abs() >= 0.005;
}

/// Item contribution record so the unit inspector can list active stat sources.
class ItemStatSource {
  final String itemId;
  final String displayName;
  final StatBonus stats;

  const ItemStatSource({
    required this.itemId,
    required this.displayName,
    required this.stats,
  });
}

/// Unified single-source-of-truth stat breakdown shared by [CombatEngine] and
/// `showChampionDetailDialog` so planning stats match combat spawn stats 100%.
class UnitStatBreakdown {
  final StatValue maxHp;
  final StatValue ad;
  final StatValue ap;
  final StatValue armor;
  final StatValue mr;
  final StatValue attackSpeed;
  final StatValue startMana;
  final StatValue maxMana;
  final StatValue critChance;
  final StatValue critMultiplier;
  final StatValue omnivamp;
  final StatValue damageAmp;
  final StatValue damageReduction;
  final StatValue startShield;
  final StatValue manaPerSec;
  final int range;
  final bool hasSpellCrit;
  final List<ItemStatSource> itemSources;
  final double starHpMult;
  final double starAdMult;

  const UnitStatBreakdown({
    required this.maxHp,
    required this.ad,
    required this.ap,
    required this.armor,
    required this.mr,
    required this.attackSpeed,
    required this.startMana,
    required this.maxMana,
    required this.critChance,
    required this.critMultiplier,
    required this.omnivamp,
    required this.damageAmp,
    required this.damageReduction,
    required this.startShield,
    required this.manaPerSec,
    required this.range,
    required this.hasSpellCrit,
    required this.itemSources,
    required this.starHpMult,
    required this.starAdMult,
  });
}

class UnitStatCalculator {
  /// Calculates exact deterministic unit stats shared between combat spawning
  /// and the out-of-combat unit inspector dialog.
  static UnitStatBreakdown calculate({
    required ChampionDefinition champion,
    required SetDefinition set,
    UnitInstance? unit,
    int? starLevelOverride,
    List<String>? itemIdsOverride,
    List<String> extraTempItems = const [],
    PlayerState? player,
    SynergyResult? synergies,
    StatBonus augmentBonus = const StatBonus(),
    List<List<int>> spotlightHexes = const [],
    String? elementalHexType,
    List<String> collabChampionIds = const [],
    double extraAdMult = 1.0,
    double extraHpMult = 1.0,
    double extraApFlat = 0.0,
    double extraAsFlat = 0.0,
    double extraResFlat = 0.0,
    double extraAmp = 0.0,
    double extraLs = 0.0,
  }) {
    final starLevel = starLevelOverride ?? unit?.starLevel ?? 1;
    final starHp = CombatEngine.starHpMult(starLevel, champion.cost);
    final starAd = CombatEngine.starAdMult(starLevel, champion.cost);
    final itemIds = itemIdsOverride ?? unit?.itemIds ?? const <String>[];
    final allItems = [...itemIds, ...extraTempItems];

    var rawItemBonus = const StatBonus();
    final sources = <ItemStatSource>[];
    int warmogsCount = 0;
    int radWarmogsCount = 0;
    int brambleCount = 0;
    int dclawCount = 0;
    int blueBuffCount = 0;
    int radiantBlueBuffCount = 0;
    int crownguardCount = 0;
    int radiantCrownguardCount = 0;
    int exoChassisCount = 0;
    int snipersFocusCount = 0;
    bool hasSpellCrit = false;
    double adaptiveArMr = 0;
    double adaptiveAp = 0;
    double adaptiveMps = 0;

    final isFrontRow = unit?.boardRow == null ? true : unit!.boardRow! <= 5;
    for (final iid in allItems) {
      final def = ItemsData.byId(iid);
      if (def == null) continue;
      final isRad = iid.startsWith('rad_');
      rawItemBonus = rawItemBonus + def.stats;
      sources.add(ItemStatSource(
        itemId: iid,
        displayName: ItemsData.displayNameFor(iid, set),
        stats: def.stats,
      ));
      switch (def.passiveKey) {
        case 'warmogs':
          warmogsCount++;
        case 'rad_warmogs':
          radWarmogsCount++;
        case 'bramble':
          if (iid == 'bramble_vest' || iid == 'rad_bramble') brambleCount++;
        case 'dclaw':
          if (iid == 'dragons_claw' || iid == 'rad_dragons_claw') dclawCount++;
        case 'blue_buff':
          blueBuffCount++;
          if (isRad) radiantBlueBuffCount++;
        case 'crownguard':
          crownguardCount++;
          if (isRad) radiantCrownguardCount++;
        case 'exo_chassis':
          exoChassisCount++;
        case 'artifact_snipers':
        case 'artifact_rfc':
        case 'artifact_fishbones':
          snipersFocusCount++;
        case 'ie':
        case 'jg':
        case 'spellCrit':
          hasSpellCrit = true;
        case 'item_execute_15':
          if (iid == 'exo_pulse_stabilizer') hasSpellCrit = true;
        case 'adaptive_helm':
          if (isFrontRow) {
            adaptiveArMr += isRad ? 60 : 40;
          } else {
            adaptiveAp += isRad ? 35 : 20;
            adaptiveMps += isRad ? 8 : 5;
          }
      }
    }

    // Synergy & permanent / seasonal bonuses
    final effectiveTraits = unit != null
        ? SynergyCalculator.effectiveTraitsOf(
            unit,
            set,
            collabChampionIds: collabChampionIds,
          )
        : champion.traits.toSet();
    final synBonus = synergies?.bonusForUnit(effectiveTraits) ?? const StatBonus();

    double chosenHp = 0;
    double chosenAd = 0;
    double chosenAp = 0;
    double chosenAs = 0;
    double chosenCrit = 0;
    double chosenMps = 0;
    double manaMult = 1.0;

    if (unit?.isChosen == true) {
      chosenHp += 200;
      if (set.mechanic == SetMechanic.chosen) {
        switch (unit!.chosenStatType) {
          case 'hp':
            chosenHp += 400;
          case 'ad':
            chosenAd += 30;
          case 'ap':
            chosenAp += 35;
          case 'mana':
            manaMult = 0.75;
          default:
            chosenHp += 200;
        }
      } else if (set.mechanic == SetMechanic.headliner) {
        if (champion.range <= 1 && champion.hp >= 760) {
          chosenHp += 250;
          chosenAs += 0.20;
        } else if (champion.ability.isMagic) {
          chosenAp += 35;
          chosenMps += 3;
        } else {
          chosenAd += 30;
          chosenCrit += 0.20;
        }
      }
    }

    // Set 4 Warlord win scaling
    if (player != null &&
        synergies != null &&
        (synergies.activeMechanics['warlord'] ?? 0) > 0 &&
        effectiveTraits.contains('warlord')) {
      final wStacks = player.warlordWins.clamp(0, 5);
      chosenHp += wStacks * 45;
      chosenAp += wStacks * 5;
    }

    // Hex / Anomaly / PowerUp bonuses
    var hexBonus = const StatBonus();
    final isSpecialHex = unit != null &&
        unit.boardRow != null &&
        unit.boardCol != null &&
        spotlightHexes.any((h) => h.length == 2 && h[0] == unit.boardRow && h[1] == unit.boardCol);
    if (set.features.hasElementalHexes && isSpecialHex) {
      final el = EncountersData.elementById(elementalHexType);
      if (el != null) hexBonus = el.bonus;
    }
    if (set.features.hasGodsRealm && isSpecialHex) {
      final mult = player?.activeGodBoonId == 'god_yasuo' ? 1.5 : 1.0;
      hexBonus = StatBonus(
        hp: 200 * mult,
        attackSpeed: 0.22 * mult,
        damageAmp: 0.14 * mult,
      );
    }
    final anom = AnomaliesPowerUpsData.anomalyById(unit?.anomalyId);
    if (anom != null) hexBonus = hexBonus + anom.bonus;
    final pu = AnomaliesPowerUpsData.powerUpById(unit?.powerUpId);
    if (pu != null) hexBonus = hexBonus + pu.bonus;

    double spotlightAmp = 0;
    double spotlightHpMult = 1.0;
    if (set.mechanic == SetMechanic.headliner && isSpecialHex) {
      final mult = (effectiveTraits.contains('kda') || unit.isChosen) ? 2.0 : 1.0;
      spotlightAmp = 0.18 * mult;
      spotlightHpMult = 1.0 + 0.18 * mult;
    }

    // Permanent unit stacks persisted across rounds
    final permHp = (player != null && unit != null)
        ? (player.traitStacks['unit_stack_${unit.id}_hp'] ?? 0).toDouble()
        : 0.0;
    final permAd = (player != null && unit != null)
        ? (player.traitStacks['unit_stack_${unit.id}_ad'] ?? 0).toDouble()
        : 0.0;
    final permAp = (player != null && unit != null)
        ? (player.traitStacks['unit_stack_${unit.id}_ap'] ?? 0).toDouble()
        : 0.0;

    // SSOT: no hidden 3★ resist/AS/lifesteal/DR/mana bonuses; 3★ scales via starHpMult, starAdMult, and starScaling.
    // Combine base + other (non-item) + item bonuses
    final baseHp = champion.hp * starHp;
    final otherHpFlat = synBonus.hp + augmentBonus.hp + hexBonus.hp + chosenHp + permHp;
    final prePctHp = max(100.0, (baseHp + rawItemBonus.hp + otherHpFlat) * spotlightHpMult * extraHpMult);
    double pctMult = 1.0;
    if (warmogsCount > 0) pctMult *= pow(1.12, warmogsCount);
    if (radWarmogsCount > 0) pctMult *= pow(1.18, radWarmogsCount);
    if (brambleCount > 0) pctMult *= pow(1.07, brambleCount);
    if (dclawCount > 0) pctMult *= pow(1.09, dclawCount);
    final totalHp = prePctHp * pctMult;
    final hpPctItemBonus = prePctHp * (pctMult - 1.0);
    final totalItemHp = rawItemBonus.hp + hpPctItemBonus;
    final totalOtherHp = totalHp - baseHp - totalItemHp;

    final baseAd = champion.ad * starAd;
    final otherAd = synBonus.ad + augmentBonus.ad + hexBonus.ad + chosenAd + permAd;
    final totalAd = (baseAd + rawItemBonus.ad + otherAd) * extraAdMult;
    final totalOtherAd = totalAd - baseAd - rawItemBonus.ad;

    final baseAp = 100.0;
    final totalItemAp = rawItemBonus.ap + adaptiveAp;
    final totalOtherAp = synBonus.ap + augmentBonus.ap + hexBonus.ap + chosenAp + permAp + extraApFlat;

    final baseAs = champion.attackSpeed;
    final itemAsDelta = baseAs * rawItemBonus.attackSpeed;
    final otherAsDelta = baseAs * (synBonus.attackSpeed + augmentBonus.attackSpeed + hexBonus.attackSpeed + chosenAs + extraAsFlat);
    final rawTotalAs = (baseAs + itemAsDelta + otherAsDelta).clamp(0.4, 3.8);
    final actualOtherAs = rawTotalAs - baseAs - itemAsDelta;

    final baseArmor = champion.armor.toDouble();
    final itemArmor = rawItemBonus.armor + (isFrontRow ? adaptiveArMr : 0);
    final otherArmor = synBonus.armor + augmentBonus.armor + hexBonus.armor + extraResFlat;

    final baseMr = champion.mr.toDouble();
    final itemMr = rawItemBonus.mr + (isFrontRow ? adaptiveArMr : 0);
    final otherMr = synBonus.mr + augmentBonus.mr + hexBonus.mr + extraResFlat;

    final baseMaxMana = champion.maxMana.toDouble();
    final itemMaxManaDelta = radiantBlueBuffCount > 0
        ? -20.0
        : (blueBuffCount > 0 ? -10.0 : 0.0);
    final targetMaxMana = (baseMaxMana * manaMult + itemMaxManaDelta).clamp(20.0, 220.0);
    final otherMaxManaDelta = targetMaxMana - baseMaxMana - itemMaxManaDelta;

    final baseStartMana = champion.startMana.toDouble();
    final itemStartMana = rawItemBonus.startMana;
    final otherStartManaRaw = synBonus.startMana + augmentBonus.startMana + hexBonus.startMana;
    final clampedStartMana = (baseStartMana + itemStartMana + otherStartManaRaw).clamp(0.0, targetMaxMana);
    final finalOtherStartMana = clampedStartMana - baseStartMana - itemStartMana;

    final baseCrit = 0.25;
    final itemCrit = rawItemBonus.critChance;
    final otherCrit = synBonus.critChance + augmentBonus.critChance + hexBonus.critChance + chosenCrit;
    final rawCrit = baseCrit + itemCrit + otherCrit;
    final excessCrit = max(0.0, rawCrit - 1.0);
    final itemCritMult = hasSpellCrit ? excessCrit * 0.5 : 0.0;

    final crownguardShieldMult =
        (crownguardCount - radiantCrownguardCount) * 0.30 +
            radiantCrownguardCount * 0.45 +
            exoChassisCount * 0.35;
    final itemShield = rawItemBonus.shield + totalHp * crownguardShieldMult;
    final otherShield = synBonus.shield + augmentBonus.shield + hexBonus.shield;

    return UnitStatBreakdown(
      maxHp: StatValue(base: baseHp, itemBonus: totalItemHp, otherBonus: totalOtherHp),
      ad: StatValue(base: baseAd, itemBonus: rawItemBonus.ad, otherBonus: totalOtherAd),
      ap: StatValue(base: baseAp, itemBonus: totalItemAp, otherBonus: totalOtherAp),
      armor: StatValue(base: baseArmor, itemBonus: itemArmor, otherBonus: otherArmor),
      mr: StatValue(base: baseMr, itemBonus: itemMr, otherBonus: otherMr),
      attackSpeed: StatValue(base: baseAs, itemBonus: itemAsDelta, otherBonus: actualOtherAs),
      startMana: StatValue(base: baseStartMana, itemBonus: itemStartMana, otherBonus: finalOtherStartMana),
      maxMana: StatValue(base: baseMaxMana, itemBonus: itemMaxManaDelta, otherBonus: otherMaxManaDelta),
      critChance: StatValue(
        base: baseCrit,
        itemBonus: itemCrit,
        otherBonus: rawCrit.clamp(0.0, 1.0) - baseCrit - itemCrit,
      ),
      critMultiplier: StatValue(base: 1.40, itemBonus: itemCritMult, otherBonus: 0),
      omnivamp: StatValue(
        base: 0,
        itemBonus: rawItemBonus.lifesteal,
        otherBonus: synBonus.lifesteal + augmentBonus.lifesteal + hexBonus.lifesteal + extraLs,
      ),
      damageAmp: StatValue(
        base: 0,
        itemBonus: rawItemBonus.damageAmp,
        otherBonus: synBonus.damageAmp + augmentBonus.damageAmp + hexBonus.damageAmp + spotlightAmp + extraAmp,
      ),
      damageReduction: StatValue(
        base: 0,
        itemBonus: rawItemBonus.damageReduction,
        otherBonus: synBonus.damageReduction + augmentBonus.damageReduction + hexBonus.damageReduction,
      ),
      startShield: StatValue(base: 0, itemBonus: itemShield, otherBonus: otherShield),
      manaPerSec: StatValue(
        base: 0,
        itemBonus: rawItemBonus.manaPerSec + adaptiveMps,
        otherBonus: synBonus.manaPerSec + augmentBonus.manaPerSec + hexBonus.manaPerSec + chosenMps,
      ),
      range: champion.range + snipersFocusCount,
      hasSpellCrit: hasSpellCrit,
      itemSources: sources,
      starHpMult: starHp,
      starAdMult: starAd,
    );
  }

  /// Builds a live combat [UnitStatBreakdown] whose totals match [live] exactly
  /// (including Titan/Guinsoo/Archangel/Gargoyle stacks) while separating the
  /// equipped items' flat/passive bonuses for `Total (+Item)` UI rendering.
  static UnitStatBreakdown fromLiveCombatUnit(
    CombatUnit live,
    ChampionDefinition champion,
    SetDefinition set,
  ) {
    final starHp = CombatEngine.starHpMult(live.starLevel, champion.cost);
    final starAd = CombatEngine.starAdMult(live.starLevel, champion.cost);
    var itemBonus = const StatBonus();
    final sources = <ItemStatSource>[];
    int warmogsCount = 0;
    int radWarmogsCount = 0;
    int brambleCount = 0;
    int dclawCount = 0;
    int blueBuffCount = 0;
    int radiantBlueBuffCount = 0;
    final isFrontRow = live.team == 0 ? live.row <= 5 : live.row >= 2;
    double adaptiveArMr = 0;
    double adaptiveAp = 0;
    double adaptiveMps = 0;

    for (final iid in [...live.itemIds, ...live.thiefTempItems]) {
      final def = ItemsData.byId(iid);
      if (def == null) continue;
      itemBonus = itemBonus + def.stats;
      sources.add(ItemStatSource(
        itemId: iid,
        displayName: ItemsData.displayNameFor(iid, set),
        stats: def.stats,
      ));
      switch (def.passiveKey) {
        case 'warmogs':
          warmogsCount++;
        case 'rad_warmogs':
          radWarmogsCount++;
        case 'bramble':
          if (iid == 'bramble_vest' || iid == 'rad_bramble') brambleCount++;
        case 'dclaw':
          if (iid == 'dragons_claw' || iid == 'rad_dragons_claw') dclawCount++;
        case 'blue_buff':
          blueBuffCount++;
          if (iid.startsWith('rad_')) radiantBlueBuffCount++;
        case 'adaptive_helm':
          final isRadHelm = iid.startsWith('rad_');
          if (isFrontRow) {
            adaptiveArMr += isRadHelm ? 60 : 40;
          } else {
            adaptiveAp += isRadHelm ? 35 : 20;
            adaptiveMps += isRadHelm ? 8 : 5;
          }
      }
    }

    double pctMult = 1.0;
    if (warmogsCount > 0) pctMult *= pow(1.12, warmogsCount);
    if (radWarmogsCount > 0) pctMult *= pow(1.18, radWarmogsCount);
    if (brambleCount > 0) pctMult *= pow(1.07, brambleCount);
    if (dclawCount > 0) pctMult *= pow(1.09, dclawCount);
    final itemHpTotal = itemBonus.hp + (live.maxHp - live.maxHp / pctMult);

    final baseHp = champion.hp * starHp;
    final baseAd = champion.ad * starAd;
    final baseAs = champion.attackSpeed;
    final itemAs = baseAs * itemBonus.attackSpeed;
    final itemArmor = itemBonus.armor + (isFrontRow ? adaptiveArMr : 0);
    final itemMr = itemBonus.mr + (isFrontRow ? adaptiveArMr : 0);
    final itemAp = itemBonus.ap + adaptiveAp;
    final bbManaDelta = radiantBlueBuffCount > 0
        ? -20.0
        : (blueBuffCount > 0 ? -10.0 : 0.0);

    return UnitStatBreakdown(
      maxHp: StatValue(base: baseHp, itemBonus: itemHpTotal, otherBonus: live.maxHp - baseHp - itemHpTotal),
      ad: StatValue(base: baseAd, itemBonus: itemBonus.ad, otherBonus: live.ad - baseAd - itemBonus.ad),
      ap: StatValue(base: 100.0, itemBonus: itemAp, otherBonus: live.ap - 100.0 - itemAp),
      armor: StatValue(base: champion.armor.toDouble(), itemBonus: itemArmor, otherBonus: live.armor - champion.armor - itemArmor),
      mr: StatValue(base: champion.mr.toDouble(), itemBonus: itemMr, otherBonus: live.mr - champion.mr - itemMr),
      attackSpeed: StatValue(base: baseAs, itemBonus: itemAs, otherBonus: live.effectiveAttackSpeed - baseAs - itemAs),
      startMana: StatValue(base: live.mana, itemBonus: 0, otherBonus: 0),
      maxMana: StatValue(base: champion.maxMana.toDouble(), itemBonus: bbManaDelta, otherBonus: live.maxMana - champion.maxMana - bbManaDelta),
      critChance: StatValue(base: 0.25, itemBonus: itemBonus.critChance, otherBonus: live.critChance - 0.25 - itemBonus.critChance),
      critMultiplier: StatValue(base: 1.40, itemBonus: live.critDamage - 1.40, otherBonus: 0),
      omnivamp: StatValue(base: 0, itemBonus: itemBonus.lifesteal, otherBonus: live.lifesteal - itemBonus.lifesteal),
      damageAmp: StatValue(base: 0, itemBonus: itemBonus.damageAmp, otherBonus: live.damageAmp - itemBonus.damageAmp),
      damageReduction: StatValue(base: 0, itemBonus: itemBonus.damageReduction, otherBonus: live.damageReduction - itemBonus.damageReduction),
      startShield: StatValue(base: 0, itemBonus: itemBonus.shield, otherBonus: live.shield - itemBonus.shield),
      manaPerSec: StatValue(base: 0, itemBonus: itemBonus.manaPerSec + adaptiveMps, otherBonus: live.manaPerSec - itemBonus.manaPerSec - adaptiveMps),
      range: live.range,
      hasSpellCrit: live.hasSpellCrit,
      itemSources: sources,
      starHpMult: starHp,
      starAdMult: starAd,
    );
  }

  /// Single canonical selector for single-unit Hero Augments shared by
  /// [GameController], [UnitStatCalculator], and [CombatEngine].
  static UnitInstance? selectHeroAugmentTarget(
    List<UnitInstance> board,
    SetDefinition set,
    AugmentTargetScope scope, {
    Set<String> excludeUnitIds = const {},
  }) {
    if (board.isEmpty || scope == AugmentTargetScope.team) return null;
    final filtered = board.where((u) => !excludeUnitIds.contains(u.id)).toList();
    final pool = filtered.isNotEmpty ? filtered : board;
    final explicit = pool.where((u) => u.heroAugmentActive).firstOrNull;
    final sorted = List<UnitInstance>.from(pool);
    if (scope == AugmentTargetScope.tankiestFrontline) {
      if (explicit != null) {
        final c = set.getChampion(explicit.championId);
        if ((c?.range ?? 1) <= 1) return explicit;
      }
      sorted.sort((a, b) {
        final ca = set.getChampion(a.championId);
        final cb = set.getChampion(b.championId);
        final sa = ((ca?.range ?? 1) <= 1 ? 1000 : 0) +
            (ca?.hp ?? 500) +
            a.starLevel * 200;
        final sb = ((cb?.range ?? 1) <= 1 ? 1000 : 0) +
            (cb?.hp ?? 500) +
            b.starLevel * 200;
        return sb.compareTo(sa);
      });
      return sorted.first;
    }
    if (explicit != null) return explicit;
    sorted.sort((a, b) {
      final ca = set.getChampion(a.championId);
      final cb = set.getChampion(b.championId);
      final sa = (ca?.cost ?? 1) * 10 +
          a.itemIds.length * 6 +
          a.starLevel * 8 +
          ((ca?.range ?? 1) > 1 ? 6 : 0);
      final sb = (cb?.cost ?? 1) * 10 +
          b.itemIds.length * 6 +
          b.starLevel * 8 +
          ((cb?.range ?? 1) > 1 ? 6 : 0);
      return sb.compareTo(sa);
    });
    return sorted.first;
  }

  /// Resolves all active Hero Augments simultaneously so dual carry + tank
  /// Hero Augments target independent units identically in UI, Combat, and GameController.
  static Map<String, String> selectHeroAugmentTargets(
    List<UnitInstance> board,
    SetDefinition set,
    Iterable<AugmentDefinition> heroAugments,
  ) {
    final result = <String, String>{};
    if (board.isEmpty) return result;
    final active = heroAugments
        .where((a) => a.targetScope != AugmentTargetScope.team)
        .toList();
    if (active.isEmpty) return result;
    final tankTargetIds = <String>{};
    for (final a in active) {
      if (a.targetScope == AugmentTargetScope.tankiestFrontline) {
        final t = selectHeroAugmentTarget(board, set, a.targetScope);
        if (t != null) {
          result[a.id] = t.id;
          tankTargetIds.add(t.id);
        }
      }
    }
    for (final a in active) {
      if (a.targetScope == AugmentTargetScope.strongestCarry) {
        final t = selectHeroAugmentTarget(
          board,
          set,
          a.targetScope,
          excludeUnitIds: tankTargetIds,
        );
        if (t != null) {
          result[a.id] = t.id;
        }
      }
    }
    return result;
  }

  /// Helper computing team-wide augment stat bonuses unconditionally from
  /// [AugmentDefinition.combatBonus] (single source of truth for UI & Combat).
  static StatBonus augmentBonusFor(PlayerState? p) {
    if (p == null) return const StatBonus();
    var b = const StatBonus();
    for (final aid in p.augmentIds) {
      final a = AugmentsData.byId(aid);
      if (a == null || a.targetScope != AugmentTargetScope.team) continue;
      b = b + a.combatBonus;
    }
    return b;
  }

  /// Computes augment stat bonus for a specific unit including single-unit Hero Augments.
  static StatBonus augmentBonusForUnit(
    PlayerState? p,
    UnitInstance? unit,
    SetDefinition set,
  ) {
    var b = augmentBonusFor(p);
    if (p == null || unit == null) return b;
    final board = p.boardUnits;
    if (board.isEmpty) return b;
    final activeHeroAugs = p.augmentIds
        .map(AugmentsData.byId)
        .whereType<AugmentDefinition>()
        .where((a) => a.targetScope != AugmentTargetScope.team)
        .toList();
    final targets = selectHeroAugmentTargets(board, set, activeHeroAugs);
    for (final a in activeHeroAugs) {
      if (targets[a.id] == unit.id) {
        b = b + a.combatBonus;
      }
    }
    return b;
  }
}
