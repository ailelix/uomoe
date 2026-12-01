import 'package:material_ui/material_ui.dart';

/// A single option rendered inside [SegmentedToggle].
class SegmentedToggleOption<T> {
  const SegmentedToggleOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

/// Consistent Material 3 single-selection [SegmentedButton] wrapper (spec §6.9).
class SegmentedToggle<T> extends StatelessWidget {
  const SegmentedToggle({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.showSelectedIcon = false,
  });

  final List<SegmentedToggleOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool showSelectedIcon;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<T>(
      multiSelectionEnabled: false,
      emptySelectionAllowed: false,
      showSelectedIcon: showSelectedIcon,
      segments: [
        for (final option in options)
          ButtonSegment<T>(
            value: option.value,
            label: Text(option.label),
            icon: option.icon == null ? null : Icon(option.icon),
          ),
      ],
      selected: {selected},
      onSelectionChanged: (selection) {
        if (selection.isNotEmpty) {
          onChanged(selection.first);
        }
      },
    );
  }
}
