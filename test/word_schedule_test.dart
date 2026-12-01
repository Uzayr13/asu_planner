import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:asu_planner/data/calendar_math.dart';
import 'package:asu_planner/data/content.dart';

/// The schedule is the contract the whole word feature rests on. These tests
/// assert its shape rather than trusting a hand-written table of 25 dates.
void main() {
  DateTime d(int y, int m, int day) => DateTime(y, m, day);

  test('has exactly 25 words', () {
    expect(words.length, 25, reason: '1 launch word + 2 per month for 12 months');
  });

  test('the launch word is 1–31 Dec 2026 and is first', () {
    expect(wordIndexAt(d(2026, 12, 1)), 1);
    expect(words.first.from, d(2026, 12, 1));
    expect(words.first.to, d(2026, 12, 31));
    expect(words.first.en, 'Market');
  });

  test('every range starts on a half-month boundary', () {
    // 1st or 16th.
    for (var i = 0; i < words.length; i++) {
      expect([1, 16].contains(words[i].from.day), isTrue,
          reason: 'word ${i + 1} starts ${words[i].from}');
    }
  });

  test('ranges are contiguous — no gaps, no overlaps', () {
    for (var i = 0; i < words.length - 1; i++) {
      final a = words[i];
      final b = words[i + 1];
      expect(b.from.isAfter(a.to), isTrue,
          reason: 'word ${i + 2} starts before word ${i + 1} ends');
      expect(b.from.difference(a.to).inDays, 1,
          reason: 'word ${i + 2} should start the day after word ${i + 1} ends');
    }
  });

  test('no date falls into two words', () {
    for (final w in words) {
      var d0 = w.from;
      while (!d0.isAfter(w.to)) {
        final hits = words.where((x) => x.contains(d0)).length;
        expect(hits, 1, reason: '$d0 is covered by $hits words');
        d0 = d0.add(const Duration(days: 1));
      }
    }
  });

  test('wordAt resolves every boundary correctly', () {
    expect(wordAt(d(2026, 12, 1))?.en, 'Market', reason: 'the launch month opens');
    expect(wordAt(d(2026, 12, 17))?.en, 'Market',
        reason: 'mid-month — Market covers the whole of December');
    expect(wordAt(d(2026, 12, 18))?.en, 'Market');
    expect(wordAt(d(2026, 12, 31))?.en, 'Market');
    expect(wordAt(d(2027, 1, 1))?.en, 'Sugar', reason: 'new year, new word');
    expect(wordAt(d(2027, 1, 15))?.en, 'Sugar');
    expect(wordAt(d(2027, 1, 16))?.en, 'Lemon', reason: 'half-month boundary');
    expect(wordAt(d(2027, 1, 31))?.en, 'Lemon');
    expect(wordAt(d(2027, 12, 31))?.en, 'Arsenal', reason: 'the last word');
    expect(wordAt(d(2028, 1, 1)), isNull, reason: 'after the schedule');
  });

  test('February respects its own length', () {
    expect(wordAt(d(2027, 2, 28))?.en, 'Mattress');
    expect(wordAt(d(2027, 3, 1))?.en, 'Coffee');
  });

  test('wordIndexAt maps 1..25 in schedule order', () {
    for (var i = 0; i < words.length; i++) {
      expect(wordIndexAt(words[i].from), i + 1);
      expect(wordIndexAt(words[i].to), i + 1);
    }
    expect(wordIndexAt(d(2026, 11, 30)), isNull);
    expect(wordIndexAt(d(2028, 1, 1)), isNull);
  });

  test('every word has its content', () {
    for (final w in words) {
      expect(w.en, isNotEmpty);
      expect(w.ar, isNotEmpty);
      expect(w.translit, isNotEmpty);
      expect(w.fr, isNotEmpty);
      expect(w.noteEn, isNotEmpty);
    }
  });

  test('each word carries its Arabic form', () {
    // Pinned rather than derived: the Sofa entry once read وَصَفَة
    // ("description") while its transliteration and note described suffa
    // (صُفّة, "raised platform or bench" — the Turkish sofa). This table is
    // the committee's list; a wrong lemma or a silent edit must fail here.
    const pairs = <String, String>{
      'Market': 'سوق',
      'Sugar': 'سُكَّر',
      'Lemon': 'ليمون',
      'Cotton': 'قُطْن',
      'Mattress': 'مَطْرَح',
      'Coffee': 'قَهْوَة',
      'Sofa': 'صُفّة',
      'Store': 'مَخازِن',
      'Customs': 'دِيوان',
      'Tamarind': 'تَمْر هِنْدِيّ',
      'Gazelle': 'غَزال',
      'Saffron': 'زَعْفَران',
      'Alcohol': 'الكُحُل',
      'Zero': 'صِفْر',
      'Carat': 'قِيراط',
      'Algebra': 'الجَبْر',
      'Alchemy': 'الكِيمياء',
      'Jasmine': 'ياسَمين',
      'Giraffe': 'زَرافة',
      'Orange': 'نارَنْج',
      'Safari': 'سَفَر',
      'Syrup': 'شَراب',
      'Admiral': 'أمير',
      'Ḍād': 'الضّاد',
      'Arsenal': 'دار الصناعة',
    };
    expect(pairs.length, words.length, reason: 'the pin table covers all 25');
    for (final w in words) {
      expect(w.ar, pairs[w.en], reason: 'Arabic form of "${w.en}"');
    }
  });

  test('rangeLabel shows the year only where it differs from 2027', () {
    expect(words.first.rangeLabel, '1–31 Dec 2026',
        reason: 'the launch word is in 2026');
    expect(wordAt(d(2027, 1, 1))?.rangeLabel, '1–15 Jan');
    expect(wordAt(d(2027, 1, 16))?.rangeLabel, '16–31 Jan');
    expect(wordAt(d(2027, 2, 16))?.rangeLabel, '16–28 Feb');
  });

  test('wordsInMonth returns both halves of a 2027 month', () {
    final jan = wordsInMonth(1);
    expect(jan.length, 2);
    expect(jan.first.en, 'Sugar');
    expect(jan.last.en, 'Lemon');
  });

  test('the launch month has only its single word', () {
    final dec26 = wordsInMonth(12, year: 2026);
    expect(dec26.length, 1);
    expect(dec26.single.en, 'Market');
  });

  group('calendar coverage', () {
    test('the launch month is a reachable page', () {
      expect(monthPageIndexOf(DateTime(2026, 12, 18)), 0);
      expect(monthPageDate(0), DateTime(2026, 12, 1));
      expect(monthPageDate(0).month, 12, reason: 'December 2026, not 2027');
      expect(monthPageDate(0).year, 2026);
    });

    test('month page indices map 1:1 to 2027 months', () {
      for (var m = 1; m <= 12; m++) {
        final date = DateTime(planYear, m, 1);
        expect(monthPageIndexOf(date), m);
        expect(monthPageDate(m), date);
      }
    });

    test('December 2026 and December 2027 are different pages', () {
      expect(monthPageIndexOf(DateTime(2026, 12, 1)), 0);
      expect(monthPageIndexOf(DateTime(2027, 12, 1)), 12);
      expect(monthPageDate(0), isNot(equals(monthPageDate(12))));
    });

    test('coverage brackets the launch word exactly', () {
      expect(coverageStart, words.first.from);
      expect(coverageEnd, words.last.to);
      expect(inCoverage(DateTime(2026, 11, 30)), isFalse, reason: 'before the launch month');
      expect(inCoverage(DateTime(2026, 12, 1)), isTrue, reason: 'the launch month opens');
      expect(inCoverage(DateTime(2026, 12, 18)), isTrue, reason: 'the launch day');
      expect(inCoverage(DateTime(2027, 12, 31)), isTrue);
      expect(inCoverage(DateTime(2028, 1, 1)), isFalse);
    });
  });

  group('audio files', () {
    final dir = Directory('assets/audio/words');

    test('every recording is named for a slot that exists', () {
      // Only audio files matter — README.txt and anything else sits alongside.
      const exts = ['mp3', 'm4a', 'wav', 'ogg', 'aac'];
      final pattern = RegExp(r'^(\d{2})\.(mp3|m4a|wav|ogg|aac)$');
      final files = dir
          .listSync()
          .whereType<File>()
          .map((f) => f.uri.pathSegments.last)
          .where((n) => exts.any((e) => n.endsWith('.$e')))
          .toList();
      expect(files, isNotEmpty, reason: 'recordings should be present');

      for (final name in files) {
        final m = pattern.firstMatch(name);
        expect(m, isNotNull,
            reason: '$name does not match NN.mp3 — the slot number is the only '
                'link between a recording and its word');
        final slot = int.parse(m!.group(1)!);
        expect(slot, inInclusiveRange(1, words.length),
            reason: '$name points at slot $slot but the schedule has '
                '${words.length} slots');
      }
    });

    test('every slot has a recording', () {
      // All 25 slots were recorded in November 2026 (v0.2.62). Any playable
      // extension counts — the loader tries mp3 first, then m4a/wav/ogg/aac.
      const exts = ['mp3', 'm4a', 'wav', 'ogg', 'aac'];
      for (var slot = 1; slot <= words.length; slot++) {
        final nn = slot.toString().padLeft(2, '0');
        final found =
            exts.any((e) => File('assets/audio/words/$nn.$e').existsSync());
        expect(found, isTrue,
            reason: 'no recording for slot $nn (${words[slot - 1].en})');
      }
    });
  });
}
