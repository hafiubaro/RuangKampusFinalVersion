part of 'main.dart';

const line = Color(0xffdce4ed);

IconData venueIcon(VenueType type) => switch (type) {
  VenueType.auditorium => Icons.event_seat_outlined,
  VenueType.hall => Icons.groups_outlined,
  VenueType.field => Icons.sports_soccer_outlined,
  VenueType.building => Icons.apartment_rounded,
  VenueType.basement => Icons.layers_outlined,
};

Color statusColor(Status status) => switch (status) {
  Status.waiting => const Color(0xff81501a),
  Status.approved => const Color(0xff17604c),
  Status.rejected => const Color(0xffa13038),
  Status.revision => const Color(0xff3558a3),
};

IconData statusIcon(Status status) => switch (status) {
  Status.waiting => Icons.hourglass_empty_rounded,
  Status.approved => Icons.check_circle_outline,
  Status.rejected => Icons.cancel_outlined,
  Status.revision => Icons.edit_note_rounded,
};

extension _Dashboard on _RuangKampusState {
  List<Widget> venueDashboard(BuildContext context) {
    final isManager = role == Role.manager;
    final sourceVenues = activeVenues;
    final keyword = venueSearch.text.trim().toLowerCase();
    final found = sourceVenues
        .where(
          (v) =>
              (venueType == null || v.type == venueType) &&
              '${v.name} ${v.location ?? ''} ${v.facilities ?? ''} ${v.type.label}'
                  .toLowerCase()
                  .contains(keyword),
        )
        .toList();
    void reset() => refresh(() {
      venueSearch.clear();
      venueType = null;
    });
    return [
      Header(
        tag: role.label.toUpperCase(),
        title: isManager ? 'Kelola ruang kampus' : 'Cari ruang kampus',
        subtitle: isManager
            ? 'Tambah tempat, perbarui kapasitas/fasilitas, dan verifikasi data.'
            : 'Pilih tempat, cek agenda, lalu ajukan peminjaman.',
        icon: isManager ? Icons.tune_rounded : Icons.explore_outlined,
        tone: role.tint,
      ),
      if (isManager) ...[
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => openVenueEditor(context, null),
          icon: const Icon(Icons.add_business_outlined),
          label: const Text('Tambah tempat baru'),
        ),
      ],
      const SizedBox(height: 14),
      SearchBox(
        controller: venueSearch,
        label: 'Cari tempat',
        hint: 'Nama tempat, lokasi, atau fasilitas',
        onChange: () => refresh(() {}),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 7,
        runSpacing: 0,
        children: [
          ChoiceChip(
            label: const Text('Semua'),
            selected: venueType == null,
            onSelected: (_) => refresh(() => venueType = null),
          ),
          for (final type in VenueType.values)
            ChoiceChip(
              label: Text(type.label),
              selected: venueType == type,
              onSelected: (_) => refresh(() => venueType = type),
            ),
        ],
      ),
      ResultHeading(
        'Direktori tempat',
        count: '${found.length} dari ${sourceVenues.length}',
      ),
      if (found.isEmpty)
        EmptyPanel(
          icon: Icons.search_off_rounded,
          title: 'Tempat tidak ditemukan',
          text: 'Coba kata kunci atau kategori lain.',
          action: 'Reset pencarian',
          onAction: reset,
        ),
      for (final v in found)
        Panel(
          child: ListTile(
            minVerticalPadding: 13,
            contentPadding: const EdgeInsets.symmetric(horizontal: 13),
            leading: Glyph(venueIcon(v.type), color: role.tint),
            title: Text(
              v.name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v.location ?? '${v.type.label} · Detail belum diverifikasi',
                ),
                const SizedBox(height: 6),
                Pill(
                  label: v.verified ? 'Terverifikasi' : 'Belum terverifikasi',
                  tint: v.verified
                      ? const Color(0xff17604c)
                      : const Color(0xff81501a),
                  icon: v.verified
                      ? Icons.verified_outlined
                      : Icons.pending_outlined,
                ),
              ],
            ),
            trailing: const Icon(Icons.chevron_right_rounded, color: dim),
            onTap: () => isManager
                ? openVenueEditor(context, v)
                : detail(context, v),
          ),
        ),
    ];
  }

  List<Widget> bookingDashboard(BuildContext context) {
    final isGuard = role == Role.guard;
    final isManager = role == Role.manager;
    final now = DateTime.now();
    final all = book.items;
    final visible =
        (isGuard ? all.where((b) => b.status == Status.approved) : all)
            .toList();
    final periods = <PermitPeriod, int>{
      for (final p in PermitPeriod.values)
        p: visible.where((b) => PermitPeriod.of(b, now) == p).length,
    };
    final statuses = <Status, int>{
      for (final s in Status.values)
        s: visible.where((b) => b.status == s).length,
    };
    final keyword = bookingSearch.text.trim().toLowerCase();
    final filtered = visible
        .where(
          (b) =>
              (statusFilter == null || b.status == statusFilter) &&
              (permitPeriod == null ||
                  PermitPeriod.of(b, now) == permitPeriod) &&
              '${b.activity} ${b.organization} ${venueNameOf(b.venue)} ${isGuard ? permitId(b) : ''}'
                  .toLowerCase()
                  .contains(keyword),
        )
        .toList();
    if (isGuard) {
      filtered.sort((a, b) {
        final aPast = PermitPeriod.of(a, now) == PermitPeriod.past;
        final bPast = PermitPeriod.of(b, now) == PermitPeriod.past;
        if (aPast != bPast) return aPast ? 1 : -1;
        return aPast ? b.start.compareTo(a.start) : a.start.compareTo(b.start);
      });
    } else if (isManager) {
      filtered.sort((a, b) {
        final aWaiting = a.status == Status.waiting;
        final bWaiting = b.status == Status.waiting;
        if (aWaiting != bWaiting) return aWaiting ? -1 : 1;
        return aWaiting
            ? a.start.compareTo(b.start)
            : b.start.compareTo(a.start);
      });
    } else {
      filtered.setAll(0, filtered.reversed.toList());
    }
    final title = switch (role) {
      Role.requester => 'Pengajuan saya',
      Role.manager => 'Antrean keputusan',
      Role.guard => 'Pemeriksaan izin',
    };
    final subtitle = switch (role) {
      Role.requester => 'Pantau status dan lihat catatan dari pengelola.',
      Role.manager => 'Pengajuan menunggu diurutkan dari jadwal terdekat.',
      Role.guard =>
        'Cari izin yang sudah disetujui sebelum memeriksa penggunaan ruang.',
    };
    final searchLabel = isGuard ? 'Cari izin' : 'Cari pengajuan';
    void reset() => refresh(() {
      bookingSearch.clear();
      statusFilter = null;
      permitPeriod = null;
    });
    return [
      Header(
        tag: role.label.toUpperCase(),
        title: title,
        subtitle: subtitle,
        icon: role.icon,
        tone: role.tint,
      ),
      const SizedBox(height: 12),
      if (isGuard)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Metric(
                label: 'Hari ini',
                count: periods[PermitPeriod.today]!,
                icon: Icons.today_outlined,
                tint: role.tint,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Metric(
                label: 'Mendatang',
                count: periods[PermitPeriod.upcoming]!,
                icon: Icons.upcoming_outlined,
                tint: role.tint,
              ),
            ),
          ],
        )
      else
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Metric(
                label: 'Menunggu',
                count: statuses[Status.waiting]!,
                icon: statusIcon(Status.waiting),
                tint: statusColor(Status.waiting),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Metric(
                label: isManager ? 'Disetujui' : 'Perlu perbaikan',
                count: statuses[isManager ? Status.approved : Status.revision]!,
                icon: statusIcon(isManager ? Status.approved : Status.revision),
                tint: statusColor(
                  isManager ? Status.approved : Status.revision,
                ),
              ),
            ),
          ],
        ),
      const SizedBox(height: 14),
      SearchBox(
        controller: bookingSearch,
        label: searchLabel,
        hint: isGuard
            ? 'Kode izin, kegiatan, atau tempat'
            : 'Kegiatan, organisasi, atau tempat',
        onChange: () => refresh(() {}),
      ),
      const SizedBox(height: 8),
      Wrap(
        spacing: 7,
        runSpacing: 0,
        children: [
          if (isGuard)
            for (final period in <PermitPeriod?>[null, ...PermitPeriod.values])
              ChoiceChip(
                label: Text(period?.label ?? 'Semua'),
                selected: permitPeriod == period,
                onSelected: (_) => refresh(() => permitPeriod = period),
              )
          else
            for (final status in <Status?>[null, ...Status.values])
              ChoiceChip(
                label: Text(
                  '${status?.label ?? 'Semua'} (${statuses[status] ?? visible.length})',
                ),
                selected: statusFilter == status,
                onSelected: (_) => refresh(() => statusFilter = status),
              ),
        ],
      ),
      ResultHeading(
        isGuard ? 'Daftar izin' : 'Daftar pengajuan',
        count: '${filtered.length} hasil',
      ),
      if (filtered.isEmpty)
        EmptyPanel(
          icon: isGuard ? Icons.verified_user_outlined : Icons.inbox_outlined,
          title: visible.isEmpty
              ? (isGuard ? 'Belum ada izin disetujui' : 'Belum ada pengajuan')
              : 'Tidak ada hasil',
          text: visible.isEmpty
              ? (role == Role.requester
                    ? 'Mulai dari direktori tempat.'
                    : isGuard
                    ? 'Izin tampil setelah pengelola menyetujui pengajuan.'
                    : 'Pengajuan pemohon akan tampil di sini.')
              : 'Ubah kata kunci atau filter untuk melihat data lain.',
          action: visible.isNotEmpty
              ? 'Reset filter'
              : (role == Role.requester ? 'Lihat tempat' : null),
          onAction: visible.isNotEmpty ? reset : () => refresh(() => tab = 0),
        ),
      for (final b in filtered)
        BookingCard(
          item: b,
          venueName: venueNameOf(b.venue),
          guard: isGuard,
          now: now,
          onTap: () => openBooking(context, b),
        ),
    ];
  }
}

