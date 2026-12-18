import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'models.dart';
import 'student_documents.dart';

/// المرحلة 19: قوالب متعددة للشهادات بأسلوب قوالب بطاقة الهوية.
/// القالب 1 هو نموذج المعهد الأصلي بخلفيته المرفقة كما هو،
/// والقوالب 2-7 مرسومة بالكامل داخل PDF بمقاس A4 أفقي.
/// القالب المختار يُحفظ في settings (certificate_template).

const List<String> certificateTemplateNames = <String>[
  'النموذج الأصلي للمعهد',
  'كلاسيكي ذهبي',
  'كحلي رسمي',
  'زمردي',
  'عنابي',
  'حديث بسيط',
  'زخرفة عربية',
];

int get certificateTemplateCount => certificateTemplateNames.length;

class CertificateData {
  final String institute;
  final String instituteEn;
  final String licenseText;
  final Uint8List? logoBytes;
  final String? logoPath;
  final Student student;
  final String cohortName;
  final String department;
  final String programAr;
  final String programEn;
  final bool isCourse;
  final double? average;
  final String grade;
  final String registration;
  final String startDate;
  final String endDate;
  final String issueDate;
  final int trainingHours;
  final String registrar;
  final String trainer;
  final String director;
  final String signTitle;

  /// نسبة خط الشهادة من إعدادات خط الطباعة (المرحلة 18).
  final double fontScale;

  const CertificateData({
    required this.institute,
    this.instituteEn = '',
    this.licenseText = '',
    this.logoBytes,
    this.logoPath,
    required this.student,
    this.cohortName = '',
    this.department = '',
    required this.programAr,
    this.programEn = '',
    this.isCourse = false,
    this.average,
    this.grade = '—',
    this.registration = '',
    this.startDate = '',
    this.endDate = '',
    this.issueDate = '',
    this.trainingHours = 0,
    this.registrar = '',
    this.trainer = '',
    this.director = '',
    this.signTitle = 'قسم الحاسوب',
    this.fontScale = 1.0,
  });
}

/// حجم خط اسم الطالب: يصغر كلما طال الاسم حتى لا يُقصّ أبداً.
/// عرض تقريبي لحرف Cairo العريض نحو 0.52 من حجم الخط، والعرض
/// المتاح لاسم الطالب في الشهادة نحو 620 نقطة.
double certificateNameFontSize(String name, {double base = 34}) {
  final chars = name.trim().runes.length;
  if (chars <= 0) return base;
  final fit = 620 / (chars * 0.52);
  if (fit >= base) return base;
  return fit < 15 ? 15 : fit;
}

class _Style {
  final PdfColor bg;
  final PdfColor primary;
  final PdfColor accent;
  final PdfColor ink;
  const _Style(this.bg, this.primary, this.accent, this.ink);
}

_Style _styleOf(int template) {
  switch (template) {
    case 3: // كحلي رسمي
      return const _Style(PdfColor.fromInt(0xFFFFFFFF),
          PdfColor.fromInt(0xFF1E3A5F), PdfColor.fromInt(0xFFC99A2C),
          PdfColor.fromInt(0xFF1F2937));
    case 4: // زمردي
      return const _Style(PdfColor.fromInt(0xFFF4FBF7),
          PdfColor.fromInt(0xFF0B6B4F), PdfColor.fromInt(0xFFC99A2C),
          PdfColor.fromInt(0xFF14342A));
    case 5: // عنابي
      return const _Style(PdfColor.fromInt(0xFFFFF8F3),
          PdfColor.fromInt(0xFF6D1220), PdfColor.fromInt(0xFFC99A2C),
          PdfColor.fromInt(0xFF33141A));
    case 6: // حديث بسيط
      return const _Style(PdfColor.fromInt(0xFFFFFFFF),
          PdfColor.fromInt(0xFF2563EB), PdfColor.fromInt(0xFF94A3B8),
          PdfColor.fromInt(0xFF111827));
    case 7: // زخرفة عربية
      return const _Style(PdfColor.fromInt(0xFFFFFBEB),
          PdfColor.fromInt(0xFF0F766E), PdfColor.fromInt(0xFFB45309),
          PdfColor.fromInt(0xFF292524));
    default: // 2 كلاسيكي ذهبي
      return const _Style(PdfColor.fromInt(0xFFFFFDF5),
          PdfColor.fromInt(0xFF8A6D1F), PdfColor.fromInt(0xFFC99A2C),
          PdfColor.fromInt(0xFF292524));
  }
}

