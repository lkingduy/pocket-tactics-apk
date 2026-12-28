import 'package:flutter/painting.dart';
import '../data/champion_combat_profiles.dart';
import 'set_definition.dart';

enum UnitAnimState { idle, walk, attack, cast, hit, death }

class CombatUnit {
  final String uid;
  final String championId;
  final String name;
  final int team; // 0 = player (bottom), 1 = enemy (top)
  final int starLevel;
  final bool isChosen;
  final bool isPvE;
  final bool isSummon;
  final String? pveSpriteKey;
  final int cost;
  final List<String> traits;
  final String spriteArchetype;
  final Color primaryColor;
  final Color secondaryColor;
  final Color accentColor;
  final AbilityDefinition ability;
  final ChampionCombatProfile combatProfile;
  List<String> itemIds;
  final List<String> thiefTempItems;

  // Grid & smooth visual position
  int row;
  int col;
  double visualRow;
  double visualCol;

  // Combat stats
  double maxHp;
  double hp;
  double displayHp; // Delayed white/gold ghost HP bar for 2.5D TFT combat polish
  double shield;
  double ad;
  double ap; // 100 base = 1.0x multiplier
  double baseAttackSpeed;
  double attackSpeed;
  int range;
  double armor;
  double mr;
  double mana;
  double maxMana;
  double lifesteal;
  double critChance;
  double critDamage; // 1.40 base (TFT 140%)
  double manaPerSec;
  double damageAmp;
  double damageReduction;

  // Passives from items
  bool hasBurn;
  bool hasGiantSlayer;
  bool hasSpellCrit;
  bool hasRevive;
  bool reviveUsed;
  bool hasGuinsoo;
  bool hasTitans;
  bool hasArchangels;
  bool hasShojin;
  bool hasBlueBuff;
  bool hasNashors;
  bool hasStatikk;
  bool hasRunaans;
  bool hasLastWhisper;
  bool hasGunblade;
  bool hasBloodthirster;
  bool hasSteraks;
  bool hasEdgeOfNight;
  bool hasProtectorsVow;
  bool hasCrownguard;
  bool hasSunfire;
  bool hasIonicSpark;
  bool hasEvenshroud;
  bool hasBramble;
  bool hasDragonsClaw;
  bool hasGargoyle;
  bool hasRedemption;
  bool hasQuicksilver;
  bool hasSteadfast;
  bool hasGuardbreaker;
  bool hasWarmogs;
  bool hasRadiantWarmogs;
  bool hasShadowSelfBurn;
  bool hasTacticiansCape;
  bool hasTacticiansShield;
  bool hasZhonyas;
  bool hasAscension;
  bool hasTrickstersClone;
  bool hasGoldCollector;
  bool hasSnipersFocus;
  bool hasLudens;
  bool hasMogulsMail;
  bool hasSilvermere;

  // Item stack counters & timers
  int guinsooStacks;
  int titanStacks;
  int archangelStacks;
  int gargoyleTargetCount;
  int qssStacks;
  int statikkCounter;
  int mogulsStacks;
  double archangelTimer;
  int attackCount;
  double sunfireTimer;
  double sunfireArcTimer;
  double? sunfireTargetRow;
  double? sunfireTargetCol;
  double bramblePulseAnim;
  double btTriggerAnim;
  double sterakTriggerAnim;
  double vowTriggerAnim;
  double crownguardTriggerAnim;
  double redemptionTimer;
  double dclawTimer;
  double warmogsRegenTimer;
  double capeGoldTimer;
  double ascensionTimer;
  double brambleCd;
  double qssTickTimer;
  bool edgeOfNightTriggered;
  bool btShieldTriggered;
  bool sterakTriggered;
  bool vowTriggered;
  bool crownguardTriggered;
  bool zhonyasTriggered;
  bool ascensionTriggered;
  double crownguardTimer;
  double nashorTimer;
  double guardbreakerTimer;
  double modelScale;
  double bonusArmorTemp;
  double bonusMrTemp;

