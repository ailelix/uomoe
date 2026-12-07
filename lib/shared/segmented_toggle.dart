import 'package:material_ui/material_ui.dart';

/// A single option rendered inside [SegmentedToggle].
class SegmentedToggleOption<T> {
  const SegmentedToggleOption({
    required this.value,
    required this.label,
    this.icon,
    this.count,
  });

  final T value;
  final String label;
  final IconData? icon;

  /// Optional count shown after [label] as `(n)`. The label is truncated
  /// before the count is, so the number stays visible in narrow segments.
  final int? count;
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
            label: _SegmentLabel(label: option.label, count: option.count),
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

/// Single-line segment label: [label] ellipsizes, the optional `(count)`
/// suffix never does.
class _SegmentLabel extends StatelessWidget {
  const _SegmentLabel({required this.label, this.count});

  final String label;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
    );
    if (count == null) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: text),
        Text(' ($count)', maxLines: 1, softWrap: false),
      ],
    );
  }
}
