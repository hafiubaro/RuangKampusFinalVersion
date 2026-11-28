import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'model.dart';

part 'dashboard.dart';

const ink = Color(0xff122238);
const accent = Color(0xff17604c);
const canvas = Color(0xfff4f6fa);
const dim = Color(0xff536377);

enum Role {
  requester('Pemohon', Icons.person_outline_rounded, Color(0xff17604c)),
  manager('Pengelola', Icons.fact_check_outlined, Color(0xff3558a3)),
  guard('Satpam', Icons.verified_user_outlined, Color(0xff85521b));

  const Role(this.label, this.icon, this.tint);
  final String label;
  final IconData icon;
  final Color tint;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = SharedPreferencesAsync();
  List<Booking> saved = [];
  String? warning;
  try {
    final data = await storage.getString('ruangkampus_bookings_v1');
    if (data != null) {
      saved =
          (jsonDecode(data) as List)
              .map((x) => Booking.fromJson(Map<String, dynamic>.from(x as Map)))
              .toList();
      if (saved.any((b) => !venues.any((v) => v.id == b.venue))) {
        throw const FormatException('Tempat pengajuan tidak dikenal');
      }
    }
  } catch (_) {
    saved = [];
    warning =
        'Data lokal tidak dapat dibaca. Muat ulang sebelum menambah pengajuan.';
  }
  runApp(
    RuangKampus(
      initial: saved,
      warning: warning,
      persist:
          (items) => storage.setString(
            'ruangkampus_bookings_v1',
            jsonEncode(items.map((b) => b.toJson()).toList()),
          ),
    ),
  );
}

String digits(int n) => n.toString().padLeft(2, '0');
String date(DateTime t) => '${digits(t.day)}/${digits(t.month)}/${t.year}';
String hour(DateTime t) => '${digits(t.hour)}:${digits(t.minute)}';
String schedule(Booking b) =>
    b.start.year == b.end.year &&
            b.start.month == b.end.month &&
            b.start.day == b.end.day
        ? '${date(b.start)} · ${hour(b.start)}–${hour(b.end)}'
        : '${date(b.start)} ${hour(b.start)} – ${date(b.end)} ${hour(b.end)}';
Venue venueOf(String id) => venues.firstWhere((v) => v.id == id);

class RuangKampus extends StatefulWidget {
  const RuangKampus({
    super.key,
    required this.initial,
    required this.persist,
    this.warning,
  });
  final List<Booking> initial;
  final Future<void> Function(List<Booking>) persist;
  final String? warning;
  @override
  State<RuangKampus> createState() => _RuangKampusState();
}

class _RuangKampusState extends State<RuangKampus> {
  late BookingBook book = BookingBook(widget.initial);
  Role role = Role.requester;
  int tab = 0;
  final venueSearch = TextEditingController();
  final bookingSearch = TextEditingController();
  VenueType? venueType;
  PermitPeriod? permitPeriod;
  Status? statusFilter;
  bool busy = false;

  @override
  void dispose() {
    venueSearch.dispose();
    bookingSearch.dispose();
    super.dispose();
  }

  void refresh(VoidCallback action) => setState(action);

