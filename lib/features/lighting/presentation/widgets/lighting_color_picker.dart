import 'package:flutter/material.dart';
import 'package:mechanix_settings/core/theme/app_theme.dart';

/// Preset swatches plus a hue bar for anything in between.
class LightingColorPicker extends StatelessWidget {
  /// 0xRRGGBB.
  final int color;
  final ValueChanged<int> onChanged;
  final bool enabled;

  static const List<int> presets = [
    0xFFFFFF,
    0xFF0000,
    0xFF8000,
    0xFFD000,
    0x00FF00,
    0x00C8FF,
    0x0040FF,
    0x8000FF,
    0xFF00C0,
  ];

  const LightingColorPicker({
    super.key,
    required this.color,
    required this.onChanged,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.4,
      child: IgnorePointer(
        ignoring: !enabled,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final preset in presets)
                  _Swatch(
                    color: preset,
                    selected: preset == color,
                    onTap: () => onChanged(preset),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _HueBar(color: color, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final int color;
  final bool selected;
  final VoidCallback onTap;

  const _Swatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 40,
        height: 40,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          border: Border.all(
            color: selected ? AppColors.onSurface : Colors.transparent,
            width: 2,
          ),
        ),
        child: ColoredBox(color: Color(0xFF000000 | color)),
      ),
    );
  }
}

/// Fully saturated colours by hue, matching the slider style of the rest of the app.
class _HueBar extends StatelessWidget {
  final int color;
  final ValueChanged<int> onChanged;

  const _HueBar({required this.color, required this.onChanged});

  static int _colorAt(double fraction) =>
      HSVColor.fromAHSV(
        1,
        fraction.clamp(0.0, 1.0) * 360,
        1,
        1,
      ).toColor().toARGB32() &
      0xFFFFFF;

  @override
  Widget build(BuildContext context) {
    final hsv = HSVColor.fromColor(Color(0xFF000000 | color));
    // Whites and greys have no hue; leave the thumb off the bar for them.
    final double? position = hsv.saturation > 0.05 ? hsv.hue / 360 : null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        const height = 36.0;
        const thumbWidth = 8.0;
        int at(double dx) => _colorAt(dx / width);

        return GestureDetector(
          onHorizontalDragUpdate: (d) => onChanged(at(d.localPosition.dx)),
          onTapDown: (d) => onChanged(at(d.localPosition.dx)),
          child: SizedBox(
            width: width,
            height: height,
            child: Stack(
              children: [
                Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          for (var i = 0; i <= 6; i++)
                            Color(0xFF000000 | _colorAt(i / 6)),
                        ],
                      ),
                    ),
                  ),
                ),
                if (position != null)
                  Positioned(
                    left: (position * width - thumbWidth / 2).clamp(
                      0.0,
                      width - thumbWidth,
                    ),
                    top: 0,
                    bottom: 0,
                    child: Container(
                      width: thumbWidth,
                      decoration: BoxDecoration(
                        color: AppColors.onSurface,
                        border: Border.all(
                          color: AppColors.background,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
