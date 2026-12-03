import 'package:material_ui/material_ui.dart';

/// The uomoe app icon, rounded like a launcher icon.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 88});

  /// Width and height in logical pixels.
  final double size;

  /// Bundled asset (288 px, resized from `assets/icon/icon.png`).
  static const String asset = 'assets/images/app_logo.png';

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(size * 0.23),
      child: Image.asset(
        asset,
        width: size,
        height: size,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