  void selectRole(Role value) {
    if (value == role) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      role = value;
      tab = 0;
      venueSearch.clear();
      bookingSearch.clear();
      venueType = null;
      statusFilter = value == Role.manager ? Status.waiting : null;
      permitPeriod = null;
    });
  }

  void notify(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> change(void Function(BookingBook) action) async {
    if (busy) throw StateError('Penyimpanan sedang berlangsung.');
    if (widget.warning != null) throw StateError(widget.warning!);
    busy = true;
    try {
      final candidate = BookingBook(book.items);
      action(candidate);
      try {
        await widget.persist(candidate.items);
      } catch (_) {
        throw StateError('Penyimpanan gagal. Coba lagi.');
      }
      if (mounted) setState(() => book = candidate);
    } finally {
      busy = false;
    }
  }

  void detail(BuildContext context, Venue venue) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (c) => VenueDetail(
              venue: venue,
              agenda: book.currentAgenda(venue.id, DateTime.now()),
              onSubmit: save,
            ),
      ),
    );
  }

  Future<void> save(Booking item, Booking? old) async {
    await change(
      (next) => next.submit(item, replaces: old?.id, now: DateTime.now()),
    );
    if (mounted) {
      setState(() {
        tab = 1;
        bookingSearch.clear();
        statusFilter = null;
      });
    }
  }

  Future<void> openBooking(BuildContext context, Booking item) async {
    final result = await Navigator.of(context).push<Status>(
      MaterialPageRoute(
        builder:
            (c) => BookingDetail(
              item: item,
              role: role,
              onSubmit: save,
              onDecision:
                  (status, note) => change(
                    (next) =>
                        next.decide(item.id, status, note, now: DateTime.now()),
                  ),
            ),
      ),
    );
    if (result != null && context.mounted) {
      notify(context, 'Keputusan disimpan: ${result.label}.');
    }
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: 'RuangKampus',
    theme: ThemeData(
      fontFamily: 'RuangSans',
      colorScheme: ColorScheme.fromSeed(seedColor: role.tint, surface: canvas),
      scaffoldBackgroundColor: canvas,
      useMaterial3: true,
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: const BorderSide(color: line),
        ),
      ),
    ),
    home: Builder(
      builder: (context) {
        final isVenue = role == Role.requester && tab == 0;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 18,
            title: const Row(
              children: [
                Glyph(Icons.apartment_rounded, color: ink, size: 34),
                SizedBox(width: 9),
                Flexible(
                  child: Text(
                    'RuangKampus',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
                  ),
                ),
              ],
            ),
            actions: [
              PopupMenuButton<Role>(
                tooltip: 'Ganti peran demo',
                position: PopupMenuPosition.under,
                onSelected: (value) {
                  if (value != role) {
                    ScaffoldMessenger.of(context).clearSnackBars();
                    ScaffoldMessenger.of(context).removeCurrentSnackBar();
                  }
                  selectRole(value);
                },
                itemBuilder:
                    (_) => [
                      for (final r in Role.values)
                        PopupMenuItem(
                          value: r,
                          child: Row(
                            children: [
                              Icon(r.icon, color: r.tint, size: 19),
                              const SizedBox(width: 10),
                              Expanded(child: Text(r.label)),
                              if (r == role)
                                const Icon(Icons.check_rounded, size: 18),
                            ],
                          ),
                        ),
                    ],
                child: Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: Pill(
                    label: role.label,
                    icon: Icons.expand_more,
                    tint: role.tint,
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar:
              role == Role.requester
                  ? NavigationBar(
                    selectedIndex: tab,
                    onDestinationSelected: (i) {
                      FocusManager.instance.primaryFocus?.unfocus();
                      setState(() => tab = i);
                    },
                    destinations: const [
                      NavigationDestination(
                        icon: Icon(Icons.place_outlined),
                        selectedIcon: Icon(Icons.place_rounded),
                        label: 'Tempat',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.assignment_outlined),
                        selectedIcon: Icon(Icons.assignment_rounded),
                        label: 'Pengajuan',
                      ),
                    ],
                  )
                  : null,
          body: PageBody(
            key: ValueKey((role, tab)),
            children: [
              if (widget.warning != null) ...[
                Info(text: widget.warning!, error: true),
                const SizedBox(height: 12),
              ],
              if (isVenue)
                ...venueDashboard(context)
              else
                ...bookingDashboard(context),
            ],
          ),
        );
      },
    ),
  );
}

class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: children,
        ),
      ),
    ),
  );
}

class Header extends StatelessWidget {
  const Header({
    super.key,
    required this.tag,
    required this.title,
    required this.subtitle,
    this.tone = accent,
    this.icon = Icons.apartment_rounded,
  });
  final String tag, title, subtitle;
  final Color tone;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [ink, Color.lerp(ink, tone, .76)!],
      ),
      borderRadius: BorderRadius.circular(22),
    ),
    padding: const EdgeInsets.all(19),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Glyph(icon, color: Colors.white, inverse: true, size: 35),
            const SizedBox(width: 9),
            Expanded(
              child: Text(
                tag,
                style: const TextStyle(
                  color: Color(0xffe1ebf5),
                  fontSize: 10,
                  letterSpacing: 1.15,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 11),
        Text(
          title,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 25,
            height: 1.12,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 7),
        Text(
          subtitle,
          style: const TextStyle(color: Color(0xffe1ebf5), height: 1.35),
        ),
      ],
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    elevation: 0,
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 10),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: line),
    ),
    child: child,
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.label, {super.key});
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10, top: 4),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w800,
        color: ink,
      ),
    ),
  );
}

