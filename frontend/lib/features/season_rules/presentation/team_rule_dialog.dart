import 'package:flutter/material.dart';

import '../domain/season_rules.dart';
import 'rule_number_field.dart';

typedef TeamRuleValues = ({int restHours, int matchesPerWeek});

/// Asks for the rule values of one team. Returns null when the user cancels.
class TeamRuleDialog extends StatefulWidget {
  const TeamRuleDialog({required this.team, super.key});

  final TeamRuleEntry team;

  @override
  State<TeamRuleDialog> createState() => _TeamRuleDialogState();
}

class _TeamRuleDialogState extends State<TeamRuleDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _rest =
      TextEditingController(text: '${widget.team.minRestHours}');
  late final TextEditingController _week =
      TextEditingController(text: '${widget.team.maxMatchesPerWeek}');

  @override
  void dispose() {
    _rest.dispose();
    _week.dispose();
    super.dispose();
  }

  void _submit() {
    if (_formKey.currentState?.validate() != true) {
      return;
    }

    Navigator.of(context).pop<TeamRuleValues>(
      (
        restHours: int.parse(_rest.text.trim()),
        matchesPerWeek: int.parse(_week.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.team.overridden ? 'Editar excepción' : 'Crear excepción'),
      scrollable: true,
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Estos valores sustituyen a los de la temporada solo para '
                '"${widget.team.teamName}".',
              ),
              const SizedBox(height: 16),
              RuleNumberField(
                controller: _rest,
                label: 'Descanso mínimo entre partidos',
                unit: 'horas',
                helper: 'De 0 a $kMaxRestHours horas.',
                validator: validateRestHours,
                presets: const [24, 48, 72],
              ),
              const SizedBox(height: 16),
              RuleNumberField(
                controller: _week,
                label: 'Máximo de partidos por semana',
                unit: 'partidos',
                helper: 'De 1 a $kMaxMatchesPerWeek partidos.',
                validator: validateMatchesPerWeek,
                presets: const [1, 2, 3],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Guardar excepción'),
        ),
      ],
    );
  }
}
