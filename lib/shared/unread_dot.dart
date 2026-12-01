import 'package:material_ui/material_ui.dart';

/// Small circular unread indicator dot (spec §6.4, §6.9).
class UnreadDot extends StatelessWidget {
  const UnreadDot({
    super.key,
    this.visible = true,
    this.size = 8,
    this.color,
    this.reserveSpace = false,
  });

  final bool visible;
  final double size;
  final Color? color;
  final bool reserveSpace;

  @override
  Widget build(BuildContext context) {
    if (!visible) {
      return reserveSpace
          ? SizedBox(width: size, height: size)
          : const SizedBox.shrink();
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color ?? Theme.of(context).colorScheme.primary,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// List row displaying an [UnreadDot] alongside standard [ListTile] content
/// (spec §6.9).
class UnreadListTile extends StatelessWidget {
  const UnreadListTile({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.unread = false,
    this.onTap,
    this.onLongPress,
    this.selected = false,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final bool unread;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final effectiveLeading = leading == null
        ? UnreadDot(visible: unread, reserveSpace: true)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              UnreadDot(visible: unread, reserveSpace: true),
              const SizedBox(width: 8),
              leading!,
            ],
          );

    return ListTile(
      leading: effectiveLeading,
      title: title,
      subtitle: subtitle,
      trailing: trailing,
      onTap: onTap,
      onLongPress: onLongPress,
      selected: selected,
    );
  }
}
