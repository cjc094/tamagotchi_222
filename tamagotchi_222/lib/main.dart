import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, this.feedRandom});

  final Random? feedRandom;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '電子雞',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.lightBlue),
        useMaterial3: true,
      ),
      home: MyHomePage(title: '電子雞2.0', feedRandom: feedRandom),
    );
  }
}

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title, this.feedRandom});

  final String title;
  final Random? feedRandom;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _FeedEffect {
  const _FeedEffect({
    required this.id,
    required this.hungerGain,
    required this.isCritical,
  });

  final int id;
  final int hungerGain;
  final bool isCritical;
}

enum FoodKind { regularFish, salmon, deluxeSteak }

class _FoodSpec {
  const _FoodSpec({
    required this.kind,
    required this.name,
    required this.shortName,
    required this.price,
    required this.hungerGain,
    required this.criticalHungerGain,
    required this.criticalChancePercent,
  });

  final FoodKind kind;
  final String name;
  final String shortName;
  final int price;
  final int hungerGain;
  final int criticalHungerGain;
  final int criticalChancePercent;
}

const List<_FoodSpec> _foodSpecs = [
  _FoodSpec(
    kind: FoodKind.regularFish,
    name: '普通魚',
    shortName: '魚',
    price: 10,
    hungerGain: 20,
    criticalHungerGain: 40,
    criticalChancePercent: 20,
  ),
  _FoodSpec(
    kind: FoodKind.salmon,
    name: '鮭魚',
    shortName: '鮭魚',
    price: 25,
    hungerGain: 35,
    criticalHungerGain: 60,
    criticalChancePercent: 35,
  ),
  _FoodSpec(
    kind: FoodKind.deluxeSteak,
    name: '豪華魚排',
    shortName: '魚排',
    price: 50,
    hungerGain: 50,
    criticalHungerGain: 80,
    criticalChancePercent: 100,
  ),
];

_FoodSpec _foodSpecOf(FoodKind kind) {
  return _foodSpecs.firstWhere((spec) => spec.kind == kind);
}

class _MyHomePageState extends State<MyHomePage> {
  static const int decayIntervalSeconds = 5;
  static const int regularFeedExpGain = 5;
  static const int criticalFeedExpGain = 10;
  static const int dailyFeedTarget = 3;
  static const int dailyGameTarget = 1;
  static const int dailyGachaTarget = 1;
  static const int dailyFeedRewardCoins = 20;
  static const int dailyGameRewardCoins = 25;
  static const int dailyGachaRewardFish = 2;

  int hunger = 50;
  int mood = 50;
  int energy = 50;
  int exp = 0;
  int coins = 50;
  int fish = 0;
  int salmon = 0;
  int deluxeSteak = 0;
  int dailyFeedCount = 0;
  int dailyGameCount = 0;
  int dailyGachaCount = 0;
  int _elapsedDecaySeconds = 0;
  int _feedEffectId = 0;
  int _growthEffectId = 0;
  bool isSleeping = false;
  bool _dailyFeedRewardClaimed = false;
  bool _dailyGameRewardClaimed = false;
  bool _dailyGachaRewardClaimed = false;
  _FeedEffect? _feedEffect;
  String? _growthEffectText;
  final Set<String> ownedFriends = {};
  late final Random _feedRandom;
  Timer? _timer;
  Timer? _feedEffectTimer;
  Timer? _growthEffectTimer;

  String get penguinImage {
    if (exp >= 100) {
      return 'assets/penguin_stage_3.png';
    } else if (exp >= 50) {
      return 'assets/penguin_stage_2.png';
    } else {
      return 'assets/penguin_stage_1.png';
    }
  }

  String get statusText {
    if (hunger <= 10) return '牠肚子好餓，快餵牠吃魚！';
    if (mood <= 10) return '牠有點孤單，陪牠玩一下吧！';
    if (energy <= 10) return '牠累了，需要睡覺休息。';
    if (exp >= 100) return '企鵝長大成完全體了！';
    if (exp >= 50) return '企鵝正在成長中！';
    return '小企鵝今天也很努力生活！';
  }

  int get totalFood => fish + salmon + deluxeSteak;

  void _consumeFood(FoodKind kind) {
    switch (kind) {
      case FoodKind.regularFish:
        fish--;
        break;
      case FoodKind.salmon:
        salmon--;
        break;
      case FoodKind.deluxeSteak:
        deluxeSteak--;
        break;
    }
  }

  void _triggerGrowthEffect(int oldExp, int newExp) {
    var didGrow = false;
    if (oldExp < 50 && newExp >= 50) {
      _growthEffectId++;
      _growthEffectText = '成長！企鵝進化到成長期';
      didGrow = true;
    }
    if (oldExp < 100 && newExp >= 100) {
      _growthEffectId++;
      _growthEffectText = '完全體！企鵝長大了';
      didGrow = true;
    }

    if (didGrow) {
      final effectId = _growthEffectId;
      _growthEffectTimer?.cancel();
      _growthEffectTimer = Timer(const Duration(milliseconds: 1800), () {
        if (!mounted || _growthEffectId != effectId) return;
        setState(() {
          _growthEffectText = null;
        });
      });
    }
  }

  int _foodStock(FoodKind kind) {
    switch (kind) {
      case FoodKind.regularFish:
        return fish;
      case FoodKind.salmon:
        return salmon;
      case FoodKind.deluxeSteak:
        return deluxeSteak;
    }
  }

