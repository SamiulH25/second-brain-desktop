/// Hashtag extraction from note bodies.
///
/// A hashtag is `#` immediately followed by `[A-Za-z0-9_/-]+` and preceded by
/// start-of-text or whitespace, so `#tag` matches while `foo#bar` and
/// `&#35;`-style entities do not.
library;

final RegExp _hashtagPattern = RegExp(r'(^|\s)#([A-Za-z0-9_/-]+)');

/// Hashtag names (without `#`) in order of appearance, duplicates preserved.
/// Case normalization is the caller's job ([replace-note-tags] lowercases).
List<String> extractHashtags(String body) =>
    _hashtagPattern.allMatches(body).map((m) => m.group(2)!).toList();
