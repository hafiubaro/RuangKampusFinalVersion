import 'package:cloud_firestore/cloud_firestore.dart';
import 'model.dart';

class FirestoreService {
  FirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference get _venuesCol => _firestore.collection('venues');

  CollectionReference get _bookingsCol => _firestore.collection('bookings');

  Future<void> ensureVenuesSeeded() async {
    final snap = await _venuesCol.limit(1).get();
    if (snap.docs.isNotEmpty) return;

    final batch = _firestore.batch();
    for (final v in venues) {
      batch.set(_venuesCol.doc(v.id), {
        'id': v.id,
        'name': v.name,
        'location': v.location,
        'capacity': v.capacity,
        'facilities': v.facilities,
        'type': v.type.name,
        'verified': v.verified,
      });
    }
    await batch.commit();
  }

  Stream<List<Venue>> watchVenues() {
    return _venuesCol.snapshots().map((snap) {
      if (snap.docs.isEmpty) return venues;
      final list = <Venue>[];
      for (final doc in snap.docs) {
        final raw = doc.data();
        final d = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
        final typeName = d['type'] as String?;
        var parsedType = VenueType.building;
        for (final t in VenueType.values) {
          if (t.name == typeName) {
            parsedType = t;
            break;
          }
        }
        list.add(
          Venue(
            (d['id'] as String?) ?? doc.id,
            (d['name'] as String?) ?? 'Tempat Tanpa Nama',
            d['location'] as String?,
            (d['capacity'] as num?)?.toInt(),
            d['facilities'] as String?,
            type: parsedType,
            verified: (d['verified'] as bool?) ?? true,
          ),
        );
      }
      return list;
    });
  }

  Future<void> saveVenue(Venue v) async {
    await _venuesCol.doc(v.id).set({
      'id': v.id,
      'name': v.name,
      'location': v.location,
      'capacity': v.capacity,
      'facilities': v.facilities,
      'type': v.type.name,
      'verified': v.verified,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteVenue(String venueId) async {
    await _venuesCol.doc(venueId).delete();
  }

  Stream<List<Booking>> watchBookings() {
    return _bookingsCol.snapshots().map((snap) {
      final list = <Booking>[];
      for (final doc in snap.docs) {
        try {
          final raw = doc.data();
          final d = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
          final rawStart = d['start'];
          final rawEnd = d['end'];
          final start = rawStart is Timestamp
              ? rawStart.toDate()
              : DateTime.parse(rawStart.toString());
          final end = rawEnd is Timestamp
              ? rawEnd.toDate()
              : DateTime.parse(rawEnd.toString());
          final statusRaw = (d['status'] as String?) ?? Status.waiting.name;
          var status = Status.waiting;
          for (final s in Status.values) {
            if (s.name == statusRaw) {
              status = s;
              break;
            }
          }
          final historyList = d['history'] is List
              ? (d['history'] as List).map((e) => e.toString()).toList()
              : const <String>['Pengajuan dikirim'];

          list.add(
            Booking(
              id: (d['id'] as String?) ?? doc.id,
              venue: (d['venue'] as String?) ?? '',
              organization: (d['organization'] as String?) ?? '',
              activity: (d['activity'] as String?) ?? '',
              start: start,
              end: end,
              status: status,
              note: (d['note'] as String?) ?? '',
              history: historyList,
              letterName: d['letterName'] as String?,
              letterMime: d['letterMime'] as String?,
              letterBase64: d['letterBase64'] as String?,
            ),
          );
        } catch (_) {
          // Lewati dokumen rusak agar stream tetap berjalan
        }
      }
      return list;
    });
  }

  Future<void> saveBooking(Booking item) async {
    await _bookingsCol.doc(item.id).set({
      'id': item.id,
      'venue': item.venue,
      'organization': item.organization,
      'activity': item.activity,
      'start': Timestamp.fromDate(item.start),
      'end': Timestamp.fromDate(item.end),
      'status': item.status.name,
      'note': item.note,
      'history': item.history,
      'letterName': item.letterName,
      'letterMime': item.letterMime,
      'letterBase64': item.letterBase64,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}