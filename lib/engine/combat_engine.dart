import 'dart:math';
import 'package:flutter/painting.dart';
import '../data/augments_data.dart';
import '../data/items_data.dart';
import '../models/augment.dart';
import '../models/combat_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import 'hex_grid.dart';
import 'synergy_calculator.dart';

class CombatEngine {
  static const double overtimeThreshold = 30.0;
  static const double maxCombatDuration = 48.0;

  final SetDefinition set;
  final int stage;
  final List<List<int>> spotlightHexes;
  final List<CombatUnit> units = [];
  final List<Projectile> projectiles = [];
  final List<VisualEffect> effects = [];
  final List<FloatingText> floatingTexts = [];
  final List<DamageMeterEntry> lastDamageSnapshot = [];
  final Random _rng;

  final Map<int, Map<String, int>> _teamMechanics = {0: {}, 1: {}};
  final Map<int, bool> _tempestTriggered = {0: false, 1: false};
  final Map<int, double> _hextechTimer = {0: 4.0, 1: 4.0};

  double elapsed = 0;
  bool isOvertime = false;
  bool finished = false;
  bool isPvECombat = false;
  CombatResult? result;
  int _projSerial = 1;
  int _summonSerial = 1;

  /// Exact authentic TFT / TFT Mobile Tactician damage formula.
  static int calculateTacticianDamage(
    int stage,
    int survivors, {
    bool isPvE = false,
  }) {
    if (survivors <= 0) return 0;
    if (isPvE) return survivors * 2;
    final stageDmg = switch (stage) {
      <= 1 => 0,
      2 => 2,
      3 => 5,
      4 => 7,
      5 => 9,
      6 => 11,
      _ => 13,
    };
    final unitDmg = switch (survivors) {
      1 => 2,
      2 => 4,
      3 => 6,
      4 => 8,
      5 => 10,
      6 => 11,
      7 => 12,
      _ => 13,
    };
    return stageDmg + unitDmg;
  }

  CombatEngine({
    required this.set,
    required PlayerState player,
    PlayerState? enemyPlayer,
    int? pveStage,
    int? pveRound,
    this.stage = 1,
    this.spotlightHexes = const [],
    int seed = 0,
  }) : _rng = seed == 0 ? Random() : Random(seed) {
    _spawnTeam(player, team: 0, mirror: false);
    if (enemyPlayer != null) {
      _spawnTeam(enemyPlayer, team: 1, mirror: true);
    } else {
      isPvECombat = true;
      _spawnPvEWave(pveStage ?? stage, pveRound ?? 2);
    }
    _applyCombatStartEffects();
  }

  bool _isSpotlight(int row, int col) =>
      spotlightHexes.any((h) => h.length == 2 && h[0] == row && h[1] == col);

  StatBonus _augmentBonus(PlayerState p) {
    var b = const StatBonus();
    for (final aid in p.augmentIds) {
      final a = AugmentsData.byId(aid);
      if (a != null && a.effectType == AugmentEffectType.combatStats) {
        b = b + a.combatBonus;
      }
    }
    return b;
  }

