import 'json_helpers.dart';

class CanvasUser {
  const CanvasUser({
    required this.id,
    required this.name,
    this.shortName,
    this.sortableName,
    this.avatarUrl,
    this.primaryEmail,
    this.loginId,
  });

  final int id;
  final String name;
  final String? shortName;
  final String? sortableName;
  final Uri? avatarUrl;
  final String? primaryEmail;
  final String? loginId;

  factory CanvasUser.fromJson(Map<String, Object?> json) {
    return CanvasUser(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      shortName: json['short_name'] as String?,
      sortableName: json['sortable_name'] as String?,
      avatarUrl: parseUri(json['avatar_url']),
      primaryEmail: json['primary_email'] as String?,
      loginId: json['login_id'] as String?,
    );
  }
}
