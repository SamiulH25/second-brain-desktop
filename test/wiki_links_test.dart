import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_productivity_app/features/notes/wiki_links.dart';

void main() {
  group('renderWikiLinks', () {
    test('rewrites a wiki link into a wikilink:// markdown target', () {
      final out = renderWikiLinks('see [[Meal prep]] today');
      expect(out, contains('wikilink://'));
      expect(out, 'see [Meal prep](wikilink://Meal%20prep) today');
    });

    test('encodes spaces in the target but not in the label', () {
      final out = renderWikiLinks('[[Some Title]]');
      expect(out, '[Some Title](wikilink://Some%20Title)');
    });

    test('leaves ordinary text and unmatched brackets alone', () {
      const body = 'array[0] and [not a link] stay';
      expect(renderWikiLinks(body), body);
    });

    test('roundtrips through wikiTitleFromUrl', () {
      const title = 'Groceries & "stuff"';
      final url = RegExp(r'\(([^)]+)\)')
          .firstMatch(renderWikiLinks('[[$title]]'))!
          .group(1)!;
      expect(wikiTitleFromUrl(url), title.trim());
    });
  });

  group('extractWikiTitles', () {
    test('returns titles for multiple links in order', () {
      expect(extractWikiTitles('go [[B]] after [[A]]'), ['B', 'A']);
    });

    test('ignores unmatched brackets and empty links', () {
      expect(extractWikiTitles('plain [text] and [[]] plus [[Real]]'), [
        'Real',
      ]);
    });

    test('trims whitespace inside brackets', () {
      expect(extractWikiTitles('[[  Spaced  ]]'), ['Spaced']);
    });
  });
}
