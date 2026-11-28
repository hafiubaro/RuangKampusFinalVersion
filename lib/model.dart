enum Status {
  waiting('Menunggu'),
  approved('Disetujui'),
  rejected('Ditolak'),
  revision('Perlu perbaikan');

  const Status(this.label);
  final String label;
}

enum VenueType {
  auditorium('Auditorium'),
  hall('Aula'),
  field('Lapangan'),
  building('Gedung'),
  basement('Basement');

  const VenueType(this.label);
  final String label;
}

class Venue {
  const Venue(
    this.id,
    this.name,
    this.location,
    this.capacity,
    this.facilities, {
    this.type = VenueType.building,
    this.verified = true,
  });
  final String id, name;
  final String? location, facilities;
  final int? capacity;
  final VenueType type;
  final bool verified;

  Venue copyWith({
    String? id,
    String? name,
    String? location,
    int? capacity,
    String? facilities,
    VenueType? type,
    bool? verified,
  }) => Venue(
    id ?? this.id,
    name ?? this.name,
    location ?? this.location,
    capacity ?? this.capacity,
    facilities ?? this.facilities,
    type: type ?? this.type,
    verified: verified ?? this.verified,
  );
}

const venues = [
  Venue(
    'sc',
    'Gedung SC',
    'Area Student Center',
    100,
    'Kursi dan pengeras suara',
  ),
  Venue(
    'saintek',
    'Auditorium Utara',
    'Fakultas Saintek · Lantai 4',
    120,
    'Proyektor dan kursi',
    type: VenueType.auditorium,
  ),
  Venue(
    'c',
    'Aula Gedung C',
    'Gedung C · Lantai 3',
    60,
    'Kursi dan meja',
    type: VenueType.hall,
  ),
  Venue(
    'aud-selatan',
    'Auditorium Selatan',
    null,
    null,
    null,
    type: VenueType.auditorium,
  ),
  Venue('aula-d', 'Aula Gedung D', null, null, null, type: VenueType.hall),
  Venue(
    'aula-rektorat',
    'Aula Rektorat',
    null,
    null,
    null,
    type: VenueType.hall,
  ),
  Venue('lapangan', 'Lapangan', null, null, null, type: VenueType.field),
  Venue('basement', 'Basement', null, null, null, type: VenueType.basement),
  Venue('microteaching', 'Gedung Microteaching', null, null, null),
];

class Booking {
  const Booking({
    required this.id,
    required this.venue,
    required this.organization,
    required this.activity,
    required this.start,
    required this.end,
    this.status = Status.waiting,
    this.note = '',
    this.history = const ['Pengajuan dikirim'],
    this.letterName,
    this.letterMime,
    this.letterBase64,
  });

  final String id, venue, organization, activity, note;
  final DateTime start, end;
  final Status status;
  final List<String> history;
  final String? letterName;
  final String? letterMime;
  final String? letterBase64;

  bool get hasLetter =>
      letterName != null &&
      letterName!.trim().isNotEmpty &&
      letterBase64 != null &&
      letterBase64!.isNotEmpty;

  Booking decide(Status next, String reason) => Booking(
    id: id,
    venue: venue,
    organization: organization,
    activity: activity,
    start: start,
    end: end,
    status: next,
    note: reason,
    history: [
      ...history,
      reason.isEmpty ? next.label : '${next.label}: $reason',
    ],
    letterName: letterName,
    letterMime: letterMime,
    letterBase64: letterBase64,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'venue': venue,
    'organization': organization,
    'activity': activity,
    'start': start.toIso8601String(),
    'end': end.toIso8601String(),
    'status': status.name,
    'note': note,
    'history': history,
    'letterName': letterName,
    'letterMime': letterMime,
    'letterBase64': letterBase64,
  };

