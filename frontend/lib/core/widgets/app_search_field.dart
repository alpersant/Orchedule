import 'package:flutter/material.dart';

/// Search box with a clear button. The search runs on Enter or when the search button is pressed.
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    required this.onSearch,
    this.label = 'Buscar',
    this.text = '',
    super.key,
  });

  final ValueChanged<String> onSearch;
  final String label;

  /// The search currently applied; the field follows it when it is changed from outside.
  final String text;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.text);

  @override
  void didUpdateWidget(covariant AppSearchField oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.text != widget.text && _controller.text != widget.text) {
      _controller.text = widget.text;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() => widget.onSearch(_controller.text.trim());

  void _clear() {
    _controller.clear();
    widget.onSearch('');
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) {
        return TextField(
          controller: _controller,
          maxLength: 150,
          buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _submit(),
          decoration: InputDecoration(
            labelText: widget.label,
            hintText: 'Escribe y pulsa Intro',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (value.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Borrar búsqueda',
                    onPressed: _clear,
                    icon: const Icon(Icons.close),
                  ),
                IconButton(
                  tooltip: 'Buscar',
                  onPressed: _submit,
                  icon: const Icon(Icons.arrow_forward),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