  void _spawnTeam(PlayerState p, {required int team, required bool mirror}) {
    final board = p.boardUnits;
    final syn = SynergyCalculator.calculate(board, set);
    final augBonus = _augmentBonus(p);
    _teamMechanics[team] = Map<String, int>.from(syn.activeMechanics);

    for (final u in board) {
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final coord = mirror
          ? HexGrid.mirrorForEnemy(u.boardRow!, u.boardCol!)
          : HexCoord(u.boardRow!, u.boardCol!);
      final effectiveTraits = SynergyCalculator.effectiveTraitsOf(u, set);

      // Build combat item list (Thief's Gloves rolls 2 temp completed items!)
      final effectiveItemIds = <String>[];
      final thiefTemps = <String>[];
      bool hasTG = false;
      for (final itemId in u.itemIds) {
        effectiveItemIds.add(itemId);
        if (itemId == 'thiefs_gloves') hasTG = true;
      }
      if (hasTG) {
        final pool = List.of(ItemsData.combinedItems)
          ..removeWhere((i) => i.id == 'thiefs_gloves')
          ..shuffle(_rng);
        for (int i = 0; i < 2 && i < pool.length; i++) {
          thiefTemps.add(pool[i].id);
        }
      }

      final allCombatItems = [...effectiveItemIds, ...thiefTemps];
      var itemBonus = const StatBonus();

      bool hasBurn = false;
      bool hasGiantSlayer = false;
      bool hasSpellCrit = false;
      bool hasRevive = false;
      bool hasGuinsoo = false;
      bool hasTitans = false;
      bool hasArchangels = false;
      bool hasShojin = false;
      bool hasBlueBuff = false;
      bool hasNashors = false;
      bool hasStatikk = false;
      bool hasRunaans = false;
      bool hasLastWhisper = false;
      bool hasGunblade = false;
      bool hasBloodthirster = false;
      bool hasSteraks = false;
      bool hasEdgeOfNight = false;
      bool hasProtectorsVow = false;
      bool hasCrownguard = false;
      bool hasSunfire = false;
      bool hasIonicSpark = false;
      bool hasEvenshroud = false;
      bool hasBramble = false;
      bool hasDragonsClaw = false;
      bool hasGargoyle = false;
      bool hasRedemption = false;
      bool hasQuicksilver = false;
      bool hasSteadfast = false;
      bool hasGuardbreaker = false;
      double hojBonusAmp = 0;
      double hojBonusLs = 0;
      double adaptiveArMr = 0;
      double adaptiveAp = 0;
      double adaptiveMps = 0;

      for (final itemId in allCombatItems) {
        final item = ItemsData.byId(itemId);
        if (item == null) continue;
        itemBonus = itemBonus + item.stats;
        switch (item.passiveKey) {
          case 'red_buff':
          case 'morello':
          case 'burn':
            hasBurn = true;
          case 'giantslayer':
          case 'giantSlayer':
            hasGiantSlayer = true;
          case 'ie':
          case 'jg':
          case 'spellCrit':
            hasSpellCrit = true;
          case 'edge_of_night':
          case 'revive':
            hasEdgeOfNight = true;
          case 'guinsoo':
            hasGuinsoo = true;
          case 'titans':
            hasTitans = true;
          case 'archangels':
            hasArchangels = true;
          case 'shojin':
            hasShojin = true;
          case 'blue_buff':
            hasBlueBuff = true;
          case 'nashors':
            hasNashors = true;
          case 'statikk':
            hasStatikk = true;
          case 'runaans':
            hasRunaans = true;
          case 'last_whisper':
            hasLastWhisper = true;
          case 'gunblade':
            hasGunblade = true;
          case 'bloodthirster':
            hasBloodthirster = true;
          case 'steraks':
            hasSteraks = true;
          case 'protectors_vow':
            hasProtectorsVow = true;
          case 'crownguard':
            hasCrownguard = true;
          case 'sunfire':
            hasSunfire = true;
            hasBurn = true;
          case 'ionic_spark':
            hasIonicSpark = true;
          case 'evenshroud':
            hasEvenshroud = true;
          case 'bramble':
            hasBramble = true;
          case 'dclaw':
            hasDragonsClaw = true;
          case 'gargoyle':
            hasGargoyle = true;
          case 'redemption':
            hasRedemption = true;
          case 'qss':
            hasQuicksilver = true;
          case 'steadfast':
            hasSteadfast = true;
          case 'guardbreaker':
            hasGuardbreaker = true;
          case 'hoj':
            if (_rng.nextBool()) {
              hojBonusAmp += 0.18;
            } else {
              hojBonusLs += 0.18;
            }
          case 'adaptive_helm':
            final isFrontRow = (u.boardRow ?? 4) <= 5;
            if (isFrontRow) {
              adaptiveArMr += 40;
            } else {
              adaptiveAp += 20;
              adaptiveMps += 5;
            }
        }
      }

      final starMult = switch (u.starLevel) {
        2 => 1.75,
        3 => 3.00,
        _ => 1.0,
      };

      // Set 4 Chosen & Set 10 Headliner bonuses
      double bonusHp = 0;
      double bonusAd = 0;
      double bonusAp = 0;
      double bonusAspd = 0;
      double bonusCrit = 0;
      double bonusManaPerSec = 0;
      double manaMult = 1.0;

      if (u.isChosen) {
        bonusHp += 200;
        if (set.mechanic == SetMechanic.chosen) {
          switch (u.chosenStatType) {
            case 'hp':
              bonusHp += 400;
            case 'ad':
              bonusAd += 30;
            case 'ap':
              bonusAp += 35;
            case 'mana':
              manaMult = 0.75;
            default:
              bonusHp += 200;
          }
        } else if (set.mechanic == SetMechanic.headliner) {
          if (champ.range <= 1 && champ.hp >= 760) {
            bonusHp += 250;
            bonusAspd += 0.20;
          } else if (champ.ability.isMagic) {
            bonusAp += 35;
            bonusManaPerSec += 3;
          } else {
            bonusAd += 30;
            bonusCrit += 0.20;
          }
        }
      }

      // Set 4 Warlord win scaling
      if ((syn.activeMechanics['warlord'] ?? 0) > 0 &&
          effectiveTraits.contains('warlord')) {
        final wStacks = p.warlordWins.clamp(0, 5);
        bonusHp += wStacks * 45;
        bonusAp += wStacks * 5;
      }

      // Set 10 Spotlight Hexes
      final onSpotlight = set.mechanic == SetMechanic.headliner &&
          _isSpotlight(u.boardRow!, u.boardCol!);
      double spotlightAmp = 0;
      double spotlightHpMult = 1.0;
      if (onSpotlight) {
        final isKda = effectiveTraits.contains('kda');
        final mult = (isKda || u.isChosen) ? 2.0 : 1.0;
        spotlightAmp = 0.18 * mult;
        spotlightHpMult = 1.0 + 0.18 * mult;
      }

      // Apply ONLY team-wide + this unit's own trait bonuses!
      final synBonus = syn.bonusForUnit(effectiveTraits);
      final totalBonus = synBonus + augBonus + itemBonus;
      final maxHp =
          ((champ.hp * starMult) + totalBonus.hp + bonusHp) * spotlightHpMult;
      final ad = (champ.ad * starMult) + totalBonus.ad + bonusAd;
      final ap = 100.0 + totalBonus.ap + bonusAp + adaptiveAp;
      final aspd = (champ.attackSpeed * (1.0 + totalBonus.attackSpeed + bonusAspd))
          .clamp(0.4, 3.8);

      final rawCrit = 0.25 + totalBonus.critChance + bonusCrit;
      final excessCrit = max(0.0, rawCrit - 1.0);
      final critDmg = 1.40 + (hasSpellCrit ? excessCrit * 0.5 : 0.0);

      double maxMana = (champ.maxMana * manaMult).clamp(25, 220);
      if (hasBlueBuff) maxMana = max(20, maxMana - 10);

      double startShield = totalBonus.shield;
      if (hasCrownguard) startShield += maxHp * 0.30;

      // Active trait combat flags
      final isGlacial = effectiveTraits.contains('glacial') &&
          (syn.activeMechanics['glacial'] ?? 0) > 0;
      final isDemon = effectiveTraits.contains('demon') &&
          (syn.activeMechanics['demon'] ?? 0) > 0;
      final isVoid = effectiveTraits.contains('void') &&
          (syn.activeMechanics['void'] ?? 0) > 0;
      final isTrueDmg = effectiveTraits.contains('true_damage') &&
          (syn.activeMechanics['true_damage'] ?? 0) > 0;
      final isAssassin = effectiveTraits.contains('assassin') ||
          effectiveTraits.contains('shade');
      final isRanger = (effectiveTraits.contains('ranger') ||
              effectiveTraits.contains('rapidfire')) &&
          (syn.activeMechanics['ranger'] ?? 0) > 0;

      final tdRatio = isVoid
          ? 0.40
          : isTrueDmg
              ? (0.15 * (syn.activeMechanics['true_damage'] ?? 1)).clamp(0.15, 0.6)
              : 0.0;

      units.add(CombatUnit(
        uid: '${team}_${u.id}',
        championId: champ.id,
        name: champ.name,
        team: team,
        starLevel: u.starLevel,
        isChosen: u.isChosen,
        cost: champ.cost,
        traits: effectiveTraits.toList(),
        onSpotlight: onSpotlight,
        spriteArchetype: champ.spriteArchetype,
        primaryColor: champ.primary,
        secondaryColor: champ.secondary,
        accentColor: champ.accent,
        ability: champ.ability,
        itemIds: effectiveItemIds,
        thiefTempItems: thiefTemps,
        row: coord.row,
        col: coord.col,
        maxHp: maxHp,
        ad: ad,
        ap: ap,
        attackSpeed: aspd,
        range: champ.range,
        armor: champ.armor + totalBonus.armor + adaptiveArMr,
        mr: champ.mr + totalBonus.mr + adaptiveArMr,
        mana: champ.startMana.toDouble().clamp(0, maxMana),
        maxMana: maxMana,
        shield: startShield,
        lifesteal: (totalBonus.lifesteal + hojBonusLs).clamp(0.0, 0.80),
        critChance: rawCrit.clamp(0.0, 1.0),
        critDamage: critDmg,
        manaPerSec: totalBonus.manaPerSec + bonusManaPerSec + adaptiveMps,
        damageAmp: totalBonus.damageAmp + spotlightAmp + hojBonusAmp,
        damageReduction: totalBonus.damageReduction,
        hasBurn: hasBurn,
        hasGiantSlayer: hasGiantSlayer,
        hasSpellCrit: hasSpellCrit || isAssassin,
        hasRevive: hasRevive,
        hasGuinsoo: hasGuinsoo,
        hasTitans: hasTitans,
        hasArchangels: hasArchangels,
        hasShojin: hasShojin,
        hasBlueBuff: hasBlueBuff,
        hasNashors: hasNashors,
        hasStatikk: hasStatikk,
        hasRunaans: hasRunaans,
        hasLastWhisper: hasLastWhisper,
        hasGunblade: hasGunblade,
        hasBloodthirster: hasBloodthirster,
        hasSteraks: hasSteraks,
        hasEdgeOfNight: hasEdgeOfNight,
        hasProtectorsVow: hasProtectorsVow,
        hasCrownguard: hasCrownguard,
        hasSunfire: hasSunfire,
        hasIonicSpark: hasIonicSpark,
        hasEvenshroud: hasEvenshroud,
        hasBramble: hasBramble,
        hasDragonsClaw: hasDragonsClaw,
        hasGargoyle: hasGargoyle,
        hasRedemption: hasRedemption,
        hasQuicksilver: hasQuicksilver,
        hasSteadfast: hasSteadfast,
        hasGuardbreaker: hasGuardbreaker,
        ccImmuneTimer: hasQuicksilver ? 14.0 : 0.0,
        glacialFreezeChance: isGlacial
            ? 15 + (syn.activeMechanics['glacial'] ?? 1) * 12
            : 0,
        demonManaBurnChance: isDemon
            ? 30 + (syn.activeMechanics['demon'] ?? 1) * 18
            : 0,
        trueDamageRatio: tdRatio,
        rangerTimer: isRanger ? 3.0 : 999.0,
        facingRight: team == 0,
      ));
    }

    // Spawn trait summons (Jade Statue, Innovator/Elementalist/Country Mech Bear!)
    final innovTier = syn.activeMechanics['innovator'] ?? 0;
    if (innovTier > 0) {
      final sumKey = innovTier >= 3
          ? 'mech_dragon'
          : innovTier >= 2
              ? 'mech_bear'
              : 'turret';
      final sumName = innovTier >= 3
          ? 'Rồng Hextech'
          : innovTier >= 2
              ? 'Gấu Máy'
              : 'Bọ Máy';
      _spawnSummonNear(
        team: team,
        name: sumName,
        spriteKey: sumKey,
        row: mirror ? 2 : 5,
        col: 3,
        hp: 480.0 * innovTier + stage * 90,
        ad: 38.0 * innovTier + stage * 8,
        range: innovTier == 1 ? 3 : 1,
        color: const Color(0xFF38BDF8),
      );
    }

    final jadeTier = syn.activeMechanics['jade'] ?? 0;
    if (jadeTier > 0) {
      final count = jadeTier.clamp(1, 3);
      for (int i = 0; i < count; i++) {
        _spawnSummonNear(
          team: team,
          name: 'Tượng Ngọc',
          spriteKey: 'jade_statue',
          row: mirror ? 2 : 5,
          col: (2 + i * 2).clamp(0, HexGrid.cols - 1),
          hp: 360.0 + jadeTier * 180,
          ad: 0,
          range: 0,
          color: const Color(0xFF10B981),
        );
      }
    }
  }

  void _spawnSummonNear({
    required int team,
    required String name,
    required String spriteKey,
    required int row,
    required int col,
    required double hp,
    required double ad,
    required int range,
    required Color color,
  }) {
    final occ = _occupiedSet();
    HexCoord? spot;
    if (!occ.contains(HexCoord(row, col))) {
      spot = HexCoord(row, col);
    } else {
      for (final n in HexGrid.neighbors(row, col)) {
        if (!occ.contains(n)) {
          spot = n;
          break;
        }
      }
    }
    if (spot == null) return;
    units.add(CombatUnit(
      uid: 'sum_${team}_${_summonSerial++}',
      championId: spriteKey,
      name: name,
      team: team,
      starLevel: 1,
      isChosen: false,
      isSummon: true,
      pveSpriteKey: spriteKey,
      spriteArchetype: spriteKey == 'jade_statue' ? 'tank' : 'mecha',
      primaryColor: color,
      secondaryColor: const Color(0xFF1E293B),
      accentColor: const Color(0xFFFDE047),
      ability: const AbilityDefinition(
        name: 'Tấn Công',
        type: AbilityType.singleNuke,
        description: '',
        power: 0,
      ),
      itemIds: const [],
      row: spot.row,
      col: spot.col,
      maxHp: hp,
      ad: ad,
      ap: 100,
      attackSpeed: ad > 0 ? 0.80 : 0.0,
      range: range,
      armor: 35,
      mr: 35,
      mana: 0,
      maxMana: 999,
      facingRight: team == 0,
    ));
  }

