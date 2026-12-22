// Port of the `*_SOURCES` shape shared by app/src/content. The text was generated from the TypeScript source by
// app/scripts/fixtures/content.export.ts, so it matches word for word.
library;

class ContentSource {
  const ContentSource({required this.label, required this.url});
  final String label;
  final String url;

  Map<String, Object?> toJson() => {'label': label, 'url': url};
}