  factory Booking.fromJson(Map<String, dynamic> j) => Booking(
    id: j['id'] as String,
    venue: j['venue'] as String,
    organization: j['organization'] as String,
    activity: j['activity'] as String,
    start: DateTime.parse(j['start'] as String),
    end: DateTime.parse(j['end'] as String),
    status: Status.values.byName(j['status'] as String),
    note: j['note'] as String,
    history: List<String>.from(j['history'] as List),
    letterName: j['letterName'] as String?,
    letterMime: j['letterMime'] as String?,
    letterBase64: j['letterBase64'] as String?,
  );
}

bool overlaps(DateTime a, DateTime b, DateTime c, DateTime d) =>
    a.isBefore(d) && b.isAfter(c);

enum PermitPeriod {
  today('Hari ini'),
  upcoming('Mendatang'),
  past('Riwayat');

  const PermitPeriod(this.label);
  final String label;

  static PermitPeriod of(Booking b, DateTime now) {
    final startOfDay = DateTime(now.year, now.month, now.day);
    final nextDay = DateTime(now.year, now.month, now.day + 1);
    if (!b.end.isAfter(startOfDay)) return past;
    if (!b.start.isBefore(nextDay)) return upcoming;
    return today;
  }
}

String permitId(Booking b) => 'RK-${b.id}';

class BookingBook {
  BookingBook([Iterable<Booking> initial = const []]) : _items = [...initial];
  final List<Booking> _items;
  List<Booking> get items => List.unmodifiable(_items);

  bool hasConflict(Booking candidate) => _items.any(
    (b) =>
        b.id != candidate.id &&
        b.venue == candidate.venue &&
        b.status == Status.approved &&
        overlaps(candidate.start, candidate.end, b.start, b.end),
  );

  List<Booking> currentAgenda(String venue, DateTime now) =>
      _items
          .where(
            (b) =>
                b.venue == venue &&
                b.status == Status.approved &&
                b.end.isAfter(now),
          )
          .toList()
        ..sort((a, b) => a.start.compareTo(b.start));

  void submit(
  Booking b, {
  String? replaces,
  required DateTime now,
  Iterable<Venue>? availableVenues,
}) {
  if (b.start.isBefore(now)) {
    throw StateError('Waktu mulai tidak boleh sudah berlalu.');
  }
  final validVenues = availableVenues ?? venues;
  if (!validVenues.any((v) => v.id == b.venue)) {
    throw StateError('Tempat tidak tersedia.');
  }
  if (b.organization.trim().isEmpty || b.activity.trim().isEmpty) {
    throw StateError('Organisasi dan kegiatan wajib diisi.');
  }
  if (!b.end.isAfter(b.start)) {
    throw StateError('Waktu selesai harus setelah waktu mulai.');
  }
  if (hasConflict(b)) {
    throw StateError('Jadwal bentrok dengan izin yang sudah disetujui.');
  }
  if (replaces == null) {
    if (_items.any((old) => old.id == b.id)) {
      throw StateError('Nomor pengajuan sudah dipakai.');
    }
    _items.add(b);
  } else {
    final i = _items.indexWhere(
      (old) => old.id == replaces && old.status == Status.revision,
    );
    if (i < 0 || b.id != replaces) {
      throw StateError('Pengajuan tidak dapat diperbaiki.');
    }
    _items[i] = b;
  }
}

  void decide(String id, Status next, String reason, {required DateTime now}) {
    final i = _items.indexWhere(
      (b) => b.id == id && b.status == Status.waiting,
    );
    if (i < 0 || next == Status.waiting)
      throw StateError('Keputusan tidak tersedia.');
    if (next != Status.approved && reason.trim().isEmpty) {
      throw StateError('Isi alasan keputusan terlebih dahulu.');
    }
    if (next == Status.approved && !_items[i].end.isAfter(now)) {
      throw StateError('Agenda sudah berakhir dan tidak dapat disetujui.');
    }
    if (next == Status.approved && hasConflict(_items[i])) {
      throw StateError('Persetujuan gagal: jadwal sudah terisi.');
    }
    _items[i] = _items[i].decide(next, reason.trim());
  }
}