  // Status / CC timers
  double stunTimer;
  double knockupTimer;
  double knockupHeight;
  double freezeTimer;
  double chillTimer;
  String? tauntTargetId;
  double tauntTimer;
  double untargetableTimer;
  double sunderTimer;
  double shredTimer;
  double woundTimer;
  double burnTimer;
  double burnTickAcc;
  double asBuffTimer;
  double asBuffAmount;
  double ccImmuneTimer;
  double spinTimer;
  double spinTickAcc;
  double invulnTimer;

  // Trait combat fields
  int castCount;
  int wildStacks;
  bool wildUndodgeable;
  int duelistStacks;
  double duelistAsPerStack;
  double manaLockTimer;
  double divineTimer;
  int divineAttackCount;
  double rangerAsBonus;
  double baseAd;
  bool shapeshifterTransformed;
  bool nobleBuffed;
  bool imperialEmpowered;
  bool thresholdTriggered;
  bool rogueDashed;
  bool reviverUsed;
  double dodgeChance;
  double magicDamageReduction;
  double flatDamageBlock;
  double maxHitDamageCap;
  double sniperBonusPerHex;
  double extraStrikeChance;
  bool bastionActive;
  double bastionBonusArmor;
  double bastionBonusMr;
  double elderwoodTimer;
  int elderwoodStacks;
  bool chemtechTriggered;
  double chemtechHoTTimer;
  double challengerBuffTimer;
  double rangerTimer;
  bool rangerSurgeActive;
  double rangerSurgeTimer;
  int demonManaBurnChance;
  int glacialFreezeChance;
  double trueDamageRatio;
  int pentakillTakedowns;
  double jadeHealTimer;
  bool isMageDoubleCast;
  bool spiritBuffSent;
  bool krugEnraged;
  double healingShieldMult;
  int cannoneerCounter;
  int whispersStacks;
  double dazzledTimer;
  double poisonTimer;
  bool bossTriggered;
  bool divineAscended;
  bool soulboundSpirit;
  bool covenLeader;
  bool scalescornEligible;
  int kdaTier;
  double kdaDecayAsTimer;
  double kdaDecayAsAmount;
  double mascotTimer;
  bool starcallerSent;
  bool hellionRevived;
  double thornReflectRatio;
  final Map<String, double> traitTimers;
  final Map<String, int> traitCounters;
  int permanentHpBonus;
  int permanentAdBonus;
  int permanentApBonus;
  double executeThreshold;
  bool darkinPossessed;
  bool luchadorTriggered;
  bool formTransformed;
  bool worldEnderRevived;
  int beeCount;
  String? sourceUnitId;

  // Damage meter stats
  double physDamageDealt;
  double magicDamageDealt;
  double trueDamageDealt;
  double damageBlocked;
  double healingDone;

  // State timers & animation
  double attackCooldown;
  double moveCooldown;
  double hitFlash;
  double castFlash;
  double castAnim; // 0..1 spell cast animation pulse
  double attackAnim; // 0..1 swing pulse
  double hopHeight; // visual jump offset while moving
  double walkPhase; // continuous cycle for walk bounce & lean
  double deathProgress; // 0..1 collapse/fade animation when dead
  double recoilOffsetX; // hit knockback kick X
  double recoilOffsetY; // hit knockback kick Y
  Color hitTintColor; // tinted flash based on incoming damage type/crit
  double walkDustTimer; // footstep dust particle emitter
  double impactScalePulse; // brief pop scale when hit or critting
  double attackSide; // alternates 1.0 / -1.0 for left-right punches/slashes/daggers
  double attackTargetRow;
  double attackTargetCol;
  double castJumpHeight; // vertical leap height for leapSlam / channelSky
  double spinAngle; // accumulated radians for spin cast motion
  double afterimageTimer; // 0..1 fades ghost silhouettes after dash/blink
  double dashFromRow;
  double dashFromCol;
  double castChannelTimer; // sustained recoil/channel glow timer
  UnitAnimState animState;
  bool onSpotlight; // Set 10 spotlight hex
  double lungeOffsetX;
  double lungeOffsetY;
  bool facingRight;
  bool jumped;
  bool alive;
  String? targetId;
  double lastDeathRow;
  double lastDeathCol;

