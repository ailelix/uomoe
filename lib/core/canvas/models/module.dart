import 'json_helpers.dart';

class ModuleItem {
  const ModuleItem({
    required this.id,
    required this.title,
    required this.type,
    this.contentId,
    this.pageUrl,
    this.externalUrl,
    this.htmlUrl,
    this.indent = 0,
    this.completed,
    this.requirementType,
    this.requirementMinScore,
    this.dueAt,
    this.pointsPossible,
  });

  final int id;
  final String title;
  final String type;
  final int? contentId;
  final String? pageUrl;
  final Uri? externalUrl;
  final Uri? htmlUrl;
  final int indent;
  final bool? completed;
  final String? requirementType;
  final double? requirementMinScore;
  final DateTime? dueAt;
  final double? pointsPossible;

  factory ModuleItem.fromJson(Map<String, Object?> json) {
    final completion = json['completion_requirement'];
    final completionMap =
        completion is Map ? completion.cast<String, Object?>() : null;
    final completed = completionMap?['completed'] as bool?;
    final rawReqType = completionMap?['type'] as String?;
    final requirementType =
        rawReqType != null && rawReqType.isNotEmpty ? rawReqType : null;
    final requirementMinScore = parseDouble(completionMap?['min_score']);
    final details = json['content_details'];
    final detailsMap = details is Map ? details.cast<String, Object?>() : null;

    return ModuleItem(
      id: (json['id'] as num).toInt(),
      title: (json['title'] as String?) ?? '',
      type: (json['type'] as String?) ?? '',
      contentId: parseInt(json['content_id']),
      pageUrl: json['page_url'] as String?,
      externalUrl: parseUri(json['external_url']),
      htmlUrl: parseUri(json['html_url']),
      indent: parseInt(json['indent']) ?? 0,
      completed: completed,
      requirementType: requirementType,
      requirementMinScore: requirementMinScore,
      dueAt: parseDate(detailsMap?['due_at']),
      pointsPossible: parseDouble(detailsMap?['points_possible']),
    );
  }
}

class CanvasModule {
  const CanvasModule({
    required this.id,
    required this.name,
    required this.position,
    this.state,
    this.unlockAt,
    this.itemsCount = 0,
    this.items = const [],
    this.prerequisiteModuleIds = const [],
    this.requireSequentialProgress = false,
  });

  final int id;
  final String name;
  final int position;
  final String? state;
  final DateTime? unlockAt;
  final int itemsCount;
  final List<ModuleItem> items;
  final List<int> prerequisiteModuleIds;
  final bool requireSequentialProgress;

  factory CanvasModule.fromJson(Map<String, Object?> json) {
    final rawPrereqs = json['prerequisite_module_ids'];
    final prereqs = <int>[
      if (rawPrereqs is List)
        for (final id in rawPrereqs)
          if (id is num) id.toInt(),
    ];

    return CanvasModule(
      id: (json['id'] as num).toInt(),
      name: (json['name'] as String?) ?? '',
      position: parseInt(json['position']) ?? 0,
      state: json['state'] as String?,
      unlockAt: parseDate(json['unlock_at']),
      itemsCount: parseInt(json['items_count']) ?? 0,
      items: parseObjectList(json['items'], ModuleItem.fromJson),
      prerequisiteModuleIds: prereqs,
      requireSequentialProgress:
          (json['require_sequential_progress'] as bool?) ?? false,
    );
  }
}
