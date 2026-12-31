import 'dart:math' as math;
import '../data/items_data.dart';
import '../models/carousel_state.dart';
import '../models/player_state.dart';
import '../models/set_definition.dart';
import 'bot_ai.dart';

class CarouselEngine {
  static const double ringRadius = 0.24;
  static const double outerBarrierRadius = 0.37;
  static const double rotationSpeed = 0.28; // rad/s (authentic slow TFT spin)
  static const double humanMoveSpeed = 0.25; // normalized units / s
  static const double botMoveSpeed = 0.19; // slightly slower so player can outplay
  static const double moveSpeed = humanMoveSpeed;
  static const double pickupRadius = 0.068;

  final CarouselState state;
  final SetDefinition set;
  final Map<String, PlayerState> _playersById;
  final void Function(CarouselActor actor, CarouselSlot slot)? onPick;

  CarouselEngine({
    required this.state,
    required this.set,
    Map<String, PlayerState>? playersById,
    math.Random? rng,
    this.onPick,
  }) : _playersById = playersById ?? const {};

  factory CarouselEngine.create({
    required int stage,
    required int round,
    required SetDefinition set,
    required List<PlayerState> players,
    required math.Random rng,
    bool lilacNebula = false,
    void Function(CarouselActor actor, CarouselSlot slot)? onPick,
  }) {
    // 1. Build 9-slot authentic TFT Carousel pool
    final List<ChampionDefinition> champPool;
    final List<String> itemPool;
    if (stage == 1) {
      champPool = lilacNebula
          ? set.champions.where((c) => c.cost == 4 && !c.isUnlockable).toList()
          : set.champions.where((c) => c.shopTier == 1).toList();
      if (champPool.isEmpty) {
        champPool.addAll(set.champions.where((c) => c.shopTier == 1));
      }
      itemPool = List<String>.from(ItemsData.standardComponentIds);
    } else if (stage == 2) {
      champPool = set.champions
          .where((c) => c.shopTier >= 1 && c.shopTier <= 3)
          .toList();
      itemPool = [
        ...ItemsData.standardComponentIds,
        if (rng.nextDouble() < 0.45) 'spatula',
        if (rng.nextDouble() < 0.45) 'frying_pan',
      ];
    } else if (stage == 3) {
      champPool = set.champions
          .where((c) => c.shopTier >= 2 && c.shopTier <= 4)
          .toList();
      itemPool = [
        ...ItemsData.standardComponentIds,
        if (rng.nextDouble() < 0.55) 'spatula',
        if (rng.nextDouble() < 0.55) 'frying_pan',
      ];
    } else {
      champPool = set.champions
          .where((c) => c.shopTier >= 3 && c.shopTier <= 5)
          .toList();
      itemPool = [
        ...ItemsData.combinedItems.map((e) => e.id),
        'spatula',
        'frying_pan',
        'tacticians_crown',
        'tacticians_cape',
        'tacticians_shield',
      ];
    }
    champPool.shuffle(rng);
    itemPool.shuffle(rng);

    final slots = List<CarouselSlot>.generate(9, (i) {
      final champ = champPool[i % champPool.length];
      final item = itemPool[i % itemPool.length];
      return CarouselSlot(
        index: i,
        championId: champ.id,
        itemId: item,
        baseAngle: i * (2 * math.pi / 9),
      );
    });

    // 2. Sort alive players lowest HP first for authentic TFT barrier release order!
    final alive = players.where((p) => p.alive).toList()
      ..sort((a, b) {
        final cmp = a.hp.compareTo(b.hp);
        if (cmp != 0) return cmp;
        return a.isHuman ? -1 : 1;
      });

    // Place human at clearly visible bottom position (math.pi * 0.55), bots around rest
    const humanAngle = math.pi * 0.55;
    final actors = <CarouselActor>[];
    final humanIdx = alive.indexWhere((p) => p.isHuman);
    for (int i = 0; i < alive.length; i++) {
      final p = alive[i];
      final angleStep = 2 * math.pi / alive.length;
      final offsetSteps = humanIdx >= 0 ? (i - humanIdx) : i;
      final homeAngle = humanAngle + offsetSteps * angleStep;
      final hx = 0.5 + math.cos(homeAngle) * outerBarrierRadius;
      final hy = 0.5 + math.sin(homeAngle) * outerBarrierRadius * 0.88;
      // Stage 1-1: all 8 release at 4.0s. Stage 2+: pairs lowest HP first every 4.5s.
      final releaseAt = stage == 1 ? 4.0 : 3.5 + (i ~/ 2) * 4.5;
      final botDelay = p.isHuman ? 0.0 : (0.45 + rng.nextDouble() * 0.65);
      actors.add(CarouselActor(
        playerId: p.id,
        name: p.name,
        tacticianId: p.tacticianId,
        hp: p.hp,
        hpRank: i,
        isHuman: p.isHuman,
        homeAngle: homeAngle,
        releaseAt: releaseAt,
        botReactionDelay: botDelay,
        x: hx,
        y: hy,
        facingRight: math.cos(homeAngle) <= 0,
      ));
    }

    return CarouselEngine(
      state: CarouselState(
        stage: stage,
        round: round,
        slots: slots,
        actors: actors,
      ),
      set: set,
      playersById: {for (final p in players) p.id: p},
      rng: rng,
      onPick: onPick,
    );
  }

