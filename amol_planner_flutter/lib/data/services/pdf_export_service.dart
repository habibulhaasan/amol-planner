import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../domain/constants.dart';
import '../../domain/models.dart';

class PdfExportService {
  static Future<pw.Font> _loadFont() async {
    final data = await rootBundle.load('assets/fonts/TiroBangla-Regular.ttf');
    return pw.Font.ttf(data);
  }

  static PdfColor _accent(String hex) {
    final clean = hex.replaceAll('#', '').trim();
    if (clean.length == 6) {
      final val = int.tryParse(clean, radix: 16);
      if (val != null) return PdfColor.fromInt(0xFF000000 | val);
    }
    return PdfColor.fromInt(0xFF1F6F54);
  }

  static Future<void> shareHabitPdf({
    required int y,
    required int m0,
    required PlannerConfig cfg,
    required MonthState mState,
    required List<CategoryGroup> cats,
  }) async {
    final font = await _loadFont();
    final ac = _accent(cfg.theme);
    final nDays = daysInMonth(y, m0);
    final w0 = firstDayWeekday(y, m0);
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: font, bold: font),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(20),
        build: (ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 4),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: ac, width: 1.5),
                  ),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      cfg.title,
                      style: pw.TextStyle(
                        fontSize: 14,
                        fontWeight: pw.FontWeight.bold,
                        color: ac,
                      ),
                    ),
                    pw.Text(
                      '${mb[m0]} ${toBnDigits(y)}',
                      style: pw.TextStyle(
                        fontSize: 12,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              if (mState.nt.trim().isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4, bottom: 4),
                  child: pw.Text(
                    'মাসিক লক্ষ্য: ${mState.nt}',
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ),
              pw.SizedBox(height: 6),
              pw.Table(
                border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.4),
                columnWidths: {
                  0: const pw.FixedColumnWidth(115),
                  for (var d = 1; d <= nDays; d++) d: const pw.FlexColumnWidth(1),
                  nDays + 1: const pw.FixedColumnWidth(24),
                },
                children: [
                  pw.TableRow(
                    decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                    children: [
                      pw.Padding(
                        padding: const pw.EdgeInsets.all(2),
                        child: pw.Text(
                          'অভ্যাস',
                          style: const pw.TextStyle(fontSize: 7),
                        ),
                      ),
                      for (var d = 1; d <= nDays; d++)
                        pw.Container(
                          alignment: pw.Alignment.center,
                          padding: const pw.EdgeInsets.symmetric(vertical: 2),
                          color: ((w0 + d - 1) % 7 == 5)
                              ? PdfColors.grey300
                              : null,
                          child: pw.Text(
                            '$d',
                            style: const pw.TextStyle(fontSize: 6.5),
                          ),
                        ),
                      pw.Center(
                        child: pw.Text(
                          'মোট',
                          style: const pw.TextStyle(fontSize: 6.5),
                        ),
                      ),
                    ],
                  ),
                  for (final cat in cats) ...[
                    pw.TableRow(
                      decoration: pw.BoxDecoration(color: ac),
                      children: [
                        pw.Padding(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 2,
                          ),
                          child: pw.Text(
                            cat.n,
                            style: const pw.TextStyle(
                              fontSize: 7.5,
                              color: PdfColors.white,
                            ),
                          ),
                        ),
                        for (var k = 0; k <= nDays; k++) pw.SizedBox(),
                      ],
                    ),
                    for (final h in cat.h)
                      if (isHabitVisibleInMonth(h, y, m0))
                        () {
                          final checked = mState.c[h.id] ?? const [];
                          var tot = 0;
                          var done = 0;
                          for (var d = 1; d <= nDays; d++) {
                            if (isHabitScheduled(h, m0, d, y)) {
                              tot++;
                              if (checked.contains(d)) done++;
                            }
                          }
                          return pw.TableRow(
                            children: [
                              pw.Padding(
                                padding: const pw.EdgeInsets.symmetric(
                                  horizontal: 3,
                                  vertical: 1.5,
                                ),
                                child: pw.Text(
                                  h.n,
                                  style: const pw.TextStyle(fontSize: 7),
                                ),
                              ),
                              for (var d = 1; d <= nDays; d++)
                                pw.Container(
                                  alignment: pw.Alignment.center,
                                  height: 11,
                                  color: !isHabitScheduled(h, m0, d, y)
                                      ? PdfColors.grey300
                                      : ((w0 + d - 1) % 7 == 5)
                                          ? PdfColors.grey100
                                          : null,
                                  child: checked.contains(d)
                                      ? pw.Text(
                                          '✓',
                                          style: pw.TextStyle(
                                            fontSize: 7,
                                            color: ac,
                                          ),
                                        )
                                      : pw.SizedBox(),
                                ),
                              pw.Center(
                                child: pw.Text(
                                  '$done/$tot',
                                  style: const pw.TextStyle(fontSize: 6.5),
                                ),
                              ),
                            ],
                          );
                        }(),
                  ],
                ],
              ),
            ],
          );
        },
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'amol-tracker-$y-${m0 + 1}.pdf',
    );
  }

  static Future<void> shareCalendarPdf({
    required int y,
    required int m0,
    required PlannerConfig cfg,
    required CalState calState,
  }) async {
    final font = await _loadFont();
    final ac = _accent(cfg.theme);
    final nDays = daysInMonth(y, m0);
    final off = (firstDayWeekday(y, m0) - cfg.ws + 7) % 7;
    final rows = ((off + nDays) / 7).ceil();

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: font, bold: font),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(18),
        build: (ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              pw.Container(
                padding: const pw.EdgeInsets.only(bottom: 4),
                decoration: pw.BoxDecoration(
                  border: pw.Border(
                    bottom: pw.BorderSide(color: ac, width: 1.5),
                  ),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text(
                      cfg.ctitle,
                      style: pw.TextStyle(
                        fontSize: 15,
                        fontWeight: pw.FontWeight.bold,
                        color: ac,
                      ),
                    ),
                    pw.Text(
                      '${mb[m0]} ${toBnDigits(y)}',
                      style: pw.TextStyle(
                        fontSize: 13,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              if (calState.nt.trim().isNotEmpty)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 4),
                  child: pw.Text(
                    'নোট: ${calState.nt}',
                    style: const pw.TextStyle(fontSize: 8.5),
                  ),
                ),
              pw.SizedBox(height: 6),
              pw.Expanded(
                child: pw.Table(
                  border: pw.TableBorder.all(
                    color: PdfColors.grey600,
                    width: 0.5,
                  ),
                  children: [
                    pw.TableRow(
                      decoration: pw.BoxDecoration(color: ac),
                      children: [
                        for (var k = 0; k < 7; k++)
                          pw.Container(
                            alignment: pw.Alignment.center,
                            padding: const pw.EdgeInsets.symmetric(vertical: 4),
                            child: pw.Text(
                              df[(cfg.ws + k) % 7],
                              style: const pw.TextStyle(
                                fontSize: 8.5,
                                color: PdfColors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    for (var r = 0; r < rows; r++)
                      pw.TableRow(
                        children: [
                          for (var c = 0; c < 7; c++)
                            () {
                              final d = r * 7 + c - off + 1;
                              if (d < 1 || d > nDays) {
                                return pw.Container(
                                  height: 78,
                                  color: PdfColors.grey200,
                                );
                              }
                              final w = (cfg.ws + c) % 7;
                              final tasks = sortCalTasks(
                                calState.d['$d'] ?? const [],
                              );
                              return pw.Container(
                                height: 78,
                                padding: const pw.EdgeInsets.all(3),
                                color: w == 5 ? PdfColors.grey100 : null,
                                child: pw.Column(
                                  crossAxisAlignment:
                                      pw.CrossAxisAlignment.start,
                                  children: [
                                    pw.Text(
                                      toBnDigits(d),
                                      style: pw.TextStyle(
                                        fontSize: 9,
                                        fontWeight: pw.FontWeight.bold,
                                        color: ac,
                                      ),
                                    ),
                                    for (final t in tasks.take(5))
                                      pw.Text(
                                        '${t.d ? "✓" : "•"} ${t.tm != null ? "${formatTimeBn(t.tm)} " : ""}${t.t}',
                                        maxLines: 1,
                                        style: const pw.TextStyle(fontSize: 6.8),
                                      ),
                                  ],
                                ),
                              );
                            }(),
                        ],
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );

    final bytes = await doc.save();
    await Printing.sharePdf(
      bytes: bytes,
      filename: 'amol-calendar-$y-${m0 + 1}.pdf',
    );
  }
}
