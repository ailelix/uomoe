import 'package:uomoe/app/l10n/app_localizations.dart';

/// Descriptor for an optional feature shown in onboarding and Settings
/// (spec §6.1, §6.8; outline §2.2).
class OptionalFeature {
  const OptionalFeature({
    required this.id,
    required this.title,
    required this.description,
  });

  final String id;
  final String Function(AppLocalizations l10n) title;
  final String Function(AppLocalizations l10n) description;
}

/// Optional features enabled in this build.
///
/// Intentionally empty in v1 (Resource Booker is deferred); because this list
/// is empty, onboarding skips `/onboarding/features` and Settings hides the
/// Optional features section.
const List<OptionalFeature> optionalFeatures = [];
