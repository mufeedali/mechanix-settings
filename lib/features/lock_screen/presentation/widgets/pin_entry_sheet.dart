import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mechanix_settings/core/constants/icons.dart';
import 'package:mechanix_settings/features/lock_screen/data/models/pin_status.dart';
import 'package:mechanix_settings/l10n/app_localizations.dart';
import 'package:widgets/widgets.dart';

/// Asks for a new PIN twice; pops with it once both match, or with null.
class PinEntrySheet extends StatefulWidget {
  const PinEntrySheet({super.key});

  /// Shows the sheet; the PIN entered, or null if dismissed.
  static Future<String?> show(BuildContext context) =>
      MechanixBottomSheet.showModal<String>(
        context: context,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        builder: (_) => const PinEntrySheet(),
      );

  @override
  State<PinEntrySheet> createState() => _PinEntrySheetState();
}

class _PinEntrySheetState extends State<PinEntrySheet> {
  final _controller = TextEditingController();

  /// The first entry, once given; then the field asks for it again.
  String? _first;
  bool _mismatch = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    final pin = _controller.text;
    if (!PinStatus.isValid(pin)) return;
    final first = _first;
    if (first == null) {
      setState(() {
        _first = pin;
        _mismatch = false;
        _controller.clear();
      });
    } else if (first == pin) {
      Navigator.of(context).pop(pin);
    } else {
      setState(() {
        _first = null;
        _mismatch = true;
        _controller.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final confirming = _first != null;

    return Padding(
      padding: const EdgeInsets.only(left: 20, right: 20, top: 8, bottom: 24),
      child: ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) {
          final valid = PinStatus.isValid(value.text);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  MechanixIconButton.standard(
                    icon: ImageIcon(
                      const AssetImage(SettingIcons.back),
                      color: theme.colorScheme.onSurface,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    confirming
                        ? l10n.lockScreenConfirmPin
                        : l10n.lockScreenEnterPin,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: theme.colorScheme.onSurface,
                    ),
                  ),
                  const Spacer(),
                  MechanixIconButton.standard(
                    key: const ValueKey('pin_next'),
                    icon: ImageIcon(
                      const AssetImage(SettingIcons.check),
                      color: valid
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurface.withValues(alpha: 0.38),
                    ),
                    onPressed: valid ? _next : null,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              MechanixTextField.outlined(
                key: ValueKey(confirming),
                controller: _controller,
                autofocus: true,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: PinStatus.lengths.last,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                hintText: l10n.lockScreenPinLengthHint,
                errorText: _mismatch ? l10n.lockScreenPinMismatch : null,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => valid ? _next() : null,
              ),
            ],
          );
        },
      ),
    );
  }
}