  void _showFeedSnackBar(SnackBar snackBar) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearSnackBars();
    messenger.showSnackBar(snackBar);
  }

  Future<void> feedPet() async {
    if (isSleeping) {
      _showFeedSnackBar(const SnackBar(content: Text('企鵝正在睡覺，點一下螢幕叫牠起床。')));
      return;
    }
    if (hunger >= 100) {
      _showFeedSnackBar(const SnackBar(content: Text('企鵝已經吃飽了，晚點再餵吧！')));
      return;
    }

    if (totalFood <= 0) {
      _showFeedSnackBar(const SnackBar(content: Text('沒有食物了，先去商店買魚吧！')));
      return;
    }

    final chosen = await showModalBottomSheet<FoodKind>(
      context: context,
      builder: (c) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 18, 20, 8),
                child: Text(
                  '選擇要餵的食物',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                ),
              ),
              for (final k in FoodKind.values)
                ListTile(
                  leading: const Icon(Icons.set_meal),
                  title: Text(_foodSpecOf(k).name),
                  subtitle: Text(
                    '庫存 ${_foodStock(k)}｜飽食度 +${_foodSpecOf(k).hungerGain}'
                    '｜爆擊 ${_foodSpecOf(k).criticalChancePercent}%',
                  ),
                  enabled: _foodStock(k) > 0,
                  onTap: _foodStock(k) > 0 ? () => Navigator.pop(c, k) : null,
                ),
              ListTile(
                title: const Text('取消'),
                onTap: () => Navigator.pop(c, null),
              ),
            ],
          ),
        );
      },
    );

    if (chosen != null) _feedWith(chosen);
  }

  void _feedWith(FoodKind kind) {
    final food = _foodSpecOf(kind);
    if (_foodStock(kind) <= 0) {
      _showFeedSnackBar(SnackBar(content: Text('${food.name}庫存不足。')));
      return;
    }

    final isCritical = _feedRandom.nextInt(100) < food.criticalChancePercent;
    final hungerGain = isCritical ? food.criticalHungerGain : food.hungerGain;
    final expGain = isCritical ? criticalFeedExpGain : regularFeedExpGain;
    final actualHungerGain = min(hungerGain, 100 - hunger);
    final actualExpGain = min(expGain, 100 - exp);
    final reachedFull = actualHungerGain < hungerGain;
    var questRewardText = '';

    setState(() {
      final oldExp = exp;
      _consumeFood(kind);
      hunger = (hunger + hungerGain).clamp(0, 100);
      exp = (exp + expGain).clamp(0, 100);
      _triggerGrowthEffect(oldExp, exp);
      dailyFeedCount = min(dailyFeedCount + 1, dailyFeedTarget);
      if (dailyFeedCount >= dailyFeedTarget && !_dailyFeedRewardClaimed) {
        coins += dailyFeedRewardCoins;
        _dailyFeedRewardClaimed = true;
        questRewardText = ' 今日任務完成：金幣 +$dailyFeedRewardCoins';
      }
      _feedEffect = _FeedEffect(
        id: ++_feedEffectId,
        hungerGain: actualHungerGain,
        isCritical: isCritical,
      );
    });
    _scheduleFeedEffectClear(_feedEffectId);

    if (isCritical) {
      HapticFeedback.heavyImpact();
      _showFeedSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFFFF6D00),
          duration: const Duration(milliseconds: 1800),
          content: Text(
            reachedFull
                ? '${food.name}爆擊！！只補了 +$actualHungerGain，已經吃飽了！EXP +$actualExpGain$questRewardText'
                : '${food.name}爆擊！！飽食度 +$actualHungerGain、EXP +$actualExpGain！$questRewardText',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
          ),
        ),
      );
      return;
    }

    _showFeedSnackBar(
      SnackBar(
        content: Text(
          reachedFull
              ? '${food.name}只補了 +$actualHungerGain，已經吃飽了！EXP +$actualExpGain$questRewardText'
              : '${food.name}餵食成功！飽食度 +$actualHungerGain、EXP +$actualExpGain$questRewardText',
        ),
      ),
    );
  }

  void _scheduleFeedEffectClear(int effectId) {
    _feedEffectTimer?.cancel();
    _feedEffectTimer = Timer(const Duration(milliseconds: 1100), () {
      if (!mounted || _feedEffect?.id != effectId) return;
      setState(() {
        _feedEffect = null;
      });
    });
  }

  void restPet() {
    setState(() {
      isSleeping = true;
    });
  }

  void wakePet() {
    setState(() {
      isSleeping = false;
    });
  }

  Future<void> drawGacha() async {
    if (isSleeping) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('企鵝正在睡覺，不能抽扭蛋。')));
      return;
    }
    final friend = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => GachaPage(coins: coins)),
    );

    if (friend == null) return;
    if (!mounted) return;

    var questRewardText = '';
    setState(() {
      final oldExp = exp;
      coins -= 10;
      ownedFriends.add(friend);
      mood = (mood + 8).clamp(0, 100);
      exp = (exp + 6).clamp(0, 100);
      _triggerGrowthEffect(oldExp, exp);
      dailyGachaCount = min(dailyGachaCount + 1, dailyGachaTarget);
      if (dailyGachaCount >= dailyGachaTarget && !_dailyGachaRewardClaimed) {
        fish += dailyGachaRewardFish;
        _dailyGachaRewardClaimed = true;
        questRewardText = ' 今日任務完成：魚 +$dailyGachaRewardFish';
      }
    });

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('恭喜抽到：$friend！$questRewardText')));
  }

  Future<void> openCollection() async {
    if (isSleeping) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('企鵝正在睡覺，先叫牠起床。')));
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CollectionPage(ownedFriends: ownedFriends),
      ),
    );
  }

  Future<void> openGame() async {
    if (isSleeping) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('企鵝正在睡覺，不能玩小遊戲。')));
      return;
    }
    final result = await Navigator.push<int>(
      context,
      MaterialPageRoute(builder: (_) => const CoinCatchGame()),
    );

    if (!mounted) return;
    if (result != null) {
      var questRewardText = '';
      setState(() {
        final oldExp = exp;
        coins += result;
        exp = (exp + result).clamp(0, 100);
        _triggerGrowthEffect(oldExp, exp);
        dailyGameCount = min(dailyGameCount + 1, dailyGameTarget);
        if (dailyGameCount >= dailyGameTarget && !_dailyGameRewardClaimed) {
          coins += dailyGameRewardCoins;
          _dailyGameRewardClaimed = true;
          questRewardText = '今日任務完成：金幣 +$dailyGameRewardCoins';
        }
      });

      if (questRewardText.isNotEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(questRewardText)));
      }
    }
  }

  Future<void> openShop() async {
    if (isSleeping) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('企鵝正在睡覺，不能去商店。')));
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ShopPage(
          coins: coins,
          fish: fish,
          salmon: salmon,
          deluxeSteak: deluxeSteak,
          onBuy: (kind, amount) {
            final food = _foodSpecOf(kind);
            final price = amount * food.price;
            if (coins < price) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text('金幣不足，需要 $price 枚金幣')));
              return;
            }

            setState(() {
              coins -= price;
              switch (kind) {
                case FoodKind.regularFish:
                  fish += amount;
                case FoodKind.salmon:
                  salmon += amount;
                case FoodKind.deluxeSteak:
                  deluxeSteak += amount;
              }
            });

            Navigator.pop(context);
          },
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _feedRandom = widget.feedRandom ?? Random();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (isSleeping && energy < 100) {
          energy = (energy + 2).clamp(0, 100);
        }

        _elapsedDecaySeconds++;
        if (_elapsedDecaySeconds >= decayIntervalSeconds) {
          if (hunger > 0) hunger--;
          if (mood > 0) mood--;
          if (!isSleeping && energy > 0) energy--;
          _elapsedDecaySeconds = 0;
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _feedEffectTimer?.cancel();
    _growthEffectTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFEAF8FF),
      appBar: AppBar(
        centerTitle: true,
        backgroundColor: const Color(0xFF7EC8E3),
        foregroundColor: Colors.white,
        title: Text(widget.title),
      ),
      body: SafeArea(
        child: Container(
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFDFF6FF), Color(0xFFE7D8FF)],
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 720;
              final stageSize = compact ? 340.0 : 400.0;
              final contentGap = compact ? 8.0 : 12.0;

              return SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: compact ? 10 : 20,
                ),
                child: Column(
                  children: [
                    _MessageBox(message: statusText, compact: compact),
                    SizedBox(height: contentGap),
                    _PetStage(
                      size: stageSize,
                      penguinImage: penguinImage,
                      isSleeping: isSleeping,
                      feedEffect: _feedEffect,
                      growthEffectId: _growthEffectId,
                      growthEffectText: _growthEffectText,
                      onFeed: feedPet,
                      onGacha: drawGacha,
                      onRest: restPet,
                      onWake: wakePet,
                    ),
                    SizedBox(height: contentGap),
                    _StatusPanel(
                      width: stageSize * 0.86,
                      hunger: hunger,
                      mood: mood,
                      energy: energy,
                      exp: exp,
                      coins: coins,
                      fish: fish,
                      salmon: salmon,
                      deluxeSteak: deluxeSteak,
                      compact: compact,
                    ),
                    SizedBox(height: contentGap),
                    _DailyQuestPanel(
                      width: stageSize * 0.86,
                      compact: compact,
                      feedCount: dailyFeedCount,
                      feedTarget: dailyFeedTarget,
                      feedRewardCoins: dailyFeedRewardCoins,
                      feedRewardClaimed: _dailyFeedRewardClaimed,
                      gameCount: dailyGameCount,
                      gameTarget: dailyGameTarget,
                      gameRewardCoins: dailyGameRewardCoins,
                      gameRewardClaimed: _dailyGameRewardClaimed,
                      gachaCount: dailyGachaCount,
                      gachaTarget: dailyGachaTarget,
                      gachaRewardFish: dailyGachaRewardFish,
                      gachaRewardClaimed: _dailyGachaRewardClaimed,
                    ),
                    SizedBox(height: contentGap),
                    _CareControls(
                      onFeed: feedPet,
                      onGacha: drawGacha,
                      onGame: openGame,
                      onShop: openShop,
                      onCollection: openCollection,
                    ),
                    SizedBox(height: contentGap),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PetStage extends StatelessWidget {
  const _PetStage({
    required this.size,
    required this.penguinImage,
    required this.isSleeping,
    required this.feedEffect,
    required this.growthEffectId,
    required this.growthEffectText,
    required this.onFeed,
    required this.onGacha,
    required this.onRest,
    required this.onWake,
  });

  final double size;
  final String penguinImage;
  final bool isSleeping;
  final _FeedEffect? feedEffect;
  final int growthEffectId;
  final String? growthEffectText;
  final VoidCallback onFeed;
  final VoidCallback onGacha;
  final VoidCallback onRest;
  final VoidCallback onWake;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: isSleeping ? onWake : null,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Transform.scale(
                scale: 1.5,
                child: Image.asset(
                  'assets/ocean_shell.png',
                  fit: BoxFit.contain,
                  semanticLabel: '海洋貝殼外殼',
                ),
              ),
            ),
            Positioned(
              top: size * 0.3,
              child: TweenAnimationBuilder<double>(
                key: ValueKey(feedEffect?.id ?? 0),
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 650),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) {
                  final isCritical = feedEffect?.isCritical ?? false;
                  final bounce = isCritical ? -sin(pi * value) * 28 : 0.0;
                  final scale = isCritical ? 1 + sin(pi * value) * 0.14 : 1.0;

                  return Transform.translate(
                    offset: Offset(0, bounce),
                    child: Transform.scale(scale: scale, child: child),
                  );
                },
                child: SizedBox(
                  width: size * 0.24,
                  height: size * 0.28,
                  child: ClipRect(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Image.asset(
                          penguinImage,
                          fit: BoxFit.contain,
                          semanticLabel: '企鵝',
                        ),
                        Positioned(
                          top: 2,
                          child: AnimatedOpacity(
                            opacity: isSleeping ? 1 : 0,
                            duration: const Duration(milliseconds: 300),
                            child: Container(
                              width: 76,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  width: 2,
                                ),
                              ),
                              alignment: Alignment.center,
                              child: const Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.nightlight_round,
                                    color: Colors.white,
                                    size: 22,
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Tap',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (feedEffect != null) ...[
              Positioned(
                top: size * 0.16,
                left: size * 0.48,
                child: _FeedFloatText(effect: feedEffect!),
              ),
              if (feedEffect!.isCritical) ...[
                Positioned.fill(
                  child: _CriticalFlash(effectId: feedEffect!.id),
                ),
                Positioned(
                  top: size * 0.05,
                  child: _CriticalLabel(effectId: feedEffect!.id),
                ),
              ],
            ],
            if (growthEffectText != null && growthEffectId > 0)
              Positioned(
                top: size * 0.2,
                child: _GrowthLabel(
                  effectId: growthEffectId,
                  text: growthEffectText!,
                ),
              ),
            Positioned(
              bottom: size * 0.19,
              left: size * 0.258,
              child: _ShellButton(
                size: size * 0.15,
                icon: Icons.set_meal,
                onTap: onFeed,
              ),
            ),
            Positioned(
              bottom: size * 0.16,
              child: _ShellButton(
                size: size * 0.15,
                icon: Icons.casino,
                onTap: onGacha,
              ),
            ),
            Positioned(
              bottom: size * 0.19,
              right: size * 0.258,
              child: _ShellButton(
                size: size * 0.15,
                icon: Icons.bedtime,
                onTap: onRest,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedFloatText extends StatelessWidget {
  const _FeedFloatText({required this.effect});

  final _FeedEffect effect;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('feed-float-${effect.id}'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Opacity(
          opacity: (1 - value).clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -42 * value),
            child: Transform.scale(
              scale: effect.isCritical ? 1.2 : 1.0,
              child: child,
            ),
          ),
        );
      },
      child: Text(
        '+${effect.hungerGain}',
        style: TextStyle(
          color: effect.isCritical
              ? const Color(0xFFFF6D00)
              : const Color(0xFF00838F),
          fontSize: effect.isCritical ? 34 : 28,
          fontWeight: FontWeight.w900,
          shadows: const [
            Shadow(color: Colors.white, blurRadius: 8),
            Shadow(color: Colors.white, blurRadius: 12),
            Shadow(offset: Offset(0, 2), color: Color(0x55000000)),
          ],
        ),
      ),
    );
  }
}

class _CriticalFlash extends StatelessWidget {
  const _CriticalFlash({required this.effectId});

  final int effectId;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        key: ValueKey('critical-flash-$effectId'),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOut,
        builder: (context, value, child) {
          return Opacity(
            opacity: (sin(pi * value) * 0.42).clamp(0.0, 0.42),
            child: child,
          );
        },
        child: Container(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFFFF176),
            boxShadow: [
              BoxShadow(
                blurRadius: 46,
                spreadRadius: 18,
                color: const Color(0xFFFFD54F).withValues(alpha: 0.9),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CriticalLabel extends StatelessWidget {
  const _CriticalLabel({required this.effectId});

  final int effectId;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('critical-label-$effectId'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 760),
      curve: Curves.elasticOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.55 + value * 0.45, child: child),
        );
      },
      child: const Text(
        'CRITICAL!',
        style: TextStyle(
          color: Color(0xFFFF6D00),
          fontSize: 36,
          fontWeight: FontWeight.w900,
          letterSpacing: 0,
          shadows: [
            Shadow(color: Colors.white, blurRadius: 8),
            Shadow(color: Colors.white, blurRadius: 14),
            Shadow(offset: Offset(0, 3), color: Color(0x77000000)),
          ],
        ),
      ),
    );
  }
}