  void _spawnPvEWave(int pveStage, int pveRound) {
    final configs = <(String, String, int, int, int, int, double, int, bool)>[];
    if (pveStage == 1 && pveRound <= 2) {
      configs.addAll([
        ('Lính Cận Chiến', 'minion_melee', 2, 2, 260, 22, 0.60, 1, false),
        ('Lính Cận Chiến', 'minion_melee', 2, 4, 260, 22, 0.60, 1, false),
      ]);
    } else if (pveStage == 1 && pveRound == 3) {
      configs.addAll([
        ('Lính Cận Chiến', 'minion_melee', 2, 2, 340, 28, 0.65, 1, false),
        ('Lính Cận Chiến', 'minion_melee', 2, 4, 340, 28, 0.65, 1, false),
        ('Lính Đánh Xa', 'minion_caster', 0, 3, 280, 30, 0.72, 3, false),
      ]);
    } else if (pveStage == 1) {
      configs.addAll([
        ('Lính Cận Chiến', 'minion_melee', 2, 1, 400, 34, 0.70, 1, false),
        ('Lính Cận Chiến', 'minion_melee', 2, 3, 440, 36, 0.70, 1, false),
        ('Lính Cận Chiến', 'minion_melee', 2, 5, 400, 34, 0.70, 1, false),
        ('Lính Đánh Xa', 'minion_caster', 0, 3, 330, 38, 0.75, 4, false),
      ]);
    } else if (pveStage == 2) {
      // Authentic Krugs (heal when an ally Krug dies!)
      configs.addAll([
        ('Người Đá Krug', 'krug', 2, 1, 1050, 58, 0.65, 1, false),
        ('Người Đá Krug', 'krug', 2, 3, 1250, 64, 0.65, 1, false),
        ('Người Đá Krug', 'krug', 2, 5, 1050, 58, 0.65, 1, false),
      ]);
    } else if (pveStage == 3) {
      // Authentic Murk Wolves (jump behind backline!)
      configs.addAll([
        ('Sói Bóng Tối', 'wolf', 1, 1, 880, 74, 0.85, 1, true),
        ('Sói Bóng Tối', 'wolf', 1, 5, 880, 74, 0.85, 1, true),
        ('Sói Thủ Lĩnh', 'wolf', 2, 3, 1750, 92, 0.88, 1, true),
        ('Sói Độc', 'wolf', 2, 2, 920, 70, 0.82, 1, true),
        ('Sói Độc', 'wolf', 2, 4, 920, 70, 0.82, 1, true),
      ]);
    } else if (pveStage == 4) {
      // Authentic Raptors
      configs.addAll([
        ('Chim Biến Dị', 'raptor', 1, 1, 1100, 86, 0.92, 2, false),
        ('Chim Biến Dị', 'raptor', 1, 5, 1100, 86, 0.92, 2, false),
        ('Chim Chúa', 'raptor', 2, 3, 2700, 112, 0.90, 2, false),
        ('Chim Con', 'raptor', 2, 2, 1150, 78, 0.85, 1, false),
        ('Chim Con', 'raptor', 2, 4, 1150, 78, 0.85, 1, false),
      ]);
    } else {
      // Authentic Elder Dragon
      configs.addAll([
        ('Rồng Ngàn Tuổi', 'elder_dragon', 2, 3, 5200 + pveStage * 700, 155, 0.95, 3, false),
        ('Rồng Con', 'mech_dragon', 2, 1, 1500, 92, 0.85, 1, false),
        ('Rồng Con', 'mech_dragon', 2, 5, 1500, 92, 0.85, 1, false),
      ]);
    }

    int idx = 0;
    for (final (name, key, r, c, hp, ad, aspd, rng, isWolfJump) in configs) {
      idx++;
      units.add(CombatUnit(
        uid: 'pve_$idx',
        championId: 'pve_$key',
        name: name,
        team: 1,
        starLevel: pveStage >= 4 ? 2 : 1,
        isChosen: false,
        isPvE: true,
        pveSpriteKey: key,
        spriteArchetype: key,
        primaryColor: pveStage >= 5
            ? const Color(0xFF9333EA)
            : pveStage >= 3
                ? const Color(0xFFDC2626)
                : const Color(0xFF78716C),
        secondaryColor: const Color(0xFF1F2937),
        accentColor: const Color(0xFFFBBF24),
        ability: AbilityDefinition(
          name: 'Cú Đánh Quái',
          type: isWolfJump ? AbilityType.assassinStrike : AbilityType.singleNuke,
          description: '',
          power: 90.0 + pveStage * 45.0,
        ),
        itemIds: const [],
        row: r,
        col: c,
        maxHp: hp.toDouble(),
        ad: ad.toDouble(),
        ap: 100,
        attackSpeed: aspd,
        range: rng,
        armor: 18 + pveStage * 6.0,
        mr: 18 + pveStage * 6.0,
        mana: 0,
        maxMana: 100,
        facingRight: false,
      ));
    }
  }

  void _applyCombatStartEffects() {
    // 1. Assassin & Murk Wolf jumps
    for (final u in units) {
      final isAss = u.ability.type == AbilityType.assassinStrike ||
          (u.traits.contains('assassin') &&
              (_teamMechanics[u.team]?['assassin'] ?? 0) > 0);
      if (isAss && !u.jumped && !u.isSummon) {
        final targetRow = u.team == 0 ? 0 : HexGrid.rows - 1;
        final occ = _occupiedSet(exclude: u);
        if (!occ.contains(HexCoord(targetRow, u.col))) {
          effects.add(VisualEffect(
            type: VfxType.dashTrail,
            row: u.row.toDouble(),
            col: u.col.toDouble(),
            fromRow: u.row.toDouble(),
            fromCol: u.col.toDouble(),
            toRow: targetRow.toDouble(),
            toCol: u.col.toDouble(),
            radiusHex: 0.6,
            color: u.accentColor,
            duration: 0.4,
          ));
          u.row = targetRow;
          u.visualRow = targetRow.toDouble();
        }
        u.jumped = true;
      }
    }

    // 2. Phantom / Enforcer opening curse/stun
    for (final team in [0, 1]) {
      final pTier = _teamMechanics[team]?['phantom'] ?? 0;
      if (pTier > 0) {
        final enemies = units.where((e) => e.alive && e.team != team && !e.isSummon).toList();
        if (enemies.isNotEmpty) {
          enemies.sort((a, b) => b.maxHp.compareTo(a.maxHp));
          final target = enemies.first;
          _applyCc(target, CcType.stun, 2.5);
          floatingTexts.add(FloatingText(
            text: 'GIAM GIỮ!',
            row: target.visualRow,
            col: target.visualCol,
            color: const Color(0xFF38BDF8),
            isBig: true,
          ));
        }
      }
      // Adept opening attack speed slow
      final adeptTier = _teamMechanics[team]?['adept'] ?? 0;
      if (adeptTier > 0) {
        final dur = 1.5 + adeptTier * 1.5;
        for (final e in units.where((x) => x.alive && x.team != team)) {
          e.chillTimer = max(e.chillTimer, dur);
        }
      }
    }
  }

  void _applyCc(CombatUnit target, CcType cc, double dur) {
    if (cc == CcType.none || dur <= 0) return;
    if (target.ccImmuneTimer > 0 && cc != CcType.chill) return;
    switch (cc) {
      case CcType.stun:
        target.stunTimer = max(target.stunTimer, dur);
      case CcType.knockup:
        target.knockupTimer = max(target.knockupTimer, dur);
      case CcType.freeze:
        target.freezeTimer = max(target.freezeTimer, dur);
      case CcType.chill:
        target.chillTimer = max(target.chillTimer, dur);
      case CcType.taunt:
        target.tauntTimer = max(target.tauntTimer, dur);
      case CcType.none:
        break;
    }
  }

  Set<HexCoord> _occupiedSet({CombatUnit? exclude}) {
    final s = <HexCoord>{};
    for (final u in units) {
      if (!u.alive || u == exclude) continue;
      s.add(HexCoord(u.row, u.col));
    }
    return s;
  }

