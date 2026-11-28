import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruang_kampus_mvp/auth_service.dart';
import 'package:ruang_kampus_mvp/firestore_service.dart';
import 'package:ruang_kampus_mvp/main.dart';
import 'package:ruang_kampus_mvp/model.dart';

class _MemoryFirestore implements FirestoreService {
  _MemoryFirestore(this.onSave);

  final void Function(Booking) onSave;

  @override
  Future<void> saveBooking(Booking item) async => onSave(item);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('Pemohon mengirim, pengelola menyetujui, satpam membaca izin', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(() async {
      await (FontLoader('RuangSans')
            ..addFont(rootBundle.load('assets/fonts/Roboto-Regular.ttf'))
            ..addFont(rootBundle.load('assets/fonts/Roboto-Medium.ttf'))
            ..addFont(rootBundle.load('assets/fonts/Roboto-Bold.ttf')))
          .load();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    });
    final capture = GlobalKey();
    Future<void> saveFrame(String name) async {
      final dir = Platform.environment['RUANGKAMPUS_CAPTURE'];
      if (dir == null) return;
      await tester.runAsync(() async {
        final boundary =
            capture.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
        final screenshot = await boundary.toImage(pixelRatio: 2);
        final bytes = await screenshot.toByteData(
          format: ui.ImageByteFormat.png,
        );
        screenshot.dispose();
        await Directory(dir).create(recursive: true);
        await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      });
    }

    List<Booking> persisted = [];
    final state = ValueNotifier<(Role, List<Booking>)>((
      Role.requester,
      persisted,
    ));
    addTearDown(state.dispose);
    final firestore = _MemoryFirestore((item) {
      persisted = [
        ...persisted.where((booking) => booking.id != item.id),
        item,
      ];
      state.value = (state.value.$1, persisted);
    });

    Future<void> switchRole(Role role) async {
      state.value = (role, persisted);
      await tester.pumpAndSettle();
    }

    final pageScroll = find
        .descendant(
          of: find.byType(PageBody),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Scrollable &&
                widget.axisDirection == AxisDirection.down,
          ),
        )
        .first;

    Future<Finder> scrollToButton(String label) async {
      final button = find.widgetWithText(FilledButton, label);
      await tester.scrollUntilVisible(button, 180, scrollable: pageScroll);
      await tester.pumpAndSettle();
      expect(button.hitTestable(), findsOneWidget);
      return button;
    }

    await tester.pumpWidget(
      RepaintBoundary(
        key: capture,
        child: ValueListenableBuilder<(Role, List<Booking>)>(
          valueListenable: state,
          builder: (context, value, child) => MaterialApp(
            theme: ThemeData(fontFamily: 'RuangSans', useMaterial3: true),
            home: RuangKampus(
              key: ValueKey(value.$1),
              profile: UserProfile(
                uid: value.$1.name,
                email: '${value.$1.name}@example.test',
                name: value.$1.label,
                role: value.$1,
              ),
              onSignOut: () async {},
              firestoreService: firestore,
              venues: venues,
              bookings: value.$2,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await saveFrame("01_daftar_tempat");
    expect(find.text('9 dari 9'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Auditorium'));
    await tester.pumpAndSettle();
    expect(find.text('2 dari 9'), findsOneWidget);
    expect(find.text('Auditorium Selatan'), findsOneWidget);
    expect(find.text('Gedung SC'), findsNothing);
    await tester.enterText(find.byType(TextField), 'selatan');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('1 dari 9'), findsOneWidget);
    await tester.tap(find.text('Auditorium Selatan'));
    await tester.pumpAndSettle();
    expect(find.text('Belum diverifikasi'), findsNWidgets(2));
    await saveFrame('02_detail_tempat');
    await tester.tap(find.text('Ajukan peminjaman'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Organisasi Contoh',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'Lokakarya Demo');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await tester.tap(await scrollToButton('Kirim pengajuan'));
    await tester.pumpAndSettle();
    expect(persisted.single.status, Status.waiting);
    expect(persisted.single.venue, 'aud-selatan');
    expect(find.text('Pengajuan saya'), findsOneWidget);
    await tester.tap(find.text('Disetujui (0)'));
    await tester.pumpAndSettle();
    expect(find.text('Lokakarya Demo'), findsNothing);
    await tester.tap(find.text('Menunggu (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Lokakarya Demo'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'tidak ditemukan');
    await tester.pumpAndSettle();
    expect(find.text('Lokakarya Demo'), findsNothing);
    await tester.enterText(find.byType(TextField), 'organisasi contoh');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.text('Lokakarya Demo'), findsOneWidget);
    await saveFrame('03_pencarian_dan_filter');
    await switchRole(Role.guard);
    expect(find.text('Belum ada izin disetujui'), findsOneWidget);
    await switchRole(Role.manager);
    expect(find.text('Antrean keputusan'), findsOneWidget);
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Menunggu (1)'))
          .selected,
      isTrue,
    );
    await saveFrame('04_antrean_pengelola');
    await tester.tap(find.text('Lokakarya Demo'));
    await tester.pumpAndSettle();
    await tester.tap(await scrollToButton('Setujui'));
    await tester.pumpAndSettle();
    expect(find.text('Konfirmasi keputusan'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(persisted.single.status, Status.waiting);
    await tester.tap(find.text('Setujui'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan keputusan'));
    await tester.pumpAndSettle();
    expect(persisted.single.status, Status.approved);
    await switchRole(Role.guard);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Hari ini'));
    await tester.pumpAndSettle();
    expect(find.text('Lokakarya Demo'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Mendatang'));
    await tester.pumpAndSettle();
    expect(find.text('Lokakarya Demo'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField),
      permitId(persisted.single).toLowerCase(),
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    await saveFrame('05_daftar_izin_satpam');
    await tester.tap(find.text('Lokakarya Demo'));
    await tester.pumpAndSettle();
    expect(find.text('Detail izin'), findsOneWidget);
    expect(find.text('DISETUJUI'), findsOneWidget);
    expect(find.text('Setujui'), findsNothing);
    expect(find.text(permitId(persisted.single)), findsOneWidget);
    expect(find.byTooltip('Salin kode izin'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await saveFrame('06_detail_izin_satpam');
  });
}
