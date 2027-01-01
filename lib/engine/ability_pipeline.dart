import 'dart:math';
import 'package:flutter/painting.dart';
import '../models/combat_state.dart';
import '../models/set_definition.dart';
import 'hex_grid.dart';

/// Composable multi-effect ability execution pipeline supporting all 1,209
/// champions across 19 TFT seasons (targeting, displacement, mana manipulation,
/// hybrid heals, permanent stacks, transforms, clones, revives & iconic kits).
class AbilityEffectPipeline {
  static const Set<String> registeredCustomHandlers = {
    'blitzcrank_hook',
    'leesin_kick',
    'ksante_knockout',
    'mordekaiser_realm',
    'azir_soldiers',
    'zed_clone',
    'veigar_perm_ap',
    'chogath_feast_hp',
    'heimer_turret_upgrade',
    'sevika_roulette',
    'briar_frenzy_leap',
    'tahm_kench_devour',
    'kassadin_mana_steal',
    'reksai_burrow',
    'elise_spider_form',
    'nidalee_cougar_form',
    'pyke_phantom_stun',
    'urgot_grind',
    'thresh_lantern_pull',
    'sett_showstopper',
    'singed_fling',
    'viego_possess',
    'warwick_hunt',
    'mel_shield_reflect',
    'samira_inferno_trigger',
  };

