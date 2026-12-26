import 'dart:convert';
import 'dart:math' as math;

import 'package:equatable/equatable.dart';

/// The effects the LED service knows (`kind` in its JSON).
enum LightingEffectKind {
  solid,
  segments,
  gradient,
  breathing,
  shift,
  wave,
  rainbow,
  custom;

  /// Effects that change over time; they cost a little battery while the lights are on.
  bool get isAnimated => switch (this) {
    breathing || shift || wave || rainbow || custom => true,
    solid || segments || gradient => false,
  };

  /// How many colours the effect's editor offers.
  int get colorCount => switch (this) {
    solid || breathing => 1,
    gradient || shift || wave => 2,
    rainbow || custom => 0,
    segments => -1, // one per segment
  };

  /// Effects the page can edit (custom animations come from `uru-leds effect` or other tools).
  static const editable = [
    solid,
    segments,
    gradient,
    breathing,
    shift,
    wave,
    rainbow,
  ];
}

/// One zone's effect, as the LED service's JSON (`{"kind": ..., ...}`). Unknown fields, such
/// as a custom animation's frames, are kept as they are.
class LightingEffect extends Equatable {
  final LightingEffectKind kind;

  /// 0xRRGGBB values: one for solid and breathing, the list otherwise.
  final List<int> colors;

  /// Milliseconds per cycle for animated effects.
  final int periodMs;
  final Map<String, Object?> _raw;

  static const int minPeriodMs = 250;
  static const int maxPeriodMs = 60000;
  static const int defaultPeriodMs = 3000;

  const LightingEffect._(this.kind, this.colors, this.periodMs, this._raw);

  factory LightingEffect.solid(int color) => LightingEffect._(
    LightingEffectKind.solid,
    [color & 0xFFFFFF],
    defaultPeriodMs,
    const {},
  );

  /// Parses the service's JSON; anything unreadable becomes white.
  factory LightingEffect.fromJson(String json) {
    try {
      final map = jsonDecode(json) as Map<String, Object?>;
      final kind = LightingEffectKind.values.byName(map['kind'] as String);
      int hex(Object? v) => int.parse(v as String, radix: 16) & 0xFFFFFF;
      final colors = <int>[
        if (map['color'] != null) hex(map['color']),
        for (final c in (map['colors'] as List<Object?>?) ?? const []) hex(c),
        if (kind == LightingEffectKind.custom)
          for (final f in (map['frames'] as List<Object?>?) ?? const [])
            for (final c
                in ((f as Map<String, Object?>)['colors'] as List<Object?>?) ??
                    const [])
              hex(c),
      ];
      final period = (map['period_ms'] as num?)?.toInt() ?? defaultPeriodMs;
      return LightingEffect._(kind, colors, period, map);
    } catch (_) {
      return LightingEffect.solid(0xFFFFFF);
    }
  }

  /// The colour that stands for the effect (the first one), white if none.
  int get primary => colors.isEmpty ? 0xFFFFFF : colors.first;

  String toJson() {
    String hex(int c) =>
        (c & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    return jsonEncode(switch (kind) {
      LightingEffectKind.solid => {'kind': 'solid', 'color': hex(primary)},
      LightingEffectKind.breathing => {
        'kind': 'breathing',
        'color': hex(primary),
        'period_ms': periodMs,
      },
      LightingEffectKind.segments || LightingEffectKind.gradient => {
        'kind': kind.name,
        'colors': colors.map(hex).toList(),
      },
      LightingEffectKind.shift || LightingEffectKind.wave => {
        'kind': kind.name,
        'colors': colors.map(hex).toList(),
        'period_ms': periodMs,
      },
      LightingEffectKind.rainbow => {'kind': 'rainbow', 'period_ms': periodMs},
      LightingEffectKind.custom => _raw,
    });
  }

  /// This effect as `kind`, keeping the colours and speed that carry over.
  LightingEffect asKind(LightingEffectKind kind, {required int segments}) {
    final first = primary;
    final second = colors.length > 1 ? colors[1] : complement(first);
    final list = switch (kind.colorCount) {
      1 => [first],
      2 => [first, second],
      -1 => List.generate(
        math.max(segments, 1),
        (i) => i < colors.length ? colors[i] : first,
      ),
      _ => <int>[],
    };
    return LightingEffect._(kind, list, periodMs, const {});
  }

  LightingEffect withColor(int index, int color) {
    final list = [...colors];
    while (list.length <= index) {
      list.add(primary);
    }
    list[index] = color & 0xFFFFFF;
    return LightingEffect._(kind, list, periodMs, _raw);
  }

  LightingEffect withPeriod(int ms) =>
      LightingEffect._(kind, colors, ms.clamp(minPeriodMs, maxPeriodMs), _raw);

  /// Slow (0.0) to fast (1.0) as a cycle length: 8 s down to 0.5 s, even steps in perceived speed.
  static int periodForSpeed(double speed) =>
      (8000 * math.pow(500 / 8000, speed.clamp(0.0, 1.0))).round();

  static double speedForPeriod(int ms) =>
      (math.log(ms.clamp(500, 8000) / 8000) / math.log(500 / 8000)).clamp(
        0.0,
        1.0,
      );

  /// A colour across the hue wheel from `c`, for a second colour nobody picked yet.
  static int complement(int c) {
    final r = (c >> 16) & 0xFF, g = (c >> 8) & 0xFF, b = c & 0xFF;
    // Greys have no hue: pick a bright one.
    if (r == g && g == b) {
      return 0xFF00C0;
    }
    final hi = math.max(r, math.max(g, b)), lo = math.min(r, math.min(g, b));
    int flip(int v) => hi + lo - v;
    return (flip(r) << 16) | (flip(g) << 8) | flip(b);
  }

  @override
  List<Object?> get props => [kind, colors, periodMs, toJson()];
}
