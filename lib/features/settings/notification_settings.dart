import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uomoe/app/l10n/app_localizations.dart';
import 'package:uomoe/app/settings/settings_providers.dart';
import 'package:uomoe/features/notifications/notification_controller.dart';
import 'package:uomoe/features/notifications/notification_model.dart';
import 'package:uomoe/features/notifications/notification_text.dart';

/// Tiles of the Settings "Notifications" group (the page adds the header).
class NotificationSettingsSection extends ConsumerWidget {
  const NotificationSettingsSection({super.key});

  static bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final settings = ref.watch(appSettingsProvider);
    final notifier = ref.read(appSettingsProvider.notifier);
    final on = settings.notificationsEnabled;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.notifications_outlined),
          title: Text(l10n.settingsNotificationsTitle),
          value: on,
          onChanged: (value) => _setEnabled(context, ref, value),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.event_outlined),
          title: Text(l10n.settingsNotifyDueTitle),
          value: settings.notifyDue,
          onChanged: on ? notifier.setNotifyDue : null,
        ),
        ListTile(
          leading: const Icon(Icons.schedule_outlined),
          title: Text(l10n.settingsDueLeadsTitle),
          subtitle: Text(dueLeadsSummary(l10n, settings.dueLeads)),
          trailing: const Icon(Icons.chevron_right),
          enabled: on && settings.notifyDue,
          onTap: () => _editLeads(context, ref, settings.dueLeads),
        ),
        SwitchListTile(
          secondary: const Icon(Icons.mail_outline),
          title: Text(l10n.settingsNotifyInboxTitle),
          value: settings.notifyInbox,
          onChanged: on ? notifier.setNotifyInbox : null,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.campaign_outlined),
          title: Text(l10n.settingsNotifyAnnouncementsTitle),
          value: settings.notifyAnnouncements,
          onChanged: on ? notifier.setNotifyAnnouncements : null,
        ),
        if (_isDesktop)
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(
              l10n.settingsNotificationsDesktopHint,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
      ],
    );
  }

  Future<void> _setEnabled(
    BuildContext context,
    WidgetRef ref,
    bool value,
  ) async {
    final settings = ref.read(appSettingsProvider.notifier);
    if (!value) {
      await settings.setNotificationsEnabled(false);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final denied = AppLocalizations.of(context)!
        .settingsNotificationsPermissionDenied;
    final granted = await ref.read(localNotifierProvider).requestPermission();
    if (!granted) {
      messenger.showSnackBar(SnackBar(content: Text(denied)));
      return;
    }
    await settings.setNotificationsEnabled(true);
  }

  Future<void> _editLeads(
    BuildContext context,
    WidgetRef ref,
    Set<DueLead> current,
  ) async {
    final selected = await showDialog<Set<DueLead>>(
      context: context,
      builder: (_) => _DueLeadsDialog(initial: current),
    );
    if (selected != null) {
      await ref.read(appSettingsProvider.notifier).setDueLeads(selected);
    }
  }
}

/// "1 day, 1 hour": selected leads, longest first; "Off" when none.
String dueLeadsSummary(AppLocalizations l10n, Set<DueLead> leads) {
  if (leads.isEmpty) return l10n.settingsDueLeadsOff;
  final sorted = leads.toList()
    ..sort((a, b) => b.duration.compareTo(a.duration));
  return sorted
      .map((lead) => dueLeadLabel(l10n, lead))
      .join(l10n.settingsDueLeadsSeparator);
}

class _DueLeadsDialog extends StatefulWidget {
  const _DueLeadsDialog({required this.initial});

  final Set<DueLead> initial;

  @override
  State<_DueLeadsDialog> createState() => _DueLeadsDialogState();
}

class _DueLeadsDialogState extends State<_DueLeadsDialog> {
  late final Set<DueLead> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.settingsDueLeadsTitle),
      contentPadding: const EdgeInsets.symmetric(vertical: 8),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final lead in DueLead.values.reversed)
            CheckboxListTile(
              title: Text(dueLeadLabel(l10n, lead)),
              value: _selected.contains(lead),
              onChanged: (checked) => setState(() {
                if (checked ?? false) {
                  _selected.add(lead);
                } else {
                  _selected.remove(lead);
                }
              }),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_selected),
          child: Text(l10n.settingsDueLeadsSave),
        ),
      ],
    );
  }
}