String _dmy(String value) {
  final d = DateTime.tryParse(value.trim());
  if (d == null) return value.isEmpty ? '—' : value;
  return '${d.day} / ${d.month} / ${d.year} م';
}

Future<pw.ThemeData> _theme() async => pw.ThemeData.withFont(
      base: pw.Font.ttf(
          await rootBundle.load('assets/fonts/Cairo-Regular.ttf')),
      bold:
          pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Bold.ttf')),
    );

Future<Uint8List> buildCertificatePdf(
    int template, CertificateData data) async {
  final doc = pw.Document();
  await _addPage(doc, template, data);
  return doc.save();
}

/// شهادات الدفعة كلها في ملف واحد، صفحة A4 أفقية لكل طالب.
Future<Uint8List> buildCertificatesPdf(
    int template, List<CertificateData> items) async {
  final doc = pw.Document();
  for (final data in items) {
    await _addPage(doc, template, data);
  }
  return doc.save();
}

Future<void> _addPage(
    pw.Document doc, int template, CertificateData d) async {
  if (template <= 1) {
    // النموذج الأصلي بخلفية المعهد المرفقة كما هو دون تغيير.
    await buildDiplomaCertificate(
      intoDoc: doc,
      isCourse: d.isCourse,
      courseNameAr: d.programAr,
      courseNameEn: d.programEn,
      signTitle: d.signTitle,
      institute: d.institute,
      student: d.student,
      diplomaName: d.programEn,
      average: d.average,
      grade: d.grade,
      registration: d.registration,
      startDate: d.startDate,
      endDate: d.endDate,
      issueDate: d.issueDate,
      trainingHours: d.trainingHours,
      registrar: d.registrar,
      trainer: d.trainer,
      director: d.director,
      logoPath: d.logoPath,
      diplomaNameAr: d.programAr,
      instituteEn: d.instituteEn,
      licenseText: d.licenseText,
    );
    return;
  }
  final theme = await _theme();
  doc.addPage(pw.Page(
    pageFormat: PdfPageFormat.a4.landscape,
    margin: pw.EdgeInsets.zero,
    theme: theme,
    build: (_) => _page(template, d),
  ));
}