  /// Selects the primary target based on the champion's authentic [AbilityTargeting].
  static CombatUnit resolvePrimaryTarget({
    required CombatUnit caster,
    required CombatUnit fallback,
    required List<CombatUnit> units,
    AbilityTargeting? targeting,
  }) {
    if (targeting == null || targeting == AbilityTargeting.current) {
      return fallback;
    }
    final enemies = units
        .where((e) => e.alive && e.team != caster.team && !e.isUntargetable)
        .toList();
    final allies = units.where((a) => a.alive && a.team == caster.team).toList();

    switch (targeting) {
      case AbilityTargeting.self:
        return caster;
      case AbilityTargeting.nearest:
        if (enemies.isEmpty) return fallback;
        enemies.sort((a, b) =>
            HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)
                .compareTo(HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)));
        return enemies.first;
      case AbilityTargeting.farthest:
        if (enemies.isEmpty) return fallback;
        enemies.sort((a, b) =>
            HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)
                .compareTo(HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)));
        return enemies.first;
      case AbilityTargeting.lowestHp:
        if (enemies.isEmpty) return fallback;
        enemies.sort((a, b) => a.hp.compareTo(b.hp));
        return enemies.first;
      case AbilityTargeting.highestHp:
        if (enemies.isEmpty) return fallback;
        enemies.sort((a, b) => b.hp.compareTo(a.hp));
        return enemies.first;
      case AbilityTargeting.densestCluster:
        if (enemies.isEmpty) return fallback;
        CombatUnit best = enemies.first;
        int bestCount = -1;
        for (final cand in enemies) {
          final cnt = enemies
              .where((e) => HexGrid.hexDistance(cand.row, cand.col, e.row, e.col) <= 1)
              .length;
          if (cnt > bestCount) {
            bestCount = cnt;
            best = cand;
          }
        }
        return best;
      case AbilityTargeting.lowestHpAlly:
        if (allies.isEmpty) return caster;
        allies.sort((a, b) => (a.hp / max(1.0, a.maxHp))
            .compareTo(b.hp / max(1.0, b.maxHp)));
        return allies.first;
      case AbilityTargeting.randomEnemies:
      case AbilityTargeting.line:
      case AbilityTargeting.current:
        return fallback;
    }
  }

  /// Runs an iconic champion override when [AbilityDefinition.customHandlerKey] is set.
  /// Returns `true` if handled directly (secondary [AbilityEffectSpec]s still execute after!).
  static bool executeCustomHandler({
    required CombatUnit caster,
    required CombatUnit primaryTarget,
    required double power,
    required bool isMagic,
    required bool isTrue,
    required List<CombatUnit> units,
    required void Function(CombatUnit target, int destRow, int destCol,
            {bool preferAway, int fromRow, int fromCol})
        displaceUnit,
    required void Function(CombatUnit caster, CombatUnit target, double dmg,
            {required bool isMagic, bool canCrit, bool isTrue})
        applyDamage,
    void Function(CombatUnit target)? applyAbDebuffs,
    required void Function(CombatUnit caster, CombatUnit target, double amount)
        healUnit,
    required void Function(CombatUnit target, CcType cc, double dur) applyCc,
    required void Function(CombatUnit source, {double hpRatio, double adRatio})
        spawnClone,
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
    required void Function(CombatUnit unit, String statKey, int amount)
        recordPermanentStack,
    required List<VisualEffect> effects,
    required List<FloatingText> floatingTexts,
    required Random rng,
  }) {
    final key = caster.ability.customHandlerKey;
    if (key == null || key.isEmpty) return false;
    final star = caster.starLevel;
    final ccDur = max(1.0, caster.ability.ccDuration);
    void debuff(CombatUnit t) {
      if (applyAbDebuffs != null) applyAbDebuffs(t);
    }

    switch (key) {
      case 'blitzcrank_hook':
      case 'thresh_lantern_pull':
        final target = resolvePrimaryTarget(
          caster: caster,
          fallback: primaryTarget,
          units: units,
          targeting: AbilityTargeting.farthest,
        );
        effects.add(VisualEffect(
          type: VfxType.hookChain,
          row: target.visualRow,
          col: target.visualCol,
          fromRow: caster.visualRow,
          fromCol: caster.visualCol,
          toRow: target.visualRow,
          toCol: target.visualCol,
          radiusHex: 0.65,
          color: caster.accentColor,
          duration: 0.42,
        ));
        if (target.ccImmuneTimer <= 0) {
          displaceUnit(target, caster.row, caster.col);
        }
        applyDamage(caster, target, power, isMagic: true, canCrit: caster.hasSpellCrit);
        applyCc(target, CcType.stun, max(1.5, ccDur));
        debuff(target);
        return true;

      case 'leesin_kick':
      case 'ksante_knockout':
        final targetImmune = primaryTarget.ccImmuneTimer > 0;
        final dr = (primaryTarget.row - caster.row).sign;
        final dc = (primaryTarget.col - caster.col).sign;
        final isEdge = primaryTarget.row <= 0 ||
            primaryTarget.row >= HexGrid.rows - 1 ||
            primaryTarget.col <= 0 ||
            primaryTarget.col >= HexGrid.cols - 1;
        if (targetImmune) {
          if (isEdge) {
            floatingTexts.add(FloatingText(
              text: 'MIỄN KHỐNG CHẾ',
              row: primaryTarget.visualRow - 0.3,
              col: primaryTarget.visualCol,
              color: const Color(0xFF93C5FD),
            ));
          }
          applyDamage(caster, primaryTarget, power, isMagic: isMagic, isTrue: isTrue);
          debuff(primaryTarget);
        } else if (isEdge && caster.cost >= 4 && star >= 3) {
          floatingTexts.add(FloatingText(
            text: 'ĐÁ VĂNG!',
            row: primaryTarget.visualRow - 0.3,
            col: primaryTarget.visualCol,
            color: const Color(0xFFFDE047),
            isBig: true,
          ));
          applyDamage(caster, primaryTarget, primaryTarget.maxHp + primaryTarget.shield + 9999.0,
              isMagic: false, canCrit: false, isTrue: true);
        } else {
          final destR = (primaryTarget.row + dr * 2).clamp(0, HexGrid.rows - 1);
          final destC = (primaryTarget.col + dc * 2).clamp(0, HexGrid.cols - 1);
          displaceUnit(primaryTarget, destR, destC,
              preferAway: true, fromRow: caster.row, fromCol: caster.col);
          applyDamage(caster, primaryTarget, power, isMagic: isMagic, isTrue: isTrue);
          applyCc(primaryTarget, CcType.stun, max(1.5, ccDur));
          debuff(primaryTarget);
        }
        return true;

      case 'mordekaiser_realm':
        caster.shield += max(220.0, caster.ability.shieldPower * (caster.ap / 100.0)) *
            caster.healingShieldMult;
        caster.maxHp += 120.0 * star;
        caster.hp = min(caster.maxHp, caster.hp + 120.0 * star);
        applyDamage(caster, primaryTarget, power, isMagic: true, canCrit: caster.hasSpellCrit);
        primaryTarget.shredTimer = max(primaryTarget.shredTimer, 4.0);
        debuff(primaryTarget);
        return true;

      case 'azir_soldiers':
        final count = star >= 3 ? 2 : 1;
        for (int i = 0; i < count; i++) {
          spawnSummon(
            team: caster.team,
            name: 'Lính Cát',
            spriteKey: 'jade_statue',
            row: primaryTarget.row,
            col: (primaryTarget.col + (i == 0 ? 0 : 1)).clamp(0, HexGrid.cols - 1),
            hp: 340.0 * star,
            ad: 45.0 * star,
            range: 1,
            color: const Color(0xFFF59E0B),
          );
        }
        applyDamage(caster, primaryTarget, power * 0.85, isMagic: true, canCrit: caster.hasSpellCrit);
        debuff(primaryTarget);
        return true;

      case 'zed_clone':
        spawnClone(caster, hpRatio: star >= 3 ? 0.90 : 0.70, adRatio: star >= 3 ? 0.95 : 0.75);
        caster.untargetableTimer = max(caster.untargetableTimer, 0.8);
        applyDamage(caster, primaryTarget, power * 0.8, isMagic: false, canCrit: true);
        debuff(primaryTarget);
        return true;

      case 'veigar_perm_ap':
        final target = resolvePrimaryTarget(
          caster: caster,
          fallback: primaryTarget,
          units: units,
          targeting: AbilityTargeting.lowestHp,
        );
        final wasAlive = target.alive;
        applyDamage(caster, target, power, isMagic: true, canCrit: caster.hasSpellCrit);
        debuff(target);
        if (wasAlive && !target.alive) {
          final apGain = star >= 3 ? 2 : 1;
          caster.ap += apGain;
          caster.permanentApBonus += apGain;
          recordPermanentStack(caster, 'ap', apGain);
        }
        return true;

      case 'chogath_feast_hp':
        final wasAlive = primaryTarget.alive;
        applyDamage(caster, primaryTarget, power, isMagic: true, isTrue: isTrue);
        debuff(primaryTarget);
        if (wasAlive && !primaryTarget.alive) {
          const hpGain = 55;
          caster.maxHp += hpGain;
          caster.hp = min(caster.maxHp, caster.hp + hpGain);
          caster.permanentHpBonus += hpGain;
          recordPermanentStack(caster, 'hp', hpGain);
          caster.modelScale = min(1.5, caster.modelScale + 0.04);
        }
        return true;

      case 'heimer_turret_upgrade':
        spawnSummon(
          team: caster.team,
          name: 'Ụ Súng Nâng Cấp',
          spriteKey: 'turret',
          row: caster.row,
          col: caster.col,
          hp: 450.0 * star,
          ad: 58.0 * star,
          range: 4,
          color: const Color(0xFFFACC15),
        );
        applyDamage(caster, primaryTarget, power * 0.75, isMagic: true);
        debuff(primaryTarget);
        return true;

      case 'sevika_roulette':
        final roll = rng.nextInt(3);
        caster.damageReduction = (caster.damageReduction + 0.25).clamp(0.0, 0.72);
        if (roll == 0) {
          // Punch + knockback
          applyDamage(caster, primaryTarget, power * 1.25, isMagic: false, canCrit: true);
          debuff(primaryTarget);
          displaceUnit(primaryTarget, primaryTarget.row + (caster.team == 0 ? -1 : 1),
              primaryTarget.col, preferAway: true, fromRow: caster.row, fromCol: caster.col);
        } else if (roll == 1) {
          // Flamethrower AoE
          for (final e in units.where((x) =>
              x.alive &&
              x.team != caster.team &&
              HexGrid.hexDistance(primaryTarget.row, primaryTarget.col, x.row, x.col) <= 1)) {
            applyDamage(caster, e, power * 0.85, isMagic: false, canCrit: true);
            debuff(e);
            e.burnTimer = max(e.burnTimer, 4.0);
          }
        } else {
          // Jackpot heal & shield
          caster.shield += caster.maxHp * 0.30 * caster.healingShieldMult;
          healUnit(caster, caster, caster.maxHp * 0.20);
        }
        return true;

      case 'briar_frenzy_leap':
        displaceUnit(caster, primaryTarget.row, primaryTarget.col);
        caster.asBuffAmount = max(caster.asBuffAmount, 0.45);
        caster.asBuffTimer = max(caster.asBuffTimer, 4.0);
        applyDamage(caster, primaryTarget, power, isMagic: false, canCrit: true);
        applyCc(primaryTarget, CcType.stun, max(1.0, ccDur));
        debuff(primaryTarget);
        healUnit(caster, caster, power * 0.30);
        return true;

      case 'tahm_kench_devour':
        applyDamage(caster, primaryTarget, power, isMagic: true);
        applyCc(primaryTarget, CcType.stun, max(1.8, ccDur));
        debuff(primaryTarget);
        caster.shield += caster.maxHp * 0.22 * caster.healingShieldMult;
        return true;

      case 'kassadin_mana_steal':
        final drain = 25.0 * star;
        primaryTarget.mana = max(0.0, primaryTarget.mana - drain);
        caster.shield += (160.0 * star) * caster.healingShieldMult;
        applyDamage(caster, primaryTarget, power * 0.85, isMagic: true);
        debuff(primaryTarget);
        return true;

      case 'reksai_burrow':
        caster.untargetableTimer = max(caster.untargetableTimer, 1.0);
        healUnit(caster, caster, caster.maxHp * 0.22);
        applyDamage(caster, primaryTarget, power, isMagic: isMagic);
        applyCc(primaryTarget, CcType.knockup, max(1.2, ccDur));
        debuff(primaryTarget);
        return true;

      case 'elise_spider_form':
        if (!caster.formTransformed) {
          caster.formTransformed = true;
          caster.lifesteal = (caster.lifesteal + 0.25).clamp(0.0, 0.65);
          caster.modelScale = max(caster.modelScale, 1.2);
        }
        spawnSummon(
          team: caster.team,
          name: 'Nhện Con',
          spriteKey: 'minion_melee',
          row: caster.row,
          col: caster.col,
          hp: 260.0 * star,
          ad: 34.0 * star,
          range: 1,
          color: const Color(0xFF9333EA),
        );
        return true;

      case 'nidalee_cougar_form':
        if (caster.range >= 3) {
          final target = resolvePrimaryTarget(
            caster: caster,
            fallback: primaryTarget,
            units: units,
            targeting: AbilityTargeting.farthest,
          );
          final dist = HexGrid.hexDistance(caster.row, caster.col, target.row, target.col);
          final spearDmg = power * (1.0 + dist * 0.20);
          applyDamage(caster, target, spearDmg, isMagic: true, canCrit: caster.hasSpellCrit);
          debuff(target);
        } else {
          healUnit(caster, caster, power * 0.75);
          if (!caster.formTransformed) {
            caster.formTransformed = true;
            caster.asBuffAmount = max(caster.asBuffAmount, 0.40);
            caster.asBuffTimer = max(caster.asBuffTimer, 6.0);
            caster.modelScale = max(caster.modelScale, 1.18);
          }
        }
        return true;

      case 'pyke_phantom_stun':
        final far = resolvePrimaryTarget(
          caster: caster,
          fallback: primaryTarget,
          units: units,
          targeting: AbilityTargeting.farthest,
        );
        displaceUnit(caster, far.row, far.col);
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            HexGrid.hexDistance(far.row, far.col, x.row, x.col) <= 1)) {
          applyDamage(caster, e, power * 0.80, isMagic: true);
          applyCc(e, CcType.stun, max(1.5, ccDur));
          debuff(e);
        }
        return true;

      case 'urgot_grind':
        applyDamage(caster, primaryTarget, power * 1.15, isMagic: false, isTrue: isTrue);
        debuff(primaryTarget);
        caster.shield += caster.maxHp * 0.16 * caster.healingShieldMult;
        return true;

      case 'sett_showstopper':
        final target = resolvePrimaryTarget(
          caster: caster,
          fallback: primaryTarget,
          units: units,
          targeting: AbilityTargeting.highestHp,
        );
        for (final e in units.where((x) =>
            x.alive &&
            x.team != caster.team &&
            HexGrid.hexDistance(target.row, target.col, x.row, x.col) <= 2)) {
          final isMain = e.uid == target.uid;
          applyDamage(caster, e, isMain ? power : power * 0.55, isMagic: true);
          debuff(e);
          if (isMain) applyCc(e, CcType.knockup, 1.5);
        }
        return true;

      case 'singed_fling':
        final destR = (caster.row + (caster.row - primaryTarget.row).sign)
            .clamp(0, HexGrid.rows - 1);
        final destC = primaryTarget.col;
        if (primaryTarget.ccImmuneTimer <= 0) {
          displaceUnit(primaryTarget, destR, destC);
        }
        applyDamage(caster, primaryTarget, power, isMagic: true);
        applyCc(primaryTarget, CcType.stun, max(1.2, ccDur));
        debuff(primaryTarget);
        return true;

      case 'viego_possess':
        applyDamage(caster, primaryTarget, power, isMagic: true);
        debuff(primaryTarget);
        healUnit(caster, caster, power * 0.28);
        return true;

      case 'warwick_hunt':
        final target = resolvePrimaryTarget(
          caster: caster,
          fallback: primaryTarget,
          units: units,
          targeting: AbilityTargeting.lowestHp,
        );
        displaceUnit(caster, target.row, target.col);
        applyDamage(caster, target, power, isMagic: false, canCrit: true);
        applyCc(target, CcType.stun, max(1.0, ccDur));
        debuff(target);
        healUnit(caster, caster, power * 0.35);
        return true;

      case 'mel_shield_reflect':
        caster.shield += max(260.0, power * 0.7) * caster.healingShieldMult;
        for (final e in units.where((x) => x.alive && x.team != caster.team).take(3)) {
          applyDamage(caster, e, power * 0.75, isMagic: true);
          debuff(e);
        }
        return true;

      case 'samira_inferno_trigger':
        // Authentic TFT Set 4.5 Samira: dash away slightly, become Unstoppable +
        // 100% dodge for 2s, and unleash rapid physical barrage at 3/3/9 enemies
        // within 2.5 hexes — strictly ZERO shield!
        final backR = (caster.row + (caster.row - primaryTarget.row).sign)
            .clamp(0, HexGrid.rows - 1);
        final backC = (caster.col + (caster.col - primaryTarget.col).sign)
            .clamp(0, HexGrid.cols - 1);
        displaceUnit(
          caster,
          backR,
          backC,
          preferAway: true,
          fromRow: primaryTarget.row,
          fromCol: primaryTarget.col,
        );
        caster.ccImmuneTimer = max(caster.ccImmuneTimer, 2.0);
        caster.tempDodgeTimer = max(caster.tempDodgeTimer, 2.0);
        final maxTargets = star >= 3 ? 9 : 3;
        final nearby = units
            .where((x) => x.alive && x.team != caster.team)
            .toList()
          ..sort((a, b) => HexGrid.hexDistance(caster.row, caster.col, a.row, a.col)
              .compareTo(HexGrid.hexDistance(caster.row, caster.col, b.row, b.col)));
        final picked = nearby
            .where((x) => HexGrid.hexDistance(caster.row, caster.col, x.row, x.col) <= 3)
            .take(maxTargets)
            .toList();
        if (picked.isEmpty && primaryTarget.alive) picked.add(primaryTarget);
        final shots = star >= 3 ? 5 : 3;
        final perShot = (power * 0.55 + caster.ad * 0.45) / (shots == 5 ? 1.5 : 1.0);
        for (final t in picked) {
          for (int s = 0; s < shots && t.alive; s++) {
            applyDamage(caster, t, perShot, isMagic: false, canCrit: true);
          }
          if (t.alive) debuff(t);
        }
        effects.add(VisualEffect(
          type: VfxType.burst,
          row: caster.visualRow,
          col: caster.visualCol,
          radiusHex: star >= 3 ? 2.8 : 2.1,
          color: const Color(0xFFEF4444),
          secondaryColor: const Color(0xFFFDE047),
          duration: 0.45,
        ));
        floatingTexts.add(FloatingText(
          text: 'HỎA NGỤC!',
          row: caster.visualRow - 0.35,
          col: caster.visualCol,
          color: const Color(0xFFF97316),
          isBig: true,
        ));
        return true;

      default:
        return false;
    }
  }

  /// Executes all secondary composable [AbilityEffectSpec]s attached to [caster.ability].
  static void executeSecondaryEffects({
    required CombatUnit caster,
    required CombatUnit primaryTarget,
    required double power,
    required List<CombatUnit> units,
    required void Function(CombatUnit target, int destRow, int destCol,
            {bool preferAway, int fromRow, int fromCol})
        displaceUnit,
    required void Function(CombatUnit caster, CombatUnit target, double dmg,
            {required bool isMagic, bool canCrit, bool isTrue})
        applyDamage,
    required void Function(CombatUnit caster, CombatUnit target, double amount)
        healUnit,
    required void Function(CombatUnit target, CcType cc, double dur) applyCc,
    required void Function(CombatUnit source, {double hpRatio, double adRatio})
        spawnClone,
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
    required void Function(CombatUnit unit, String statKey, int amount)
        recordPermanentStack,
    required List<VisualEffect> effects,
    Set<AbilityEffectType> skipEffectTypes = const {},
  }) {
    final specs = caster.ability.effects;
    if (specs.isEmpty) return;

    final star = caster.starLevel;
    final apScale = caster.ap / 100.0;

    for (final eff in specs) {
      if (skipEffectTypes.contains(eff.type)) continue;
      if (caster.isMageDoubleCast &&
          (eff.type == AbilityEffectType.permanentStack ||
              eff.type == AbilityEffectType.revive ||
              eff.type == AbilityEffectType.transform)) {
        continue;
      }
      switch (eff.type) {
        case AbilityEffectType.pull:
          final pullTarget = eff.targetMode == 'farthest'
              ? resolvePrimaryTarget(
                  caster: caster,
                  fallback: primaryTarget,
                  units: units,
                  targeting: AbilityTargeting.farthest,
                )
              : primaryTarget;
          if (pullTarget.alive &&
              pullTarget.team != caster.team &&
              pullTarget.ccImmuneTimer <= 0) {
            effects.add(VisualEffect(
              type: VfxType.hookChain,
              row: pullTarget.visualRow,
              col: pullTarget.visualCol,
              fromRow: caster.visualRow,
              fromCol: caster.visualCol,
              toRow: pullTarget.visualRow,
              toCol: pullTarget.visualCol,
              radiusHex: 0.55,
              color: caster.accentColor,
              duration: 0.36,
            ));
            displaceUnit(pullTarget, caster.row, caster.col);
            if (eff.duration > 0) applyCc(pullTarget, CcType.stun, eff.duration);
          }

        case AbilityEffectType.push:
        case AbilityEffectType.throwUnit:
          if (primaryTarget.alive &&
              primaryTarget.team != caster.team &&
              primaryTarget.ccImmuneTimer <= 0) {
            final dr = (primaryTarget.row - caster.row).sign;
            final dc = (primaryTarget.col - caster.col).sign;
            final dist = eff.radius.clamp(1, 2);
            final destR = (primaryTarget.row + dr * dist).clamp(0, HexGrid.rows - 1);
            final destC = (primaryTarget.col + dc * dist).clamp(0, HexGrid.cols - 1);
            displaceUnit(primaryTarget, destR, destC,
                preferAway: true, fromRow: caster.row, fromCol: caster.col);
            if (eff.duration > 0) applyCc(primaryTarget, CcType.knockup, eff.duration);
          }

        case AbilityEffectType.manaDrain:
          final drain = eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.45);
          if (primaryTarget.alive && primaryTarget.team != caster.team) {
            final actual = min(primaryTarget.mana, max(10.0, drain));
            primaryTarget.mana -= actual;
            if (eff.ratio > 0) {
              caster.mana = min(caster.maxMana, caster.mana + actual * eff.ratio);
            }
          }

        case AbilityEffectType.manaGrant:
          final grant = max(10.0, eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.3));
          if (eff.targetMode == 'ally') {
            final allies = units
                .where((a) => a.alive && a.team == caster.team && a.uid != caster.uid)
                .toList()
              ..sort((a, b) => a.mana.compareTo(b.mana));
            for (final a in allies.take(max(1, eff.count))) {
              a.mana = min(a.maxMana, a.mana + grant);
            }
          } else {
            caster.mana = min(caster.maxMana, caster.mana + grant);
          }

        case AbilityEffectType.manaRefundOnKill:
          if (!primaryTarget.alive && caster.alive) {
            final pct = eff.ratio > 0 ? eff.ratio : 0.45;
            caster.mana = min(caster.maxMana, caster.mana + caster.maxMana * pct);
          }

        case AbilityEffectType.selfHeal:
          final flat = eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.5) * apScale;
          final pctHp = caster.maxHp * (eff.ratio > 0 ? eff.ratio : 0.0);
          final amt = max(flat, 0.0) + pctHp;
          if (amt > 0) {
            healUnit(caster, caster, amt);
          } else {
            healUnit(caster, caster, max(50.0, power * 0.28));
          }

        case AbilityEffectType.allyHeal:
          final allies = units
              .where((a) => a.alive && a.team == caster.team)
              .toList()
            ..sort((a, b) => (a.hp / max(1.0, a.maxHp))
                .compareTo(b.hp / max(1.0, b.maxHp)));
          final amt = eff.value > 0
              ? eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.5) * apScale
              : max(60.0, power * 0.32);
          for (final a in allies.take(max(1, eff.count))) {
            healUnit(caster, a, amt);
          }

        case AbilityEffectType.shield:
          if (caster.ability.type != AbilityType.shieldBuff) {
            final amt = (eff.value > 0
                    ? eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.45) * apScale
                    : caster.maxHp * (eff.ratio > 0 ? eff.ratio : 0.18)) *
                caster.healingShieldMult;
            caster.shield += max(60.0, amt);
          }

        case AbilityEffectType.permanentStack:
          if (eff.targetMode != 'always' && primaryTarget.alive) break;
          final stat = eff.statKey ?? 'ap';
          final rawInc = max(1, eff.value.round());
          final inc = stat == 'hp' ? min(rawInc, 40) : min(rawInc, 3);
          if (stat == 'hp') {
            caster.maxHp += inc;
            caster.hp = min(caster.maxHp, caster.hp + inc);
            caster.permanentHpBonus += inc;
          } else if (stat == 'ad') {
            caster.ad += inc;
            caster.permanentAdBonus += inc;
          } else {
            caster.ap += inc;
            caster.permanentApBonus += inc;
          }
          recordPermanentStack(caster, stat, inc);

        case AbilityEffectType.transform:
          if (!caster.formTransformed) {
            caster.formTransformed = true;
            final hpAdd = eff.value > 0 ? eff.value : caster.maxHp * 0.22;
            caster.maxHp += hpAdd;
            caster.hp = min(caster.maxHp, caster.hp + hpAdd);
            caster.displayHp = caster.hp;
            caster.modelScale = max(caster.modelScale, 1.22);
            caster.asBuffAmount = max(caster.asBuffAmount, 0.20);
            caster.asBuffTimer = max(caster.asBuffTimer, 6.0);
          }

        case AbilityEffectType.untargetable:
          caster.untargetableTimer =
              max(caster.untargetableTimer, eff.duration > 0 ? eff.duration : 0.9);

        case AbilityEffectType.clone:
          spawnClone(
            caster,
            hpRatio: eff.ratio > 0 ? eff.ratio : 0.65,
            adRatio: eff.ratio > 0 ? eff.ratio : 0.65,
          );

        case AbilityEffectType.revive:
          if (!caster.reviverUsed) {
            caster.hasRevive = true;
          }

        case AbilityEffectType.summon:
          if (caster.ability.type != AbilityType.summonUnit) {
            spawnSummon(
              team: caster.team,
              name: 'Sinh Vật Triệu Hồi',
              spriteKey: eff.summonKey ?? 'minion_melee',
              row: caster.row,
              col: caster.col,
              hp: 260.0 * star,
              ad: 30.0 * star,
              range: 1,
              color: caster.accentColor,
            );
          }

        case AbilityEffectType.execute:
          final threshold = eff.ratio > 0 ? eff.ratio : 0.15;
          caster.executeThreshold = max(caster.executeThreshold, threshold);
          if (primaryTarget.alive &&
              primaryTarget.hp <= primaryTarget.maxHp * threshold) {
            applyDamage(caster, primaryTarget, primaryTarget.hp + primaryTarget.shield + 999.0,
                isMagic: false, canCrit: false, isTrue: true);
          }

        case AbilityEffectType.buffAs:
          final amt = eff.ratio > 0 ? eff.ratio : 0.25;
          caster.asBuffAmount = max(caster.asBuffAmount, amt);
          caster.asBuffTimer = max(caster.asBuffTimer, eff.duration > 0 ? eff.duration : 4.0);

        case AbilityEffectType.buffStats:
          final bonus = eff.value > 0 ? eff.value : 20.0;
          caster.armor += bonus;
          caster.mr += bonus;

        case AbilityEffectType.debuffResists:
          if (primaryTarget.alive) {
            primaryTarget.sunderTimer = max(primaryTarget.sunderTimer, 4.0);
            primaryTarget.shredTimer = max(primaryTarget.shredTimer, 4.0);
          }

        case AbilityEffectType.burnWound:
          if (primaryTarget.alive) {
            primaryTarget.burnTimer = max(primaryTarget.burnTimer, 4.0);
            primaryTarget.woundTimer = max(primaryTarget.woundTimer, 4.0);
          }

        case AbilityEffectType.dashToTarget:
          displaceUnit(caster, primaryTarget.row, primaryTarget.col);

        case AbilityEffectType.blinkBackline:
          final far = resolvePrimaryTarget(
            caster: caster,
            fallback: primaryTarget,
            units: units,
            targeting: AbilityTargeting.farthest,
          );
          displaceUnit(caster, far.row, far.col);

        case AbilityEffectType.cc:
          if (primaryTarget.alive && eff.ccType != CcType.none) {
            applyCc(primaryTarget, eff.ccType, eff.duration > 0 ? eff.duration : 1.2);
          }

        case AbilityEffectType.damage:
          if (primaryTarget.alive && eff.value > 0) {
            applyDamage(
              caster,
              primaryTarget,
              eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.5) * apScale,
              isMagic: eff.isMagic,
              isTrue: eff.isTrueDamage,
            );
          }

        case AbilityEffectType.dotDamage:
          if (primaryTarget.alive && primaryTarget.team != caster.team) {
            final dur = eff.duration > 0 ? eff.duration : 5.0;
            final totalDmg = eff.starValues != null && eff.starValues!.isNotEmpty
                ? eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.5) *
                    (eff.isMagic ? apScale : 1.0)
                : (eff.value > 0 ? eff.value * (eff.isMagic ? apScale : 1.0) : power);
            final newDps = totalDmg / dur;
            primaryTarget.dotTimer = max(primaryTarget.dotTimer, dur);
            primaryTarget.dotDps = max(primaryTarget.dotDps, newDps);
            primaryTarget.dotIsMagic = eff.isMagic;
            primaryTarget.dotSourceId = caster.uid;
            if (eff.ccType != CcType.none) {
              applyCc(primaryTarget, eff.ccType, dur);
            }
          }

        case AbilityEffectType.damageReductionBuff:
          final dr = eff.ratio > 0 ? eff.ratio.clamp(0.05, 0.85) : 0.35;
          final dur = eff.duration > 0 ? eff.duration : 4.0;
          caster.tempDrAmount = max(caster.tempDrAmount, dr);
          caster.tempDrTimer = max(caster.tempDrTimer, dur);

        case AbilityEffectType.allyShield:
          if (caster.ability.type != AbilityType.shieldBuff) {
            final allies = units
                .where((a) => a.alive && a.team == caster.team)
                .toList()
              ..sort((a, b) => (a.hp / max(1.0, a.maxHp))
                  .compareTo(b.hp / max(1.0, b.maxHp)));
            final baseAmt = eff.starValues != null && eff.starValues!.isNotEmpty
                ? eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.35) * apScale
                : (eff.value > 0
                    ? eff.value * (1.0 + (star - 1) * 0.35) * apScale
                    : caster.maxHp * (eff.ratio > 0 ? eff.ratio : 0.18));
            final cnt = max(1, eff.count);
            for (final a in allies.take(cnt)) {
              a.shield += max(60.0, baseAmt) * a.healingShieldMult;
            }
          }

        case AbilityEffectType.allyMaxHpBuff:
          final allies = units
              .where((a) => a.alive && a.team == caster.team && !a.isSummon)
              .toList()
            ..sort((a, b) => (a.hp / max(1.0, a.maxHp))
                .compareTo(b.hp / max(1.0, b.maxHp)));
          final hpBonus = eff.starValues != null && eff.starValues!.isNotEmpty
              ? eff.valueForStar(star, fallbackScale: 1.0 + (star - 1) * 0.5) * apScale
              : (eff.value > 0
                  ? eff.value * (1.0 + (star - 1) * 0.5) * apScale
                  : 350.0 * star);
          for (final a in allies.take(max(1, eff.count))) {
            a.maxHp += hpBonus;
            a.hp = min(a.maxHp, a.hp + hpBonus);
            a.displayHp = a.hp;
            a.modelScale = max(a.modelScale, 1.24);
          }

        case AbilityEffectType.ccImmune:
          final dur = eff.duration > 0 ? eff.duration : 5.0;
          caster.ccImmuneTimer = max(caster.ccImmuneTimer, dur);
          caster.stunTimer = 0;
          caster.freezeTimer = 0;
          caster.knockupTimer = 0;
          caster.disarmTimer = 0;

        case AbilityEffectType.invulnerableParry:
          final dur = eff.duration > 0 ? eff.duration : 1.5;
          caster.invulnTimer = max(caster.invulnTimer, dur);
          caster.ccImmuneTimer = max(caster.ccImmuneTimer, dur);

        case AbilityEffectType.allyRevive:
          final allies = units
              .where((a) =>
                  a.alive &&
                  a.team == caster.team &&
                  !a.isSummon &&
                  a.uid != caster.uid &&
                  !a.hasRevive &&
                  !a.reviveUsed)
              .toList()
            ..sort((a, b) => (a.hp / max(1.0, a.maxHp))
                .compareTo(b.hp / max(1.0, b.maxHp)));
          final cnt = star >= 3 && caster.cost >= 5
              ? allies.length
              : max(1, eff.count + (star >= 2 ? 1 : 0));
          for (final a in allies.take(cnt)) {
            a.hasRevive = true;
          }

        case AbilityEffectType.allyBuffStats:
          final allies = units
              .where((a) => a.alive && a.team == caster.team && !a.isSummon)
              .toList()
            ..sort((a, b) => (a.hp / max(1.0, a.maxHp))
                .compareTo(b.hp / max(1.0, b.maxHp)));
          final stat = eff.statKey ?? 'as';
          final dur = eff.duration > 0 ? eff.duration : 4.0;
          final cnt = max(1, eff.count);
          for (final a in allies.take(cnt)) {
            if (stat == 'ad') {
              final bonusAd = eff.value > 0 ? eff.value : 20.0;
              a.ad += bonusAd;
            } else if (stat == 'ap') {
              final bonusAp = eff.value > 0 ? eff.value : 20.0;
              a.ap += bonusAp;
            } else if (stat == 'armor') {
              final bonusAr = eff.value > 0 ? eff.value : 25.0;
              a.armor += bonusAr;
              a.mr += bonusAr;
            } else {
              final amt = eff.ratio > 0 ? eff.ratio : 0.25;
              a.asBuffAmount = max(a.asBuffAmount, amt);
              a.asBuffTimer = max(a.asBuffTimer, dur);
            }
          }
      }
    }
  }
}