  CombatUnit({
    required this.uid,
    required this.championId,
    required this.name,
    required this.team,
    required this.starLevel,
    required this.isChosen,
    this.isPvE = false,
    this.isSummon = false,
    this.pveSpriteKey,
    this.cost = 1,
    List<String>? traits,
    required this.spriteArchetype,
    required this.primaryColor,
    required this.secondaryColor,
    required this.accentColor,
    required this.ability,
    ChampionCombatProfile? combatProfile,
    required List<String> itemIds,
    List<String>? thiefTempItems,
    required this.row,
    required this.col,
    required this.maxHp,
    required this.ad,
    required this.ap,
    required this.attackSpeed,
    required this.range,
    required this.armor,
    required this.mr,
    required this.mana,
    required this.maxMana,
    this.shield = 0,
    this.lifesteal = 0,
    this.critChance = 0.25,
    this.critDamage = 1.40,
    this.manaPerSec = 0,
    this.damageAmp = 0,
    this.damageReduction = 0,
    this.hasBurn = false,
    this.hasGiantSlayer = false,
    this.hasSpellCrit = false,
    this.hasRevive = false,
    this.reviveUsed = false,
    this.hasGuinsoo = false,
    this.hasTitans = false,
    this.hasArchangels = false,
    this.hasShojin = false,
    this.hasBlueBuff = false,
    this.hasNashors = false,
    this.hasStatikk = false,
    this.hasRunaans = false,
    this.hasLastWhisper = false,
    this.hasGunblade = false,
    this.hasBloodthirster = false,
    this.hasSteraks = false,
    this.hasEdgeOfNight = false,
    this.hasProtectorsVow = false,
    this.hasCrownguard = false,
    this.hasSunfire = false,
    this.hasIonicSpark = false,
    this.hasEvenshroud = false,
    this.hasBramble = false,
    this.hasDragonsClaw = false,
    this.hasGargoyle = false,
    this.hasRedemption = false,
    this.hasQuicksilver = false,
    this.hasSteadfast = false,
    this.hasGuardbreaker = false,
    this.hasWarmogs = false,
    this.hasRadiantWarmogs = false,
    this.hasShadowSelfBurn = false,
    this.hasTacticiansCape = false,
    this.hasTacticiansShield = false,
    this.hasZhonyas = false,
    this.hasAscension = false,
    this.hasTrickstersClone = false,
    this.hasGoldCollector = false,
    this.hasSnipersFocus = false,
    this.hasLudens = false,
    this.hasMogulsMail = false,
    this.hasSilvermere = false,
    this.guinsooStacks = 0,
    this.titanStacks = 0,
    this.archangelStacks = 0,
    this.gargoyleTargetCount = 0,
    this.qssStacks = 0,
    this.statikkCounter = 0,
    this.mogulsStacks = 0,
    this.archangelTimer = 0,
    this.attackCount = 0,
    this.sunfireTimer = 0.8,
    this.sunfireArcTimer = 0,
    this.sunfireTargetRow,
    this.sunfireTargetCol,
    this.bramblePulseAnim = 0,
    this.btTriggerAnim = 0,
    this.sterakTriggerAnim = 0,
    this.vowTriggerAnim = 0,
    this.crownguardTriggerAnim = 0,
    this.redemptionTimer = 2.5,
    this.dclawTimer = 2.0,
    this.warmogsRegenTimer = 1.0,
    this.capeGoldTimer = 10.0,
    this.ascensionTimer = 12.0,
    this.brambleCd = 0,
    this.qssTickTimer = 2.0,
    this.edgeOfNightTriggered = false,
    this.btShieldTriggered = false,
    this.sterakTriggered = false,
    this.vowTriggered = false,
    this.crownguardTriggered = false,
    this.zhonyasTriggered = false,
    this.ascensionTriggered = false,
    this.crownguardTimer = 8.0,
    this.nashorTimer = 0,
    this.guardbreakerTimer = 0,
    this.modelScale = 1.0,
    this.bonusArmorTemp = 0,
    this.bonusMrTemp = 0,
    this.stunTimer = 0,
    this.knockupTimer = 0,
    this.knockupHeight = 0,
    this.freezeTimer = 0,
    this.chillTimer = 0,
    this.tauntTargetId,
    this.tauntTimer = 0,
    this.untargetableTimer = 0,
    this.sunderTimer = 0,
    this.shredTimer = 0,
    this.woundTimer = 0,
    this.burnTimer = 0,
    this.burnTickAcc = 0,
    this.asBuffTimer = 0,
    this.asBuffAmount = 0,
    this.ccImmuneTimer = 0,
    this.spinTimer = 0,
    this.spinTickAcc = 0,
    this.invulnTimer = 0,
    this.castCount = 0,
    this.wildStacks = 0,
    this.wildUndodgeable = false,
    this.duelistStacks = 0,
    this.duelistAsPerStack = 0.12,
    this.manaLockTimer = 0,
    this.divineTimer = 0,
    this.divineAttackCount = 0,
    this.rangerAsBonus = 0.65,
    double? baseAd,
    this.shapeshifterTransformed = false,
    this.nobleBuffed = false,
    this.imperialEmpowered = false,
    this.thresholdTriggered = false,
    this.rogueDashed = false,
    this.reviverUsed = false,
    this.dodgeChance = 0.0,
    this.magicDamageReduction = 0.0,
    this.flatDamageBlock = 0.0,
    this.maxHitDamageCap = 0.0,
    this.sniperBonusPerHex = 0.0,
    this.extraStrikeChance = 0.0,
    this.bastionActive = false,
    this.bastionBonusArmor = 0.0,
    this.bastionBonusMr = 0.0,
    this.elderwoodTimer = 2.0,
    this.elderwoodStacks = 0,
    this.chemtechTriggered = false,
    this.chemtechHoTTimer = 0,
    this.challengerBuffTimer = 0,
    this.rangerTimer = 3.0,
    this.rangerSurgeActive = false,
    this.rangerSurgeTimer = 0,
    this.demonManaBurnChance = 0,
    this.glacialFreezeChance = 0,
    this.trueDamageRatio = 0,
    this.pentakillTakedowns = 0,
    this.jadeHealTimer = 2.0,
    this.isMageDoubleCast = false,
    this.spiritBuffSent = false,
    this.krugEnraged = false,
    this.healingShieldMult = 1.0,
    this.cannoneerCounter = 0,
    this.whispersStacks = 0,
    this.dazzledTimer = 0.0,
    this.poisonTimer = 0.0,
    this.bossTriggered = false,
    this.divineAscended = false,
    this.soulboundSpirit = false,
    this.covenLeader = false,
    this.scalescornEligible = false,
    this.kdaTier = 0,
    this.kdaDecayAsTimer = 0.0,
    this.kdaDecayAsAmount = 0.0,
    this.mascotTimer = 2.0,
    this.starcallerSent = false,
    this.hellionRevived = false,
    this.thornReflectRatio = 0.0,
    Map<String, double>? traitTimers,
    Map<String, int>? traitCounters,
    this.permanentHpBonus = 0,
    this.permanentAdBonus = 0,
    this.permanentApBonus = 0,
    this.executeThreshold = 0.0,
    this.darkinPossessed = false,
    this.luchadorTriggered = false,
    this.formTransformed = false,
    this.worldEnderRevived = false,
    this.beeCount = 0,
    this.sourceUnitId,
    this.physDamageDealt = 0,
    this.magicDamageDealt = 0,
    this.trueDamageDealt = 0,
    this.damageBlocked = 0,
    this.healingDone = 0,
    this.attackCooldown = 0.2,
    this.moveCooldown = 0.0,
    this.hitFlash = 0,
    this.castFlash = 0,
    this.castAnim = 0,
    this.attackAnim = 0,
    this.hopHeight = 0,
    this.walkPhase = 0,
    this.deathProgress = 0,
    this.recoilOffsetX = 0,
    this.recoilOffsetY = 0,
    this.hitTintColor = const Color(0xFFFFFFFF),
    this.walkDustTimer = 0,
    this.impactScalePulse = 0,
    this.attackSide = 1.0,
    this.castJumpHeight = 0,
    this.spinAngle = 0,
    this.afterimageTimer = 0,
    this.castChannelTimer = 0,
    this.animState = UnitAnimState.idle,
    this.onSpotlight = false,
    this.lungeOffsetX = 0,
    this.lungeOffsetY = 0,
    this.facingRight = true,
    this.jumped = false,
    this.alive = true,
    this.targetId,
  })  : traits = traits ?? const [],
        traitTimers = traitTimers ?? <String, double>{},
        traitCounters = traitCounters ?? <String, int>{},
        itemIds = List<String>.from(itemIds),
        thiefTempItems = thiefTempItems ?? [],
        combatProfile = combatProfile ??
            ChampionCombatProfile.resolve(
              name: name,
              range: range,
              spriteArchetype: spriteArchetype,
              ability: ability,
              pveSpriteKey: pveSpriteKey,
            ),
        baseAd = baseAd ?? ad,
        baseAttackSpeed = attackSpeed,
        hp = maxHp,
        displayHp = maxHp,
        visualRow = row.toDouble(),
        visualCol = col.toDouble(),
        attackTargetRow = row.toDouble(),
        attackTargetCol = col.toDouble(),
        dashFromRow = row.toDouble(),
        dashFromCol = col.toDouble(),
        lastDeathRow = row.toDouble(),
        lastDeathCol = col.toDouble();

