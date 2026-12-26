import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A zone's segments as dots round a ring, placed where they sit on the device, in their
/// colours. Tapping a dot selects that segment.
class LightingRing extends StatelessWidget {
  /// 0.0-1.0 clockwise from the top, one per segment.
  final List<double> positions;

  /// 0xRRGGBB per segment, same order as [positions].
  final List<int> colors;
  final int selected;
  final ValueChanged<int> onSelect;
  final bool enabled;

  const LightingRing({
    super.key,
    required this.positions,
    required this.colors,
    required this.selected,
    required this.onSelect,
    this.enabled = true,
  });

  static const double _size = 180;
  static const double _dot = 44;

  Offset _centre(int i) {
    final angle =
        positions[i] * 2 * math.pi - math.pi / 2; // clockwise from the top
    const r = (_size - _dot) / 2;
    return Offset(
      _size / 2 + r * math.cos(angle),
      _size / 2 + r * math.sin(angle),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: IgnorePointer(
        ignoring: !enabled,
        child: SizedBox(
          width: _size,
          height: _size,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(_dot / 2),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
              for (var i = 0; i < positions.length; i++)
                Positioned(
                  left: _centre(i).dx - _dot / 2,
                  top: _centre(i).dy - _dot / 2,
                  child: GestureDetector(
                    key: ValueKey('lighting_segment_$i'),
                    onTap: () => onSelect(i),
                    child: Container(
                      width: _dot,
                      height: _dot,
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: i == selected
                              ? theme.colorScheme.onSurface
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(
                            0xFF000000 | (i < colors.length ? colors[i] : 0),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
