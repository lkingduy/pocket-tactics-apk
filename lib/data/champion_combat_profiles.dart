import 'package:flutter/painting.dart';
import '../models/set_definition.dart';

/// 12 distinct basic-attack styles (body motion + strike/projectile VFX).
enum AttackStyle {
  // Melee (6)
  swordSlash,
  heavySlam,
  twinDagger,
  spearThrust,
  brawlerPunch,
  beastClaw,
  // Ranged (6)
  bowArrow,
  gunBullet,
  thrownBlade,
  magicOrb,
  musicWave,
  dragonBreath,
}

/// 9 distinct body animations when casting an ability.
enum CastMotion {
  spin,
  leapSlam,
  blinkBackstab,
  dashThrough,
  channelBeam,
  channelVolley,
  channelSky,
  fortifyRoar,
  sanctuaryPulse,
}

/// 12 elemental VFX color palettes used across strikes, projectiles, and abilities.
enum VfxElement {
  fire,
  ice,
  lightning,
  shadow,
  light,
  voidElement,
  hextech,
  music,
  sand,
  blood,
  wind,
  nature;

  Color get primary => switch (this) {
        VfxElement.fire => const Color(0xFFF97316),
        VfxElement.ice => const Color(0xFF38BDF8),
        VfxElement.lightning => const Color(0xFFFACC15),
        VfxElement.shadow => const Color(0xFF9333EA),
        VfxElement.light => const Color(0xFFFDE047),
        VfxElement.voidElement => const Color(0xFFC084FC),
        VfxElement.hextech => const Color(0xFF06B6D4),
        VfxElement.music => const Color(0xFFF472B6),
        VfxElement.sand => const Color(0xFFD97706),
        VfxElement.blood => const Color(0xFFEF4444),
        VfxElement.wind => const Color(0xFF5EEAD4),
        VfxElement.nature => const Color(0xFF22C55E),
      };

  Color get secondary => switch (this) {
        VfxElement.fire => const Color(0xFFDC2626),
        VfxElement.ice => const Color(0xFF0EA5E9),
        VfxElement.lightning => const Color(0xFF38BDF8),
        VfxElement.shadow => const Color(0xFF312E81),
        VfxElement.light => const Color(0xFFF59E0B),
        VfxElement.voidElement => const Color(0xFF6B21A8),
        VfxElement.hextech => const Color(0xFF2563EB),
        VfxElement.music => const Color(0xFF8B5CF6),
        VfxElement.sand => const Color(0xFF92400E),
        VfxElement.blood => const Color(0xFF991B1B),
        VfxElement.wind => const Color(0xFF0D9488),
        VfxElement.nature => const Color(0xFF15803D),
      };

  Color get core => switch (this) {
        VfxElement.fire => const Color(0xFFFEF08A),
        VfxElement.ice => const Color(0xFFE0F2FE),
        VfxElement.lightning => const Color(0xFFFFFFFF),
        VfxElement.shadow => const Color(0xFFE9D5FF),
        VfxElement.light => const Color(0xFFFFFFFF),
        VfxElement.voidElement => const Color(0xFFF5D0FE),
        VfxElement.hextech => const Color(0xFFCCFBF1),
        VfxElement.music => const Color(0xFFFCE7F3),
        VfxElement.sand => const Color(0xFFFEF3C7),
        VfxElement.blood => const Color(0xFFFECACA),
        VfxElement.wind => const Color(0xFFECFDF5),
        VfxElement.nature => const Color(0xFFDCFCE7),
      };
}

/// 10 crisp pixel projectile geometries.
enum ProjectileStyle {
  arrow,
  bullet,
  rocket,
  orb,
  card,
  blade,
  spear,
  musicNote,
  fireball,
  boomerang,
}

/// Iconic TFT signature abilities mapped by champion base name.
enum SignatureSkill {
  none,
  ahriBoomerang,
  hookPull,
  leeSinKick,
  yasuoTornado,
  dariusDunk,
  luxFinalSpark,
  sniperLock,
  jinxRocket,
  mfBulletTime,
  asheCrystalArrow,
  tfThreeCards,
  brandBounce,
  katarinaLotus,
  zedShadow,
  ekkoChrono,
  karthusRequiem,
  veigarDarkStar,
  dragonSweep,
  dianaOrbs,
}

