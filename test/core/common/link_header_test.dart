import 'package:flutter_test/flutter_test.dart';
import 'package:uomoe/core/common/link_header.dart';

void main() {
  test('returns next url', () {
    const h = '<https://c/api/v1/x?page=1>; rel="current",'
        '<https://c/api/v1/x?page=2&per_page=30>; rel="next",'
        '<https://c/api/v1/x?page=9>; rel="last"';
    expect(
      parseNextLink(h),
      Uri.parse('https://c/api/v1/x?page=2&per_page=30'),
    );
  });

  test('returns null when no next link exists', () {
    expect(parseNextLink('<https://c/x>; rel="last"'), isNull);
  });

  test('returns null when header is missing or empty', () {
    expect(parseNextLink(null), isNull);
    expect(parseNextLink(''), isNull);
  });

  test('supports multiple rel values and spaces', () {
    const h = '<https://c/next>; rel="prefetch next"';
    expect(parseNextLink(h), Uri.parse('https://c/next'));
  });
}
