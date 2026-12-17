import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Whole-number field with a unit, a plain-language helper, and quick preset values.
class RuleNumberField extends StatelessWidget {
  const RuleNumberField({
    required this.controller,
    required this.label,
    required this.unit,
    required this.helper,
    required this.validator,
    this.presets = const <int>[],
    this.enabled = true,
    this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String unit;
  final String helper;
  final String? Function(String?) validator;
  final List<int> presets;
  final bool enabled;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: controller,
          enabled: enabled,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          autovalidateMode: AutovalidateMode.always,
          validator: validator,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: label,
            suffixText: unit,
            helperText: helper,
            helperMaxLines: 3,
          ),
        ),
        if (presets.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final preset in presets)
                  ActionChip(
                    label: Text('$preset $unit'),
                    tooltip: 'Usar $preset $unit',
                    onPressed: enabled
                        ? () {
                            controller.text = '$preset';
                            onChanged?.call('$preset');
                          }
                        : null,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
