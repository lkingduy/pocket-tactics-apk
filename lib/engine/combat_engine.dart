import 'dart:math';
import 'package:flutter/painting.dart';
import '../data/anomalies_powerups_data.dart';
import '../data/augments_data.dart';
import '../data/champion_combat_profiles.dart';
import '../data/charms_wisps_data.dart';
import '../data/items_data.dart';
import '../models/augment.dart';
import '../models/combat_state.dart';
import '../models/player_state.dart';
import '../models/rank_models.dart';
import '../models/set_definition.dart';
import '../models/unit_instance.dart';
import 'ability_pipeline.dart';
import 'hex_grid.dart';
import 'synergy_calculator.dart';
import 'trait_mechanics.dart';
import 'unit_stat_calculator.dart';

class CombatEngine {
  static const double overtimeThreshold = 30.0;
  static const double maxCombatDuration = 48.0;

  final SetDefinition set;
  final int stage;
  final RankTier rankTier;
  final int rankDivision;
  final List<List<int>> spotlightHexes;
  final String? activeGalaxyId;
  final String? activePortalId;
  final String? elementalHexType;
  final List<String> collabChampionIds;
  final bool headless;
  late final Map<String, Set<String>> _mechTraitIds =
      TraitMechanics.buildMechanicTraitMap(set);
  final List<CombatUnit> units = [];
  final List<Projectile> projectiles = [];
  final List<VisualEffect> effects = [];
  final List<CombatParticle> particles = [];
  final List<FloatingText> floatingTexts = [];
  final List<ScheduledCombatAction> _scheduledActions = [];
  final List<DamageMeterEntry> lastDamageSnapshot = [];
  /// Permanent stacks earned mid-combat (unitId -> statKey -> delta) for persistence.
  final Map<String, Map<String, int>> permanentUnitStacks = {};
  final Random _rng;

  static const int maxParticles = 360;
  double hitStopTimer = 0.0;
  double shakeTrauma = 0.0;
  double screenFlash = 0.0;
  Color screenFlashColor = const Color(0xFFFFFFFF);
  int starcallerHealTeam0 = 0;
  int starcallerHealTeam1 = 0;

  final Map<int, Map<String, int>> _teamMechanics = {0: {}, 1: {}};
  final Map<int, bool> _tempestTriggered = {0: false, 1: false};
  final Map<int, bool> _freljordTriggered = {0: false, 1: false};
  final Map<int, bool> _shurimaTriggered = {0: false, 1: false};
  final Map<int, bool> _dragonlordTriggered = {0: false, 1: false};
  final Map<int, bool> _kda8sTriggered = {0: false, 1: false};
  final Map<int, bool> _teamStarcallerUsed = {0: false, 1: false};
  final Map<int, bool> _teamSoulboundUsed = {0: false, 1: false};
  final Map<int, double> _hextechTimer = {0: 4.0, 1: 4.0};
  final Map<int, double> _chronoTimer = {0: 4.0, 1: 4.0};
  final Map<int, double> _oceanTimer = {0: 3.0, 1: 3.0};
  final Map<int, double> _discoTimer = {0: 3.0, 1: 3.0};
  final Map<int, double> _skirmisherTimer = {0: 1.0, 1: 1.0};
  final Map<int, bool> _teamHasZephyr = {0: false, 1: false};
  final Map<int, Set<int>> _teamShroudCols = {0: <int>{}, 1: <int>{}};
  final Map<int, int> combatBonusGold = {0: 0, 1: 0};

  double elapsed = 0;
  bool isOvertime = false;
  bool finished = false;
  bool isPvECombat = false;
  CombatResult? result;
  int _projSerial = 1;
  int _summonSerial = 1;

  /// Centralized cost-aware star scaling helpers shared across combat, UI, and board rendering.
  static double starHpMult(int starLevel, int cost) => switch (starLevel) {
        2 => 1.80,
        3 => cost >= 5 ? 4.50 : (cost == 4 ? 3.75 : (cost == 3 ? 3.40 : 3.24)),
        >= 4 => cost >= 5 ? 7.20 : (cost == 4 ? 6.00 : 5.40),
        _ => 1.0,
      };

  static double starAdMult(int starLevel, int cost) => switch (starLevel) {
        2 => 1.50,
        3 => cost >= 5 ? 3.60 : (cost == 4 ? 2.85 : (cost == 3 ? 2.45 : 2.25)),
        >= 4 => cost >= 5 ? 5.00 : (cost == 4 ? 4.00 : 3.40),
        _ => 1.0,
      };

  static double starSkillMult(int starLevel, int cost, {required bool isMagic}) =>
      switch (starLevel) {
        2 => isMagic ? 1.55 : 1.50,
        3 => cost >= 5
            ? (isMagic ? 10.50 : 9.00)
            : (cost == 4
                ? (isMagic ? 5.20 : 4.60)
                : (cost == 3
                    ? (isMagic ? 3.20 : 2.95)
                    : (isMagic ? 2.55 : 2.35))),
        >= 4 => cost >= 5
            ? (isMagic ? 16.0 : 14.0)
            : (cost == 4
                ? (isMagic ? 8.50 : 7.50)
                : (cost == 3
                    ? (isMagic ? 5.50 : 4.80)
                    : (isMagic ? 4.40 : 3.70))),
        _ => 1.0,
      };

  static double starShieldMult(int starLevel, int cost) => switch (starLevel) {
        2 => 1.55,
        3 => cost >= 5 ? 6.0 : (cost == 4 ? 3.80 : (cost == 3 ? 2.80 : 2.40)),
        >= 4 => cost >= 5 ? 9.0 : (cost == 4 ? 5.50 : 4.00),
        _ => 1.0,
      };

  static double starCcMult(int starLevel, int cost) => switch (starLevel) {
        2 => 1.10,
        3 => cost >= 5 ? 1.65 : (cost == 4 ? 1.35 : 1.18),
        >= 4 => 1.85,
        _ => 1.0,
      };

  static int starRadiusBonus(int starLevel, int cost) {
    if (starLevel >= 4) return 2;
    if (starLevel >= 3 && cost >= 5) return 2;
    if (starLevel >= 3 && cost >= 3) return 1;
    return 0;
  }

  static int starTargetBonus(int starLevel, int cost) {
    if (starLevel >= 3 && cost >= 5) return 6;
    if (starLevel >= 4) return 4;
    if (starLevel >= 3 && cost == 4) return 3;
    if (starLevel >= 3 && cost == 3) return 2;
    return 0;
  }

  void addShake(double amount) {
    if (headless) return;
    shakeTrauma = (shakeTrauma + amount).clamp(0.0, 0.50);
  }

  void triggerFlash(Color color, double intensity) {
    if (headless) return;
    if (intensity >= screenFlash) {
      screenFlashColor = color;
    }
    screenFlash = max(screenFlash, intensity).clamp(0.0, 0.45);
  }

  void _addParticle(CombatParticle p) {
    if (headless) return;
    if (particles.length >= maxParticles) {
      particles.removeAt(0);
    }
    particles.add(p);
  }

  void _spawnBurstParticles(
    double row,
    double col, {
    required int count,
    required Color color,
    Color? coreColor,
    ParticleShape shape = ParticleShape.spark,
    double speed = 2.6,
    double size = 6.0,
    double endSize = 1.0,
    double duration = 0.42,
    double z = 8.0,
    double vz = 48.0,
    double gravity = 140.0,
    double drag = 2.8,
    bool additive = true,
    bool bounceOnGround = false,
  }) {
    if (headless) return;
    for (int i = 0; i < count; i++) {
      final a = (i / max(1, count)) * 2 * pi + (_rng.nextDouble() - 0.5) * 0.5;
      final sp = speed * (0.45 + _rng.nextDouble() * 0.85);
      _addParticle(CombatParticle(
        row: row + (_rng.nextDouble() - 0.5) * 0.14,
        col: col + (_rng.nextDouble() - 0.5) * 0.14,
        vRow: sin(a) * sp,
        vCol: cos(a) * sp,
        z: z + _rng.nextDouble() * 5.0,
        vz: vz * (0.5 + _rng.nextDouble() * 0.9),
        gravity: gravity,
        drag: drag,
        size: size * (0.7 + _rng.nextDouble() * 0.55),
        endSize: endSize,
        color: color,
        coreColor: coreColor,
        duration: duration * (0.75 + _rng.nextDouble() * 0.45),
        rotation: a,
        vRot: (_rng.nextDouble() - 0.5) * 10.0,
        shape: shape,
        additive: additive,
        bounceOnGround: bounceOnGround,
      ));
    }
  }

  void _spawnElementalParticles(double row, double col, VfxElement elem, {int count = 8, double speed = 2.4}) {
    final shape = switch (elem) {
      VfxElement.ice => ParticleShape.shard,
      VfxElement.fire => ParticleShape.flame,
      VfxElement.lightning => ParticleShape.diamond,
      VfxElement.light => ParticleShape.star,
      VfxElement.music => ParticleShape.diamond,
      VfxElement.nature => ParticleShape.plus,
      VfxElement.wind => ParticleShape.ring,
      _ => ParticleShape.spark,
    };
    _spawnBurstParticles(
      row,
      col,
      count: count,
      color: elem.primary,
      coreColor: elem.core,
      shape: shape,
      speed: speed,
      size: elem == VfxElement.fire ? 7.5 : 5.8,
      endSize: 0.8,
      duration: 0.42,
      vz: elem == VfxElement.fire ? 65.0 : 42.0,
      gravity: elem == VfxElement.fire ? -25.0 : 120.0,
    );
  }

