/// Wiki-link helpers shared by the viewer, the backlink lookup, and tests.
///
/// A wiki link is written `[[Some Title]]` in a note body. To let the
/// markdown renderer turn it into a tappable link we rewrite it into a
/// standard markdown link pointing at the `wikilink://` scheme.
library;

const String wikilinkScheme = 'wikilink://';

final RegExp _wikiLinkPattern = RegExp(r'\[\[([^\]]+)\]\]');

/// Rewrites every `[[Title]]` into `[Title](wikilink://Title)` so
/// markdown_widget renders it as a link. The visible label keeps its original
/// spelling; the target uses the trimmed, percent-encoded title.
String renderWikiLinks(String body) {
  return body.replaceAllMapped(_wikiLinkPattern, (m) {
    final raw = m.group(1)!;
    final target = Uri.encodeComponent(raw.trim());
    return '[$raw]($wikilinkScheme$target)';
  });
}

/// Titles referenced by `[[...]]` links in [body], trimmed, in order,
/// duplicates preserved.
List<String> extractWikiTitles(String body) => _wikiLinkPattern
    .allMatches(body)
    .map((m) => m.group(1)!.trim())
    .where((t) => t.isNotEmpty)
    .toList();

/// Decodes a `wikilink://` target produced by [renderWikiLinks] back into the
/// plain note title. Returns null for foreign schemes.
String? wikiTitleFromUrl(String url) {
  if (!url.startsWith(wikilinkScheme)) return null;
  return Uri.decodeComponent(url.substring(wikilinkScheme.length));
}
