import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/brand_colours.dart';
import '../../shared/widgets/design.dart';

/// Chooses the parlour's colour: a ready-made one, or any other by moving the
/// sliders or typing its code.
class ColourPicker extends StatefulWidget {
  final Color value;
  final ValueChanged<Color> onChanged;
  const ColourPicker({super.key, required this.value, required this.onChanged});

  @override
  State<ColourPicker> createState() => _ColourPickerState();
}

class _ColourPickerState extends State<ColourPicker> {
  late final _code = TextEditingController(text: BrandColour.codeOf(widget.value));
  late HSLColor _own = HSLColor.fromColor(widget.value);
  late bool _isOwn = BrandColour.values.every((c) => c.value != widget.value.toARGB32());
  String? _error;

  @override
  void didUpdateWidget(ColourPicker old) {
    super.didUpdateWidget(old);
    // Reset from outside, not by typing or sliding here.
    if (widget.value != old.value && widget.value != _own.toColor()) {
      _show(widget.value);
      _isOwn = BrandColour.values.every((c) => c.value != widget.value.toARGB32());
    }
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _show(Color color) {
    _own = HSLColor.fromColor(color);
    _code.text = BrandColour.codeOf(color);
    _error = null;
  }

  void _choose(Color color) {
    setState(() => _show(color));
    widget.onChanged(color);
  }

  void _slide(HSLColor own) {
    setState(() {
      _own = own;
      _code.text = BrandColour.codeOf(own.toColor());
      _error = null;
    });
    widget.onChanged(own.toColor());
  }

  void _type(String text) {
    final color = BrandColour.parse(text);
    setState(() {
      _error = color == null ? tr('Enter 6 letters or numbers, such as C2176F') : null;
      if (color != null) _own = HSLColor.fromColor(color);
    });
    if (color != null) widget.onChanged(color);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in BrandColour.values)
              ChoiceChip(
                avatar: CircleAvatar(backgroundColor: Color(c.value)),
                label: Text(c.label),
                selected: !_isOwn && widget.value.toARGB32() == c.value,
                onSelected: (_) {
                  _isOwn = false;
                  _choose(Color(c.value));
                },
              ),
            ChoiceChip(
              avatar: const Icon(Icons.tune_rounded, size: 18),
              label: Text(tr('Your Own')),
              selected: _isOwn,
              onSelected: (_) => setState(() => _isOwn = true),
            ),
          ],
        ),
        if (_isOwn) ...[
          const SizedBox(height: 16),
          Text(tr('Colour'), style: context.text.label),
          Slider(
            value: _own.hue,
            max: 360,
            label: tr('Colour'),
            semanticFormatterCallback: (hue) => tr('{hue} of 360', {'hue': hue.round()}),
            onChanged: (hue) => _slide(HSLColor.fromAHSL(1, hue,
                _own.saturation < 0.2 ? 0.7 : _own.saturation, _own.lightness.clamp(0.15, 0.6))),
          ),
          Text(tr('Darker or lighter'), style: context.text.label),
          Slider(
            value: _own.lightness.clamp(0.1, 0.9),
            min: 0.1,
            max: 0.9,
            label: tr('Darker or lighter'),
            onChanged: (lightness) => _slide(_own.withLightness(lightness)),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _code,
            onChanged: _type,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: tr('Colour Code'),
              prefixText: '#',
              errorText: _error,
              helperText: tr('From your logo or designer, if you have one'),
            ),
          ),
        ],
        if (BrandPalette.of(widget.value).isAdjusted) ...[
          const SizedBox(height: 12),
          Notice(
            tr('This colour is too light to read white text on, so the app uses a darker shade of it.'),
            tone: NoticeTone.warning,
          ),
        ],
      ],
    );
  }
}
