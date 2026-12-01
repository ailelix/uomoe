final _linkEntryPattern = RegExp(r'<([^>]+)>\s*([^,]*)');
final _relPattern = RegExp(r'rel="([^"]+)"');

/// Extracts the `rel="next"` URI from a Canvas `Link` response header.
Uri? parseNextLink(String? linkHeader) {
  if (linkHeader == null || linkHeader.isEmpty) return null;
  for (final match in _linkEntryPattern.allMatches(linkHeader)) {
    final urlText = match.group(1);
    final params = match.group(2) ?? '';
    final relMatch = _relPattern.firstMatch(params);
    if (relMatch == null || urlText == null) continue;
    final rels = relMatch.group(1)!.split(RegExp(r'\s+'));
    if (rels.contains('next')) {
      return Uri.tryParse(urlText);
    }
  }
  return null;
}
