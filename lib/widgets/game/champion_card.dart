import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../../data/items_data.dart';
import '../../engine/combat_engine.dart';
import '../../engine/shop_manager.dart';
import '../../engine/synergy_calculator.dart';
import '../../engine/unit_stat_calculator.dart';
import '../../models/combat_state.dart';
import '../../models/item.dart';
import '../../models/player_state.dart';
import '../../models/set_definition.dart';
import '../../models/unit_instance.dart';
import '../pixel_widgets.dart';
import 'trait_icon.dart';

/// Returns 3 recommended Best-In-Slot (BIS) completed item IDs tailored to [champ]'s role.
List<String> recommendedItemsFor(ChampionDefinition champ) {
  final isMagic = champ.ability.isMagic;
  final isMelee = champ.range <= 1;
  final isTank = isMelee &&
      (champ.hp >= 760 ||
          champ.ability.type == AbilityType.shieldBuff ||
          champ.ability.type == AbilityType.knockupSlam ||
          champ.traits.any((t) =>
              t.contains('knight') ||
              t.contains('brawler') ||
              t.contains('bruiser') ||
              t.contains('vanguard') ||
              t.contains('warden') ||
              t.contains('guardian') ||
              t.contains('bastion') ||
              t.contains('sentinel') ||
              t.contains('defender') ||
              t.contains('heavyweight') ||
              t.contains('juggernaut')));
  final isAssassin = champ.ability.type == AbilityType.assassinStrike ||
      champ.traits.any((t) =>
          t.contains('assassin') ||
          t.contains('infiltrator') ||
          t.contains('shade') ||
          t.contains('rogue'));
  final isMarksman = champ.range >= 3 && !isMagic;

  if (isTank) {
    return const ['warmogs', 'gargoyle', 'dragons_claw'];
  }
  if (isAssassin) {
    return isMagic
        ? const ['jeweled_gauntlet', 'hand_of_justice', 'edge_of_night']
        : const ['infinity_edge', 'edge_of_night', 'hand_of_justice'];
  }
  if (isMarksman) {
    final usesFastAuto = champ.attackSpeed >= 0.78 ||
        champ.traits.any((t) =>
            t.contains('ranger') ||
            t.contains('duelist') ||
            t.contains('rapidfire') ||
            t.contains('swiftshot') ||
            t.contains('quickstriker'));
    return usesFastAuto
        ? const ['guinsoo', 'last_whisper', 'infinity_edge']
        : const ['infinity_edge', 'last_whisper', 'spear_shojin'];
  }
  if (isMagic) {
    final isLowMana = champ.maxMana <= 55;
    return [
      isLowMana ? 'blue_buff' : 'spear_shojin',
      'jeweled_gauntlet',
      champ.ability.type == AbilityType.healTeam ? 'archangels' : 'rabadons',
    ];
  }
  // Melee AD fighter / bruiser
  return const ['bloodthirster', 'titans_resolve', 'steraks_gage'];
}

String? _liveItemStackLabel(CombatUnit live, String itemId) {
  return switch (itemId) {
    'titans_resolve' => '${live.titanStacks}/25',
    'guinsoo' => '×${live.guinsooStacks}',
    'archangels' => '×${live.archangelStacks} (+${live.archangelStacks * 30} AP)',
    'gargoyle' => '${live.gargoyleTargetCount} mục tiêu',
    'quicksilver' => live.ccImmuneTimer > 0
        ? 'Miễn CC ${live.ccImmuneTimer.ceil()}s'
        : '+${live.qssStacks * 4}% TĐ',
    'statikk_shiv' => '${live.statikkCounter}/3',
    _ => null,
  };
}

String _abilityTypeLabel(AbilityDefinition ab) {
  return switch (ab.type) {
    AbilityType.singleNuke => 'Đơn mục tiêu',
    AbilityType.aoeBlast => 'Diện rộng (${ab.radius} ô)',
    AbilityType.lineShot => 'Xuyên thẳng',
    AbilityType.shieldBuff => 'Tạo khiên & Phản công',
    AbilityType.healTeam => 'Hồi máu đồng đội',
    AbilityType.assassinStrike => 'Ám sát',
    AbilityType.multiShot => 'Đa mục tiêu',
    AbilityType.spinWhirlwind => 'Xoay diện rộng (${ab.radius} ô)',
    AbilityType.laserBeam => 'Tia laser xuyên phá',
    AbilityType.meteorStrike => 'Thiên thạch diện rộng (${ab.radius} ô)',
    AbilityType.knockupSlam => 'Nện hất tung',
    AbilityType.dashStrike => 'Lướt chém',
    AbilityType.chainLightning => 'Sét dây chuyền',
    AbilityType.summonUnit => 'Triệu hồi',
    AbilityType.empowerBuff => 'Cường hóa',
    AbilityType.executeStrike => 'Kết liễu',
  };
}

String? _threeStarUltimateDesc(ChampionDefinition champ) {
  if (champ.cost >= 5 &&
      champ.ability.signatureKey == 'leeSinKick') {
    return 'Đá văng ngay mục tiêu khỏi sàn đấu + sóng xung kích choáng 2 ô (kẻ địch ở rìa cũng bị đá văng)!';
  }
  return null;
}

Color _starBadgeColor(int star) => switch (star) {
      4 => PixelTheme.cyan,
      3 => PixelTheme.gold,
      2 => const Color(0xFFE2E8F0),
      _ => const Color(0xFFD97706),
    };