pw.Widget _page(int template, CertificateData d) {
  final st = _styleOf(template);
  final s = d.fontScale.clamp(0.85, 1.20).toDouble();
  final fem = d.student.gender == 'f';
  final avg = d.average == null ? '—' : d.average!.toStringAsFixed(2);

  pw.Widget t(String text,
          {double size = 14,
          bool bold = false,
          PdfColor? color,
          pw.TextAlign align = pw.TextAlign.center}) =>
      pw.Text(text,
          textAlign: align,
          textDirection: pw.TextDirection.rtl,
          style: pw.TextStyle(
              fontSize: size * s,
              height: 1.35,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
              color: color ?? st.ink));

  // سطر واحد لا يُقصّ أبداً: يصغر ليناسب العرض المتاح.
  pw.Widget fitted(String text,
          {double size = 16, bool bold = true, PdfColor? color}) =>
      pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        child: pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6),
          child: t(text, size: size, bold: bold, color: color),
        ),
      );

  pw.Widget sig(String title, String name) => pw.SizedBox(
        width: 190,
        child: pw.Column(children: <pw.Widget>[
          fitted(title, size: 12.5, color: st.primary),
          pw.SizedBox(height: 26),
          pw.Container(height: 0.8, color: st.accent),
          pw.SizedBox(height: 4),
          fitted(name.isEmpty ? '—' : name, size: 12),
        ]),
      );

  final seal = pw.Container(
    width: 92,
    height: 92,
    alignment: pw.Alignment.center,
    decoration: pw.BoxDecoration(
      shape: pw.BoxShape.circle,
      border: pw.Border.all(color: st.accent, width: 2),
      color: PdfColor.fromInt(0x14C99A2C),
    ),
    child: pw.Column(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: <pw.Widget>[
          t('ختم', size: 13, bold: true, color: st.primary),
          t('المعهد', size: 13, bold: true, color: st.primary),
        ]),
  );

  final content = pw.Padding(
    padding: const pw.EdgeInsets.fromLTRB(64, 34, 64, 26),
    child: pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        if (d.logoBytes != null)
          pw.Center(
            child: pw.SizedBox(
              width: 64,
              height: 64,
              child: pw.Image(pw.MemoryImage(d.logoBytes!),
                  fit: pw.BoxFit.contain),
            ),
          ),
        fitted(d.institute, size: 19, color: st.primary),
        if (d.licenseText.trim().isNotEmpty)
          fitted(d.licenseText, size: 9.5, bold: false),
        pw.SizedBox(height: 4),
        pw.Center(
          child: pw.Container(
            padding:
                const pw.EdgeInsets.symmetric(horizontal: 34, vertical: 5),
            decoration: pw.BoxDecoration(
              color: st.primary,
              borderRadius: pw.BorderRadius.circular(20),
            ),
            child: t(d.isCourse ? 'شهادة إتمام دورة' : 'شهادة دبلوم',
                size: 21, bold: true, color: PdfColors.white),
          ),
        ),
        pw.SizedBox(height: 8),
        t(fem ? 'نشهد بأن الطالبة' : 'نشهد بأن الطالب', size: 14.5),
        fitted(d.student.name,
            size: certificateNameFontSize(d.student.name) / s,
            color: st.primary),
        pw.Center(
          child: pw.Container(width: 340, height: 1.6, color: st.accent),
        ),
        pw.SizedBox(height: 7),
        // متن يلتف على أسطر كاملة داخل العرض، فلا يُقصّ مهما طال.
        t(
          '${fem ? 'قد أكملت' : 'قد أكمل'} بنجاح ${d.isCourse && !d.programAr.startsWith('دورة') ? 'دورة ' : ''}${d.programAr}'
          '${d.cohortName.isEmpty ? '' : ' — ${d.cohortName}'}'
          '${d.department.isEmpty ? '' : ' (${d.department})'}'
          '، بعدد ${d.trainingHours} ساعة تدريبية، '
          'بتقدير عام (${d.grade}) وبمعدل عام ($avg%).',
          size: 15.5,
        ),
        pw.SizedBox(height: 5),
        t(
          'خلال الفترة من ${_dmy(d.startDate)} وحتى ${_dmy(d.endDate)}، '
          'وصدرت هذه الشهادة بتاريخ ${_dmy(d.issueDate)}'
          '${d.registration.isEmpty ? '' : '، والمقيدة برقم (${d.registration})'}.',
          size: 13,
        ),
        pw.Spacer(),
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: <pw.Widget>[
            // من اليمين: المسجل، ثم الختم، ثم التوقيع الأوسط، ثم المدير.
            sig('المسجل', d.registrar),
            seal,
            sig(d.signTitle, d.trainer),
            sig('مدير المعهد', d.director),
          ].reversed.toList(),
        ),
      ],
    ),
  );

  return pw.SizedBox(
    width: PdfPageFormat.a4.landscape.width,
    height: PdfPageFormat.a4.landscape.height,
    child: pw.Stack(children: <pw.Widget>[
      pw.Positioned.fill(child: pw.Container(color: st.bg)),
      ..._decor(template, st),
      pw.Positioned.fill(child: content),
    ]),
  );
}

