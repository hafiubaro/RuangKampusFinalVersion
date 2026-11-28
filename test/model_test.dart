import 'package:flutter_test/flutter_test.dart';
import 'package:ruang_kampus_mvp/model.dart';

Booking booking(String id, int start, int end, {String venue = 'sc'}) =>
    Booking(
      id: id,
      venue: venue,
      activity: 'Kegiatan $id',
      organization: 'Organisasi demo',
      start: DateTime(2026, 11, 13, start),
      end: DateTime(2026, 11, 13, end),
    );

final now = DateTime(2026, 11, 13, 8);

void main() {
  test('Enam tempat baru dapat dipesan tanpa mengarang detail tempat', () {
    expect(venues.map((place) => place.id).toSet().length, 9);
    const names = [
      'Auditorium Selatan',
      'Aula Gedung D',
      'Aula Rektorat',
      'Lapangan',
      'Basement',
      'Gedung Microteaching',
    ];
    final book = BookingBook();
    for (final name in names) {
      final venue = venues.singleWhere((place) => place.name == name);
      expect(
        [venue.location, venue.capacity, venue.facilities],
        [null, null, null],
      );
      book.submit(booking(venue.id, 9, 11, venue: venue.id), now: now);
      book.decide(venue.id, Status.approved, '', now: now);
    }
    expect(book.items.length, 6);
  });

  test('Periode izin menangani agenda lintas tengah malam dan batas hari', () {
    final item = booking('a', 23, 24);
    expect(
      PermitPeriod.of(item, DateTime(2026, 11, 12)),
      PermitPeriod.upcoming,
    );
    expect(
      PermitPeriod.of(item, DateTime(2026, 11, 13, 23)),
      PermitPeriod.today,
    );
    expect(PermitPeriod.of(item, DateTime(2026, 11, 14)), PermitPeriod.past);
    final overnight = Booking(
      id: 'overnight',
      venue: 'sc',
      organization: 'Demo',
      activity: 'Acara lintas hari',
      start: item.start,
      end: DateTime(2026, 11, 14, 1),
    );
    expect(
      PermitPeriod.of(overnight, DateTime(2026, 11, 14)),
      PermitPeriod.today,
    );
  });

  test(
    'Menunggu tidak memblokir, tetapi persetujuan kedua tidak boleh bertabrakan',
    () {
      final book = BookingBook();
      book.submit(booking('a', 9, 11), now: now);
      book.submit(booking('b', 10, 12), now: now);
      book.decide('a', Status.approved, '', now: now);
      expect(
        () => book.decide('b', Status.approved, '', now: now),
        throwsStateError,
      );
      expect(book.items.map((b) => b.status), [
        Status.approved,
        Status.waiting,
      ]);
      expect(
        () => book.submit(booking('c', 10, 13), now: now),
        throwsStateError,
      );
    },
  );

  test('Waktu berurutan dan tempat berbeda tidak dianggap bentrok', () {
    final book = BookingBook();
    book.submit(booking('a', 9, 11), now: now);
    book.decide('a', Status.approved, '', now: now);
    book.submit(booking('b', 11, 12), now: now);
    book.submit(booking('c', 9, 11, venue: 'c'), now: now);
    book.decide('b', Status.approved, '', now: now);
    book.decide('c', Status.approved, '', now: now);
    expect(book.items.every((b) => b.status == Status.approved), isTrue);
  });

  test('Waktu yang tidak valid ditolak', () {
    final book = BookingBook();
    expect(() => book.submit(booking('a', 11, 11), now: now), throwsStateError);
    expect(() => book.submit(booking('b', 12, 11), now: now), throwsStateError);
    expect(book.items, isEmpty);
  });

  test('Perbaikan wajib beralasan dan tidak menghapus riwayat', () {
    final book = BookingBook()..submit(booking('a', 9, 11), now: now);
    expect(
      () => book.decide('a', Status.revision, ' ', now: now),
      throwsStateError,
    );
    book.decide('a', Status.revision, 'Perbarui waktu.', now: now);
    final old = book.items.single;
    book.submit(
      Booking(
        id: old.id,
        venue: old.venue,
        activity: old.activity,
        organization: old.organization,
        start: old.start,
        end: old.end.add(const Duration(hours: 1)),
        history: [...old.history, 'Perbaikan dikirim ulang'],
      ),
      replaces: old.id,
      now: now,
    );
    expect(book.items.single.status, Status.waiting);
    expect(
      book.items.single.history,
      contains('Perlu perbaikan: Perbarui waktu.'),
    );
  });

  test('Izin yang sudah disetujui tidak dapat ditimpa atau ditolak', () {
    final book = BookingBook()..submit(booking('a', 9, 11), now: now);
    book.decide('a', Status.approved, '', now: now);
    expect(
      () => book.submit(booking('a', 10, 12), replaces: 'a', now: now),
      throwsStateError,
    );
    expect(
      () => book.decide('a', Status.rejected, 'Alasan', now: now),
      throwsStateError,
    );
  });

  test('Pengajuan lampau dan persetujuan agenda yang berakhir ditolak', () {
    final time = DateTime(2026, 11, 13, 12);
    final book = BookingBook()..submit(booking('a', 9, 11), now: now);
    expect(() => book.submit(booking('b', 9, 13), now: time), throwsStateError);
    expect(
      () => book.decide('a', Status.approved, '', now: time),
      throwsStateError,
    );
    expect(book.items.single.status, Status.waiting);
  });

  test(
    'Agenda tempat mengabaikan jadwal lampau dan urut dari yang terdekat',
    () {
      final book = BookingBook();
      for (final item in [
        booking('akhir', 14, 15),
        booking('lampau', 9, 10),
        booking('awal', 11, 12),
        booking('lain', 11, 12, venue: 'c'),
      ]) {
        book.submit(item, now: now);
        book.decide(item.id, Status.approved, '', now: now);
      }
      expect(
        book.currentAgenda('sc', DateTime(2026, 11, 13, 10)).map((b) => b.id),
        ['awal', 'akhir'],
      );
    },
  );

  test('Serialisasi mempertahankan jadwal, status, dan catatan', () {
    final item = booking(
      'a',
      9,
      11,
    ).decide(Status.rejected, 'Dokumen belum lengkap.');
    final copy = Booking.fromJson(item.toJson());
    expect(copy.toJson(), item.toJson());
  });
}