  void setHumanTarget(double nx, double ny, {bool allowSlotTrack = false}) {
    final h = state.humanActor;
    if (h == null || h.hasPicked) return;
    if (allowSlotTrack) {
      CarouselSlot? nearestSlot;
      double bestDist = 0.075;
      for (final slot in state.slots) {
        if (slot.isTaken) continue;
        final (sx, sy) = slot.positionAt(state.rotationAngle, radius: ringRadius);
        final d = math.sqrt((sx - nx) * (sx - nx) + (sy - ny) * (sy - ny));
        if (d < bestDist) {
          bestDist = d;
          nearestSlot = slot;
        }
      }
      if (nearestSlot != null) {
        state.humanTrackedSlotIndex = nearestSlot.index;
        if (h.released) {
          final (sx, sy) = nearestSlot.positionAt(state.rotationAngle, radius: ringRadius);
          h.targetX = sx.clamp(0.10, 0.90);
          h.targetY = sy.clamp(0.10, 0.90);
          if ((h.targetX - h.x).abs() > 0.004) {
            h.facingRight = h.targetX >= h.x;
          }
        }
        return;
      }
    }
    state.humanTrackedSlotIndex = null;
    if (!h.released) return;
    h.targetX = nx.clamp(0.10, 0.90);
    h.targetY = ny.clamp(0.10, 0.90);
    if ((h.targetX - h.x).abs() > 0.004) {
      h.facingRight = h.targetX >= h.x;
    }
  }

  void steerHumanByVector(double dx, double dy, double dt) {
    final h = state.humanActor;
    if (h == null || h.hasPicked || !h.released) return;
    state.humanTrackedSlotIndex = null;
    setHumanTarget(h.x + dx * 0.14, h.y + dy * 0.14, allowSlotTrack: false);
  }

  /// Direct click-to-pick/track on a slot.
  void targetSlotForHuman(int slotIndex) {
    final h = state.humanActor;
    if (h == null || h.hasPicked) return;
    final slot = state.slots.where((s) => s.index == slotIndex && !s.isTaken).firstOrNull;
    if (slot == null) return;
    state.humanTrackedSlotIndex = slot.index;
    if (!h.released) return;
    final (sx, sy) = slot.positionAt(state.rotationAngle, radius: ringRadius);
    h.targetX = sx.clamp(0.10, 0.90);
    h.targetY = sy.clamp(0.10, 0.90);
    if ((h.targetX - h.x).abs() > 0.004) {
      h.facingRight = h.targetX >= h.x;
    }
  }