class Glyph extends StatelessWidget {
  const Glyph(
    this.icon, {
    super.key,
    required this.color,
    this.inverse = false,
    this.size = 39,
  });
  final IconData icon;
  final Color color;
  final bool inverse;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color.withValues(alpha: inverse ? .16 : .10),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, color: color, size: size * .52),
  );
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.tint, this.icon});
  final String label;
  final Color tint;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
    decoration: BoxDecoration(
      color: tint.withValues(alpha: .105),
      borderRadius: BorderRadius.circular(50),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: tint),
          const SizedBox(width: 5),
        ],
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: tint,
            ),
          ),
        ),
      ],
    ),
  );
}

class SearchBox extends StatelessWidget {
  const SearchBox({
    super.key,
    required this.controller,
    required this.label,
    required this.hint,
    required this.onChange,
  });
  final TextEditingController controller;
  final String label, hint;
  final VoidCallback onChange;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    textInputAction: TextInputAction.search,
    onChanged: (_) => onChange(),
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: const Icon(Icons.search_rounded),
      suffixIcon: controller.text.isEmpty
          ? null
          : IconButton(
              tooltip: 'Hapus pencarian',
              onPressed: () {
                controller.clear();
                onChange();
              },
              icon: const Icon(Icons.close_rounded),
            ),
    ),
  );
}