class _GrowthLabel extends StatelessWidget {
  const _GrowthLabel({required this.effectId, required this.text});

  final int effectId;
  final String text;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('growth-label-$effectId'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 900),
      curve: Curves.elasticOut,
      builder: (context, value, child) {
        return Opacity(
          opacity: value.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, -18 * (1 - value)),
            child: Transform.scale(scale: 0.65 + value * 0.35, child: child),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFF7E57C2),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: const [
            BoxShadow(
              blurRadius: 14,
              offset: Offset(0, 5),
              color: Color(0x33000000),
            ),
          ],
        ),
        child: Text(
          text,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 17,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}

class _StatusPanel extends StatelessWidget {
  const _StatusPanel({
    required this.width,
    required this.hunger,
    required this.mood,
    required this.energy,
    required this.exp,
    required this.coins,
    required this.fish,
    required this.salmon,
    required this.deluxeSteak,
    required this.compact,
  });

  final double width;
  final int hunger;
  final int mood;
  final int energy;
  final int exp;
  final int coins;
  final int fish;
  final int salmon;
  final int deluxeSteak;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width.clamp(260.0, 320.0),
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(22),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            offset: Offset(0, 4),
            color: Color(0x22000000),
          ),
        ],
      ),
      child: Column(
        children: [
          _StatusBar(
            label: '飽食度',
            value: hunger,
            icon: Icons.set_meal,
            color: const Color(0xFFFF9A76),
            compact: compact,
          ),
          _StatusBar(
            label: '心情',
            value: mood,
            icon: Icons.favorite,
            color: const Color(0xFFFF7BB8),
            compact: compact,
          ),
          _StatusBar(
            label: '體力',
            value: energy,
            icon: Icons.bolt,
            color: const Color(0xFF65C7F7),
            compact: compact,
          ),
          Divider(height: compact ? 14 : 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'EXP $exp / 100',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF1565C0),
                ),
              ),
              Text(
                '金幣 $coins',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF5E35B1),
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 6 : 9),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 4,
            children: [
              _InventoryText(label: '魚', value: fish),
              _InventoryText(label: '鮭魚', value: salmon),
              _InventoryText(label: '魚排', value: deluxeSteak),
            ],
          ),
        ],
      ),
    );
  }
}

