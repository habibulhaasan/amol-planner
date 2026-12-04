import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../domain/constants.dart';
import '../../domain/models.dart';

class PdfExportService {
  static void _drawText(
    Canvas canvas,
    String text,
    Rect rect, {
    double fontSize = 12,
    Color color = const Color(0xFF111111),
    FontWeight weight = FontWeight.normal,
    TextAlign align = TextAlign.left,
    int maxLines = 1,
  }) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: 'TiroBangla',
          fontSize: fontSize,
          color: color,
          fontWeight: weight,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: maxLines,
      ellipsis: '…',
    )..layout(maxWidth: rect.width);

    final dx = switch (align) {
      TextAlign.center => rect.left + (rect.width - tp.width) / 2,
      TextAlign.right => rect.right - tp.width,
      _ => rect.left,
    };
    final dy = rect.top + (rect.height - tp.height) / 2;
    tp.paint(canvas, Offset(dx, dy));
  }

  static Future<void> _exportCanvasAsPdf({
    required double width,
    required double height,
    required PdfPageFormat format,
    required String filename,
    required void Function(Canvas canvas, Size size) paint,
  }) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = Colors.white,
    );
    paint(canvas, Size(width, height));

    final picture = recorder.endRecording();
    final img = await picture.toImage(width.round(), height.round());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) throw StateError('Failed to render PDF image');

    final pngBytes = byteData.buffer.asUint8List();
    final doc = pw.Document();
    final pwImg = pw.MemoryImage(pngBytes);
    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: pw.EdgeInsets.zero,
        build: (_) => pw.Center(
          child: pw.Image(pwImg, fit: pw.BoxFit.contain),
        ),
      ),
    );

    final pdfBytes = await doc.save();
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(pdfBytes, flush: true);
    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'application/pdf')],
      subject: filename,
    );
  }

  static Future<void> shareHabitPdf({
    required int y,
    required int m0,
    required PlannerConfig cfg,
    required MonthState mState,
    required List<CategoryGroup> cats,
  }) async {
    const w = 1240.0;
    const h = 1754.0;
    final ac = parseHexColor(cfg.theme);
    final nDays = daysInMonth(y, m0);
    final w0 = firstDayWeekday(y, m0);

    await _exportCanvasAsPdf(
      width: w,
      height: h,
      format: PdfPageFormat.a4,
      filename: 'amol-tracker-$y-${m0 + 1}.pdf',
      paint: (canvas, size) {
        const pad = 42.0;
        var yPos = pad;
        final contentW = size.width - pad * 2;

        // Header
        _drawText(
          canvas,
          cfg.title,
          Rect.fromLTWH(pad, yPos, contentW * 0.7, 34),
          fontSize: 22,
          color: ac,
          weight: FontWeight.bold,
        );
        _drawText(
          canvas,
          '${mb[m0]} ${toBnDigits(y)}',
          Rect.fromLTWH(pad + contentW * 0.7, yPos, contentW * 0.3, 34),
          fontSize: 18,
          weight: FontWeight.bold,
          align: TextAlign.right,
        );
        yPos += 38;
        canvas.drawLine(
          Offset(pad, yPos),
          Offset(size.width - pad, yPos),
          Paint()
            ..color = ac
            ..strokeWidth = 2.5,
        );
        yPos += 10;

        if (mState.nt.trim().isNotEmpty) {
          _drawText(
            canvas,
            'মাসিক লক্ষ্য: ${mState.nt}',
            Rect.fromLTWH(pad, yPos, contentW, 22),
            fontSize: 12,
            color: const Color(0xFF333333),
          );
          yPos += 26;
        }

        // Count total rows to fit A4 cleanly
        final rows = <({bool isCat, String label, Habit? habit})>[];
        for (final cat in cats) {
          final visible =
              cat.h.where((b) => isHabitVisibleInMonth(b, y, m0)).toList();
          if (visible.isEmpty) continue;
          rows.add((isCat: true, label: cat.n, habit: null));
          for (final b in visible) {
            rows.add((isCat: false, label: b.n, habit: b));
          }
        }

        final availH = size.height - pad - yPos;
        const headerH = 28.0;
        final rowH = rows.isEmpty
            ? 24.0
            : ((availH - headerH) / rows.length).clamp(16.0, 28.0);
        const nameW = 240.0;
        const totW = 46.0;
        final dayW = (contentW - nameW - totW) / nDays;

        final borderPaint = Paint()
          ..color = const Color(0xFF888888)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8;
        final headerPaint = Paint()..color = const Color(0xFFE5EAE7);
        final friPaint = Paint()..color = const Color(0xFFF1F4F2);
        final naPaint = Paint()..color = const Color(0xFFE2E2E2);
        final catPaint = Paint()..color = ac;

        // Table Header
        canvas.drawRect(
          Rect.fromLTWH(pad, yPos, contentW, headerH),
          headerPaint,
        );
        _drawText(
          canvas,
          'অভ্যাস',
          Rect.fromLTWH(pad + 6, yPos, nameW - 12, headerH),
          fontSize: 11,
          weight: FontWeight.bold,
        );
        for (var d = 1; d <= nDays; d++) {
          final rx = pad + nameW + (d - 1) * dayW;
          final rect = Rect.fromLTWH(rx, yPos, dayW, headerH);
          if ((w0 + d - 1) % 7 == 5) canvas.drawRect(rect, friPaint);
          canvas.drawRect(rect, borderPaint);
          _drawText(
            canvas,
            toBnDigits(d),
            rect,
            fontSize: 9.5,
            weight: FontWeight.bold,
            align: TextAlign.center,
          );
        }
        final totHeadRect =
            Rect.fromLTWH(pad + nameW + nDays * dayW, yPos, totW, headerH);
        canvas.drawRect(totHeadRect, borderPaint);
        _drawText(
          canvas,
          'মোট',
          totHeadRect,
          fontSize: 10,
          weight: FontWeight.bold,
          align: TextAlign.center,
        );
        canvas.drawRect(
          Rect.fromLTWH(pad, yPos, nameW, headerH),
          borderPaint,
        );
        yPos += headerH;

        for (final r in rows) {
          if (yPos + rowH > size.height - pad) break;
          if (r.isCat) {
            final rect = Rect.fromLTWH(pad, yPos, contentW, rowH);
            canvas.drawRect(rect, catPaint);
            canvas.drawRect(rect, borderPaint);
            _drawText(
              canvas,
              r.label,
              Rect.fromLTWH(pad + 8, yPos, contentW - 16, rowH),
              fontSize: 11.5,
              color: Colors.white,
              weight: FontWeight.bold,
            );
          } else {
            final b = r.habit!;
            final checked = mState.c[b.id] ?? const [];
            var tot = 0;
            var done = 0;

            final nameRect = Rect.fromLTWH(pad, yPos, nameW, rowH);
            canvas.drawRect(nameRect, borderPaint);
            _drawText(
              canvas,
              b.n,
              Rect.fromLTWH(pad + 6, yPos, nameW - 10, rowH),
              fontSize: (rowH * 0.52).clamp(9.0, 12.0),
            );

            for (var d = 1; d <= nDays; d++) {
              final rx = pad + nameW + (d - 1) * dayW;
              final rect = Rect.fromLTWH(rx, yPos, dayW, rowH);
              if (!isHabitScheduled(b, m0, d, y)) {
                canvas.drawRect(rect, naPaint);
              } else {
                tot++;
                if ((w0 + d - 1) % 7 == 5) canvas.drawRect(rect, friPaint);
                if (checked.contains(d)) {
                  done++;
                  _drawText(
                    canvas,
                    '✓',
                    rect,
                    fontSize: (rowH * 0.56).clamp(9.5, 13.0),
                    color: ac,
                    weight: FontWeight.bold,
                    align: TextAlign.center,
                  );
                }
              }
              canvas.drawRect(rect, borderPaint);
            }

            final totRect =
                Rect.fromLTWH(pad + nameW + nDays * dayW, yPos, totW, rowH);
            canvas.drawRect(totRect, borderPaint);
            _drawText(
              canvas,
              '${toBnDigits(done)}/${toBnDigits(tot)}',
              totRect,
              fontSize: 9.5,
              color: ac,
              weight: FontWeight.bold,
              align: TextAlign.center,
            );
          }
          yPos += rowH;
        }
      },
    );
  }

  static Future<void> shareCalendarPdf({
    required int y,
    required int m0,
    required PlannerConfig cfg,
    required CalState calState,
  }) async {
    const w = 1754.0;
    const h = 1240.0;
    final ac = parseHexColor(cfg.theme);
    final nDays = daysInMonth(y, m0);
    final off = (firstDayWeekday(y, m0) - cfg.ws + 7) % 7;
    final rows = ((off + nDays) / 7).ceil();

    await _exportCanvasAsPdf(
      width: w,
      height: h,
      format: PdfPageFormat.a4.landscape,
      filename: 'amol-calendar-$y-${m0 + 1}.pdf',
      paint: (canvas, size) {
        const pad = 40.0;
        var yPos = pad;
        final contentW = size.width - pad * 2;

        _drawText(
          canvas,
          cfg.ctitle,
          Rect.fromLTWH(pad, yPos, contentW * 0.7, 36),
          fontSize: 23,
          color: ac,
          weight: FontWeight.bold,
        );
        _drawText(
          canvas,
          '${mb[m0]} ${toBnDigits(y)}',
          Rect.fromLTWH(pad + contentW * 0.7, yPos, contentW * 0.3, 36),
          fontSize: 19,
          weight: FontWeight.bold,
          align: TextAlign.right,
        );
        yPos += 40;
        canvas.drawLine(
          Offset(pad, yPos),
          Offset(size.width - pad, yPos),
          Paint()
            ..color = ac
            ..strokeWidth = 2.5,
        );
        yPos += 10;

        if (calState.nt.trim().isNotEmpty) {
          _drawText(
            canvas,
            'নোট: ${calState.nt}',
            Rect.fromLTWH(pad, yPos, contentW, 22),
            fontSize: 12,
            color: const Color(0xFF333333),
          );
          yPos += 26;
        }

        const headH = 32.0;
        final cellW = contentW / 7;
        final cellH = (size.height - pad - yPos - headH) / rows;
        final borderPaint = Paint()
          ..color = const Color(0xFF888888)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0;

        for (var k = 0; k < 7; k++) {
          final rect = Rect.fromLTWH(pad + k * cellW, yPos, cellW, headH);
          canvas.drawRect(rect, Paint()..color = ac);
          canvas.drawRect(rect, borderPaint);
          _drawText(
            canvas,
            df[(cfg.ws + k) % 7],
            rect,
            fontSize: 13,
            color: Colors.white,
            weight: FontWeight.bold,
            align: TextAlign.center,
          );
        }
        yPos += headH;

        for (var r = 0; r < rows; r++) {
          for (var c = 0; c < 7; c++) {
            final rx = pad + c * cellW;
            final ry = yPos + r * cellH;
            final rect = Rect.fromLTWH(rx, ry, cellW, cellH);
            final d = r * 7 + c - off + 1;
            if (d < 1 || d > nDays) {
              canvas.drawRect(rect, Paint()..color = const Color(0xFFF1F1F1));
              canvas.drawRect(rect, borderPaint);
              continue;
            }
            if ((cfg.ws + c) % 7 == 5) {
              canvas.drawRect(rect, Paint()..color = const Color(0xFFF3F6F4));
            }
            canvas.drawRect(rect, borderPaint);

            _drawText(
              canvas,
              toBnDigits(d),
              Rect.fromLTWH(rx + 6, ry + 4, cellW - 12, 22),
              fontSize: 14,
              color: ac,
              weight: FontWeight.bold,
            );

            final tasks = sortCalTasks(calState.d['$d'] ?? const []);
            var ty = ry + 28;
            for (final t in tasks) {
              if (ty + 17 > ry + cellH - 4) break;
              final tmPart = (t.tm != null && t.tm!.isNotEmpty)
                  ? '${formatTimeBn(t.tm)} · '
                  : '';
              _drawText(
                canvas,
                '${t.d ? "✓" : "•"} $tmPart${t.t}',
                Rect.fromLTWH(rx + 6, ty, cellW - 12, 17),
                fontSize: 10.5,
                color: t.d ? const Color(0xFF777777) : const Color(0xFF111111),
              );
              ty += 17;
            }
          }
        }
      },
    );
  }
}