/// زخارف كل قالب حول الحواف، بعيدة عن متن الشهادة.
List<pw.Widget> _decor(int template, _Style st) {
  pw.Widget frame(double inset, double width, PdfColor color,
          {double radius = 0}) =>
      pw.Positioned(
        left: inset,
        top: inset,
        right: inset,
        bottom: inset,
        child: pw.Container(
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: color, width: width),
            borderRadius: pw.BorderRadius.circular(radius),
          ),
        ),
      );

  pw.Widget corner(double left, double top, double size, PdfColor color) =>
      pw.Positioned(
        left: left,
        top: top,
        child: pw.Transform.rotate(
          angle: 0.7853981633974483,
          child: pw.Container(width: size, height: size, color: color),
        ),
      );

  const w = 841.89; // A4 أفقي
  const h = 595.28;
  switch (template) {
    case 3: // كحلي رسمي: شريطان علوي وسفلي
      return <pw.Widget>[
        pw.Positioned(
            left: 0, top: 0, right: 0, child: pw.Container(height: 26, color: st.primary)),
        pw.Positioned(
            left: 0,
            top: 26,
            right: 0,
            child: pw.Container(height: 4, color: st.accent)),
        pw.Positioned(
            left: 0,
            bottom: 0,
            right: 0,
            child: pw.Container(height: 26, color: st.primary)),
        pw.Positioned(
            left: 0,
            bottom: 26,
            right: 0,
            child: pw.Container(height: 4, color: st.accent)),
        frame(38, 0.8, st.accent),
      ];
    case 4: // زمردي: إطار وشريطان جانبيان
      return <pw.Widget>[
        frame(24, 2.4, st.primary, radius: 14),
        frame(32, 0.8, st.accent, radius: 10),
        pw.Positioned(
            left: 0, top: 0, bottom: 0, child: pw.Container(width: 14, color: st.primary)),
        pw.Positioned(
            right: 0, top: 0, bottom: 0, child: pw.Container(width: 14, color: st.primary)),
      ];
    case 5: // عنابي: إطار مزدوج ومعينات زوايا
      return <pw.Widget>[
        frame(22, 3, st.primary),
        frame(30, 0.9, st.accent),
        corner(14, 14, 17, st.accent),
        corner(w - 31, 14, 17, st.accent),
        corner(14, h - 31, 17, st.accent),
        corner(w - 31, h - 31, 17, st.accent),
      ];
    case 6: // حديث بسيط: إطار رفيع وشريط يمين
      return <pw.Widget>[
        frame(26, 0.8, st.accent, radius: 18),
        pw.Positioned(
            right: 0,
            top: 90,
            bottom: 90,
            child: pw.Container(width: 8, color: st.primary)),
        pw.Positioned(
            left: 52,
            top: 44,
            child: pw.Container(width: 64, height: 5, color: st.primary)),
      ];
    case 7: // زخرفة عربية: إطار ونقاط ومعينات
      return <pw.Widget>[
        frame(22, 2.2, st.primary),
        frame(30, 0.8, st.accent),
        corner(13, 13, 19, st.accent),
        corner(w - 32, 13, 19, st.accent),
        corner(13, h - 32, 19, st.accent),
        corner(w - 32, h - 32, 19, st.accent),
        pw.Positioned(
          left: 90,
          right: 90,
          top: 24,
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              for (var i = 0; i < 18; i++)
                pw.Transform.rotate(
                  angle: 0.7853981633974483,
                  child: pw.Container(width: 6, height: 6, color: st.accent),
                ),
            ],
          ),
        ),
        pw.Positioned(
          left: 90,
          right: 90,
          bottom: 24,
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              for (var i = 0; i < 18; i++)
                pw.Transform.rotate(
                  angle: 0.7853981633974483,
                  child: pw.Container(width: 6, height: 6, color: st.accent),
                ),
            ],
          ),
        ),
      ];
    default: // 2 كلاسيكي ذهبي: إطار ذهبي مزدوج ومربعات زوايا
      return <pw.Widget>[
        frame(22, 2.6, st.accent),
        frame(30, 0.9, st.primary),
        corner(15, 15, 15, st.primary),
        corner(w - 30, 15, 15, st.primary),
        corner(15, h - 30, 15, st.primary),
        corner(w - 30, h - 30, 15, st.primary),
      ];
  }
}
