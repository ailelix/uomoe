import 'dart:convert';
import 'dart:io';

import 'floor_plan_builder.dart';

const _displayNames = {
  'MAIN_LIBRARY': 'Main Library',
  'ENGA': 'Engineering A',
  'ENGB': 'Engineering B',
};

Future<List<Map<String, Object?>>> _downloadLocations(String solution) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(
      Uri.parse(
        'https://api.mapsindoors.com/sync/locations?solutionId=$solution&v=5',
      ),
    );
    request.headers.set(HttpHeaders.userAgentHeader, 'uomoe floor plan builder');
    final response = await request.close();
    if (response.statusCode != 200) {
      throw HttpException(
        'MapsIndoors $solution responded ${response.statusCode}',
      );
    }
    final body = await response.transform(utf8.decoder).join();
    final decoded = jsonDecode(body);
    if (decoded is! List) {
      throw const FormatException('Expected a JSON array of locations');
    }
    return [
      for (final item in decoded)
        if (item is Map) item.cast<String, Object?>(),
    ];
  } finally {
    client.close(force: true);
  }
}

Future<void> main() async {
  final mappingFile = File('tool/floor_plans/mapping.json');
  if (!mappingFile.existsSync()) {
    stderr.writeln('Missing ${mappingFile.path}');
    exitCode = 1;
    return;
  }
  final decoded =
      jsonDecode(await mappingFile.readAsString()) as Map<String, Object?>;
  final mapping = [
    for (final entry in decoded['rooms']! as List)
      if (entry is Map) entry.cast<String, Object?>(),
  ];

  final cache = <String, List<Map<String, Object?>>>{};
  final outputDirectory = Directory('assets/floor_plans')
    ..createSync(recursive: true);

  for (final building in _displayNames.keys) {
    final entries = [
      for (final entry in mapping)
        if (entry['building'] == building) entry,
    ];
    if (entries.isEmpty) {
      stderr.writeln('No mapping entries for $building');
      continue;
    }
    final solutions = {
      for (final entry in entries) entry['solution'] as String,
    };
    final locations = <Map<String, Object?>>[];
    for (final solution in solutions) {
      locations.addAll(
        cache[solution] ??= await _downloadLocations(solution),
      );
    }

    final result = buildBuilding(
      building: building,
      displayName: _displayNames[building]!,
      locations: locations,
      mapping: mapping,
      source:
          'MapsIndoors ${solutions.join(', ')}, 2026-12-03',
      onWarning: (message) => stderr.writeln('warning: $message'),
    );

    final output = File('${outputDirectory.path}/$building.json');
    await output.writeAsString(jsonEncode(result));
    final floors = result['floors']! as List;
    final bookable = [
      for (final floor in floors)
        for (final room in (floor as Map)['rooms'] as List)
          if ((room as Map)['rb'] != null) room,
    ];
    stdout.writeln(
      '$building: ${floors.length} floors, ${bookable.length} bookable rooms '
      '-> ${output.path}',
    );
  }
}
