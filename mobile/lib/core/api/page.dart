class Page<T> {
  const Page({required this.items, this.nextCursor});

  factory Page.fromJson(
    Map<String, dynamic> json,
    T Function(Map<String, dynamic>) item,
  ) => Page(
    items: [
      for (final i in json['items'] as List<dynamic>)
        item(i as Map<String, dynamic>),
    ],
    nextCursor: json['nextCursor'] as String?,
  );

  final List<T> items;
  final String? nextCursor;
}
