import 'package:flutter_test/flutter_test.dart';
import 'package:omnigarden/features/gardens/journal_media.dart';
import 'package:omnigarden/features/gardens/models/garden.dart';
import 'package:omnigarden/shared/utils/local_garden_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('stored journal photo URLs still resolve to the owner folder path', () {
    expect(
      journalPhotoObjectPath(
        'https://example.supabase.co/storage/v1/object/public/journal-photos/user-1/garden-1/photo.jpg',
      ),
      'user-1/garden-1/photo.jpg',
    );
    expect(
      journalPhotoObjectPath(
        'https://example.supabase.co/storage/v1/object/sign/journal-photos/user-1/garden-1/photo.jpg?token=abc',
      ),
      'user-1/garden-1/photo.jpg',
    );
    expect(journalPhotoObjectPath('user-1/garden-1/photo.jpg'), 'user-1/garden-1/photo.jpg');
    expect(journalPhotoObjectPath('/data/user/0/photo.jpg'), isNull);
  });

  test('one photo stays a plain URL and several photos round-trip as JSON', () {
    expect(encodeJournalPhotos(['/tmp/a.jpg']), '/tmp/a.jpg');
    final encoded = encodeJournalPhotos(['/tmp/a.jpg', '/tmp/b.jpg']);
    expect(journalPhotoUrls(encoded), ['/tmp/a.jpg', '/tmp/b.jpg']);
    expect(journalPhotoUrls('/tmp/old.jpg'), ['/tmp/old.jpg']);
    expect(journalPhotoUrls(null), isEmpty);
  });

  test('timeline photo cache stays near the displayed size', () {
    expect(journalImageCacheWidth(width: 80, height: 80), 160);
    expect(journalImageCacheWidth(), 1080);
    expect(journalPhotoUrls(encodeJournalPhotos(['a.jpg', 'b.jpg', 'c.jpg'])), hasLength(3));
  });

  test('journal timeline keeps one plant in date order', () {
    final entries = [
      JournalEntry(
        id: '2',
        gardenId: 'g1',
        plantId: 'local-tomato',
        entryDate: DateTime(2026, 6, 2),
        note: 'Fruit set',
      ),
      JournalEntry(
        id: '1',
        gardenId: 'g1',
        plantId: 'local-tomato',
        entryDate: DateTime(2026, 5, 1),
        note: 'Transplanted',
      ),
      JournalEntry(
        id: '3',
        gardenId: 'g1',
        plantId: 'local-basil',
        entryDate: DateTime(2026, 5, 3),
        note: 'Basil up',
      ),
    ];

    final timeline = journalTimelineForPlant(entries, 'local-tomato');
    expect(timeline.map((e) => e.note), ['Transplanted', 'Fruit set']);
  });

  test('reusable photos come from earlier journal entries', () async {
    final store = LocalGardenStore();
    final garden = await store.createGarden(name: 'Journal bed', emoji: '📓');
    await store.addJournalEntry(
      gardenId: garden.id,
      plantId: 'local-tomato',
      entryDate: DateTime(2026, 5, 1),
      photoUrl: encodeJournalPhotos(['/photos/one.jpg', '/photos/two.jpg']),
    );
    await store.addJournalEntry(
      gardenId: garden.id,
      entryDate: DateTime(2026, 5, 2),
      photoUrl: '/photos/one.jpg',
    );

    final photos = reusableJournalPhotos(await store.journalEntries(garden.id));
    expect(photos, ['/photos/one.jpg', '/photos/two.jpg']);
  });
}