class Metric extends StatelessWidget {
  const Metric({
    super.key,
    required this.label,
    required this.count,
    required this.icon,
    required this.tint,
  });
  final String label;
  final int count;
  final IconData icon;
  final Color tint;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      border: Border.all(color: line),
      borderRadius: BorderRadius.circular(15),
    ),
    padding: const EdgeInsets.all(11),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: tint),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                '$count',
                style: const TextStyle(
                  color: ink,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(label, style: const TextStyle(color: dim, fontSize: 12)),
      ],
    ),
  );
}

class ResultHeading extends StatelessWidget {
  const ResultHeading(this.title, {super.key, required this.count});
  final String title, count;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: ink,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          count,
          style: const TextStyle(
            color: dim,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ],
    ),
  );
}

class EmptyPanel extends StatelessWidget {
  const EmptyPanel({
    super.key,
    required this.icon,
    required this.title,
    required this.text,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String title, text;
  final String? action;
  final VoidCallback? onAction;
  @override
  Widget build(BuildContext context) => Panel(
    child: Padding(
      padding: const EdgeInsets.all(19),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Glyph(icon, color: dim),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(text, style: const TextStyle(color: dim)),
                if (action != null)
                  TextButton(onPressed: onAction, child: Text(action!)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class BookingCard extends StatelessWidget {
  const BookingCard({
    super.key,
    required this.item,
    required this.venueName,
    required this.guard,
    required this.now,
    required this.onTap,
  });
  final Booking item;
  final String venueName;
  final bool guard;
  final DateTime now;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final b = item;
    final tint = statusColor(b.status);
    return Panel(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Glyph(
                guard ? Icons.verified_user_outlined : statusIcon(b.status),
                color: tint,
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      b.activity,
                      style: const TextStyle(
                        color: ink,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$b.organization · $venueName',
                      style: const TextStyle(color: dim),
                    ),
                    Text(
                      schedule(b),
                      style: const TextStyle(color: dim, fontSize: 12),
                    ),
                    const SizedBox(height: 7),
                    Pill(
                      label: guard
                          ? PermitPeriod.of(b, now).label
                          : b.status.label,
                      tint: tint,
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: dim),
            ],
          ),
        ),
      ),
    );
  }
}