  void tick(double dt) {
    if (finished) {
      // Keep advancing death fade/tumble animation for the final slain unit
      for (final u in units) {
        if (!u.alive && u.deathProgress < 1.0) {
          u.animState = UnitAnimState.death;
          u.deathProgress = min(1.0, u.deathProgress + dt * 1.65);
          u.hitFlash = max(0, u.hitFlash - dt * 5.0);
        }
      }
      return;
    }
    elapsed += dt;
    if (!isOvertime && elapsed >= overtimeThreshold) {
      isOvertime = true;
      floatingTexts.add(FloatingText(
        text: 'TĂNG TỐC!',
        row: 3.5,
        col: 3.0,
        color: const Color(0xFFFACC15),
        isBig: true,
        duration: 1.2,
      ));
    }

    // Team-level periodic trait mechanics (Tempest lightning @ 8s, Hextech pulse @ 4s)
    for (final team in [0, 1]) {
      final tempTier = _teamMechanics[team]?['tempest'] ?? 0;
      if (tempTier > 0 && !(_tempestTriggered[team] ?? false) && elapsed >= 8.0) {
        _tempestTriggered[team] = true;
        for (final e in units.where((x) => x.alive && x.team != team)) {
          _applyCc(e, CcType.stun, 1.0 + tempTier * 0.4);
          _applyDamage(null, e, e.maxHp * (0.08 * tempTier),
              isMagic: false, canCrit: false, isTrue: true);
          effects.add(VisualEffect(
            type: VfxType.lightningArc,
            row: e.visualRow,
            col: e.visualCol,
            fromRow: 0,
            fromCol: e.visualCol,
            toRow: e.visualRow,
            toCol: e.visualCol,
            radiusHex: 0.7,
            color: const Color(0xFF38BDF8),
            duration: 0.42,
          ));
        }
      }
      final hexTier = _teamMechanics[team]?['hextech'] ?? 0;
      if (hexTier > 0) {
        _hextechTimer[team] = (_hextechTimer[team] ?? 4.0) - dt;
        if (_hextechTimer[team]! <= 0) {
          _hextechTimer[team] = 4.5;
          for (final a in units.where((x) => x.alive && x.team == team)) {
            final sh = 90.0 * hexTier;
            a.shield += sh;
            effects.add(VisualEffect(
              type: VfxType.shield,
              row: a.visualRow,
              col: a.visualCol,
              radiusHex: 0.85,
              color: const Color(0xFF06B6D4),
              duration: 0.38,
            ));
          }
        }
      }
    }

    // Update animations & timers
    for (final u in units) {
      if (!u.alive) {
        u.animState = UnitAnimState.death;
        u.deathProgress = min(1.0, u.deathProgress + dt * 1.65);
        u.hitFlash = max(0, u.hitFlash - dt * 5.0);
        continue;
      }

      final dr = u.row - u.visualRow;
      final dc = u.col - u.visualCol;
      u.visualRow += dr * (1.0 - exp(-dt * 12.0));
      u.visualCol += dc * (1.0 - exp(-dt * 12.0));
      final moveDist = sqrt(dr * dr + dc * dc);
      if (moveDist > 0.03) {
        u.walkPhase += dt * 14.0;
      }
      u.hopHeight = (moveDist * 14.0).clamp(0.0, 10.0);
      u.hitFlash = max(0, u.hitFlash - dt * 5.0);
      u.castFlash = max(0, u.castFlash - dt * 2.4);
      u.castAnim = max(0, u.castAnim - dt * 2.2);
      u.attackAnim = max(0, u.attackAnim - dt * 4.8);
      u.lungeOffsetX *= exp(-dt * 14.0);
      u.lungeOffsetY *= exp(-dt * 14.0);
      u.recoilOffsetX *= exp(-dt * 16.0);

      // Derive active animation state by priority
      if (u.castAnim > 0.15) {
        u.animState = UnitAnimState.cast;
      } else if (u.attackAnim > 0.12) {
        u.animState = UnitAnimState.attack;
      } else if (u.hitFlash > 0.45) {
        u.animState = UnitAnimState.hit;
      } else if (moveDist > 0.04) {
        u.animState = UnitAnimState.walk;
      } else {
        u.animState = UnitAnimState.idle;
      }

      // Decrement status timers
      if (u.stunTimer > 0) u.stunTimer = max(0, u.stunTimer - dt);
      if (u.freezeTimer > 0) u.freezeTimer = max(0, u.freezeTimer - dt);
      if (u.knockupTimer > 0) {
        u.knockupTimer = max(0, u.knockupTimer - dt);
        u.knockupHeight = u.knockupTimer > 0 ? sin(u.knockupTimer * 6).abs() * 18.0 + 8.0 : 0.0;
      } else {
        u.knockupHeight = 0.0;
      }
      if (u.chillTimer > 0) u.chillTimer = max(0, u.chillTimer - dt);
      if (u.tauntTimer > 0) {
        u.tauntTimer = max(0, u.tauntTimer - dt);
        if (u.tauntTimer <= 0) u.tauntTargetId = null;
      }
      if (u.untargetableTimer > 0) {
        u.untargetableTimer = max(0, u.untargetableTimer - dt);
      }
      if (u.sunderTimer > 0) u.sunderTimer = max(0, u.sunderTimer - dt);
      if (u.shredTimer > 0) u.shredTimer = max(0, u.shredTimer - dt);
      if (u.woundTimer > 0) u.woundTimer = max(0, u.woundTimer - dt);
      if (u.asBuffTimer > 0) u.asBuffTimer = max(0, u.asBuffTimer - dt);
      if (u.ccImmuneTimer > 0) u.ccImmuneTimer = max(0, u.ccImmuneTimer - dt);
      if (u.nashorTimer > 0) u.nashorTimer = max(0, u.nashorTimer - dt);
      if (u.guardbreakerTimer > 0) u.guardbreakerTimer = max(0, u.guardbreakerTimer - dt);
      if (u.challengerBuffTimer > 0) u.challengerBuffTimer = max(0, u.challengerBuffTimer - dt);
      if (u.brambleCd > 0) u.brambleCd = max(0, u.brambleCd - dt);
    }

    for (final p in projectiles) {
      p.progress += dt * p.speed;
    }
    projectiles.removeWhere((p) => p.progress >= 1.0);
    for (final fx in effects) {
      fx.age += dt;
    }
    effects.removeWhere((fx) => fx.done);
    for (final ft in floatingTexts) {
      ft.age += dt;
    }
    floatingTexts.removeWhere((ft) => ft.done);

    final speedMult = isOvertime ? 2.6 : 1.0;

    // Periodic unit ticks (snapshot list so summonUnit abilities can safely append to units)
    final unitSnapshot = List<CombatUnit>.from(units);
    for (final u in unitSnapshot) {
      if (!u.alive) continue;

      // Jade Statue heals nearby allies every 2s
      if (u.pveSpriteKey == 'jade_statue') {
        u.jadeHealTimer -= dt;
        if (u.jadeHealTimer <= 0) {
          u.jadeHealTimer = 2.0;
          for (final a in units.where((x) =>
              x.alive && x.team == u.team && !x.isSummon &&
              HexGrid.hexDistance(u.row, u.col, x.row, x.col) <= 2)) {
            _healUnit(u, a, a.maxHp * 0.04);
          }
          effects.add(VisualEffect(
            type: VfxType.heal,
            row: u.visualRow,
            col: u.visualCol,
            radiusHex: 1.5,
            color: const Color(0xFF10B981),
            duration: 0.45,
          ));
        }
        continue;
      }

      // Burn DoT (1% maxHp/s true damage!)
      if (u.burnTimer > 0) {
        u.burnTimer -= dt;
        u.burnTickAcc += dt;
        if (u.burnTickAcc >= 1.0) {
          u.burnTickAcc -= 1.0;
          _applyDamage(null, u, max(12.0, u.maxHp * 0.025),
              isMagic: false, canCrit: false, isTrue: true, isDot: true);
          if (!u.alive) continue;
        }
      }

      // Archangel's Staff (+30 AP every 5s)
      if (u.hasArchangels) {
        u.archangelTimer += dt;
        if (u.archangelTimer >= 5.0) {
          u.archangelTimer -= 5.0;
          u.ap += 30;
          floatingTexts.add(FloatingText(
            text: '+30 AP',
            row: u.visualRow,
            col: u.visualCol,
            color: const Color(0xFF93C5FD),
          ));
        }
      }

      // Crownguard (+35 AP after 8s)
      if (u.hasCrownguard && !u.crownguardTriggered) {
        u.crownguardTimer -= dt;
        if (u.crownguardTimer <= 0) {
          u.crownguardTriggered = true;
          u.ap += 35;
        }
      }

      // QSS (+4% AS every 2s)
      if (u.hasQuicksilver) {
        u.qssTickTimer -= dt;
        if (u.qssTickTimer <= 0) {
          u.qssTickTimer = 2.0;
          u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * 1.04);
        }
      }

      // Sunfire Cape (every 2s burn + wound nearest enemy within 2 hexes)
      if (u.hasSunfire) {
        u.sunfireTimer -= dt;
        if (u.sunfireTimer <= 0) {
          u.sunfireTimer = 2.0;
          final burnTarget = units
              .where((e) =>
                  e.alive &&
                  e.team != u.team &&
                  HexGrid.hexDistance(u.row, u.col, e.row, e.col) <= 2)
              .toList()
            ..sort((a, b) => a.burnTimer.compareTo(b.burnTimer));
          if (burnTarget.isNotEmpty) {
            burnTarget.first.burnTimer = 4.0;
            burnTarget.first.woundTimer = 4.0;
            effects.add(VisualEffect(
              type: VfxType.burst,
              row: burnTarget.first.visualRow,
              col: burnTarget.first.visualCol,
              radiusHex: 0.5,
              color: const Color(0xFFF97316),
              duration: 0.25,
            ));
          }
        }
      }

      // Ionic Spark / Evenshroud auras within 2 hexes
      if (u.hasIonicSpark || u.hasEvenshroud) {
        for (final e in units.where((x) =>
            x.alive &&
            x.team != u.team &&
            HexGrid.hexDistance(u.row, u.col, x.row, x.col) <= 2)) {
          if (u.hasIonicSpark) e.shredTimer = max(e.shredTimer, 0.5);
          if (u.hasEvenshroud) e.sunderTimer = max(e.sunderTimer, 0.5);
        }
      }

      // Dragon's Claw (heal 5% maxHp every 2s)
      if (u.hasDragonsClaw) {
        u.dclawTimer -= dt;
        if (u.dclawTimer <= 0) {
          u.dclawTimer = 2.0;
          _healUnit(u, u, u.maxHp * 0.05);
        }
      }

      // Redemption (heal allies within 1 hex for 15% missing HP every 5s)
      if (u.hasRedemption) {
        u.redemptionTimer -= dt;
        if (u.redemptionTimer <= 0) {
          u.redemptionTimer = 5.0;
          effects.add(VisualEffect(
            type: VfxType.heal,
            row: u.visualRow,
            col: u.visualCol,
            radiusHex: 1.4,
            color: const Color(0xFF4ADE80),
            duration: 0.5,
          ));
          for (final a in units.where((x) =>
              x.alive &&
              x.team == u.team &&
              HexGrid.hexDistance(u.row, u.col, x.row, x.col) <= 1)) {
            _healUnit(u, a, (a.maxHp - a.hp) * 0.15);
          }
        }
      }

      // Elderwood 2s stacking
      final ewTier = _teamMechanics[u.team]?['elderwood'] ?? 0;
      if (ewTier > 0 && u.traits.contains('elderwood') && u.elderwoodStacks < 5) {
        u.elderwoodTimer -= dt;
        if (u.elderwoodTimer <= 0) {
          u.elderwoodTimer = 2.0;
          u.elderwoodStacks++;
          u.armor += 10 * ewTier;
          u.mr += 10 * ewTier;
          u.ad += 4 * ewTier;
          u.ap += 5 * ewTier;
        }
      }

      // Chemtech HoT when triggered (<75% HP)
      if (u.chemtechTriggered) {
        u.chemtechHoTTimer -= dt;
        if (u.chemtechHoTTimer <= 0) {
          u.chemtechHoTTimer = 1.0;
          _healUnit(u, u, u.maxHp * 0.04);
        }
      }

      // Ranger surge timer
      if (u.rangerSurgeActive) {
        u.rangerSurgeTimer -= dt;
        if (u.rangerSurgeTimer <= 0) u.rangerSurgeActive = false;
      } else if (u.rangerTimer < 500) {
        u.rangerTimer -= dt;
        if (u.rangerTimer <= 0) {
          u.rangerTimer = 3.0;
          u.rangerSurgeActive = true;
          u.rangerSurgeTimer = 2.0;
        }
      }

      // Active Spin Whirlwind ticking
      if (u.spinTimer > 0) {
        u.spinTimer -= dt;
        u.spinTickAcc += dt;
        if (u.spinTickAcc >= 0.45) {
          u.spinTickAcc -= 0.45;
          effects.add(VisualEffect(
            type: VfxType.spinSlash,
            row: u.visualRow,
            col: u.visualCol,
            radiusHex: 1.25,
            color: u.primaryColor,
            duration: 0.32,
          ));
          final spinDmg = u.ability.power * 0.28 * (u.ap / 100.0);
          for (final e in units.where((x) =>
              x.alive &&
              x.team != u.team &&
              HexGrid.hexDistance(u.row, u.col, x.row, x.col) <= 1)) {
            _applyDamage(u, e, spinDmg, isMagic: u.ability.isMagic, canCrit: u.hasSpellCrit);
          }
        }
      }

      if (u.manaPerSec > 0 && !u.isStunned) {
        u.mana = min(u.maxMana, u.mana + u.manaPerSec * dt * speedMult);
      }

      // Skip action if stunned / knocked up / frozen
      if (u.isStunned || u.range <= 0) continue;

      final target = _findTarget(u);
      if (target == null) continue;
      u.targetId = target.uid;
      u.facingRight = target.col >= u.col;

      final dist = HexGrid.hexDistance(u.row, u.col, target.row, target.col);

      if (u.mana >= u.maxMana && dist <= max(u.range + 1, 2)) {
        u.mana = 0;
        _castAbility(u, target);
        if (u.hasBlueBuff) u.mana = min(u.maxMana, u.mana + 10);
        if (u.hasNashors) u.nashorTimer = 5.0;
        u.attackCooldown = max(u.attackCooldown, 0.32 / speedMult);
        continue;
      }

      if (dist <= u.range) {
        u.attackCooldown -= dt * speedMult;
        if (u.attackCooldown <= 0) {
          _performAttack(u, target);
          u.attackCooldown = 1.0 / u.effectiveAttackSpeed;
        }
      } else {
        u.moveCooldown -= dt * speedMult;
        if (u.moveCooldown <= 0) {
          final next = HexGrid.nextStepToward(
            u.row,
            u.col,
            target.row,
            target.col,
            _occupiedSet(exclude: u),
          );
          if (next != null) {
            u.row = next.row;
            u.col = next.col;
          }
          u.moveCooldown = 0.40;
        }
      }
    }

