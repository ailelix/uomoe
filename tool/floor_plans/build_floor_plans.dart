import 'dart:convert';
import 'dart:io';

import 'floor_plan_builder.dart';

// Builds the bundled floor plans in two steps:
//
//   1. raw: MapsIndoors locations of our buildings (every floor), kept in
//      tool/floor_plans/raw/<solution>.json so builds need no network and
//      the source stays reviewable. Refresh it with --fetch.
//   2. assets/floor_plans/<building>.json: projected, aligned and cropped to
//      the rooms that are bookable today (see cropFloors).
//
//   dart run tool/floor_plans/build_floor_plans.dart            # from raw
//   dart run tool/floor_plans/build_floor_plans.dart --fetch    # re-download

/// Metres kept around the bookable rooms when cropping.
const double _cropMargin = 4;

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
    request.headers.set(
      HttpHeaders.userAgentHeader,
      'uomoe floor plan builder',
    );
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

File _rawFile(String solution) => File('tool/floor_plans/raw/$solution.json');

/// Saves the locations of our buildings, one per line so diffs stay readable.
Future<void> _saveRaw(
  String solution,
  List<Map<String, Object?>> locations,
) async {
  final ours = [
    for (final l in locations)
      if (_displayNames.containsKey((l['properties'] as Map?)?['building'])) l,
  ];
  final file = _rawFile(solution)..parent.createSync(recursive: true);
  await file.writeAsString('[\n${ours.map(jsonEncode).join(',\n')}\n]\n');
  stdout.writeln('raw: ${ours.length} locations -> ${file.path}');
}

Future<List<Map<String, Object?>>> _loadRaw(String solution) async {
  final file = _rawFile(solution);
  if (!file.existsSync()) {
    throw StateError('Missing ${file.path}; run with --fetch first.');
  }
  return [
    for (final item in jsonDecode(await file.readAsString()) as List)
      (item as Map).cast<String, Object?>(),
  ];
}

Future<void> main(List<String> args) async {
  final fetch = args.contains('--fetch');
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
  Future<List<Map<String, Object?>>> locationsOf(String solution) async {
    final cached = cache[solution];
    if (cached != null) return cached;
    if (fetch) {
      await _saveRaw(solution, await _downloadLocations(solution));
    }
    return cache[solution] = await _loadRaw(solution);
  }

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
    final locations = <Map<String, Object?>>[
      for (final solution in solutions) ...await locationsOf(solution),
    ];

    final full = buildBuilding(
      building: building,
      displayName: _displayNames[building]!,
      locations: locations,
      mapping: mapping,
      source: 'MapsIndoors ${solutions.join(', ')}',
      onWarning: (message) => stderr.writeln('warning: $message'),
    );
    final result = cropFloors(full, margin: _cropMargin);

    final output = File('${outputDirectory.path}/$building.json');
    await output.writeAsString(jsonEncode(result));
    final floors = result['floors']! as List;
    final bookable = [
      for (final floor in floors)
        for (final room in (floor as Map)['rooms'] as List)
          if ((room as Map)['rb'] != null) room,
    ];
    final fullFloors = {
      for (final f in full['floors']! as List)
        (f as Map)['key']: '${f['width']}×${f['height']}',
    };
    stdout.writeln(
      '$building: ${floors.length} floors, ${bookable.length} bookable rooms '
      '-> ${output.path}',
    );
    for (final f in floors) {
      final floor = f as Map;
      stdout.writeln(
        '  floor ${floor['label']}: ${fullFloors[floor['key']]} m '
        '-> ${floor['width']}×${floor['height']} m, '
        '${(floor['rooms'] as List).length} rooms',
      );
    }
  }
}