class _InventoryText extends StatelessWidget {
  const _InventoryText({required this.label, required this.value});

  final String label;
  final int value;

  @override
  Widget build(BuildContext context) {
    return Text(
      '$label $value',
      style: const TextStyle(
        fontWeight: FontWeight.w800,
        color: Color(0xFF00838F),
      ),
    );
  }
}

class _DailyQuestPanel extends StatelessWidget {
  const _DailyQuestPanel({
    required this.width,
    required this.compact,
    required this.feedCount,
    required this.feedTarget,
    required this.feedRewardCoins,
    required this.feedRewardClaimed,
    required this.gameCount,
    required this.gameTarget,
    required this.gameRewardCoins,
    required this.gameRewardClaimed,
    required this.gachaCount,
    required this.gachaTarget,
    required this.gachaRewardFish,
    required this.gachaRewardClaimed,
  });

  final double width;
  final bool compact;
  final int feedCount;
  final int feedTarget;
  final int feedRewardCoins;
  final bool feedRewardClaimed;
  final int gameCount;
  final int gameTarget;
  final int gameRewardCoins;
  final bool gameRewardClaimed;
  final int gachaCount;
  final int gachaTarget;
  final int gachaRewardFish;
  final bool gachaRewardClaimed;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width.clamp(260.0, 320.0),
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF80CBC4), width: 2),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            offset: Offset(0, 4),
            color: Color(0x1F000000),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.assignment_turned_in,
                color: Color(0xFF00897B),
                size: 21,
              ),
              const SizedBox(width: 8),
              Text(
                '今日任務',
                style: TextStyle(
                  color: const Color(0xFF00695C),
                  fontSize: compact ? 15 : 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
          SizedBox(height: compact ? 8 : 12),
          _DailyQuestRow(
            icon: Icons.set_meal,
            label: '餵魚',
            progress: feedCount,
            target: feedTarget,
            rewardText: '金幣 +$feedRewardCoins',
            completed: feedRewardClaimed,
            color: const Color(0xFFFF8A65),
            compact: compact,
          ),
          _DailyQuestRow(
            icon: Icons.sports_esports,
            label: '玩小遊戲',
            progress: gameCount,
            target: gameTarget,
            rewardText: '金幣 +$gameRewardCoins',
            completed: gameRewardClaimed,
            color: const Color(0xFF5C6BC0),
            compact: compact,
          ),
          _DailyQuestRow(
            icon: Icons.casino,
            label: '抽夥伴',
            progress: gachaCount,
            target: gachaTarget,
            rewardText: '魚 +$gachaRewardFish',
            completed: gachaRewardClaimed,
            color: const Color(0xFF26A69A),
            compact: compact,
          ),
        ],
      ),
    );
  }
}

class _DailyQuestRow extends StatelessWidget {
  const _DailyQuestRow({
    required this.icon,
    required this.label,
    required this.progress,
    required this.target,
    required this.rewardText,
    required this.completed,
    required this.color,
    required this.compact,
  });

  final IconData icon;
  final String label;
  final int progress;
  final int target;
  final String rewardText;
  final bool completed;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final cappedProgress = min(progress, target);

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 7 : 9),
      child: Row(
        children: [
          Icon(icon, color: color, size: compact ? 19 : 21),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$label $cappedProgress / $target',
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      completed ? '已完成' : rewardText,
                      style: TextStyle(
                        color: completed
                            ? const Color(0xFF2E7D32)
                            : const Color(0xFF455A64),
                        fontSize: compact ? 12 : 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: compact ? 3 : 5),
                LinearProgressIndicator(
                  value: target == 0 ? 0 : cappedProgress / target,
                  minHeight: compact ? 6 : 7,
                  color: completed ? const Color(0xFF66BB6A) : color,
                  backgroundColor: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(20),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CareControls extends StatelessWidget {
  const _CareControls({
    required this.onFeed,
    required this.onGacha,
    required this.onGame,
    required this.onShop,
    required this.onCollection,
  });

  final VoidCallback onFeed;
  final VoidCallback onGacha;
  final VoidCallback onGame;
  final VoidCallback onShop;
  final VoidCallback onCollection;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        _ActionButton(text: '餵魚', icon: Icons.set_meal, onPressed: onFeed),
        _ActionButton(text: '抽夥伴', icon: Icons.casino, onPressed: onGacha),
        _ActionButton(
          text: '圖鑑',
          icon: Icons.collections_bookmark,
          onPressed: onCollection,
        ),
        _ActionButton(
          text: '小遊戲',
          icon: Icons.sports_esports,
          onPressed: onGame,
        ),
        _ActionButton(text: '商店', icon: Icons.storefront, onPressed: onShop),
      ],
    );
  }
}

