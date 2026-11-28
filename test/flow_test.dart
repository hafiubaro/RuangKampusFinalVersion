import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruang_kampus_mvp/main.dart';
import 'package:ruang_kampus_mvp/model.dart';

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
      await (FontLoader('MaterialIcons')
        ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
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
    await tester.pumpWidget(
      RepaintBoundary(
        key: capture,
        child: RuangKampus(
          initial: const [],
          persist: (items) async {
            persisted = items;
          },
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
    await tester.ensureVisible(find.text('Kirim pengajuan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kirim pengajuan'));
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
    await tester.tap(find.byTooltip('Ganti peran demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Satpam'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada izin disetujui'), findsOneWidget);
    await tester.tap(find.byTooltip('Ganti peran demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengelola'));
    await tester.pumpAndSettle();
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
    await tester.ensureVisible(find.text('Setujui'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Setujui'));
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
    await tester.tap(find.byTooltip('Ganti peran demo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Satpam'));
    await tester.pumpAndSettle();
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
