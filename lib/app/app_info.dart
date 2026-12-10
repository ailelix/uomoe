/// Application version string matching `version` in `pubspec.yaml`.
const String appVersion = '1.1.3+5';

/// Public source repository shown on the About page.
final Uri appRepositoryUrl = Uri.parse('https://github.com/ailelix/uomoe');

/// A person credited on the About page.
class AppDeveloper {
  const AppDeveloper({required this.name, required this.avatarAsset});

  final String name;

  /// Square avatar image bundled under `assets/images/`.
  final String avatarAsset;
}

/// Developers credited on the About page, in display order.
const List<AppDeveloper> appDevelopers = [
  AppDeveloper(
    name: 'Felix (Ailelix) Chen',
    avatarAsset: 'assets/images/developer_felix_chen.jpg',
  ),
];
