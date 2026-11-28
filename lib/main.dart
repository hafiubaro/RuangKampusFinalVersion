import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:web/web.dart' as web;
import 'auth_service.dart';
import 'firebase_options.dart';
import 'firestore_service.dart';
import 'login_page.dart';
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
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  runApp(const RuangKampusApp());
}

String digits(int n) => n.toString().padLeft(2, '0');
String date(DateTime t) => '${digits(t.day)}/${digits(t.month)}/${t.year}';
String hour(DateTime t) => '${digits(t.hour)}:${digits(t.minute)}';
String schedule(Booking b) => b.start.year == b.end.year &&
        b.start.month == b.end.month &&
        b.start.day == b.end.day
    ? '${date(b.start)} · ${hour(b.start)}–${hour(b.end)}'
    : '${date(b.start)} ${hour(b.start)} – ${date(b.end)} ${hour(b.end)}';

class RuangKampusApp extends StatefulWidget {
  const RuangKampusApp({super.key});

  @override
  State<RuangKampusApp> createState() => _RuangKampusAppState();
}

class _RuangKampusAppState extends State<RuangKampusApp> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  late final Future<void> _seedFuture = _firestoreService.ensureVenuesSeeded();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authService.authStateChanges(),
      builder: (context, authSnap) {
        final firebaseUser = authSnap.data;

        if (authSnap.connectionState == ConnectionState.waiting) {
          return _buildThemedShell(
            seedColor: accent,
            home: const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        if (firebaseUser == null) {
          return _buildThemedShell(
            seedColor: accent,
            home: LoginPage(authService: _authService),
          );
        }

        return FutureBuilder<UserProfile>(
          key: ValueKey(firebaseUser.uid),
          future: _authService.loadProfile(firebaseUser),
          builder: (context, profileSnap) {
            if (profileSnap.connectionState != ConnectionState.done) {
              return _buildThemedShell(
                seedColor: accent,
                home: const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                ),
              );
            }

            if (profileSnap.hasError || !profileSnap.hasData) {
              return _buildThemedShell(
                seedColor: accent,
                home: Scaffold(
                  body: PageBody(
                    children: [
                      const SizedBox(height: 24),
                      Info(
                        text:
                            'Gagal memuat profil akun: ${profileSnap.error ?? 'Data tidak ditemukan.'}',
                        error: true,
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        onPressed: () => _authService.signOut(),
                        icon: const Icon(Icons.logout_rounded),
                        label: const Text('Keluar'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final profile = profileSnap.data!;
            return FutureBuilder<void>(
              future: _seedFuture,
              builder: (context, seedSnap) {
                if (seedSnap.hasError) {
                  return _buildThemedShell(
                    seedColor: profile.role.tint,
                    home: Scaffold(
                      body: PageBody(
                        children: [
                          const SizedBox(height: 24),
                          Info(
                            text:
                                'Gagal menyiapkan data tempat di Firestore: ${seedSnap.error}',
                            error: true,
                          ),
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: () => _authService.signOut(),
                            icon: const Icon(Icons.logout_rounded),
                            label: const Text('Keluar'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return StreamBuilder<List<Venue>>(
                  stream: _firestoreService.watchVenues(),
                  initialData: venues,
                  builder: (context, venuesSnap) {
                    final venueList =
                        (venuesSnap.data == null || venuesSnap.data!.isEmpty)
                            ? venues
                            : venuesSnap.data!;

                    return StreamBuilder<List<Booking>>(
                      stream: _firestoreService.watchBookings(),
                      initialData: const <Booking>[],
                      builder: (context, bookingsSnap) {
                        final bookings = bookingsSnap.data ?? const <Booking>[];
                        final errorMsg = bookingsSnap.hasError
                            ? 'Gagal memuat data peminjaman dari Firestore.'
                            : null;

                        return _buildThemedShell(
                          seedColor: profile.role.tint,
                          home: RuangKampus(
                            profile: profile,
                            onSignOut: () => _authService.signOut(),
                            firestoreService: _firestoreService,
                            venues: venueList,
                            bookings: bookings,
                            warning: errorMsg,
                          ),
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildThemedShell({
    required Color seedColor,
    required Widget home,
  }) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'RuangKampus',
      theme: ThemeData(
        fontFamily: 'RuangSans',
        colorScheme: ColorScheme.fromSeed(seedColor: seedColor, surface: canvas),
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
      home: home,
    );
  }
}

class RuangKampus extends StatefulWidget {
  const RuangKampus({
    super.key,
    required this.profile,
    required this.onSignOut,
    required this.firestoreService,
    required this.venues,
    required this.bookings,
    this.warning,
  });

  final UserProfile profile;
  final Future<void> Function() onSignOut;
  final FirestoreService firestoreService;
  final List<Venue> venues;
  final List<Booking> bookings;
  final String? warning;

  @override
  State<RuangKampus> createState() => _RuangKampusState();
}

class _RuangKampusState extends State<RuangKampus> {
  late final Role role = widget.profile.role;
  int tab = 0;
  final venueSearch = TextEditingController();
  final bookingSearch = TextEditingController();
  VenueType? venueType;
  PermitPeriod? permitPeriod;
  late Status? statusFilter =
      widget.profile.role == Role.manager ? Status.waiting : null;
  bool busy = false;

  List<Venue> get activeVenues => widget.venues;
  BookingBook get book => BookingBook(widget.bookings);

  Venue? _findVenue(String id) {
    for (final v in activeVenues) {
      if (v.id == id) return v;
    }
    return null;
  }

  String venueNameOf(String id) => _findVenue(id)?.name ?? id;

  @override
  void dispose() {
    venueSearch.dispose();
    bookingSearch.dispose();
    super.dispose();
  }

  void refresh(VoidCallback action) => setState(action);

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

      final beforeById = {for (final b in book.items) b.id: b};
      final afterById = {for (final b in candidate.items) b.id: b};
      final toSave = <Booking>[];

      for (final entry in afterById.entries) {
        final prev = beforeById[entry.key];
        final nextItem = entry.value;
        if (prev == null ||
            prev.status != nextItem.status ||
            prev.note != nextItem.note ||
            prev.activity != nextItem.activity ||
            prev.organization != nextItem.organization ||
            prev.start != nextItem.start ||
            prev.end != nextItem.end ||
            prev.history.length != nextItem.history.length ||
            prev.letterBase64 != nextItem.letterBase64) {
          toSave.add(nextItem);
        }
      }

      try {
        for (final item in toSave) {
          await widget.firestoreService.saveBooking(item);
        }
      } on FirebaseException catch (e) {
        throw StateError(e.message ?? 'Gagal menyimpan data ke Firestore.');
      } catch (_) {
        throw StateError('Penyimpanan ke Firestore gagal. Coba lagi.');
      }
    } finally {
      busy = false;
    }
  }

  Future<void> saveVenueItem(Venue venue) async {
    if (busy) throw StateError('Penyimpanan sedang berlangsung.');
    busy = true;
    try {
      await widget.firestoreService.saveVenue(venue);
    } on FirebaseException catch (e) {
      throw StateError(e.message ?? 'Gagal menyimpan data tempat.');
    } catch (_) {
      throw StateError('Penyimpanan tempat ke Firestore gagal.');
    } finally {
      busy = false;
    }
  }

  Future<void> deleteVenueItem(String venueId) async {
    if (busy) throw StateError('Proses sedang berlangsung.');
    final hasBookings = book.items.any((b) => b.venue == venueId);
    if (hasBookings) {
      throw StateError(
        'Tempat tidak dapat dihapus karena masih memiliki riwayat pengajuan.',
      );
    }
    busy = true;
    try {
      await widget.firestoreService.deleteVenue(venueId);
    } on FirebaseException catch (e) {
      throw StateError(e.message ?? 'Gagal menghapus tempat.');
    } catch (_) {
      throw StateError('Penghapusan tempat gagal.');
    } finally {
      busy = false;
    }
  }

  Future<void> openVenueEditor(BuildContext context, Venue? existing) async {
    final result = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => VenueFormPage(
          existing: existing,
          onSave: saveVenueItem,
          onDelete: existing == null ? null : () => deleteVenueItem(existing.id),
        ),
      ),
    );
    if (result != null && context.mounted) {
      notify(context, result);
    }
  }

  void detail(BuildContext context, Venue venue) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (c) => VenueDetail(
          venue: venue,
          venueNameOf: venueNameOf,
          agenda: book.currentAgenda(venue.id, DateTime.now()),
          onSubmit: save,
        ),
      ),
    );
  }

  Future<void> save(Booking item, Booking? old) async {
  await change(
    (next) => next.submit(
      item,
      replaces: old?.id,
      now: DateTime.now(),
      availableVenues: activeVenues,
    ),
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
        builder: (c) => BookingDetail(
          item: item,
          venueName: venueNameOf(item.venue),
          venueOfId: _findVenue,
          role: role,
          onSubmit: save,
          onDecision: (status, note) => change(
            (next) => next.decide(item.id, status, note, now: DateTime.now()),
          ),
        ),
      ),
    );
    if (result != null && context.mounted) {
      notify(context, 'Keputusan disimpan: ${result.label}.');
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Keluar akun?'),
        content: Text('Keluar dari akun ${widget.profile.name} (${role.label})?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await widget.onSignOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasTabs = role == Role.requester || role == Role.manager;
    final isVenue = (role == Role.requester && tab == 0) ||
        (role == Role.manager && tab == 1);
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
          Padding(
            padding: const EdgeInsets.only(right: 4),
            child: Pill(
              label: role.label,
              icon: role.icon,
              tint: role.tint,
            ),
          ),
          IconButton(
            tooltip: 'Keluar akun',
            onPressed: () => _confirmSignOut(context),
            icon: const Icon(Icons.logout_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      bottomNavigationBar: hasTabs
          ? NavigationBar(
              selectedIndex: tab,
              onDestinationSelected: (i) {
                FocusManager.instance.primaryFocus?.unfocus();
                setState(() => tab = i);
              },
              destinations: role == Role.manager
                  ? const [
                      NavigationDestination(
                        icon: Icon(Icons.assignment_outlined),
                        selectedIcon: Icon(Icons.assignment_rounded),
                        label: 'Antrean',
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.place_outlined),
                        selectedIcon: Icon(Icons.place_rounded),
                        label: 'Tempat',
                      ),
                    ]
                  : const [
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
          if (isVenue) ...venueDashboard(context) else ...bookingDashboard(context),
        ],
      ),
    );
  }
}

class VenueFormPage extends StatefulWidget {
  const VenueFormPage({
    super.key,
    this.existing,
    required this.onSave,
    this.onDelete,
  });

  final Venue? existing;
  final Future<void> Function(Venue venue) onSave;
  final Future<void> Function()? onDelete;

  @override
  State<VenueFormPage> createState() => _VenueFormPageState();
}

class _VenueFormPageState extends State<VenueFormPage> {
  final form = GlobalKey<FormState>();
  late final nameCtrl = TextEditingController(text: widget.existing?.name ?? '');
  late final locationCtrl =
      TextEditingController(text: widget.existing?.location ?? '');
  late final capacityCtrl = TextEditingController(
    text: widget.existing?.capacity?.toString() ?? '',
  );
  late final facilitiesCtrl =
      TextEditingController(text: widget.existing?.facilities ?? '');
  late VenueType type = widget.existing?.type ?? VenueType.building;
  late bool verified = widget.existing?.verified ?? true;
  bool loading = false;
  String? error;

  @override
  void dispose() {
    nameCtrl.dispose();
    locationCtrl.dispose();
    capacityCtrl.dispose();
    facilitiesCtrl.dispose();
    super.dispose();
  }

  String _slugId(String raw) {
    final clean = raw
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    final base = clean.isEmpty ? 'tempat' : clean;
    return '$base-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';
  }

  Future<void> _save() async {
    if (loading || !form.currentState!.validate()) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final capText = capacityCtrl.text.trim();
      final parsedCap = capText.isEmpty ? null : int.tryParse(capText);
      if (capText.isNotEmpty && (parsedCap == null || parsedCap <= 0)) {
        setState(() {
          error = 'Kapasitas harus berupa angka lebih dari 0.';
          loading = false;
        });
        return;
      }

      final locText = locationCtrl.text.trim();
      final facText = facilitiesCtrl.text.trim();
      final item = Venue(
        widget.existing?.id ?? _slugId(nameCtrl.text),
        nameCtrl.text.trim(),
        locText.isEmpty ? null : locText,
        parsedCap,
        facText.isEmpty ? null : facText,
        type: type,
        verified: verified,
      );
      await widget.onSave(item);
      if (mounted) {
        Navigator.pop(
          context,
          widget.existing == null
              ? 'Tempat baru ditambahkan.'
              : 'Data tempat diperbarui.',
        );
      }
    } on StateError catch (e) {
      if (mounted) setState(() => error = e.message.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> _delete() async {
    if (loading || widget.onDelete == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Hapus tempat?'),
        content: Text(
          'Hapus "${widget.existing!.name}" dari direktori tempat?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      await widget.onDelete!();
      if (mounted) Navigator.pop(context, 'Tempat dihapus.');
    } on StateError catch (e) {
      if (mounted) setState(() => error = e.message.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit & verifikasi tempat' : 'Tambah tempat'),
      ),
      body: Form(
        key: form,
        child: PageBody(
          children: [
            Header(
              tag: 'PENGELOLA  /  DIREKTORI TEMPAT',
              title: isEdit ? widget.existing!.name : 'Tempat baru',
              subtitle:
                  'Atur kategori, lokasi, kapasitas, fasilitas, dan status verifikasi.',
              icon: venueIcon(type),
              tone: Role.manager.tint,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Nama tempat'),
              maxLength: 80,
              validator: (v) =>
                  v!.trim().isEmpty ? 'Isi nama tempat.' : null,
            ),
            DropdownButtonFormField<VenueType>(
              value: type,
              decoration: const InputDecoration(labelText: 'Kategori tempat'),
              items: [
                for (final t in VenueType.values)
                  DropdownMenuItem(value: t, child: Text(t.label)),
              ],
              onChanged: (val) {
                if (val != null) setState(() => type = val);
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: locationCtrl,
              decoration: const InputDecoration(
                labelText: 'Lokasi / gedung',
                hintText: 'Contoh: Gedung Sains · Lantai 2',
              ),
              maxLength: 100,
            ),
            TextFormField(
              controller: capacityCtrl,
              decoration: const InputDecoration(
                labelText: 'Kapasitas (orang)',
                hintText: 'Kosongkan jika belum diketahui',
              ),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: facilitiesCtrl,
              decoration: const InputDecoration(
                labelText: 'Fasilitas',
                hintText: 'Contoh: Proyektor, AC, pengeras suara',
              ),
              maxLength: 140,
            ),
            const SizedBox(height: 8),
            Panel(
              child: SwitchListTile(
                value: verified,
                onChanged: loading ? null : (val) => setState(() => verified = val),
                title: const Text(
                  'Status terverifikasi',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  verified
                      ? 'Data tempat telah diverifikasi oleh pengelola.'
                      : 'Masih menunggu verifikasi kelengkapan data.',
                ),
              ),
            ),
            if (error != null) ...[
              const SizedBox(height: 8),
              Info(text: error!, error: true),
            ],
            const SizedBox(height: 14),
            FilledButton(
              onPressed: loading ? null : _save,
              child: Text(loading ? 'Menyimpan…' : 'Simpan tempat'),
            ),
            if (isEdit && widget.onDelete != null) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: loading ? null : _delete,
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('Hapus tempat'),
              ),
            ],
          ],
        ),
      ),
    );
  }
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
    required this.venueNameOf,
    required this.agenda,
    required this.onSubmit,
  });
  final Venue venue;
  final String Function(String id) venueNameOf;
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
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          BookingForm(venue: venue, onSubmit: onSubmit),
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
                    leading: Icon(
                      venue.verified
                          ? Icons.verified_outlined
                          : Icons.pending_outlined,
                    ),
                    title: const Text('Status verifikasi'),
                    subtitle: Text(
                      venue.verified ? 'Terverifikasi' : 'Belum terverifikasi',
                    ),
                  ),
                  const Divider(height: 1, indent: 15, endIndent: 15),
                  ListTile(
                    leading: const Icon(Icons.groups_outlined),
                    title: const Text('Kapasitas'),
                    subtitle: Text(
                      venue.capacity == null
                          ? 'Belum diverifikasi'
                          : '${venue.capacity} orang',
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
                    'Belum ada jadwal peminjaman disetujui yang tercatat untuk tempat ini.',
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
  static const int _maxLetterBytes = 700 * 1024;
  final form = GlobalKey<FormState>();
  late final org = TextEditingController(text: widget.old?.organization ?? '');
  late final activity = TextEditingController(text: widget.old?.activity ?? '');
  DateTime get tomorrow {
    final t = DateTime.now().add(const Duration(days: 1));
    return DateTime(t.year, t.month, t.day, 9);
  }

  late DateTime start = widget.old?.start ?? tomorrow;
  late DateTime end = widget.old?.end ?? start.add(const Duration(hours: 2));
  late String? letterName = widget.old?.letterName;
  late String? letterMime = widget.old?.letterMime;
  late String? letterBase64 = widget.old?.letterBase64;
  bool loading = false;
  String? error;

  @override
  void dispose() {
    org.dispose();
    activity.dispose();
    super.dispose();
  }

  String _guessMime(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return 'application/octet-stream';
  }

  Future<void> pickLetter() async {
    setState(() => error = null);
    try {
      final input = web.document.createElement('input') as web.HTMLInputElement
        ..type = 'file'
        ..accept = '.pdf,.jpg,.jpeg,.png,application/pdf,image/*';

      final completer = Completer<web.File?>();
      late final JSFunction onChangeFn;
      onChangeFn = ((web.Event _) {
        input.removeEventListener('change', onChangeFn);
        final files = input.files;
        if (files == null || files.length == 0) {
          completer.complete(null);
        } else {
          completer.complete(files.item(0));
        }
      }).toJS;
      input.addEventListener('change', onChangeFn);
      input.click();

      final file = await completer.future;
      if (file == null || !mounted) return;
      if (file.size > _maxLetterBytes) {
        setState(
          () => error = 'Ukuran file maksimal 700 KB agar dapat disimpan.',
        );
        return;
      }

      final reader = web.FileReader();
      final readCompleter = Completer<ByteBuffer?>();
      late final JSFunction onLoadFn;
      late final JSFunction onErrorFn;
      onLoadFn = ((web.Event _) {
        reader.removeEventListener('load', onLoadFn);
        reader.removeEventListener('error', onErrorFn);
        final res = reader.result;
        if (res.isA<JSArrayBuffer>()) {
          readCompleter.complete((res as JSArrayBuffer).toDart);
        } else {
          readCompleter.complete(null);
        }
      }).toJS;
      onErrorFn = ((web.Event _) {
        reader.removeEventListener('load', onLoadFn);
        reader.removeEventListener('error', onErrorFn);
        readCompleter.complete(null);
      }).toJS;

      reader.addEventListener('load', onLoadFn);
      reader.addEventListener('error', onErrorFn);
      reader.readAsArrayBuffer(file);

      final buffer = await readCompleter.future;
      if (buffer == null || !mounted) {
        setState(() => error = 'Gagal membaca isi file surat.');
        return;
      }

      final bytes = buffer.asUint8List();
      setState(() {
        letterName = file.name;
        letterMime = file.type.isNotEmpty ? file.type : _guessMime(file.name);
        letterBase64 = base64Encode(bytes);
      });
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Tidak dapat memilih file surat.');
      }
    }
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
      builder: (context, child) => MediaQuery(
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
          history: old == null
              ? const ['Pengajuan dikirim']
              : [...old.history, 'Perbaikan dikirim ulang'],
          letterName: letterName,
          letterMime: letterMime,
          letterBase64: letterBase64,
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
                subtitle: 'Isi kegiatan, lampirkan surat resmi, dan pilih jadwal.',
                icon: Icons.edit_calendar_outlined,
              ),
              const SizedBox(height: 18),
              if (widget.old != null) ...[
                Info(text: widget.old!.note),
                const SizedBox(height: 12),
              ],
              const SectionTitle('1 Informasi kegiatan'),
              TextFormField(
                controller: org,
                decoration: const InputDecoration(labelText: 'Organisasi'),
                textInputAction: TextInputAction.next,
                maxLength: 80,
                validator: (v) =>
                    v!.trim().isEmpty ? 'Isi nama organisasi.' : null,
              ),
              TextFormField(
                controller: activity,
                decoration: const InputDecoration(labelText: 'Nama kegiatan'),
                maxLength: 100,
                validator: (v) =>
                    v!.trim().isEmpty ? 'Isi nama kegiatan.' : null,
              ),
              const SectionTitle('2 Surat resmi peminjaman'),
              Panel(
                child: ListTile(
                  leading: const Icon(Icons.attach_file_rounded),
                  title: Text(
                    letterName ?? 'Belum ada surat resmi dilampirkan',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Format PDF, JPG, atau PNG (maksimal 700 KB)',
                  ),
                  trailing: letterName == null
                      ? null
                      : IconButton(
                          tooltip: 'Hapus lampiran',
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() {
                            letterName = null;
                            letterMime = null;
                            letterBase64 = null;
                          }),
                        ),
                ),
              ),
              OutlinedButton.icon(
                onPressed: loading ? null : pickLetter,
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(
                  letterName == null ? 'Pilih file surat resmi' : 'Ganti file surat',
                ),
              ),
              const SectionTitle('3 Jadwal penggunaan'),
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
                text: 'Pengajuan dan lampiran surat akan ditinjau oleh pengelola.',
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
    required this.venueName,
    required this.venueOfId,
    required this.role,
    required this.onSubmit,
    required this.onDecision,
  });
  final Booking item;
  final String venueName;
  final Venue? Function(String id) venueOfId;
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
        () => error = 'Tulis alasan agar pemohon tahu apa yang perlu dilakukan.',
      );
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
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

  Widget _buildLetterPanel(BuildContext context, Booking b) {
    if (!b.hasLetter) {
      return const Panel(
        child: ListTile(
          leading: Icon(Icons.description_outlined),
          title: Text('Tidak ada surat resmi dilampirkan'),
          subtitle: Text('Pemohon belum melampirkan berkas surat.'),
        ),
      );
    }

    final bytes = base64Decode(b.letterBase64!);
    final isImage = (b.letterMime ?? '').startsWith('image/');

    return Panel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined,
                  color: accent,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        b.letterName!,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        '${(bytes.length / 1024).toStringAsFixed(1)} KB · ${b.letterMime ?? 'Lampiran'}',
                        style: const TextStyle(color: dim, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (isImage) ...[
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.memory(
                  bytes,
                  height: 220,
                  width: double.infinity,
                  fit: BoxFit.contain,
                ),
              ),
            ] else ...[
                const SizedBox(height: 10),
                const Info(
                  text:
                    'Buka berkas PDF surat resmi di tab baru browser untuk membaca atau mengunduhnya.',
              ),
                const SizedBox(height: 8),
                FilledButton.icon(
                onPressed: () => _openLetterInBrowser(b),
                icon: const Icon(Icons.open_in_new_rounded),
                label: const Text('Buka surat di tab baru'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.item;
    final foundVenue = widget.venueOfId(b.venue);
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
            icon: widget.role == Role.guard
                ? Icons.verified_user_outlined
                : statusIcon(b.status),
          ),
          const SizedBox(height: 20),
          Panel(
            child: ListTile(
              leading: const Icon(Icons.place_outlined),
              title: const Text('Tempat'),
              subtitle: Text(widget.venueName),
            ),
          ),
          Panel(
            child: ListTile(
              leading: const Icon(Icons.schedule),
              title: const Text('Waktu penggunaan'),
              subtitle: Text(schedule(b)),
            ),
          ),
          if (widget.role != Role.guard) ...[
            const SectionTitle('Surat resmi peminjaman'),
            _buildLetterPanel(context, b),
          ],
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
          if (widget.role == Role.requester &&
              b.status == Status.revision &&
              foundVenue != null)
            FilledButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => BookingForm(
                    venue: foundVenue,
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
              text: 'Periksa kesesuaian kode izin, waktu, dan lokasi ruang.',
            ),
        ],
      ),
    );
  }

  void _openLetterInBrowser(Booking b) {
  if (!b.hasLetter) return;
  final bytes = base64Decode(b.letterBase64!);
  final mime = (b.letterMime == null || b.letterMime!.trim().isEmpty)
      ? 'application/pdf'
      : b.letterMime!.trim();
  final parts = [bytes.toJS].toJS;
  final blob = web.Blob(parts, web.BlobPropertyBag(type: mime));
  final url = web.URL.createObjectURL(blob);
  web.window.open(url, '_blank');
}

}