import 'package:flutter/material.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';

const int kPinLength = 4;

/// What a PIN screen says, with the keypad under it, or beside it on a phone on
/// its side. It scrolls when even that doesn't fit.
class PinLayout extends StatelessWidget {
  final List<Widget> header;
  final Widget pad;
  const PinLayout({super.key, required this.header, required this.pad});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final top = Column(mainAxisSize: MainAxisSize.min, children: header);
        final isSideways = box.maxWidth > box.maxHeight && box.maxHeight < 600;
        return Center(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(isSideways ? AppSpace.s : AppSpace.xl),
            child: isSideways
                ? Row(children: [
                    Expanded(child: top),
                    const SizedBox(width: AppSpace.xl),
                    Expanded(child: Center(child: pad)),
                  ])
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [top, const SizedBox(height: AppSpace.xl), pad],
                  ),
          ),
        );
      });
}

/// Shared numeric keypad used for PIN entry, confirmation and unlock.
class PinPad extends StatelessWidget {
  final String value;
  final ValueChanged<String> onChanged;
  final int length;

  const PinPad({
    super.key,
    required this.value,
    required this.onChanged,
    this.length = kPinLength,
  });

  void _append(String digit) {
    if (value.length >= length) return;
    onChanged(value + digit);
  }

  void _backspace() {
    if (value.isEmpty) return;
    onChanged(value.substring(0, value.length - 1));
  }

  @override
  Widget build(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '', '0', '⌫'];
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          label: tr('{value} of {length} digits entered',
              {'value': value.length, 'length': length}),
          liveRegion: true,
          child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(length, (i) {
            final filled = i < value.length;
            return Container(
              margin: const EdgeInsets.symmetric(horizontal: 8),
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: filled ? context.brandColor : Colors.transparent,
                border: Border.all(color: context.brandColor, width: 2),
              ),
            );
          }),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: 280,
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 1.4,
            children: keys.map((k) {
              if (k.isEmpty) return const SizedBox.shrink();
              return _PinKey(
                label: k,
                onTap: () => k == '⌫' ? _backspace() : _append(k),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _PinKey extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const _PinKey({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Center(
            child: Text(
              label,
              semanticsLabel: label == '⌫' ? tr('Delete') : null,
              style: context.text.title,
            ),
          ),
        ),
      ),
    );
  }
}
