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

  // Passives from items (stackable counts + compatibility getters/setters)
  bool hasBurn;
  int giantSlayerCount;
  bool get hasGiantSlayer => giantSlayerCount > 0;
  set hasGiantSlayer(bool v) => giantSlayerCount = v ? (giantSlayerCount > 0 ? giantSlayerCount : 1) : 0;
  bool hasSpellCrit;
  bool innateSpellCrit;
  bool hasRevive;
  bool reviveUsed;
  int guinsooCount;
  bool get hasGuinsoo => guinsooCount > 0;
  set hasGuinsoo(bool v) => guinsooCount = v ? (guinsooCount > 0 ? guinsooCount : 1) : 0;
  int titansCount;
  bool get hasTitans => titansCount > 0;
  set hasTitans(bool v) => titansCount = v ? (titansCount > 0 ? titansCount : 1) : 0;
  int archangelsCount;
  bool get hasArchangels => archangelsCount > 0;
  set hasArchangels(bool v) => archangelsCount = v ? (archangelsCount > 0 ? archangelsCount : 1) : 0;
  int shojinCount;
  bool get hasShojin => shojinCount > 0;
  set hasShojin(bool v) => shojinCount = v ? (shojinCount > 0 ? shojinCount : 1) : 0;
  int blueBuffCount;
  bool get hasBlueBuff => blueBuffCount > 0;
  set hasBlueBuff(bool v) => blueBuffCount = v ? (blueBuffCount > 0 ? blueBuffCount : 1) : 0;
  int nashorsCount;
  bool get hasNashors => nashorsCount > 0;
  set hasNashors(bool v) => nashorsCount = v ? (nashorsCount > 0 ? nashorsCount : 1) : 0;
  int statikkCount;
  bool get hasStatikk => statikkCount > 0;
  set hasStatikk(bool v) => statikkCount = v ? (statikkCount > 0 ? statikkCount : 1) : 0;
  int runaansCount;
  bool get hasRunaans => runaansCount > 0;
  set hasRunaans(bool v) => runaansCount = v ? (runaansCount > 0 ? runaansCount : 1) : 0;
  bool hasLastWhisper;
  int gunbladeCount;
  bool get hasGunblade => gunbladeCount > 0;
  set hasGunblade(bool v) => gunbladeCount = v ? (gunbladeCount > 0 ? gunbladeCount : 1) : 0;
  int bloodthirsterCount;
  bool get hasBloodthirster => bloodthirsterCount > 0;
  set hasBloodthirster(bool v) => bloodthirsterCount = v ? (bloodthirsterCount > 0 ? bloodthirsterCount : 1) : 0;
  int steraksCount;
  bool get hasSteraks => steraksCount > 0;
  set hasSteraks(bool v) => steraksCount = v ? (steraksCount > 0 ? steraksCount : 1) : 0;
  bool hasEdgeOfNight;
  int vowCount;
  bool get hasProtectorsVow => vowCount > 0;
  set hasProtectorsVow(bool v) => vowCount = v ? (vowCount > 0 ? vowCount : 1) : 0;
  int crownguardCount;
  bool get hasCrownguard => crownguardCount > 0;
  set hasCrownguard(bool v) => crownguardCount = v ? (crownguardCount > 0 ? crownguardCount : 1) : 0;
  int sunfireCount;
  bool get hasSunfire => sunfireCount > 0;
  set hasSunfire(bool v) => sunfireCount = v ? (sunfireCount > 0 ? sunfireCount : 1) : 0;
  bool hasIonicSpark;
  int evenshroudCount;
  bool get hasEvenshroud => evenshroudCount > 0;
  set hasEvenshroud(bool v) => evenshroudCount = v ? (evenshroudCount > 0 ? evenshroudCount : 1) : 0;
  int brambleCount;
  bool get hasBramble => brambleCount > 0;
  set hasBramble(bool v) => brambleCount = v ? (brambleCount > 0 ? brambleCount : 1) : 0;
  int dclawCount;
  bool get hasDragonsClaw => dclawCount > 0;
  set hasDragonsClaw(bool v) => dclawCount = v ? (dclawCount > 0 ? dclawCount : 1) : 0;
  int gargoyleCount;
  bool get hasGargoyle => gargoyleCount > 0;
  set hasGargoyle(bool v) => gargoyleCount = v ? (gargoyleCount > 0 ? gargoyleCount : 1) : 0;
  int redemptionCount;
  bool get hasRedemption => redemptionCount > 0;
  set hasRedemption(bool v) => redemptionCount = v ? (redemptionCount > 0 ? redemptionCount : 1) : 0;
  int qssCount;
  bool get hasQuicksilver => qssCount > 0;
  set hasQuicksilver(bool v) => qssCount = v ? (qssCount > 0 ? qssCount : 1) : 0;
  bool hasSteadfast;
  int guardbreakerCount;
  bool get hasGuardbreaker => guardbreakerCount > 0;
  set hasGuardbreaker(bool v) => guardbreakerCount = v ? (guardbreakerCount > 0 ? guardbreakerCount : 1) : 0;
  int warmogsCount;
  bool get hasWarmogs => warmogsCount > 0;
  set hasWarmogs(bool v) => warmogsCount = v ? (warmogsCount > 0 ? warmogsCount : 1) : 0;
  int radWarmogsCount;
  bool get hasRadiantWarmogs => radWarmogsCount > 0;
  set hasRadiantWarmogs(bool v) => radWarmogsCount = v ? (radWarmogsCount > 0 ? radWarmogsCount : 1) : 0;
  bool hasShadowSelfBurn;
  bool hasTacticiansCape;
  bool hasTacticiansShield;
  bool hasZhonyas;
  bool hasAscension;
  bool hasTrickstersClone;
  bool hasGoldCollector;
  int snipersFocusCount;
  bool get hasSnipersFocus => snipersFocusCount > 0;
  set hasSnipersFocus(bool v) => snipersFocusCount = v ? (snipersFocusCount > 0 ? snipersFocusCount : 1) : 0;
  bool hasLudens;
  bool hasMogulsMail;
  bool hasSilvermere;

  // Radiant item counts (for 1.5x passive scaling)
  int radiantGuinsooCount;
  int radiantArchangelsCount;
  int radiantShojinCount;
  int radiantTitansCount;
  int radiantCrownguardCount;
  int radiantBlueBuffCount;
  int radiantBloodthirsterCount;
  int radiantSunfireCount;
  int radiantRedemptionCount;
  int radiantGargoyleCount;
  int radiantDclawCount;
  int radiantBrambleCount;
  int radiantNashorsCount;
  int radiantRunaansCount;
  int radiantGiantSlayerCount;
  int radiantGunbladeCount;
  int radiantEdgeOfNightCount;
  int radiantSteraksCount;
  int radiantStatikkCount;
  int radiantIonicSparkCount;
  int radiantVowCount;
  int radiantAdaptiveHelmCount;
  int radiantHojCount;
  int radiantSteadfastCount;
  int radiantEvenshroudCount;
  int radiantQssCount;
  int radiantGuardbreakerCount;
  int radiantRedBuffCount;
  int radiantMorelloCount;
  int radiantLastWhisperCount;

  // Special Artifact, Support, Shadow & Seasonal item flags/timers
  bool hasManazane;
  bool manazaneTriggered;
  double manazaneTimer;
  bool hasDeathsDefiance;
  double ddBleedPool;
  bool hasShimmerGold;
  int shimmerGoldEarned;
  bool hasExecute15;
  bool hasInkFury;
  bool hasShadowCritRecoil;
  bool hasShadowAttackBurn;
  bool hasBanshees;
  double evenshroudBuffTimer;
  double evenshroudAppliedBonus;
  double blueBuffAmpTimer;
  double combatHealAndShieldReceived;
  final Set<String> triggeredLowHpTraits;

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
  double disarmTimer;
  double tempDodgeTimer;
  double untargetableTimer;
  double sunderTimer;
  double shredTimer;
  double woundTimer;
  double burnTimer;
  double burnTickAcc;
  double asBuffTimer;
  double asBuffAmount;
  double ccImmuneTimer;
  double ccGraceTimer;
  bool spinCcApplied;
  double spinTimer;
  double spinTickAcc;
  double invulnTimer;
  double tempDrAmount;
  double tempDrTimer;
  double dotDps;
  double dotTimer;
  double dotTickAcc;
  bool dotIsMagic;
  String? dotSourceId;
  bool hasRfc;
  bool hasWitsEnd;
  bool hasLichBane;
  bool lichBaneReady;
  bool hasFishbones;
  bool hasBlightingJewel;
  bool hasInnervatingLocket;
  bool hasEternalWinter;
  bool hasUnendingDespair;
  bool hasObsidianCleaver;
  bool hasHullcrusher;
  bool hasHorizonFocus;
  bool hasProwlersClaw;
  bool hasShadowGargoyle;
  bool hasExoChassis;
  bool hasUnstableChemtech;
  bool hasMoonstone;
  double shdGargoyleTimer;
  double moonstoneTimer;
  double innervatingLocketCd;
  int eternalWinterHits;
  final Map<String, int> eternalWinterHitsByAttacker;
  double prevShieldAmount;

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
    bool hasGiantSlayer = false,
    int? giantSlayerCount,
    this.hasSpellCrit = false,
    this.innateSpellCrit = false,
    this.hasRevive = false,
    this.reviveUsed = false,
    bool hasGuinsoo = false,
    int? guinsooCount,
    bool hasTitans = false,
    int? titansCount,
    bool hasArchangels = false,
    int? archangelsCount,
    bool hasShojin = false,
    int? shojinCount,
    bool hasBlueBuff = false,
    int? blueBuffCount,
    bool hasNashors = false,
    int? nashorsCount,
    bool hasStatikk = false,
    int? statikkCount,
    bool hasRunaans = false,
    int? runaansCount,
    this.hasLastWhisper = false,
    bool hasGunblade = false,
    int? gunbladeCount,
    bool hasBloodthirster = false,
    int? bloodthirsterCount,
    bool hasSteraks = false,
    int? steraksCount,
    this.hasEdgeOfNight = false,
    bool hasProtectorsVow = false,
    int? vowCount,
    bool hasCrownguard = false,
    int? crownguardCount,
    bool hasSunfire = false,
    int? sunfireCount,
    this.hasIonicSpark = false,
    bool hasEvenshroud = false,
    int? evenshroudCount,
    bool hasBramble = false,
    int? brambleCount,
    bool hasDragonsClaw = false,
    int? dclawCount,
    bool hasGargoyle = false,
    int? gargoyleCount,
    bool hasRedemption = false,
    int? redemptionCount,
    bool hasQuicksilver = false,
    int? qssCount,
    this.hasSteadfast = false,
    bool hasGuardbreaker = false,
    int? guardbreakerCount,
    bool hasWarmogs = false,
    int? warmogsCount,
    bool hasRadiantWarmogs = false,
    int? radWarmogsCount,
    this.hasShadowSelfBurn = false,
    this.hasTacticiansCape = false,
    this.hasTacticiansShield = false,
    this.hasZhonyas = false,
    this.hasAscension = false,
    this.hasTrickstersClone = false,
    this.hasGoldCollector = false,
    bool hasSnipersFocus = false,
    int? snipersFocusCount,
    this.hasLudens = false,
    this.hasMogulsMail = false,
    this.hasSilvermere = false,
    this.radiantGuinsooCount = 0,
    this.radiantArchangelsCount = 0,
    this.radiantShojinCount = 0,
    this.radiantTitansCount = 0,
    this.radiantCrownguardCount = 0,
    this.radiantBlueBuffCount = 0,
    this.radiantBloodthirsterCount = 0,
    this.radiantSunfireCount = 0,
    this.radiantRedemptionCount = 0,
    this.radiantGargoyleCount = 0,
    this.radiantDclawCount = 0,
    this.radiantBrambleCount = 0,
    this.radiantNashorsCount = 0,
    this.radiantRunaansCount = 0,
    this.radiantGiantSlayerCount = 0,
    this.radiantGunbladeCount = 0,
    this.radiantEdgeOfNightCount = 0,
    this.radiantSteraksCount = 0,
    this.radiantStatikkCount = 0,
    this.radiantIonicSparkCount = 0,
    this.radiantVowCount = 0,
    this.radiantAdaptiveHelmCount = 0,
    this.radiantHojCount = 0,
    this.radiantSteadfastCount = 0,
    this.radiantEvenshroudCount = 0,
    this.radiantQssCount = 0,
    this.radiantGuardbreakerCount = 0,
    this.radiantRedBuffCount = 0,
    this.radiantMorelloCount = 0,
    this.radiantLastWhisperCount = 0,
    this.hasManazane = false,
    this.manazaneTriggered = false,
    this.manazaneTimer = 0.0,
    this.hasDeathsDefiance = false,
    this.ddBleedPool = 0.0,
    this.hasShimmerGold = false,
    this.shimmerGoldEarned = 0,
    this.hasExecute15 = false,
    this.hasInkFury = false,
    this.hasShadowCritRecoil = false,
    this.hasShadowAttackBurn = false,
    this.hasBanshees = false,
    this.evenshroudBuffTimer = 0.0,
    this.evenshroudAppliedBonus = 0.0,
    this.blueBuffAmpTimer = 0.0,
    this.combatHealAndShieldReceived = 0.0,
    Set<String>? triggeredLowHpTraits,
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
    this.disarmTimer = 0,
    this.tempDodgeTimer = 0,
    this.untargetableTimer = 0,
    this.sunderTimer = 0,
    this.shredTimer = 0,
    this.woundTimer = 0,
    this.burnTimer = 0,
    this.burnTickAcc = 0,
    this.asBuffTimer = 0,
    this.asBuffAmount = 0,
    this.ccImmuneTimer = 0,
    this.ccGraceTimer = 0,
    this.spinCcApplied = false,
    this.spinTimer = 0,
    this.spinTickAcc = 0,
    this.invulnTimer = 0,
    this.tempDrAmount = 0,
    this.tempDrTimer = 0,
    this.dotDps = 0,
    this.dotTimer = 0,
    this.dotTickAcc = 0,
    this.dotIsMagic = true,
    this.dotSourceId,
    this.hasRfc = false,
    this.hasWitsEnd = false,
    this.hasLichBane = false,
    this.lichBaneReady = false,
    this.hasFishbones = false,
    this.hasBlightingJewel = false,
    this.hasInnervatingLocket = false,
    this.hasEternalWinter = false,
    this.hasUnendingDespair = false,
    this.hasObsidianCleaver = false,
    this.hasHullcrusher = false,
    this.hasHorizonFocus = false,
    this.hasProwlersClaw = false,
    this.hasShadowGargoyle = false,
    this.hasExoChassis = false,
    this.hasUnstableChemtech = false,
    this.hasMoonstone = false,
    this.shdGargoyleTimer = 2.0,
    this.moonstoneTimer = 4.0,
    this.innervatingLocketCd = 0.0,
    this.eternalWinterHits = 0,
    Map<String, int>? eternalWinterHitsByAttacker,
    this.prevShieldAmount = 0,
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
  })  : giantSlayerCount = giantSlayerCount ?? (hasGiantSlayer ? 1 : 0),
        guinsooCount = guinsooCount ?? (hasGuinsoo ? 1 : 0),
        titansCount = titansCount ?? (hasTitans ? 1 : 0),
        archangelsCount = archangelsCount ?? (hasArchangels ? 1 : 0),
        shojinCount = shojinCount ?? (hasShojin ? 1 : 0),
        blueBuffCount = blueBuffCount ?? (hasBlueBuff ? 1 : 0),
        nashorsCount = nashorsCount ?? (hasNashors ? 1 : 0),
        statikkCount = statikkCount ?? (hasStatikk ? 1 : 0),
        runaansCount = runaansCount ?? (hasRunaans ? 1 : 0),
        gunbladeCount = gunbladeCount ?? (hasGunblade ? 1 : 0),
        bloodthirsterCount = bloodthirsterCount ?? (hasBloodthirster ? 1 : 0),
        steraksCount = steraksCount ?? (hasSteraks ? 1 : 0),
        vowCount = vowCount ?? (hasProtectorsVow ? 1 : 0),
        crownguardCount = crownguardCount ?? (hasCrownguard ? 1 : 0),
        sunfireCount = sunfireCount ?? (hasSunfire ? 1 : 0),
        evenshroudCount = evenshroudCount ?? (hasEvenshroud ? 1 : 0),
        brambleCount = brambleCount ?? (hasBramble ? 1 : 0),
        dclawCount = dclawCount ?? (hasDragonsClaw ? 1 : 0),
        gargoyleCount = gargoyleCount ?? (hasGargoyle ? 1 : 0),
        redemptionCount = redemptionCount ?? (hasRedemption ? 1 : 0),
        qssCount = qssCount ?? (hasQuicksilver ? 1 : 0),
        guardbreakerCount = guardbreakerCount ?? (hasGuardbreaker ? 1 : 0),
        warmogsCount = warmogsCount ?? (hasWarmogs ? 1 : 0),
        radWarmogsCount = radWarmogsCount ?? (hasRadiantWarmogs ? 1 : 0),
        snipersFocusCount = snipersFocusCount ?? (hasSnipersFocus ? 1 : 0),
        triggeredLowHpTraits = triggeredLowHpTraits ?? <String>{},
        traits = traits ?? const [],
        traitTimers = traitTimers ?? <String, double>{},
        traitCounters = traitCounters ?? <String, int>{},
        eternalWinterHitsByAttacker =
            eternalWinterHitsByAttacker ?? <String, int>{},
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
    if (nashorTimer > 0) {
      asMult += 0.40 * (nashorsCount > 0 ? nashorsCount : 1) +
          0.20 * radiantNashorsCount;
    }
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