class Info extends StatelessWidget {
  const Info({super.key, required this.text, this.error = false});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: error ? const Color(0xfffbe4e2) : const Color(0xffe0eee5),
      borderRadius: BorderRadius.circular(12),
    ),
    padding: const EdgeInsets.all(12),
    child: Text(
      text,
      style: TextStyle(color: error ? const Color(0xff852820) : dim),
    ),
  );
}

typedef SaveBooking = Future<void> Function(Booking item, Booking? old);

class VenueDetail extends StatelessWidget {
  const VenueDetail({
    super.key,
    required this.venue,
    required this.agenda,
    required this.onSubmit,
  });
  final Venue venue;
  final List<Booking> agenda;
  final SaveBooking onSubmit;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Detail tempat')),
    bottomNavigationBar: SafeArea(
      minimum: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 604),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              icon: const Icon(Icons.add_rounded),
              label: const Text('Ajukan peminjaman'),
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder:
                          (_) => BookingForm(venue: venue, onSubmit: onSubmit),
                    ),
                  ),
            ),
          ),
        ),
      ),
    ),
    body: PageBody(
      children: [
        Header(
          tag: venue.type.label.toUpperCase(),
          title: venue.name,
          subtitle: venue.location ?? 'Lokasi detail belum diverifikasi',
          icon: venueIcon(venue.type),
        ),
        const SizedBox(height: 12),
        const SectionTitle('Informasi tempat'),
        Panel(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.groups_outlined),
                title: const Text('Kapasitas'),
                subtitle: Text(
                  venue.capacity == null
                      ? 'Belum diverifikasi'
                      : '${venue.capacity} orang · data contoh',
                ),
              ),
              const Divider(height: 1, indent: 15, endIndent: 15),
              ListTile(
                leading: const Icon(Icons.inventory_2_outlined),
                title: const Text('Fasilitas'),
                subtitle: Text(venue.facilities ?? 'Belum diverifikasi'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 3),
        ResultHeading(
          'Agenda aktif dan mendatang',
          count: '${agenda.length} jadwal',
        ),
        if (agenda.isEmpty)
          const EmptyPanel(
            icon: Icons.event_available_outlined,
            title: 'Belum ada agenda tercatat',
            text:
                'Ini hanya berdasarkan data demo lokal. Konfirmasi ketersediaan resmi ke kampus.',
          ),
        for (final b in agenda)
          Panel(
            child: ListTile(
              leading: const Icon(Icons.event_available_outlined),
              title: Text(b.activity),
              subtitle: Text(schedule(b)),
            ),
          ),
      ],
    ),
  );
}

class BookingForm extends StatefulWidget {
  const BookingForm({
    super.key,
    required this.venue,
    required this.onSubmit,
    this.old,
  });
  final Venue venue;
  final SaveBooking onSubmit;
  final Booking? old;
  @override
  State<BookingForm> createState() => _BookingFormState();
}

class _BookingFormState extends State<BookingForm> {
  final form = GlobalKey<FormState>();
  late final org = TextEditingController(text: widget.old?.organization ?? '');
  late final activity = TextEditingController(text: widget.old?.activity ?? '');
  DateTime get tomorrow {
    final t = DateTime.now().add(const Duration(days: 1));
    return DateTime(t.year, t.month, t.day, 9);
  }

  late DateTime start = widget.old?.start ?? tomorrow;
  late DateTime end = widget.old?.end ?? start.add(const Duration(hours: 2));
  bool loading = false;
  String? error;
  @override
  void dispose() {
    org.dispose();
    activity.dispose();
    super.dispose();
  }

