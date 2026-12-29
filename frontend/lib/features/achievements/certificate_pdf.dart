import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'achievements_models.dart';

const _navy = PdfColor.fromInt(0xFF1E1B4B);
const _violet = PdfColor.fromInt(0xFF6D4AFF);
const _gold = PdfColor.fromInt(0xFFB8862F);
const _paper = PdfColor.fromInt(0xFFFFFDF7);
const _grey = PdfColor.fromInt(0xFF5B5B70);

final _arabicScript = RegExp(r'[\u0600-\u06FF\u0750-\u077F\uFB50-\uFDFF\uFE70-\uFEFF]');

/// A one-page A4 certificate with the student's name, the date and the credential ID.
Future<Uint8List> buildCertificatePdf(Certificate certificate) async {
  Future<pw.Font> font(String name) async =>
      pw.Font.ttf(await rootBundle.load('assets/certificate_fonts/$name.ttf'));
  final regular = await font('NotoSerif-Regular');
  final bold = await font('NotoSerif-Bold');
  final arabic = await font('NotoNaskhArabic-Regular');
  final rightToLeft = _arabicScript.hasMatch(certificate.name);

  final document = pw.Document(
    title: certificate.title,
    author: 'CareerIQ',
    subject: 'Credential ${certificate.credentialId}',
  );
  document.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: pw.EdgeInsets.zero,
    theme: pw.ThemeData.withFont(base: regular, bold: bold, fontFallback: [arabic]),
    build: (_) => pw.Container(
      color: _paper,
      padding: const pw.EdgeInsets.all(22),
      child: pw.Container(
        decoration: pw.BoxDecoration(border: pw.Border.all(color: _navy, width: 5)),
        padding: const pw.EdgeInsets.all(6),
        child: pw.Container(
          decoration: pw.BoxDecoration(border: pw.Border.all(color: _gold, width: 1.4)),
          padding: const pw.EdgeInsets.fromLTRB(56, 26, 56, 20),
          child: pw.Column(children: [
            pw.Text('CareerIQ',
                style: pw.TextStyle(color: _violet, fontSize: 24, fontWeight: pw.FontWeight.bold)),
            pw.Text('CAREER GUIDANCE PLATFORM',
                style: const pw.TextStyle(color: _grey, fontSize: 8, letterSpacing: 2.5)),
            pw.SizedBox(height: 32),
            pw.Text('CERTIFICATE OF ACHIEVEMENT',
                style: pw.TextStyle(
                    color: _navy, fontSize: 29, fontWeight: pw.FontWeight.bold, letterSpacing: 2)),
            pw.SizedBox(height: 6),
            pw.Text(certificate.title, style: const pw.TextStyle(color: _gold, fontSize: 15)),
            pw.SizedBox(height: 36),
            pw.Text('This certificate is proudly presented to',
                style: const pw.TextStyle(color: _grey, fontSize: 13)),
            pw.SizedBox(height: 8),
            // Long names get smaller instead of leaving the page.
            pw.SizedBox(
              height: 54,
              child: pw.FittedBox(
                fit: pw.BoxFit.scaleDown,
                child: pw.Text(
                  certificate.name,
                  textDirection: rightToLeft ? pw.TextDirection.rtl : pw.TextDirection.ltr,
                  style: pw.TextStyle(
                    color: _navy,
                    fontSize: 36,
                    font: rightToLeft ? arabic : bold,
                    fontFallback: [rightToLeft ? bold : arabic],
                  ),
                ),
              ),
            ),
            pw.Container(width: 380, height: 1.2, color: _gold),
            pw.SizedBox(height: 14),
            pw.Text('for ${certificate.achievement}.',
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(color: _navy, fontSize: 14)),
            pw.Spacer(),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.end,
              children: [
                pw.Expanded(child: _fact(certificate.issuedText, 'DATE OF ISSUE')),
                _seal(),
                pw.Expanded(child: _fact(certificate.credentialId, 'CREDENTIAL ID')),
              ],
            ),
            pw.SizedBox(height: certificate.verifyUrl.isEmpty ? 14 : 8),
            if (certificate.verifyUrl.isNotEmpty) ...[
              pw.UrlLink(
                destination: certificate.verifyUrl,
                child: pw.Text('Check this certificate: ${certificate.verifyUrl}',
                    style: const pw.TextStyle(color: _navy, fontSize: 7.5)),
              ),
              pw.SizedBox(height: 3),
            ],
            pw.Text(
              'Recognises activity on the CareerIQ platform. It is not an academic or professional qualification.',
              style: const pw.TextStyle(color: _grey, fontSize: 7.5),
            ),
          ]),
        ),
      ),
    ),
  ));
  return document.save();
}

pw.Widget _fact(String value, String label) => pw.Column(children: [
      pw.Text(value, style: pw.TextStyle(color: _navy, fontSize: 13, fontWeight: pw.FontWeight.bold)),
      pw.SizedBox(height: 4),
      pw.Container(width: 170, height: 0.8, color: _navy),
      pw.SizedBox(height: 4),
      pw.Text(label, style: const pw.TextStyle(color: _grey, fontSize: 8, letterSpacing: 1.5)),
    ]);

/// A gold seal with a star, drawn so that it stays sharp in print.
pw.Widget _seal() => pw.CustomPaint(
      size: const PdfPoint(86, 86),
      painter: (canvas, size) {
        final x = size.x / 2, y = size.y / 2;
        void star(int points, double outer, double inner, PdfColor color) {
          canvas.setFillColor(color);
          for (var i = 0; i < points * 2; i++) {
            final angle = math.pi / 2 + i * math.pi / points;
            final radius = i.isEven ? outer : inner;
            final px = x + radius * math.cos(angle), py = y + radius * math.sin(angle);
            i == 0 ? canvas.moveTo(px, py) : canvas.lineTo(px, py);
          }
          canvas
            ..closePath()
            ..fillPath();
        }

        void disc(double radius, PdfColor color) => canvas
          ..setFillColor(color)
          ..drawEllipse(x, y, radius, radius)
          ..fillPath();

        star(28, 43, 38, _gold);
        disc(33, _paper);
        disc(31, _navy);
        star(5, 20, 8, _gold);
      },
    );