  void tick(double dt) {
    if (state.finished) return;
    state.elapsed += dt;
    state.rotationAngle = (state.rotationAngle + rotationSpeed * dt) % (2 * math.pi);

    for (final a in state.actors) {
      if (!a.released && state.elapsed >= a.releaseAt) {
        a.released = true;
      }
      if (!a.released || a.hasPicked) continue;

      if (a.isHuman) {
        if (state.humanTrackedSlotIndex != null) {
          final tracked = state.slots
              .where((s) => s.index == state.humanTrackedSlotIndex && !s.isTaken)
              .firstOrNull;
          if (tracked != null) {
            final (sx, sy) = tracked.positionAt(state.rotationAngle, radius: ringRadius);
            a.targetX = sx.clamp(0.10, 0.90);
            a.targetY = sy.clamp(0.10, 0.90);
          } else {
            state.humanTrackedSlotIndex = null;
          }
        }
      } else {
        if (state.elapsed < a.releaseAt + a.botReactionDelay) {
          continue;
        }
        final targetSlot = _pickBestBotSlot(a);
        if (targetSlot != null) {
          final (sx, sy) = targetSlot.positionAt(state.rotationAngle, radius: ringRadius);
          a.targetX = sx;
          a.targetY = sy;
        }
      }

      final dx = a.targetX - a.x;
      final dy = a.targetY - a.y;
      final dist = math.sqrt(dx * dx + dy * dy);
      if (dist > 0.004) {
        final spd = a.isHuman ? humanMoveSpeed : botMoveSpeed;
        final step = math.min(dist, spd * dt);
        a.x += (dx / dist) * step;
        a.y += (dy / dist) * step;
        a.facingRight = dx >= 0;
        a.walkCycle += dt * (a.isHuman ? 9.5 : 8.0);
      }

      // Check collision with any untaken rotating slot
      for (final slot in state.slots) {
        if (slot.isTaken) continue;
        final (sx, sy) = slot.positionAt(state.rotationAngle, radius: ringRadius);
        final d = math.sqrt((sx - a.x) * (sx - a.x) + (sy - a.y) * (sy - a.y));
        if (d <= pickupRadius) {
          _assignPick(a, slot);
          if (a.isHuman) state.humanTrackedSlotIndex = null;
          break;
        }
      }
    }

    // Finish cleanly once human picked (short delay) OR everyone picked OR timeout
    final humanPicked = state.humanActor?.hasPicked ?? true;
    final allPicked = state.actors.every((a) => a.hasPicked);
    if (allPicked || state.elapsed >= CarouselState.maxDuration) {
      forceFinish();
    } else if (humanPicked) {
      state.postHumanTimer += dt;
      if (state.postHumanTimer >= 1.8) {
        forceFinish();
      }
    }
  }

  CarouselSlot? _pickBestBotSlot(CarouselActor actor) {
    final open = state.slots.where((s) => !s.isTaken).toList();
    if (open.isEmpty) return null;
    final bot = _playersById[actor.playerId];
    CarouselSlot best = open.first;
    double bestScore = -1e9;
    for (final s in open) {
      final (sx, sy) = s.positionAt(state.rotationAngle, radius: ringRadius);
      final dist = math.sqrt((sx - actor.x) * (sx - actor.x) + (sy - actor.y) * (sy - actor.y));
      final baseScore = bot != null
          ? BotAI.scoreCarouselSlot(bot, set, s.championId, s.itemId)
          : ((set.getChampion(s.championId)?.cost ?? 1) * 2.5 +
              ((s.itemId == 'tacticians_crown' ||
                      s.itemId == 'tacticians_cape' ||
                      s.itemId == 'tacticians_shield')
                  ? 20.0
                  : (s.itemId == 'spatula' || s.itemId == 'frying_pan')
                      ? 12.0
                      : (ItemsData.byId(s.itemId)?.isComponent == false
                          ? 10.0
                          : 0.0)));
      final score = baseScore - dist * 16.0;
      if (score > bestScore) {
        bestScore = score;
        best = s;
      }
    }
    return best;
  }

  void _assignPick(CarouselActor actor, CarouselSlot slot) {
    slot.takenByPlayerId = actor.playerId;
    actor.pickedSlotIndex = slot.index;
    actor.pickedChampionId = slot.championId;
    actor.pickedItemId = slot.itemId;
    onPick?.call(actor, slot);
  }

  /// Auto-assigns remaining unpicked actors in authentic lowest-HP-first order
  /// using [BotAI.scoreCarouselSlot] for bots instead of random assignment.
  void forceFinish() {
    if (state.finished) return;
    final unpicked = state.actors.where((a) => !a.hasPicked).toList()
      ..sort((a, b) => a.hpRank.compareTo(b.hpRank));
    for (final a in unpicked) {
      final open = state.slots.where((s) => !s.isTaken).toList();
      if (open.isEmpty) break;
      final bot = a.isHuman ? null : _playersById[a.playerId];
      CarouselSlot chosen;
      if (bot != null) {
        chosen = open.first;
        double bestScore = -1e9;
        for (final s in open) {
          final sc = BotAI.scoreCarouselSlot(bot, set, s.championId, s.itemId);
          if (sc > bestScore) {
            bestScore = sc;
            chosen = s;
          }
        }
      } else {
        chosen = open.first;
      }
      _assignPick(a, chosen);
    }
    state.finished = true;
  }
}