  Future<void> chooseDate(bool isStart) async {
    final initial = isStart ? start : end;
    final today = DateUtils.dateOnly(DateTime.now());
    final startDay = DateUtils.dateOnly(start);
    final earliest = !isStart && startDay.isAfter(today) ? startDay : today;
    final last = DateTime(today.year + 10, 12, 31);
    final latest = initial.isAfter(last) ? DateUtils.dateOnly(initial) : last;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(earliest) ? earliest : initial,
      firstDate: earliest,
      lastDate: latest.isBefore(earliest) ? earliest : latest,
      helpText: isStart ? 'Pilih tanggal mulai' : 'Pilih tanggal selesai',
      cancelText: 'Batal',
      confirmText: 'Pilih',
    );
    if (picked == null || !mounted) return;
    final updated = DateTime(
      picked.year,
      picked.month,
      picked.day,
      initial.hour,
      initial.minute,
    );
    updateSchedule(isStart, updated);
  }

  Future<void> chooseTime(bool isStart) async {
    final initial = isStart ? start : end;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
      helpText: isStart ? 'Pilih jam mulai' : 'Pilih jam selesai',
      cancelText: 'Batal',
      confirmText: 'Pilih',
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
            child: child!,
          ),
    );
    if (picked == null || !mounted) return;
    final updated = DateTime(
      initial.year,
      initial.month,
      initial.day,
      picked.hour,
      picked.minute,
    );
    updateSchedule(isStart, updated);
  }

  void updateSchedule(bool isStart, DateTime value) {
    setState(() {
      if (isStart) {
        final previousDuration = end.difference(start);
        start = value;
        if (!end.isAfter(start)) {
          end = start.add(
            previousDuration > Duration.zero
                ? previousDuration
                : const Duration(hours: 2),
          );
        }
      } else {
        end = value;
      }
      error = null;
    });
  }

  Future<void> send() async {
    if (loading || !form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final old = widget.old;
      await widget.onSubmit(
        Booking(
          id: old?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
          venue: widget.venue.id,
          organization: org.text.trim(),
          activity: activity.text.trim(),
          start: start,
          end: end,
          history:
              old == null
                  ? const ['Pengajuan dikirim']
                  : [...old.history, 'Perbaikan dikirim ulang'],
        ),
        old,
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Pengajuan tersimpan. Pantau status di Pengajuan saya.',
              ),
            ),
          );
        Navigator.popUntil(context, (r) => r.isFirst);
      }
    } on StateError catch (e) {
      if (mounted) setState(() => error = e.message.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.old == null ? 'Ajukan peminjaman' : 'Perbaiki pengajuan',
      ),
    ),
    body: Form(
      key: form,
      child: PageBody(
        children: [
          Header(
            tag: 'FORMULIR PEMINJAMAN',
            title: widget.venue.name,
            subtitle: 'Isi kegiatan dan pilih jadwal yang belum berlalu.',
            icon: Icons.edit_calendar_outlined,
          ),
          const SizedBox(height: 18),
          if (widget.old != null) ...[
            Info(text: widget.old!.note),
            const SizedBox(height: 12),
          ],
          const SectionTitle('1  Informasi kegiatan'),
          TextFormField(
            controller: org,
            decoration: const InputDecoration(labelText: 'Organisasi'),
            textInputAction: TextInputAction.next,
            maxLength: 80,
            validator: (v) => v!.trim().isEmpty ? 'Isi nama organisasi.' : null,
          ),
          TextFormField(
            controller: activity,
            decoration: const InputDecoration(labelText: 'Nama kegiatan'),
            maxLength: 100,
            validator: (v) => v!.trim().isEmpty ? 'Isi nama kegiatan.' : null,
          ),
          const SectionTitle('2  Jadwal penggunaan'),
          for (final isStart in [true, false]) ...[
            Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 2),
              child: Text(
                isStart ? 'Mulai' : 'Selesai',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => chooseDate(isStart),
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(date(isStart ? start : end)),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => chooseTime(isStart),
                    icon: const Icon(Icons.schedule),
                    label: Text(hour(isStart ? start : end)),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          const Info(
            text: 'Peminjaman ini hanya tersimpan pada mode demo lokal.',
          ),
          if (error != null) ...[
            const SizedBox(height: 10),
            Info(text: error!, error: true),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: loading ? null : send,
            child: Text(
              loading
                  ? 'Menyimpan…'
                  : widget.old == null
                  ? 'Kirim pengajuan'
                  : 'Kirim ulang',
            ),
          ),
        ],
      ),
    ),
  );
}

class BookingDetail extends StatefulWidget {
  const BookingDetail({
    super.key,
    required this.item,
    required this.role,
    required this.onSubmit,
    required this.onDecision,
  });
  final Booking item;
  final Role role;
  final SaveBooking onSubmit;
  final Future<void> Function(Status, String) onDecision;
  @override
  State<BookingDetail> createState() => _BookingDetailState();
}