class ChampionCombatProfile {
  final AttackStyle attackStyle;
  final CastMotion castMotion;
  final VfxElement element;
  final ProjectileStyle projectileStyle;
  final SignatureSkill signature;

  const ChampionCombatProfile({
    required this.attackStyle,
    required this.castMotion,
    required this.element,
    required this.projectileStyle,
    this.signature = SignatureSkill.none,
  });

  bool get isMeleeAttack => switch (attackStyle) {
        AttackStyle.swordSlash ||
        AttackStyle.heavySlam ||
        AttackStyle.twinDagger ||
        AttackStyle.spearThrust ||
        AttackStyle.brawlerPunch ||
        AttackStyle.beastClaw =>
          true,
        _ => false,
      };

  static String normalizeName(String raw) {
    final stripped = raw.replaceAll(RegExp(r'\s*\(.*?\)'), '').trim().toLowerCase();
    return stripped.replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  /// Resolves a rich combat profile for every champion (291/291), PvE unit, and summon.
  static ChampionCombatProfile resolve({
    required String name,
    required int range,
    required String spriteArchetype,
    required AbilityDefinition ability,
    String? pveSpriteKey,
  }) {
    if (pveSpriteKey != null) {
      return _resolvePve(pveSpriteKey, range, ability);
    }

    final key = normalizeName(name);
    final base = _championBases[key];
    final element = base?.element ?? _fallbackElement(spriteArchetype, ability.vfxStyle);
    AttackStyle attackStyle = base?.attackStyle ?? _fallbackAttackStyle(range, spriteArchetype);
    // Keep attack style coherent when a champion's variant switches between melee and ranged.
    if (range > 1 && _isMeleeStyle(attackStyle)) {
      attackStyle = _fallbackAttackStyle(range, spriteArchetype);
    } else if (range <= 1 && !_isMeleeStyle(attackStyle)) {
      attackStyle = _fallbackAttackStyle(range, spriteArchetype);
    }
    final projStyle = base?.projectileStyle ?? _projectileForAttack(attackStyle, element);
    final signature = _resolveSignature(key, ability.type);
    final castMotion = _resolveCastMotion(signature, ability.type, attackStyle);

    return ChampionCombatProfile(
      attackStyle: attackStyle,
      castMotion: castMotion,
      element: element,
      projectileStyle: projStyle,
      signature: signature,
    );
  }

  static bool _isMeleeStyle(AttackStyle s) => switch (s) {
        AttackStyle.swordSlash ||
        AttackStyle.heavySlam ||
        AttackStyle.twinDagger ||
        AttackStyle.spearThrust ||
        AttackStyle.brawlerPunch ||
        AttackStyle.beastClaw =>
          true,
        _ => false,
      };

  static ChampionCombatProfile _resolvePve(
    String key,
    int range,
    AbilityDefinition ability,
  ) {
    return switch (key) {
      'minion_melee' => const ChampionCombatProfile(
          attackStyle: AttackStyle.swordSlash,
          castMotion: CastMotion.leapSlam,
          element: VfxElement.sand,
          projectileStyle: ProjectileStyle.blade,
        ),
      'minion_caster' => const ChampionCombatProfile(
          attackStyle: AttackStyle.magicOrb,
          castMotion: CastMotion.channelVolley,
          element: VfxElement.hextech,
          projectileStyle: ProjectileStyle.orb,
        ),
      'krug' => const ChampionCombatProfile(
          attackStyle: AttackStyle.heavySlam,
          castMotion: CastMotion.leapSlam,
          element: VfxElement.sand,
          projectileStyle: ProjectileStyle.orb,
        ),
      'wolf' => const ChampionCombatProfile(
          attackStyle: AttackStyle.beastClaw,
          castMotion: CastMotion.blinkBackstab,
          element: VfxElement.shadow,
          projectileStyle: ProjectileStyle.blade,
        ),
      'raptor' => const ChampionCombatProfile(
          attackStyle: AttackStyle.beastClaw,
          castMotion: CastMotion.dashThrough,
          element: VfxElement.blood,
          projectileStyle: ProjectileStyle.blade,
        ),
      'elder_dragon' || 'mech_dragon' => const ChampionCombatProfile(
          attackStyle: AttackStyle.dragonBreath,
          castMotion: CastMotion.channelBeam,
          element: VfxElement.fire,
          projectileStyle: ProjectileStyle.fireball,
          signature: SignatureSkill.dragonSweep,
        ),
      'sand_soldier' => const ChampionCombatProfile(
          attackStyle: AttackStyle.spearThrust,
          castMotion: CastMotion.dashThrough,
          element: VfxElement.sand,
          projectileStyle: ProjectileStyle.spear,
        ),
      'ghoul' => const ChampionCombatProfile(
          attackStyle: AttackStyle.beastClaw,
          castMotion: CastMotion.leapSlam,
          element: VfxElement.shadow,
          projectileStyle: ProjectileStyle.blade,
        ),
      'turret' => const ChampionCombatProfile(
          attackStyle: AttackStyle.gunBullet,
          castMotion: CastMotion.channelVolley,
          element: VfxElement.hextech,
          projectileStyle: ProjectileStyle.bullet,
        ),
      'mech_bear' => const ChampionCombatProfile(
          attackStyle: AttackStyle.brawlerPunch,
          castMotion: CastMotion.fortifyRoar,
          element: VfxElement.hextech,
          projectileStyle: ProjectileStyle.orb,
        ),
      'jade_statue' => const ChampionCombatProfile(
          attackStyle: AttackStyle.heavySlam,
          castMotion: CastMotion.sanctuaryPulse,
          element: VfxElement.nature,
          projectileStyle: ProjectileStyle.orb,
        ),
      _ => ChampionCombatProfile(
          attackStyle: _fallbackAttackStyle(range, 'monster'),
          castMotion: _castMotionForAbility(ability.type),
          element: VfxElement.sand,
          projectileStyle: ProjectileStyle.orb,
        ),
    };
  }

  static SignatureSkill _resolveSignature(String key, AbilityType abType) {
    return switch (key) {
      'ahri' => SignatureSkill.ahriBoomerang,
      'blitzcrank' when abType == AbilityType.assassinStrike => SignatureSkill.hookPull,
      'thresh' when abType == AbilityType.knockupSlam => SignatureSkill.hookPull,
      'leesin' when abType != AbilityType.shieldBuff && abType != AbilityType.spinWhirlwind =>
        SignatureSkill.leeSinKick,
      'yasuo' when abType == AbilityType.lineShot || abType == AbilityType.knockupSlam =>
        SignatureSkill.yasuoTornado,
      'yone' when abType == AbilityType.knockupSlam || abType == AbilityType.lineShot =>
        SignatureSkill.yasuoTornado,
      'darius' when abType != AbilityType.spinWhirlwind => SignatureSkill.dariusDunk,
      'pyke' when abType == AbilityType.executeStrike => SignatureSkill.dariusDunk,
      'lux' => SignatureSkill.luxFinalSpark,
      'viktor' when abType == AbilityType.laserBeam => SignatureSkill.luxFinalSpark,
      'velkoz' when abType == AbilityType.laserBeam => SignatureSkill.luxFinalSpark,
      'caitlyn' => SignatureSkill.sniperLock,
      'jhin' when abType != AbilityType.multiShot => SignatureSkill.sniperLock,
      'jinx' when abType == AbilityType.aoeBlast ||
              abType == AbilityType.meteorStrike ||
              abType == AbilityType.multiShot =>
        SignatureSkill.jinxRocket,
      'ziggs' => SignatureSkill.jinxRocket,
      'corki' => SignatureSkill.jinxRocket,
      'missfortune' => SignatureSkill.mfBulletTime,
      'lucian' when abType == AbilityType.multiShot || abType == AbilityType.dashStrike =>
        SignatureSkill.mfBulletTime,
      'samira' when abType == AbilityType.multiShot => SignatureSkill.mfBulletTime,
      'ashe' when abType != AbilityType.empowerBuff && abType != AbilityType.multiShot =>
        SignatureSkill.asheCrystalArrow,
      'varus' when abType == AbilityType.lineShot => SignatureSkill.asheCrystalArrow,
      'twistedfate' => SignatureSkill.tfThreeCards,
      'brand' => SignatureSkill.brandBounce,
      'aoshin' => SignatureSkill.brandBounce,
      'ryze' when abType == AbilityType.chainLightning || abType == AbilityType.multiShot =>
        SignatureSkill.brandBounce,
      'katarina' when abType == AbilityType.spinWhirlwind => SignatureSkill.katarinaLotus,
      'zed' => SignatureSkill.zedShadow,
      'akali' when abType == AbilityType.assassinStrike ||
              abType == AbilityType.executeStrike ||
              abType == AbilityType.dashStrike =>
        SignatureSkill.zedShadow,
      'shaco' => SignatureSkill.zedShadow,
      'khazix' => SignatureSkill.zedShadow,
      'talon' => SignatureSkill.zedShadow,
      'evelynn' when abType == AbilityType.assassinStrike || abType == AbilityType.executeStrike =>
        SignatureSkill.zedShadow,
      'ekko' => SignatureSkill.ekkoChrono,
      'karthus' => SignatureSkill.karthusRequiem,
      'gangplank' when abType == AbilityType.meteorStrike || abType == AbilityType.aoeBlast =>
        SignatureSkill.karthusRequiem,
      'veigar' => SignatureSkill.veigarDarkStar,
      'aurelionsol' => SignatureSkill.dragonSweep,
      'daeja' => SignatureSkill.dragonSweep,
      'shyvana' when abType == AbilityType.meteorStrike || abType == AbilityType.laserBeam =>
        SignatureSkill.dragonSweep,
      'diana' when abType == AbilityType.shieldBuff => SignatureSkill.dianaOrbs,
      _ => SignatureSkill.none,
    };
  }

  static CastMotion _resolveCastMotion(
    SignatureSkill sig,
    AbilityType abType,
    AttackStyle attackStyle,
  ) {
    return switch (sig) {
      SignatureSkill.ahriBoomerang => CastMotion.channelVolley,
      SignatureSkill.hookPull => CastMotion.fortifyRoar,
      SignatureSkill.leeSinKick => CastMotion.dashThrough,
      SignatureSkill.yasuoTornado => CastMotion.dashThrough,
      SignatureSkill.dariusDunk => CastMotion.leapSlam,
      SignatureSkill.luxFinalSpark => CastMotion.channelBeam,
      SignatureSkill.sniperLock => CastMotion.channelBeam,
      SignatureSkill.jinxRocket => CastMotion.channelVolley,
      SignatureSkill.mfBulletTime => CastMotion.channelVolley,
      SignatureSkill.asheCrystalArrow => CastMotion.channelBeam,
      SignatureSkill.tfThreeCards => CastMotion.channelVolley,
      SignatureSkill.brandBounce => CastMotion.channelSky,
      SignatureSkill.katarinaLotus => CastMotion.spin,
      SignatureSkill.zedShadow => CastMotion.blinkBackstab,
      SignatureSkill.ekkoChrono => CastMotion.dashThrough,
      SignatureSkill.karthusRequiem => CastMotion.channelSky,
      SignatureSkill.veigarDarkStar => CastMotion.channelSky,
      SignatureSkill.dragonSweep => CastMotion.channelBeam,
      SignatureSkill.dianaOrbs => CastMotion.fortifyRoar,
      SignatureSkill.none => _castMotionForAbility(abType, fallbackAttack: attackStyle),
    };
  }

  static CastMotion _castMotionForAbility(
    AbilityType abType, {
    AttackStyle? fallbackAttack,
  }) {
    return switch (abType) {
      AbilityType.spinWhirlwind => CastMotion.spin,
      AbilityType.knockupSlam => CastMotion.leapSlam,
      AbilityType.assassinStrike => CastMotion.blinkBackstab,
      AbilityType.dashStrike => CastMotion.dashThrough,
      AbilityType.laserBeam => CastMotion.channelBeam,
      AbilityType.lineShot => fallbackAttack == AttackStyle.bowArrow ||
              fallbackAttack == AttackStyle.gunBullet
          ? CastMotion.channelBeam
          : CastMotion.channelVolley,
      AbilityType.multiShot => CastMotion.channelVolley,
      AbilityType.meteorStrike => CastMotion.channelSky,
      AbilityType.chainLightning => CastMotion.channelSky,
      AbilityType.aoeBlast => CastMotion.channelSky,
      AbilityType.shieldBuff => CastMotion.fortifyRoar,
      AbilityType.empowerBuff => CastMotion.fortifyRoar,
      AbilityType.healTeam => CastMotion.sanctuaryPulse,
      AbilityType.summonUnit => CastMotion.sanctuaryPulse,
      AbilityType.executeStrike => CastMotion.leapSlam,
      AbilityType.singleNuke => CastMotion.channelVolley,
    };
  }

  static AttackStyle _fallbackAttackStyle(int range, String archetype) {
    if (range <= 1) {
      return switch (archetype) {
        'assassin' => AttackStyle.twinDagger,
        'brawler' => AttackStyle.brawlerPunch,
        'tank' || 'mecha' => AttackStyle.heavySlam,
        'monster' || 'dragon' || 'ghoul' => AttackStyle.beastClaw,
        'sand' || 'undead' => AttackStyle.spearThrust,
        _ => AttackStyle.swordSlash,
      };
    }
    return switch (archetype) {
      'archer' => AttackStyle.bowArrow,
      'gun' || 'mecha' => AttackStyle.gunBullet,
      'idol' => AttackStyle.musicWave,
      'dragon' => AttackStyle.dragonBreath,
      'assassin' || 'warrior' => AttackStyle.thrownBlade,
      _ => AttackStyle.magicOrb,
    };
  }

  static ProjectileStyle _projectileForAttack(AttackStyle style, VfxElement elem) {
    return switch (style) {
      AttackStyle.bowArrow => ProjectileStyle.arrow,
      AttackStyle.gunBullet => ProjectileStyle.bullet,
      AttackStyle.thrownBlade => ProjectileStyle.blade,
      AttackStyle.musicWave => ProjectileStyle.musicNote,
      AttackStyle.dragonBreath => elem == VfxElement.fire
          ? ProjectileStyle.fireball
          : ProjectileStyle.orb,
      AttackStyle.magicOrb => elem == VfxElement.fire
          ? ProjectileStyle.fireball
          : ProjectileStyle.orb,
      _ => ProjectileStyle.orb,
    };
  }

  static VfxElement _fallbackElement(String archetype, String vfxStyle) {
    if (vfxStyle == 'fire') return VfxElement.fire;
    if (vfxStyle == 'ice') return VfxElement.ice;
    return switch (archetype) {
      'fire' || 'dragon' => VfxElement.fire,
      'ice' => VfxElement.ice,
      'undead' || 'ghoul' || 'assassin' => VfxElement.shadow,
      'angel' || 'light' || 'knight' => VfxElement.light,
      'mecha' || 'gun' => VfxElement.hextech,
      'idol' => VfxElement.music,
      'sand' || 'warrior' => VfxElement.sand,
      'monster' || 'mage' => VfxElement.voidElement,
      'brawler' => VfxElement.blood,
      'yordle' || 'archer' => VfxElement.nature,
      _ => VfxElement.hextech,
    };
  }
}

class _ChampBaseProfile {
  final AttackStyle attackStyle;
  final VfxElement element;
  final ProjectileStyle projectileStyle;