  bool get isStunned => stunTimer > 0 || knockupTimer > 0 || freezeTimer > 0;
  bool get isUntargetable => untargetableTimer > 0;
  double get totalDamageDealt => physDamageDealt + magicDamageDealt + trueDamageDealt;
  double get effectiveAttackSpeed {
    double asMult = 1.0 +
        guinsooStacks * 0.05 +
        wildStacks * 0.10 +
        duelistStacks * duelistAsPerStack;
    if (nashorTimer > 0) asMult += 0.40;
    if (asBuffTimer > 0) asMult += asBuffAmount;
    if (kdaDecayAsTimer > 0) asMult += kdaDecayAsAmount * (kdaDecayAsTimer / 8.0).clamp(0.0, 1.0);
    if (challengerBuffTimer > 0) asMult += 0.55;
    if (rangerSurgeActive) asMult += rangerAsBonus;
    if (chillTimer > 0) asMult *= 0.50;
    return (baseAttackSpeed * asMult).clamp(0.35, 5.0);
  }
}

class DamageMeterEntry {
  final String unitId;
  final String championId;
  final String name;
  final int team;
  final int starLevel;
  final double physDamage;
  final double magicDamage;
  final double trueDamage;
  final double blocked;
  final double healed;

  const DamageMeterEntry({
    required this.unitId,
    required this.championId,
    required this.name,
    required this.team,
    required this.starLevel,
    required this.physDamage,
    required this.magicDamage,
    required this.trueDamage,
    required this.blocked,
    required this.healed,
  });

