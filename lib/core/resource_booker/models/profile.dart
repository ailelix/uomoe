class RbProfile {
  const RbProfile({
    required this.identity,
    this.displayName = '',
    this.email,
    this.groups = const [],
    this.userGroups = const [],
    this.resourceIdentities = const [],
  });

  final String identity;
  final String displayName;
  final String? email;
  final List<String> groups;
  final List<String> userGroups;
  final List<String> resourceIdentities;

  factory RbProfile.fromJson(Map<String, Object?> json) {
    List<String> stringList(Object? raw) => [
          if (raw is List)
            for (final item in raw)
              if (item is String) item else if (item is Map && item['Name'] is String) item['Name'] as String,
        ];

    return RbProfile(
      identity: (json['Identity'] as String?) ?? '',
      displayName: (json['Name'] as String?) ??
          (json['DisplayName'] as String?) ??
          '',
      email: json['Email'] as String? ?? json['EmailAddress'] as String?,
      groups: stringList(json['Groups']),
      userGroups: stringList(json['UserGroups']),
      resourceIdentities: stringList(json['ResourceIdentities']),
    );
  }
}