  const _ChampBaseProfile(
    this.attackStyle,
    this.element, [
    this.projectileStyle = ProjectileStyle.orb,
  ]);
}

/// Authentic combat profile table for all 140 unique champion names across Sets 1, 4, 6, 7, 10.
const Map<String, _ChampBaseProfile> _championBases = {
  // A
  'aatrox': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.blood),
  'ahri': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.music, ProjectileStyle.orb),
  'akali': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.shadow),
  'amumu': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.fire),
  'anivia': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.ice, ProjectileStyle.orb),
  'annie': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.fire, ProjectileStyle.fireball),
  'aoshin': _ChampBaseProfile(AttackStyle.dragonBreath, VfxElement.lightning, ProjectileStyle.orb),
  'aphelios': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.light, ProjectileStyle.bullet),
  'ashe': _ChampBaseProfile(AttackStyle.bowArrow, VfxElement.ice, ProjectileStyle.arrow),
  'aurelionsol': _ChampBaseProfile(AttackStyle.dragonBreath, VfxElement.voidElement, ProjectileStyle.orb),
  'azir': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.sand, ProjectileStyle.spear),

  // B
  'bard': _ChampBaseProfile(AttackStyle.musicWave, VfxElement.music, ProjectileStyle.musicNote),
  'blitzcrank': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.hextech),
  'brand': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.fire, ProjectileStyle.fireball),
  'braum': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.ice),

  // C
  'caitlyn': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.hextech, ProjectileStyle.bullet),
  'camille': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.hextech),
  'cassiopeia': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.nature, ProjectileStyle.orb),
  'chogath': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.voidElement),
  'corki': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.fire, ProjectileStyle.rocket),

  // D
  'daeja': _ChampBaseProfile(AttackStyle.dragonBreath, VfxElement.wind, ProjectileStyle.orb),
  'darius': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.blood),
  'diana': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.light),
  'drmundo': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.nature),
  'draven': _ChampBaseProfile(AttackStyle.thrownBlade, VfxElement.blood, ProjectileStyle.blade),

  // E
  'ekko': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.hextech),
  'elise': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.shadow),
  'evelynn': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.shadow),
  'ezreal': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.light, ProjectileStyle.orb),

  // F
  'fiora': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.light),

  // G
  'galio': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.light),
  'gangplank': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.fire),
  'garen': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.light),
  'gnar': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.sand, ProjectileStyle.boomerang),
  'gragas': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.sand),
  'graves': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.sand, ProjectileStyle.bullet),

  // H
  'hecarim': _ChampBaseProfile(AttackStyle.spearThrust, VfxElement.shadow),
  'heimerdinger': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.hextech, ProjectileStyle.rocket),

  // I
  'idas': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.light),
  'illaoi': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.hextech),
  'irelia': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.wind),

  // J
  'janna': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.wind, ProjectileStyle.orb),
  'jarvaniv': _ChampBaseProfile(AttackStyle.spearThrust, VfxElement.light),
  'jax': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.lightning),
  'jayce': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.hextech, ProjectileStyle.bullet),
  'jhin': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.blood, ProjectileStyle.bullet),
  'jinx': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.fire, ProjectileStyle.rocket),

  // K
  'ksante': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.sand),
  'kaisa': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.voidElement, ProjectileStyle.orb),
  'kalista': _ChampBaseProfile(AttackStyle.thrownBlade, VfxElement.shadow, ProjectileStyle.spear),
  'karma': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.light, ProjectileStyle.orb),
  'karthus': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.shadow, ProjectileStyle.orb),
  'kassadin': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.voidElement),
  'katarina': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.blood),
  'kayle': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.light, ProjectileStyle.blade),
  'kayn': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.shadow),
  'kennen': _ChampBaseProfile(AttackStyle.thrownBlade, VfxElement.lightning, ProjectileStyle.blade),
  'khazix': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.voidElement),
  'kindred': _ChampBaseProfile(AttackStyle.bowArrow, VfxElement.shadow, ProjectileStyle.arrow),
  'kogmaw': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.voidElement, ProjectileStyle.orb),

  // L
  'leesin': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.wind),
  'leona': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.light),
  'lillia': _ChampBaseProfile(AttackStyle.spearThrust, VfxElement.nature),
  'lissandra': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.ice, ProjectileStyle.orb),
  'lucian': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.light, ProjectileStyle.bullet),
  'lulu': _ChampBaseProfile(AttackStyle.musicWave, VfxElement.nature, ProjectileStyle.orb),
  'lux': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.light, ProjectileStyle.orb),

  // M
  'malzahar': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.voidElement, ProjectileStyle.orb),
  'maokai': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.nature),
  'missfortune': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.fire, ProjectileStyle.bullet),
  'mordekaiser': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.shadow),
  'morgana': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.shadow, ProjectileStyle.orb),

  // N
  'nami': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.ice, ProjectileStyle.orb),
  'neeko': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.nature, ProjectileStyle.orb),
  'nidalee': _ChampBaseProfile(AttackStyle.thrownBlade, VfxElement.nature, ProjectileStyle.spear),
  'nunu': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.ice),

  // O
  'olaf': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.ice),
  'orianna': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.hextech, ProjectileStyle.orb),
  'ornn': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.fire),

  // P
  'pantheon': _ChampBaseProfile(AttackStyle.spearThrust, VfxElement.fire),
  'poppy': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.light),
  'pyke': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.shadow),

  // Q
  'qiyana': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.wind),
  'quinn': _ChampBaseProfile(AttackStyle.bowArrow, VfxElement.light, ProjectileStyle.arrow),

  // R
  'reksai': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.voidElement),
  'rengar': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.blood),
  'riven': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.wind),
  'ryze': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.hextech, ProjectileStyle.orb),

  // S
  'samira': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.blood, ProjectileStyle.bullet),
  'sejuani': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.ice),
  'senna': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.shadow, ProjectileStyle.bullet),
  'seraphine': _ChampBaseProfile(AttackStyle.musicWave, VfxElement.music, ProjectileStyle.musicNote),
  'sett': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.fire),
  'shaco': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.shadow),
  'shen': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.hextech),
  'shiohyu': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.nature),
  'shyvana': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.fire),
  'singed': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.nature),
  'sion': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.blood),
  'skarner': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.sand),
  'sohm': _ChampBaseProfile(AttackStyle.dragonBreath, VfxElement.ice, ProjectileStyle.orb),
  'sona': _ChampBaseProfile(AttackStyle.musicWave, VfxElement.music, ProjectileStyle.musicNote),
  'soraka': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.light, ProjectileStyle.orb),
  'swain': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.fire, ProjectileStyle.fireball),
  'syfen': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.shadow),
  'sylas': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.hextech),

  // T
  'tahmkench': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.sand),
  'talon': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.blood),
  'taric': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.light),
  'teemo': _ChampBaseProfile(AttackStyle.bowArrow, VfxElement.nature, ProjectileStyle.arrow),
  'terra': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.sand),
  'thresh': _ChampBaseProfile(AttackStyle.spearThrust, VfxElement.shadow),
  'tristana': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.fire, ProjectileStyle.bullet),
  'trundle': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.ice),
  'twistedfate': _ChampBaseProfile(AttackStyle.thrownBlade, VfxElement.lightning, ProjectileStyle.card),
  'twitch': _ChampBaseProfile(AttackStyle.bowArrow, VfxElement.nature, ProjectileStyle.arrow),

  // U
  'urgot': _ChampBaseProfile(AttackStyle.gunBullet, VfxElement.nature, ProjectileStyle.bullet),

  // V
  'varus': _ChampBaseProfile(AttackStyle.bowArrow, VfxElement.fire, ProjectileStyle.arrow),
  'vayne': _ChampBaseProfile(AttackStyle.bowArrow, VfxElement.light, ProjectileStyle.arrow),
  'veigar': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.voidElement, ProjectileStyle.orb),
  'vex': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.shadow, ProjectileStyle.orb),
  'vi': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.hextech),
  'viego': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.shadow),
  'viktor': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.hextech, ProjectileStyle.orb),
  'vladimir': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.blood, ProjectileStyle.orb),
  'volibear': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.lightning),

  // W
  'warwick': _ChampBaseProfile(AttackStyle.beastClaw, VfxElement.blood),
  'wukong': _ChampBaseProfile(AttackStyle.spearThrust, VfxElement.sand),

  // X
  'xayah': _ChampBaseProfile(AttackStyle.bowArrow, VfxElement.nature, ProjectileStyle.blade),
  'xinzhao': _ChampBaseProfile(AttackStyle.spearThrust, VfxElement.light),

  // Y
  'yasuo': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.wind),
  'yone': _ChampBaseProfile(AttackStyle.swordSlash, VfxElement.shadow),
  'yorick': _ChampBaseProfile(AttackStyle.heavySlam, VfxElement.shadow),
  'yuumi': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.music, ProjectileStyle.musicNote),

  // Z
  'zac': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.nature),
  'zed': _ChampBaseProfile(AttackStyle.twinDagger, VfxElement.shadow),
  'ziggs': _ChampBaseProfile(AttackStyle.thrownBlade, VfxElement.fire, ProjectileStyle.rocket),
  'zilean': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.lightning, ProjectileStyle.orb),
  'zippy': _ChampBaseProfile(AttackStyle.brawlerPunch, VfxElement.sand),
  'zoe': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.light, ProjectileStyle.orb),
  'zyra': _ChampBaseProfile(AttackStyle.magicOrb, VfxElement.nature, ProjectileStyle.orb),
};