/// Shared TFT-style champion detail dialog opened from:
/// - clicking a unit on the board or bench (full actions)
/// - clicking a living unit on EITHER team during combat (live stats + stacks)
/// - clicking a champion inside the Trait Detail popup (read-only preview)
void showChampionDetailDialog({
  required BuildContext context,
  required SetDefinition set,
  required ChampionDefinition champion,
  UnitInstance? unit,
  CombatUnit? liveUnit,
  Listenable? liveListenable,
  PlayerState? player,
  SynergyResult? synergies,
  List<List<int>> spotlightHexes = const [],
  String? elementalHexType,
  List<String> bagItemIds = const [],
  List<String> collabChampionIds = const [],
  bool readOnly = true,
  int duplicators = 0,
  int removers = 0,
  int reforgers = 0,
  bool canSell = false,
  bool canModifyItems = false,
  VoidCallback? onDuplicate,
  VoidCallback? onRemoveItems,
  VoidCallback? onReforgeItems,
  void Function(int itemIndex)? onUnequipItem,
  VoidCallback? onUnequipAllItems,
  bool Function(String itemId, int bagIndex)? onEquipBagItem,
  VoidCallback? onSell,
  void Function(TraitDefinition trait)? onTraitTap,
}) {
  showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setModalState) {
        Widget buildContent() {
          final starLevel = liveUnit?.starLevel ?? unit?.starLevel ?? 1;
          final costColor = PixelTheme.costColor(champion.shopTier);
          final sellPrice =
              unit != null ? ShopManager.sellValue(unit, set) : champion.cost;
          final traitIds = liveUnit != null
              ? liveUnit.traits
              : unit != null
                  ? SynergyCalculator.effectiveTraitsOf(
                      unit,
                      set,
                      collabChampionIds: collabChampionIds,
                    )
                  : champion.traits;
          final itemIds = liveUnit != null
              ? liveUnit.itemIds
              : (unit?.itemIds ?? const <String>[]);
          final isChosen = liveUnit?.isChosen ?? unit?.isChosen ?? false;

          final breakdown = liveUnit != null
              ? UnitStatCalculator.fromLiveCombatUnit(liveUnit, champion, set)
              : UnitStatCalculator.calculate(
                  champion: champion,
                  set: set,
                  unit: unit,
                  player: player,
                  synergies: synergies,
                  augmentBonus: UnitStatCalculator.augmentBonusFor(player),
                  spotlightHexes: spotlightHexes,
                  elementalHexType: elementalHexType,
                  collabChampionIds: collabChampionIds,
                );

          final displayMana = liveUnit != null
              ? '${liveUnit.mana.round()}/${liveUnit.maxMana.round()}'
              : '${breakdown.startMana.total.round()}/${breakdown.maxMana.total.round()}';
          final apRatio = breakdown.ap.total / 100.0;
          final adRatio = (breakdown.ad.total / max(30.0, breakdown.ad.base)).clamp(0.5, 4.0);
          final ab = champion.ability;
          final show4Star = starLevel >= 4;
          final starsToShow = show4Star ? const [1, 2, 3, 4] : const [1, 2, 3];
          final dmgTypeLabel = ab.isTrueDamage
              ? 'Chuẩn'
              : (ab.isMagic ? 'Phép' : 'Vật lý');
          final dmgTypeColor = ab.isTrueDamage
              ? Colors.white
              : (ab.isMagic ? PixelTheme.cyan : const Color(0xFFFB923C));

          final bisIds = recommendedItemsFor(champion);

          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 510, maxHeight: 500),
              child: Container(
                decoration: PixelTheme.raised25D(
                  base: PixelTheme.panel,
                  borderColor: starLevel >= 4 ? PixelTheme.cyan : costColor,
                  borderWidth: starLevel >= 4 ? 2.6 : 2.2,
                  radius: 12,
                  depth: 5.5,
                  glowColor: starLevel >= 4 ? PixelTheme.cyan : (isChosen ? PixelTheme.gold : null),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Flexible(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(13, 13, 13, 8),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(3),
                          decoration: PixelTheme.raised25D(
                            base: PixelTheme.bg,
                            borderColor: costColor,
                            borderWidth: 2,
                            radius: 8,
                            depth: 3.0,
                          ),
                          child: Stack(
                            children: [
                              PixelUnitIcon(champion: champion, size: 64),
                              Positioned(
                                right: 2,
                                bottom: 2,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 5, vertical: 1),
                                  decoration: BoxDecoration(
                                    color: const Color(0xDD0A0E17),
                                    borderRadius: BorderRadius.circular(4),
                                    border:
                                        Border.all(color: costColor, width: 1),
                                  ),
                                  child: Text(
                                    '${champion.cost}g',
                                    style: const TextStyle(
                                      color: PixelTheme.gold,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 2,
                                children: [
                                  Text(
                                    champion.name,
                                    style: TextStyle(
                                      color: isChosen
                                          ? PixelTheme.gold
                                          : PixelTheme.textPrimary,
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  if (unit != null || liveUnit != null)
                                    Text(
                                      '★' * starLevel,
                                      style: TextStyle(
                                        color: _starBadgeColor(starLevel),
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  if (liveUnit != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 1.5),
                                      decoration: BoxDecoration(
                                        color: liveUnit.isPvE
                                            ? const Color(0x33F59E0B)
                                            : liveUnit.team == 0
                                                ? const Color(0x3322C55E)
                                                : const Color(0x33EF4444),
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: liveUnit.isPvE
                                              ? PixelTheme.gold
                                              : liveUnit.team == 0
                                                  ? PixelTheme.green
                                                  : PixelTheme.red,
                                          width: 1,
                                        ),
                                      ),
                                      child: Text(
                                        liveUnit.isPvE
                                            ? 'QUÁI PvE'
                                            : (liveUnit.team == 0
                                                ? 'ĐỘI BẠN'
                                                : 'ĐỐI PHƯƠNG'),
                                        style: TextStyle(
                                          color: liveUnit.isPvE
                                              ? PixelTheme.gold
                                              : liveUnit.team == 0
                                                  ? PixelTheme.green
                                                  : const Color(0xFFFCA5A5),
                                          fontSize: 8.8,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  if (isChosen)
                                    Text(
                                      set.mechanic == SetMechanic.headliner
                                          ? '[SIÊU SAO]'
                                          : '[TINH ANH]',
                                      style: const TextStyle(
                                        color: PixelTheme.gold,
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                ],
                              ),
                              if (liveUnit != null) ...[
                                const SizedBox(height: 5),
                                // Live HP / Shield / Mana bars in combat
                                _liveBar(
                                  label:
                                      'HP ${liveUnit.hp.round()}/${liveUnit.maxHp.round()}${liveUnit.shield > 1 ? ' (+${liveUnit.shield.round()} K)' : ''}',
                                  ratio: liveUnit.hp /
                                      (liveUnit.maxHp > 0 ? liveUnit.maxHp : 1),
                                  shieldRatio: liveUnit.shield /
                                      (liveUnit.maxHp > 0 ? liveUnit.maxHp : 1),
                                  color: liveUnit.team == 0
                                      ? PixelTheme.green
                                      : PixelTheme.red,
                                ),
                                const SizedBox(height: 3),
                                _liveBar(
                                  label: 'Mana $displayMana',
                                  ratio: liveUnit.mana /
                                      (liveUnit.maxMana > 0
                                          ? liveUnit.maxMana
                                          : 1),
                                  color: PixelTheme.cyan,
                                  height: 9,
                                ),
                              ],
                              if (unit?.isChosen == true &&
                                  (unit!.chosenStatType != null ||
                                      unit.headlinerEffectDesc != null)) ...[
                                const SizedBox(height: 3),
                                Text(
                                  unit.headlinerEffectDesc ??
                                      'Thưởng Tinh Anh: ${ShopManager.chosenStatLabel(unit.chosenStatType)}',
                                  style: const TextStyle(
                                    color: PixelTheme.gold,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 5),
                              Wrap(
                                spacing: 5,
                                runSpacing: 4,
                                children: [
                                  for (final tid in traitIds)
                                    if (set.getTrait(tid) != null)
                                      InkWell(
                                        onTap: onTraitTap == null
                                            ? null
                                            : () {
                                                Navigator.of(ctx).pop();
                                                onTraitTap(set.getTrait(tid)!);
                                              },
                                        borderRadius: BorderRadius.circular(5),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 2.5),
                                          decoration: BoxDecoration(
                                            color: set
                                                .getTrait(tid)!
                                                .color
                                                .withValues(alpha: 0.18),
                                            borderRadius:
                                                BorderRadius.circular(5),
                                            border: Border.all(
                                              color: set
                                                  .getTrait(tid)!
                                                  .color
                                                  .withValues(alpha: 0.65),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              TraitIcon(
                                                trait: set.getTrait(tid)!,
                                                size: 13,
                                              ),
                                              const SizedBox(width: 4),
                                              Text(
                                                '${set.getTrait(tid)!.name}${unit?.bonusTraitId == tid ? ' (+1)' : ''}',
                                                style: TextStyle(
                                                  color:
                                                      set.getTrait(tid)!.color,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          onPressed: () => Navigator.of(ctx).pop(),
                          icon: const Icon(Icons.close, color: Colors.white70),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Full stat pills with tabular figures & (+Item) emerald breakdown
                    Wrap(
                      spacing: 5,
                      runSpacing: 5,
                      children: [
                        _statPill(
                          'HP',
                          '${breakdown.maxHp.total.round()}',
                          PixelTheme.green,
                          bonusText: breakdown.maxHp.hasItemBonus
                              ? '+${breakdown.maxHp.itemBonus.round()}'
                              : null,
                        ),
                        _statPill(
                          'SMCK',
                          '${breakdown.ad.total.round()}',
                          const Color(0xFFFB923C),
                          bonusText: breakdown.ad.hasItemBonus
                              ? '+${breakdown.ad.itemBonus.round()}'
                              : null,
                        ),
                        _statPill(
                          'SMPT',
                          '${breakdown.ap.total.round()}%',
                          PixelTheme.purple,
                          bonusText: breakdown.ap.hasItemBonus
                              ? '+${breakdown.ap.itemBonus.round()}%'
                              : null,
                        ),
                        _statPill(
                          'Giáp',
                          '${breakdown.armor.total.round()}',
                          const Color(0xFFCBD5E1),
                          bonusText: breakdown.armor.hasItemBonus
                              ? '+${breakdown.armor.itemBonus.round()}'
                              : null,
                        ),
                        _statPill(
                          'KP',
                          '${breakdown.mr.total.round()}',
                          const Color(0xFF2DD4BF),
                          bonusText: breakdown.mr.hasItemBonus
                              ? '+${breakdown.mr.itemBonus.round()}'
                              : null,
                        ),
                        _statPill(
                          'TĐ',
                          breakdown.attackSpeed.total.toStringAsFixed(2),
                          PixelTheme.gold,
                          bonusText: breakdown.attackSpeed.hasItemBonus
                              ? '+${breakdown.attackSpeed.itemBonus.toStringAsFixed(2)}'
                              : null,
                        ),
                        _statPill(
                          'Tầm',
                          '${breakdown.range}',
                          PixelTheme.cyan,
                          bonusText: breakdown.range > champion.range
                              ? '+${breakdown.range - champion.range}'
                              : null,
                        ),
                        if (liveUnit == null)
                          _statPill(
                            'Mana',
                            displayMana,
                            const Color(0xFF60A5FA),
                            bonusText: breakdown.startMana.hasItemBonus
                                ? '+${breakdown.startMana.itemBonus.round()}'
                                : (breakdown.maxMana.hasItemBonus
                                    ? '${breakdown.maxMana.itemBonus.round()}'
                                    : null),
                          ),
                        _statPill(
                          'CM',
                          '${(breakdown.critChance.total * 100).round()}%',
                          const Color(0xFFFBBF24),
                          bonusText: breakdown.critChance.hasItemBonus
                              ? '+${(breakdown.critChance.itemBonus * 100).round()}%'
                              : null,
                        ),
                        if (breakdown.critMultiplier.total > 1.405 ||
                            breakdown.hasSpellCrit)
                          _statPill(
                            'STCM',
                            '${(breakdown.critMultiplier.total * 100).round()}%',
                            const Color(0xFFF59E0B),
                            bonusText: breakdown.critMultiplier.hasItemBonus
                                ? '+${(breakdown.critMultiplier.itemBonus * 100).round()}%'
                                : null,
                          ),
                        if (breakdown.omnivamp.total > 0.005)
                          _statPill(
                            'HM',
                            '${(breakdown.omnivamp.total * 100).round()}%',
                            const Color(0xFFF87171),
                            bonusText: breakdown.omnivamp.hasItemBonus
                                ? '+${(breakdown.omnivamp.itemBonus * 100).round()}%'
                                : null,
                          ),
                        if (breakdown.damageAmp.total > 0.005)
                          _statPill(
                            'KĐST',
                            '+${(breakdown.damageAmp.total * 100).round()}%',
                            const Color(0xFFF472B6),
                            bonusText: breakdown.damageAmp.hasItemBonus
                                ? '+${(breakdown.damageAmp.itemBonus * 100).round()}%'
                                : null,
                          ),
                        if (breakdown.damageReduction.total > 0.005)
                          _statPill(
                            'Giảm ST',
                            '${(breakdown.damageReduction.total * 100).round()}%',
                            const Color(0xFF94A3B8),
                            bonusText: breakdown.damageReduction.hasItemBonus
                                ? '+${(breakdown.damageReduction.itemBonus * 100).round()}%'
                                : null,
                          ),
                        if (champion.isDragon)
                          _statPill('Ô', '2 ô', PixelTheme.purple),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Detailed Ability Box with 1★ / 2★ / 3★ (and 4★ ONLY when unit is 4★!)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(9),
                      decoration: BoxDecoration(
                        color: PixelTheme.bg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: PixelTheme.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Kỹ năng: ${ab.name}',
                                style: const TextStyle(
                                  color: PixelTheme.gold,
                                  fontSize: 12.2,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              _tagPill(dmgTypeLabel, dmgTypeColor),
                              _tagPill(_abilityTypeLabel(ab), PixelTheme.textMuted),
                              if (ab.ccType != CcType.none && ab.ccDuration > 0)
                                _tagPill(
                                  '${switch (ab.ccType) {
                                    CcType.stun => 'Choáng',
                                    CcType.knockup => 'Hất tung',
                                    CcType.freeze => 'Đóng băng',
                                    CcType.chill => 'Làm chậm',
                                    CcType.taunt => 'Khiêu khích',
                                    CcType.disarm => 'Giải giới',
                                    CcType.none => '',
                                  }} ${ab.ccDuration.toStringAsFixed(1)}s',
                                  const Color(0xFFFDE047),
                                ),
                              if (ab.sunder)
                                _tagPill('Phá Giáp', const Color(0xFFEF4444)),
                              if (ab.shred)
                                _tagPill('Phá KP', const Color(0xFF38BDF8)),
                              if (ab.wound)
                                _tagPill('Vết thương sâu', const Color(0xFFFB923C)),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            ab.description,
                            style: const TextStyle(
                              color: PixelTheme.textPrimary,
                              fontSize: 11,
                              height: 1.3,
                            ),
                          ),
                          if ((ab.power > 0 &&
                                  (ab.type == AbilityType.healTeam ||
                                      ab.dealsDamage != false)) ||
                              ab.shieldPower > 0 ||
                              ab.asBuff > 0) ...[
                            const SizedBox(height: 6),
                            if (ab.power > 0 &&
                                (ab.type == AbilityType.healTeam ||
                                    ab.dealsDamage != false))
                              _starScalingRow(
                                label: ab.type == AbilityType.healTeam
                                    ? 'Hồi máu'
                                    : 'Sát thương ($dmgTypeLabel)',
                                stars: starsToShow,
                                currentStar: starLevel,
                                color: ab.type == AbilityType.healTeam
                                    ? PixelTheme.green
                                    : dmgTypeColor,
                                valueForStar: (s) {
                                  final baseP = ab.effectivePowerForStar(
                                    s,
                                    CombatEngine.starSkillMult(
                                      s,
                                      champion.cost,
                                      isMagic: ab.isMagic,
                                    ),
                                    cost: champion.cost,
                                  );
                                  final mult = ab.isMagic
                                      ? apRatio
                                      : adRatio *
                                          (1.0 +
                                              max(0.0, breakdown.ap.total - 100.0) *
                                                  0.002);
                                  return '${(baseP * mult).round()}';
                                },
                                bonusForStar: (s) {
                                  final baseP = ab.effectivePowerForStar(
                                    s,
                                    CombatEngine.starSkillMult(
                                      s,
                                      champion.cost,
                                      isMagic: ab.isMagic,
                                    ),
                                    cost: champion.cost,
                                  );
                                  final mult = ab.isMagic
                                      ? apRatio
                                      : adRatio *
                                          (1.0 +
                                              max(0.0, breakdown.ap.total - 100.0) *
                                                  0.002);
                                  final bonus =
                                      (baseP * mult).round() - baseP.round();
                                  if (bonus == 0) return null;
                                  return bonus > 0 ? '+$bonus' : '$bonus';
                                },
                              ),
                            if (ab.shieldPower > 0) ...[
                              const SizedBox(height: 3),
                              _starScalingRow(
                                label: 'Tạo khiên',
                                stars: starsToShow,
                                currentStar: starLevel,
                                color: const Color(0xFFE2E8F0),
                                valueForStar: (s) =>
                                    '${(ab.shieldPower * CombatEngine.starShieldMult(s, champion.cost) * apRatio).round()}',
                                bonusForStar: (s) {
                                  final baseVal = (ab.shieldPower *
                                          CombatEngine.starShieldMult(
                                              s, champion.cost))
                                      .round();
                                  final totalVal = (ab.shieldPower *
                                          CombatEngine.starShieldMult(
                                              s, champion.cost) *
                                          apRatio)
                                      .round();
                                  final bonus = totalVal - baseVal;
                                  if (bonus == 0) return null;
                                  return bonus > 0 ? '+$bonus' : '$bonus';
                                },
                              ),
                            ],
                            if (ab.asBuff > 0) ...[
                              const SizedBox(height: 3),
                              _starScalingRow(
                                label: 'Tăng Tốc đánh',
                                stars: starsToShow,
                                currentStar: starLevel,
                                color: PixelTheme.gold,
                                valueForStar: (s) {
                                  final mult = s >= 3
                                      ? (champion.cost >= 5
                                          ? 2.4
                                          : (champion.cost == 4 ? 1.85 : 1.45))
                                      : (s == 2 ? 1.25 : 1.0);
                                  return '+${(ab.asBuff * mult * 100).round()}%';
                                },
                              ),
                            ],
                          ],
                          if (_threeStarUltimateDesc(champion) case final ultDesc?) ...[
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                              decoration: BoxDecoration(
                                color: const Color(0xFF2B2108),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: PixelTheme.gold.withValues(alpha: starLevel >= 3 ? 0.95 : 0.45),
                                ),
                              ),
                              child: RichText(
                                text: TextSpan(
                                  style: const TextStyle(fontSize: 10, height: 1.28),
                                  children: [
                                    const TextSpan(
                                      text: '★3 Tối Thượng: ',
                                      style: TextStyle(
                                        color: PixelTheme.gold,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    TextSpan(
                                      text: ultDesc,
                                      style: TextStyle(
                                        color: starLevel >= 3
                                            ? const Color(0xFFFEF08A)
                                            : PixelTheme.textPrimary,
                                        fontWeight: starLevel >= 3
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Recommended BIS Items!
                    if (liveUnit == null || !liveUnit.isPvE) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0E1626),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: PixelTheme.gold.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Gợi ý trang bị phù hợp (BIS)',
                              style: TextStyle(
                                color: PixelTheme.gold,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              children: [
                                for (final bid in bisIds)
                                  if (ItemsData.byId(bid) != null)
                                    _bisChip(
                                      ctx,
                                      ItemsData.byId(bid)!,
                                      set: set,
                                      bagItemIds: bagItemIds,
                                    ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (itemIds.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      if (!readOnly && canModifyItems && onUnequipItem != null)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 4),
                          child: Text(
                            'Chạm trang bị để xem đầy đủ • Bấm × để tháo miễn phí',
                            style: TextStyle(
                              color: PixelTheme.gold,
                              fontSize: 10.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (int i = 0; i < itemIds.length; i++)
                            if (ItemsData.byId(itemIds[i]) != null)
                              Builder(builder: (_) {
                                final iid = itemIds[i];
                                final itemDef = ItemsData.byId(iid)!;
                                final stackStr = liveUnit != null
                                    ? _liveItemStackLabel(liveUnit, iid)
                                    : null;
                                final displayName =
                                    ItemsData.displayNameFor(iid, set);
                                final fullDesc =
                                    ItemsData.displayDescriptionFor(iid, set);
                                final canRemove = !readOnly &&
                                    canModifyItems &&
                                    onUnequipItem != null;
                                return Container(
                                  margin: const EdgeInsets.only(bottom: 5),
                                  decoration: PixelTheme.raised25D(
                                    base: PixelTheme.panelLight,
                                    borderColor: stackStr != null
                                        ? PixelTheme.gold
                                        : itemDef.category.color
                                            .withValues(alpha: 0.55),
                                    radius: 7,
                                    borderWidth: 1.1,
                                    depth: 1.6,
                                  ),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(7),
                                    onTap: () => showItemDetailDialog(
                                      ctx,
                                      itemDef,
                                      set: set,
                                      liveStackLabel: stackStr,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 7, vertical: 5),
                                      child: Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 1),
                                            child: PixelItemIcon(
                                              item: itemDef,
                                              size: 22,
                                            ),
                                          ),
                                          const SizedBox(width: 7),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Wrap(
                                                  spacing: 5,
                                                  runSpacing: 2,
                                                  crossAxisAlignment:
                                                      WrapCrossAlignment.center,
                                                  children: [
                                                    Text(
                                                      displayName,
                                                      style: TextStyle(
                                                        color: stackStr != null
                                                            ? PixelTheme.gold
                                                            : PixelTheme
                                                                .textPrimary,
                                                        fontSize: 10.6,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                      ),
                                                    ),
                                                    if (stackStr != null)
                                                      Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 4,
                                                          vertical: 0.5,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: PixelTheme.gold
                                                              .withValues(
                                                                  alpha: 0.2),
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(3),
                                                          border: Border.all(
                                                            color:
                                                                PixelTheme.gold,
                                                            width: 0.8,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          stackStr,
                                                          style:
                                                              const TextStyle(
                                                            color:
                                                                PixelTheme.gold,
                                                            fontSize: 8.6,
                                                            fontWeight:
                                                                FontWeight.w900,
                                                          ),
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                const SizedBox(height: 1.5),
                                                Text(
                                                  fullDesc,
                                                  softWrap: true,
                                                  style: const TextStyle(
                                                    color:
                                                        PixelTheme.textMuted,
                                                    fontSize: 9.4,
                                                    height: 1.26,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          if (canRemove) ...[
                                            const SizedBox(width: 4),
                                            InkWell(
                                              onTap: () {
                                                onUnequipItem(i);
                                                setModalState(() {});
                                              },
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              child: const Padding(
                                                padding: EdgeInsets.all(4),
                                                child: Icon(
                                                  Icons.close,
                                                  size: 16,
                                                  color: PixelTheme.gold,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                        ],
                      ),
                    ],
                    if (!readOnly &&
                        onEquipBagItem != null &&
                        unit != null &&
                        bagItemIds.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        key: const Key('quick_equip_bar'),
                        width: double.infinity,
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D1726),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: PixelTheme.cyan.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Trang bị / Ghép nhanh từ Kệ Đồ',
                              style: TextStyle(
                                color: PixelTheme.cyan,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Wrap(
                              spacing: 6,
                              runSpacing: 5,
                              children: [
                                for (int idx = 0; idx < bagItemIds.length; idx++)
                                  if (ItemsData.byId(bagItemIds[idx]) != null)
                                    Builder(builder: (_) {
                                      final iid = bagItemIds[idx];
                                      final itemDef = ItemsData.byId(iid)!;
                                      final (previewRes, canEq) =
                                          ShopManager.previewEquipResult(
                                              unit, iid, set: set);
                                      final isCombine = !itemDef.isConsumable &&
                                          itemDef.isComponent &&
                                          previewRes != null &&
                                          !previewRes.isComponent;
                                      return InkWell(
                                        key: Key('quick_equip_item_$idx'),
                                        onTap: canEq
                                            ? () {
                                                final ok =
                                                    onEquipBagItem(iid, idx);
                                                if (ok) {
                                                  setModalState(() {});
                                                }
                                              }
                                            : null,
                                        borderRadius: BorderRadius.circular(6),
                                        child: Opacity(
                                          opacity: canEq ? 1.0 : 0.42,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 5, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: isCombine
                                                  ? const Color(0xFF2B220B)
                                                  : const Color(0xFF152034),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: isCombine
                                                    ? PixelTheme.gold
                                                    : (itemDef.isConsumable
                                                        ? itemDef.color
                                                        : PixelTheme.border),
                                                width: isCombine ? 1.5 : 1.0,
                                              ),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                PixelItemIcon(
                                                    item: itemDef, size: 22),
                                                if (isCombine) ...[
                                                  const SizedBox(width: 3),
                                                  Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      const Text(
                                                        'GHÉP',
                                                        style: TextStyle(
                                                          color:
                                                              PixelTheme.gold,
                                                          fontSize: 7.4,
                                                          fontWeight:
                                                              FontWeight.w900,
                                                          height: 1.0,
                                                        ),
                                                      ),
                                                      Text(
                                                        previewRes.shortName,
                                                        style: const TextStyle(
                                                          color: PixelTheme
                                                              .textPrimary,
                                                          fontSize: 8.2,
                                                          fontWeight:
                                                              FontWeight.w700,
                                                          height: 1.05,
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ],
                                              ],
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(13, 8, 13, 11),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: PixelTheme.border, width: 1),
                ),
              ),
              child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.end,
                      children: [
                        if (!readOnly &&
                            canModifyItems &&
                            unit != null &&
                            unit.itemIds.isNotEmpty &&
                            onUnequipAllItems != null)
                          PixelButton(
                            label: 'Tháo hết đồ',
                            color: PixelTheme.panelLight,
                            textColor: PixelTheme.gold,
                            icon: Icons.layers_clear,
                            fontSize: 11.2,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 8),
                            onPressed: () {
                              onUnequipAllItems();
                              setModalState(() {});
                            },
                          ),
                        if (!readOnly && duplicators > 0 && onDuplicate != null)
                          PixelButton(
                            label: 'Nhân Bản ($duplicators)',
                            color: PixelTheme.cyan,
                            textColor: Colors.black,
                            fontSize: 11.2,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 8),
                            onPressed: () {
                              onDuplicate();
                              Navigator.of(ctx).pop();
                            },
                          ),
                        if (!readOnly &&
                            reforgers > 0 &&
                            unit != null &&
                            unit.itemIds.isNotEmpty &&
                            onReforgeItems != null)
                          PixelButton(
                            label: 'Búa Rèn ($reforgers)',
                            color: const Color(0xFFA855F7),
                            textColor: Colors.white,
                            fontSize: 11.2,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 8),
                            onPressed: () {
                              onReforgeItems();
                              Navigator.of(ctx).pop();
                            },
                          ),
                        if (!readOnly &&
                            removers > 0 &&
                            unit != null &&
                            unit.itemIds.isNotEmpty &&
                            onRemoveItems != null &&
                            !canModifyItems)
                          PixelButton(
                            label: 'Gỡ Đồ ($removers)',
                            color: PixelTheme.gold,
                            textColor: Colors.black,
                            fontSize: 11.2,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 8),
                            onPressed: () {
                              onRemoveItems();
                              Navigator.of(ctx).pop();
                            },
                          ),
                        if (!readOnly && canSell && onSell != null)
                          PixelButton(
                            label: 'Bán (+${sellPrice}g)',
                            color: PixelTheme.red,
                            icon: Icons.sell,
                            fontSize: 11.2,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 8),
                            onPressed: () {
                              onSell();
                              Navigator.of(ctx).pop();
                            },
                          ),
                        PixelButton(
                          label: 'Đóng',
                          fontSize: 11.2,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        if (liveListenable != null) {
          return ListenableBuilder(
            listenable: liveListenable,
            builder: (_, _) => buildContent(),
          );
        }
        return buildContent();
      },
    ),
  );
}

Widget _liveBar({
  required String label,
  required double ratio,
  double shieldRatio = 0,
  required Color color,
  double height = 12,
}) {
  return Container(
    decoration: PixelTheme.recessed25D(radius: 4, borderWidth: 0.9),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      alignment: Alignment.centerLeft,
      children: [
        Container(height: height, color: Colors.transparent),
        FractionallySizedBox(
          widthFactor: ratio.clamp(0.0, 1.0),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(color, Colors.white, 0.28)!,
                  color,
                  Color.lerp(color, Colors.black, 0.30)!,
                ],
              ),
            ),
          ),
        ),
        if (shieldRatio > 0)
          FractionallySizedBox(
            widthFactor: shieldRatio.clamp(0.0, 1.0),
            child: Container(
              height: height,
              color: const Color(0xCCF1F5F9),
            ),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 5),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 8.5,
              fontWeight: FontWeight.w900,
              shadows: [Shadow(color: Colors.black, blurRadius: 3)],
            ),
          ),
        ),
      ],
    ),
  );
}

Widget _tagPill(String text, Color color) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: color.withValues(alpha: 0.55), width: 0.8),
    ),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 8.8,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

Widget _starScalingRow({
  required String label,
  required List<int> stars,
  required int currentStar,
  required Color color,
  required String Function(int star) valueForStar,
  String? Function(int star)? bonusForStar,
}) {
  return Wrap(
    spacing: 5,
    runSpacing: 3,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(
        '$label:',
        style: const TextStyle(
          color: PixelTheme.textMuted,
          fontSize: 10,
          fontWeight: FontWeight.w700,
        ),
      ),
      for (final s in stars)
        Builder(
          builder: (_) {
            final bonusText = bonusForStar?.call(s);
            final isNegative = bonusText != null && bonusText.startsWith('-');
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: s == currentStar
                    ? _starBadgeColor(s).withValues(alpha: 0.24)
                    : const Color(0xFF131B2A),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: s == currentStar
                      ? _starBadgeColor(s)
                      : (bonusText != null
                          ? (isNegative
                                  ? const Color(0xFFF87171)
                                  : const Color(0xFF34D399))
                              .withValues(alpha: 0.55)
                          : PixelTheme.border),
                  width: s == currentStar ? 1.4 : 0.8,
                ),
              ),
              child: RichText(
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: '${'★' * s} ${valueForStar(s)}',
                      style: TextStyle(
                        color: s == currentStar ? color : PixelTheme.textMuted,
                        fontSize: 9.8,
                        fontWeight: s == currentStar
                            ? FontWeight.w900
                            : FontWeight.w700,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    if (bonusText != null)
                      TextSpan(
                        text: ' ($bonusText)',
                        style: TextStyle(
                          color: isNegative
                              ? const Color(0xFFF87171)
                              : const Color(0xFF34D399),
                          fontSize: 9.2,
                          fontWeight: FontWeight.w900,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
    ],
  );
}

Widget _bisChip(
  BuildContext context,
  ItemDefinition item, {
  required SetDefinition set,
  required List<String> bagItemIds,
}) {
  final r = item.recipe;
  final tempBag = List<String>.from(bagItemIds);
  int ownedParts = 0;
  for (final cid in r) {
    final idx = tempBag.indexOf(cid);
    if (idx != -1) {
      ownedParts++;
      tempBag.removeAt(idx);
    }
  }
  final canCraft = r.length == 2 && ownedParts >= 2;
  final fullDesc = ItemsData.displayDescriptionFor(item.id, set);

  return Tooltip(
    message: '${ItemsData.displayNameFor(item.id, set)}\n$fullDesc',
    child: InkWell(
      onTap: () => showItemDetailDialog(context, item, set: set),
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: canCraft ? const Color(0xFF26210E) : PixelTheme.panelLight,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: canCraft
                ? PixelTheme.gold
                : ownedParts == 1
                    ? PixelTheme.cyan.withValues(alpha: 0.7)
                    : PixelTheme.border,
            width: canCraft ? 1.6 : 1.0,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelItemIcon(item: item, size: 22),
            const SizedBox(width: 5),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  ItemsData.displayNameFor(item.id, set),
                  style: TextStyle(
                    color: canCraft ? PixelTheme.gold : PixelTheme.textPrimary,
                    fontSize: 9.6,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (r.length == 2 &&
                    ItemsData.byId(r[0]) != null &&
                    ItemsData.byId(r[1]) != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      PixelItemIcon(item: ItemsData.byId(r[0])!, size: 12),
                      const Text('+',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 8.5)),
                      PixelItemIcon(item: ItemsData.byId(r[1])!, size: 12),
                      if (canCraft)
                        const Text(
                          ' ✓',
                          style: TextStyle(
                            color: PixelTheme.gold,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _statPill(
  String label,
  String value,
  Color color, {
  String? bonusText,
}) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2.5),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.14),
      borderRadius: BorderRadius.circular(5),
      border: Border.all(
        color: bonusText != null
            ? const Color(0xFF34D399).withValues(alpha: 0.6)
            : color.withValues(alpha: 0.45),
      ),
    ),
    child: RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: '$label ',
            style: const TextStyle(
              color: PixelTheme.textMuted,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: color,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          if (bonusText != null)
            TextSpan(
              text: ' ($bonusText)',
              style: const TextStyle(
                color: Color(0xFF34D399),
                fontSize: 9.8,
                fontWeight: FontWeight.w900,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
        ],
      ),
    ),
  );
}

/// TFT-style Shop Card with full-bleed pixel portrait, cost-colored frame,
/// trait icons, name & gold cost strip, and merge/chosen badges.
class ChampionShopCard extends StatelessWidget {
  final ChampionDefinition champion;
  final SetDefinition set;
  final int cost;
  final bool canAfford;
  final bool isFocused;
  final bool isChosen;
  final String? bonusTraitId;
  final int mergeStar;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const ChampionShopCard({
    super.key,
    required this.champion,
    required this.set,
    required this.cost,
    required this.canAfford,
    required this.isFocused,
    required this.isChosen,
    this.bonusTraitId,
    required this.mergeStar,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final costColor = PixelTheme.tftCostColor(champion.shopTier);
    final isMerge = mergeStar >= 2;
    final isHighlight = isFocused || isMerge;
    final borderColor = isHighlight
        ? const Color(0xFFFFF3B0)
        : isChosen
            ? const Color(0xFFFDE047)
            : costColor;

    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxHeight < 88;
          final footerH = isCompact ? 18.0 : 21.0;
          final traitFontSize = isCompact ? 8.0 : 8.8;
          final nameFontSize = isCompact ? 9.6 : 10.6;
          final traitIconSize = isCompact ? 11.0 : 12.0;

          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(3.5),
              color: const Color(0xFF0A0D14),
              border: Border.all(
                color: borderColor,
                width: (isHighlight || isChosen) ? 2.6 : 2.0,
              ),
              boxShadow: [
                const BoxShadow(
                  color: Color(0xAA000000),
                  offset: Offset(0, 3),
                  blurRadius: 6,
                ),
                if (isMerge || isFocused)
                  BoxShadow(
                    color: const Color(0xFFFACC15).withValues(alpha: 0.65),
                    blurRadius: 10,
                    spreadRadius: 0.5,
                  )
                else if (champion.shopTier == 5)
                  BoxShadow(
                    color: costColor.withValues(alpha: 0.35),
                    blurRadius: 8,
                  ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Opacity(
              opacity: canAfford ? 1.0 : 0.60,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 1. Full-bleed dark-backed pixel portrait
                  Positioned.fill(
                    bottom: footerH,
                    child: PixelUnitIcon(champion: champion, size: 108),
                  ),
                  // 2. Smooth dark bottom gradient scrim so traits & portrait stay readable
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Color(0x00000000),
                            Color(0x66080C14),
                            Color(0xE6080C14),
                          ],
                          stops: [0.22, 0.56, 0.86],
                        ),
                      ),
                    ),
                  ),
                  // 3. Top-left indicators (Merge golden stars / Chosen / Dragon 2-slot)
                  if (isMerge || isChosen || champion.isDragon)
                    Positioned(
                      top: 2,
                      left: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (isMerge)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 3, vertical: 0.5),
                              decoration: BoxDecoration(
                                color: const Color(0xB80A0D14),
                                borderRadius: BorderRadius.circular(3),
                                border: Border.all(
                                  color: const Color(0xFFFFF3B0)
                                      .withValues(alpha: 0.7),
                                  width: 0.7,
                                ),
                              ),
                              child: Text(
                                '★' * mergeStar.clamp(2, 4),
                                style: TextStyle(
                                  color: mergeStar >= 4
                                      ? PixelTheme.cyan
                                      : const Color(0xFFFFE066),
                                  fontSize: isCompact ? 8.5 : 10.0,
                                  fontWeight: FontWeight.w900,
                                  height: 1.0,
                                  shadows: const [
                                    Shadow(color: Colors.black, blurRadius: 3),
                                  ],
                                ),
                              ),
                            )
                          else if (isChosen)
                            _badge(
                              set.mechanic == SetMechanic.headliner
                                  ? 'SIÊU SAO'
                                  : 'TINH ANH',
                              const Color(0xFFD6941E),
                              Colors.black,
                            ),
                          if (champion.isDragon)
                            Padding(
                              padding: const EdgeInsets.only(top: 1.5),
                              child: _badge(
                                '2 Ô',
                                const Color(0xFF1B8A5A),
                                Colors.white,
                              ),
                            ),
                        ],
                      ),
                    ),
                  // 4. Trait emblem + white name stack (bottom-left above footer)
                  Positioned(
                    left: 3,
                    right: 3,
                    bottom: footerH + 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final tid in champion.traits.take(3))
                          if (set.getTrait(tid) != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 1),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  TraitIcon(
                                    trait: set.getTrait(tid)!,
                                    size: traitIconSize,
                                    tint: bonusTraitId == tid
                                        ? const Color(0xFFFFE066)
                                        : Colors.white,
                                    showHexFrame: true,
                                    frameFill: const Color(0xCC0A0D14),
                                    frameColor: bonusTraitId == tid
                                        ? const Color(0xFFFFE066)
                                        : const Color(0xAAD8DEE9),
                                  ),
                                  const SizedBox(width: 2.5),
                                  Flexible(
                                    child: Text(
                                      '${set.getTrait(tid)!.name}${bonusTraitId == tid ? '+' : ''}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: bonusTraitId == tid
                                            ? const Color(0xFFFFE066)
                                            : PixelTheme.tftGoldBright,
                                        fontSize: traitFontSize,
                                        fontWeight: FontWeight.w800,
                                        height: 1.05,
                                        shadows: const [
                                          Shadow(
                                            color: Colors.black,
                                            blurRadius: 3,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  ),
                  // 5. Solid metallic TFT tier-colored footer bar (Name + Coin Cost)
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                      height: footerH,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                          colors: [
                            Color.lerp(costColor, Colors.black, 0.28)!,
                            costColor,
                            Color.lerp(costColor, Colors.black, 0.22)!,
                          ],
                        ),
                        border: Border(
                          top: BorderSide(
                            color: Color.lerp(costColor, Colors.white, 0.35)!
                                .withValues(alpha: 0.75),
                            width: 0.8,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              champion.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: nameFontSize,
                                fontWeight: FontWeight.w900,
                                height: 1.0,
                                shadows: const [
                                  Shadow(
                                    color: Colors.black87,
                                    offset: Offset(0, 1),
                                    blurRadius: 2,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Icon(
                            Icons.monetization_on,
                            color: PixelTheme.tftGoldBright,
                            size: isCompact ? 10.0 : 11.0,
                          ),
                          const SizedBox(width: 1),
                          Text(
                            '$cost',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: nameFontSize,
                              fontWeight: FontWeight.w900,
                              height: 1.0,
                              shadows: const [
                                Shadow(color: Colors.black87, blurRadius: 2),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 3.5, vertical: 1),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(2.5),
        border: Border.all(
          color: Color.lerp(bg, Colors.white, 0.45)!,
          width: 0.7,
        ),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 7.2,
          fontWeight: FontWeight.w900,
          height: 1.0,
        ),
      ),
    );
  }
}