class _MessageBox extends StatelessWidget {
  const _MessageBox({required this.message, required this.compact});

  final String message;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: EdgeInsets.symmetric(
        horizontal: 18,
        vertical: compact ? 10 : 14,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF7EC8E3), width: 2),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            offset: Offset(0, 4),
            color: Color(0x22000000),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.chat_bubble_rounded,
            color: Color(0xFF4FC3F7),
            size: 22,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 14 : 16,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1565C0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.compact,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color color;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 4 : 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
              Icon(icon, color: color, size: 20),
              Text('$value / 100'),
            ],
          ),
          SizedBox(height: compact ? 4 : 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value / 100),
            duration: const Duration(milliseconds: 420),
            curve: Curves.easeOutCubic,
            builder: (context, animatedValue, _) {
              return LinearProgressIndicator(
                value: animatedValue,
                minHeight: compact ? 8 : 10,
                color: color,
                backgroundColor: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(20),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.text,
    required this.icon,
    required this.onPressed,
  });

  final String text;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: () {
        HapticFeedback.lightImpact();
        onPressed();
      },
      icon: Icon(icon),
      label: Text(text),
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF4FC3F7),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
    );
  }
}

class _ShellButton extends StatelessWidget {
  const _ShellButton({
    required this.size,
    required this.icon,
    required this.onTap,
  });

  final double size;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: icon == Icons.casino
          ? '抽夥伴'
          : icon == Icons.bedtime
          ? '睡覺'
          : '餵魚',
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFFBDEFFF), Color(0xFF67C7F7)],
            ),
            boxShadow: const [
              BoxShadow(
                blurRadius: 8,
                offset: Offset(0, 4),
                color: Color(0x33000000),
              ),
            ],
            border: Border.all(color: Colors.white, width: 3),
          ),
          child: Icon(icon, color: Colors.white, size: size * 0.46),
        ),
      ),
    );
  }
}

// ===== 小遊戲 =====
class CoinCatchGame extends StatefulWidget {
  const CoinCatchGame({super.key});

  @override
  State<CoinCatchGame> createState() => _CoinCatchGameState();
}

class _CoinCatchGameState extends State<CoinCatchGame> {
  static const int _columns = 9;
  static const int _rows = 12;
  static const Duration _tickRate = Duration(milliseconds: 300);
  static const Point<int> _startPoint = Point(4, 10);
  static const Point<int> _monsterStartPoint = Point(1, 3);
  static const int _clearBonusCoins = 15;

  final FocusNode _focusNode = FocusNode();
  late final Set<Point<int>> _walls;
  late final Set<Point<int>> _coins;

  Point<int> _player = _startPoint;
  Point<int> _direction = const Point(0, 0);
  Point<int> _queuedDirection = const Point(0, 0);
  Point<int> _monster = _monsterStartPoint;
  Point<int> _monsterDirection = const Point(1, 0);
  Point<int>? _lastHitPoint;
  int _score = 0;
  int _secondsLeft = 30;
  int _monsterTick = 0;
  int _hitEffectId = 0;
  bool _clearBonusClaimed = false;
  bool _mouthOpen = true;
  bool _isEnding = false;

  Timer? _timer;
  Timer? _countdown;