  double get totalDamage => physDamage + magicDamage + trueDamage;
}

class Projectile {
  final String id;
  final int team;
  final double fromRow;
  final double fromCol;
  final double toRow;
  final double toCol;
  final Color color;
  final bool isSpell;
  final ProjectileStyle style;
  final VfxElement element;
  final double scale;
  final bool returning;
  final double arcHeight; // parabolic vertical arc in screen pixels
  double trailTimer;
  double spinPhase;
  final void Function()? onImpact;
  double progress; // 0..1
  final double speed;

  Projectile({
    required this.id,
    required this.team,
    required this.fromRow,
    required this.fromCol,
    required this.toRow,
    required this.toCol,
    required this.color,
    this.isSpell = false,
    this.style = ProjectileStyle.orb,
    this.element = VfxElement.hextech,
    this.scale = 1.0,
    this.returning = false,
    this.arcHeight = 0.0,
    this.trailTimer = 0.0,
    this.spinPhase = 0.0,
    this.onImpact,
    this.progress = 0,
    this.speed = 6.2,
  });
}

enum ParticleShape { spark, diamond, ring, flame, shard, smoke, star, plus }

class CombatParticle {
  double row;
  double col;
  double vRow;
  double vCol;
  double z; // height above ground in logical px
  double vz; // vertical velocity in px/s
  final double gravity;
  final double drag;
  final double size;
  final double endSize;
  final Color color;
  final Color? coreColor;
  double age;
  final double duration;
  double rotation;
  final double vRot;
  final ParticleShape shape;
  final bool additive;
  final bool bounceOnGround;

