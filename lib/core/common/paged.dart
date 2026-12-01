/// Opaque cursor pointing to the next page of a Canvas paginated response.
class PageCursor {
  const PageCursor(this.url);

  final Uri url;

  @override
  bool operator ==(Object other) => other is PageCursor && other.url == url;

  @override
  int get hashCode => url.hashCode;
}

/// One page of items together with an optional cursor for the next page.
class Paged<T> {
  const Paged({required this.items, this.next});

  final List<T> items;
  final PageCursor? next;
}
