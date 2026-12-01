const Set<String> _blockedStyleProperties = {
  'color',
  'background',
  'background-color',
  'font-family',
  'font-size',
};

/// Drops inline CSS properties that fight the app theme and dark mode
/// (`color`, `background`, `background-color`, `font-family`, `font-size`,
/// matched case-insensitively) while preserving semantic formatting such as
/// `font-weight`, `font-style`, and `text-decoration` (spec §6.10).
Map<String, String> filteredInlineStyles(Map<String, String> styles) {
  final result = <String, String>{};
  for (final entry in styles.entries) {
    final normalizedKey = entry.key.trim().toLowerCase();
    if (!_blockedStyleProperties.contains(normalizedKey)) {
      result[entry.key] = entry.value;
    }
  }
  return result;
}

/// Parses a raw HTML `style="..."` attribute value into property/value pairs.
Map<String, String> parseInlineStyleAttribute(String styleAttribute) {
  final result = <String, String>{};
  for (final declaration in styleAttribute.split(';')) {
    final colonIndex = declaration.indexOf(':');
    if (colonIndex <= 0) continue;
    final key = declaration.substring(0, colonIndex).trim();
    final value = declaration.substring(colonIndex + 1).trim();
    if (key.isEmpty || value.isEmpty) continue;
    result[key] = value;
  }
  return result;
}
