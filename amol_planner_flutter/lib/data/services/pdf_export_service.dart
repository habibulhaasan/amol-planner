import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../domain/constants.dart';
import '../../domain/models.dart';

class PdfExportService {
  static String? _fontBase64;

  static Future<String> _getFontBase64() async {
    if (_fontBase64 != null) return _fontBase64!;
    final bytes = await rootBundle.load('assets/fonts/TiroBangla-Regular.ttf');
    _fontBase64 = base64Encode(bytes.buffer.asUint8List());
    return _fontBase64!;
  }

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');

  static Future<void> shareHabitPdf({
    required int y,
    required int m0,
    required PlannerConfig cfg,
    required MonthState mState,
    required List<CategoryGroup> cats,
  }) async {
    final fontB64 = await _getFontBase64();
    final nDays = daysInMonth(y, m0);
    final w0 = firstDayWeekday(y, m0);
    final ac = cfg.theme;

    final buf = StringBuffer()
      ..write('''
<!DOCTYPE html>
<html lang="bn">
<head>
<meta charset="utf-8" />
<style>
@font-face {
  font-family: 'TiroBangla';
  src: url('data:font/ttf;base64,$fontB64') format('truetype');
}
@page { size: A4 portrait; margin: 8mm; }
* { box-sizing: border-box; }
body { margin: 0; font-family: 'TiroBangla', sans-serif; color: #111; }
.hd { display: flex; justify-content: space-between; align-items: flex-end; border-bottom: 1.5px solid $ac; padding-bottom: 4px; margin-bottom: 6px; }
.hd h1 { margin: 0; font-size: 15pt; color: $ac; }
.hd .m { font-size: 12pt; font-weight: 700; }
.note { font-size: 8.5pt; margin-bottom: 6px; color: #333; }
table { width: 100%; border-collapse: collapse; table-layout: fixed; }
th, td { border: 0.5px solid #888; text-align: center; padding: 1.5px 1px; font-size: 6.5pt; }
th { background: #e8ece9; font-weight: 700; }
th.f, td.f { background: #f2f5f3; }
tr.cat td { background: $ac; color: #fff; text-align: left; padding: 2px 5px; font-size: 8pt; font-weight: 700; }
td.name { text-align: left; padding: 2px 4px; font-size: 7.5pt; white-space: nowrap; overflow: hidden; text-overflow: ellipsis; }
td.na { background: repeating-linear-gradient(45deg,#fff,#fff 2px,#e0e0e0 2px,#e0e0e0 3px); }
td.chk { color: $ac; font-weight: 700; font-size: 8pt; }
td.tot { font-weight: 700; color: $ac; }
</style>
</head>
<body>
<div class="hd"><h1>${_esc(cfg.title)}</h1><div class="m">${_esc(mb[m0])} ${toBnDigits(y)}</div></div>
''');
    if (mState.nt.trim().isNotEmpty) {
      buf.write('<div class="note"><b>মাসিক লক্ষ্য:</b> ${_esc(mState.nt)}</div>');
    }
    buf.write('<table><colgroup><col style="width:46mm" />');
    for (var d = 1; d <= nDays; d++) {
      buf.write('<col />');
    }
    buf.write('<col style="width:10mm" /></colgroup><thead><tr><th>অভ্যাস</th>');
    for (var d = 1; d <= nDays; d++) {
      final isFri = (w0 + d - 1) % 7 == 5;
      buf.write('<th class="${isFri ? "f" : ""}">${toBnDigits(d)}</th>');
    }
    buf.write('<th>মোট</th></tr></thead><tbody>');

    for (final cat in cats) {
      final visible =
          cat.h.where((h) => isHabitVisibleInMonth(h, y, m0)).toList();
      if (visible.isEmpty) continue;
      buf.write('<tr class="cat"><td colspan="${nDays + 2}">${_esc(cat.n)}</td></tr>');
      for (final h in visible) {
        final checked = mState.c[h.id] ?? const [];
        var tot = 0;
        var done = 0;
        buf.write('<tr><td class="name">${_esc(h.n)}</td>');
        for (var d = 1; d <= nDays; d++) {
          final isFri = (w0 + d - 1) % 7 == 5;
          if (!isHabitScheduled(h, m0, d, y)) {
            buf.write('<td class="na"></td>');
          } else {
            tot++;
            final on = checked.contains(d);
            if (on) done++;
            buf.write('<td class="${isFri ? "f " : ""}${on ? "chk" : ""}">${on ? "✓" : ""}</td>');
          }
        }
        buf.write('<td class="tot">${toBnDigits(done)}/${toBnDigits(tot)}</td></tr>');
      }
    }
    buf.write('</tbody></table></body></html>');

    // ignore: deprecated_member_use
    final pdfBytes = await Printing.convertHtml(
      format: PdfPageFormat.a4,
      html: buf.toString(),
    );
    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: 'amol-tracker-$y-${m0 + 1}.pdf',
    );
  }

  static Future<void> shareCalendarPdf({
    required int y,
    required int m0,
    required PlannerConfig cfg,
    required CalState calState,
  }) async {
    final fontB64 = await _getFontBase64();
    final nDays = daysInMonth(y, m0);
    final off = (firstDayWeekday(y, m0) - cfg.ws + 7) % 7;
    final rows = ((off + nDays) / 7).ceil();
    final ac = cfg.theme;

    final buf = StringBuffer()
      ..write('''
<!DOCTYPE html>
<html lang="bn">
<head>
<meta charset="utf-8" />
<style>
@font-face {
  font-family: 'TiroBangla';
  src: url('data:font/ttf;base64,$fontB64') format('truetype');
}
@page { size: A4 landscape; margin: 7mm; }
* { box-sizing: border-box; }
body { margin: 0; font-family: 'TiroBangla', sans-serif; color: #111; }
.hd { display: flex; justify-content: space-between; align-items: flex-end; border-bottom: 1.5px solid $ac; padding-bottom: 4px; margin-bottom: 6px; }
.hd h1 { margin: 0; font-size: 15pt; color: $ac; }
.hd .m { font-size: 12pt; font-weight: 700; }
.note { font-size: 8.5pt; margin-bottom: 5px; color: #333; }
table { width: 100%; border-collapse: collapse; table-layout: fixed; }
th { background: $ac; color: #fff; font-size: 8.5pt; padding: 4px; border: 0.5px solid #888; }
td { border: 0.5px solid #888; vertical-align: top; padding: 3px 4px; height: 27mm; font-size: 7pt; }
td.out { background: #f1f1f1; }
td.f { background: #f3f6f4; }
.dn { font-weight: 700; font-size: 9pt; color: $ac; margin-bottom: 2px; }
.ci { line-height: 1.25; margin-top: 1px; word-break: break-word; }
.ci.done { text-decoration: line-through; color: #777; }
.tm { font-weight: 700; color: $ac; }
</style>
</head>
<body>
<div class="hd"><h1>${_esc(cfg.ctitle)}</h1><div class="m">${_esc(mb[m0])} ${toBnDigits(y)}</div></div>
''');
    if (calState.nt.trim().isNotEmpty) {
      buf.write('<div class="note"><b>নোট:</b> ${_esc(calState.nt)}</div>');
    }
    buf.write('<table><thead><tr>');
    for (var k = 0; k < 7; k++) {
      buf.write('<th>${_esc(df[(cfg.ws + k) % 7])}</th>');
    }
    buf.write('</tr></thead><tbody>');
    for (var r = 0; r < rows; r++) {
      buf.write('<tr>');
      for (var c = 0; c < 7; c++) {
        final d = r * 7 + c - off + 1;
        if (d < 1 || d > nDays) {
          buf.write('<td class="out"></td>');
          continue;
        }
        final isFri = (cfg.ws + c) % 7 == 5;
        final tasks = sortCalTasks(calState.d['$d'] ?? const []);
        buf.write('<td class="${isFri ? "f" : ""}"><div class="dn">${toBnDigits(d)}</div>');
        for (final t in tasks.take(6)) {
          final tmStr = (t.tm != null && t.tm!.isNotEmpty)
              ? '<span class="tm">${_esc(formatTimeBn(t.tm))}</span> '
              : '';
          buf.write('<div class="ci ${t.d ? "done" : ""}">${t.d ? "✓" : "•"} $tmStr${_esc(t.t)}</div>');
        }
        buf.write('</td>');
      }
      buf.write('</tr>');
    }
    buf.write('</tbody></table></body></html>');

    // ignore: deprecated_member_use
    final pdfBytes = await Printing.convertHtml(
      format: PdfPageFormat.a4.landscape,
      html: buf.toString(),
    );
    await Printing.sharePdf(
      bytes: pdfBytes,
      filename: 'amol-calendar-$y-${m0 + 1}.pdf',
    );
  }
}
