/// A display setting that changed, from mxbrightnessd or mxpowerd's settings.
sealed class DisplayChange {
  const DisplayChange();
}

/// Perceived brightness, 0.0-1.0.
final class BrightnessChange extends DisplayChange {
  final double value;
  const BrightnessChange(this.value);
}

final class AutoBrightnessChange extends DisplayChange {
  final bool value;
  const AutoBrightnessChange(this.value);
}

/// Whether the device has a light sensor to follow.
final class AutoBrightnessAvailableChange extends DisplayChange {
  final bool value;
  const AutoBrightnessAvailableChange(this.value);
}

/// Seconds before the screen goes off; 0 means never (keep awake).
final class ScreenTimeoutChange extends DisplayChange {
  final int value;
  const ScreenTimeoutChange(this.value);
}

/// Whether the panel runs at its highest refresh rate (on) or 60 Hz (off).
final class SmoothMotionChange extends DisplayChange {
  final bool value;
  const SmoothMotionChange(this.value);
}