class _BookingDetailState extends State<BookingDetail> {
  final note = TextEditingController();
  bool loading = false;
  String? error;
  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> decide(Status next) async {
    if (loading) return;
    if (next != Status.approved && note.text.trim().isEmpty) {
      setState(
        () =>
            error = 'Tulis alasan agar pemohon tahu apa yang perlu dilakukan.',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            icon: Icon(statusIcon(next), color: statusColor(next)),
            title: const Text('Konfirmasi keputusan'),
            content: Text(
              '${widget.item.activity} akan berstatus ${next.label.toLowerCase()}.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog, false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialog, true),
                child: const Text('Simpan keputusan'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted || loading) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await widget.onDecision(next, next == Status.approved ? '' : note.text);
      if (mounted) Navigator.pop(context, next);
    } on StateError catch (e) {
      if (mounted) setState(() => error = e.message.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.item;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.role == Role.guard ? 'Detail izin' : 'Detail pengajuan',
        ),
      ),
      body: PageBody(
        children: [
          Header(
            tag: b.status.label.toUpperCase(),
            title: b.activity,
            subtitle: b.organization,
            tone: widget.role.tint,
            icon:
                widget.role == Role.guard
                    ? Icons.verified_user_outlined
                    : statusIcon(b.status),
          ),
          const SizedBox(height: 20),
          Panel(
            child: ListTile(
              leading: const Icon(Icons.place_outlined),
              title: const Text('Tempat'),
              subtitle: Text(venueOf(b.venue).name),
            ),
          ),
          Panel(
            child: ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('Waktu penggunaan'),
              subtitle: Text(schedule(b)),
            ),
          ),
          if (widget.role == Role.guard) ...[
            const SectionTitle('Identitas izin'),
            Panel(
              child: ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: Text(permitId(b)),
                subtitle: Text(PermitPeriod.of(b, DateTime.now()).label),
                trailing: IconButton(
                  tooltip: 'Salin kode izin',
                  icon: const Icon(Icons.copy_rounded),
                  onPressed: () async {
                    try {
                      await Clipboard.setData(ClipboardData(text: permitId(b)));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Kode izin disalin.')),
                        );
                      }
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Tidak dapat menyalin kode izin.'),
                          ),
                        );
                      }
                    }
                  },
                ),
              ),
            ),
          ] else ...[
            if (b.note.isNotEmpty) ...[
              const SectionTitle('Catatan pengelola'),
              Info(text: b.note),
              const SizedBox(height: 9),
            ],
            const SectionTitle('Riwayat pengajuan'),
            Panel(
              child: Column(
                children: [
                  for (final event in b.history.reversed)
                    ListTile(
                      leading: const Icon(Icons.history_rounded),
                      title: Text(event),
                    ),
                ],
              ),
            ),
          ],
          if (widget.role == Role.requester && b.status == Status.revision)
            FilledButton(
              onPressed:
                  () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder:
                          (_) => BookingForm(
                            venue: venueOf(b.venue),
                            old: b,
                            onSubmit: widget.onSubmit,
                          ),
                    ),
                  ),
              child: const Text('Perbaiki pengajuan'),
            ),
          if (widget.role == Role.manager && b.status == Status.waiting) ...[
            const SizedBox(height: 8),
            const SectionTitle('Keputusan pengelola'),
            TextField(
              controller: note,
              maxLength: 240,
              minLines: 2,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Alasan penolakan atau perbaikan',
                hintText: 'Wajib jika menolak atau meminta perbaikan',
              ),
            ),
            if (error != null) Info(text: error!, error: true),
            FilledButton(
              onPressed: loading ? null : () => decide(Status.approved),
              child: const Text('Setujui'),
            ),
            OutlinedButton(
              onPressed: loading ? null : () => decide(Status.revision),
              child: const Text('Minta perbaikan'),
            ),
            OutlinedButton(
              onPressed: loading ? null : () => decide(Status.rejected),
              child: const Text('Tolak'),
            ),
          ],
          if (widget.role == Role.guard)
            const Info(
              text: 'Izin simulasi · Bukan surat persetujuan resmi kampus.',
            ),
        ],
      ),
    );
  }
}