    // Dynamic Gargoyle Stoneplate armor/mr count
    for (final u in units) {
      if (u.alive && u.hasGargoyle) {
        final targetingMe = units
            .where((e) => e.alive && e.team != u.team && e.targetId == u.uid)
            .length;
        u.bonusArmorTemp = targetingMe * 10.0;
        u.bonusMrTemp = targetingMe * 10.0;
      } else {
        u.bonusArmorTemp = 0;
        u.bonusMrTemp = 0;
      }
    }

    // Check victory (ignore pure Jade Statues so they don't stall combat!)
    final t0Alive = units.where((u) => u.alive && u.team == 0 && u.pveSpriteKey != 'jade_statue').length;
    final t1Alive = units.where((u) => u.alive && u.team == 1 && u.pveSpriteKey != 'jade_statue').length;
    if (t0Alive == 0 || t1Alive == 0 || elapsed >= maxCombatDuration) {
      finished = true;
      int winner = -1;
      if (t0Alive > 0 && t1Alive == 0) {
        winner = 0;
      } else if (t1Alive > 0 && t0Alive == 0) {
        winner = 1;
      } else {
        final hp0 = units.where((u) => u.alive && u.team == 0).fold(0.0, (s, u) => s + u.hp);
        final hp1 = units.where((u) => u.alive && u.team == 1).fold(0.0, (s, u) => s + u.hp);
        winner = hp0 >= hp1 ? 0 : 1;
      }
      final survivors = winner == 0 ? t0Alive : t1Alive;
      result = CombatResult(
        winnerTeam: winner,
        team0Survivors: t0Alive,
        team1Survivors: t1Alive,
        damageToLoser: winner == -1
            ? 0
            : calculateTacticianDamage(stage, survivors, isPvE: isPvECombat),
        isOvertime: isOvertime,
        duration: elapsed,
      );
      _captureDamageSnapshot();
    }
  }

  void _captureDamageSnapshot() {
    lastDamageSnapshot
      ..clear()
      ..addAll(units
          .where((u) => !u.isSummon || u.totalDamageDealt > 0)
          .map((u) => DamageMeterEntry(
                unitId: u.uid,
                championId: u.championId,
                name: u.name,
                team: u.team,
                starLevel: u.starLevel,
                physDamage: u.physDamageDealt,
                magicDamage: u.magicDamageDealt,
                trueDamage: u.trueDamageDealt,
                blocked: u.damageBlocked,
                healed: u.healingDone,
              )));
    lastDamageSnapshot.sort((a, b) => b.totalDamage.compareTo(a.totalDamage));
  }

  List<DamageMeterEntry> get liveDamageMeter {
    if (finished && lastDamageSnapshot.isNotEmpty) return lastDamageSnapshot;
    final list = units
        .where((u) => !u.isSummon || u.totalDamageDealt > 0)
        .map((u) => DamageMeterEntry(
              unitId: u.uid,
              championId: u.championId,
              name: u.name,
              team: u.team,
              starLevel: u.starLevel,
              physDamage: u.physDamageDealt,
              magicDamage: u.magicDamageDealt,
              trueDamage: u.trueDamageDealt,
              blocked: u.damageBlocked,
              healed: u.healingDone,
            ))
        .toList()
      ..sort((a, b) => b.totalDamage.compareTo(a.totalDamage));
    return list;
  }

  CombatUnit? _findTarget(CombatUnit u) {
    if (u.tauntTargetId != null) {
      final taunter = units.where((e) => e.uid == u.tauntTargetId && e.alive && !e.isUntargetable).firstOrNull;
      if (taunter != null) return taunter;
    }
    CombatUnit? best;
    int bestDist = 999;
    double bestHp = double.infinity;
    for (final e in units) {
      if (!e.alive || e.team == u.team || e.isUntargetable) continue;
      final d = HexGrid.hexDistance(u.row, u.col, e.row, e.col);
      if (d < bestDist || (d == bestDist && e.hp < bestHp)) {
        bestDist = d;
        bestHp = e.hp;
        best = e;
      }
    }
    return best;
  }

  void _performAttack(CombatUnit attacker, CombatUnit target) {
    attacker.attackCount++;
    attacker.mana = min(attacker.maxMana, attacker.mana + (attacker.hasShojin ? 15 : 10));
    attacker.attackAnim = 1.0;
    attacker.animState = UnitAnimState.attack;

    if (attacker.hasGuinsoo) attacker.guinsooStacks++;
    if (attacker.hasTitans && attacker.titanStacks < 25) {
      attacker.titanStacks++;
      attacker.ad += 2;
      attacker.ap += 2;
      if (attacker.titanStacks == 25) {
        attacker.armor += 25;
        attacker.mr += 25;
        attacker.modelScale = 1.25;
      }
    }

    if (attacker.range > 1) {
      projectiles.add(Projectile(
        id: 'p_${_projSerial++}',
        team: attacker.team,
        fromRow: attacker.visualRow,
        fromCol: attacker.visualCol,
        toRow: target.visualRow,
        toCol: target.visualCol,
        color: attacker.accentColor,
      ));
    } else {
      final dc = target.col - attacker.col;
      final dr = target.row - attacker.row;
      attacker.lungeOffsetX = dc.sign * 10.0;
      attacker.lungeOffsetY = dr.sign * 10.0;
      effects.add(VisualEffect(
        type: VfxType.burst,
        row: target.visualRow,
        col: target.visualCol,
        radiusHex: 0.42,
        color: attacker.accentColor,
        duration: 0.22,
      ));
    }

    _applyDamage(attacker, target, attacker.ad, isMagic: false, canCrit: true);
    if (attacker.hasBurn) {
      target.burnTimer = 4.0;
      target.woundTimer = 4.0;
    }
    if (attacker.hasLastWhisper) target.sunderTimer = 3.0;

    // Glacial freeze chance
    if (attacker.glacialFreezeChance > 0 && _rng.nextInt(100) < attacker.glacialFreezeChance) {
      _applyCc(target, CcType.freeze, 1.4);
      effects.add(VisualEffect(
        type: VfxType.iceNova,
        row: target.visualRow,
        col: target.visualCol,
        radiusHex: 0.65,
        color: const Color(0xFF38BDF8),
        duration: 0.35,
      ));
    }

    // Demon mana burn
    if (attacker.demonManaBurnChance > 0 && _rng.nextInt(100) < attacker.demonManaBurnChance) {
      target.mana = max(0, target.mana - 18);
      attacker.mana = min(attacker.maxMana, attacker.mana + 15);
    }

    // Statikk Shiv every 3rd attack -> chain lightning + MR Shred!
    if (attacker.hasStatikk && attacker.attackCount % 3 == 0) {
      final targets = units
          .where((e) => e.alive && e.team != attacker.team)
          .toList()
        ..sort((a, b) => HexGrid.hexDistance(target.row, target.col, a.row, a.col)
            .compareTo(HexGrid.hexDistance(target.row, target.col, b.row, b.col)));
      for (final e in targets.take(4)) {
        e.shredTimer = 5.0;
        _applyDamage(attacker, e, 38, isMagic: true, canCrit: false);
        effects.add(VisualEffect(
          type: VfxType.lightningArc,
          row: e.visualRow,
          col: e.visualCol,
          fromRow: attacker.visualRow,
          fromCol: attacker.visualCol,
          toRow: e.visualRow,
          toCol: e.visualCol,
          radiusHex: 0.5,
          color: const Color(0xFF67E8F9),
          duration: 0.28,
        ));
      }
    }

    // Runaan's Hurricane secondary bolt
    if (attacker.hasRunaans) {
      final alt = units
          .where((e) => e.alive && e.team != attacker.team && e.uid != target.uid)
          .toList()
        ..sort((a, b) => HexGrid.hexDistance(attacker.row, attacker.col, a.row, a.col)
            .compareTo(HexGrid.hexDistance(attacker.row, attacker.col, b.row, b.col)));
      if (alt.isNotEmpty) {
        projectiles.add(Projectile(
          id: 'p_${_projSerial++}',
          team: attacker.team,
          fromRow: attacker.visualRow,
          fromCol: attacker.visualCol,
          toRow: alt.first.visualRow,
          toCol: alt.first.visualCol,
          color: const Color(0xFF2DD4BF),
        ));
        _applyDamage(attacker, alt.first, attacker.ad * 0.55,
            isMagic: false, canCrit: false);
      }
    }

    // Sharpshooter / Gunslinger / Twinshot / Cannoneer bounce
    if ((_teamMechanics[attacker.team]?['sharpshooter'] ?? 0) > 0 &&
        attacker.traits.any((t) =>
            t == 'sharpshooter' || t == 'gunslinger' || t == 'twinshot' || t == 'cannoneer')) {
      final alt = units
          .where((e) => e.alive && e.team != attacker.team && e.uid != target.uid)
          .toList();
      if (alt.isNotEmpty) {
        final pick = alt[_rng.nextInt(alt.length)];
        _applyDamage(attacker, pick, attacker.ad * 0.45,
            isMagic: false, canCrit: false);
      }
    }
  }

  void _castAbility(CombatUnit caster, CombatUnit primaryTarget) {
    caster.castFlash = 1.0;
    caster.castAnim = 1.0;
    caster.attackAnim = 0.85;
    caster.animState = UnitAnimState.cast;
    caster.castCount++;

    // Ionic Spark enemy punish!
    for (final e in units.where((x) =>
        x.alive &&
        x.team != caster.team &&
        x.hasIonicSpark &&
        HexGrid.hexDistance(x.row, x.col, caster.row, caster.col) <= 2)) {
      _applyDamage(e, caster, caster.maxMana * 1.4, isMagic: true, canCrit: false);
      effects.add(VisualEffect(
        type: VfxType.lightningArc,
        row: caster.visualRow,
        col: caster.visualCol,
        fromRow: e.visualRow,
        fromCol: e.visualCol,
        toRow: caster.visualRow,
        toCol: caster.visualCol,
        radiusHex: 0.4,
        color: const Color(0xFFC084FC),
        duration: 0.28,
      ));
    }

    // Academy / Spellweaver cast stacking
    final acadTier = _teamMechanics[caster.team]?['academy'] ?? 0;
    if (acadTier > 0) {
      for (final a in units.where((x) => x.alive && x.team == caster.team && !x.isSummon)) {
        a.ad += 2.5 * acadTier;
        a.ap += 3.5 * acadTier;
      }
    }

    // Spirit first-cast team AS buff
    if ((_teamMechanics[caster.team]?['spirit'] ?? 0) > 0 && !caster.spiritBuffSent) {
      caster.spiritBuffSent = true;
      for (final a in units.where((x) => x.alive && x.team == caster.team)) {
        a.asBuffAmount = max(a.asBuffAmount, 0.22);
        a.asBuffTimer = max(a.asBuffTimer, 5.0);
      }
    }

    final starScale = switch (caster.starLevel) {
      2 => 1.55,
      3 => 2.40,
      _ => 1.0,
    };
    final power = caster.ability.power * starScale * (caster.ap / 100.0);
    final isMagic = caster.ability.isMagic;
    final isTrue = caster.ability.isTrueDamage;

    void applyAbDebuffs(CombatUnit t) {
      if (caster.ability.ccType != CcType.none) {
        _applyCc(t, caster.ability.ccType, caster.ability.ccDuration > 0 ? caster.ability.ccDuration : 1.5);
      }
      if (caster.ability.sunder) t.sunderTimer = 4.0;
      if (caster.ability.shred) t.shredTimer = 4.0;
      if (caster.ability.wound || caster.hasBurn) {
        t.woundTimer = 4.0;
        if (caster.hasBurn) t.burnTimer = 4.0;
      }
    }

    switch (caster.ability.type) {
      case AbilityType.singleNuke:
        projectiles.add(Projectile(
          id: 'p_${_projSerial++}',
          team: caster.team,
          fromRow: caster.visualRow,
          fromCol: caster.visualCol,
          toRow: primaryTarget.visualRow,
          toCol: primaryTarget.visualCol,
          color: caster.primaryColor,
          isSpell: true,
          speed: 3.4,
        ));
        _applyDamage(caster, primaryTarget, power,
            isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
        applyAbDebuffs(primaryTarget);
        effects.add(VisualEffect(
          type: VfxType.burst,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: 0.9,
          color: caster.primaryColor,
        ));

      case AbilityType.aoeBlast:
        final radius = max(1, caster.ability.radius);
        final isIce = caster.ability.vfxStyle == 'ice';
        effects.add(VisualEffect(
          type: isIce ? VfxType.iceNova : VfxType.ring,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: radius.toDouble() + 0.3,
          color: caster.primaryColor,
        ));
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            HexGrid.hexDistance(primaryTarget.row, primaryTarget.col, x.row, x.col) <= radius)) {
          _applyDamage(caster, e, power,
              isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(e);
        }

      case AbilityType.lineShot:
        final targets = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)));
        for (int i = 0; i < min(3, targets.length); i++) {
          final t = targets[i];
          projectiles.add(Projectile(
            id: 'p_${_projSerial++}',
            team: caster.team,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: t.visualRow,
            toCol: t.visualCol,
            color: caster.accentColor,
            isSpell: true,
            speed: 4.5,
          ));
          _applyDamage(caster, t, power * (i == 0 ? 1.0 : 0.72),
              isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(t);
        }

      case AbilityType.shieldBuff:
        final shieldVal = (caster.ability.shieldPower > 0 ? caster.ability.shieldPower : power * 0.95) * starScale;
        caster.shield += shieldVal;
        effects.add(VisualEffect(
          type: VfxType.shield,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: 0.95,
          color: const Color(0xFF38BDF8),
        ));
        floatingTexts.add(FloatingText(
          text: '+${shieldVal.round()} K',
          row: caster.visualRow,
          col: caster.visualCol,
          color: const Color(0xFF7DD3FC),
        ));
        _applyDamage(caster, primaryTarget, power * 0.45,
            isMagic: isMagic, canCrit: false);
        applyAbDebuffs(primaryTarget);

      case AbilityType.healTeam:
        final allies = units.where((a) => a.alive && a.team == caster.team && !a.isSummon).toList()
          ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
        for (final ally in allies.take(max(2, caster.ability.radius))) {
          _healUnit(caster, ally, power * 0.75);
          effects.add(VisualEffect(
            type: VfxType.heal,
            row: ally.visualRow,
            col: ally.visualCol,
            radiusHex: 0.9,
            color: const Color(0xFF34D399),
          ));
        }

      case AbilityType.assassinStrike:
        final weakest = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => a.hp.compareTo(b.hp));
        final t = weakest.isNotEmpty ? weakest.first : primaryTarget;
        effects.add(VisualEffect(
          type: VfxType.burst,
          row: t.visualRow,
          col: t.visualCol,
          radiusHex: 0.85,
          color: const Color(0xFFF43F5E),
        ));
        _applyDamage(caster, t, power, isMagic: isMagic, canCrit: true, isTrue: isTrue);
        applyAbDebuffs(t);

      case AbilityType.multiShot:
        final enemies = units.where((e) => e.alive && e.team != caster.team).toList()..shuffle(_rng);
        for (final e in enemies.take(max(2, caster.ability.radius))) {
          projectiles.add(Projectile(
            id: 'p_${_projSerial++}',
            team: caster.team,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: e.visualRow,
            toCol: e.visualCol,
            color: caster.accentColor,
            isSpell: true,
            speed: 3.8,
          ));
          _applyDamage(caster, e, power,
              isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(e);
        }

      case AbilityType.spinWhirlwind:
        caster.spinTimer = 1.6;
        caster.spinTickAcc = 0.45;
        if (caster.ability.shieldPower > 0) {
          caster.shield += caster.ability.shieldPower * starScale;
        }
        effects.add(VisualEffect(
          type: VfxType.spinSlash,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: 1.35,
          color: caster.primaryColor,
          duration: 0.45,
        ));

      case AbilityType.laserBeam:
        final far = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)));
        final endTarget = far.isNotEmpty ? far.first : primaryTarget;
        effects.add(VisualEffect(
          type: VfxType.laserBeam,
          row: caster.visualRow,
          col: caster.visualCol,
          fromRow: caster.visualRow,
          fromCol: caster.visualCol,
          toRow: endTarget.visualRow,
          toCol: endTarget.visualCol,
          radiusHex: 0.5,
          color: caster.primaryColor,
          duration: 0.45,
        ));
        for (final e in units.where((x) => x.alive && x.team != caster.team).take(max(2, caster.ability.radius))) {
          _applyDamage(caster, e, power, isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(e);
        }

      case AbilityType.meteorStrike:
        final radius = max(1, caster.ability.radius);
        effects.add(VisualEffect(
          type: VfxType.meteor,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: radius.toDouble() + 0.25,
          color: caster.primaryColor,
          duration: 0.65,
        ));
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            HexGrid.hexDistance(primaryTarget.row, primaryTarget.col, x.row, x.col) <= radius)) {
          _applyDamage(caster, e, power, isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(e);
        }

      case AbilityType.knockupSlam:
        final radius = max(1, caster.ability.radius);
        effects.add(VisualEffect(
          type: VfxType.knockupCrack,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: radius.toDouble() + 0.2,
          color: const Color(0xFFFACC15),
          duration: 0.55,
        ));
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            HexGrid.hexDistance(primaryTarget.row, primaryTarget.col, x.row, x.col) <= radius)) {
          _applyDamage(caster, e, power, isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          _applyCc(e, caster.ability.ccType == CcType.none ? CcType.knockup : caster.ability.ccType,
              caster.ability.ccDuration > 0 ? caster.ability.ccDuration : 1.5);
          if (caster.ability.sunder) e.sunderTimer = 4.0;
          if (caster.ability.shred) e.shredTimer = 4.0;
          if (caster.ability.wound) e.woundTimer = 4.0;
        }

      case AbilityType.dashStrike:
        final oldR = caster.visualRow;
        final oldC = caster.visualCol;
        final alt = HexGrid.nextStepToward(caster.row, caster.col, primaryTarget.row, primaryTarget.col, _occupiedSet(exclude: caster));
        if (alt != null && HexGrid.hexDistance(alt.row, alt.col, primaryTarget.row, primaryTarget.col) >= 1) {
          caster.row = alt.row;
          caster.col = alt.col;
        }
        effects.add(VisualEffect(
          type: VfxType.dashTrail,
          row: oldR,
          col: oldC,
          fromRow: oldR,
          fromCol: oldC,
          toRow: caster.row.toDouble(),
          toCol: caster.col.toDouble(),
          radiusHex: 0.65,
          color: caster.accentColor,
          duration: 0.38,
        ));
        if (caster.ability.shieldPower > 0) caster.shield += caster.ability.shieldPower * starScale;
        if (caster.ability.asBuff > 0) {
          caster.asBuffAmount = max(caster.asBuffAmount, caster.ability.asBuff);
          caster.asBuffTimer = 4.0;
        }
        _applyDamage(caster, primaryTarget, power, isMagic: isMagic, canCrit: true, isTrue: isTrue);
        applyAbDebuffs(primaryTarget);

      case AbilityType.chainLightning:
        final enemies = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(primaryTarget.row, primaryTarget.col, a.row, a.col)
              .compareTo(HexGrid.hexDistance(primaryTarget.row, primaryTarget.col, b.row, b.col)));
        CombatUnit prev = caster;
        for (final e in enemies.take(max(3, caster.ability.radius))) {
          effects.add(VisualEffect(
            type: VfxType.lightningArc,
            row: e.visualRow,
            col: e.visualCol,
            fromRow: prev.visualRow,
            fromCol: prev.visualCol,
            toRow: e.visualRow,
            toCol: e.visualCol,
            radiusHex: 0.55,
            color: caster.primaryColor,
            duration: 0.38,
          ));
          _applyDamage(caster, e, power * 0.85, isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(e);
          prev = e;
        }

      case AbilityType.summonUnit:
        final sumKey = caster.ability.summonId ?? 'sand_soldier';
        _spawnSummonNear(
          team: caster.team,
          name: sumKey == 'sand_soldier'
              ? 'Lính Cát'
              : sumKey == 'ghoul'
                  ? 'Ma Sương'
                  : sumKey == 'turret'
                      ? 'Ụ Súng'
                      : 'Triệu Hồi',
          spriteKey: sumKey,
          row: primaryTarget.row,
          col: primaryTarget.col,
          hp: 340.0 * starScale,
          ad: 40.0 * starScale,
          range: sumKey == 'turret' ? 3 : 1,
          color: caster.primaryColor,
        );
        effects.add(VisualEffect(
          type: VfxType.goldSpark,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: 1.0,
          color: caster.accentColor,
        ));
        _applyDamage(caster, primaryTarget, power * 0.6, isMagic: isMagic, canCrit: false);

      case AbilityType.empowerBuff:
        caster.asBuffAmount = max(caster.asBuffAmount, caster.ability.asBuff > 0 ? caster.ability.asBuff : 0.45);
        caster.asBuffTimer = 5.0;
        if (caster.ability.shieldPower > 0) caster.shield += caster.ability.shieldPower * starScale;
        effects.add(VisualEffect(
          type: VfxType.goldSpark,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: 0.9,
          color: const Color(0xFFFACC15),
        ));
        _applyDamage(caster, primaryTarget, power, isMagic: isMagic, canCrit: true, isTrue: isTrue);

      case AbilityType.executeStrike:
        final bonusMult = primaryTarget.hp < primaryTarget.maxHp * 0.45 ? 1.55 : 1.0;
        effects.add(VisualEffect(
          type: VfxType.burst,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: 0.95,
          color: const Color(0xFFF43F5E),
        ));
        final wasAlive = primaryTarget.alive;
        _applyDamage(caster, primaryTarget, power * bonusMult,
            isMagic: isMagic, canCrit: true, isTrue: isTrue);
        applyAbDebuffs(primaryTarget);
        if (wasAlive && !primaryTarget.alive) {
          caster.mana = min(caster.maxMana, caster.mana + caster.maxMana * 0.45);
        }
    }

    // Mage double cast!
    final mageTier = _teamMechanics[caster.team]?['mage'] ?? 0;
    if (mageTier > 0 && !caster.isMageDoubleCast && caster.traits.contains('mage')) {
      caster.isMageDoubleCast = true;
      _castAbility(caster, primaryTarget);
      caster.isMageDoubleCast = false;
    }
  }

  void _healUnit(CombatUnit? healer, CombatUnit target, double amount) {
    if (!target.alive || amount <= 0) return;
    final actual = amount * (target.woundTimer > 0 ? 0.67 : 1.0);
    final before = target.hp;
    target.hp = min(target.maxHp, target.hp + actual);
    final diff = target.hp - before;
    if (diff > 1 && healer != null) healer.healingDone += diff;
    if (diff >= 12) {
      floatingTexts.add(FloatingText(
        text: '+${diff.round()}',
        row: target.visualRow - 0.1,
        col: target.visualCol,
        color: const Color(0xFF4ADE80),
      ));
    }
  }

  void _applyDamage(
    CombatUnit? attacker,
    CombatUnit target,
    double rawDamage, {
    required bool isMagic,
    required bool canCrit,
    bool isTrue = false,
    bool isDot = false,
  }) {
    if (!target.alive) return;
    double dmg = rawDamage;

    if (attacker != null) {
      double amp = attacker.damageAmp;
      if (attacker.guardbreakerTimer > 0) amp += 0.25;
      if (attacker.pentakillTakedowns > 0) amp += 0.08 * min(5, attacker.pentakillTakedowns);
      dmg *= (1.0 + amp);
      if (isOvertime) dmg *= 1.5;
      if (attacker.hasGiantSlayer && target.maxHp >= 1600) dmg *= 1.25;
    }

    bool isCrit = false;
    if (attacker != null && canCrit && !isTrue && _rng.nextDouble() < attacker.critChance) {
      isCrit = true;
      double cMult = attacker.critDamage;
      if (target.hasBramble) cMult = 1.0 + (cMult - 1.0) * 0.5;
      dmg *= cMult;
    }

    // Effective true-damage split from Void / True Damage trait
    double truePart = isTrue ? dmg : 0.0;
    double mitPart = isTrue ? 0.0 : dmg;
    if (!isTrue && attacker != null && attacker.trueDamageRatio > 0) {
      truePart = dmg * attacker.trueDamageRatio;
      mitPart = dmg * (1.0 - attacker.trueDamageRatio);
    }

    if (mitPart > 0) {
      double resist = isMagic
          ? (target.mr + target.bonusMrTemp) * (target.shredTimer > 0 ? 0.70 : 1.0)
          : (target.armor + target.bonusArmorTemp) * (target.sunderTimer > 0 ? 0.70 : 1.0);
      final mitigation = 100.0 / (100.0 + max(0.0, resist));
      double dr = target.damageReduction;
      if (target.hasSteadfast) dr = (dr + (target.hp > target.maxHp * 0.5 ? 0.15 : 0.08)).clamp(0.0, 0.75);
      final after = mitPart * mitigation * (1.0 - dr);
      target.damageBlocked += max(0, mitPart - after);
      mitPart = after;
    }

    dmg = max(1.0, mitPart + truePart);

    // Record attacker damage meter BEFORE shield absorption
    if (attacker != null) {
      if (truePart > 0) attacker.trueDamageDealt += truePart;
      if (isMagic) {
        attacker.magicDamageDealt += mitPart;
      } else {
        attacker.physDamageDealt += mitPart;
      }
      // Guardbreaker proc when striking a shielded enemy!
      if (attacker.hasGuardbreaker && target.shield > 0) {
        attacker.guardbreakerTimer = 3.0;
      }
    }

    // Titan's Resolve stack on hit taken
    if (!isDot && target.hasTitans && target.titanStacks < 25) {
      target.titanStacks++;
      target.ad += 2;
      target.ap += 2;
      if (target.titanStacks == 25) {
        target.armor += 25;
        target.mr += 25;
        target.modelScale = 1.25;
      }
    }

    // Bramble Vest AoE reflect every 2s
    if (!isDot && target.hasBramble && target.brambleCd <= 0 && attacker != null) {
      target.brambleCd = 2.0;
      for (final e in units.where((x) =>
          x.alive && x.team != target.team && HexGrid.hexDistance(target.row, target.col, x.row, x.col) <= 1)) {
        _applyDamage(target, e, 100, isMagic: true, canCrit: false, isDot: true);
      }
    }

    if (target.shield > 0) {
      if (target.shield >= dmg) {
        target.shield -= dmg;
        target.damageBlocked += dmg;
        dmg = 0;
      } else {
        target.damageBlocked += target.shield;
        dmg -= target.shield;
        target.shield = 0;
      }
    }

    target.hp -= dmg;
    target.hitFlash = isDot ? 0.25 : 1.0;
    if (!isDot && attacker != null) {
      final pushDir = target.visualCol >= attacker.visualCol ? 1.0 : -1.0;
      target.recoilOffsetX = pushDir * (isCrit ? 6.5 : 3.5);
    }
    target.mana = min(target.maxMana, target.mana + (dmg * 0.04).clamp(1.0, 8.0));

    // HP-threshold item & trait procs
    final hpPct = target.hp / max(1, target.maxHp);
    if (target.alive && hpPct <= 0.75 && !target.chemtechTriggered &&
        target.traits.contains('chemtech') && (_teamMechanics[target.team]?['chemtech'] ?? 0) > 0) {
      target.chemtechTriggered = true;
      target.damageReduction = (target.damageReduction + 0.15).clamp(0.0, 0.7);
      target.asBuffAmount = max(target.asBuffAmount, 0.35);
      target.asBuffTimer = 8.0;
    }
    if (target.alive && hpPct <= 0.60 && !target.sterakTriggered && target.hasSteraks) {
      target.sterakTriggered = true;
      final boost = target.maxHp * 0.25;
      target.maxHp += boost;
      target.hp += boost;
      target.ad *= 1.35;
      target.modelScale = max(target.modelScale, 1.18);
    }
    if (target.alive && hpPct <= 0.60 && !target.edgeOfNightTriggered && target.hasEdgeOfNight) {
      target.edgeOfNightTriggered = true;
      target.untargetableTimer = 1.5;
      target.stunTimer = 0;
      target.freezeTimer = 0;
      target.burnTimer = 0;
      target.asBuffAmount = max(target.asBuffAmount, 0.15);
      target.asBuffTimer = max(target.asBuffTimer, 5.0);
      for (final enemy in units.where((x) => x.targetId == target.uid)) {
        enemy.targetId = null;
      }
    }
    if (target.alive && hpPct <= 0.40 && !target.btShieldTriggered && target.hasBloodthirster) {
      target.btShieldTriggered = true;
      target.shield += target.maxHp * 0.25;
    }
    if (target.alive && hpPct <= 0.40 && !target.vowTriggered && target.hasProtectorsVow) {
      target.vowTriggered = true;
      target.shield += target.maxHp * 0.25;
      target.armor += 20;
      target.mr += 20;
    }

    // Lifesteal & Hextech Gunblade ally heal
    if (attacker != null && dmg > 0) {
      if (attacker.lifesteal > 0) _healUnit(attacker, attacker, dmg * attacker.lifesteal);
      if (attacker.hasGunblade) {
        final lowAlly = units.where((a) => a.alive && a.team == attacker.team && a.uid != attacker.uid).toList()
          ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
        if (lowAlly.isNotEmpty) _healUnit(attacker, lowAlly.first, dmg * 0.20);
      }
    }

    if (dmg >= 1 && (!isDot || dmg >= 15)) {
      floatingTexts.add(FloatingText(
        text: isCrit ? '${dmg.round()}!' : '${dmg.round()}',
        row: target.visualRow - 0.15,
        col: target.visualCol + (_rng.nextDouble() - 0.5) * 0.25,
        color: isTrue
            ? const Color(0xFFFFFFFF)
            : isCrit
                ? const Color(0xFFFDE047)
                : isMagic
                    ? const Color(0xFF93C5FD)
                    : const Color(0xFFFB923C),
        isBig: isCrit,
      ));
    }

    if (target.hp <= 0) {
      target.hp = 0;
      target.alive = false;
      target.animState = UnitAnimState.death;
      target.deathProgress = 0.0;
      target.lastDeathRow = target.visualRow;
      target.lastDeathCol = target.visualCol;

      // Authentic Krug mechanic: surviving Krugs heal to full when another Krug dies!
      if (target.pveSpriteKey == 'krug') {
        for (final other in units.where((x) => x.alive && x.pveSpriteKey == 'krug')) {
          other.hp = other.maxHp;
          other.krugEnraged = true;
          floatingTexts.add(FloatingText(
            text: 'HỒI ĐẦY!',
            row: other.visualRow,
            col: other.visualCol,
            color: const Color(0xFFFACC15),
          ));
        }
      }

      // Takedown bonuses: Blue Buff, Challenger dash, Pentakill ramp
      if (attacker != null && attacker.alive) {
        if (attacker.hasBlueBuff) attacker.damageAmp += 0.08;
        if (attacker.traits.contains('pentakill') || (_teamMechanics[attacker.team]?['pentakill'] ?? 0) > 0) {
          attacker.pentakillTakedowns++;
        }
        if ((_teamMechanics[attacker.team]?['challenger'] ?? 0) > 0 ||
            (_teamMechanics[attacker.team]?['edgelord'] ?? 0) > 0) {
          attacker.challengerBuffTimer = 2.5;
        }
      }
    }
  }

  CombatResult runToCompletion() {
    const dt = 1.0 / 30.0;
    int safety = 0;
    while (!finished && safety < 2400) {
      tick(dt);
      safety++;
    }
    if (!finished) {
      finished = true;
      _captureDamageSnapshot();
    }
    return result ??
        CombatResult(
          winnerTeam: -1,
          team0Survivors: 0,
          team1Survivors: 0,
          damageToLoser: 0,
          isOvertime: true,
          duration: maxCombatDuration,
        );
  }
}