  /// Exact authentic TFT / TFT Mobile Tactician damage formula (Patch 16.1–19.2b):
  /// Total = Stage Base Damage + 1 per surviving enemy champion.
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
      3 => 6,
      4 => 7,
      5 => 10,
      6 => 12,
      7 => 17,
      _ => 22,
    };
    return stageDmg + survivors;
  }

  CombatEngine({
    required this.set,
    required PlayerState player,
    PlayerState? enemyPlayer,
    int? pveStage,
    int? pveRound,
    this.stage = 1,
    this.rankTier = RankTier.bronze,
    this.rankDivision = 5,
    this.spotlightHexes = const [],
    this.activeGalaxyId,
    this.activePortalId,
    this.elementalHexType,
    this.collabChampionIds = const [],
    this.headless = false,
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
    _checkTacticiansTrifecta(player, team: 0);
    if (enemyPlayer != null) {
      _checkTacticiansTrifecta(enemyPlayer, team: 1);
    }
    if (headless) {
      effects.clear();
      floatingTexts.clear();
      particles.clear();
    }
  }

  void _checkTacticiansTrifecta(PlayerState p, {required int team}) {
    final owned = <String>{
      ...p.itemBag,
      for (final u in p.units) ...u.itemIds,
    };
    if (owned.contains('tacticians_crown') &&
        owned.contains('tacticians_cape') &&
        owned.contains('tacticians_shield')) {
      combatBonusGold[team] = (combatBonusGold[team] ?? 0) + 10;
      final anchor = units.where((u) => u.alive && u.team == team).firstOrNull;
      if (anchor != null) {
        floatingTexts.add(FloatingText(
          text: 'BỘ BA CHIẾN THUẬT! +10g',
          row: anchor.visualRow - 0.35,
          col: anchor.visualCol,
          color: const Color(0xFFFACC15),
          isBig: true,
        ));
      }
    }
  }

  bool _isSpotlight(int row, int col) =>
      spotlightHexes.any((h) => h.length == 2 && h[0] == row && h[1] == col);

  static const Set<String> _singleUnitHeroAugmentIds = {
    's8_hero_carry_blade',
    's8_hero_carry_spell',
    's8_hero_tank_titan',
  };

  StatBonus _augmentBonus(PlayerState p) {
    var b = const StatBonus();
    for (final aid in p.augmentIds) {
      if (_singleUnitHeroAugmentIds.contains(aid)) continue;
      final a = AugmentsData.byId(aid);
      if (a != null &&
          (a.effectType == AugmentEffectType.combatStats ||
              a.effectType == AugmentEffectType.prismaticQuest ||
              a.effectType == AugmentEffectType.hackedDual ||
              a.effectType == AugmentEffectType.extraMaxUnits ||
              a.effectType == AugmentEffectType.bonusEmblem ||
              a.effectType == AugmentEffectType.bonusSupport ||
              a.effectType == AugmentEffectType.bonusSeasonalItem ||
              a.effectType == AugmentEffectType.heroBuff)) {
        b = b + a.combatBonus;
      }
    }
    // S3 Dwarf Planet Galaxy
    if (activeGalaxyId == 'dwarf_planet') {
      b = b + const StatBonus(hp: 100, attackSpeed: 0.10);
    }
    // S12 Active Charm
    final charm = CharmsWispsData.byId(p.activeCharmId);
    if (charm != null && charm.effectType == 'buff') {
      b = b + charm.bonus;
    }
    // S18 Active Forest Wisp
    final wisp = CharmsWispsData.byId(p.activeWispId);
    if (wisp != null && wisp.effectType == 'buff') {
      b = b + wisp.bonus;
    }
    // S17 Space God Boon
    final boon = AnomaliesPowerUpsData.godById(p.activeGodBoonId);
    if (boon != null) {
      b = b + boon.boonBonus;
    }
    // Support items grant distinct team-wide aura bonuses
    for (final u in p.boardUnits) {
      for (final iid in u.itemIds) {
        final it = ItemsData.byId(iid);
        if (it?.passiveKey == 'support_aura') {
          if (iid == 'sup_zekes') {
            b = b + const StatBonus(attackSpeed: 0.25);
          } else if (iid == 'sup_locket') {
            b = b + const StatBonus(shield: 200, armor: 15, mr: 15);
          } else if (iid == 'sup_chalice') {
            b = b + const StatBonus(ap: 25, manaPerSec: 2);
          } else if (iid == 'sup_randuins') {
            b = b + const StatBonus(armor: 35, mr: 35, damageReduction: 0.10);
          } else if (iid == 'sup_aegis') {
            b = b + const StatBonus(armor: 25, mr: 25, attackSpeed: 0.15);
          } else if (iid == 'sup_moonstone') {
            b = b + const StatBonus(shield: 180);
          } else if (iid == 'sup_knights_vow') {
            b = b + const StatBonus(hp: 150, lifesteal: 0.10);
          } else {
            b = b + const StatBonus(hp: 60, attackSpeed: 0.06, armor: 8, mr: 8);
          }
        }
      }
    }
    return b;
  }

  void _spawnTeam(PlayerState p, {required int team, required bool mirror}) {
    final board = p.boardUnits;
    final syn = SynergyCalculator.calculate(
      board,
      set,
      collabChampionIds: collabChampionIds,
    );
    final activeTraitCount = syn.traits.where((t) => t.isActive).length;
    final hasTeamDragon = board.any((u) => set.getChampion(u.championId)?.isDragon ?? false);
    final isSet19Kda = set.seasonNumber == 19 && set.getTrait('kda') != null;
    final augBonus = _augmentBonus(p);
    _teamMechanics[team] = Map<String, int>.from(syn.activeMechanics);

    final heroAugmentIds = p.augmentIds
        .where((aid) => _singleUnitHeroAugmentIds.contains(aid))
        .toList();
    String? carryHeroUnitId;
    String? tankHeroUnitId;
    if (heroAugmentIds.isNotEmpty && board.isNotEmpty) {
      final hasCarryHero = heroAugmentIds.any((aid) => aid != 's8_hero_tank_titan');
      final hasTankHero = heroAugmentIds.contains('s8_hero_tank_titan');
      final explicit = board.where((u) => u.heroAugmentActive).firstOrNull;
      if (hasCarryHero) {
        if (explicit != null && !hasTankHero) {
          carryHeroUnitId = explicit.id;
        } else {
          final byCarry = List<UnitInstance>.from(board)
            ..sort((a, b) {
              final ca = set.getChampion(a.championId);
              final cb = set.getChampion(b.championId);
              final scoreA = (ca?.cost ?? 1) * 10 +
                  a.itemIds.length * 6 +
                  a.starLevel * 8 +
                  ((ca?.range ?? 1) > 1 ? 6 : 0);
              final scoreB = (cb?.cost ?? 1) * 10 +
                  b.itemIds.length * 6 +
                  b.starLevel * 8 +
                  ((cb?.range ?? 1) > 1 ? 6 : 0);
              return scoreB.compareTo(scoreA);
            });
          carryHeroUnitId = byCarry.first.id;
        }
      }
      if (hasTankHero) {
        if (explicit != null && !hasCarryHero) {
          tankHeroUnitId = explicit.id;
        } else {
          final byTank = List<UnitInstance>.from(board)
            ..sort((a, b) {
              final ca = set.getChampion(a.championId);
              final cb = set.getChampion(b.championId);
              final scoreA = ((ca?.range ?? 1) <= 1 ? 1000 : 0) +
                  (ca?.hp ?? 500) +
                  a.starLevel * 200;
              final scoreB = ((cb?.range ?? 1) <= 1 ? 1000 : 0) +
                  (cb?.hp ?? 500) +
                  b.starLevel * 200;
              return scoreB.compareTo(scoreA);
            });
          tankHeroUnitId = byTank.first.id;
        }
      }
    }

    for (final u in board) {
      final champ = set.getChampion(u.championId);
      if (champ == null) continue;
      final coord = mirror
          ? HexGrid.mirrorForEnemy(u.boardRow!, u.boardCol!)
          : HexCoord(u.boardRow!, u.boardCol!);
      final effectiveTraits = SynergyCalculator.effectiveTraitsOf(
        u,
        set,
        collabChampionIds: collabChampionIds,
      );

      // Build combat item list (Thief's Gloves rolls 2 completed; Radiant TG rolls 2 Radiant!)
      final effectiveItemIds = <String>[];
      final thiefTemps = <String>[];
      bool hasTG = false;
      bool hasRadiantTG = false;
      for (final itemId in u.itemIds) {
        effectiveItemIds.add(itemId);
        if (ItemsData.byId(itemId)?.passiveKey == 'thiefs_gloves') {
          hasTG = true;
          if (itemId == 'rad_thiefs_gloves') hasRadiantTG = true;
        }
      }
      if (hasTG) {
        final pool = hasRadiantTG
            ? (List.of(ItemsData.radiantItems)
              ..removeWhere((i) => i.passiveKey == 'thiefs_gloves')
              ..shuffle(_rng))
            : (List.of(ItemsData.combinedItems)
              ..removeWhere((i) => i.passiveKey == 'thiefs_gloves')
              ..shuffle(_rng));
        for (int i = 0; i < 2 && i < pool.length; i++) {
          thiefTemps.add(pool[i].id);
        }
      }

      final allCombatItems = [...effectiveItemIds, ...thiefTemps];

      bool hasBurn = false;
      int giantSlayerCount = 0;
      bool hasSpellCrit = false;
      bool hasRevive = false;
      int guinsooCount = 0;
      int titansCount = 0;
      int archangelsCount = 0;
      int shojinCount = 0;
      int blueBuffCount = 0;
      int nashorsCount = 0;
      int statikkCount = 0;
      int runaansCount = 0;
      bool hasLastWhisper = false;
      int gunbladeCount = 0;
      int bloodthirsterCount = 0;
      int steraksCount = 0;
      bool hasEdgeOfNight = false;
      int vowCount = 0;
      int crownguardCount = 0;
      int sunfireCount = 0;
      bool hasIonicSpark = false;
      int evenshroudCount = 0;
      int brambleCount = 0;
      int dclawCount = 0;
      int gargoyleCount = 0;
      int redemptionCount = 0;
      int qssCount = 0;
      bool hasSteadfast = false;
      int guardbreakerCount = 0;
      int warmogsCount = 0;
      int radWarmogsCount = 0;
      bool hasShadowSelfBurn = false;
      bool hasShadowCritRecoil = false;
      bool hasShadowAttackBurn = false;
      bool hasTacticiansCape = false;
      bool hasTacticiansShield = false;
      bool hasZhonyas = false;
      bool hasAscension = false;
      bool hasTrickstersClone = false;
      bool hasGoldCollector = false;
      int snipersFocusCount = 0;
      bool hasLudens = false;
      bool hasMogulsMail = false;
      bool hasSilvermere = false;
      bool hasManazane = false;
      bool hasDeathsDefiance = false;
      bool hasShimmerGold = false;
      bool hasExecute15 = false;
      bool hasInkFury = false;
      bool hasBanshees = false;
      bool hasRfc = false;
      bool hasWitsEnd = false;
      bool hasLichBane = false;
      bool hasFishbones = false;
      bool hasBlightingJewel = false;
      bool hasInnervatingLocket = false;
      bool hasEternalWinter = false;
      bool hasUnendingDespair = false;
      bool hasObsidianCleaver = false;
      int radiantGuinsooCount = 0;
      int radiantArchangelsCount = 0;
      int radiantShojinCount = 0;
      int radiantTitansCount = 0;
      int radiantCrownguardCount = 0;
      int radiantBlueBuffCount = 0;
      int radiantBloodthirsterCount = 0;
      int radiantSunfireCount = 0;
      int radiantRedemptionCount = 0;
      int radiantGargoyleCount = 0;
      int radiantDclawCount = 0;
      int radiantBrambleCount = 0;
      int radiantNashorsCount = 0;
      int radiantRunaansCount = 0;
      int radiantGiantSlayerCount = 0;
      int radiantGunbladeCount = 0;
      int radiantEdgeOfNightCount = 0;
      int radiantSteraksCount = 0;
      int radiantStatikkCount = 0;
      int radiantIonicSparkCount = 0;
      int radiantVowCount = 0;
      int radiantAdaptiveHelmCount = 0;
      int radiantHojCount = 0;
      int radiantSteadfastCount = 0;
      int radiantEvenshroudCount = 0;
      int radiantQssCount = 0;
      int radiantGuardbreakerCount = 0;
      int radiantRedBuffCount = 0;
      int radiantMorelloCount = 0;
      int radiantLastWhisperCount = 0;
      double hojBonusAmp = 0;
      double hojBonusLs = 0;

      for (final itemId in allCombatItems) {
        final item = ItemsData.byId(itemId);
        if (item == null) continue;
        final isRad = item.id.startsWith('rad_');
        if (item.id == 'shd_infinity_edge' || item.id == 'shd_jeweled_gauntlet') {
          hasShadowCritRecoil = true;
        } else if (item.id == 'shd_guinsoo') {
          hasShadowAttackBurn = true;
        }
        switch (item.passiveKey) {
          case 'red_buff':
            hasBurn = true;
            if (isRad) radiantRedBuffCount++;
          case 'morello':
            hasBurn = true;
            if (isRad) radiantMorelloCount++;
          case 'burn':
            hasBurn = true;
          case 'giantslayer':
          case 'giantSlayer':
            giantSlayerCount++;
            if (isRad) radiantGiantSlayerCount++;
          case 'ie':
          case 'jg':
          case 'spellCrit':
            hasSpellCrit = true;
          case 'edge_of_night':
          case 'revive':
            hasEdgeOfNight = true;
            if (isRad) radiantEdgeOfNightCount++;
          case 'guinsoo':
            guinsooCount++;
            if (isRad) radiantGuinsooCount++;
          case 'titans':
            titansCount++;
            if (isRad) radiantTitansCount++;
          case 'archangels':
            archangelsCount++;
            if (isRad) radiantArchangelsCount++;
          case 'shojin':
            shojinCount++;
            if (isRad) radiantShojinCount++;
          case 'blue_buff':
            blueBuffCount++;
            if (isRad) radiantBlueBuffCount++;
          case 'nashors':
            nashorsCount++;
            if (isRad) radiantNashorsCount++;
          case 'statikk':
            statikkCount++;
            if (isRad) radiantStatikkCount++;
          case 'runaans':
            runaansCount++;
            if (isRad) radiantRunaansCount++;
          case 'last_whisper':
            hasLastWhisper = true;
            if (isRad) radiantLastWhisperCount++;
          case 'gunblade':
            gunbladeCount++;
            if (isRad) radiantGunbladeCount++;
          case 'bloodthirster':
            bloodthirsterCount++;
            if (isRad) radiantBloodthirsterCount++;
          case 'steraks':
            steraksCount++;
            if (isRad) radiantSteraksCount++;
          case 'protectors_vow':
            vowCount++;
            if (isRad) radiantVowCount++;
          case 'crownguard':
            crownguardCount++;
            if (isRad) radiantCrownguardCount++;
          case 'sunfire':
            sunfireCount++;
            hasBurn = true;
            if (isRad) radiantSunfireCount++;
          case 'ionic_spark':
            hasIonicSpark = true;
            if (isRad) radiantIonicSparkCount++;
          case 'evenshroud':
            evenshroudCount++;
            if (isRad) radiantEvenshroudCount++;
          case 'bramble':
            brambleCount++;
            if (isRad) radiantBrambleCount++;
          case 'dclaw':
            dclawCount++;
            if (isRad) radiantDclawCount++;
          case 'gargoyle':
            gargoyleCount++;
            if (isRad) radiantGargoyleCount++;
          case 'redemption':
            redemptionCount++;
            if (isRad) radiantRedemptionCount++;
          case 'qss':
            qssCount++;
            if (isRad) radiantQssCount++;
          case 'steadfast':
            hasSteadfast = true;
            if (isRad) radiantSteadfastCount++;
          case 'guardbreaker':
            guardbreakerCount++;
            if (isRad) radiantGuardbreakerCount++;
          case 'adaptive_helm':
            if (isRad) radiantAdaptiveHelmCount++;
          case 'warmogs':
            warmogsCount++;
          case 'rad_warmogs':
            radWarmogsCount++;
          case 'shadow_burn_self':
            hasShadowSelfBurn = true;
          case 'tacticians_cape':
            hasTacticiansCape = true;
          case 'tacticians_shield':
            hasTacticiansShield = true;
          case 'artifact_zhonyas':
            hasZhonyas = true;
          case 'artifact_manazane':
            hasManazane = true;
          case 'artifact_deaths_defiance':
            hasDeathsDefiance = true;
          case 'artifact_ascension':
            hasAscension = true;
          case 'artifact_clone':
            hasTrickstersClone = true;
          case 'artifact_gold_collector':
            hasGoldCollector = true;
          case 'artifact_snipers':
            snipersFocusCount++;
          case 'artifact_ludens':
            hasLudens = true;
          case 'artifact_moguls':
            hasMogulsMail = true;
          case 'artifact_silvermere':
            hasSilvermere = true;
          case 'shimmer_gold_attack':
            hasShimmerGold = true;
          case 'item_execute_15':
            hasExecute15 = true;
          case 'ink_fury':
            hasInkFury = true;
          case 'chem_flesh_ripper':
            hasLastWhisper = true;
            hasBurn = true;
          case 'support_zephyr':
            _teamHasZephyr[team] = true;
          case 'support_shroud':
            _teamShroudCols[team]!.add(coord.col);
          case 'support_banshees':
            hasBanshees = true;
          case 'artifact_rfc':
            hasRfc = true;
            snipersFocusCount++;
          case 'artifact_wits_end':
            hasWitsEnd = true;
          case 'artifact_lich_bane':
            hasLichBane = true;
          case 'artifact_fishbones':
            hasFishbones = true;
            snipersFocusCount++;
          case 'artifact_blighting':
            hasBlightingJewel = true;
          case 'artifact_innervating':
            hasInnervatingLocket = true;
          case 'artifact_eternal_winter':
            hasEternalWinter = true;
          case 'artifact_unending_despair':
            hasUnendingDespair = true;
          case 'support_cleaver':
            hasObsidianCleaver = true;
          case 'hoj':
            if (isRad) radiantHojCount++;
            final hojAmt = isRad ? 0.35 : 0.18;
            if (_rng.nextBool()) {
              hojBonusAmp += hojAmt;
            } else {
              hojBonusLs += hojAmt;
            }
        }
      }

      // Single-unit S8 Hero Augment bonuses apply ONLY to the designated hero unit!
      var unitAugBonus = augBonus;
      for (final aid in heroAugmentIds) {
        final a = AugmentsData.byId(aid);
        if (a == null) continue;
        final isTarget = aid == 's8_hero_tank_titan'
            ? u.id == tankHeroUnitId
            : u.id == carryHeroUnitId;
        if (isTarget) {
          unitAugBonus = unitAugBonus + a.combatBonus;
        }
      }

      final double star3CcImmune = u.starLevel >= 3
          ? (champ.cost >= 5 ? 8.0 : (champ.cost == 4 ? 3.0 : 0.0))
          : 0.0;

      final breakdown = UnitStatCalculator.calculate(
        champion: champ,
        set: set,
        unit: u,
        extraTempItems: thiefTemps,
        player: p,
        synergies: syn,
        augmentBonus: unitAugBonus,
        spotlightHexes: spotlightHexes,
        elementalHexType: elementalHexType,
        collabChampionIds: collabChampionIds,
        extraHpMult: 1.0,
        extraAdMult: 1.0,
        extraApFlat: 0.0,
        extraAsFlat: 0.0,
        extraResFlat: 0.0,
        extraAmp: hojBonusAmp,
        extraLs: hojBonusLs,
      );

      final onSpotlight = set.mechanic == SetMechanic.headliner &&
          _isSpotlight(u.boardRow!, u.boardCol!);

      // Active trait combat flags using mechanicKey mapping across all 19 sets
      bool effHasMech(String mk) {
        final ids = _mechTraitIds[mk];
        if (ids == null) return false;
        return effectiveTraits.any((tid) => ids.contains(tid));
      }

      final isGlacial = effHasMech('glacial') &&
          (syn.activeMechanics['glacial'] ?? 0) > 0;
      final isDemon = effHasMech('demon') &&
          (syn.activeMechanics['demon'] ?? 0) > 0;
      final isVoid = effHasMech('void_truedmg') &&
          (syn.activeMechanics['void_truedmg'] ?? 0) > 0;
      final isTrueDmg = effHasMech('true_damage') &&
          (syn.activeMechanics['true_damage'] ?? 0) > 0;
      final isAssassinSpellCrit =
          (effHasMech('assassin') && (syn.activeMechanics['assassin'] ?? 0) > 0) ||
          (effHasMech('executioner') &&
              (syn.activeMechanics['executioner'] ?? 0) > 0) ||
          effectiveTraits.contains('assassin') ||
          effectiveTraits.contains('shade');
      final isRanger = effHasMech('ranger') &&
          (syn.activeMechanics['ranger'] ?? 0) > 0;

      final tdRatio = isVoid
          ? 0.40
          : isTrueDmg
              ? (0.15 * (syn.activeMechanics['true_damage'] ?? 1)).clamp(0.15, 0.6)
              : 0.0;

      final startManaWithDiff = breakdown.startMana.total;

      final spawned = CombatUnit(
        uid: '${team}_${u.id}',
        sourceUnitId: u.id,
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
        maxHp: breakdown.maxHp.total,
        ad: breakdown.ad.total,
        baseAd: breakdown.ad.base,
        ap: breakdown.ap.total,
        attackSpeed: breakdown.attackSpeed.total,
        range: breakdown.range,
        armor: breakdown.armor.total,
        mr: breakdown.mr.total,
        mana: startManaWithDiff,
        maxMana: breakdown.maxMana.total,
        shield: breakdown.startShield.total,
        lifesteal: breakdown.omnivamp.total.clamp(0.0, 0.65),
        critChance: breakdown.critChance.total.clamp(0.0, 1.0),
        critDamage: breakdown.critMultiplier.total,
        manaPerSec: breakdown.manaPerSec.total,
        damageAmp: breakdown.damageAmp.total,
        damageReduction: breakdown.damageReduction.total.clamp(0.0, 0.65),
        hasBurn: hasBurn,
        giantSlayerCount: giantSlayerCount,
        hasSpellCrit: hasSpellCrit || isAssassinSpellCrit,
        innateSpellCrit: isAssassinSpellCrit,
        hasRevive: hasRevive,
        guinsooCount: guinsooCount,
        titansCount: titansCount,
        archangelsCount: archangelsCount,
        shojinCount: shojinCount,
        blueBuffCount: blueBuffCount,
        nashorsCount: nashorsCount,
        statikkCount: statikkCount,
        runaansCount: runaansCount,
        hasLastWhisper: hasLastWhisper,
        gunbladeCount: gunbladeCount,
        bloodthirsterCount: bloodthirsterCount,
        steraksCount: steraksCount,
        hasEdgeOfNight: hasEdgeOfNight,
        vowCount: vowCount,
        crownguardCount: crownguardCount,
        sunfireCount: sunfireCount,
        hasIonicSpark: hasIonicSpark,
        evenshroudCount: evenshroudCount,
        brambleCount: brambleCount,
        dclawCount: dclawCount,
        gargoyleCount: gargoyleCount,
        redemptionCount: redemptionCount,
        qssCount: qssCount,
        hasSteadfast: hasSteadfast,
        guardbreakerCount: guardbreakerCount,
        warmogsCount: warmogsCount,
        radWarmogsCount: radWarmogsCount,
        hasShadowSelfBurn: hasShadowSelfBurn,
        hasShadowCritRecoil: hasShadowCritRecoil,
        hasShadowAttackBurn: hasShadowAttackBurn,
        hasTacticiansCape: hasTacticiansCape,
        hasTacticiansShield: hasTacticiansShield,
        hasZhonyas: hasZhonyas,
        hasAscension: hasAscension,
        hasTrickstersClone: hasTrickstersClone,
        hasGoldCollector: hasGoldCollector,
        snipersFocusCount: snipersFocusCount,
        hasLudens: hasLudens,
        hasMogulsMail: hasMogulsMail,
        hasSilvermere: hasSilvermere,
        hasManazane: hasManazane,
        hasDeathsDefiance: hasDeathsDefiance,
        hasShimmerGold: hasShimmerGold,
        hasExecute15: hasExecute15,
        hasInkFury: hasInkFury,
        hasBanshees: hasBanshees,
        hasRfc: hasRfc,
        wildUndodgeable: hasRfc,
        hasWitsEnd: hasWitsEnd,
        hasLichBane: hasLichBane,
        hasFishbones: hasFishbones,
        hasBlightingJewel: hasBlightingJewel,
        hasInnervatingLocket: hasInnervatingLocket,
        hasEternalWinter: hasEternalWinter,
        hasUnendingDespair: hasUnendingDespair,
        hasObsidianCleaver: hasObsidianCleaver,
        radiantGuinsooCount: radiantGuinsooCount,
        radiantArchangelsCount: radiantArchangelsCount,
        radiantShojinCount: radiantShojinCount,
        radiantTitansCount: radiantTitansCount,
        radiantCrownguardCount: radiantCrownguardCount,
        radiantBlueBuffCount: radiantBlueBuffCount,
        radiantBloodthirsterCount: radiantBloodthirsterCount,
        radiantSunfireCount: radiantSunfireCount,
        radiantRedemptionCount: radiantRedemptionCount,
        radiantGargoyleCount: radiantGargoyleCount,
        radiantDclawCount: radiantDclawCount,
        radiantBrambleCount: radiantBrambleCount,
        radiantNashorsCount: radiantNashorsCount,
        radiantRunaansCount: radiantRunaansCount,
        radiantGiantSlayerCount: radiantGiantSlayerCount,
        radiantGunbladeCount: radiantGunbladeCount,
        radiantEdgeOfNightCount: radiantEdgeOfNightCount,
        radiantSteraksCount: radiantSteraksCount,
        radiantStatikkCount: radiantStatikkCount,
        radiantIonicSparkCount: radiantIonicSparkCount,
        radiantVowCount: radiantVowCount,
        radiantAdaptiveHelmCount: radiantAdaptiveHelmCount,
        radiantHojCount: radiantHojCount,
        radiantSteadfastCount: radiantSteadfastCount,
        radiantEvenshroudCount: radiantEvenshroudCount,
        radiantQssCount: radiantQssCount,
        radiantGuardbreakerCount: radiantGuardbreakerCount,
        radiantRedBuffCount: radiantRedBuffCount,
        radiantMorelloCount: radiantMorelloCount,
        radiantLastWhisperCount: radiantLastWhisperCount,
        ccImmuneTimer: max(
          star3CcImmune,
          hasSilvermere
              ? 99.0
              : (radiantQssCount > 0 ? 30.0 : (qssCount > 0 ? 14.0 : 0.0)),
        ),
        glacialFreezeChance: isGlacial
            ? 15 + (syn.activeMechanics['glacial'] ?? 1) * 12
            : 0,
        demonManaBurnChance: isDemon
            ? 30 + (syn.activeMechanics['demon'] ?? 1) * 18
            : 0,
        trueDamageRatio: tdRatio,
        rangerTimer: isRanger ? 3.0 : 999.0,
        facingRight: team == 0,
      );
      if (snipersFocusCount > 0) {
        spawned.sniperBonusPerHex =
            max(spawned.sniperBonusPerHex, 0.09 * snipersFocusCount);
      }
      final crewCount = syn.traits
          .where((t) => t.trait.mechanicKey == 'stack_the_crew')
          .fold<int>(0, (sum, t) => sum + t.count);
      TraitMechanics.applySpawnStats(
        spawned,
        syn.activeMechanics,
        isTeamWideWild4: (syn.activeMechanics['wild_fury'] ?? 0) >= 2,
        mechTraitIds: _mechTraitIds,
        activeTraitCount: activeTraitCount,
        hasTeamDragon: hasTeamDragon,
        isSet19Kda: isSet19Kda,
        traitStacks: p.traitStacks,
        warlordWins: p.warlordWins,
        playerHp: p.hp,
        playerLevel: p.level,
        totalGoldSpent: p.totalGoldSpent,
        crewDeployedCount: crewCount,
        activePortalId: activePortalId,
      );
      units.add(spawned);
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

  void _displaceUnit(
    CombatUnit target,
    int destRow,
    int destCol, {
    bool preferAway = false,
    int fromRow = 0,
    int fromCol = 0,
  }) {
    final safeR = destRow.clamp(0, HexGrid.rows - 1);
    final safeC = destCol.clamp(0, HexGrid.cols - 1);
    final spot = _findNearestEmptyAdjacent(
      safeR,
      safeC,
      exclude: target,
      preferAwayFromRow: preferAway ? fromRow : null,
      preferAwayFromCol: preferAway ? fromCol : null,
    );
    if (spot == null) return;
    target.dashFromRow = target.visualRow;
    target.dashFromCol = target.visualCol;
    target.afterimageTimer = 0.7;
    target.row = spot.row;
    target.col = spot.col;
    target.visualRow = spot.row.toDouble();
    target.visualCol = spot.col.toDouble();
  }

  void _spawnClone(CombatUnit source, {double hpRatio = 0.65, double adRatio = 0.65}) {
    _spawnSummonNear(
      team: source.team,
      name: 'Phân Thân ${source.name}',
      spriteKey: 'jade_statue',
      row: source.row,
      col: source.col,
      hp: max(120.0, source.maxHp * hpRatio),
      ad: max(15.0, source.ad * adRatio),
      range: max(1, source.range),
      color: source.accentColor,
    );
  }

  void _recordPermanentStack(CombatUnit unit, String statKey, int amount) {
    final uid = unit.sourceUnitId;
    if (uid == null || unit.isSummon || amount == 0) return;
    final map = permanentUnitStacks.putIfAbsent(uid, () => <String, int>{});
    map[statKey] = (map[statKey] ?? 0) + amount;
  }

  void _spawnPvEWave(int pveStage, int pveRound) {
    // (name, spriteKey, row, col, hp, ad, aspd, range, armorMr, maxMana, abilityPower)
    final configs =
        <(String, String, int, int, int, int, double, int, double, double, double)>[];
    if (pveStage == 1 && pveRound <= 2) {
      configs.addAll([
        ('Lính Cận Chiến', 'minion_melee', 2, 2, 165, 15, 0.55, 1, 5, 0, 0),
        ('Lính Cận Chiến', 'minion_melee', 2, 4, 165, 15, 0.55, 1, 5, 0, 0),
      ]);
    } else if (pveStage == 1 && pveRound == 3) {
      configs.addAll([
        ('Lính Cận Chiến', 'minion_melee', 2, 2, 210, 19, 0.58, 1, 8, 0, 0),
        ('Lính Cận Chiến', 'minion_melee', 2, 4, 210, 19, 0.58, 1, 8, 0, 0),
        ('Lính Đánh Xa', 'minion_caster', 0, 3, 170, 21, 0.65, 3, 8, 0, 0),
      ]);
    } else if (pveStage == 1) {
      configs.addAll([
        ('Lính Cận Chiến', 'minion_melee', 2, 1, 245, 22, 0.60, 1, 10, 0, 0),
        ('Lính Cận Chiến', 'minion_melee', 2, 3, 270, 24, 0.60, 1, 10, 0, 0),
        ('Lính Cận Chiến', 'minion_melee', 2, 5, 245, 22, 0.60, 1, 10, 0, 0),
        ('Lính Đánh Xa', 'minion_caster', 0, 3, 200, 24, 0.68, 4, 10, 0, 0),
      ]);
    } else if (pveStage == 2) {
      // Authentic asymmetric Krugs placement (2 left, 1 solo right; heal +30% when ally Krug dies).
      configs.addAll([
        ('Người Đá Krug', 'krug', 2, 1, 620, 38, 0.55, 1, 15, 0, 0),
        ('Người Đá Krug', 'krug', 2, 2, 720, 42, 0.55, 1, 15, 0, 0),
        ('Người Đá Krug', 'krug', 2, 5, 620, 38, 0.55, 1, 15, 0, 0),
      ]);
    } else if (pveStage == 3) {
      // Authentic Murk Wolves (jump behind backline at combat start via pveSpriteKey == 'wolf').
      configs.addAll([
        ('Sói Bóng Tối', 'wolf', 1, 1, 540, 44, 0.70, 1, 20, 0, 0),
        ('Sói Bóng Tối', 'wolf', 1, 5, 540, 44, 0.70, 1, 20, 0, 0),
        ('Sói Thủ Lĩnh', 'wolf', 2, 3, 1050, 58, 0.72, 1, 20, 0, 0),
        ('Sói Độc', 'wolf', 2, 2, 560, 44, 0.70, 1, 20, 0, 0),
        ('Sói Độc', 'wolf', 2, 4, 560, 44, 0.70, 1, 20, 0, 0),
      ]);
    } else if (pveStage == 4) {
      // Balanced Raptors wave.
      configs.addAll([
        ('Chim Biến Dị', 'raptor', 1, 1, 720, 54, 0.78, 2, 22, 0, 0),
        ('Chim Biến Dị', 'raptor', 1, 5, 720, 54, 0.78, 2, 22, 0, 0),
        ('Chim Chúa', 'raptor', 2, 3, 1650, 74, 0.78, 2, 22, 0, 0),
        ('Chim Con', 'raptor', 2, 2, 740, 52, 0.75, 1, 22, 0, 0),
        ('Chim Con', 'raptor', 2, 4, 740, 52, 0.75, 1, 22, 0, 0),
      ]);
    } else {
      // Authentic solo Elder Dragon boss.
      final extra = max(0, pveStage - 5);
      configs.addAll([
        (
          'Rồng Ngàn Tuổi',
          'elder_dragon',
          2,
          3,
          4600 + extra * 650,
          120 + extra * 15,
          0.82,
          3,
          28,
          140,
          185.0 + extra * 25.0,
        ),
      ]);
    }

    // PvE rounds are strictly invariant across all bot difficulties (no buff or debuff).
    int idx = 0;
    for (final (name, key, r, c, hp, ad, aspd, rng, res, maxMana, abPower)
        in configs) {
      idx++;
      units.add(CombatUnit(
        uid: 'pve_$idx',
        championId: 'pve_$key',
        name: name,
        team: 1,
        starLevel: 1,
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
          name: key == 'elder_dragon' ? 'Hơi Thở Rồng' : 'Cú Đánh Quái',
          type: AbilityType.singleNuke,
          description: '',
          power: abPower,
        ),
        itemIds: const [],
        row: r,
        col: c,
        maxHp: hp.toDouble(),
        ad: ad.toDouble(),
        ap: 100,
        attackSpeed: aspd,
        range: rng,
        armor: res,
        mr: res,
        critChance: 0.0,
        critDamage: 1.0,
        mana: 0,
        maxMana: maxMana,
        facingRight: false,
      ));
    }
  }

  /// Applies updated items from [sourceUnit] immediately to its living team-0
  /// combat counterpart (used when equipping/combining items mid-combat).
  bool syncUnitItemsMidCombat(UnitInstance sourceUnit) {
    final live = units
        .where((u) => u.alive && u.team == 0 && u.uid == '0_${sourceUnit.id}')
        .firstOrNull;
    if (live == null) return false;

    final oldAllItems = [...live.itemIds, ...live.thiefTempItems];
    final newAllItems = [...sourceUnit.itemIds, ...live.thiefTempItems];

    int countKey(List<String> ids, String key, {bool radOnly = false}) {
      int n = 0;
      for (final iid in ids) {
        final def = ItemsData.byId(iid);
        if (def == null) continue;
        if (radOnly && !def.id.startsWith('rad_')) continue;
        if (def.passiveKey == key) n++;
      }
      return n;
    }

    double hpPctMultFor(List<String> ids) {
      double m = 1.0;
      final w = countKey(ids, 'warmogs');
      final rw = countKey(ids, 'rad_warmogs');
      final br = countKey(ids, 'bramble');
      final dc = countKey(ids, 'dclaw');
      if (w > 0) m *= pow(1.12, w);
      if (rw > 0) m *= pow(1.18, rw);
      if (br > 0) m *= pow(1.07, br);
      if (dc > 0) m *= pow(1.09, dc);
      return m;
    }

    var oldBonus = const StatBonus();
    for (final iid in live.itemIds) {
      final def = ItemsData.byId(iid);
      if (def != null) oldBonus = oldBonus + def.stats;
    }
    var newBonus = const StatBonus();
    for (final iid in sourceUnit.itemIds) {
      final def = ItemsData.byId(iid);
      if (def != null) newBonus = newBonus + def.stats;
    }

    final hpDelta = newBonus.hp - oldBonus.hp;
    final adDelta = newBonus.ad - oldBonus.ad;
    final apDelta = newBonus.ap - oldBonus.ap;
    final asDelta = newBonus.attackSpeed - oldBonus.attackSpeed;
    final armorDelta = newBonus.armor - oldBonus.armor;
    final mrDelta = newBonus.mr - oldBonus.mr;
    final critDelta = newBonus.critChance - oldBonus.critChance;
    final lsDelta = newBonus.lifesteal - oldBonus.lifesteal;
    final mpsDelta = newBonus.manaPerSec - oldBonus.manaPerSec;
    final ampDelta = newBonus.damageAmp - oldBonus.damageAmp;
    final drDelta = newBonus.damageReduction - oldBonus.damageReduction;
    final shieldDelta = newBonus.shield - oldBonus.shield;
    final startManaDelta = newBonus.startMana - oldBonus.startMana;

    final oldPctMult = hpPctMultFor(oldAllItems);
    final newPctMult = hpPctMultFor(newAllItems);
    final oldCgMult =
        (countKey(oldAllItems, 'crownguard') -
                countKey(oldAllItems, 'crownguard', radOnly: true)) *
            0.30 +
        countKey(oldAllItems, 'crownguard', radOnly: true) * 0.45;
    final newCgMult =
        (countKey(newAllItems, 'crownguard') -
                countKey(newAllItems, 'crownguard', radOnly: true)) *
            0.30 +
        countKey(newAllItems, 'crownguard', radOnly: true) * 0.45;
    final oldHasRadBb = countKey(oldAllItems, 'blue_buff', radOnly: true) > 0;
    final oldHasBb = countKey(oldAllItems, 'blue_buff') > 0;
    final oldBbRed = oldHasRadBb ? 20.0 : (oldHasBb ? 10.0 : 0.0);
    final newHasRadBb = countKey(newAllItems, 'blue_buff', radOnly: true) > 0;
    final newHasBb = countKey(newAllItems, 'blue_buff') > 0;
    final newBbRed = newHasRadBb ? 20.0 : (newHasBb ? 10.0 : 0.0);
    final oldSnipers = countKey(oldAllItems, 'artifact_snipers');
    final newSnipers = countKey(newAllItems, 'artifact_snipers');
    final oldAdaptive = countKey(oldAllItems, 'adaptive_helm');
    final newAdaptive = countKey(newAllItems, 'adaptive_helm');
    final oldHoj = countKey(oldAllItems, 'hoj');
    final newHoj = countKey(newAllItems, 'hoj');
    final oldQss = countKey(oldAllItems, 'qss');
    final newQss = countKey(newAllItems, 'qss');
    final oldSilver = countKey(oldAllItems, 'artifact_silvermere');
    final newSilver = countKey(newAllItems, 'artifact_silvermere');
    final oldEs = countKey(oldAllItems, 'evenshroud');
    final newEs = countKey(newAllItems, 'evenshroud');

    final preMaxHp = live.maxHp;
    live.maxHp = max(1.0, (live.maxHp + hpDelta) * (newPctMult / oldPctMult));
    final totalHpGain = live.maxHp - preMaxHp;
    if (totalHpGain > 0) {
      live.hp = min(live.maxHp, live.hp + totalHpGain);
      live.displayHp = max(live.displayHp, live.hp);
    } else if (live.hp > live.maxHp) {
      live.hp = live.maxHp;
    }
    live.ad = max(1.0, live.ad + adDelta);
    live.baseAd = max(1.0, live.baseAd + adDelta);
    live.ap = max(0.0, live.ap + apDelta);
    live.baseAttackSpeed = (live.baseAttackSpeed + asDelta).clamp(0.25, 5.0);
    live.attackSpeed = live.baseAttackSpeed;
    live.armor = max(0.0, live.armor + armorDelta);
    live.mr = max(0.0, live.mr + mrDelta);
    live.critChance = (live.critChance + critDelta).clamp(0.0, 1.0);
    live.lifesteal = (live.lifesteal + lsDelta).clamp(0.0, 0.65);
    live.manaPerSec = max(0.0, live.manaPerSec + mpsDelta);
    live.damageAmp = max(0.0, live.damageAmp + ampDelta);
    live.damageReduction = (live.damageReduction + drDelta).clamp(0.0, 0.75);
    if (shieldDelta > 0) _addShield(live, shieldDelta);
    final cgShieldDelta = (live.maxHp * newCgMult) - (preMaxHp * oldCgMult);
    if (cgShieldDelta > 0) _addShield(live, cgShieldDelta);
    if (live.maxMana > 0 && (newBbRed - oldBbRed) != 0) {
      live.maxMana = (live.maxMana - (newBbRed - oldBbRed)).clamp(20.0, 220.0);
      live.mana = min(live.mana, live.maxMana);
    }
    if (startManaDelta > 0 && live.maxMana > 0) {
      live.mana = (live.mana + startManaDelta).clamp(0.0, live.maxMana);
    }
    if (newSnipers != oldSnipers) {
      live.range = max(1, live.range + (newSnipers - oldSnipers));
    }
    if (newAdaptive > oldAdaptive) {
      final addCopies = newAdaptive - oldAdaptive;
      if (live.row <= 4) {
        live.armor += 40.0 * addCopies;
        live.mr += 40.0 * addCopies;
      } else {
        live.ap += 20.0 * addCopies;
        live.manaPerSec += 3.0 * addCopies;
      }
    }
    if (newHoj > oldHoj) {
      for (int i = 0; i < newHoj - oldHoj; i++) {
        if (_rng.nextBool()) {
          live.damageAmp += 0.18;
        } else {
          live.lifesteal = (live.lifesteal + 0.18).clamp(0.0, 0.65);
        }
      }
    }

    live.itemIds = List<String>.from(sourceUnit.itemIds);

    // Refresh passive counts & flags while preserving innateSpellCrit (Assassin/Executioner)
    final allItems = [...live.itemIds, ...live.thiefTempItems];
    live.hasBurn = false;
    live.giantSlayerCount = 0;
    live.hasSpellCrit = live.innateSpellCrit;
    live.guinsooCount = 0;
    live.titansCount = 0;
    live.archangelsCount = 0;
    live.shojinCount = 0;
    live.blueBuffCount = 0;
    live.nashorsCount = 0;
    live.statikkCount = 0;
    live.runaansCount = 0;
    live.hasLastWhisper = false;
    live.gunbladeCount = 0;
    live.bloodthirsterCount = 0;
    live.steraksCount = 0;
    live.hasEdgeOfNight = false;
    live.vowCount = 0;
    live.crownguardCount = 0;
    live.sunfireCount = 0;
    live.hasIonicSpark = false;
    live.evenshroudCount = 0;
    live.brambleCount = 0;
    live.dclawCount = 0;
    live.gargoyleCount = 0;
    live.redemptionCount = 0;
    live.qssCount = 0;
    live.hasSteadfast = false;
    live.guardbreakerCount = 0;
    live.warmogsCount = 0;
    live.radWarmogsCount = 0;
    live.hasShadowSelfBurn = false;
    live.hasShadowCritRecoil = false;
    live.hasShadowAttackBurn = false;
    live.hasTacticiansCape = false;
    live.hasTacticiansShield = false;
    live.hasZhonyas = false;
    live.hasAscension = false;
    live.hasTrickstersClone = false;
    live.hasGoldCollector = false;
    live.snipersFocusCount = 0;
    live.hasLudens = false;
    live.hasMogulsMail = false;
    live.hasSilvermere = false;
    live.hasManazane = false;
    live.hasDeathsDefiance = false;
    live.hasShimmerGold = false;
    live.hasExecute15 = false;
    live.hasInkFury = false;
    live.hasBanshees = false;
    live.radiantGuinsooCount = 0;
    live.radiantArchangelsCount = 0;
    live.radiantShojinCount = 0;
    live.radiantTitansCount = 0;
    live.radiantCrownguardCount = 0;
    live.radiantBlueBuffCount = 0;
    live.radiantBloodthirsterCount = 0;
    live.radiantSunfireCount = 0;
    live.radiantRedemptionCount = 0;
    live.radiantGargoyleCount = 0;
    live.radiantDclawCount = 0;
    live.radiantBrambleCount = 0;
    live.radiantNashorsCount = 0;
    live.radiantRunaansCount = 0;
    live.radiantGiantSlayerCount = 0;
    live.radiantGunbladeCount = 0;
    live.radiantEdgeOfNightCount = 0;
    live.radiantSteraksCount = 0;
    live.radiantStatikkCount = 0;
    live.radiantIonicSparkCount = 0;
    live.radiantVowCount = 0;
    live.radiantAdaptiveHelmCount = 0;
    live.radiantHojCount = 0;
    live.radiantSteadfastCount = 0;
    live.radiantEvenshroudCount = 0;
    live.radiantQssCount = 0;
    live.radiantGuardbreakerCount = 0;
    live.radiantRedBuffCount = 0;
    live.radiantMorelloCount = 0;
    live.radiantLastWhisperCount = 0;

    for (final iid in allItems) {
      final item = ItemsData.byId(iid);
      if (item == null) continue;
      final isRad = item.id.startsWith('rad_');
      if (item.id == 'shd_infinity_edge' || item.id == 'shd_jeweled_gauntlet') {
        live.hasShadowCritRecoil = true;
      } else if (item.id == 'shd_guinsoo') {
        live.hasShadowAttackBurn = true;
      }
      switch (item.passiveKey) {
        case 'red_buff':
          live.hasBurn = true;
          if (isRad) live.radiantRedBuffCount++;
        case 'morello':
          live.hasBurn = true;
          if (isRad) live.radiantMorelloCount++;
        case 'burn':
          live.hasBurn = true;
        case 'giantslayer':
        case 'giantSlayer':
          live.giantSlayerCount++;
          if (isRad) live.radiantGiantSlayerCount++;
        case 'ie':
        case 'jg':
        case 'spellCrit':
          live.hasSpellCrit = true;
        case 'edge_of_night':
        case 'revive':
          live.hasEdgeOfNight = true;
          if (isRad) live.radiantEdgeOfNightCount++;
        case 'guinsoo':
          live.guinsooCount++;
          if (isRad) live.radiantGuinsooCount++;
        case 'titans':
          live.titansCount++;
          if (isRad) live.radiantTitansCount++;
        case 'archangels':
          live.archangelsCount++;
          if (isRad) live.radiantArchangelsCount++;
        case 'shojin':
          live.shojinCount++;
          if (isRad) live.radiantShojinCount++;
        case 'blue_buff':
          live.blueBuffCount++;
          if (isRad) live.radiantBlueBuffCount++;
        case 'nashors':
          live.nashorsCount++;
          if (isRad) live.radiantNashorsCount++;
        case 'statikk':
          live.statikkCount++;
          if (isRad) live.radiantStatikkCount++;
        case 'runaans':
          live.runaansCount++;
          if (isRad) live.radiantRunaansCount++;
        case 'last_whisper':
          live.hasLastWhisper = true;
          if (isRad) live.radiantLastWhisperCount++;
        case 'gunblade':
          live.gunbladeCount++;
          if (isRad) live.radiantGunbladeCount++;
        case 'bloodthirster':
          live.bloodthirsterCount++;
          if (isRad) live.radiantBloodthirsterCount++;
        case 'steraks':
          live.steraksCount++;
          if (isRad) live.radiantSteraksCount++;
        case 'protectors_vow':
          live.vowCount++;
          if (isRad) live.radiantVowCount++;
        case 'crownguard':
          live.crownguardCount++;
          if (isRad) live.radiantCrownguardCount++;
        case 'sunfire':
          live.sunfireCount++;
          live.hasBurn = true;
          if (isRad) live.radiantSunfireCount++;
        case 'ionic_spark':
          live.hasIonicSpark = true;
          if (isRad) live.radiantIonicSparkCount++;
        case 'evenshroud':
          live.evenshroudCount++;
          if (isRad) live.radiantEvenshroudCount++;
        case 'bramble':
          live.brambleCount++;
          if (isRad) live.radiantBrambleCount++;
        case 'dclaw':
          live.dclawCount++;
          if (isRad) live.radiantDclawCount++;
        case 'gargoyle':
          live.gargoyleCount++;
          if (isRad) live.radiantGargoyleCount++;
        case 'redemption':
          live.redemptionCount++;
          if (isRad) live.radiantRedemptionCount++;
        case 'qss':
          live.qssCount++;
          if (isRad) live.radiantQssCount++;
        case 'steadfast':
          live.hasSteadfast = true;
          if (isRad) live.radiantSteadfastCount++;
        case 'guardbreaker':
          live.guardbreakerCount++;
          if (isRad) live.radiantGuardbreakerCount++;
        case 'adaptive_helm':
          if (isRad) live.radiantAdaptiveHelmCount++;
        case 'hoj':
          if (isRad) live.radiantHojCount++;
        case 'warmogs':
          live.warmogsCount++;
        case 'rad_warmogs':
          live.radWarmogsCount++;
        case 'shadow_burn_self':
          live.hasShadowSelfBurn = true;
        case 'tacticians_cape':
          live.hasTacticiansCape = true;
        case 'tacticians_shield':
          live.hasTacticiansShield = true;
        case 'artifact_zhonyas':
          live.hasZhonyas = true;
        case 'artifact_manazane':
          live.hasManazane = true;
        case 'artifact_deaths_defiance':
          live.hasDeathsDefiance = true;
        case 'artifact_ascension':
          live.hasAscension = true;
        case 'artifact_clone':
          live.hasTrickstersClone = true;
        case 'artifact_gold_collector':
          live.hasGoldCollector = true;
        case 'artifact_snipers':
          live.snipersFocusCount++;
        case 'artifact_ludens':
          live.hasLudens = true;
        case 'artifact_moguls':
          live.hasMogulsMail = true;
        case 'artifact_silvermere':
          live.hasSilvermere = true;
        case 'shimmer_gold_attack':
          live.hasShimmerGold = true;
        case 'item_execute_15':
          live.hasExecute15 = true;
        case 'ink_fury':
          live.hasInkFury = true;
        case 'chem_flesh_ripper':
          live.hasLastWhisper = true;
          live.hasBurn = true;
        case 'support_banshees':
          live.hasBanshees = true;
      }
    }

    if (live.snipersFocusCount > 0) {
      live.sniperBonusPerHex =
          max(live.sniperBonusPerHex, 0.09 * live.snipersFocusCount);
    }
    if (newSilver > oldSilver) {
      live.ccImmuneTimer = max(live.ccImmuneTimer, 99.0);
    } else if (newQss > oldQss) {
      live.ccImmuneTimer =
          max(live.ccImmuneTimer, live.radiantQssCount > 0 ? 30.0 : 14.0);
    }
    if (newEs > oldEs && live.evenshroudAppliedBonus == 0) {
      final normEs = max(0, live.evenshroudCount - live.radiantEvenshroudCount);
      final bonus = 25.0 * normEs + 45.0 * live.radiantEvenshroudCount;
      live.armor += bonus;
      live.mr += bonus;
      live.evenshroudAppliedBonus = bonus;
      live.evenshroudBuffTimer = live.radiantEvenshroudCount > 0 ? 15.0 : 10.0;
    }

    effects.add(VisualEffect(
      type: VfxType.orbPop,
      row: live.visualRow,
      col: live.visualCol,
      radiusHex: 1.05,
      color: const Color(0xFFFACC15),
      duration: 0.55,
    ));
    return true;
  }

  void _applyCombatStartEffects() {
    // 1. Assassin / Infiltrator / Shade / Hacker & Murk Wolf jumps
    for (final u in units) {
      final tm = _teamMechanics[u.team] ?? const {};
      final hasAssassinTrait =
          TraitMechanics.unitHasMechanic(u, 'assassin', _mechTraitIds) ||
              u.traits.contains('crowd_diver') ||
              u.traits.contains('ambusher');
      final isAss = (u.isPvE && u.pveSpriteKey == 'wolf') ||
          (u.ability.type == AbilityType.assassinStrike && hasAssassinTrait) ||
          ((tm['assassin'] ?? 0) > 0 && hasAssassinTrait);
      if (isAss && !u.jumped && !u.isSummon) {
        final targetRow = u.team == 0 ? 0 : HexGrid.rows - 1;
        final occ = _occupiedSet(exclude: u);
        HexCoord? dest;
        if (!occ.contains(HexCoord(targetRow, u.col))) {
          dest = HexCoord(targetRow, u.col);
        } else {
          // Search target backline row first for nearest open hex, then adjacent row
          final sameRowFree = [
            for (int c = 0; c < HexGrid.cols; c++)
              if (!occ.contains(HexCoord(targetRow, c))) HexCoord(targetRow, c),
          ]..sort((a, b) => (a.col - u.col).abs().compareTo((b.col - u.col).abs()));
          dest = sameRowFree.isNotEmpty
              ? sameRowFree.first
              : _findNearestEmptyAdjacent(targetRow, u.col, exclude: u);
        }
        if (dest != null) {
          effects.add(VisualEffect(
            type: VfxType.dashTrail,
            row: u.row.toDouble(),
            col: u.col.toDouble(),
            fromRow: u.row.toDouble(),
            fromCol: u.col.toDouble(),
            toRow: dest.row.toDouble(),
            toCol: dest.col.toDouble(),
            radiusHex: 0.6,
            color: u.accentColor,
            duration: 0.4,
          ));
          u.row = dest.row;
          u.col = dest.col;
          u.visualRow = dest.row.toDouble();
          u.visualCol = dest.col.toDouble();
        }
        u.jumped = true;
      }
    }

    // 2. Season-specific board-start trait mechanics (S1 Phantom, Exile, Guardian, Noble, Imperial, Elementalist, Void Summon, etc.)
    TraitMechanics.applyBoardStart(
      units: units,
      teamMechanics: _teamMechanics,
      stage: stage,
      seasonNumber: set.seasonNumber,
      activePortalId: activePortalId,
      mechTraitIds: _mechTraitIds,
      rng: _rng,
      spawnSummon: _spawnSummonNear,
      applyCc: _applyCc,
      effects: effects,
      floatingTexts: floatingTexts,
    );

    // 3. Enforcer opening detention, Adept chill, Zephyr banish, Shroud Mana Reave, Banshee's, Evenshroud
    for (final team in [0, 1]) {
      final pTier = _teamMechanics[team]?['enforcer'] ?? 0;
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
      // Support item: Zephyr whirlwind banishes strongest enemy 4s!
      if (_teamHasZephyr[team] == true) {
        final enemies = units.where((e) => e.alive && e.team != team && !e.isSummon).toList();
        if (enemies.isNotEmpty) {
          enemies.sort((a, b) => (b.cost * 10 + b.starLevel * 5)
              .compareTo(a.cost * 10 + a.starLevel * 5));
          final target = enemies.first;
          _applyCc(target, CcType.knockup, 4.0);
          floatingTexts.add(FloatingText(
            text: 'LỐC PHONG KIẾM!',
            row: target.visualRow,
            col: target.visualCol,
            color: const Color(0xFF5EEAD4),
            isBig: true,
          ));
        }
      }
      // Support item: Shroud of Stillness Mana Reaves enemies in same/adjacent columns (+30% maxMana)!
      final shroudCols = _teamShroudCols[team];
      if (shroudCols != null && shroudCols.isNotEmpty) {
        for (final e in units.where((x) => x.alive && x.team != team)) {
          if (e.maxMana > 0 && shroudCols.any((c) => (e.col - c).abs() <= 1)) {
            e.maxMana = (e.maxMana * 1.30).roundToDouble();
            effects.add(VisualEffect(
              type: VfxType.runeCircle,
              row: e.visualRow,
              col: e.visualCol,
              radiusHex: 0.72,
              color: const Color(0xFF6366F1),
              duration: 0.55,
            ));
            floatingTexts.add(FloatingText(
              text: 'TĨNH LẶNG!',
              row: e.visualRow - 0.12,
              col: e.visualCol,
              color: const Color(0xFFA5B4FC),
            ));
          }
        }
      }
      // Support item: Banshee's Veil grants 16s CC immunity to holder + adjacent allies
      for (final holder in units.where((u) => u.alive && u.team == team && u.hasBanshees)) {
        for (final ally in units.where((x) =>
            x.alive &&
            x.team == team &&
            HexGrid.hexDistance(holder.row, holder.col, x.row, x.col) <= 1)) {
          ally.ccImmuneTimer = max(ally.ccImmuneTimer, 16.0);
        }
      }
      // Evenshroud: +25 Armor & MR (10s) / Radiant +45 (15s) per copy
      for (final holder in units.where((u) => u.alive && u.team == team && u.hasEvenshroud)) {
        final normEs = max(0, holder.evenshroudCount - holder.radiantEvenshroudCount);
        final bonus = 25.0 * normEs + 45.0 * holder.radiantEvenshroudCount;
        holder.armor += bonus;
        holder.mr += bonus;
        holder.evenshroudAppliedBonus = bonus;
        holder.evenshroudBuffTimer = holder.radiantEvenshroudCount > 0 ? 15.0 : 10.0;
      }
      // Tactician's Shield: team-wide opening shield
      if (units.any((u) => u.alive && u.team == team && u.hasTacticiansShield)) {
        for (final ally in units.where((u) => u.alive && u.team == team)) {
          _addShield(ally, 100.0 * ally.healingShieldMult);
        }
      }
      // Trickster's Glass: spawn a 70% HP/AD clone for each holder
      final cloneHolders = units
          .where((u) => u.alive && u.team == team && !u.isSummon && u.hasTrickstersClone)
          .toList();
      for (final holder in cloneHolders) {
        _spawnSummonNear(
          team: team,
          name: '${holder.name} (Phân Thân)',
          spriteKey: holder.spriteArchetype,
          row: holder.row,
          col: holder.col,
          hp: holder.maxHp * 0.70,
          ad: holder.ad * 0.70,
          range: holder.range,
          color: holder.primaryColor,
        );
      }
    }
  }

  void _applyCc(CombatUnit target, CcType cc, double dur) {
    if (cc == CcType.none || dur <= 0) return;
    final isHardCc = cc == CcType.stun || cc == CcType.knockup || cc == CcType.freeze;
    if (target.ccImmuneTimer > 0 && cc != CcType.chill) return;
    if (isHardCc && target.ccGraceTimer > 0 && dur < 3.9) return;
    final capped = (isHardCc && dur < 3.9) ? min(dur, 3.0) : dur;
    switch (cc) {
      case CcType.stun:
        target.stunTimer = max(target.stunTimer, capped);
      case CcType.knockup:
        target.knockupTimer = max(target.knockupTimer, capped);
      case CcType.freeze:
        target.freezeTimer = max(target.freezeTimer, capped);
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
    // Always decay camera shake & flash and step particles even right after finish!
    if (!headless) {
      shakeTrauma = max(0, shakeTrauma - dt * 3.2);
      screenFlash = max(0, screenFlash - dt * 4.5);
      if (particles.isNotEmpty) {
        for (final p in particles) {
          p.age += dt;
          final dFactor = exp(-p.drag * dt);
          p.vRow *= dFactor;
          p.vCol *= dFactor;
          p.row += p.vRow * dt;
          p.col += p.vCol * dt;
          p.vz -= p.gravity * dt;
          final nextZ = p.z + p.vz * dt;
          if (nextZ <= 0.0) {
            if (p.bounceOnGround && p.vz < -18.0) {
              p.z = 0.0;
              p.vz = -p.vz * 0.42;
              p.vRow *= 0.68;
              p.vCol *= 0.68;
            } else {
              p.z = 0.0;
              if (p.vz < 0) p.vz = 0.0;
            }
          } else {
            p.z = nextZ;
          }
          p.rotation += p.vRot * dt;
        }
        particles.removeWhere((p) => p.done);
      }
    }

    if (!headless && !finished && hitStopTimer > 0) {
      hitStopTimer = max(0.0, hitStopTimer - dt);
      for (final fx in effects) {
        fx.age += dt;
      }
      effects.removeWhere((fx) => fx.done);
      for (final ft in floatingTexts) {
        ft.age += dt;
      }
      floatingTexts.removeWhere((ft) => ft.done);
      return;
    }

    if (finished) {
      // Keep advancing death fade/tumble animation for the final slain unit
      for (final u in units) {
        if (!u.alive && u.deathProgress < 1.0) {
          u.animState = UnitAnimState.death;
          u.deathProgress = min(1.0, u.deathProgress + dt * 1.65);
          u.hitFlash = max(0, u.hitFlash - dt * 5.0);
        }
      }
      for (final fx in effects) {
        fx.age += dt;
      }
      effects.removeWhere((fx) => fx.done);
      for (final ft in floatingTexts) {
        ft.age += dt;
      }
      floatingTexts.removeWhere((ft) => ft.done);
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

    // Team-level periodic trait mechanics across seasons
    for (final team in [0, 1]) {
      final tm = _teamMechanics[team] ?? const {};

      // Tempest lightning @ 8s
      final tempTier = tm['tempest'] ?? 0;
      if (tempTier > 0 && !(_tempestTriggered[team] ?? false) && elapsed >= 8.0) {
        _tempestTriggered[team] = true;
        addShake(0.12);
        triggerFlash(const Color(0xFF38BDF8), 0.16);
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
            duration: 0.45,
          ));
          _spawnElementalParticles(e.visualRow, e.visualCol, VfxElement.lightning, count: 6);
        }
      }

      // Freljord storm @ 6s (shred + sunder + chill + 8% maxHp true dmg)
      final frelTier = tm['freljord'] ?? 0;
      if (frelTier > 0 && !(_freljordTriggered[team] ?? false) && elapsed >= 6.0) {
        _freljordTriggered[team] = true;
        addShake(0.10);
        triggerFlash(const Color(0xFF7DD3FC), 0.14);
        for (final e in units.where((x) => x.alive && x.team != team)) {
          e.shredTimer = max(e.shredTimer, 8.0);
          e.sunderTimer = max(e.sunderTimer, 8.0);
          _applyCc(e, CcType.chill, 4.0);
          _applyDamage(null, e, e.maxHp * 0.08,
              isMagic: false, canCrit: false, isTrue: true);
          effects.add(VisualEffect(
            type: VfxType.iceNova,
            row: e.visualRow,
            col: e.visualCol,
            radiusHex: 1.0,
            color: const Color(0xFF7DD3FC),
            duration: 0.45,
          ));
        }
      }

      // Shurima ascension @ 8s (+25% maxHp & +35% AS)
      final shuTier = tm['shurima'] ?? 0;
      if (shuTier > 0 && !(_shurimaTriggered[team] ?? false) && elapsed >= 8.0) {
        _shurimaTriggered[team] = true;
        for (final a in units.where((x) =>
            x.alive &&
            x.team == team &&
            TraitMechanics.unitHasMechanic(x, 'shurima', _mechTraitIds))) {
          final bonusHp = a.maxHp * 0.25;
          a.maxHp += bonusHp;
          a.hp += bonusHp;
          a.baseAttackSpeed = min(4.5, a.baseAttackSpeed + 0.35);
          effects.add(VisualEffect(
            type: VfxType.skyPillar,
            row: a.visualRow,
            col: a.visualCol,
            radiusHex: 0.75,
            color: const Color(0xFFFACC15),
            duration: 0.55,
          ));
          floatingTexts.add(FloatingText(
            text: 'THĂNG HOA!',
            row: a.visualRow,
            col: a.visualCol,
            color: const Color(0xFFFDE047),
            isBig: true,
          ));
        }
      }

      // Dragonlord strike @ 8s (stun + 8% true dmg + team AS)
      final dlTier = tm['dragonlord'] ?? 0;
      if (dlTier > 0 && !(_dragonlordTriggered[team] ?? false) && elapsed >= 8.0) {
        _dragonlordTriggered[team] = true;
        addShake(0.11);
        for (final e in units.where((x) => x.alive && x.team != team)) {
          _applyCc(e, CcType.stun, 1.2 + dlTier * 0.3);
          _applyDamage(null, e, e.maxHp * 0.08,
              isMagic: false, canCrit: false, isTrue: true);
        }
        for (final a in units.where((x) => x.alive && x.team == team)) {
          a.asBuffAmount = max(a.asBuffAmount, 0.20 + dlTier * 0.08);
          a.asBuffTimer = max(a.asBuffTimer, 6.0);
        }
      }

      // S6 Hextech pulse every 4.5s
      final hexTier = tm['s6_hextech'] ?? 0;
      if (hexTier > 0) {
        _hextechTimer[team] = (_hextechTimer[team] ?? 4.0) - dt;
        if (_hextechTimer[team]! <= 0) {
          _hextechTimer[team] = 4.5;
          for (final a in units.where((x) => x.alive && x.team == team)) {
            final sh = 90.0 * hexTier;
            _addShield(a, sh);
            effects.add(VisualEffect(
              type: VfxType.shield,
              row: a.visualRow,
              col: a.visualCol,
              radiusHex: 0.85,
              color: const Color(0xFF06B6D4),
              duration: 0.42,
            ));
          }
        }
      }

      // Chrono every 4s (+15% AS teamwide)
      final chrTier = tm['chrono'] ?? 0;
      if (chrTier > 0) {
        _chronoTimer[team] = (_chronoTimer[team] ?? 4.0) - dt;
        if (_chronoTimer[team]! <= 0) {
          _chronoTimer[team] = max(1.5, 4.0 - (chrTier - 1) * 0.8);
          for (final a in units.where((x) => x.alive && x.team == team)) {
            a.baseAttackSpeed = min(4.5, a.baseAttackSpeed * 1.15);
          }
        }
      }

      // Ocean every 3s (+12 mana teamwide)
      final ocTier = tm['ocean'] ?? 0;
      if (ocTier > 0) {
        _oceanTimer[team] = (_oceanTimer[team] ?? 3.0) - dt;
        if (_oceanTimer[team]! <= 0) {
          _oceanTimer[team] = 3.0;
          final manaGain = 10.0 + ocTier * 6.0;
          for (final a in units.where((x) => x.alive && x.team == team)) {
            if (a.maxMana > 0) a.mana = min(a.maxMana, a.mana + manaGain);
          }
        }
      }

      // Disco / Preserver every 3s (heal 5% maxHp or +8 mana if full)
      final dpTier = max(tm['disco'] ?? 0, tm['preserver'] ?? 0);
      if (dpTier > 0) {
        _discoTimer[team] = (_discoTimer[team] ?? 3.0) - dt;
        if (_discoTimer[team]! <= 0) {
          _discoTimer[team] = 3.0;
          for (final a in units.where((x) => x.alive && x.team == team)) {
            if (a.hp >= a.maxHp * 0.99) {
              if (a.maxMana > 0) a.mana = min(a.maxMana, a.mana + 8.0 * dpTier);
            } else {
              _healUnit(null, a, a.maxHp * (0.04 + 0.02 * dpTier));
            }
          }
        }
      }

      // Skirmisher / Berserker every 1s (+3 AD)
      final skTier = tm['skirmisher'] ?? 0;
      if (skTier > 0) {
        _skirmisherTimer[team] = (_skirmisherTimer[team] ?? 1.0) - dt;
        if (_skirmisherTimer[team]! <= 0) {
          _skirmisherTimer[team] = 1.0;
          for (final a in units.where((x) =>
              x.alive &&
              x.team == team &&
              TraitMechanics.unitHasMechanic(x, 'skirmisher', _mechTraitIds))) {
            a.ad += 3.0 * skTier;
          }
        }
      }

      // Set 19 K/DA 8s encore song effects (tier 5 stun, tier 6 max-HP burn)
      final kdaTier = tm['kda'] ?? 0;
      if (set.seasonNumber == 19 &&
          kdaTier >= 2 &&
          !(_kda8sTriggered[team] ?? false) &&
          elapsed >= 8.0) {
        _kda8sTriggered[team] = true;
        final boostMult = kdaTier >= 4 ? 1.25 : 1.0;
        for (final k in units.where((x) => x.alive && x.team == team && x.kdaTier > 0)) {
          _addShield(k, k.maxHp * 0.12 * boostMult * k.healingShieldMult);
          if (kdaTier >= 3) {
            k.kdaDecayAsTimer = 8.0;
            k.kdaDecayAsAmount = 0.45 * boostMult;
          }
          effects.add(VisualEffect(
            type: VfxType.musicPulse,
            row: k.visualRow,
            col: k.visualCol,
            radiusHex: 1.0,
            color: const Color(0xFFE879F9),
            secondaryColor: const Color(0xFFFFFFFF),
            duration: 0.48,
          ));
        }
        if (kdaTier >= 5) {
          for (final e in units.where((x) => x.alive && x.team != team)) {
            _applyCc(e, CcType.stun, 0.8 * boostMult);
            if (kdaTier >= 6) {
              e.burnTimer = max(e.burnTimer, 8.0);
              _applyDamage(null, e, e.maxHp * 0.08 * boostMult,
                  isMagic: true, canCrit: false, isDot: true);
            }
          }
        }
      }
    }

    // Update animations & timers
    for (final u in units) {
      // Smooth delayed ghost HP bar easing (TFT-style white/gold damage trail)
      if (u.displayHp > u.hp) {
        u.displayHp = max(u.hp, u.displayHp - max(u.maxHp * 0.45, (u.displayHp - u.hp) * 3.8) * dt);
      } else {
        u.displayHp = u.hp;
      }
      if (u.kdaDecayAsTimer > 0) u.kdaDecayAsTimer = max(0.0, u.kdaDecayAsTimer - dt);
      if (u.dazzledTimer > 0) u.dazzledTimer = max(0.0, u.dazzledTimer - dt);
      if (u.poisonTimer > 0) u.poisonTimer = max(0.0, u.poisonTimer - dt);
      if (u.manaLockTimer > 0) u.manaLockTimer = max(0.0, u.manaLockTimer - dt);
      if (u.divineTimer > 0) {
        u.divineTimer = max(0.0, u.divineTimer - dt);
        if (u.divineTimer == 0) {
          u.damageReduction = max(0.0, u.damageReduction - 0.25);
          u.trueDamageRatio = max(0.0, u.trueDamageRatio - 0.25);
        }
      }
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
        u.walkDustTimer -= dt;
        if (u.walkDustTimer <= 0) {
          u.walkDustTimer = 0.14;
          _addParticle(CombatParticle(
            row: u.visualRow + 0.18,
            col: u.visualCol + (_rng.nextDouble() - 0.5) * 0.2,
            vRow: (_rng.nextDouble() - 0.5) * 0.35,
            vCol: -dc.sign * 0.45 + (_rng.nextDouble() - 0.5) * 0.25,
            z: 2.0,
            vz: 14.0,
            gravity: -6.0,
            drag: 2.5,
            size: 5.5,
            endSize: 1.0,
            color: const Color(0x88CBD5E1),
            duration: 0.34,
            shape: ParticleShape.smoke,
            additive: false,
          ));
        }
      }
      // Subtle mana-ready shimmer motes when about to cast!
      if (u.maxMana > 0 && u.maxMana < 500 && u.mana / u.maxMana >= 0.88 && _rng.nextDouble() < dt * 7.0) {
        final col = u.combatProfile.element.primary;
        _addParticle(CombatParticle(
          row: u.visualRow + 0.15,
          col: u.visualCol + (_rng.nextDouble() - 0.5) * 0.42,
          vRow: 0,
          vCol: 0,
          z: 4.0,
          vz: 48.0,
          gravity: -15.0,
          drag: 1.5,
          size: 4.2,
          endSize: 0.5,
          color: col,
          coreColor: const Color(0xFFFFFFFF),
          duration: 0.38,
          shape: ParticleShape.diamond,
          additive: true,
        ));
      }
      u.hopHeight = (moveDist * 14.0).clamp(0.0, 10.0);
      u.hitFlash = max(0, u.hitFlash - dt * 5.0);
      u.castFlash = max(0, u.castFlash - dt * 2.1);
      u.castAnim = max(0, u.castAnim - dt * 1.65);
      u.attackAnim = max(0, u.attackAnim - dt * 3.4);
      u.afterimageTimer = max(0, u.afterimageTimer - dt * 2.2);
      u.castChannelTimer = max(0, u.castChannelTimer - dt);
      u.impactScalePulse = max(0, u.impactScalePulse - dt * 6.5);
      u.lungeOffsetX *= exp(-dt * 13.0);
      u.lungeOffsetY *= exp(-dt * 13.0);
      u.recoilOffsetX *= exp(-dt * 15.0);
      u.recoilOffsetY *= exp(-dt * 15.0);

      if (u.spinTimer > 0) {
        u.spinAngle += dt * 19.0;
      } else {
        u.spinAngle *= exp(-dt * 12.0);
        if (u.spinAngle.abs() < 0.02) u.spinAngle = 0.0;
      }

      if (u.combatProfile.castMotion == CastMotion.leapSlam && u.castAnim > 0) {
        u.castJumpHeight = sin(u.castAnim * pi) * 32.0;
      } else if ((u.combatProfile.castMotion == CastMotion.channelSky ||
              u.combatProfile.castMotion == CastMotion.sanctuaryPulse) &&
          u.castAnim > 0) {
        u.castJumpHeight = sin(u.castAnim * pi) * 14.0;
      } else {
        u.castJumpHeight *= exp(-dt * 14.0);
        if (u.castJumpHeight < 0.2) u.castJumpHeight = 0.0;
      }

      // Derive active animation state by priority
      if (u.castAnim > 0.08 || u.spinTimer > 0 || u.castChannelTimer > 0) {
        u.animState = UnitAnimState.cast;
      } else if (u.attackAnim > 0.08) {
        u.animState = UnitAnimState.attack;
      } else if (u.hitFlash > 0.45) {
        u.animState = UnitAnimState.hit;
      } else if (moveDist > 0.04) {
        u.animState = UnitAnimState.walk;
      } else {
        u.animState = UnitAnimState.idle;
      }

      // Decrement status timers & grant post-CC resilience to prevent infinite stun locks
      final wasHardCc = u.isStunned;
      if (u.ccGraceTimer > 0) u.ccGraceTimer = max(0, u.ccGraceTimer - dt);
      if (u.stunTimer > 0) u.stunTimer = max(0, u.stunTimer - dt);
      if (u.freezeTimer > 0) u.freezeTimer = max(0, u.freezeTimer - dt);
      if (u.knockupTimer > 0) {
        u.knockupTimer = max(0, u.knockupTimer - dt);
        u.knockupHeight = u.knockupTimer > 0 ? sin(u.knockupTimer * 6).abs() * 18.0 + 8.0 : 0.0;
      } else {
        u.knockupHeight = 0.0;
      }
      if (wasHardCc && !u.isStunned) {
        u.ccGraceTimer = max(u.ccGraceTimer, 0.55);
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
      if (u.blueBuffAmpTimer > 0) u.blueBuffAmpTimer = max(0, u.blueBuffAmpTimer - dt);
      if (u.evenshroudBuffTimer > 0) {
        u.evenshroudBuffTimer = max(0, u.evenshroudBuffTimer - dt);
        if (u.evenshroudBuffTimer <= 0 && u.evenshroudAppliedBonus > 0) {
          u.armor = max(0, u.armor - u.evenshroudAppliedBonus);
          u.mr = max(0, u.mr - u.evenshroudAppliedBonus);
          u.evenshroudAppliedBonus = 0;
        }
      }
      if (u.ddBleedPool > 0) {
        final tickBleed = min(
          u.ddBleedPool,
          max(u.ddBleedPool * dt * 0.45, u.maxHp * 0.02 * dt),
        );
        u.ddBleedPool -= tickBleed;
        if (u.hp > 1.0) {
          u.hp = max(1.0, u.hp - tickBleed);
        }
      }
      if (u.manazaneTimer > 0) {
        u.manazaneTimer = max(0, u.manazaneTimer - dt);
        if (u.maxMana > 0 && u.manaLockTimer <= 0 && !u.isStunned) {
          u.mana = min(u.maxMana, u.mana + 24.0 * dt);
        }
      }
      if (u.challengerBuffTimer > 0) u.challengerBuffTimer = max(0, u.challengerBuffTimer - dt);
      if (u.brambleCd > 0) u.brambleCd = max(0, u.brambleCd - dt);
      if (u.bramblePulseAnim > 0) u.bramblePulseAnim = max(0, u.bramblePulseAnim - dt);
      if (u.btTriggerAnim > 0) u.btTriggerAnim = max(0, u.btTriggerAnim - dt);
      if (u.sterakTriggerAnim > 0) u.sterakTriggerAnim = max(0, u.sterakTriggerAnim - dt);
      if (u.vowTriggerAnim > 0) u.vowTriggerAnim = max(0, u.vowTriggerAnim - dt);
      if (u.crownguardTriggerAnim > 0) u.crownguardTriggerAnim = max(0, u.crownguardTriggerAnim - dt);
      if (u.sunfireArcTimer > 0) u.sunfireArcTimer = max(0, u.sunfireArcTimer - dt);
      if (u.invulnTimer > 0) u.invulnTimer = max(0, u.invulnTimer - dt);
      if (u.tempDrTimer > 0) {
        u.tempDrTimer = max(0, u.tempDrTimer - dt);
        if (u.tempDrTimer <= 0) u.tempDrAmount = 0;
      }
      if (u.dotTimer > 0 && u.dotDps > 0 && u.alive) {
        u.dotTimer = max(0, u.dotTimer - dt);
        u.dotTickAcc += dt;
        if (u.dotTickAcc >= 0.5 || u.dotTimer <= 0) {
          final slice = u.dotTickAcc;
          u.dotTickAcc = 0;
          final src = u.dotSourceId != null
              ? units.where((x) => x.uid == u.dotSourceId).firstOrNull
              : null;
          _applyDamage(
            src,
            u,
            u.dotDps * slice,
            isMagic: u.dotIsMagic,
            canCrit: false,
            isDot: true,
          );
        }
        if (u.dotTimer <= 0) {
          u.dotDps = 0;
          u.dotSourceId = null;
        }
      }
      if (u.bastionActive && elapsed >= 10.0) {
        u.bastionActive = false;
        u.armor = max(0, u.armor - u.bastionBonusArmor);
        u.mr = max(0, u.mr - u.bastionBonusMr);
        u.bastionBonusArmor = 0;
        u.bastionBonusMr = 0;
      }
    }

    // Advance projectiles, emit comet trail particles, and trigger synchronized onImpact callbacks cleanly
    final arrivedProjectiles = <Projectile>[];
    for (final p in projectiles) {
      p.progress += dt * p.speed;
      p.spinPhase += dt * 16.0;
      p.trailTimer -= dt;
      if (p.trailTimer <= 0 && (p.isSpell || p.scale >= 1.1 || p.style == ProjectileStyle.fireball || p.style == ProjectileStyle.rocket)) {
        p.trailTimer = p.isSpell ? 0.032 : 0.055;
        final curR = p.fromRow + (p.toRow - p.fromRow) * p.progress.clamp(0.0, 1.0);
        final curC = p.fromCol + (p.toCol - p.fromCol) * p.progress.clamp(0.0, 1.0);
        final curZ = sin(p.progress.clamp(0.0, 1.0) * pi) * p.arcHeight;
        _addParticle(CombatParticle(
          row: curR + (_rng.nextDouble() - 0.5) * 0.08,
          col: curC + (_rng.nextDouble() - 0.5) * 0.08,
          vRow: (_rng.nextDouble() - 0.5) * 0.4,
          vCol: (_rng.nextDouble() - 0.5) * 0.4,
          z: curZ,
          vz: 12.0,
          gravity: 20.0,
          drag: 3.0,
          size: p.style == ProjectileStyle.rocket ? 7.5 : 5.0,
          endSize: 0.6,
          color: p.style == ProjectileStyle.rocket ? const Color(0xFFCBD5E1) : p.color,
          coreColor: p.element.core,
          duration: p.isSpell ? 0.28 : 0.20,
          shape: p.style == ProjectileStyle.rocket
              ? ParticleShape.smoke
              : (p.style == ProjectileStyle.fireball ? ParticleShape.flame : ParticleShape.spark),
          additive: p.style != ProjectileStyle.rocket,
        ));
      }
      if (p.progress >= 1.0) {
        arrivedProjectiles.add(p);
      }
    }
    if (arrivedProjectiles.isNotEmpty) {
      projectiles.removeWhere((p) => p.progress >= 1.0);
      for (final p in arrivedProjectiles) {
        if (!finished) {
          p.onImpact?.call();
        }
      }
    }

    // Tick deterministic scheduled combat actions (multi-wave, sniper lock, meteor landing, etc.)
    if (_scheduledActions.isNotEmpty) {
      final ready = <ScheduledCombatAction>[];
      for (final a in _scheduledActions) {
        a.delay -= dt;
        if (a.delay <= 0) {
          ready.add(a);
        }
      }
      if (ready.isNotEmpty) {
        _scheduledActions.removeWhere((a) => a.delay <= 0);
        for (final a in ready) {
          if (!finished) {
            a.action();
          }
        }
      }
    }

    for (final fx in effects) {
      fx.age += dt;
    }
    effects.removeWhere((fx) => fx.done);
    for (final ft in floatingTexts) {
      ft.age += dt;
    }
    floatingTexts.removeWhere((ft) => ft.done);

    final speedMult = isOvertime ? 2.6 : 1.0;

    // v7.0 Periodic trait mechanics (Dynamo, Ionia, Portal, Wraith, Solar, Marksman, Rebel, etc.)
    TraitMechanics.applyPeriodicTick(
      dt: dt * speedMult,
      units: units,
      teamMechanics: _teamMechanics,
      mechTraitIds: _mechTraitIds,
      applyDamage: (atk, tgt, dmg,
              {required bool isMagic, bool canCrit = false, bool isTrue = false}) =>
          _applyDamage(atk, tgt, dmg,
              isMagic: isMagic, canCrit: canCrit, isTrue: isTrue),
      healUnit: _healUnit,
      effects: effects,
      floatingTexts: floatingTexts,
    );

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

      // Archangel's Staff (+30 AP every 5s, stacked + radiant 1.5x)
      if (u.hasArchangels) {
        u.archangelTimer += dt;
        if (u.archangelTimer >= 5.0) {
          u.archangelTimer -= 5.0;
          u.archangelStacks++;
          final apGain = 30.0 *
              ((u.archangelsCount - u.radiantArchangelsCount) +
                  u.radiantArchangelsCount * 1.5);
          u.ap += apGain;
          floatingTexts.add(FloatingText(
            text: '+${apGain.round()} AP',
            row: u.visualRow,
            col: u.visualCol,
            color: const Color(0xFF93C5FD),
          ));
        }
      }

      // Crownguard (+35 AP after 8s, stacked + radiant 1.5x)
      if (u.hasCrownguard && !u.crownguardTriggered) {
        u.crownguardTimer -= dt;
        if (u.crownguardTimer <= 0) {
          u.crownguardTriggered = true;
          u.crownguardTriggerAnim = 0.65;
          final cgAp = 35.0 *
              ((u.crownguardCount - u.radiantCrownguardCount) +
                  u.radiantCrownguardCount * 1.5);
          u.ap += cgAp;
        }
      }

      // QSS (+4% AS / Radiant +7% AS every 2s, stacked multiplicatively)
      if (u.hasQuicksilver) {
        u.qssTickTimer -= dt;
        if (u.qssTickTimer <= 0) {
          u.qssTickTimer = 2.0;
          u.qssStacks++;
          final normQss = max(0, u.qssCount - u.radiantQssCount);
          final mult = pow(1.04, normQss) * pow(1.07, u.radiantQssCount);
          u.baseAttackSpeed = min(4.5, u.baseAttackSpeed * mult);
        }
      }

      // Sunfire Cape (every 2s burn + wound up to sunfireCount enemies within 2 hexes, 3 if radiant)
      if (u.hasSunfire) {
        u.sunfireTimer -= dt;
        if (u.sunfireTimer <= 0) {
          u.sunfireTimer = 2.0;
          final sfRange = u.radiantSunfireCount > 0 ? 3 : 2;
          final burnTargets = units
              .where((e) =>
                  e.alive &&
                  e.team != u.team &&
                  HexGrid.hexDistance(u.row, u.col, e.row, e.col) <= sfRange)
              .toList()
            ..sort((a, b) => a.burnTimer.compareTo(b.burnTimer));
          for (final bt in burnTargets.take(max(1, u.sunfireCount))) {
            bt.burnTimer = 4.0;
            bt.woundTimer = 4.0;
            u.sunfireArcTimer = 0.45;
            u.sunfireTargetRow = bt.visualRow;
            u.sunfireTargetCol = bt.visualCol;
            effects.add(VisualEffect(
              type: VfxType.burst,
              row: bt.visualRow,
              col: bt.visualCol,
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

      // Dragon's Claw (heal 5% maxHp every 2s, stacked + radiant 1.5x)
      if (u.hasDragonsClaw) {
        u.dclawTimer -= dt;
        if (u.dclawTimer <= 0) {
          u.dclawTimer = 2.0;
          final dcMult = (u.dclawCount - u.radiantDclawCount) +
              u.radiantDclawCount * 1.5;
          _healUnit(u, u, u.maxHp * 0.05 * dcMult);
        }
      }

      // Redemption (heal allies within 1 hex for 15% missing HP every 5s, stacked + radiant 1.5x)
      if (u.hasRedemption) {
        u.redemptionTimer -= dt;
        if (u.redemptionTimer <= 0) {
          u.redemptionTimer = 5.0;
          final redMult = (u.redemptionCount - u.radiantRedemptionCount) +
              u.radiantRedemptionCount * 1.5;
          final pct = (0.15 * redMult).clamp(0.0, 0.55);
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
            _healUnit(u, a, (a.maxHp - a.hp) * pct);
          }
        }
      }

      // Radiant Warmog's Pride (heal 2% maxHp every 1s per copy)
      if (u.hasRadiantWarmogs) {
        u.warmogsRegenTimer -= dt;
        if (u.warmogsRegenTimer <= 0) {
          u.warmogsRegenTimer += 1.0;
          _healUnit(u, u, u.maxHp * 0.02 * max(1, u.radWarmogsCount));
        }
      }

      // Shadow item self-burn (1% maxHp per second, non-lethal)
      if (u.hasShadowSelfBurn) {
        final burn = u.maxHp * 0.01 * dt;
        if (u.hp > 1.0) {
          u.hp = max(1.0, u.hp - burn);
        }
      }

      // Tactician's Cape (+1 bonus gold every 10s of combat)
      if (u.hasTacticiansCape) {
        u.capeGoldTimer -= dt;
        if (u.capeGoldTimer <= 0) {
          u.capeGoldTimer += 10.0;
          combatBonusGold[u.team] = (combatBonusGold[u.team] ?? 0) + 1;
          floatingTexts.add(FloatingText(
            text: '+1g',
            row: u.visualRow - 0.15,
            col: u.visualCol,
            color: const Color(0xFFFACC15),
          ));
        }
      }

      // Talisman of Ascension (double maxHp + 30% DA after 22s)
      if (u.hasAscension && !u.ascensionTriggered) {
        u.ascensionTimer -= dt;
        if (u.ascensionTimer <= 0) {
          u.ascensionTriggered = true;
          final add = u.maxHp;
          u.maxHp += add;
          u.hp += add;
          u.displayHp = u.hp;
          u.damageAmp += 0.30;
          u.modelScale = max(u.modelScale, 1.28);
          floatingTexts.add(FloatingText(
            text: 'THĂNG HOA!',
            row: u.visualRow - 0.15,
            col: u.visualCol,
            color: const Color(0xFFFDE047),
            isBig: true,
          ));
        }
      }

      // Elderwood 2s stacking
      final ewTier = _teamMechanics[u.team]?['elderwood'] ?? 0;
      if (ewTier > 0 &&
          TraitMechanics.unitHasMechanic(u, 'elderwood', _mechTraitIds) &&
          u.elderwoodStacks < 5) {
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

      // Mascot (S8): periodic % maxHp regen every 2s
      final masTier = _teamMechanics[u.team]?['mascot'] ?? 0;
      if (masTier > 0) {
        u.mascotTimer -= dt;
        if (u.mascotTimer <= 0) {
          u.mascotTimer = 2.0;
          final isMascot = TraitMechanics.unitHasMechanic(u, 'mascot', _mechTraitIds);
          final pct = (0.015 + 0.015 * masTier) * (isMascot ? 2.0 : 1.0);
          _healUnit(u, u, u.maxHp * pct);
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

      // Ranger surge timer (every 4s, gain AS bonus for 3s)
      if (u.rangerSurgeActive) {
        u.rangerSurgeTimer -= dt;
        if (u.rangerSurgeTimer <= 0) u.rangerSurgeActive = false;
      } else if (u.rangerTimer < 500) {
        u.rangerTimer -= dt;
        if (u.rangerTimer <= 0) {
          u.rangerTimer = 4.0;
          u.rangerSurgeActive = true;
          u.rangerSurgeTimer = 3.0;
        }
      }

      // Active Spin Whirlwind ticking
      if (u.spinTimer > 0) {
        u.spinTimer -= dt;
        u.spinTickAcc += dt;
        if (u.spinTickAcc >= 0.45) {
          u.spinTickAcc -= 0.45;
          final spinRad = max(1, u.ability.radius) + starRadiusBonus(u.starLevel, u.cost);
          effects.add(VisualEffect(
            type: VfxType.spinSlash,
            row: u.visualRow,
            col: u.visualCol,
            radiusHex: spinRad.toDouble() + 0.35,
            color: u.primaryColor,
            duration: 0.32,
          ));
          final isMag = u.ability.isMagic;
          final sMult = starSkillMult(u.starLevel, u.cost, isMagic: isMag);
          final statMult = isMag
              ? (u.ap / 100.0)
              : ((u.ad / max(30.0, u.baseAd)).clamp(0.5, 4.0) *
                  (1.0 + max(0.0, u.ap - 100.0) * 0.002));
          final spinDmg = u.ability.power * sMult * statMult * 0.34;
          final ccScale = starCcMult(u.starLevel, u.cost);
          for (final e in units.where((x) =>
              x.alive &&
              x.team != u.team &&
              HexGrid.hexDistance(u.row, u.col, x.row, x.col) <= spinRad)) {
            _applyDamage(u, e, spinDmg,
                isMagic: isMag,
                canCrit: u.hasSpellCrit || !isMag,
                isTrue: u.ability.isTrueDamage);
            if (u.ability.ccType != CcType.none && !u.spinCcApplied) {
              _applyCc(
                e,
                u.ability.ccType,
                (u.ability.ccDuration > 0 ? u.ability.ccDuration : 1.0) * ccScale,
              );
            }
            if (u.ability.sunder) e.sunderTimer = 4.0;
            if (u.ability.shred) e.shredTimer = 4.0;
            if (u.ability.wound || u.hasBurn) e.woundTimer = 4.0;
          }
          if (u.ability.ccType != CcType.none) {
            u.spinCcApplied = true;
          }
        }
      }

      if (u.maxMana > 0 && u.manaPerSec > 0 && !u.isStunned && u.manaLockTimer <= 0) {
        u.mana = min(u.maxMana, u.mana + u.manaPerSec * dt * speedMult);
      }

      // Skip action if stunned / knocked up / frozen
      if (u.isStunned || u.range <= 0) continue;

      final target = _findTarget(u);
      if (target == null) continue;
      u.targetId = target.uid;
      u.facingRight = target.col >= u.col;

      final dist = HexGrid.hexDistance(u.row, u.col, target.row, target.col);

      final globalCast = u.combatProfile.signature == SignatureSkill.hookPull ||
          u.ability.targeting == AbilityTargeting.farthest ||
          u.ability.targeting == AbilityTargeting.lowestHpAlly ||
          u.ability.type == AbilityType.healTeam ||
          u.ability.effects.any((e) => e.type == AbilityEffectType.pull);
      if (u.maxMana > 0 &&
          u.mana >= u.maxMana &&
          (globalCast || dist <= max(u.range + 1, 2))) {
        u.mana = 0;
        u.manaLockTimer = 0.45;
        _castAbility(u, target);
        if (u.hasLichBane) u.lichBaneReady = true;
        if (u.hasBlueBuff) {
          final bbRefund = u.radiantBlueBuffCount > 0 ? 20.0 : 10.0;
          u.mana = min(u.maxMana, u.mana + bbRefund);
        }
        if (u.hasManazane && !u.manazaneTriggered) {
          u.manazaneTriggered = true;
          u.manazaneTimer = 5.0;
        }
        if (u.hasNashors) u.nashorTimer = 5.0;
        u.attackCooldown = max(u.attackCooldown, 0.20 / speedMult);
        continue;
      }

      // Always cool down attacks even while walking so units strike immediately on arrival.
      u.attackCooldown = max(0.0, u.attackCooldown - dt * speedMult);
      if (dist <= u.range) {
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
          u.moveCooldown = 0.28;
        }
      }
    }

    // Dynamic Gargoyle Stoneplate armor/mr count (stacked + radiant 1.5x)
    for (final u in units) {
      if (u.alive && u.hasGargoyle) {
        final targetingMe = units
            .where((e) => e.alive && e.team != u.team && e.targetId == u.uid)
            .length;
        final gargMult = (u.gargoyleCount - u.radiantGargoyleCount) +
            u.radiantGargoyleCount * 1.5;
        u.gargoyleTargetCount = targetingMe;
        u.bonusArmorTemp = targetingMe * 10.0 * gargMult;
        u.bonusMrTemp = targetingMe * 10.0 * gargMult;
      } else {
        u.gargoyleTargetCount = 0;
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
      // Authentic TFT: only non-summon champions add to player damage (min 1 if only summons remain).
      final champSurvivors = units
          .where((u) => u.alive && u.team == winner && !u.isSummon && u.pveSpriteKey != 'jade_statue')
          .length;
      final damageSurvivors = champSurvivors > 0
          ? champSurvivors
          : (winner == 0 ? (t0Alive > 0 ? 1 : 0) : (t1Alive > 0 ? 1 : 0));
      final kills0 = units.where((u) => !u.alive && u.team == 1 && !u.isSummon).length;
      final kills1 = units.where((u) => !u.alive && u.team == 0 && !u.isSummon).length;
      final totalDeaths = units.where((u) => !u.alive && !u.isSummon).length;
      final dmg0 = units.where((u) => u.team == 0).fold<double>(0.0, (s, u) => s + u.totalDamageDealt);
      final dmg1 = units.where((u) => u.team == 1).fold<double>(0.0, (s, u) => s + u.totalDamageDealt);
      final casts0 = units.where((u) => u.team == 0).fold<int>(0, (s, u) => s + u.castCount);
      final casts1 = units.where((u) => u.team == 1).fold<int>(0, (s, u) => s + u.castCount);
      result = CombatResult(
        winnerTeam: winner,
        team0Survivors: t0Alive,
        team1Survivors: t1Alive,
        damageToLoser: winner == -1
            ? 0
            : calculateTacticianDamage(stage, damageSurvivors, isPvE: isPvECombat),
        isOvertime: isOvertime,
        duration: elapsed,
        starcallerHealTeam0: starcallerHealTeam0,
        starcallerHealTeam1: starcallerHealTeam1,
        killsTeam0: kills0,
        killsTeam1: kills1,
        totalDamageTeam0: dmg0,
        totalDamageTeam1: dmg1,
        totalCastsTeam0: casts0,
        totalCastsTeam1: casts1,
        totalDeaths: totalDeaths,
      );
      _captureDamageSnapshot();
    }
    if (headless) {
      effects.clear();
      floatingTexts.clear();
      particles.clear();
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

  void _schedule(double delay, void Function() action) {
    _scheduledActions.add(ScheduledCombatAction(delay: delay, action: action));
  }

  /// Perpendicular distance from point (pr, pc) to line segment (ar, ac) -> (br, bc).
  static double _distPointToSegment(
    double pr,
    double pc,
    double ar,
    double ac,
    double br,
    double bc,
  ) {
    final vr = br - ar;
    final vc = bc - ac;
    final lenSq = vr * vr + vc * vc;
    if (lenSq < 1e-6) {
      return sqrt((pr - ar) * (pr - ar) + (pc - ac) * (pc - ac));
    }
    final t = (((pr - ar) * vr + (pc - ac) * vc) / lenSq).clamp(0.0, 1.0);
    final projR = ar + t * vr;
    final projC = ac + t * vc;
    return sqrt((pr - projR) * (pr - projR) + (pc - projC) * (pc - projC));
  }

  static bool _isInCone(
    CombatUnit origin,
    double dirAngle,
    CombatUnit target,
    double maxRangeHex,
    double halfAngleRad,
  ) {
    final dr = target.visualRow - origin.visualRow;
    final dc = target.visualCol - origin.visualCol;
    final d = sqrt(dr * dr + dc * dc);
    if (d > maxRangeHex) return false;
    if (d < 0.05) return true;
    var diff = atan2(dr, dc) - dirAngle;
    while (diff > pi) {
      diff -= 2 * pi;
    }
    while (diff < -pi) {
      diff += 2 * pi;
    }
    return diff.abs() <= halfAngleRad;
  }

  HexCoord? _findNearestEmptyAdjacent(
    int targetRow,
    int targetCol, {
    CombatUnit? exclude,
    int? preferAwayFromRow,
    int? preferAwayFromCol,
  }) {
    final occ = _occupiedSet(exclude: exclude);
    final candidates = HexGrid.neighbors(targetRow, targetCol)
        .where((c) => !occ.contains(c))
        .toList();
    if (candidates.isEmpty) {
      // Fall back to radius-2 ring if adjacent hexes are full.
      for (int r = 0; r < HexGrid.rows; r++) {
        for (int c = 0; c < HexGrid.cols; c++) {
          final hc = HexCoord(r, c);
          if (!occ.contains(hc) && HexGrid.hexDistance(targetRow, targetCol, r, c) <= 2) {
            candidates.add(hc);
          }
        }
      }
    }
    if (candidates.isEmpty) return null;
    if (preferAwayFromRow != null && preferAwayFromCol != null) {
      candidates.sort((a, b) =>
          HexGrid.hexDistance(preferAwayFromRow, preferAwayFromCol, b.row, b.col)
              .compareTo(HexGrid.hexDistance(
                  preferAwayFromRow, preferAwayFromCol, a.row, a.col)));
    }
    return candidates.first;
  }

  void _spawnElementalHitSpark(CombatUnit target, VfxElement elem, {double radius = 0.42}) {
    effects.add(VisualEffect(
      type: elem == VfxElement.ice
          ? VfxType.iceNova
          : elem == VfxElement.fire
              ? VfxType.groundScorch
              : VfxType.burst,
      row: target.visualRow,
      col: target.visualCol,
      radiusHex: radius,
      color: elem.primary,
      secondaryColor: elem.core,
      duration: 0.26,
    ));
    _spawnElementalParticles(target.visualRow, target.visualCol, elem, count: 5, speed: 2.0);
  }

  void _applyAttackOnHit(
    CombatUnit attacker,
    CombatUnit target, {
    bool spawnImpactVfx = false,
    bool isExtraStrike = false,
  }) {
    if (!target.alive) return;
    final elem = attacker.combatProfile.element;
    final paragonActive = (_teamMechanics[attacker.team]?['paragon'] ?? 0) > 0;
    if (paragonActive) {
      if (TraitMechanics.unitHasMechanic(attacker, 'star_guardian', _mechTraitIds)) {
        _applyDamage(attacker, target, attacker.ad * 0.65, isMagic: true, canCrit: true);
        _applyDamage(attacker, target, attacker.ad * 0.35,
            isMagic: false, canCrit: true, isTrue: true);
      } else {
        _applyDamage(attacker, target, attacker.ad, isMagic: true, canCrit: true);
      }
    } else {
      _applyDamage(attacker, target, attacker.ad, isMagic: false, canCrit: true);
    }
    if (spawnImpactVfx) {
      _spawnElementalHitSpark(target, elem, radius: 0.36);
    }
    if (attacker.hasBurn) {
      final burnDur =
          (attacker.radiantRedBuffCount > 0 || attacker.radiantMorelloCount > 0)
              ? 5.0
              : 4.0;
      target.burnTimer = max(target.burnTimer, burnDur);
      target.woundTimer = max(target.woundTimer, burnDur);
    }
    if (attacker.hasLastWhisper) {
      target.sunderTimer = max(
        target.sunderTimer,
        attacker.radiantLastWhisperCount > 0 ? 5.0 : 3.0,
      );
    }

    // Trait on-hit stacking & healing
    final wildTier = _teamMechanics[attacker.team]?['wild_fury'] ?? 0;
    if (wildTier > 0 &&
        (wildTier >= 2 ||
            TraitMechanics.unitHasMechanic(
                attacker, 'wild_fury', _mechTraitIds)) &&
        attacker.wildStacks < 5) {
      attacker.wildStacks++;
    }
    if ((_teamMechanics[attacker.team]?['duelist'] ?? 0) > 0 &&
        TraitMechanics.unitHasMechanic(attacker, 'duelist', _mechTraitIds) &&
        attacker.duelistStacks < 8) {
      attacker.duelistStacks++;
    }
    // Divine (S4): ascend on 6th attack for 3 / 6 / 9 / 15s
    final divTierAtk = _teamMechanics[attacker.team]?['divine'] ?? 0;
    if (divTierAtk > 0 &&
        !attacker.divineAscended &&
        TraitMechanics.unitHasMechanic(attacker, 'divine', _mechTraitIds)) {
      attacker.divineAttackCount++;
      if (attacker.divineAttackCount >= 6) {
        _triggerDivineAscension(attacker, divTierAtk);
      }
    }
    if (attacker.nobleBuffed && attacker.alive) {
      final nobleTier = _teamMechanics[attacker.team]?['s1_noble'] ?? 1;
      _healUnit(attacker, attacker, nobleTier >= 2 ? 35.0 : 30.0);
    }

    // Poison (S2): apply mana cost increase / mana drain on hit
    if ((_teamMechanics[attacker.team]?['poison'] ?? 0) > 0 &&
        TraitMechanics.unitHasMechanic(attacker, 'poison', _mechTraitIds)) {
      target.poisonTimer = 4.0;
      target.mana = max(0.0, target.mana - 6.0);
    }

    // Whispers (S7): sunder + shred + stack AD & AP
    final whTier = _teamMechanics[attacker.team]?['whispers'] ?? 0;
    if (whTier > 0 && TraitMechanics.unitHasMechanic(attacker, 'whispers', _mechTraitIds)) {
      target.sunderTimer = max(target.sunderTimer, 6.0);
      target.shredTimer = max(target.shredTimer, 6.0);
      if (attacker.whispersStacks < 25) {
        attacker.whispersStacks++;
        attacker.ad += 2.0 * whTier;
        attacker.ap += 2.0 * whTier;
      }
    }

    // Warrior (S7): 50% chance for empowered strike
    final warTier = _teamMechanics[attacker.team]?['warrior'] ?? 0;
    if (!isExtraStrike &&
        warTier > 0 &&
        TraitMechanics.unitHasMechanic(attacker, 'warrior', _mechTraitIds) &&
        _rng.nextDouble() < 0.50) {
      _applyDamage(attacker, target, attacker.ad * (0.45 + 0.25 * warTier),
          isMagic: false, canCrit: true);
    }

    // Cannoneer / Artillerist / Revel (S7/S13): every 5th attack fires explosive AoE shell
    final canTier = _teamMechanics[attacker.team]?['cannoneer'] ?? 0;
    if (!isExtraStrike &&
        canTier > 0 &&
        TraitMechanics.unitHasMechanic(attacker, 'cannoneer', _mechTraitIds)) {
      attacker.cannoneerCounter++;
      if (attacker.cannoneerCounter % 5 == 0) {
        effects.add(VisualEffect(
          type: VfxType.burst,
          row: target.visualRow,
          col: target.visualCol,
          radiusHex: 1.15,
          color: const Color(0xFFF97316),
          secondaryColor: const Color(0xFFFEF08A),
          duration: 0.36,
        ));
        for (final e in units.where((x) =>
            x.alive &&
            x.team != attacker.team &&
            HexGrid.hexDistance(target.row, target.col, x.row, x.col) <= 1)) {
          _applyDamage(attacker, e, attacker.ad * (1.20 + 0.25 * canTier),
              isMagic: false, canCrit: true);
        }
      }
    }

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
      if (attacker.maxMana > 0) {
        attacker.mana = min(attacker.maxMana, attacker.mana + 15);
      }
    }

    // v7.0 Data-driven on-attack trait hooks (Gunner, LaserCorps, Boombot, Bees, Ghostly, etc.)
    if (!isExtraStrike && target.alive) {
      TraitMechanics.applyOnAttack(
        attacker: attacker,
        target: target,
        units: units,
        teamMechs: _teamMechanics[attacker.team] ?? const {},
        mechTraitIds: _mechTraitIds,
        applyDamage: (atk, tgt, dmg,
                {required bool isMagic, bool canCrit = false, bool isTrue = false}) =>
            _applyDamage(atk, tgt, dmg,
                isMagic: isMagic, canCrit: canCrit, isTrue: isTrue),
        healUnit: _healUnit,
        effects: effects,
      );
    }

    // Statikk Shiv every 3rd attack -> chain lightning + MR Shred (scales with copies)!
    if (attacker.hasStatikk) {
      attacker.statikkCounter = attacker.attackCount % 3;
      if (attacker.attackCount % 3 == 0) {
        final targets = units
            .where((e) => e.alive && e.team != attacker.team)
            .toList()
          ..sort((a, b) => HexGrid.hexDistance(target.row, target.col, a.row, a.col)
              .compareTo(HexGrid.hexDistance(target.row, target.col, b.row, b.col)));
        final normSt = max(0, attacker.statikkCount - attacker.radiantStatikkCount);
        final zapDmg = 38.0 * normSt + 62.0 * attacker.radiantStatikkCount;
        final maxTargets = attacker.radiantStatikkCount > 0 ? 5 : 4;
        for (final e in targets.take(maxTargets)) {
          e.shredTimer = 5.0;
          _applyDamage(attacker, e, zapDmg, isMagic: true, canCrit: false);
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
    }

    // Runaan's Hurricane secondary bolts (stacked + radiant 0.85x)
    if (attacker.hasRunaans && !isExtraStrike) {
      final alt = units
          .where((e) => e.alive && e.team != attacker.team && e.uid != target.uid)
          .toList()
        ..sort((a, b) => HexGrid.hexDistance(attacker.row, attacker.col, a.row, a.col)
            .compareTo(HexGrid.hexDistance(attacker.row, attacker.col, b.row, b.col)));
      if (alt.isNotEmpty) {
        for (int bi = 0; bi < attacker.runaansCount; bi++) {
          final secTarget = alt[bi % alt.length];
          final boltMult = bi < attacker.radiantRunaansCount ? 0.85 : 0.55;
          projectiles.add(Projectile(
            id: 'p_${_projSerial++}',
            team: attacker.team,
            fromRow: attacker.visualRow,
            fromCol: attacker.visualCol,
            toRow: secTarget.visualRow,
            toCol: secTarget.visualCol,
            color: const Color(0xFF2DD4BF),
            style: attacker.combatProfile.projectileStyle,
            element: VfxElement.wind,
            scale: bi < attacker.radiantRunaansCount ? 1.0 : 0.85,
            speed: 7.2,
            onImpact: () {
              if (secTarget.alive) {
                _applyDamage(attacker, secTarget, attacker.ad * boltMult,
                    isMagic: false, canCrit: false);
              }
            },
          ));
        }
      }
    }

    // Blademaster / Multistriker extra strike!
    if (!isExtraStrike &&
        target.alive &&
        attacker.extraStrikeChance > 0 &&
        _rng.nextDouble() < attacker.extraStrikeChance) {
      floatingTexts.add(FloatingText(
        text: 'LIÊN KÍCH!',
        row: attacker.visualRow - 0.1,
        col: attacker.visualCol,
        color: const Color(0xFFFDE047),
      ));
      _applyAttackOnHit(attacker, target, spawnImpactVfx: true, isExtraStrike: true);
    }

    // Sharpshooter / Twinshot / Trickshot / Gunslinger bonus bounce shot
    final sharpTier = _teamMechanics[attacker.team]?['sharpshooter'] ?? 0;
    final isSharp = sharpTier > 0 &&
        TraitMechanics.unitHasMechanic(attacker, 'sharpshooter', _mechTraitIds);
    final isGun = (_teamMechanics[attacker.team]?['gunslinger'] ?? 0) > 0 &&
        TraitMechanics.unitHasMechanic(attacker, 'gunslinger', _mechTraitIds);
    if (!isExtraStrike && (isSharp || isGun)) {
      final alt = units
          .where((e) => e.alive && e.team != attacker.team && e.uid != target.uid)
          .toList()
        ..shuffle(_rng);
      final bounces = isSharp ? sharpTier.clamp(1, 3) : 1;
      final bounceMult = isSharp
          ? (sharpTier >= 3 ? 0.65 : (sharpTier == 2 ? 0.50 : 0.35))
          : 0.45;
      for (final pick in alt.take(bounces)) {
        projectiles.add(Projectile(
          id: 'p_${_projSerial++}',
          team: attacker.team,
          fromRow: target.visualRow,
          fromCol: target.visualCol,
          toRow: pick.visualRow,
          toCol: pick.visualCol,
          color: attacker.combatProfile.element.primary,
          style: attacker.combatProfile.projectileStyle,
          element: attacker.combatProfile.element,
          scale: 0.78,
          speed: 7.8,
          onImpact: () {
            if (pick.alive) {
              _applyDamage(attacker, pick, attacker.ad * bounceMult,
                  isMagic: false, canCrit: false);
            }
          },
        ));
      }
    }
  }

  void _triggerDivineAscension(CombatUnit unit, int tier) {
    unit.divineAscended = true;
    unit.stunTimer = 0;
    unit.freezeTimer = 0;
    unit.knockupTimer = 0;
    unit.divineTimer = switch (tier) {
      1 => 3.0,
      2 => 6.0,
      3 => 9.0,
      _ => 15.0,
    };
    unit.damageReduction = (unit.damageReduction + 0.25).clamp(0.0, 0.72);
    unit.trueDamageRatio = (unit.trueDamageRatio + 0.25).clamp(0.0, 0.75);
    floatingTexts.add(FloatingText(
      text: 'THĂNG HOA!',
      row: unit.visualRow - 0.1,
      col: unit.visualCol,
      color: const Color(0xFFFDE047),
      isBig: true,
    ));
  }

  void _performAttack(CombatUnit attacker, CombatUnit target) {
    if (attacker.hasFishbones) {
      final enemies = units
          .where((e) => e.alive && e.team != attacker.team && !e.isUntargetable)
          .toList();
      if (enemies.isNotEmpty) {
        target = enemies[_rng.nextInt(enemies.length)];
      }
    }
    attacker.attackCount++;
    attacker.attackSide = -attacker.attackSide;
    attacker.attackTargetRow = target.visualRow;
    attacker.attackTargetCol = target.visualCol;
    if (attacker.maxMana > 0 && attacker.manaLockTimer <= 0) {
      final shojinBonus =
          (attacker.shojinCount - attacker.radiantShojinCount) * 5.0 +
              attacker.radiantShojinCount * 8.0;
      attacker.mana = min(attacker.maxMana, attacker.mana + 10.0 + shojinBonus);
    }
    attacker.attackAnim = 1.0;
    attacker.animState = UnitAnimState.attack;

    if (attacker.hasStatikk) attacker.statikkCounter = attacker.attackCount % 3;
    if (attacker.hasSilvermere && attacker.attackCount % 3 == 0) {
      _applyCc(target, CcType.stun, 0.8);
    }
    if (attacker.hasGuinsoo) {
      attacker.guinsooStacks +=
          attacker.guinsooCount + attacker.radiantGuinsooCount;
    }
    if (attacker.hasShadowAttackBurn && attacker.alive && attacker.hp > 1.0) {
      attacker.hp = max(1.0, attacker.hp - attacker.maxHp * 0.015);
    }
    if (attacker.hasShimmerGold &&
        attacker.attackCount % 6 == 0 &&
        attacker.shimmerGoldEarned < 4) {
      attacker.shimmerGoldEarned++;
      combatBonusGold[attacker.team] = (combatBonusGold[attacker.team] ?? 0) + 1;
      floatingTexts.add(FloatingText(
        text: '+1g',
        row: attacker.visualRow - 0.15,
        col: attacker.visualCol,
        color: const Color(0xFFFACC15),
      ));
    }
    if (attacker.hasTitans && attacker.titanStacks < 25) {
      attacker.titanStacks++;
      final titanMult = (attacker.titansCount - attacker.radiantTitansCount) +
          attacker.radiantTitansCount * 1.5;
      final stackGain = 2.0 * titanMult;
      attacker.ad += stackGain;
      attacker.ap += stackGain;
      attacker.modelScale = max(attacker.modelScale, 1.0 + attacker.titanStacks * 0.011);
      if (attacker.titanStacks == 25) {
        final capRes = 25.0 * titanMult;
        attacker.armor += capRes;
        attacker.mr += capRes;
        attacker.modelScale = max(attacker.modelScale, 1.28);
        effects.add(VisualEffect(
          type: VfxType.ring,
          row: attacker.visualRow,
          col: attacker.visualCol,
          radiusHex: 1.15,
          color: const Color(0xFFFACC15),
          secondaryColor: const Color(0xFFFFFFFF),
          duration: 0.48,
        ));
        floatingTexts.add(FloatingText(
          text: 'MAX KHỔNG LỒ!',
          row: attacker.visualRow - 0.15,
          col: attacker.visualCol,
          color: const Color(0xFFFDE047),
          isBig: true,
        ));
      }
    }

    final profile = attacker.combatProfile;
    final elem = profile.element;
    final style = profile.attackStyle;
    final dr = target.visualRow - attacker.visualRow;
    final dc = target.visualCol - attacker.visualCol;
    final ang = atan2(dr, dc);
    final normLen = max(0.001, sqrt(dr * dr + dc * dc));
    final dirR = dr / normLen;
    final dirC = dc / normLen;

    if (attacker.range > 1) {
      // Ranged crisp recoil & muzzle flash
      if (style == AttackStyle.gunBullet || style == AttackStyle.bowArrow) {
        attacker.lungeOffsetX = -dirC * 4.5;
        attacker.lungeOffsetY = -dirR * 4.0;
      }
      if (style == AttackStyle.gunBullet || style == AttackStyle.dragonBreath) {
        effects.add(VisualEffect(
          type: VfxType.muzzleFlash,
          row: attacker.visualRow + dirR * 0.25,
          col: attacker.visualCol + dirC * 0.25,
          radiusHex: 0.36,
          color: elem.primary,
          secondaryColor: elem.core,
          angle: ang,
          duration: 0.14,
        ));
      }

      final arcH = switch (profile.projectileStyle) {
        ProjectileStyle.rocket => 26.0,
        ProjectileStyle.fireball => 20.0,
        ProjectileStyle.arrow => 14.0,
        ProjectileStyle.spear => 12.0,
        ProjectileStyle.card => 10.0,
        ProjectileStyle.boomerang => 8.0,
        ProjectileStyle.musicNote => 14.0,
        _ => 4.0,
      };
      projectiles.add(Projectile(
        id: 'p_${_projSerial++}',
        team: attacker.team,
        fromRow: attacker.visualRow,
        fromCol: attacker.visualCol,
        toRow: target.visualRow,
        toCol: target.visualCol,
        color: elem.primary,
        style: profile.projectileStyle,
        element: elem,
        scale: style == AttackStyle.dragonBreath ? 1.2 : 1.0,
        arcHeight: arcH,
        speed: style == AttackStyle.gunBullet
            ? 7.8
            : style == AttackStyle.bowArrow
                ? 6.8
                : 6.0,
        onImpact: () {
          _applyAttackOnHit(attacker, target, spawnImpactVfx: true);
        },
      ));
    } else {
      // Melee: distinct lunge distance & strike VFX per AttackStyle
      switch (style) {
        case AttackStyle.swordSlash:
          attacker.lungeOffsetX = dirC * 12.0;
          attacker.lungeOffsetY = dirR * 10.5;
          effects.add(VisualEffect(
            type: VfxType.swordArc,
            row: target.visualRow,
            col: target.visualCol,
            radiusHex: 0.72,
            color: elem.primary,
            secondaryColor: elem.core,
            angle: ang + attacker.attackSide * 0.35,
            duration: 0.26,
          ));
          _spawnElementalParticles(target.visualRow, target.visualCol, elem, count: 4, speed: 2.1);
        case AttackStyle.heavySlam:
          attacker.lungeOffsetX = dirC * 10.0;
          attacker.lungeOffsetY = dirR * 9.0;
          effects.add(VisualEffect(
            type: VfxType.heavyCrack,
            row: target.visualRow,
            col: target.visualCol,
            radiusHex: 0.78,
            color: elem.primary,
            secondaryColor: elem.secondary,
            angle: ang,
            duration: 0.34,
          ));
          _spawnBurstParticles(target.visualRow, target.visualCol, count: 6, color: elem.primary, coreColor: elem.core, shape: ParticleShape.shard, speed: 2.6, size: 5.5);
        case AttackStyle.twinDagger:
          attacker.lungeOffsetX = dirC * 14.0;
          attacker.lungeOffsetY = dirR * 12.0;
          effects.add(VisualEffect(
            type: VfxType.daggerCross,
            row: target.visualRow,
            col: target.visualCol,
            radiusHex: 0.65,
            color: elem.primary,
            secondaryColor: elem.core,
            angle: ang + attacker.attackSide * 0.6,
            duration: 0.22,
          ));
          _spawnElementalParticles(target.visualRow, target.visualCol, elem, count: 4, speed: 2.6);
        case AttackStyle.spearThrust:
          attacker.lungeOffsetX = dirC * 16.0;
          attacker.lungeOffsetY = dirR * 14.0;
          effects.add(VisualEffect(
            type: VfxType.spearPierce,
            row: target.visualRow,
            col: target.visualCol,
            fromRow: attacker.visualRow,
            fromCol: attacker.visualCol,
            toRow: target.visualRow + dirR * 0.32,
            toCol: target.visualCol + dirC * 0.32,
            radiusHex: 0.52,
            color: elem.primary,
            secondaryColor: elem.core,
            angle: ang,
            duration: 0.22,
          ));
          _spawnElementalParticles(target.visualRow, target.visualCol, elem, count: 4, speed: 2.4);
        case AttackStyle.brawlerPunch:
          attacker.lungeOffsetX = dirC * 13.0 + (-dirR) * attacker.attackSide * 3.5;
          attacker.lungeOffsetY = dirR * 11.5 + dirC * attacker.attackSide * 3.5;
          effects.add(VisualEffect(
            type: VfxType.punchShock,
            row: target.visualRow,
            col: target.visualCol,
            radiusHex: 0.58,
            color: elem.primary,
            secondaryColor: elem.core,
            angle: ang,
            duration: 0.24,
          ));
          _spawnElementalParticles(target.visualRow, target.visualCol, elem, count: 5, speed: 2.5);
        case AttackStyle.beastClaw:
          attacker.lungeOffsetX = dirC * 14.0;
          attacker.lungeOffsetY = dirR * 12.5;
          effects.add(VisualEffect(
            type: VfxType.clawRake,
            row: target.visualRow,
            col: target.visualCol,
            radiusHex: 0.68,
            color: elem.primary,
            secondaryColor: elem.core,
            angle: ang,
            duration: 0.25,
          ));
          _spawnElementalParticles(target.visualRow, target.visualCol, elem, count: 5, speed: 2.3);
        default:
          attacker.lungeOffsetX = dirC * 11.0;
          attacker.lungeOffsetY = dirR * 10.0;
          effects.add(VisualEffect(
            type: VfxType.burst,
            row: target.visualRow,
            col: target.visualCol,
            radiusHex: 0.48,
            color: elem.primary,
            duration: 0.24,
          ));
      }
      _applyAttackOnHit(attacker, target, spawnImpactVfx: false);
    }
  }

  void _castAbility(CombatUnit caster, CombatUnit primaryTarget, {double powerScale = 1.0}) {
    caster.castFlash = 1.0;
    caster.castAnim = 1.0;
    caster.attackTargetRow = primaryTarget.visualRow;
    caster.attackTargetCol = primaryTarget.visualCol;
    caster.animState = UnitAnimState.cast;
    caster.castCount++;

    // In-combat stacking traits triggered on ability cast
    final castMechs = _teamMechanics[caster.team] ?? const {};
    final heartTier = castMechs['stack_heart_ap'] ?? 0;
    if (heartTier > 0 &&
        TraitMechanics.unitHasMechanic(caster, 'stack_heart_ap', _mechTraitIds)) {
      final apGain = 3.0 + heartTier * 2.0;
      for (final ally in units) {
        if (ally.alive && ally.team == caster.team) {
          ally.ap += apGain;
        }
      }
    }
    final domTier = castMechs['stack_dominator'] ?? 0;
    if (domTier > 0 &&
        TraitMechanics.unitHasMechanic(caster, 'stack_dominator', _mechTraitIds)) {
      caster.ap += caster.maxMana * (0.20 + domTier * 0.08);
    }

    final elem = caster.combatProfile.element;
    final motion = caster.combatProfile.castMotion;
    _spawnElementalParticles(caster.visualRow, caster.visualCol, elem, count: 7, speed: 1.8);

    // Trigger body-motion ground/body telegraph VFX (no ability-name floating text!)
    switch (motion) {
      case CastMotion.channelSky:
      case CastMotion.channelBeam:
        caster.castChannelTimer = 0.34;
        effects.add(VisualEffect(
          type: VfxType.runeCircle,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: 0.92,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.46,
        ));
      case CastMotion.channelVolley:
        caster.castChannelTimer = 0.32;
      case CastMotion.fortifyRoar:
        effects.add(VisualEffect(
          type: VfxType.hexShield,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: 0.90,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.42,
        ));
      case CastMotion.sanctuaryPulse:
        effects.add(VisualEffect(
          type: VfxType.musicPulse,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: 1.45,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.48,
        ));
      case CastMotion.spin:
      case CastMotion.leapSlam:
      case CastMotion.blinkBackstab:
      case CastMotion.dashThrough:
        break;
    }

    // Ionic Spark enemy punish!
    for (final e in units.where((x) =>
        x.alive &&
        x.team != caster.team &&
        x.hasIonicSpark &&
        HexGrid.hexDistance(x.row, x.col, caster.row, caster.col) <=
            (x.radiantIonicSparkCount > 0 ? 3 : 2))) {
      final sparkMult = e.radiantIonicSparkCount > 0 ? 2.0 : 1.4;
      _applyDamage(e, caster, caster.maxMana * sparkMult, isMagic: true, canCrit: false);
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

    // Spirit first-cast team AS buff (must actually be a Spirit unit!)
    if ((_teamMechanics[caster.team]?['spirit'] ?? 0) > 0 &&
        TraitMechanics.unitHasMechanic(caster, 'spirit', _mechTraitIds) &&
        !caster.spiritBuffSent) {
      caster.spiritBuffSent = true;
      for (final a in units.where((x) => x.alive && x.team == caster.team)) {
        a.asBuffAmount = max(a.asBuffAmount, 0.22);
        a.asBuffTimer = max(a.asBuffTimer, 5.0);
      }
    }

    // Star Guardian (S3/S8/S15): share mana to other alive Star Guardians on cast
    final sgTier = _teamMechanics[caster.team]?['star_guardian'] ?? 0;
    if (sgTier > 0 && TraitMechanics.unitHasMechanic(caster, 'star_guardian', _mechTraitIds)) {
      for (final a in units.where((x) =>
          x.alive &&
          x.team == caster.team &&
          x.uid != caster.uid &&
          TraitMechanics.unitHasMechanic(x, 'star_guardian', _mechTraitIds))) {
        a.mana = min(a.maxMana, a.mana + 8.0 * sgTier);
      }
    }

    // Protector (S3/S6/S15): gain % maxHp shield on cast
    final protTier = _teamMechanics[caster.team]?['protector'] ?? 0;
    if (protTier > 0 && TraitMechanics.unitHasMechanic(caster, 'protector', _mechTraitIds)) {
      caster.shield += caster.maxHp * (0.18 + 0.08 * protTier) * caster.healingShieldMult;
    }

    // Coven (S5/S18): allies casting grant mana to the Coven Leader
    if ((_teamMechanics[caster.team]?['coven'] ?? 0) > 0) {
      for (final l in units.where((x) => x.alive && x.team == caster.team && x.covenLeader && x.uid != caster.uid)) {
        l.mana = min(l.maxMana, l.mana + 12.0);
      }
    }

    // Starcaller (S7 Soraka): first cast in PvP heals tactician!
    if (!isPvECombat &&
        (_teamMechanics[caster.team]?['starcaller'] ?? 0) > 0 &&
        TraitMechanics.unitHasMechanic(caster, 'starcaller', _mechTraitIds) &&
        !(_teamStarcallerUsed[caster.team] ?? false)) {
      _teamStarcallerUsed[caster.team] = true;
      final healAmt = caster.starLevel >= 3 ? 12 : (caster.starLevel == 2 ? 3 : 2);
      if (caster.team == 0) {
        starcallerHealTeam0 += healAmt;
      } else {
        starcallerHealTeam1 += healAmt;
      }
      floatingTexts.add(FloatingText(
        text: 'TINH NỮ +$healAmt HP',
        row: caster.visualRow - 0.18,
        col: caster.visualCol,
        color: const Color(0xFF4ADE80),
        isBig: true,
      ));
    }

    // Shapeshifter transform on first cast (+40%/+80% maxHp & heal!)
    final shapeTier = _teamMechanics[caster.team]?['shapeshifter_transform'] ?? 0;
    if (shapeTier > 0 &&
        !caster.shapeshifterTransformed &&
        TraitMechanics.unitHasMechanic(
            caster, 'shapeshifter_transform', _mechTraitIds)) {
      caster.shapeshifterTransformed = true;
      final gainPct = shapeTier >= 2 ? 0.80 : 0.40;
      final gainHp = caster.maxHp * gainPct;
      caster.maxHp += gainHp;
      caster.hp += gainHp;
      caster.displayHp = caster.hp;
      caster.modelScale = max(caster.modelScale, 1.24);
      effects.add(VisualEffect(
        type: VfxType.skyPillar,
        row: caster.visualRow,
        col: caster.visualCol,
        radiusHex: 0.9,
        color: const Color(0xFF4ADE80),
        secondaryColor: const Color(0xFFFFFFFF),
        duration: 0.52,
      ));
      floatingTexts.add(FloatingText(
        text: 'BIẾN HÌNH +${(gainPct * 100).round()}% HP',
        row: caster.visualRow - 0.15,
        col: caster.visualCol,
        color: const Color(0xFF4ADE80),
        isBig: true,
      ));
    }

    // Dramatic sky pillar on cast for high-tier / 3-4 star units
    if ((caster.cost >= 4 || caster.starLevel >= 3) && !caster.isMageDoubleCast) {
      effects.add(VisualEffect(
        type: VfxType.skyPillar,
        row: caster.visualRow,
        col: caster.visualCol,
        radiusHex: caster.starLevel >= 4 ? 1.15 : 0.82,
        color: caster.starLevel >= 4 ? const Color(0xFF38BDF8) : elem.primary,
        secondaryColor: const Color(0xFFFFFFFF),
        duration: 0.42,
      ));
    }

    final rawResolvedTarget = AbilityEffectPipeline.resolvePrimaryTarget(
      caster: caster,
      fallback: primaryTarget,
      units: units,
      targeting: caster.ability.targeting,
    );
    final resolvedTarget =
        rawResolvedTarget.team != caster.team ? rawResolvedTarget : primaryTarget;

    final isMagic = caster.ability.isMagic;
    final isTrue = caster.ability.isTrueDamage;
    final starScale = starSkillMult(caster.starLevel, caster.cost, isMagic: isMagic);
    final ccScale = starCcMult(caster.starLevel, caster.cost);
    final baseScaledPower = caster.ability.effectivePowerForStar(
      caster.starLevel,
      starScale,
      cost: caster.cost,
    );
    final double power;
    if (isMagic) {
      power = baseScaledPower * (caster.ap / 100.0) * powerScale;
    } else {
      final adRatio = (caster.ad / max(30.0, caster.baseAd)).clamp(0.5, 4.0);
      final apBonus = 1.0 + max(0.0, caster.ap - 100.0) * 0.002;
      power = baseScaledPower * adRatio * apBonus * powerScale;
    }

    void applyAbDebuffs(CombatUnit t) {
      if (caster.ability.ccType != CcType.none) {
        _applyCc(
          t,
          caster.ability.ccType,
          (caster.ability.ccDuration > 0 ? caster.ability.ccDuration : 1.5) * ccScale,
        );
      }
      if (caster.ability.sunder) t.sunderTimer = 4.0;
      if (caster.ability.shred) t.shredTimer = 4.0;
      if (caster.ability.wound || caster.hasBurn) {
        t.woundTimer = 4.0;
        if (caster.hasBurn) t.burnTimer = 4.0;
      }
      // Demolitionist (S3): spell stuns target
      if ((_teamMechanics[caster.team]?['demolitionist'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(caster, 'demolitionist', _mechTraitIds)) {
        _applyCc(t, CcType.stun, 1.2);
      }
      // Dazzler (S4/S10): spell reduces target AD briefly
      if ((_teamMechanics[caster.team]?['dazzler'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(caster, 'dazzler', _mechTraitIds)) {
        t.dazzledTimer = 4.0;
      }
      // Inferno (S2/S18): scorch hex & burn target
      if ((_teamMechanics[caster.team]?['inferno'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(caster, 'inferno', _mechTraitIds)) {
        t.burnTimer = max(t.burnTimer, 4.0);
        effects.add(VisualEffect(
          type: VfxType.groundScorch,
          row: t.visualRow,
          col: t.visualCol,
          radiusHex: 0.95,
          color: const Color(0xFFEA580C),
          secondaryColor: const Color(0xFFFDE047),
          duration: 0.65,
        ));
      }
    }

    bool handledCustom = false;
    if (caster.combatProfile.signature == SignatureSkill.none &&
        caster.ability.customHandlerKey != null) {
      handledCustom = AbilityEffectPipeline.executeCustomHandler(
        caster: caster,
        primaryTarget: resolvedTarget,
        power: power,
        isMagic: isMagic,
        isTrue: isTrue,
        units: units,
        displaceUnit: _displaceUnit,
        applyDamage: (atk, tgt, dmg,
                {required bool isMagic, bool canCrit = false, bool isTrue = false}) =>
            _applyDamage(atk, tgt, dmg,
                isMagic: isMagic, canCrit: canCrit, isTrue: isTrue),
        healUnit: _healUnit,
        applyCc: _applyCc,
        applyAbDebuffs: applyAbDebuffs,
        spawnClone: _spawnClone,
        spawnSummon: _spawnSummonNear,
        recordPermanentStack: _recordPermanentStack,
        effects: effects,
        floatingTexts: floatingTexts,
        rng: _rng,
      );
    }

    if (!handledCustom) {
      final handledSignature = _castSignatureAbility(
        caster,
        resolvedTarget,
        power: power,
        starScale: starScale,
        isMagic: isMagic,
        isTrue: isTrue,
        applyAbDebuffs: applyAbDebuffs,
      );

      if (!handledSignature) {
        _castFallbackAbility(
          caster,
          resolvedTarget,
          power: power,
          starScale: starScale,
          isMagic: isMagic,
          isTrue: isTrue,
          applyAbDebuffs: applyAbDebuffs,
        );
      }
    }

    // Compute secondary effect types already executed by the primary handler to prevent double-triggering.
    final skipEffectTypes = <AbilityEffectType>{};
    final sig = caster.combatProfile.signature;
    final customKey = caster.ability.customHandlerKey;
    if ((handledCustom && (customKey == 'veigar_perm_ap' || customKey == 'chogath_feast_hp')) ||
        (!handledCustom && sig == SignatureSkill.veigarDarkStar)) {
      skipEffectTypes.add(AbilityEffectType.permanentStack);
    }
    if ((handledCustom && (customKey == 'leesin_kick' || customKey == 'ksante_knockout')) ||
        (!handledCustom && sig == SignatureSkill.leeSinKick)) {
      skipEffectTypes.add(AbilityEffectType.push);
      skipEffectTypes.add(AbilityEffectType.throwUnit);
    }
    if ((handledCustom && (customKey == 'blitzcrank_hook' || customKey == 'thresh_lantern_pull')) ||
        (!handledCustom && sig == SignatureSkill.hookPull)) {
      skipEffectTypes.add(AbilityEffectType.pull);
    }
    if ((handledCustom && customKey == 'zed_clone') ||
        (!handledCustom && sig == SignatureSkill.zedShadow && caster.championId.contains('zed'))) {
      skipEffectTypes.add(AbilityEffectType.clone);
    }
    if (handledCustom && customKey == 'kassadin_mana_steal') {
      skipEffectTypes.add(AbilityEffectType.manaDrain);
    }
    if (handledCustom && (customKey == 'elise_spider_form' || customKey == 'nidalee_cougar_form')) {
      skipEffectTypes.add(AbilityEffectType.transform);
    }

    // Execute composable secondary ability effects (pull, push, manaDrain/Grant, heal, stacks, clone, transform, etc.)
    AbilityEffectPipeline.executeSecondaryEffects(
      caster: caster,
      primaryTarget: resolvedTarget,
      power: power,
      units: units,
      displaceUnit: _displaceUnit,
      applyDamage: (atk, tgt, dmg,
              {required bool isMagic, bool canCrit = false, bool isTrue = false}) =>
          _applyDamage(atk, tgt, dmg,
              isMagic: isMagic, canCrit: canCrit, isTrue: isTrue),
      healUnit: _healUnit,
      applyCc: _applyCc,
      spawnClone: _spawnClone,
      spawnSummon: _spawnSummonNear,
      recordPermanentStack: _recordPermanentStack,
      effects: effects,
      skipEffectTypes: skipEffectTypes,
    );

    // v7.0 On-cast trait mechanics (Encore, Incantor, Porcelain, Visionary, High Roller, Altruist, etc.)
    if (!caster.isMageDoubleCast) {
      TraitMechanics.applyOnCast(
        caster: caster,
        primaryTarget: resolvedTarget,
        units: units,
        teamMechs: _teamMechanics[caster.team] ?? const {},
        mechTraitIds: _mechTraitIds,
        applyDamage: (atk, tgt, dmg,
                {required bool isMagic, bool canCrit = false, bool isTrue = false}) =>
            _applyDamage(atk, tgt, dmg,
                isMagic: isMagic, canCrit: canCrit, isTrue: isTrue),
        healUnit: _healUnit,
        applyCc: _applyCc,
        activePortalId: activePortalId,
      );
    }

    // Mage double cast (scaled cleanly by Mage tier!)
    final mageTier = _teamMechanics[caster.team]?['mage'] ?? 0;
    if (mageTier > 0 &&
        !caster.isMageDoubleCast &&
        TraitMechanics.unitHasMechanic(caster, 'mage', _mechTraitIds)) {
      caster.isMageDoubleCast = true;
      final dblScale = mageTier >= 3 ? 1.15 : (mageTier == 2 ? 0.95 : 0.75);
      _castAbility(caster, primaryTarget, powerScale: dblScale);
      caster.isMageDoubleCast = false;
    }

    // Multicaster (S9): bonus cast at reduced effectiveness
    final mcTier = _teamMechanics[caster.team]?['multicaster'] ?? 0;
    if (mcTier > 0 &&
        !caster.isMageDoubleCast &&
        TraitMechanics.unitHasMechanic(caster, 'multicaster', _mechTraitIds)) {
      caster.isMageDoubleCast = true;
      final mcScale = mcTier >= 2 ? 0.55 : 0.40;
      _castAbility(caster, primaryTarget, powerScale: mcScale);
      caster.isMageDoubleCast = false;
    }

    // Replicator (S17): bonus cast at reduced effectiveness
    final repTier = _teamMechanics[caster.team]?['replicator'] ?? 0;
    if (repTier > 0 &&
        !caster.isMageDoubleCast &&
        TraitMechanics.unitHasMechanic(caster, 'replicator', _mechTraitIds)) {
      caster.isMageDoubleCast = true;
      final repScale = repTier >= 2 ? 0.50 : 0.30;
      _castAbility(caster, primaryTarget, powerScale: repScale);
      caster.isMageDoubleCast = false;
    }
  }

  bool _castSignatureAbility(
    CombatUnit caster,
    CombatUnit primaryTarget, {
    required double power,
    required double starScale,
    required bool isMagic,
    required bool isTrue,
    required void Function(CombatUnit) applyAbDebuffs,
  }) {
    final sig = caster.combatProfile.signature;
    final elem = caster.combatProfile.element;
    if (sig == SignatureSkill.none) return false;

    final is3Star = caster.starLevel >= 3;
    final isHigh3 = is3Star && caster.cost >= 4;
    final is5g3 = is3Star && caster.cost >= 5;
    final radBonus = starRadiusBonus(caster.starLevel, caster.cost);
    final tgtBonus = starTargetBonus(caster.starLevel, caster.cost);
    final ccScale = starCcMult(caster.starLevel, caster.cost);
    final shieldMult = starShieldMult(caster.starLevel, caster.cost);

    bool isAtEdge(CombatUnit u) =>
        u.row <= 0 ||
        u.row >= HexGrid.rows - 1 ||
        u.col <= 0 ||
        u.col >= HexGrid.cols - 1;

    switch (sig) {
      case SignatureSkill.ahriBoomerang:
        final farEnemies = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)));
        final endTarget = farEnemies.isNotEmpty ? farEnemies.first : primaryTarget;
        final fromR = caster.visualRow;
        final fromC = caster.visualCol;
        final toR = endTarget.visualRow;
        final toC = endTarget.visualCol;
        final corridorWidth = isHigh3 ? 1.65 : 0.95;
        projectiles.add(Projectile(
          id: 'p_${_projSerial++}',
          team: caster.team,
          fromRow: fromR,
          fromCol: fromC,
          toRow: toR,
          toCol: toC,
          color: const Color(0xFF38BDF8),
          isSpell: true,
          style: ProjectileStyle.boomerang,
          element: elem,
          scale: isHigh3 ? 2.0 : 1.45,
          speed: 3.8,
          onImpact: () {
            for (final e in units.where((x) => x.alive && x.team != caster.team)) {
              if (_distPointToSegment(e.visualRow, e.visualCol, fromR, fromC, toR, toC) <=
                  corridorWidth) {
                _applyDamage(caster, e, power * 0.65,
                    isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
                applyAbDebuffs(e);
              }
            }
            if (isHigh3) {
              // 3★ Spirit Bomb AoE explosion at apex
              addShake(0.14);
              for (final e in units.where((x) =>
                  x.alive &&
                  x.team != caster.team &&
                  HexGrid.hexDistance(toR.round(), toC.round(), x.row, x.col) <= 2)) {
                _applyDamage(caster, e, power,
                    isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
                applyAbDebuffs(e);
              }
              effects.add(VisualEffect(
                type: VfxType.ring,
                row: toR,
                col: toC,
                radiusHex: 2.4,
                color: const Color(0xFFF472B6),
                secondaryColor: const Color(0xFFFFFFFF),
                duration: 0.45,
              ));
            }
            effects.add(VisualEffect(
              type: VfxType.musicPulse,
              row: toR,
              col: toC,
              radiusHex: isHigh3 ? 1.8 : 0.9,
              color: const Color(0xFF38BDF8),
              secondaryColor: elem.primary,
              duration: 0.3,
            ));
            // Returning spirit orb back to Ahri!
            projectiles.add(Projectile(
              id: 'p_${_projSerial++}',
              team: caster.team,
              fromRow: toR,
              fromCol: toC,
              toRow: caster.visualRow,
              toCol: caster.visualCol,
              color: const Color(0xFFF472B6),
              isSpell: true,
              style: ProjectileStyle.boomerang,
              element: VfxElement.music,
              scale: isHigh3 ? 2.0 : 1.45,
              returning: true,
              speed: 4.0,
              onImpact: () {
                for (final e in units.where((x) => x.alive && x.team != caster.team)) {
                  if (_distPointToSegment(e.visualRow, e.visualCol, toR, toC,
                          caster.visualRow, caster.visualCol) <=
                      corridorWidth) {
                    _applyDamage(caster, e, power * 0.60,
                        isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: true);
                  }
                }
              },
            ));
          },
        ));
        return true;

      case SignatureSkill.hookPull:
        final enemies = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)));
        final pullCount = (is3Star && caster.cost >= 3)
            ? 1 + (caster.cost >= 4 ? 2 : 1)
            : 1;
        final hookedList = enemies.isNotEmpty
            ? enemies.take(pullCount).toList()
            : [primaryTarget];
        for (final hooked in hookedList) {
          effects.add(VisualEffect(
            type: VfxType.hookChain,
            row: hooked.visualRow,
            col: hooked.visualCol,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: hooked.visualRow,
            toCol: hooked.visualCol,
            radiusHex: 0.55,
            color: elem.primary,
            secondaryColor: elem.core,
            duration: 0.42,
          ));
          _schedule(0.18, () {
            if (!hooked.alive) return;
            final pullDest =
                _findNearestEmptyAdjacent(caster.row, caster.col, exclude: hooked);
            if (hooked.ccImmuneTimer <= 0 &&
                pullDest != null &&
                HexGrid.hexDistance(caster.row, caster.col, hooked.row, hooked.col) > 1) {
              hooked.dashFromRow = hooked.visualRow;
              hooked.dashFromCol = hooked.visualCol;
              hooked.afterimageTimer = 0.7;
              hooked.row = pullDest.row;
              hooked.col = pullDest.col;
            }
            _applyDamage(caster, hooked, power,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            _applyCc(
                hooked, CcType.stun, max(1.5, caster.ability.ccDuration) * ccScale);
            applyAbDebuffs(hooked);
            if (is3Star && caster.cost >= 3) {
              // AoE shockwave stun on landing
              for (final nearby in units.where((x) =>
                  x.alive &&
                  x.team != caster.team &&
                  x.uid != hooked.uid &&
                  HexGrid.hexDistance(hooked.row, hooked.col, x.row, x.col) <= 1)) {
                _applyDamage(caster, nearby, power * 0.55,
                    isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
                _applyCc(nearby, CcType.stun, 1.5 * ccScale);
              }
            }
            effects.add(VisualEffect(
              type: VfxType.punchShock,
              row: hooked.row.toDouble(),
              col: hooked.col.toDouble(),
              radiusHex: is3Star ? 1.2 : 0.8,
              color: elem.primary,
              secondaryColor: elem.core,
              duration: 0.30,
            ));
          });
        }
        return true;

      case SignatureSkill.leeSinKick:
        final targetImmune = primaryTarget.ccImmuneTimer > 0;
        final dr = primaryTarget.row - caster.row;
        final dc = primaryTarget.col - caster.col;
        final ang = atan2(dr.toDouble(), dc.toDouble());
        caster.lungeOffsetX = dc.sign * 14.0;
        caster.lungeOffsetY = dr.sign * 12.0;

        if (caster.cost >= 5 && is3Star) {
          // Authentic TFT Set 4 Lee Sin 3★ God-Fist Kick Off The Board!
          final kickTarget = primaryTarget;
          final oldR = kickTarget.visualRow;
          final oldC = kickTarget.visualCol;
          final outR = (oldR + (dr == 0 ? (caster.team == 0 ? -1 : 1) : dr.sign) * 3.5)
              .clamp(-1.0, HexGrid.rows.toDouble());
          final outC = (oldC + dc.sign * 3.5).clamp(-1.0, HexGrid.cols.toDouble());
          addShake(0.18);
          triggerFlash(const Color(0xFFFDE047), 0.18);
          effects.add(VisualEffect(
            type: VfxType.punchShock,
            row: oldR,
            col: oldC,
            radiusHex: 2.4,
            color: const Color(0xFFFDE047),
            secondaryColor: const Color(0xFFFFFFFF),
            angle: ang,
            duration: 0.48,
          ));
          if (targetImmune) {
            floatingTexts.add(FloatingText(
              text: 'MIỄN KHỐNG CHẾ',
              row: oldR - 0.35,
              col: oldC,
              color: const Color(0xFF93C5FD),
              isBig: true,
              duration: 0.95,
            ));
            _applyDamage(caster, kickTarget, power * 2.5,
                isMagic: false, canCrit: true, isTrue: true);
            applyAbDebuffs(kickTarget);
          } else {
            effects.add(VisualEffect(
              type: VfxType.dashTrail,
              row: oldR,
              col: oldC,
              fromRow: oldR,
              fromCol: oldC,
              toRow: outR,
              toCol: outC,
              radiusHex: 0.95,
              color: const Color(0xFFFDE047),
              duration: 0.46,
            ));
            floatingTexts.add(FloatingText(
              text: 'ĐÁ VĂNG KHỎI SÀN!',
              row: oldR - 0.35,
              col: oldC,
              color: const Color(0xFFFDE047),
              isBig: true,
              duration: 1.15,
            ));
            _spawnBurstParticles(
              oldR,
              oldC,
              count: 18,
              color: const Color(0xFFFDE047),
              coreColor: const Color(0xFFFFFFFF),
              shape: ParticleShape.star,
              speed: 4.0,
              size: 8.5,
            );
            final kickDmg = max(power, kickTarget.maxHp + kickTarget.shield + 9999.0);
            _applyDamage(caster, kickTarget, kickDmg,
                isMagic: false, canCrit: false, isTrue: true);
          }

          // Massive 2-hex shockwave around primary target
          final splashEnemies = units
              .where((x) =>
                  x.alive &&
                  x.team != caster.team &&
                  x.uid != kickTarget.uid &&
                  HexGrid.hexDistance(oldR.round(), oldC.round(), x.row, x.col) <= 2)
              .toList();
          final shockStun = max(4.5, caster.ability.ccDuration * ccScale);
          for (final e in splashEnemies) {
            final eImmune = e.ccImmuneTimer > 0;
            final edgeKick = isAtEdge(e) && !eImmune;
            final eDr = e.row - caster.row;
            final eDc = e.col - caster.col;
            final ePush = _findNearestEmptyAdjacent(
              (e.row + eDr.sign).clamp(0, HexGrid.rows - 1),
              (e.col + eDc.sign).clamp(0, HexGrid.cols - 1),
              exclude: e,
              preferAwayFromRow: caster.row,
              preferAwayFromCol: caster.col,
            );
            if (ePush != null && !edgeKick && !eImmune) {
              e.dashFromRow = e.visualRow;
              e.dashFromCol = e.visualCol;
              e.afterimageTimer = 0.7;
              e.row = ePush.row;
              e.col = ePush.col;
            }
            if (edgeKick) {
              floatingTexts.add(FloatingText(
                text: 'ĐÁ VĂNG!',
                row: e.visualRow - 0.25,
                col: e.visualCol,
                color: const Color(0xFFFDE047),
                isBig: true,
              ));
              _applyDamage(caster, e, max(power, e.maxHp + e.shield + 9999.0),
                  isMagic: false, canCrit: false, isTrue: true);
            } else {
              _applyDamage(caster, e, power * 0.75,
                  isMagic: isMagic, canCrit: true, isTrue: isTrue);
              _applyCc(e, CcType.stun, shockStun);
              applyAbDebuffs(e);
            }
          }
          return true;
        }

        // Standard / 1★-2★ 5g Lee Sin & lower-cost Lee Sin variants
        final kickOffEdge = caster.cost >= 5 && isAtEdge(primaryTarget);
        effects.add(VisualEffect(
          type: VfxType.punchShock,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: is3Star ? 1.45 : 0.95,
          color: const Color(0xFFFDE047),
          secondaryColor: elem.primary,
          angle: ang,
          duration: 0.34,
        ));
        final oldR = primaryTarget.visualRow;
        final oldC = primaryTarget.visualCol;
        if (targetImmune) {
          if (kickOffEdge) {
            floatingTexts.add(FloatingText(
              text: 'MIỄN KHỐNG CHẾ',
              row: oldR - 0.30,
              col: oldC,
              color: const Color(0xFF93C5FD),
            ));
          }
          _applyDamage(caster, primaryTarget, power,
              isMagic: isMagic, canCrit: true, isTrue: isTrue);
          applyAbDebuffs(primaryTarget);
          return true;
        }
        if (kickOffEdge) {
          addShake(0.14);
          floatingTexts.add(FloatingText(
            text: 'ĐÁ VĂNG!',
            row: oldR - 0.30,
            col: oldC,
            color: const Color(0xFFFDE047),
            isBig: true,
          ));
          _applyDamage(caster, primaryTarget,
              max(power, primaryTarget.maxHp + primaryTarget.shield + 9999.0),
              isMagic: false, canCrit: false, isTrue: true);
          return true;
        }

        final pushSteps = caster.cost >= 5 ? 2 : 1;
        final pushDest = _findNearestEmptyAdjacent(
          (primaryTarget.row + dr.sign * pushSteps).clamp(0, HexGrid.rows - 1),
          (primaryTarget.col + dc.sign * pushSteps).clamp(0, HexGrid.cols - 1),
          exclude: primaryTarget,
          preferAwayFromRow: caster.row,
          preferAwayFromCol: caster.col,
        );
        if (pushDest != null) {
          primaryTarget.dashFromRow = oldR;
          primaryTarget.dashFromCol = oldC;
          primaryTarget.afterimageTimer = 0.85;
          primaryTarget.row = pushDest.row;
          primaryTarget.col = pushDest.col;
          effects.add(VisualEffect(
            type: VfxType.dashTrail,
            row: oldR,
            col: oldC,
            fromRow: oldR,
            fromCol: oldC,
            toRow: pushDest.row.toDouble(),
            toCol: pushDest.col.toDouble(),
            radiusHex: 0.65,
            color: const Color(0xFFFDE047),
            duration: 0.36,
          ));
        }
        _applyDamage(caster, primaryTarget, power,
            isMagic: isMagic, canCrit: true, isTrue: isTrue);
        _applyCc(primaryTarget, CcType.stun,
            max(1.6, caster.ability.ccDuration) * ccScale);
        applyAbDebuffs(primaryTarget);

        // Collision splash around landing hex
        final landR = primaryTarget.row;
        final landC = primaryTarget.col;
        final splashRad = is3Star ? max(1, caster.ability.radius) + radBonus : 1;
        final splashMult = caster.cost >= 5 ? 0.50 : (is3Star ? 0.85 : 0.55);
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            x.uid != primaryTarget.uid &&
            HexGrid.hexDistance(landR, landC, x.row, x.col) <= splashRad)) {
          _applyDamage(caster, e, power * splashMult,
              isMagic: isMagic, canCrit: true, isTrue: isTrue);
          _applyCc(e, CcType.stun, (caster.cost >= 5 ? 1.0 : 1.2) * ccScale);
        }

        // Dash adjacent to kicked target if it survived (authentic S4 Lee Sin)
        if (caster.cost >= 5 && primaryTarget.alive) {
          final follow = _findNearestEmptyAdjacent(
              primaryTarget.row, primaryTarget.col,
              exclude: caster);
          if (follow != null) {
            caster.dashFromRow = caster.visualRow;
            caster.dashFromCol = caster.visualCol;
            caster.afterimageTimer = 0.6;
            caster.row = follow.row;
            caster.col = follow.col;
          }
        }
        return true;

      case SignatureSkill.yasuoTornado:
        final oldR = caster.visualRow;
        final oldC = caster.visualCol;
        final dr = primaryTarget.visualRow - oldR;
        final dc = primaryTarget.visualCol - oldC;
        final len = max(0.01, sqrt(dr * dr + dc * dc));
        final reach = isHigh3 ? 7.5 : 4.5;
        final width = isHigh3 ? 1.85 : 1.05;
        final endR = (oldR + (dr / len) * reach).clamp(0.0, HexGrid.rows - 1.0);
        final endC = (oldC + (dc / len) * reach).clamp(0.0, HexGrid.cols - 1.0);
        final step = HexGrid.nextStepToward(caster.row, caster.col,
            primaryTarget.row, primaryTarget.col, _occupiedSet(exclude: caster));
        if (step != null) {
          caster.dashFromRow = oldR;
          caster.dashFromCol = oldC;
          caster.afterimageTimer = 0.85;
          caster.row = step.row;
          caster.col = step.col;
        }
        if (isHigh3) {
          caster.shield += caster.maxHp * 0.25 * caster.healingShieldMult;
        }
        effects.add(VisualEffect(
          type: VfxType.tornadoWave,
          row: oldR,
          col: oldC,
          fromRow: oldR,
          fromCol: oldC,
          toRow: endR,
          toCol: endC,
          radiusHex: isHigh3 ? 1.55 : 0.95,
          color: elem.primary,
          secondaryColor: elem.core,
          angle: atan2(dr, dc),
          duration: 0.56,
        ));
        addShake(0.11);
        _spawnElementalParticles(oldR, oldC, VfxElement.wind, count: 10, speed: 3.2);
        for (final e in units.where((x) => x.alive && x.team != caster.team)) {
          if (_distPointToSegment(e.visualRow, e.visualCol, oldR, oldC, endR, endC) <=
              width) {
            _applyDamage(caster, e, power,
                isMagic: isMagic, canCrit: true, isTrue: isTrue);
            if (isHigh3 ||
                (caster.ability.ccType != CcType.none &&
                    caster.ability.ccDuration > 0)) {
              final dur = (caster.ability.ccDuration > 0
                      ? caster.ability.ccDuration
                      : 1.5) *
                  ccScale;
              _applyCc(e, CcType.knockup, dur);
            }
            applyAbDebuffs(e);
          }
        }
        return true;

      case SignatureSkill.dariusDunk:
        final t = primaryTarget;
        final execThreshold = isHigh3 ? 0.60 : 0.45;
        final bonusMult = t.hp < t.maxHp * execThreshold ? 1.55 : 1.0;
        final refundRatio = isHigh3 ? 0.80 : 0.45;
        _schedule(0.22, () {
          if (!t.alive) return;
          addShake(0.15);
          triggerFlash(const Color(0xFFEF4444), 0.18);
          effects.add(VisualEffect(
            type: VfxType.executeMark,
            row: t.visualRow,
            col: t.visualCol,
            radiusHex: isHigh3 ? 1.8 : 1.05,
            color: const Color(0xFFEF4444),
            secondaryColor: const Color(0xFFFDE047),
            duration: 0.44,
          ));
          effects.add(VisualEffect(
            type: VfxType.heavyCrack,
            row: t.visualRow,
            col: t.visualCol,
            radiusHex: isHigh3 ? 2.1 : 1.15,
            color: const Color(0xFFDC2626),
            secondaryColor: const Color(0xFF7F1D1D),
            duration: 0.48,
          ));
          _spawnBurstParticles(t.visualRow, t.visualCol,
              count: 14,
              color: const Color(0xFFEF4444),
              coreColor: const Color(0xFFFDE047),
              shape: ParticleShape.shard,
              speed: 3.6,
              size: 7.5);
          final wasAlive = t.alive;
          _applyDamage(caster, t, power * bonusMult,
              isMagic: isMagic, canCrit: true, isTrue: isTrue);
          applyAbDebuffs(t);
          if (isHigh3) {
            for (final e in units.where((x) =>
                x.alive &&
                x.team != caster.team &&
                x.uid != t.uid &&
                HexGrid.hexDistance(t.row, t.col, x.row, x.col) <= 2)) {
              _applyDamage(caster, e, power * 0.65,
                  isMagic: isMagic, canCrit: true, isTrue: isTrue);
              applyAbDebuffs(e);
            }
          }
          if (wasAlive && !t.alive && caster.alive) {
            caster.mana =
                min(caster.maxMana, caster.mana + caster.maxMana * refundRatio);
          }
        });
        return true;

      case SignatureSkill.luxFinalSpark:
        final fromR = caster.visualRow;
        final fromC = caster.visualCol;
        final far = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)));
        final aim = far.isNotEmpty ? far.first : primaryTarget;
        final dr = aim.visualRow - fromR;
        final dc = aim.visualCol - fromC;
        final len = max(0.01, sqrt(dr * dr + dc * dc));
        final endR = (fromR + (dr / len) * 7.5).clamp(0.0, HexGrid.rows - 1.0);
        final endC = (fromC + (dc / len) * 7.5).clamp(0.0, HexGrid.cols - 1.0);
        final beamWidth = isHigh3 ? 1.75 : 0.95;
        effects.add(VisualEffect(
          type: VfxType.sniperLine,
          row: fromR,
          col: fromC,
          fromRow: fromR,
          fromCol: fromC,
          toRow: endR,
          toCol: endC,
          radiusHex: isHigh3 ? 0.65 : 0.35,
          color: elem.core,
          secondaryColor: elem.primary,
          duration: 0.22,
        ));
        _schedule(0.18, () {
          addShake(0.14);
          triggerFlash(elem.primary, 0.20);
          effects.add(VisualEffect(
            type: VfxType.laserBeam,
            row: fromR,
            col: fromC,
            fromRow: fromR,
            fromCol: fromC,
            toRow: endR,
            toCol: endC,
            radiusHex: isHigh3 ? 1.45 : 0.85,
            color: elem.primary,
            secondaryColor: elem.core,
            duration: 0.52,
          ));
          _spawnElementalParticles(fromR, fromC, elem, count: 10, speed: 2.5);
          int kills = 0;
          for (final e in units.where((x) => x.alive && x.team != caster.team)) {
            if (_distPointToSegment(
                    e.visualRow, e.visualCol, fromR, fromC, endR, endC) <=
                beamWidth) {
              final wasAlive = e.alive;
              _applyDamage(caster, e, power,
                  isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
              applyAbDebuffs(e);
              if (wasAlive && !e.alive) kills++;
              _spawnElementalParticles(e.visualRow, e.visualCol, elem,
                  count: 7, speed: 2.8);
            }
          }
          if (isHigh3 && kills > 0 && caster.alive) {
            caster.mana = min(
                caster.maxMana, caster.mana + caster.maxMana * 0.35 * kills);
          }
        });
        return true;

      case SignatureSkill.sniperLock:
        final far = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)));
        final shotCount = is5g3 ? 4 : (isHigh3 ? 2 : 1);
        final targets =
            far.isNotEmpty ? far.take(shotCount).toList() : [primaryTarget];
        for (final t in targets) {
          effects.add(VisualEffect(
            type: VfxType.sniperLine,
            row: caster.visualRow,
            col: caster.visualCol,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: t.visualRow,
            toCol: t.visualCol,
            radiusHex: 0.4,
            color: const Color(0xFFEF4444),
            secondaryColor: const Color(0xFFFDE047),
            duration: 0.26,
          ));
          _schedule(0.22, () {
            if (!t.alive) return;
            projectiles.add(Projectile(
              id: 'p_${_projSerial++}',
              team: caster.team,
              fromRow: caster.visualRow,
              fromCol: caster.visualCol,
              toRow: t.visualRow,
              toCol: t.visualCol,
              color: elem.primary,
              isSpell: true,
              style: ProjectileStyle.bullet,
              element: elem,
              scale: isHigh3 ? 1.9 : 1.55,
              speed: 9.2,
              onImpact: () {
                if (!t.alive) return;
                addShake(0.11);
                effects.add(VisualEffect(
                  type: VfxType.executeMark,
                  row: t.visualRow,
                  col: t.visualCol,
                  radiusHex: 0.85,
                  color: elem.primary,
                  secondaryColor: elem.core,
                  duration: 0.36,
                ));
                _spawnElementalParticles(t.visualRow, t.visualCol, elem,
                    count: 10, speed: 3.2);
                final wasAlive = t.alive;
                _applyDamage(caster, t, power,
                    isMagic: isMagic, canCrit: true, isTrue: isTrue);
                applyAbDebuffs(t);
                if (isHigh3 && wasAlive && !t.alive) {
                  for (final s in units.where((x) =>
                      x.alive &&
                      x.team != caster.team &&
                      HexGrid.hexDistance(t.row, t.col, x.row, x.col) <= 1)) {
                    _applyDamage(caster, s, power * 0.60,
                        isMagic: isMagic, canCrit: true, isTrue: isTrue);
                  }
                }
              },
            ));
          });
        }
        return true;

      case SignatureSkill.jinxRocket:
        final radius = max(1, caster.ability.radius) + radBonus;
        final targets = <CombatUnit>[primaryTarget];
        if (is5g3) {
          final extras = units
              .where((x) =>
                  x.alive && x.team != caster.team && x.uid != primaryTarget.uid)
              .toList()
            ..shuffle(_rng);
          targets.addAll(extras.take(2));
        }
        for (int ti = 0; ti < targets.length; ti++) {
          final t = targets[ti];
          final targetR = t.visualRow;
          final targetC = t.visualCol;
          effects.add(VisualEffect(
            type: VfxType.muzzleFlash,
            row: caster.visualRow,
            col: caster.visualCol,
            radiusHex: 0.62,
            color: const Color(0xFFF97316),
            secondaryColor: const Color(0xFFFEF08A),
            angle: atan2(targetR - caster.visualRow, targetC - caster.visualCol),
            duration: 0.24,
          ));
          projectiles.add(Projectile(
            id: 'p_${_projSerial++}',
            team: caster.team,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: targetR,
            toCol: targetC,
            color: const Color(0xFFF97316),
            isSpell: true,
            style: ProjectileStyle.rocket,
            element: VfxElement.fire,
            scale: isHigh3 ? 2.1 : 1.75,
            arcHeight: 34.0 + ti * 8.0,
            speed: 4.0,
            onImpact: () {
              addShake(ti == 0 ? 0.16 : 0.10);
              if (ti == 0) triggerFlash(const Color(0xFFF97316), 0.22);
              effects.add(VisualEffect(
                type: VfxType.groundScorch,
                row: targetR,
                col: targetC,
                radiusHex: radius.toDouble() + 0.45,
                color: const Color(0xFFF97316),
                secondaryColor: const Color(0xFFDC2626),
                duration: 0.62,
              ));
              effects.add(VisualEffect(
                type: VfxType.ring,
                row: targetR,
                col: targetC,
                radiusHex: radius.toDouble() + 0.6,
                color: const Color(0xFFFEF08A),
                duration: 0.46,
              ));
              _spawnBurstParticles(targetR, targetC,
                  count: 16,
                  color: const Color(0xFFF97316),
                  coreColor: const Color(0xFFFEF08A),
                  shape: ParticleShape.flame,
                  speed: 3.8,
                  size: 9.5,
                  gravity: -30.0);
              _spawnBurstParticles(targetR, targetC,
                  count: 8,
                  color: const Color(0xFF94A3B8),
                  shape: ParticleShape.smoke,
                  speed: 2.2,
                  size: 11.0,
                  endSize: 3.0,
                  duration: 0.72,
                  vz: 30.0,
                  gravity: -15.0,
                  additive: false);
              for (final e in units.where((x) =>
                  x.alive &&
                  x.team != caster.team &&
                  HexGrid.hexDistance(targetR.round(), targetC.round(), x.row, x.col) <=
                      radius)) {
                _applyDamage(caster, e, power,
                    isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
                applyAbDebuffs(e);
              }
            },
          ));
        }
        return true;

      case SignatureSkill.mfBulletTime:
        final ang = atan2(
          primaryTarget.visualRow - caster.visualRow,
          primaryTarget.visualCol - caster.visualCol,
        );
        final waves = isHigh3 ? 5 : 3;
        final coneRange = isHigh3 ? 6.0 : 4.4;
        final coneHalfAng = isHigh3 ? 0.95 : 0.58;
        for (int wave = 0; wave < waves; wave++) {
          _schedule(wave * 0.16, () {
            if (!caster.alive) return;
            effects.add(VisualEffect(
              type: VfxType.coneBarrage,
              row: caster.visualRow,
              col: caster.visualCol,
              radiusHex: isHigh3 ? 4.8 : 3.4,
              color: elem.primary,
              secondaryColor: elem.core,
              angle: ang,
              duration: 0.24,
            ));
            for (final e in units.where((x) => x.alive && x.team != caster.team)) {
              if (_isInCone(caster, ang, e, coneRange, coneHalfAng)) {
                projectiles.add(Projectile(
                  id: 'p_${_projSerial++}',
                  team: caster.team,
                  fromRow: caster.visualRow,
                  fromCol: caster.visualCol,
                  toRow: e.visualRow,
                  toCol: e.visualCol,
                  color: elem.primary,
                  isSpell: true,
                  style: ProjectileStyle.bullet,
                  element: elem,
                  scale: 0.95,
                  speed: 7.5,
                ));
                _applyDamage(caster, e, power * 0.42,
                    isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
                applyAbDebuffs(e);
              }
            }
          });
        }
        return true;

      case SignatureSkill.asheCrystalArrow:
        final tR = primaryTarget.visualRow;
        final tC = primaryTarget.visualCol;
        final shatterRad = 1 + radBonus;
        projectiles.add(Projectile(
          id: 'p_${_projSerial++}',
          team: caster.team,
          fromRow: caster.visualRow,
          fromCol: caster.visualCol,
          toRow: tR,
          toCol: tC,
          color: const Color(0xFF38BDF8),
          isSpell: true,
          style: ProjectileStyle.arrow,
          element: VfxElement.ice,
          scale: isHigh3 ? 2.3 : 1.85,
          speed: 4.6,
          onImpact: () {
            effects.add(VisualEffect(
              type: VfxType.iceNova,
              row: tR,
              col: tC,
              radiusHex: shatterRad.toDouble() + 0.5,
              color: const Color(0xFF38BDF8),
              secondaryColor: const Color(0xFFE0F2FE),
              duration: 0.48,
            ));
            for (final e in units.where((x) =>
                x.alive &&
                x.team != caster.team &&
                HexGrid.hexDistance(tR.round(), tC.round(), x.row, x.col) <=
                    shatterRad)) {
              _applyDamage(caster, e, power * (e == primaryTarget ? 1.0 : 0.65),
                  isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
              _applyCc(e, CcType.freeze,
                  max(1.4, caster.ability.ccDuration) * ccScale);
              applyAbDebuffs(e);
            }
          },
        ));
        return true;

      case SignatureSkill.tfThreeCards:
        const cardColors = [
          Color(0xFF38BDF8),
          Color(0xFFEF4444),
          Color(0xFFFACC15),
        ];
        final enemies = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)));
        if (enemies.isEmpty) return true;
        final cardCount =
            (is3Star && caster.cost >= 3) ? (caster.cost >= 4 ? 7 : 5) : 3;
        for (int i = 0; i < cardCount; i++) {
          final target = enemies[i % enemies.length];
          final cardType = i % 3;
          final cardColor = cardColors[cardType];
          projectiles.add(Projectile(
            id: 'p_${_projSerial++}',
            team: caster.team,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: target.visualRow,
            toCol: target.visualCol,
            color: cardColor,
            isSpell: true,
            style: ProjectileStyle.card,
            element: cardType == 0
                ? VfxElement.ice
                : cardType == 1
                    ? VfxElement.blood
                    : VfxElement.lightning,
            scale: 1.35,
            speed: 5.0 + (i % 3) * 0.35,
            onImpact: () {
              if (!target.alive) return;
              _applyDamage(caster, target, power * 0.62,
                  isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
              if (cardType == 1 && is3Star) {
                for (final s in units.where((x) =>
                    x.alive &&
                    x.team != caster.team &&
                    x.uid != target.uid &&
                    HexGrid.hexDistance(target.row, target.col, x.row, x.col) <= 1)) {
                  _applyDamage(caster, s, power * 0.40,
                      isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
                }
              }
              if (cardType == 2) {
                _applyCc(target, CcType.stun, 1.0 * ccScale);
              }
              applyAbDebuffs(target);
              effects.add(VisualEffect(
                type: VfxType.burst,
                row: target.visualRow,
                col: target.visualCol,
                radiusHex: cardType == 1 && is3Star ? 1.1 : 0.5,
                color: cardColor,
                duration: 0.22,
              ));
            },
          ));
        }
        return true;

      case SignatureSkill.brandBounce:
        final totalBounces = max(3, caster.ability.radius) + tgtBonus;
        final useLightning = elem == VfxElement.lightning;
        CombatUnit? pickNextBounce(CombatUnit current, Set<String> hit) {
          final unhit = units
              .where((e) =>
                  e.alive && e.team != caster.team && !hit.contains(e.uid))
              .toList();
          if (unhit.isNotEmpty) {
            unhit.sort((a, b) =>
                HexGrid.hexDistance(current.row, current.col, a.row, a.col)
                    .compareTo(HexGrid.hexDistance(
                        current.row, current.col, b.row, b.col)));
            return unhit.first;
          }
          // Allow re-bouncing at 3★ so Brand/Ao Shin/Ryze never fizzle vs 1-2 enemies
          if (is3Star) {
            final alive = units
                .where((e) =>
                    e.alive && e.team != caster.team && e.uid != current.uid)
                .toList();
            if (alive.isNotEmpty) {
              return alive[_rng.nextInt(alive.length)];
            }
            if (current.alive && current.team != caster.team) return current;
          }
          return null;
        }
        void bounce(CombatUnit from, CombatUnit target, int remaining, Set<String> hit) {
          if (remaining <= 0 || !target.alive) return;
          hit.add(target.uid);
          if (useLightning) {
            effects.add(VisualEffect(
              type: VfxType.lightningArc,
              row: target.visualRow,
              col: target.visualCol,
              fromRow: from.visualRow,
              fromCol: from.visualCol,
              toRow: target.visualRow,
              toCol: target.visualCol,
              radiusHex: 0.6,
              color: elem.primary,
              secondaryColor: elem.core,
              duration: 0.34,
            ));
            _schedule(0.10, () {
              if (!target.alive) return;
              _applyDamage(caster, target, power * 0.72,
                  isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
              applyAbDebuffs(target);
              final nxt = pickNextBounce(target, hit);
              if (nxt != null) bounce(target, nxt, remaining - 1, hit);
            });
          } else {
            projectiles.add(Projectile(
              id: 'p_${_projSerial++}',
              team: caster.team,
              fromRow: from.visualRow,
              fromCol: from.visualCol,
              toRow: target.visualRow,
              toCol: target.visualCol,
              color: elem.primary,
              isSpell: true,
              style: ProjectileStyle.fireball,
              element: elem,
              scale: 1.35,
              speed: 5.5,
              onImpact: () {
                if (target.alive) {
                  _applyDamage(caster, target, power * 0.72,
                      isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
                  applyAbDebuffs(target);
                  _spawnElementalHitSpark(target, elem, radius: 0.55);
                }
                final nxt = pickNextBounce(target, hit);
                if (nxt != null) bounce(target, nxt, remaining - 1, hit);
              },
            ));
          }
        }
        bounce(caster, primaryTarget, totalBounces, <String>{});
        return true;

      case SignatureSkill.katarinaLotus:
        final waves = (is3Star && caster.cost >= 3) ? 5 : 3;
        final lotusRad = 2 + radBonus;
        final maxHits = 4 + tgtBonus;
        caster.spinTimer = is3Star ? 1.9 : 1.4;
        caster.spinCcApplied = false;
        caster.spinTickAcc = 0.45;
        for (int wave = 0; wave < waves; wave++) {
          _schedule(wave * 0.28, () {
            if (!caster.alive) return;
            effects.add(VisualEffect(
              type: VfxType.spinSlash,
              row: caster.visualRow,
              col: caster.visualCol,
              radiusHex: lotusRad.toDouble() + 0.25,
              color: const Color(0xFFEF4444),
              secondaryColor: const Color(0xFFFECACA),
              duration: 0.34,
            ));
            final nearby = units
                .where((e) =>
                    e.alive &&
                    e.team != caster.team &&
                    HexGrid.hexDistance(caster.row, caster.col, e.row, e.col) <=
                        lotusRad)
                .toList();
            for (final e in nearby.take(maxHits)) {
              projectiles.add(Projectile(
                id: 'p_${_projSerial++}',
                team: caster.team,
                fromRow: caster.visualRow,
                fromCol: caster.visualCol,
                toRow: e.visualRow,
                toCol: e.visualCol,
                color: const Color(0xFFEF4444),
                isSpell: true,
                style: ProjectileStyle.blade,
                element: VfxElement.blood,
                scale: 1.15,
                speed: 7.5,
              ));
              _applyDamage(caster, e, power * 0.42,
                  isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
              applyAbDebuffs(e);
            }
          });
        }
        return true;

      case SignatureSkill.zedShadow:
        final weakest = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => a.hp.compareTo(b.hp));
        final t = weakest.isNotEmpty ? weakest.first : primaryTarget;
        final oldR = caster.visualRow;
        final oldC = caster.visualCol;
        caster.dashFromRow = oldR;
        caster.dashFromCol = oldC;
        caster.afterimageTimer = 1.0;
        caster.untargetableTimer = max(caster.untargetableTimer, 0.6);
        if (caster.championId.contains('zed')) {
          final activeClones = units
              .where((u) =>
                  u.alive &&
                  u.isSummon &&
                  u.team == caster.team &&
                  u.name == 'Phân Thân ${caster.name}')
              .length;
          if (activeClones < 2) {
            _spawnClone(caster, hpRatio: isHigh3 ? 0.80 : 0.60, adRatio: isHigh3 ? 0.80 : 0.60);
          }
        }
        effects.add(VisualEffect(
          type: VfxType.shadowClone,
          row: oldR,
          col: oldC,
          radiusHex: 0.78,
          color: elem.primary,
          secondaryColor: elem.secondary,
          duration: 0.65,
        ));
        final backDest = _findNearestEmptyAdjacent(
          t.row,
          t.col,
          exclude: caster,
          preferAwayFromRow: caster.row,
          preferAwayFromCol: caster.col,
        );
        if (backDest != null &&
            HexGrid.hexDistance(caster.row, caster.col, t.row, t.col) > 1) {
          caster.row = backDest.row;
          caster.col = backDest.col;
        }
        effects.add(VisualEffect(
          type: VfxType.daggerCross,
          row: t.visualRow,
          col: t.visualCol,
          radiusHex: isHigh3 ? 1.65 : 0.95,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.34,
        ));
        final preHp = t.hp;
        _applyDamage(caster, t, power, isMagic: isMagic, canCrit: true, isTrue: isTrue);
        applyAbDebuffs(t);
        double totalDealt = max(0.0, preHp - max(0.0, t.hp));
        if (isHigh3) {
          final cleaveRad = is5g3 ? 2 : 1;
          for (final e in units.where((x) =>
              x.alive &&
              x.team != caster.team &&
              x.uid != t.uid &&
              HexGrid.hexDistance(t.row, t.col, x.row, x.col) <= cleaveRad)) {
            final pHp = e.hp;
            _applyDamage(caster, e, power * 0.75,
                isMagic: isMagic, canCrit: true, isTrue: isTrue);
            applyAbDebuffs(e);
            totalDealt += max(0.0, pHp - max(0.0, e.hp));
          }
          if (totalDealt > 0) _healUnit(caster, caster, totalDealt * 0.25);
        }
        return true;

      case SignatureSkill.ekkoChrono:
        final radius = max(1, caster.ability.radius) + radBonus;
        effects.add(VisualEffect(
          type: VfxType.timeDome,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: radius.toDouble() + 0.55,
          color: const Color(0xFF22D3EE),
          secondaryColor: const Color(0xFF818CF8),
          duration: 0.65,
        ));
        if (caster.ability.shieldPower > 0) {
          caster.shield += caster.ability.shieldPower *
              shieldMult *
              (caster.ap / 100.0) *
              caster.healingShieldMult;
        }
        if (isHigh3) {
          for (final a in units.where((x) =>
              x.alive &&
              x.team == caster.team &&
              HexGrid.hexDistance(caster.row, caster.col, x.row, x.col) <=
                  radius + 1)) {
            _healUnit(caster, a, power * 0.35);
          }
        }
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            HexGrid.hexDistance(caster.row, caster.col, x.row, x.col) <=
                radius + 1)) {
          _applyDamage(caster, e, power,
              isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          _applyCc(e, CcType.chill, 2.2 * ccScale);
          if (isHigh3) {
            _applyCc(e, CcType.freeze, is5g3 ? 3.2 : 1.8);
          }
          applyAbDebuffs(e);
        }
        return true;

      case SignatureSkill.karthusRequiem:
        final targets = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => a.hp.compareTo(b.hp));
        final picked = isHigh3
            ? targets
            : targets.take(max(3, caster.ability.radius) + tgtBonus).toList();
        final reqMult = isHigh3 ? 1.0 : 0.78;
        _schedule(0.24, () {
          addShake(0.16);
          triggerFlash(elem.primary, 0.22);
          for (final e in picked) {
            if (!e.alive) continue;
            effects.add(VisualEffect(
              type: VfxType.skyPillar,
              row: e.visualRow,
              col: e.visualCol,
              radiusHex: isHigh3 ? 1.05 : 0.78,
              color: elem.primary,
              secondaryColor: elem.core,
              duration: 0.56,
            ));
            _spawnElementalParticles(e.visualRow, e.visualCol, elem,
                count: 9, speed: 2.8);
            _applyDamage(caster, e, power * reqMult,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            applyAbDebuffs(e);
          }
        });
        return true;

      case SignatureSkill.veigarDarkStar:
        final weakest = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => a.hp.compareTo(b.hp));
        final meteorCount = is5g3 ? weakest.length : (isHigh3 ? 2 : 1);
        final picked = weakest.isNotEmpty
            ? weakest.take(max(1, meteorCount)).toList()
            : [primaryTarget];
        final isLowerStarVeigar =
            caster.championId == 's1_veigar' || caster.championId == 's2_veigar';
        final grantsPermApOnKill =
            caster.ability.customHandlerKey == 'veigar_perm_ap';
        for (int mi = 0; mi < picked.length; mi++) {
          final t = picked[mi];
          effects.add(VisualEffect(
            type: VfxType.meteor,
            row: t.visualRow,
            col: t.visualCol,
            radiusHex: isHigh3 ? 1.65 : 1.25,
            color: VfxElement.voidElement.primary,
            secondaryColor: VfxElement.voidElement.secondary,
            duration: 0.62,
          ));
          _schedule(0.28, () {
            if (!t.alive) return;
            if (mi == 0) {
              addShake(0.16);
              triggerFlash(VfxElement.voidElement.primary, 0.22);
            }
            effects.add(VisualEffect(
              type: VfxType.executeMark,
              row: t.visualRow,
              col: t.visualCol,
              radiusHex: 1.05,
              color: VfxElement.voidElement.primary,
              secondaryColor: VfxElement.voidElement.core,
              duration: 0.40,
            ));
            _spawnElementalParticles(
                t.visualRow, t.visualCol, VfxElement.voidElement,
                count: 14, speed: 3.4);
            final wasAlive = t.alive;
            final execMult =
                isLowerStarVeigar && t.starLevel < caster.starLevel ? 3.5 : 1.0;
            _applyDamage(caster, t, power * execMult,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            applyAbDebuffs(t);
            if (grantsPermApOnKill && wasAlive && !t.alive) {
              final apGain = caster.starLevel >= 3 ? 2 : 1;
              caster.ap += apGain;
              caster.permanentApBonus += apGain;
              _recordPermanentStack(caster, 'ap', apGain);
              floatingTexts.add(FloatingText(
                text: '+$apGain SMPT',
                row: caster.visualRow - 0.15,
                col: caster.visualCol,
                color: const Color(0xFFC084FC),
              ));
            }
          });
        }
        return true;

      case SignatureSkill.dragonSweep:
        final ang = atan2(
          primaryTarget.visualRow - caster.visualRow,
          primaryTarget.visualCol - caster.visualCol,
        );
        final sweepRange = (is3Star && caster.cost >= 4) ? 7.0 : 4.6;
        final sweepAngle = (is3Star && caster.cost >= 4) ? 1.15 : 0.72;
        addShake(0.13);
        triggerFlash(elem.primary, 0.16);
        effects.add(VisualEffect(
          type: VfxType.dragonCone,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: (is3Star && caster.cost >= 4) ? 5.6 : 3.8,
          color: elem.primary,
          secondaryColor: elem.core,
          angle: ang,
          duration: 0.58,
        ));
        _spawnElementalParticles(
            caster.visualRow + sin(ang) * 1.1,
            caster.visualCol + cos(ang) * 1.1,
            elem,
            count: 12,
            speed: 3.0);
        for (final e in units.where((x) => x.alive && x.team != caster.team)) {
          if (_isInCone(caster, ang, e, sweepRange, sweepAngle)) {
            _applyDamage(caster, e, power,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            if (elem == VfxElement.fire) e.burnTimer = max(e.burnTimer, 3.5);
            applyAbDebuffs(e);
          }
        }
        return true;

      case SignatureSkill.dianaOrbs:
        final shieldVal = (caster.ability.shieldPower > 0
                ? caster.ability.shieldPower * shieldMult * (caster.ap / 100.0)
                : power * 0.85) *
            caster.healingShieldMult;
        caster.shield += shieldVal;
        effects.add(VisualEffect(
          type: VfxType.hexShield,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: isHigh3 ? 1.45 : 1.05,
          color: const Color(0xFFE0F2FE),
          secondaryColor: elem.primary,
          duration: 0.72,
        ));
        effects.add(VisualEffect(
          type: VfxType.runeCircle,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: isHigh3 ? 1.75 : 1.25,
          color: const Color(0xFFBAE6FD),
          secondaryColor: const Color(0xFFFFFFFF),
          duration: 0.68,
        ));
        floatingTexts.add(FloatingText(
          text: '+${shieldVal.round()} K',
          row: caster.visualRow,
          col: caster.visualCol,
          color: const Color(0xFF7DD3FC),
        ));
        _spawnBurstParticles(
          caster.visualRow,
          caster.visualCol,
          count: 8,
          color: const Color(0xFFBAE6FD),
          coreColor: const Color(0xFFFFFFFF),
          shape: ParticleShape.spark,
          speed: 2.2,
          size: 5.5,
        );
        final orbRadius = max(1, caster.ability.radius) + radBonus;
        final nearby = units
            .where((e) =>
                e.alive &&
                e.team != caster.team &&
                HexGrid.hexDistance(caster.row, caster.col, e.row, e.col) <=
                    orbRadius)
            .toList();
        if (nearby.isNotEmpty) {
          for (final e in nearby) {
            _applyDamage(caster, e, power * 0.85,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            applyAbDebuffs(e);
            _spawnElementalHitSpark(e, VfxElement.light, radius: 0.45);
          }
        } else if (primaryTarget.alive) {
          _applyDamage(caster, primaryTarget, power * 0.65,
              isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(primaryTarget);
        }
        return true;

      case SignatureSkill.none:
        return false;
    }
  }


  void _castFallbackAbility(
    CombatUnit caster,
    CombatUnit primaryTarget, {
    required double power,
    required double starScale,
    required bool isMagic,
    required bool isTrue,
    required void Function(CombatUnit) applyAbDebuffs,
  }) {
    final elem = caster.combatProfile.element;
    final pStyle = caster.combatProfile.projectileStyle;
    final is3Star = caster.starLevel >= 3;
    final isHigh3 = is3Star && caster.cost >= 4;
    final is5g3 = is3Star && caster.cost >= 5;
    final radBonus = starRadiusBonus(caster.starLevel, caster.cost);
    final tgtBonus = starTargetBonus(caster.starLevel, caster.cost);
    final ccScale = starCcMult(caster.starLevel, caster.cost);
    final shieldMult = starShieldMult(caster.starLevel, caster.cost);
    final asStarMult = caster.starLevel >= 3
        ? (caster.cost >= 5 ? 2.4 : (caster.cost == 4 ? 1.85 : 1.45))
        : (caster.starLevel == 2 ? 1.25 : 1.0);

    switch (caster.ability.type) {
      case AbilityType.singleNuke:
        final hasDotEffect = caster.ability.effects
            .any((e) => e.type == AbilityEffectType.dotDamage);
        final descLow = caster.ability.description.toLowerCase();
        final isNoDmgSupport =
            !descLow.contains('sát thương') && !descLow.contains('gây ');
        projectiles.add(Projectile(
          id: 'p_${_projSerial++}',
          team: caster.team,
          fromRow: caster.visualRow,
          fromCol: caster.visualCol,
          toRow: primaryTarget.visualRow,
          toCol: primaryTarget.visualCol,
          color: elem.primary,
          isSpell: true,
          style: pStyle,
          element: elem,
          scale: isHigh3 ? 1.85 : 1.4,
          speed: 5.0,
          onImpact: () {
            if (!primaryTarget.alive) return;
            if (!hasDotEffect && !isNoDmgSupport) {
              _applyDamage(caster, primaryTarget, power,
                  isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            }
            applyAbDebuffs(primaryTarget);
            if (isHigh3 && !hasDotEffect && !isNoDmgSupport) {
              final splashRad = is5g3 ? 2 : 1;
              final splashMult = is5g3 ? 0.85 : 0.65;
              for (final e in units.where((x) =>
                  x.alive &&
                  x.team != caster.team &&
                  x.uid != primaryTarget.uid &&
                  HexGrid.hexDistance(
                          primaryTarget.row, primaryTarget.col, x.row, x.col) <=
                      splashRad)) {
                _applyDamage(caster, e, power * splashMult,
                    isMagic: isMagic,
                    canCrit: caster.hasSpellCrit,
                    isTrue: isTrue);
                applyAbDebuffs(e);
              }
            }
            _spawnElementalHitSpark(primaryTarget, elem,
                radius: isHigh3 ? 1.45 : 0.85);
          },
        ));

      case AbilityType.aoeBlast:
        final radius = max(1, caster.ability.radius) + radBonus;
        final isIce = elem == VfxElement.ice || caster.ability.vfxStyle == 'ice';
        final isFire =
            elem == VfxElement.fire || caster.ability.vfxStyle == 'fire';
        final aoeDescLow = caster.ability.description.toLowerCase();
        final aoeNoDmg = !aoeDescLow.contains('sát thương');
        CombatUnit centerUnit = primaryTarget;
        if (caster.ability.targeting == AbilityTargeting.lowestHpAlly) {
          final allies = units
              .where((a) => a.alive && a.team == caster.team && !a.isSummon)
              .toList()
            ..sort((a, b) => (a.hp / max(1.0, a.maxHp))
                .compareTo(b.hp / max(1.0, b.maxHp)));
          if (allies.isNotEmpty) centerUnit = allies.first;
        }
        effects.add(VisualEffect(
          type: isIce
              ? VfxType.iceNova
              : isFire
                  ? VfxType.groundScorch
                  : VfxType.ring,
          row: centerUnit.visualRow,
          col: centerUnit.visualCol,
          radiusHex: radius.toDouble() + 0.3,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.45,
        ));
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            HexGrid.hexDistance(
                    centerUnit.row, centerUnit.col, x.row, x.col) <=
                radius)) {
          if (!aoeNoDmg) {
            _applyDamage(caster, e, power,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          }
          applyAbDebuffs(e);
        }

      case AbilityType.lineShot:
        final fromR = caster.visualRow;
        final fromC = caster.visualCol;
        final dr = primaryTarget.visualRow - fromR;
        final dc = primaryTarget.visualCol - fromC;
        final len = max(0.01, sqrt(dr * dr + dc * dc));
        final reach = isHigh3 ? 7.5 : 5.2;
        final width = is5g3 ? 2.2 : (isHigh3 ? 1.5 : 0.9);
        final endR = (fromR + (dr / len) * reach).clamp(0.0, HexGrid.rows - 1.0);
        final endC = (fromC + (dc / len) * reach).clamp(0.0, HexGrid.cols - 1.0);
        projectiles.add(Projectile(
          id: 'p_${_projSerial++}',
          team: caster.team,
          fromRow: fromR,
          fromCol: fromC,
          toRow: endR,
          toCol: endC,
          color: elem.primary,
          isSpell: true,
          style: pStyle,
          element: elem,
          scale: isHigh3 ? 1.95 : 1.5,
          speed: 4.8,
          onImpact: () {
            for (final e in units.where((x) => x.alive && x.team != caster.team)) {
              if (_distPointToSegment(
                      e.visualRow, e.visualCol, fromR, fromC, endR, endC) <=
                  width) {
                final dmgMult = isHigh3 ? 1.0 : (e == primaryTarget ? 1.0 : 0.78);
                _applyDamage(caster, e, power * dmgMult,
                    isMagic: isMagic,
                    canCrit: caster.hasSpellCrit,
                    isTrue: isTrue);
                applyAbDebuffs(e);
                _spawnElementalHitSpark(e, elem, radius: 0.45);
              }
            }
          },
        ));

      case AbilityType.shieldBuff:
        final shieldVal = (caster.ability.shieldPower > 0
                ? caster.ability.shieldPower * shieldMult * (caster.ap / 100.0)
                : power * 0.85) *
            caster.healingShieldMult;
        final shDescLow = caster.ability.description.toLowerCase();
        final shNoDmg = !shDescLow.contains('sát thương');
        if (caster.ability.targeting == AbilityTargeting.lowestHpAlly) {
          final allies = units
              .where((a) => a.alive && a.team == caster.team && !a.isSummon)
              .toList()
            ..sort((a, b) => (a.hp / max(1.0, a.maxHp))
                .compareTo(b.hp / max(1.0, b.maxHp)));
          final targetCnt = isHigh3
              ? allies.length
              : (caster.starLevel >= 3 ? 4 : (caster.starLevel == 2 ? 3 : 2));
          for (final ally in allies.take(targetCnt)) {
            ally.shield += shieldVal;
            effects.add(VisualEffect(
              type: VfxType.hexShield,
              row: ally.visualRow,
              col: ally.visualCol,
              radiusHex: 0.92,
              color: elem.primary,
              secondaryColor: elem.core,
              duration: 0.48,
            ));
            floatingTexts.add(FloatingText(
              text: '+${shieldVal.round()} K',
              row: ally.visualRow,
              col: ally.visualCol,
              color: const Color(0xFF7DD3FC),
            ));
          }
          break;
        }
        caster.shield += shieldVal;
        if (isHigh3) {
          for (final ally in units.where((a) =>
              a.alive &&
              a.team == caster.team &&
              a.uid != caster.uid &&
              (is5g3 ||
                  HexGrid.hexDistance(caster.row, caster.col, a.row, a.col) <=
                      2))) {
            ally.shield += shieldVal * 0.50;
          }
        }
        effects.add(VisualEffect(
          type: VfxType.hexShield,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: isHigh3 ? 1.38 : 0.98,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.48,
        ));
        floatingTexts.add(FloatingText(
          text: '+${shieldVal.round()} K',
          row: caster.visualRow,
          col: caster.visualCol,
          color: const Color(0xFF7DD3FC),
        ));
        if (!shNoDmg) {
          final shRadius = max(1, caster.ability.radius) + radBonus;
          final dmgMult = isHigh3 ? 1.0 : 0.72;
          final nearbyEnemies = units
              .where((e) =>
                  e.alive &&
                  e.team != caster.team &&
                  HexGrid.hexDistance(caster.row, caster.col, e.row, e.col) <=
                      shRadius)
              .toList();
          if (nearbyEnemies.isNotEmpty) {
            for (final e in nearbyEnemies) {
              _applyDamage(caster, e, power * dmgMult,
                  isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
              applyAbDebuffs(e);
            }
          } else {
            _applyDamage(caster, primaryTarget, power * (isHigh3 ? 0.85 : 0.45),
                isMagic: isMagic, canCrit: isHigh3 && caster.hasSpellCrit);
            applyAbDebuffs(primaryTarget);
          }
        } else if (caster.ability.ccType != CcType.none) {
          final ccRadius = max(1, caster.ability.radius) + radBonus;
          for (final e in units.where((e) =>
              e.alive &&
              e.team != caster.team &&
              HexGrid.hexDistance(caster.row, caster.col, e.row, e.col) <=
                  ccRadius)) {
            applyAbDebuffs(e);
          }
        }

      case AbilityType.healTeam:
        final isReviveOnly = caster.ability.effects
                .any((e) => e.type == AbilityEffectType.allyRevive) &&
            !caster.ability.description.toLowerCase().contains('hồi máu') &&
            !caster.ability.description.toLowerCase().contains('hồi phục');
        if (isReviveOnly) {
          effects.add(VisualEffect(
            type: VfxType.runeCircle,
            row: caster.visualRow,
            col: caster.visualCol,
            radiusHex: 1.25,
            color: const Color(0xFFFDE047),
            secondaryColor: elem.primary,
            duration: 0.55,
          ));
          break;
        }
        final allies = units
            .where((a) => a.alive && a.team == caster.team && !a.isSummon)
            .toList()
          ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
        final healCount =
            isHigh3 ? allies.length : max(2, caster.ability.radius) + tgtBonus;
        for (final ally in allies.take(healCount)) {
          _healUnit(caster, ally, power * 0.75);
          if (isHigh3) {
            ally.asBuffAmount = max(ally.asBuffAmount, 0.30);
            ally.asBuffTimer = max(ally.asBuffTimer, 4.0);
          }
          effects.add(VisualEffect(
            type: elem == VfxElement.music ? VfxType.musicPulse : VfxType.heal,
            row: ally.visualRow,
            col: ally.visualCol,
            radiusHex: isHigh3 ? 1.2 : 0.9,
            color: elem == VfxElement.music
                ? elem.primary
                : const Color(0xFF34D399),
            secondaryColor: elem.core,
          ));
        }
        if (isHigh3) {
          // Radiant pulse damages nearby enemies so high-cost 3★ healers carry fights too
          for (final e in units.where((x) =>
              x.alive &&
              x.team != caster.team &&
              HexGrid.hexDistance(caster.row, caster.col, x.row, x.col) <= 2)) {
            _applyDamage(caster, e, power * 0.55,
                isMagic: true, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            applyAbDebuffs(e);
          }
        }

      case AbilityType.assassinStrike:
        final weakest =
            units.where((e) => e.alive && e.team != caster.team).toList()
              ..sort((a, b) => a.hp.compareTo(b.hp));
        final t = weakest.isNotEmpty ? weakest.first : primaryTarget;
        final oldR = caster.visualRow;
        final oldC = caster.visualCol;
        caster.dashFromRow = oldR;
        caster.dashFromCol = oldC;
        caster.afterimageTimer = 0.9;
        effects.add(VisualEffect(
          type: VfxType.shadowClone,
          row: oldR,
          col: oldC,
          radiusHex: 0.7,
          color: elem.primary,
          secondaryColor: elem.secondary,
          duration: 0.45,
        ));
        final dest = _findNearestEmptyAdjacent(t.row, t.col, exclude: caster);
        if (dest != null &&
            HexGrid.hexDistance(caster.row, caster.col, t.row, t.col) > 1) {
          caster.row = dest.row;
          caster.col = dest.col;
        }
        effects.add(VisualEffect(
          type: VfxType.daggerCross,
          row: t.visualRow,
          col: t.visualCol,
          radiusHex: isHigh3 ? 1.55 : 0.88,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.30,
        ));
        final preHp = t.hp;
        _applyDamage(caster, t, power,
            isMagic: isMagic, canCrit: true, isTrue: isTrue);
        applyAbDebuffs(t);
        double dealt = max(0.0, preHp - max(0.0, t.hp));
        if (isHigh3) {
          final cleaveRad = is5g3 ? 2 : 1;
          for (final e in units.where((x) =>
              x.alive &&
              x.team != caster.team &&
              x.uid != t.uid &&
              HexGrid.hexDistance(t.row, t.col, x.row, x.col) <= cleaveRad)) {
            final pHp = e.hp;
            _applyDamage(caster, e, power * 0.75,
                isMagic: isMagic, canCrit: true, isTrue: isTrue);
            applyAbDebuffs(e);
            dealt += max(0.0, pHp - max(0.0, e.hp));
          }
          if (dealt > 0) _healUnit(caster, caster, dealt * 0.25);
        }

      case AbilityType.multiShot:
        final enemies =
            units.where((e) => e.alive && e.team != caster.team).toList()
              ..shuffle(_rng);
        final shotCount = is5g3
            ? enemies.length
            : max(2, caster.ability.radius) + tgtBonus;
        for (final e in enemies.take(max(2, shotCount))) {
          projectiles.add(Projectile(
            id: 'p_${_projSerial++}',
            team: caster.team,
            fromRow: caster.visualRow,
            fromCol: caster.visualCol,
            toRow: e.visualRow,
            toCol: e.visualCol,
            color: elem.primary,
            isSpell: true,
            style: pStyle,
            element: elem,
            scale: isHigh3 ? 1.55 : 1.25,
            speed: 5.2,
            onImpact: () {
              if (!e.alive) return;
              _applyDamage(caster, e, power,
                  isMagic: isMagic,
                  canCrit: caster.hasSpellCrit,
                  isTrue: isTrue);
              applyAbDebuffs(e);
              _spawnElementalHitSpark(e, elem, radius: 0.42);
            },
          ));
        }

      case AbilityType.spinWhirlwind:
        final spinRad = max(1, caster.ability.radius) + radBonus;
        caster.spinTimer = isHigh3 ? 2.0 : 1.6;
        caster.spinCcApplied = false;
        caster.spinTickAcc = 0.45;
        if (caster.ability.shieldPower > 0) {
          caster.shield += caster.ability.shieldPower *
              shieldMult *
              (caster.ap / 100.0) *
              caster.healingShieldMult;
        }
        effects.add(VisualEffect(
          type: VfxType.spinSlash,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: spinRad.toDouble() + 0.35,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.45,
        ));

      case AbilityType.laserBeam:
        final fromR = caster.visualRow;
        final fromC = caster.visualCol;
        final far = units.where((e) => e.alive && e.team != caster.team).toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)));
        final endTarget = far.isNotEmpty ? far.first : primaryTarget;
        final dr = endTarget.visualRow - fromR;
        final dc = endTarget.visualCol - fromC;
        final len = max(0.01, sqrt(dr * dr + dc * dc));
        final reach = isHigh3 ? 8.0 : 6.5;
        final width = is5g3 ? 2.4 : (isHigh3 ? 1.5 : 0.9);
        final endR = (fromR + (dr / len) * reach).clamp(0.0, HexGrid.rows - 1.0);
        final endC = (fromC + (dc / len) * reach).clamp(0.0, HexGrid.cols - 1.0);
        effects.add(VisualEffect(
          type: VfxType.laserBeam,
          row: fromR,
          col: fromC,
          fromRow: fromR,
          fromCol: fromC,
          toRow: endR,
          toCol: endC,
          radiusHex: isHigh3 ? 1.25 : 0.55,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.45,
        ));
        for (final e in units.where((x) => x.alive && x.team != caster.team)) {
          if (_distPointToSegment(
                  e.visualRow, e.visualCol, fromR, fromC, endR, endC) <=
              width) {
            _applyDamage(caster, e, power,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            applyAbDebuffs(e);
          }
        }

      case AbilityType.meteorStrike:
        final radius = max(1, caster.ability.radius) + radBonus;
        final tR = primaryTarget.visualRow;
        final tC = primaryTarget.visualCol;
        effects.add(VisualEffect(
          type: VfxType.meteor,
          row: tR,
          col: tC,
          radiusHex: radius.toDouble() + 0.25,
          color: elem.primary,
          secondaryColor: elem.secondary,
          duration: 0.65,
        ));
        _schedule(0.28, () {
          addShake(0.15);
          triggerFlash(elem.primary, 0.18);
          effects.add(VisualEffect(
            type: elem == VfxElement.ice ? VfxType.iceNova : VfxType.groundScorch,
            row: tR,
            col: tC,
            radiusHex: radius.toDouble() + 0.35,
            color: elem.primary,
            secondaryColor: elem.core,
            duration: 0.44,
          ));
          _spawnElementalParticles(tR, tC, elem, count: 14, speed: 3.4);
          for (final e in units.where((x) =>
              x.alive &&
              x.team != caster.team &&
              HexGrid.hexDistance(tR.round(), tC.round(), x.row, x.col) <=
                  radius)) {
            _applyDamage(caster, e, power,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            applyAbDebuffs(e);
          }
        });

      case AbilityType.knockupSlam:
        final radius = max(1, caster.ability.radius) + radBonus;
        addShake(0.13);
        effects.add(VisualEffect(
          type: VfxType.heavyCrack,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: radius.toDouble() + 0.3,
          color: elem.primary,
          secondaryColor: elem.secondary,
          duration: 0.58,
        ));
        effects.add(VisualEffect(
          type: VfxType.knockupCrack,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: radius.toDouble() + 0.3,
          color: elem.core,
          duration: 0.48,
        ));
        _spawnBurstParticles(primaryTarget.visualRow, primaryTarget.visualCol,
            count: 10,
            color: elem.primary,
            coreColor: elem.core,
            shape: ParticleShape.shard,
            speed: 3.2,
            size: 6.5);
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            HexGrid.hexDistance(
                    primaryTarget.row, primaryTarget.col, x.row, x.col) <=
                radius)) {
          _applyDamage(caster, e, power,
              isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          _applyCc(
              e,
              caster.ability.ccType == CcType.none
                  ? CcType.knockup
                  : caster.ability.ccType,
              (caster.ability.ccDuration > 0
                      ? caster.ability.ccDuration
                      : 1.5) *
                  ccScale);
          applyAbDebuffs(e);
        }

      case AbilityType.dashStrike:
        final oldR = caster.visualRow;
        final oldC = caster.visualCol;
        caster.dashFromRow = oldR;
        caster.dashFromCol = oldC;
        caster.afterimageTimer = 0.8;
        final alt = HexGrid.nextStepToward(caster.row, caster.col,
            primaryTarget.row, primaryTarget.col, _occupiedSet(exclude: caster));
        if (alt != null &&
            HexGrid.hexDistance(
                    alt.row, alt.col, primaryTarget.row, primaryTarget.col) >=
                1) {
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
          radiusHex: isHigh3 ? 1.1 : 0.65,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.38,
        ));
        if (caster.ability.shieldPower > 0) {
          caster.shield += caster.ability.shieldPower *
              shieldMult *
              (caster.ap / 100.0) *
              caster.healingShieldMult;
        } else if (isHigh3) {
          caster.shield += caster.maxHp * 0.20 * caster.healingShieldMult;
        }
        if (caster.ability.asBuff > 0) {
          caster.asBuffAmount =
              max(caster.asBuffAmount, caster.ability.asBuff * asStarMult);
          caster.asBuffTimer = 4.0;
        }
        _applyDamage(caster, primaryTarget, power,
            isMagic: isMagic, canCrit: true, isTrue: isTrue);
        applyAbDebuffs(primaryTarget);
        if (isHigh3) {
          final cleaveRad = is5g3 ? 2 : 1;
          for (final e in units.where((x) =>
              x.alive &&
              x.team != caster.team &&
              x.uid != primaryTarget.uid &&
              HexGrid.hexDistance(
                      primaryTarget.row, primaryTarget.col, x.row, x.col) <=
                  cleaveRad)) {
            _applyDamage(caster, e, power * 0.75,
                isMagic: isMagic, canCrit: true, isTrue: isTrue);
            applyAbDebuffs(e);
          }
        }

      case AbilityType.chainLightning:
        final enemies =
            units.where((e) => e.alive && e.team != caster.team).toList()
              ..sort((a, b) => HexGrid.hexDistance(
                      primaryTarget.row, primaryTarget.col, a.row, a.col)
                  .compareTo(HexGrid.hexDistance(
                      primaryTarget.row, primaryTarget.col, b.row, b.col)));
        CombatUnit prev = caster;
        final chainDmgMult = isHigh3 ? 1.0 : 0.85;
        final chainCount = max(3, caster.ability.radius) + tgtBonus;
        for (final e in enemies.take(chainCount)) {
          effects.add(VisualEffect(
            type: VfxType.lightningArc,
            row: e.visualRow,
            col: e.visualCol,
            fromRow: prev.visualRow,
            fromCol: prev.visualCol,
            toRow: e.visualRow,
            toCol: e.visualCol,
            radiusHex: isHigh3 ? 0.85 : 0.55,
            color: elem.primary,
            secondaryColor: elem.core,
            duration: 0.38,
          ));
          _applyDamage(caster, e, power * chainDmgMult,
              isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(e);
          prev = e;
        }

      case AbilityType.summonUnit:
        final sumKey = caster.ability.summonId ?? 'ghoul';
        final sumName = switch (sumKey) {
          'sand_soldier' => 'Lính Cát',
          'ghoul' => 'Bóng Ma',
          'turret' => 'Ụ Súng',
          'mech_bear' => 'Gấu Tibbers',
          'jade_statue' => 'Sinh Vật Triệu Hồi',
          _ => 'Đơn Vị Triệu Hồi',
        };
        final sumCount = is5g3 ? 3 : (isHigh3 ? 2 : 1);
        final sumHp = (sumKey == 'mech_bear' ? 520.0 : 340.0) *
            starHpMult(caster.starLevel, caster.cost);
        final sumAd = (sumKey == 'mech_bear' ? 54.0 : 40.0) *
            starAdMult(caster.starLevel, caster.cost);
        for (int si = 0; si < sumCount; si++) {
          _spawnSummonNear(
            team: caster.team,
            name: sumName,
            spriteKey: sumKey,
            row: primaryTarget.row,
            col: primaryTarget.col,
            hp: sumHp,
            ad: sumAd,
            range: sumKey == 'turret' ? 3 : 1,
            color: elem.primary,
          );
        }
        effects.add(VisualEffect(
          type: VfxType.runeCircle,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: isHigh3 ? 2.1 : 1.05,
          color: elem.primary,
          secondaryColor: elem.core,
          duration: 0.55,
        ));
        if (isHigh3) {
          for (final e in units.where((x) =>
              x.alive &&
              x.team != caster.team &&
              HexGrid.hexDistance(
                      primaryTarget.row, primaryTarget.col, x.row, x.col) <=
                  2)) {
            _applyDamage(caster, e, power,
                isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
            applyAbDebuffs(e);
          }
        } else {
          _applyDamage(caster, primaryTarget, power * 0.6,
              isMagic: isMagic, canCrit: caster.hasSpellCrit, isTrue: isTrue);
          applyAbDebuffs(primaryTarget);
        }

      case AbilityType.empowerBuff:
        final empDescLow = caster.ability.description.toLowerCase();
        final hasDrBuff = caster.ability.effects
            .any((e) => e.type == AbilityEffectType.damageReductionBuff);
        final empNoDmg = !empDescLow.contains('sát thương');
        final baseAs = caster.ability.asBuff > 0
            ? caster.ability.asBuff
            : (hasDrBuff ? 0.0 : 0.45);
        if (baseAs > 0) {
          caster.asBuffAmount = max(caster.asBuffAmount, baseAs * asStarMult);
          caster.asBuffTimer = isHigh3 ? 6.0 : 5.0;
        }
        if (caster.ability.shieldPower > 0) {
          caster.shield += caster.ability.shieldPower *
              shieldMult *
              (caster.ap / 100.0) *
              caster.healingShieldMult;
        } else if (isHigh3 && !hasDrBuff) {
          caster.shield += caster.maxHp * 0.25 * caster.healingShieldMult;
        }
        effects.add(VisualEffect(
          type: VfxType.runeCircle,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: isHigh3 ? 1.45 : 0.95,
          color: const Color(0xFFFACC15),
          secondaryColor: elem.primary,
          duration: 0.48,
        ));
        if (!empNoDmg) {
          _applyDamage(caster, primaryTarget, power,
              isMagic: isMagic, canCrit: true, isTrue: isTrue);
          applyAbDebuffs(primaryTarget);
          if (isHigh3) {
            final cleaveRad = is5g3 ? 2 : 1;
            for (final e in units.where((x) =>
                x.alive &&
                x.team != caster.team &&
                x.uid != primaryTarget.uid &&
                HexGrid.hexDistance(
                        primaryTarget.row, primaryTarget.col, x.row, x.col) <=
                    cleaveRad)) {
              _applyDamage(caster, e, power * 0.70,
                  isMagic: isMagic, canCrit: true, isTrue: isTrue);
              applyAbDebuffs(e);
            }
          }
        }

      case AbilityType.executeStrike:
        final execThreshold = is5g3 ? 0.65 : (isHigh3 ? 0.55 : 0.45);
        final bonusMult =
            primaryTarget.hp < primaryTarget.maxHp * execThreshold ? 1.55 : 1.0;
        effects.add(VisualEffect(
          type: VfxType.executeMark,
          row: primaryTarget.visualRow,
          col: primaryTarget.visualCol,
          radiusHex: isHigh3 ? 1.55 : 0.95,
          color: const Color(0xFFF43F5E),
          secondaryColor: const Color(0xFFFDE047),
          duration: 0.36,
        ));
        final wasAlive = primaryTarget.alive;
        _applyDamage(caster, primaryTarget, power * bonusMult,
            isMagic: isMagic, canCrit: true, isTrue: isTrue);
        applyAbDebuffs(primaryTarget);
        if (isHigh3) {
          final cleaveRad = is5g3 ? 2 : 1;
          for (final e in units.where((x) =>
              x.alive &&
              x.team != caster.team &&
              x.uid != primaryTarget.uid &&
              HexGrid.hexDistance(
                      primaryTarget.row, primaryTarget.col, x.row, x.col) <=
                  cleaveRad)) {
            _applyDamage(caster, e, power * 0.75,
                isMagic: isMagic, canCrit: true, isTrue: isTrue);
            applyAbDebuffs(e);
          }
        }
        if (wasAlive && !primaryTarget.alive) {
          final refund = isHigh3 ? 0.70 : 0.45;
          caster.mana =
              min(caster.maxMana, caster.mana + caster.maxMana * refund);
        }
    }
  }

  void _addShield(CombatUnit target, double amount) {
    if (!target.alive || amount <= 0) return;
    target.shield += amount;
    target.combatHealAndShieldReceived += amount;
  }

  void _healUnit(CombatUnit? healer, CombatUnit target, double amount) {
    if (!target.alive || amount <= 0) return;
    final actual = amount * target.healingShieldMult * (target.woundTimer > 0 ? 0.67 : 1.0);
    final before = target.hp;
    target.hp = min(target.maxHp, target.hp + actual);
    final diff = target.hp - before;
    if (diff > 0) target.combatHealAndShieldReceived += diff;
    if (diff > 1 && healer != null) healer.healingDone += diff;
    if (diff >= 12) {
      _spawnBurstParticles(
        target.visualRow,
        target.visualCol,
        count: 3,
        color: const Color(0xFF4ADE80),
        coreColor: const Color(0xFFDCFCE7),
        shape: ParticleShape.plus,
        speed: 0.7,
        size: 7.0,
        endSize: 2.0,
        duration: 0.55,
        vz: 42.0,
        gravity: -15.0,
      );
      floatingTexts.add(FloatingText(
        text: '+${diff.round()}',
        row: target.visualRow - 0.1,
        col: target.visualCol,
        color: const Color(0xFF4ADE80),
        isHeal: true,
        driftX: (_rng.nextDouble() - 0.5) * 14.0,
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
    if (target.invulnTimer > 0 && !isDot) return;

    // Dodge check (Yordle / Cloud) — bypassed by Wild 4!
    if (!isMagic &&
        !isTrue &&
        !isDot &&
        attacker != null &&
        !attacker.wildUndodgeable &&
        target.dodgeChance > 0 &&
        _rng.nextDouble() < target.dodgeChance) {
      floatingTexts.add(FloatingText(
        text: 'NÉ!',
        row: target.visualRow - 0.15,
        col: target.visualCol,
        color: const Color(0xFFBAE6FD),
      ));
      return;
    }

    double dmg = rawDamage;

    if (attacker != null) {
      if (attacker.dazzledTimer > 0 && !isMagic && !isTrue) {
        dmg *= 0.75;
      }
      double amp = attacker.damageAmp;
      if (attacker.guardbreakerTimer > 0) {
        final normGb =
            max(0, attacker.guardbreakerCount - attacker.radiantGuardbreakerCount);
        amp += normGb * 0.25 + attacker.radiantGuardbreakerCount * 0.40;
      }
      if (attacker.blueBuffAmpTimer > 0) {
        final normBb = max(0, attacker.blueBuffCount - attacker.radiantBlueBuffCount);
        amp += normBb * 0.08 + attacker.radiantBlueBuffCount * 0.12;
      }
      if (attacker.pentakillTakedowns > 0) amp += 0.08 * min(5, attacker.pentakillTakedowns);
      if (attacker.sniperBonusPerHex > 0) {
        final hexDist = HexGrid.hexDistance(attacker.row, attacker.col, target.row, target.col);
        amp += attacker.sniperBonusPerHex * hexDist;
      }
      if (attacker.hasInkFury && target.hp < target.maxHp * 0.50) {
        amp += 0.28;
      }
      // Slayer / Ravager: extra damage amp vs low-HP targets!
      final slayerTier = _teamMechanics[attacker.team]?['slayer'] ?? 0;
      if (slayerTier > 0 &&
          TraitMechanics.unitHasMechanic(attacker, 'slayer', _mechTraitIds) &&
          target.hp < target.maxHp * 0.65) {
        amp += 0.18 * slayerTier;
      }
      // Scalescorn (S7): bonus damage when no Dragon on team
      if (attacker.scalescornEligible) {
        amp += 0.20 * (_teamMechanics[attacker.team]?['scalescorn'] ?? 1);
      }
      dmg *= (1.0 + amp);
      if (isOvertime) dmg *= 1.5;
      if (attacker.giantSlayerCount > 0 && target.maxHp >= 1600) {
        final normGs =
            max(0, attacker.giantSlayerCount - attacker.radiantGiantSlayerCount);
        dmg *= (1.0 + 0.25 * normGs + 0.40 * attacker.radiantGiantSlayerCount);
      }
    }

    bool isCrit = false;
    if (attacker != null && canCrit && !isTrue && _rng.nextDouble() < attacker.critChance) {
      isCrit = true;
      double cMult = attacker.critDamage;
      if (target.hasBramble) cMult = 1.0 + (cMult - 1.0) * 0.5;
      dmg *= cMult;
      // Shadow IE / JG recoil: 2% maxHp non-lethal self-damage on crit
      if (attacker.hasShadowCritRecoil && attacker.alive && attacker.hp > 1.0) {
        attacker.hp = max(1.0, attacker.hp - attacker.maxHp * 0.02);
      }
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
      if (target.tempDrTimer > 0 && target.tempDrAmount > 0) {
        dr = (dr + target.tempDrAmount).clamp(0.0, 0.85);
      }
      if (target.hasSteadfast) {
        final isHighHp = target.hp > target.maxHp * 0.5;
        final sfDr = target.radiantSteadfastCount > 0
            ? (isHighHp ? 0.22 : 0.12)
            : (isHighHp ? 0.15 : 0.08);
        dr = (dr + sfDr).clamp(0.0, 0.85);
      }
      // Juggernaut / Warden: bonus DR scaling as HP drops
      final jugTier = _teamMechanics[target.team]?['juggernaut'] ?? 0;
      if (jugTier > 0 && TraitMechanics.unitHasMechanic(target, 'juggernaut', _mechTraitIds)) {
        final missingRatio = (1.0 - (target.hp / max(1.0, target.maxHp))).clamp(0.0, 1.0);
        dr = (dr + (0.10 + 0.08 * jugTier) * missingRatio).clamp(0.0, 0.75);
      }
      double after = mitPart * mitigation * (1.0 - dr);
      // S1 Dragon 75% magic damage reduction!
      if (isMagic && target.magicDamageReduction > 0) {
        after *= (1.0 - target.magicDamageReduction).clamp(0.05, 1.0);
      }
      // Knight flat damage block
      if (target.flatDamageBlock > 0 && !isDot) {
        after = max(1.0, after - target.flatDamageBlock);
      }
      target.damageBlocked += max(0, mitPart - after);
      mitPart = after;
    }

    dmg = max(1.0, mitPart + truePart);

    // Crystal max damage per hit cap
    if (target.maxHitDamageCap > 0 && !isDot && dmg > target.maxHitDamageCap) {
      target.damageBlocked += dmg - target.maxHitDamageCap;
      dmg = target.maxHitDamageCap;
    }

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

    // Titan's Resolve stack on hit taken (stacked + radiant)
    if (!isDot && target.hasTitans && target.titanStacks < 25) {
      target.titanStacks++;
      final stackGain = 2.0 *
          ((target.titansCount - target.radiantTitansCount) +
              target.radiantTitansCount * 1.5);
      target.ad += stackGain;
      target.ap += stackGain;
      target.modelScale = max(target.modelScale, 1.0 + target.titanStacks * 0.011);
      if (target.titanStacks == 25) {
        final capRes = 25.0 *
            ((target.titansCount - target.radiantTitansCount) +
                target.radiantTitansCount * 1.5);
        target.armor += capRes;
        target.mr += capRes;
        target.modelScale = max(target.modelScale, 1.28);
        effects.add(VisualEffect(
          type: VfxType.ring,
          row: target.visualRow,
          col: target.visualCol,
          radiusHex: 1.15,
          color: const Color(0xFFFACC15),
          secondaryColor: const Color(0xFFFFFFFF),
          duration: 0.48,
        ));
        floatingTexts.add(FloatingText(
          text: 'MAX KHỔNG LỒ!',
          row: target.visualRow - 0.15,
          col: target.visualCol,
          color: const Color(0xFFFDE047),
          isBig: true,
        ));
      }
    }

    // Bramble Vest AoE reflect every 2s (stacked + radiant 1.5x)
    if (!isDot && target.hasBramble && target.brambleCd <= 0 && attacker != null) {
      target.brambleCd = 2.0;
      target.bramblePulseAnim = 0.45;
      final brambleDmg = 100.0 *
          ((target.brambleCount - target.radiantBrambleCount) +
              target.radiantBrambleCount * 1.5);
      for (final e in units.where((x) =>
          x.alive && x.team != target.team && HexGrid.hexDistance(target.row, target.col, x.row, x.col) <= 1)) {
        _applyDamage(target, e, brambleDmg, isMagic: true, canCrit: false, isDot: true);
      }
    }

    // Blackthorn / thorn_reflect damage reflection
    if (!isDot && attacker != null && attacker.alive && target.thornReflectRatio > 0) {
      _applyDamage(target, attacker, dmg * target.thornReflectRatio,
          isMagic: true, canCrit: false, isDot: true);
    }

    // Death's Defiance: divert 50% of non-DoT damage into a 4s non-lethal bleed pool
    if (!isDot && target.hasDeathsDefiance && dmg > 1.0) {
      final diverted = dmg * 0.50;
      dmg -= diverted;
      target.ddBleedPool += diverted;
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

    final actualHpDamage = min(dmg, max(0.0, target.hp));
    target.hp -= dmg;
    target.hitFlash = isDot ? 0.25 : 1.0;
    target.hitTintColor = isCrit
        ? const Color(0xFFFDE047)
        : (isTrue
            ? const Color(0xFFFFFFFF)
            : (isMagic ? const Color(0xFF93C5FD) : const Color(0xFFFFEDD5)));
    if (!isDot) {
      target.impactScalePulse = isCrit ? 0.22 : 0.10;
    }
    if (!isDot && attacker != null) {
      final dR = target.visualRow - attacker.visualRow;
      final dC = target.visualCol - attacker.visualCol;
      final dLen = max(0.01, sqrt(dR * dR + dC * dC));
      final kick = isCrit ? 9.5 : 4.5;
      target.recoilOffsetX = (dC / dLen) * kick;
      target.recoilOffsetY = (dR / dLen) * kick * 0.65;
    }
    if (isCrit && !isDot) {
      if (dmg >= target.maxHp * 0.35 && (attacker?.starLevel ?? 1) >= 3) {
        addShake(0.07);
      }
      if (dmg >= target.maxHp * 0.20) {
        hitStopTimer = max(hitStopTimer, 0.028);
      }
      _spawnBurstParticles(
        target.visualRow,
        target.visualCol,
        count: 6,
        color: const Color(0xFFFDE047),
        coreColor: const Color(0xFFFFFFFF),
        shape: ParticleShape.star,
        speed: 3.1,
        size: 7.5,
        endSize: 1.0,
        duration: 0.42,
        bounceOnGround: true,
      );
      // Electric (S2): crits zap adjacent enemies
      final elecTier = attacker != null ? (_teamMechanics[attacker.team]?['electric'] ?? 0) : 0;
      if (attacker != null &&
          elecTier > 0 &&
          TraitMechanics.unitHasMechanic(attacker, 'electric', _mechTraitIds)) {
        for (final e in units.where((x) =>
            x.alive &&
            x.team != attacker.team &&
            HexGrid.hexDistance(target.row, target.col, x.row, x.col) <= 1)) {
          _applyDamage(attacker, e, 60.0 * elecTier,
              isMagic: true, canCrit: false, isDot: true);
          effects.add(VisualEffect(
            type: VfxType.lightningArc,
            row: e.visualRow,
            col: e.visualCol,
            fromRow: target.visualRow,
            fromCol: target.visualCol,
            toRow: e.visualRow,
            toCol: e.visualCol,
            radiusHex: 0.55,
            color: const Color(0xFF38BDF8),
            duration: 0.26,
          ));
        }
      }
    }
    if (target.maxMana > 0 && target.manaLockTimer <= 0) {
      target.mana = min(target.maxMana, target.mana + (dmg * 0.04).clamp(1.0, 8.0));
    }

    // Predator (S2), item_execute_15, & data-driven executeThreshold traits
    double execThresh = max(
      (attacker != null &&
              (_teamMechanics[attacker.team]?['predator'] ?? 0) > 0 &&
              TraitMechanics.unitHasMechanic(attacker, 'predator', _mechTraitIds))
          ? 0.20
          : 0.0,
      attacker?.executeThreshold ?? 0.0,
    );
    if (attacker != null && attacker.hasExecute15) {
      execThresh = max(execThresh, 0.15);
    }
    if (!isDot &&
        attacker != null &&
        target.alive &&
        target.hp > 0 &&
        execThresh > 0 &&
        target.hp <= target.maxHp * execThresh) {
      target.hp = 0;
      effects.add(VisualEffect(
        type: VfxType.executeMark,
        row: target.visualRow,
        col: target.visualCol,
        radiusHex: 0.9,
        color: const Color(0xFFEF4444),
        secondaryColor: const Color(0xFFFFFFFF),
        duration: 0.42,
      ));
    }

    // HP-threshold item & trait procs
    final hpPct = target.hp / max(1, target.maxHp);
    final tMechs = _teamMechanics[target.team] ?? const {};
    if (target.alive) {
      TraitMechanics.applyOnLowHp(
        target: target,
        teamMechs: tMechs,
        mechTraitIds: _mechTraitIds,
        healUnit: _healUnit,
        units: units,
        applyCc: _applyCc,
        spawnSummon: _spawnSummonNear,
      );
    }
    if (target.alive && hpPct <= 0.75 && !target.chemtechTriggered &&
        TraitMechanics.unitHasMechanic(target, 'chemtech', _mechTraitIds) &&
        (tMechs['chemtech'] ?? 0) > 0) {
      target.chemtechTriggered = true;
      target.damageReduction = (target.damageReduction + 0.15).clamp(0.0, 0.7);
      target.asBuffAmount = max(target.asBuffAmount, 0.35);
      target.asBuffTimer = 8.0;
    }
    // The Boss (S4 Sett): below 40% HP heals & gains true damage + AS
    if (target.alive && hpPct <= 0.40 && !target.bossTriggered &&
        TraitMechanics.unitHasMechanic(target, 'boss', _mechTraitIds) &&
        (tMechs['boss'] ?? 0) > 0) {
      target.bossTriggered = true;
      _healUnit(target, target, target.maxHp * 0.35);
      target.trueDamageRatio = max(target.trueDamageRatio, 0.35);
      target.asBuffAmount = max(target.asBuffAmount, 0.40);
      target.asBuffTimer = max(target.asBuffTimer, 6.0);
      floatingTexts.add(FloatingText(
        text: 'ĐẠI CA HỒI SỨC!',
        row: target.visualRow - 0.15,
        col: target.visualCol,
        color: const Color(0xFFF59E0B),
        isBig: true,
      ));
    }
    // Decoupled 50%-HP trait triggers so multi-trait champions trigger every eligible mechanic!
    if (target.alive && hpPct <= 0.50) {
      if ((tMechs['dawnbringer'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'dawnbringer', _mechTraitIds) &&
          target.triggeredLowHpTraits.add('dawnbringer')) {
        target.thresholdTriggered = true;
        _healUnit(target, target, target.maxHp * 0.35);
        target.damageAmp += 0.12;
      }
      if ((tMechs['nightbringer'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'nightbringer', _mechTraitIds) &&
          target.triggeredLowHpTraits.add('nightbringer')) {
        target.thresholdTriggered = true;
        _addShield(target, target.maxHp * 0.35 * target.healingShieldMult);
        target.damageAmp += 0.20;
      }
      if ((tMechs['guardian_shield'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'guardian_shield', _mechTraitIds) &&
          target.triggeredLowHpTraits.add('guardian_shield')) {
        target.thresholdTriggered = true;
        _addShield(
          target,
          target.maxHp * (0.25 + 0.15 * (tMechs['guardian_shield'] ?? 1)) * target.healingShieldMult,
        );
      }
      if ((tMechs['steel_invuln'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'steel_invuln', _mechTraitIds) &&
          target.triggeredLowHpTraits.add('steel_invuln')) {
        // Set 2 Steel (NOT Set 5 Ironclad) triggers 2s invulnerability at <=50% HP!
        target.thresholdTriggered = true;
        target.invulnTimer = 2.0;
        floatingTexts.add(FloatingText(
          text: 'BẤT TỬ!',
          row: target.visualRow - 0.1,
          col: target.visualCol,
          color: const Color(0xFFFDE047),
          isBig: true,
        ));
      }
      if ((tMechs['divine'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'divine', _mechTraitIds) &&
          !target.divineAscended &&
          target.triggeredLowHpTraits.add('divine')) {
        target.thresholdTriggered = true;
        _triggerDivineAscension(target, tMechs['divine'] ?? 1);
      }
    }
    if (target.alive && hpPct <= 0.60 && !target.sterakTriggered && target.hasSteraks) {
      target.sterakTriggered = true;
      target.sterakTriggerAnim = 0.65;
      final normSt = max(0, target.steraksCount - target.radiantSteraksCount);
      final boost = target.maxHp * (0.25 * normSt + 0.40 * target.radiantSteraksCount);
      target.maxHp += boost;
      target.hp += boost;
      target.ad *= (1.0 + 0.35 * normSt + 0.55 * target.radiantSteraksCount);
      target.modelScale = max(target.modelScale, 1.18);
    }
    if (target.alive && hpPct <= 0.60 && !target.edgeOfNightTriggered && target.hasEdgeOfNight) {
      target.edgeOfNightTriggered = true;
      target.untargetableTimer = 1.5;
      target.stunTimer = 0;
      target.freezeTimer = 0;
      target.burnTimer = 0;
      target.asBuffAmount = max(
        target.asBuffAmount,
        target.radiantEdgeOfNightCount > 0 ? 0.35 : 0.15,
      );
      target.asBuffTimer = max(target.asBuffTimer, 5.0);
      for (final enemy in units.where((x) => x.targetId == target.uid)) {
        enemy.targetId = null;
      }
    }
    if (target.alive && hpPct <= 0.40 && !target.btShieldTriggered && target.hasBloodthirster) {
      target.btShieldTriggered = true;
      target.btTriggerAnim = 0.65;
      final btMult = (target.bloodthirsterCount - target.radiantBloodthirsterCount) +
          target.radiantBloodthirsterCount * 1.5;
      _addShield(target, target.maxHp * 0.25 * btMult * target.healingShieldMult);
    }
    if (target.alive && hpPct <= 0.40 && !target.vowTriggered && target.hasProtectorsVow) {
      target.vowTriggered = true;
      target.vowTriggerAnim = 0.65;
      final normVow = max(0, target.vowCount - target.radiantVowCount);
      final shPct = 0.25 * normVow + 0.45 * target.radiantVowCount;
      final resBonus = 20 * normVow + 35 * target.radiantVowCount;
      _addShield(target, target.maxHp * shPct * target.healingShieldMult);
      target.armor += resBonus;
      target.mr += resBonus;
    }
    if (!isDot && target.alive && target.hasMogulsMail && target.mogulsStacks < 35) {
      target.mogulsStacks++;
      target.armor += 2;
      target.mr += 2;
      target.maxHp += 15;
      target.hp += 15;
    }
    if (target.alive && hpPct <= 0.40 && !target.zhonyasTriggered && target.hasZhonyas) {
      target.zhonyasTriggered = true;
      target.untargetableTimer = max(target.untargetableTimer, 2.5);
      _addShield(target, target.maxHp * 0.20 * target.healingShieldMult);
      for (final enemy in units.where((x) => x.targetId == target.uid)) {
        enemy.targetId = null;
      }
      floatingTexts.add(FloatingText(
        text: 'NGƯNG ĐỌNG!',
        row: target.visualRow - 0.15,
        col: target.visualCol,
        color: const Color(0xFFFDE047),
        isBig: true,
      ));
    }
    if (attacker != null &&
        attacker.hasGoldCollector &&
        target.alive &&
        target.hp > 0 &&
        target.hp <= target.maxHp * 0.12) {
      target.hp = 0;
    }

    // Lifesteal & Hextech Gunblade ally heal (strictly on actual HP damage dealt, no overkill!)
    if (attacker != null && actualHpDamage > 0) {
      if (attacker.lifesteal > 0) {
        _healUnit(attacker, attacker, actualHpDamage * attacker.lifesteal);
      }
      if (attacker.hasGunblade) {
        final lowAlly = units.where((a) => a.alive && a.team == attacker.team && a.uid != attacker.uid).toList()
          ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
        if (lowAlly.isNotEmpty) {
          final normGb = max(0, attacker.gunbladeCount - attacker.radiantGunbladeCount);
          final gbRatio = 0.20 * normGb + 0.35 * attacker.radiantGunbladeCount;
          _healUnit(attacker, lowAlly.first, actualHpDamage * gbRatio);
        }
      }
    }

    if (dmg >= 1 && (!isDot || dmg >= 15)) {
      floatingTexts.add(FloatingText(
        text: isCrit ? '✦${dmg.round()}!' : '${dmg.round()}',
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
        isCrit: isCrit,
        driftX: (_rng.nextDouble() - 0.5) * 26.0,
        duration: isCrit ? 0.92 : 0.72,
      ));
    }

    if (target.hp <= 0) {
      // Ox Force last-stand invulnerability (prevent death once!)
      if (!target.triggeredLowHpTraits.contains('ox_force') &&
          (tMechs['ox_force'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'ox_force', _mechTraitIds)) {
        target.triggeredLowHpTraits.add('ox_force');
        target.thresholdTriggered = true;
        target.hp = 1.0;
        target.invulnTimer = 1.6;
        floatingTexts.add(FloatingText(
          text: 'BẤT KHUẤT!',
          row: target.visualRow - 0.1,
          col: target.visualCol,
          color: const Color(0xFFFACC15),
          isBig: true,
        ));
        return;
      }

      // Revenant (S5): revive once at 35% + 15% per tier maxHp!
      final revTier = tMechs['revenant'] ?? 0;
      if (!target.reviverUsed &&
          revTier > 0 &&
          TraitMechanics.unitHasMechanic(target, 'revenant', _mechTraitIds)) {
        target.reviverUsed = true;
        target.hp = target.maxHp * (0.35 + 0.15 * revTier).clamp(0.35, 0.85);
        target.displayHp = target.hp;
        target.untargetableTimer = 0.8;
        effects.add(VisualEffect(
          type: VfxType.skyPillar,
          row: target.visualRow,
          col: target.visualCol,
          radiusHex: 0.9,
          color: const Color(0xFF10B981),
          secondaryColor: const Color(0xFFFFFFFF),
          duration: 0.5,
        ));
        floatingTexts.add(FloatingText(
          text: 'TÀ THẦN HỒI SINH!',
          row: target.visualRow - 0.15,
          col: target.visualCol,
          color: const Color(0xFF34D399),
          isBig: true,
        ));
        return;
      }

      // Soulbound (S2): first Soulbound to fall fights on untargetable while partner lives!
      if (!(_teamSoulboundUsed[target.team] ?? false) &&
          (tMechs['soulbound'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'soulbound', _mechTraitIds) &&
          units.any((a) =>
              a.alive &&
              a.team == target.team &&
              a.uid != target.uid &&
              TraitMechanics.unitHasMechanic(a, 'soulbound', _mechTraitIds))) {
        _teamSoulboundUsed[target.team] = true;
        target.soulboundSpirit = true;
        target.hp = 1.0;
        target.untargetableTimer = 4.0;
        target.invulnTimer = 4.0;
        floatingTexts.add(FloatingText(
          text: 'LINH HỒN!',
          row: target.visualRow - 0.15,
          col: target.visualCol,
          color: const Color(0xFFFDE047),
          isBig: true,
        ));
        return;
      }

      // World Ender (S16 Aatrox): revive once at 55% HP when fatal damage hits
      if (!target.worldEnderRevived &&
          (tMechs['world_ender'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'world_ender', _mechTraitIds)) {
        target.worldEnderRevived = true;
        target.hp = target.maxHp * 0.55;
        target.invulnTimer = 1.0;
        target.modelScale = max(target.modelScale, 1.24);
        floatingTexts.add(FloatingText(
          text: 'QUỶ KIẾM HỒI SINH!',
          row: target.visualRow - 0.15,
          col: target.visualCol,
          color: const Color(0xFFEF4444),
          isBig: true,
        ));
        return;
      }

      target.hp = 0;
      target.alive = false;
      target.animState = UnitAnimState.death;
      target.deathProgress = 0.0;
      target.lastDeathRow = target.visualRow;
      target.lastDeathCol = target.visualCol;

      // Dramatic soul burst + elemental shatter + micro hit-stop on big kills!
      final isBigUnit = target.starLevel >= 3 || target.cost >= 4 || target.isPvE;
      if (isBigUnit && !headless) {
        addShake(0.10);
        hitStopTimer = max(hitStopTimer, 0.016);
      }
      final deathElem = target.combatProfile.element.primary;
      effects.add(VisualEffect(
        type: VfxType.ring,
        row: target.visualRow,
        col: target.visualCol,
        radiusHex: isBigUnit ? 1.35 : 1.05,
        color: deathElem,
        secondaryColor: const Color(0xFFFFFFFF),
        duration: 0.48,
      ));
      _spawnBurstParticles(
        target.visualRow,
        target.visualCol,
        count: isBigUnit ? 18 : 14,
        color: deathElem,
        coreColor: const Color(0xFFFFFFFF),
        shape: ParticleShape.shard,
        speed: 3.4,
        size: 8.0,
        endSize: 0.8,
        duration: 0.68,
        vz: 105.0,
        gravity: 220.0,
        bounceOnGround: true,
      );

      // Light (S2): on Light ally death, heal & haste surviving Light allies
      if ((tMechs['light'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'light', _mechTraitIds)) {
        for (final a in units.where((x) =>
            x.alive &&
            x.team == target.team &&
            TraitMechanics.unitHasMechanic(x, 'light', _mechTraitIds))) {
          _healUnit(a, a, a.maxHp * 0.20);
          a.asBuffAmount = max(a.asBuffAmount, 0.20);
          a.asBuffTimer = max(a.asBuffTimer, 5.0);
        }
      }

      // Dark Star (S3): on ally death, grant AD & AP to surviving Dark Stars
      final dsTier = tMechs['dark_star'] ?? 0;
      if (dsTier > 0) {
        for (final a in units.where((x) =>
            x.alive &&
            x.team == target.team &&
            TraitMechanics.unitHasMechanic(x, 'dark_star', _mechTraitIds))) {
          a.ad += 12.0 * dsTier;
          a.ap += 12.0 * dsTier;
        }
      }

      // Hellion (S5): summon Doppelhellion on death
      if (!target.hellionRevived &&
          !target.isSummon &&
          (tMechs['hellion'] ?? 0) > 0 &&
          TraitMechanics.unitHasMechanic(target, 'hellion', _mechTraitIds)) {
        target.hellionRevived = true;
        _spawnSummonNear(
          team: target.team,
          name: 'Tiểu Ác Quỷ',
          spriteKey: 'minion_melee',
          row: target.row,
          col: target.col,
          hp: target.maxHp * 0.55,
          ad: target.ad * 0.65,
          range: max(1, target.range),
          color: const Color(0xFFEF4444),
        );
      }

      // Tactician's Shield: drop +1 bonus gold when holder dies!
      if (target.hasTacticiansShield && !target.isSummon) {
        combatBonusGold[target.team] = (combatBonusGold[target.team] ?? 0) + 1;
        floatingTexts.add(FloatingText(
          text: '+1g (Khiên)',
          row: target.visualRow - 0.15,
          col: target.visualCol,
          color: const Color(0xFFFACC15),
        ));
      }

      // Balanced Krug mechanic: surviving Krugs heal 30% maxHp when another Krug dies.
      if (target.pveSpriteKey == 'krug') {
        for (final other in units.where((x) => x.alive && x.pveSpriteKey == 'krug')) {
          other.hp = min(other.maxHp, other.hp + other.maxHp * 0.30);
          other.krugEnraged = true;
          floatingTexts.add(FloatingText(
            text: 'HỒI +30%',
            row: other.visualRow,
            col: other.visualCol,
            color: const Color(0xFFFACC15),
          ));
        }
      }

      // Takedown bonuses: Blue Buff, Gold Collector, Luden's, Challenger/Edgelord dash, Pentakill ramp
      if (attacker != null && attacker.alive) {
        if (attacker.hasBlueBuff) attacker.blueBuffAmpTimer = 8.0;
        if (attacker.hasGoldCollector && _rng.nextDouble() < 0.5) {
          combatBonusGold[attacker.team] = (combatBonusGold[attacker.team] ?? 0) + 1;
          floatingTexts.add(FloatingText(
            text: '+1g',
            row: target.visualRow - 0.15,
            col: target.visualCol,
            color: const Color(0xFFFACC15),
          ));
        }
        if (attacker.hasLudens) {
          final splashDmg = 140.0 + 0.8 * attacker.ap;
          final nearby = units
              .where((e) =>
                  e.alive &&
                  e.team != attacker.team &&
                  HexGrid.hexDistance(target.row, target.col, e.row, e.col) <= 1)
              .toList();
          for (final e in nearby) {
            if (!e.alive) continue;
            _applyDamage(attacker, e, splashDmg, isMagic: true, canCrit: false);
          }
          effects.add(VisualEffect(
            type: VfxType.burst,
            row: target.visualRow,
            col: target.visualCol,
            radiusHex: 1.15,
            color: const Color(0xFFA855F7),
            duration: 0.32,
          ));
        }
        if (TraitMechanics.unitHasMechanic(attacker, 'pentakill', _mechTraitIds) &&
            (_teamMechanics[attacker.team]?['pentakill'] ?? 0) > 0) {
          attacker.pentakillTakedowns++;
        }
        final atkMechs = _teamMechanics[attacker.team] ?? const {};
        if (((atkMechs['challenger'] ?? 0) > 0 &&
                TraitMechanics.unitHasMechanic(attacker, 'challenger', _mechTraitIds)) ||
            ((atkMechs['edgelord'] ?? 0) > 0 &&
                TraitMechanics.unitHasMechanic(attacker, 'edgelord', _mechTraitIds))) {
          attacker.challengerBuffTimer = 2.5;
        }
        // v7.0 On-kill trait reactions (Frost statue, Empress coral, Harvester mana, Immortal, Flora)
        TraitMechanics.applyOnKill(
          attacker: attacker,
          victim: target,
          units: units,
          teamMechs: atkMechs,
          mechTraitIds: _mechTraitIds,
          applyDamage: (atk, tgt, dmg,
                  {required bool isMagic, bool canCrit = false, bool isTrue = false}) =>
              _applyDamage(atk, tgt, dmg,
                  isMagic: isMagic, canCrit: canCrit, isTrue: isTrue),
          healUnit: _healUnit,
          effects: effects,
        );
      }
      // v7.0 On-death trait reactions (Redeemed transfer, Darkin possess, Crowd Diver jump, Emo mana, Bees)
      TraitMechanics.applyOnDeath(
        deadUnit: target,
        units: units,
        teamMechs: tMechs,
        mechTraitIds: _mechTraitIds,
        applyDamage: (atk, tgt, dmg,
                {required bool isMagic, bool canCrit = false, bool isTrue = false}) =>
            _applyDamage(atk, tgt, dmg,
                isMagic: isMagic, canCrit: canCrit, isTrue: isTrue),
        effects: effects,
      );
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