  CombatParticle({
    required this.row,
    required this.col,
    required this.vRow,
    required this.vCol,
    this.z = 0.0,
    this.vz = 0.0,
    this.gravity = 0.0,
    this.drag = 2.5,
    required this.size,
    required this.endSize,
    required this.color,
    this.coreColor,
    this.age = 0.0,
    required this.duration,
    this.rotation = 0.0,
    this.vRot = 0.0,
    this.shape = ParticleShape.spark,
    this.additive = true,
    this.bounceOnGround = false,
  });

  double get t => (age / duration).clamp(0.0, 1.0);
  bool get done => age >= duration;
}

enum VfxType {
  ring,
  burst,
  heal,
  shield,
  spinSlash,
  laserBeam,
  meteor,
  lightningArc,
  iceNova,
  knockupCrack,
  dashTrail,
  starMerge,
  orbPop,
  eliminationBoom,
  goldSpark,
  // Style-specific attack & signature ability VFX
  swordArc,
  heavyCrack,
  daggerCross,
  spearPierce,
  punchShock,
  clawRake,
  muzzleFlash,
  hookChain,
  sniperLine,
  coneBarrage,
  tornadoWave,
  executeMark,
  shadowClone,
  timeDome,
  skyPillar,
  dragonCone,
  runeCircle,
  musicPulse,
  hexShield,
  groundScorch,
}

class VisualEffect {
  final VfxType type;
  final double row;
  final double col;
  final double? fromRow;
  final double? fromCol;
  final double? toRow;
  final double? toCol;
  final double radiusHex;
  final Color color;
  final Color? secondaryColor;
  final double angle;
  double age;
  final double duration;

  VisualEffect({
    required this.type,
    required this.row,
    required this.col,
    this.fromRow,
    this.fromCol,
    this.toRow,
    this.toCol,
    required this.radiusHex,
    required this.color,
    this.secondaryColor,
    this.angle = 0.0,
    this.age = 0,
    this.duration = 0.45,
  });

  double get t => (age / duration).clamp(0.0, 1.0);
  bool get done => age >= duration;
}

class ScheduledCombatAction {
  double delay;
  final void Function() action;

  ScheduledCombatAction({
    required this.delay,
    required this.action,
  });
}

class FloatingText {
  final String text;
  final double row;
  final double col;
  final Color color;
  final bool isBig;
  final bool isCrit;
  final bool isHeal;
  final double driftX;
  double age;
  final double duration;

  FloatingText({
    required this.text,
    required this.row,
    required this.col,
    required this.color,
    this.isBig = false,
    this.isCrit = false,
    this.isHeal = false,
    this.driftX = 0.0,
    this.age = 0,
    this.duration = 0.78,
  });

  double get t => (age / duration).clamp(0.0, 1.0);
  bool get done => age >= duration;
}

class CombatResult {
  final int winnerTeam; // 0 = player, 1 = enemy, -1 = draw
  final int team0Survivors;
  final int team1Survivors;
  final int damageToLoser;
  final bool isOvertime;
  final double duration;
  final int starcallerHealTeam0;
  final int starcallerHealTeam1;
  final int killsTeam0;
  final int killsTeam1;
  final double totalDamageTeam0;
  final double totalDamageTeam1;
  final int totalCastsTeam0;
  final int totalCastsTeam1;
  final int totalDeaths;

  const CombatResult({
    required this.winnerTeam,
    required this.team0Survivors,
    required this.team1Survivors,
    required this.damageToLoser,
    required this.isOvertime,
    required this.duration,
    this.starcallerHealTeam0 = 0,
    this.starcallerHealTeam1 = 0,
    this.killsTeam0 = 0,
    this.killsTeam1 = 0,
    this.totalDamageTeam0 = 0,
    this.totalDamageTeam1 = 0,
    this.totalCastsTeam0 = 0,
    this.totalCastsTeam1 = 0,
    this.totalDeaths = 0,
  });
}
