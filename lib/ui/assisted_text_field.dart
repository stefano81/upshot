import 'package:material_ui/material_ui.dart';

/// A text field that suggests known values as the user types; free
/// text is always allowed. [controller] stays the source of truth —
/// the editor's load/save path reads it directly.
class AssistedTextField extends StatefulWidget {
  const AssistedTextField({
    super.key,
    required this.controller,
    required this.suggestions,
    required this.decoration,
  });

  final TextEditingController controller;
  final List<String> suggestions;
  final InputDecoration decoration;

  @override
  State<AssistedTextField> createState() => _AssistedTextFieldState();
}

class _AssistedTextFieldState extends State<AssistedTextField> {
  final _focusNode = FocusNode();

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      textEditingController: widget.controller,
      focusNode: _focusNode,
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        return widget.suggestions
            .where((option) => option.toLowerCase().contains(query))
            .take(8);
      },
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          decoration: widget.decoration,
          onFieldSubmitted: (_) => onFieldSubmitted(),
        );
      },
    );
  }
}
