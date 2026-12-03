import 'package:uomoe/app/l10n/app_localizations.dart';

const String kResourceBookerFeatureId = 'resource_booker';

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

String _resourceBookerTitle(AppLocalizations l10n) =>
    l10n.optionalResourceBookerTitle;

String _resourceBookerDescription(AppLocalizations l10n) =>
    l10n.optionalResourceBookerDescription;

/// Optional features enabled in this build.
const List<OptionalFeature> optionalFeatures = [
  OptionalFeature(
    id: kResourceBookerFeatureId,
    title: _resourceBookerTitle,
    description: _resourceBookerDescription,
  ),
];