  @override
  void initState() {
    super.initState();
    _walls = _buildWalls();
    _coins = _buildCoins(_walls);
    _coins.remove(_player);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });

    _timer = Timer.periodic(_tickRate, (_) {
      if (!mounted) return;
      setState(() {
        _mouthOpen = !_mouthOpen;

        var previousPlayer = _player;
        var previousMonster = _monster;
        _monsterTick++;
        if (_monsterTick >= 3) {
          _monsterTick = 0;
          _moveMonster();
          if (_handleMonsterHit(
            previousPlayer: previousPlayer,
            previousMonster: previousMonster,
          )) {
            return;
          }
        }

        previousPlayer = _player;
        previousMonster = _monster;
        if (_canMove(_queuedDirection)) _direction = _queuedDirection;
        if (_canMove(_direction)) _movePlayer(_direction);
        _handleMonsterHit(
          previousPlayer: previousPlayer,
          previousMonster: previousMonster,
        );
      });
    });

    _countdown = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      setState(() {
        _secondsLeft--;
      });
      if (_secondsLeft <= 0) {
        t.cancel();
        _endGame();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _countdown?.cancel();
    _focusNode.dispose();
    super.dispose();
  }

  Set<Point<int>> _buildWalls() {
    return {
      for (var x = 1; x <= 7; x++) Point(x, 2),
      for (var x = 1; x <= 7; x++) Point(x, 8),
      const Point(2, 4),
      const Point(2, 5),
      const Point(2, 6),
      const Point(6, 4),
      const Point(6, 5),
      const Point(6, 6),
      const Point(4, 5),
      const Point(4, 6),
      const Point(1, 10),
      const Point(7, 10),
    };
  }

  Set<Point<int>> _buildCoins(Set<Point<int>> walls) {
    final coins = <Point<int>>{};
    for (var y = 1; y < _rows - 1; y++) {
      for (var x = 1; x < _columns - 1; x++) {
        final point = Point(x, y);
        if (!walls.contains(point)) coins.add(point);
      }
    }
    return coins;
  }

  bool _canMove(Point<int> direction) {
    if (direction == const Point(0, 0)) return false;
    final next = _wrappedPoint(_player + direction);
    return !_walls.contains(next);
  }

  Point<int> _wrappedPoint(Point<int> point) {
    final x = point.x < 0
        ? _columns - 1
        : point.x >= _columns
        ? 0
        : point.x;
    final y = point.y < 0
        ? _rows - 1
        : point.y >= _rows
        ? 0
        : point.y;
    return Point(x, y);
  }

  void _movePlayer(Point<int> direction) {
    _player = _wrappedPoint(_player + direction);
    if (_coins.remove(_player)) {
      _score++;
      HapticFeedback.selectionClick();
      if (_coins.isEmpty) _finishClearedGame();
    }
  }

  void _finishClearedGame() {
    if (_clearBonusClaimed) {
      _endGame();
      return;
    }
    _clearBonusClaimed = true;
    _score += _clearBonusCoins;
    HapticFeedback.heavyImpact();
    _endGame();
  }

  void _moveMonster() {
    final next = _monster + _monsterDirection;
    if (next.x <= 0 || next.x >= _columns - 1 || _walls.contains(next)) {
      _monsterDirection = Point(-_monsterDirection.x, -_monsterDirection.y);
      _monster = _monster + _monsterDirection;
      return;
    }
    _monster = next;
  }

  bool _handleMonsterHit({
    required Point<int> previousPlayer,
    required Point<int> previousMonster,
  }) {
    final sameCellHit = _player == _monster;
    final crossedPathsHit =
        previousPlayer == _monster && previousMonster == _player;
    if (!sameCellHit && !crossedPathsHit) return false;

    _score = max(0, _score - 5);
    _lastHitPoint = _monster;
    _player = _startPoint;
    _direction = const Point(0, 0);
    _queuedDirection = const Point(0, 0);
    _hitEffectId++;
    HapticFeedback.mediumImpact();
    return true;
  }

  void _setDirection(Point<int> direction) {
    HapticFeedback.lightImpact();
    _focusNode.requestFocus();
    setState(() {
      _queuedDirection = direction;
      if (_canMove(direction)) {
        final previousPlayer = _player;
        final previousMonster = _monster;
        _direction = direction;
        _movePlayer(direction);
        _handleMonsterHit(
          previousPlayer: previousPlayer,
          previousMonster: previousMonster,
        );
      }
    });
  }

  void _handleKey(KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) return;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowUp:
      case LogicalKeyboardKey.keyW:
        _setDirection(const Point(0, -1));
      case LogicalKeyboardKey.arrowDown:
      case LogicalKeyboardKey.keyS:
        _setDirection(const Point(0, 1));
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.keyA:
        _setDirection(const Point(-1, 0));
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.keyD:
        _setDirection(const Point(1, 0));
    }
  }

  void _endGame() {
    if (_isEnding) return;
    _isEnding = true;
    _timer?.cancel();
    _countdown?.cancel();
    if (!mounted) return;
    Navigator.pop(context, _score);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _endGame();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFF10192F),
        appBar: AppBar(
          backgroundColor: const Color(0xFF10192F),
          foregroundColor: Colors.white,
          title: Text('小精靈吃金幣 $_score  ⏱ $_secondsLeft'),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: _endGame,
          ),
        ),
        body: KeyboardListener(
          focusNode: _focusNode,
          autofocus: true,
          onKeyEvent: _handleKey,
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, c) {
                final showTouchControls = c.maxWidth < 600;
                final footerSpace = showTouchControls ? 206.0 : 92.0;
                final boardSize = min(
                  c.maxWidth - 28,
                  c.maxHeight - footerSpace,
                );
                final normalizedBoardSize = boardSize.clamp(280.0, 520.0);

                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _GameStat(
                            icon: Icons.paid,
                            label: '已吃',
                            value: '$_score',
                          ),
                          _GameStat(
                            icon: Icons.timer,
                            label: '剩餘',
                            value: '$_secondsLeft 秒',
                          ),
                          _GameStat(
                            icon: Icons.workspace_premium,
                            label: '全吃',
                            value: '+$_clearBonusCoins',
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Center(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (_) => _focusNode.requestFocus(),
                          onVerticalDragEnd: (details) {
                            final velocity = details.primaryVelocity ?? 0;
                            if (velocity < 0) {
                              _setDirection(const Point(0, -1));
                            } else if (velocity > 0) {
                              _setDirection(const Point(0, 1));
                            }
                          },
                          onHorizontalDragEnd: (details) {
                            final velocity = details.primaryVelocity ?? 0;
                            if (velocity < 0) {
                              _setDirection(const Point(-1, 0));
                            } else if (velocity > 0) {
                              _setDirection(const Point(1, 0));
                            }
                          },
                          child: SizedBox.square(
                            dimension: normalizedBoardSize,
                            child: Stack(
                              clipBehavior: Clip.none,
                              children: [
                                Positioned.fill(
                                  child: CustomPaint(
                                    painter: _CoinMazePainter(
                                      columns: _columns,
                                      rows: _rows,
                                      walls: _walls,
                                      coins: _coins,
                                      player: _player,
                                      direction: _direction,
                                      mouthOpen: _mouthOpen,
                                      monster: _monster,
                                      hitEffectId: _hitEffectId,
                                    ),
                                  ),
                                ),
                                if (_lastHitPoint != null && _hitEffectId > 0)
                                  _HitPenaltyLabel(
                                    key: ValueKey('hit-penalty-$_hitEffectId'),
                                    boardSize: normalizedBoardSize,
                                    columns: _columns,
                                    rows: _rows,
                                    point: _lastHitPoint!,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
                      child: Column(
                        children: [
                          Text(
                            showTouchControls
                                ? '用方向鍵吃金幣，避開怪獸怪獸'
                                : '用方向鍵或 WASD 控制，避開怪獸怪獸',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.78),
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          if (showTouchControls) ...[
                            const SizedBox(height: 12),
                            _GameDPad(onDirection: _setDirection),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _GameStat extends StatelessWidget {
  const _GameStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: const Color(0xFFFFD54F), size: 22),
        const SizedBox(width: 5),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.66),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _GameDPad extends StatelessWidget {
  const _GameDPad({required this.onDirection});

  final ValueChanged<Point<int>> onDirection;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 220,
      height: 154,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: _DPadButton(
              icon: Icons.keyboard_arrow_up,
              onPressed: () => onDirection(const Point(0, -1)),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: _DPadButton(
              icon: Icons.keyboard_arrow_left,
              onPressed: () => onDirection(const Point(-1, 0)),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: _DPadButton(
              icon: Icons.keyboard_arrow_right,
              onPressed: () => onDirection(const Point(1, 0)),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: _DPadButton(
              icon: Icons.keyboard_arrow_down,
              onPressed: () => onDirection(const Point(0, 1)),
            ),
          ),
        ],
      ),
    );
  }
}

class _DPadButton extends StatelessWidget {
  const _DPadButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: const Color(0xFFFFD54F),
        foregroundColor: const Color(0xFF10192F),
        fixedSize: const Size.square(64),
        iconSize: 38,
      ),
    );
  }
}

class _HitPenaltyLabel extends StatelessWidget {
  const _HitPenaltyLabel({
    super.key,
    required this.boardSize,
    required this.columns,
    required this.rows,
    required this.point,
  });

  final double boardSize;
  final int columns;
  final int rows;
  final Point<int> point;

  @override
  Widget build(BuildContext context) {
    final cell = min(boardSize / columns, boardSize / rows);
    final boardWidth = cell * columns;
    final boardHeight = cell * rows;
    final origin = Offset(
      (boardSize - boardWidth) / 2,
      (boardSize - boardHeight) / 2,
    );
    final center = Offset(
      origin.dx + point.x * cell + cell / 2,
      origin.dy + point.y * cell + cell / 2,
    );

    return Positioned(
      left: (center.dx - 52).clamp(0.0, boardSize - 104),
      top: (center.dy - 42).clamp(0.0, boardSize - 42),
      child: IgnorePointer(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 820),
          curve: Curves.easeOutCubic,
          builder: (context, value, child) {
            return Opacity(
              opacity: (1 - value).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -34 * value),
                child: Transform.scale(
                  scale: 1 + 0.18 * (1 - value),
                  child: child,
                ),
              ),
            );
          },
          child: Container(
            width: 104,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFE53935),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: const [
                BoxShadow(
                  blurRadius: 10,
                  offset: Offset(0, 4),
                  color: Color(0x66000000),
                ),
              ],
            ),
            child: const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.paid, color: Color(0xFFFFD54F), size: 18),
                SizedBox(width: 4),
                Text(
                  '金幣 -5',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CoinMazePainter extends CustomPainter {
  const _CoinMazePainter({
    required this.columns,
    required this.rows,
    required this.walls,
    required this.coins,
    required this.player,
    required this.direction,
    required this.mouthOpen,
    required this.monster,
    required this.hitEffectId,
  });

  final int columns;
  final int rows;
  final Set<Point<int>> walls;
  final Set<Point<int>> coins;
  final Point<int> player;
  final Point<int> direction;
  final bool mouthOpen;
  final Point<int> monster;
  final int hitEffectId;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = min(size.width / columns, size.height / rows);
    final boardWidth = cell * columns;
    final boardHeight = cell * rows;
    final origin = Offset(
      (size.width - boardWidth) / 2,
      (size.height - boardHeight) / 2,
    );
    final boardRect = origin & Size(boardWidth, boardHeight);

    final backgroundPaint = Paint()..color = const Color(0xFF172447);
    final borderPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = const Color(0xFF4FC3F7);
    final wallPaint = Paint()..color = const Color(0xFF5C6BC0);
    final coinPaint = Paint()..color = const Color(0xFFFFD54F);
    final coinShinePaint = Paint()..color = const Color(0xFFFFFFFF);
    final playerPaint = Paint()..color = const Color(0xFFFFEE58);
    final monsterPaint = Paint()..color = const Color(0xFFE53935);
    final monsterShadowPaint = Paint()
      ..color = const Color(0x66000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);

    canvas.drawRRect(
      RRect.fromRectAndRadius(boardRect, const Radius.circular(20)),
      backgroundPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(boardRect.deflate(2), const Radius.circular(18)),
      borderPaint,
    );

    for (final wall in walls) {
      final rect = Rect.fromLTWH(
        origin.dx + wall.x * cell + cell * 0.12,
        origin.dy + wall.y * cell + cell * 0.12,
        cell * 0.76,
        cell * 0.76,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, Radius.circular(cell * 0.18)),
        wallPaint,
      );
    }

    for (final coin in coins) {
      final center = Offset(
        origin.dx + coin.x * cell + cell / 2,
        origin.dy + coin.y * cell + cell / 2,
      );
      canvas.drawCircle(center, cell * 0.15, coinPaint);
      canvas.drawCircle(
        center.translate(-cell * 0.04, -cell * 0.05),
        cell * 0.045,
        coinShinePaint,
      );
    }

    final monsterCenter = Offset(
      origin.dx + monster.x * cell + cell / 2,
      origin.dy + monster.y * cell + cell / 2,
    );
    final monsterRect = Rect.fromCenter(
      center: monsterCenter,
      width: cell * 0.72,
      height: cell * 0.64,
    );
    canvas.drawOval(
      monsterRect.shift(Offset(0, cell * 0.07)),
      monsterShadowPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(monsterRect, Radius.circular(cell * 0.22)),
      monsterPaint,
    );
    canvas.drawCircle(
      monsterCenter.translate(-cell * 0.16, -cell * 0.08),
      cell * 0.08,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      monsterCenter.translate(cell * 0.16, -cell * 0.08),
      cell * 0.08,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      monsterCenter.translate(-cell * 0.13, -cell * 0.06),
      cell * 0.035,
      Paint()..color = const Color(0xFF10192F),
    );
    canvas.drawCircle(
      monsterCenter.translate(cell * 0.13, -cell * 0.06),
      cell * 0.035,
      Paint()..color = const Color(0xFF10192F),
    );
    canvas.drawLine(
      monsterCenter.translate(-cell * 0.18, cell * 0.14),
      monsterCenter.translate(cell * 0.18, cell * 0.14),
      Paint()
        ..color = const Color(0xFF10192F)
        ..strokeWidth = cell * 0.045
        ..strokeCap = StrokeCap.round,
    );

    final playerCenter = Offset(
      origin.dx + player.x * cell + cell / 2,
      origin.dy + player.y * cell + cell / 2,
    );
    final radius = cell * 0.38;
    final directionAngle = _directionAngle();
    final mouthAngle = mouthOpen && direction != const Point(0, 0)
        ? pi / 3.2
        : pi / 12;
    canvas.drawArc(
      Rect.fromCircle(center: playerCenter, radius: radius),
      directionAngle + mouthAngle / 2,
      (pi * 2) - mouthAngle,
      true,
      playerPaint,
    );
    canvas.drawCircle(
      playerCenter + Offset(0, -radius * 0.45),
      radius * 0.1,
      Paint()..color = const Color(0xFF10192F),
    );
  }

  double _directionAngle() {
    if (direction == const Point(-1, 0)) return pi;
    if (direction == const Point(0, -1)) return -pi / 2;
    if (direction == const Point(0, 1)) return pi / 2;
    return 0;
  }

  @override
  bool shouldRepaint(covariant _CoinMazePainter oldDelegate) {
    return oldDelegate.coins != coins ||
        oldDelegate.player != player ||
        oldDelegate.direction != direction ||
        oldDelegate.mouthOpen != mouthOpen ||
        oldDelegate.monster != monster ||
        oldDelegate.hitEffectId != hitEffectId;
  }
}

// ===== 商店 =====
class ShopPage extends StatefulWidget {
  const ShopPage({
    super.key,
    required this.coins,
    required this.fish,
    required this.salmon,
    required this.deluxeSteak,
    required this.onBuy,
  });

  final int coins;
  final int fish;
  final int salmon;
  final int deluxeSteak;
  final void Function(FoodKind kind, int amount) onBuy;

  @override
  State<ShopPage> createState() => _ShopPageState();
}

class _ShopPageState extends State<ShopPage> {
  int amount = 1;
  FoodKind selectedKind = FoodKind.regularFish;
  late final TextEditingController controller;

  @override
  void initState() {
    super.initState();
    controller = TextEditingController(text: '$amount');
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void updateAmount(int newAmount) {
    final value = newAmount.clamp(1, 99);
    setState(() {
      amount = value;
      controller.text = '$amount';
      controller.selection = TextSelection.fromPosition(
        TextPosition(offset: controller.text.length),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final selectedFood = _foodSpecOf(selectedKind);
    final totalPrice = amount * selectedFood.price;
    final canBuy = widget.coins >= totalPrice;

    return Scaffold(
      appBar: AppBar(title: const Text('商店')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      '海味商店',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text('目前金幣：${widget.coins}'),
                    const SizedBox(height: 8),
                    Text(
                      '庫存：魚 ${widget.fish}｜鮭魚 ${widget.salmon}｜魚排 ${widget.deluxeSteak}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 18),
                    for (final food in _foodSpecs) ...[
                      _FoodShopTile(
                        food: food,
                        selected: selectedKind == food.kind,
                        onSelected: () {
                          setState(() {
                            selectedKind = food.kind;
                          });
                        },
                      ),
                      const SizedBox(height: 10),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton.filledTonal(
                          onPressed: amount <= 1
                              ? null
                              : () => updateAmount(amount - 1),
                          icon: const Icon(Icons.remove),
                        ),
                        const SizedBox(width: 12),
                        SizedBox(
                          width: 92,
                          child: TextField(
                            controller: controller,
                            textAlign: TextAlign.center,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(
                              labelText: '數量',
                              helperText: '1～99',
                              border: OutlineInputBorder(),
                              isDense: true,
                            ),
                            onChanged: (value) {
                              final parsed = int.tryParse(value);
                              if (parsed == null) return;
                              updateAmount(parsed);
                            },
                            onSubmitted: (value) {
                              final parsed = int.tryParse(value) ?? 1;
                              updateAmount(parsed);
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        IconButton.filledTonal(
                          onPressed: amount >= 99
                              ? null
                              : () => updateAmount(amount + 1),
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '總價：$totalPrice 金幣',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: canBuy ? const Color(0xFF1565C0) : Colors.red,
                      ),
                    ),
                    if (!canBuy) ...[
                      const SizedBox(height: 6),
                      const Text(
                        '金幣不足，先去小遊戲賺金幣。',
                        style: TextStyle(color: Colors.red),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      onPressed: canBuy
                          ? () => widget.onBuy(selectedKind, amount)
                          : null,
                      icon: const Icon(Icons.shopping_cart),
                      label: Text('購買 $amount 份${selectedFood.shortName}'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FoodShopTile extends StatelessWidget {
  const _FoodShopTile({
    required this.food,
    required this.selected,
    required this.onSelected,
  });

  final _FoodSpec food;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onSelected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected
              ? const Color(0xFFE0F7FA)
              : Colors.white.withValues(alpha: 0.78),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? const Color(0xFF00ACC1) : const Color(0xFFE0E0E0),
            width: selected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected
                  ? const Color(0xFF00838F)
                  : const Color(0xFF78909C),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    food.name,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${food.price} 金幣｜飽食度 +${food.hungerGain}｜爆擊 ${food.criticalChancePercent}%',
                    style: const TextStyle(
                      color: Color(0xFF455A64),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '爆擊飽食度 +${food.criticalHungerGain}',
                    style: const TextStyle(
                      color: Color(0xFFFF6D00),
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class CollectionPage extends StatelessWidget {
  const CollectionPage({super.key, required this.ownedFriends});

  final Set<String> ownedFriends;

  static const friends = ['小海龜', '水母', '海豹', '鯊魚寶寶'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('夥伴圖鑑')),
      body: GridView.count(
        padding: const EdgeInsets.all(20),
        crossAxisCount: 2,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        children: [
          for (final friend in friends)
            _CollectionTile(
              name: friend,
              unlocked: ownedFriends.contains(friend),
            ),
        ],
      ),
    );
  }
}

class _CollectionTile extends StatelessWidget {
  const _CollectionTile({required this.name, required this.unlocked});

  final String name;
  final bool unlocked;

  String get emoji {
    switch (name) {
      case '小海龜':
        return '🐢';
      case '水母':
        return '🪼';
      case '海豹':
        return '🦭';
      case '鯊魚寶寶':
        return '🦈';
      default:
        return '❓';
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              unlocked ? emoji : '?',
              style: const TextStyle(fontSize: 54, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Text(
              unlocked ? name : '未知夥伴',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ],
        ),
      ),
    );
  }
}

class GachaPage extends StatefulWidget {
  const GachaPage({super.key, required this.coins});

  final int coins;

  @override
  State<GachaPage> createState() => _GachaPageState();
}

class _GachaPageState extends State<GachaPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool isDrawing = false;
  String resultText = '按下按鈕抽取海洋夥伴';
  String resultEmoji = '🎁';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  String _randomFriend() {
    final random = Random().nextInt(100);
    if (random < 40) return '小海龜';
    if (random < 70) return '水母';
    if (random < 90) return '海豹';
    return '鯊魚寶寶';
  }

  String _emojiOf(String friend) {
    switch (friend) {
      case '小海龜':
        return '🐢';
      case '水母':
        return '🪼';
      case '海豹':
        return '🦭';
      case '鯊魚寶寶':
        return '🦈';
      default:
        return '❓';
    }
  }

  void _draw() {
    if (widget.coins < 10) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('金幣不足，需要 10 枚金幣')));
      return;
    }

    setState(() {
      isDrawing = true;
      resultText = '扭蛋轉動中...';
      resultEmoji = '🫧';
    });

    _controller.repeat();
    HapticFeedback.lightImpact();

    Future.delayed(const Duration(milliseconds: 1300), () {
      if (!mounted) return;
      _controller.stop();
      final friend = _randomFriend();
      setState(() {
        isDrawing = false;
        resultText = '抽到：$friend！';
        resultEmoji = _emojiOf(friend);
      });

      Future.delayed(const Duration(milliseconds: 700), () {
        if (!mounted) return;
        Navigator.pop(context, friend);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('海洋扭蛋機')),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFDFF6FF), Color(0xFFE7D8FF)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'OCEAN GACHA',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF1565C0),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text('目前金幣：${widget.coins}　抽一次 10 金幣'),
                      const SizedBox(height: 24),
                      RotationTransition(
                        turns: _controller,
                        child: Container(
                          width: 150,
                          height: 150,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFFBDEFFF), Color(0xFF9B7BFF)],
                            ),
                            border: Border.all(color: Colors.white, width: 6),
                            boxShadow: const [
                              BoxShadow(
                                blurRadius: 18,
                                offset: Offset(0, 8),
                                color: Color(0x33000000),
                              ),
                            ],
                          ),
                          child: Text(
                            resultEmoji,
                            style: const TextStyle(fontSize: 64),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Text(
                        resultText,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF5E35B1),
                        ),
                      ),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        onPressed: isDrawing ? null : _draw,
                        icon: const Icon(Icons.casino),
                        label: const Text('抽一次'),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        '機率：小海龜 40%｜水母 30%｜海豹 20%｜鯊魚寶寶 10%',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF455A64)),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
