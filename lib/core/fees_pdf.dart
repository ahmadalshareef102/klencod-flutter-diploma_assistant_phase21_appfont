import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'fees.dart';
import 'pdf_rtl.dart';
import 'print_settings.dart';

const PdfColor _navy = PdfColor.fromInt(0xFF2D3A8C);
const PdfColor _softNavy = PdfColor.fromInt(0xFF5A67B8);

Future<pw.ThemeData> _theme() async => pw.ThemeData.withFont(
      base: pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Regular.ttf')),
      bold: pw.Font.ttf(await rootBundle.load('assets/fonts/Cairo-Bold.ttf')),
    );

pw.Widget _t(
  String s, {
  double size = 11,
  bool bold = false,
  PdfColor color = PdfColors.black,
  pw.TextAlign align = pw.TextAlign.right,
  bool rtl = true,
}) =>
    pw.Text(
      s,
      textAlign: align,
      textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
      style: pw.TextStyle(
        fontSize: size,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: color,
      ),
    );

String _dmy(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day} / ${d.month} / ${d.year} م';
}

// ═════════════════════════════ سند القبض ═════════════════════════════
// المرحلة 20: أُعيد بناء السند بالكامل نصاً ورسماً حياً بدل صورة الخلفية
// الثابتة، فاسم المعهد وشعاره وعنوانه وأرقامه تأتي من الإعدادات وتتغير
// بتغيرها، وخط البيانات كبير مقروء متناسب مع العناوين ويتبع منزلق
// «خط سند القبض» في إعدادات خط الطباعة. الشكل كما في السند الورقي:
// إطار متقطع، شريط «سند قبض نقداً/شيك»، حقول الرقم والتاريخ والمبلغ
// والعملة، استلمت من الأخ، مبلغ وقدره، وذلك بمقابل، تاريخ الاستلام،
// المتبقي، وعلامة مائية خفيفة من الشعار.

/// بيانات المعهد التي تظهر في سند القبض، من إعدادات التطبيق.
class ReceiptInstituteData {
  final String name;
  final String nameEn;
  final String address;
  final String phones;
  final Uint8List? logoBytes;

  const ReceiptInstituteData({
    this.name = '',
    this.nameEn = '',
    this.address = '',
    this.phones = '',
    this.logoBytes,
  });
}

const double _w = 595.28; // A5 أفقي
const double _h = 419.53;
const PdfColor _ink = PdfColor.fromInt(0xFF1F2A6B);
const PdfColor _gold = PdfColor.fromInt(0xFFF5C242);
const PdfColor _fieldBg = PdfColor.fromInt(0xFFF4F6FC);

Future<Uint8List> buildReceiptPdf({
  required Payment payment,
  required String studentName,
  required double? remainingAfter,
  ReceiptInstituteData institute = const ReceiptInstituteData(),
  PrintFontSettings fonts = const PrintFontSettings(),
}) async {
  final doc = pw.Document(
      title: 'سند قبض رقم ${payment.receiptNo}', author: institute.name);
  final theme = await _theme();
  // شعار الإعدادات أولاً، وإلا شعار المعهد الافتراضي إن كان الاسم له،
  // حتى لا يظهر شعار معهد آخر بعد تغيير الاسم في الإعدادات.
  Uint8List? logo = institute.logoBytes;
  if (logo == null && institute.name.contains('سمارت')) {
    try {
      logo = (await rootBundle.load('assets/cert/cert_logo.png'))
          .buffer
          .asUint8List();
    } catch (_) {
      logo = null;
    }
  }
  final amount = fmtMoney(payment.amount);
  final cash = payment.method.contains('نقد');
  final check = payment.method.contains('شيك');
  final from =
      payment.receivedFrom.isNotEmpty ? payment.receivedFrom : studentName;
  final date = _dmyShort(payment.date);
  final s = fonts.receiptScale;

  pw.Widget at(double l, double t, double w, double h, pw.Widget child) =>
      pw.Positioned(
        left: l,
        top: t,
        child: pw.SizedBox(width: w, height: h, child: child),
      );

  /// نص يلتف ويصغر تلقائياً ليناسب صندوقه، فلا يُقصّ ولا يتداخل
  /// مهما طال الاسم أو المبلغ كتابة (20ب: بلا حد سطرين كان يقصّ
  /// السطر الثالث عند خط 130% لاسم طويل أو مبلغ كتابة طويل،
  /// والتصغير بالملاءمة يشمل كل الأسطر). وقيم الحقول البيضاوية
  /// سطر واحد يصغر ليناسب عرضه فلا يتجاوز صندوقه أبداً.
  pw.Widget fit(
    String text, {
    required double size,
    required double w,
    required double h,
    pw.TextAlign align = pw.TextAlign.right,
    pw.Alignment boxAlign = pw.Alignment.centerRight,
    PdfColor color = _ink,
    bool rtl = true,
    bool singleLine = false,
  }) {
    final style = pw.TextStyle(
      fontSize: size,
      height: 1.25,
      fontWeight: pw.FontWeight.bold,
      color: color,
    );
    return pw.SizedBox(
      width: w,
      height: h,
      child: pw.FittedBox(
        fit: pw.BoxFit.scaleDown,
        alignment: boxAlign,
        child: singleLine
            ? pw.Text(
                text,
                maxLines: 1,
                textAlign: align,
                textDirection:
                    rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
                style: style,
              )
            : pw.SizedBox(
                width: w,
                child: pw.Text(
                  text,
                  textAlign: align,
                  textDirection:
                      rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
                  style: style,
                ),
              ),
      ),
    );
  }

  /// حقل بيضاوي بعنوان يميناً وقيمة كبيرة بجانبه.
  pw.Widget pill(String label, String value,
      {double valueSize = 15, bool valueRtl = true}) {
    return pw.Container(
      decoration: pw.BoxDecoration(
        color: _fieldBg,
        border: pw.Border.all(color: _navy, width: 1.1),
        borderRadius: pw.BorderRadius.circular(16),
      ),
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: pw.Row(
        // فيزيائياً من اليسار: القيمة ثم العنوان، فيظهر العنوان يميناً.
        children: <pw.Widget>[
          pw.Expanded(
            child: fit(value,
                size: valueSize * s,
                // 20ب: كان العرض 62 ثابتاً أضيق من المساحة الفعلية
                // (~78-88) فيتجاوز مبلغ من 6 أرقام عند خط 130% صندوقه؛
                // الآن سطر واحد يصغر بالملاءمة داخل 76 كحد أقصى.
                w: 76,
                h: 24,
                align: pw.TextAlign.center,
                boxAlign: pw.Alignment.center,
                rtl: valueRtl,
                singleLine: true),
          ),
          const pw.SizedBox(width: 4),
          _t('$label :', size: 13.5, bold: true, color: _navy),
        ],
      ),
    );
  }

  /// سطر حقل: عنوان بيضاوي يميناً، قيمة كبيرة فوق خط منقط،
  /// ولاحقة بيضاوية يساراً إن وُجدت.
  pw.Widget fieldRow({
    required double top,
    required String label,
    required String value,
    String suffix = '',
    double valueSize = 17,
  }) {
    final labelW = 118.0;
    final suffixW = suffix.isEmpty ? 0.0 : 104.0;
    final valueW = _w - 56 - labelW - suffixW - 16;
    return pw.Positioned.fill(child: pw.Stack(children: <pw.Widget>[
      at(
        _w - 28 - labelW,
        top,
        labelW,
        34,
        pw.Container(
          alignment: pw.Alignment.center,
          decoration: pw.BoxDecoration(
            color: _fieldBg,
            border: pw.Border.all(color: _navy, width: 1.1),
            borderRadius: pw.BorderRadius.circular(17),
          ),
          child: fit(label,
              size: 14.5,
              w: labelW - 14,
              h: 26,
              align: pw.TextAlign.center,
              boxAlign: pw.Alignment.center,
              color: _navy),
        ),
      ),
      if (suffix.isNotEmpty)
        at(
          28,
          top,
          suffixW,
          34,
          pw.Container(
            alignment: pw.Alignment.center,
            decoration: pw.BoxDecoration(
              color: _fieldBg,
              border: pw.Border.all(color: _navy, width: 1.1),
              borderRadius: pw.BorderRadius.circular(17),
            ),
            child: fit(suffix,
                size: 14.5,
                w: suffixW - 14,
                h: 26,
                align: pw.TextAlign.center,
                boxAlign: pw.Alignment.center,
                color: _navy),
          ),
        ),
      // خط منقط تحت القيمة.
      at(
        28 + suffixW + 6,
        top + 31,
        valueW,
        2,
        pw.Container(
          decoration: const pw.BoxDecoration(
            border: pw.Border(
              bottom: pw.BorderSide(
                  color: _softNavy, width: 1, style: pw.BorderStyle.dashed),
            ),
          ),
        ),
      ),
      at(
        28 + suffixW + 10,
        top - 2,
        valueW - 8,
        36,
        fit(value, size: valueSize * s, w: valueW - 8, h: 36),
      ),
    ]));
  }

  pw.Widget methodPill(String label, bool selected) => pw.Container(
        width: 52,
        height: 30,
        alignment: pw.Alignment.center,
        decoration: pw.BoxDecoration(
          color: selected ? PdfColors.white : PdfColor.fromInt(0xFF46539E),
          border: pw.Border.all(
              color: selected ? _gold : PdfColors.white,
              width: selected ? 2.4 : 0.8),
          borderRadius: pw.BorderRadius.circular(15),
        ),
        child: _t(label,
            size: 13,
            bold: true,
            color: selected ? _navy : PdfColors.white,
            align: pw.TextAlign.center),
      );

  final hasAddress = institute.address.trim().isNotEmpty;
  final hasPhones = institute.phones.trim().isNotEmpty;

  doc.addPage(pw.Page(
    pageTheme: pw.PageTheme(
      pageFormat: const PdfPageFormat(_w, _h),
      margin: pw.EdgeInsets.zero,
      theme: theme,
      textDirection: pw.TextDirection.rtl,
    ),
    build: (ctx) => pw.SizedBox(
      width: _w,
      height: _h,
      child: pw.Stack(
        children: <pw.Widget>[
          // إطار متقطع حول السند.
          at(
            10,
            10,
            _w - 20,
            _h - 20,
            pw.Container(
              decoration: pw.BoxDecoration(
                border: pw.Border.all(
                    color: _navy, width: 1.2, style: pw.BorderStyle.dashed),
                borderRadius: pw.BorderRadius.circular(10),
              ),
            ),
          ),
          // علامة مائية خفيفة من الشعار في الوسط.
          if (logo != null)
            at(
              _w / 2 - 95,
              128,
              190,
              190,
              pw.Opacity(
                opacity: 0.08,
                child: pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.contain),
              ),
            ),
          // الترويسة: الشعار يميناً واسم المعهد وسطاً من الإعدادات.
          if (logo != null)
            at(
              _w - 104,
              18,
              76,
              62,
              pw.Image(pw.MemoryImage(logo), fit: pw.BoxFit.contain),
            ),
          at(
            108,
            16,
            _w - 216,
            34,
            fit(institute.name,
                size: 21,
                w: _w - 216,
                h: 34,
                align: pw.TextAlign.center,
                boxAlign: pw.Alignment.center,
                color: _navy),
          ),
          if (institute.nameEn.trim().isNotEmpty &&
              !(institute.nameEn.contains('Smart') &&
                  !institute.name.contains('سمارت')))
            at(
              108,
              50,
              _w - 216,
              24,
              fit(institute.nameEn.trim(),
                  size: 13,
                  w: _w - 216,
                  h: 24,
                  align: pw.TextAlign.center,
                  boxAlign: pw.Alignment.center,
                  color: _navy,
                  rtl: false),
            ),
          // شريط كحلي تحت الترويسة.
          at(
            28,
            82,
            _w - 56,
            7,
            pw.Container(
              decoration: pw.BoxDecoration(
                color: _navy,
                borderRadius: pw.BorderRadius.circular(4),
              ),
            ),
          ),
          // المبلغ والعملة يميناً.
          at(_w - 28 - 150, 98, 150, 32,
              pill('المبلغ', amount, valueSize: 16, valueRtl: false)),
          at(_w - 28 - 150, 136, 150, 32,
              pill('العملة', payment.currency, valueSize: 14)),
          // الرقم والتاريخ يساراً.
          at(28, 98, 150, 32,
              pill('الرقم', '${payment.receiptNo}',
                  valueSize: 16, valueRtl: false)),
          at(28, 136, 150, 32,
              pill('التاريخ', date, valueSize: 13.5, valueRtl: false)),
          // شريط سند قبض نقداً/شيك وسطاً.
          at(
            _w / 2 - 112,
            100,
            224,
            62,
            pw.Container(
              decoration: pw.BoxDecoration(
                color: _navy,
                borderRadius: pw.BorderRadius.circular(20),
              ),
              padding: const pw.EdgeInsets.symmetric(horizontal: 10),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                crossAxisAlignment: pw.CrossAxisAlignment.center,
                // فيزيائياً من اليسار: شيك، العنوان، نقداً.
                children: <pw.Widget>[
                  methodPill('شيك', check),
                  _t('سند قبض',
                      size: 23,
                      bold: true,
                      color: PdfColors.white,
                      align: pw.TextAlign.center),
                  methodPill('نقداً', cash),
                ],
              ),
            ),
          ),
          // حقول البيانات بخط كبير.
          fieldRow(
              top: 180, label: 'استلمت من الأخ', value: from, suffix: 'المحترم'),
          fieldRow(
            top: 224,
            label: 'مبلغ وقدره',
            value: amountWordsBody(payment.amount, payment.currency),
            suffix: 'فقط لا غير',
            valueSize: 16,
          ),
          fieldRow(
            top: 268,
            label: 'وذلك بمقابل',
            value: payment.purpose.isEmpty ? 'رسوم دراسية' : payment.purpose,
            valueSize: 16,
          ),
          // تاريخ الاستلام والمتبقي.
          at(28, 312, 196, 32,
              pill('تاريخ الاستلام', date, valueSize: 13.5, valueRtl: false)),
          at(
            _w - 28 - 170,
            312,
            170,
            32,
            pill('المتبقي',
                remainingAfter == null ? '—' : fmtMoney(remainingAfter),
                valueSize: 15, valueRtl: false),
          ),
          // التذييل: العنوان والأرقام من الإعدادات.
          if (hasAddress || hasPhones)
            at(
              28,
              _h - 58,
              _w - 56,
              34,
              pw.Row(
                // فيزيائياً من اليسار: الأرقام ثم العنوان يميناً.
                children: <pw.Widget>[
                  if (hasPhones)
                    pw.Expanded(
                      flex: hasAddress ? 4 : 1,
                      child: pw.Container(
                        height: 34,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: _navy,
                          borderRadius: pw.BorderRadius.circular(17),
                        ),
                        child: fit(institute.phones.trim(),
                            size: 14.5,
                            w: 200,
                            h: 26,
                            align: pw.TextAlign.center,
                            boxAlign: pw.Alignment.center,
                            color: PdfColors.white,
                            rtl: false),
                      ),
                    ),
                  if (hasAddress && hasPhones) const pw.SizedBox(width: 12),
                  if (hasAddress)
                    pw.Expanded(
                      flex: hasPhones ? 6 : 1,
                      child: pw.Container(
                        height: 34,
                        alignment: pw.Alignment.center,
                        decoration: pw.BoxDecoration(
                          color: _navy,
                          borderRadius: pw.BorderRadius.circular(17),
                        ),
                        child: fit(institute.address.trim(),
                            size: 14.5,
                            w: 295,
                            h: 26,
                            align: pw.TextAlign.center,
                            boxAlign: pw.Alignment.center,
                            color: PdfColors.white),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    ),
  ));
  return doc.save();
}

String _dmyShort(String iso) {
  final d = DateTime.tryParse(iso);
  if (d == null) return iso;
  return '${d.day}/${d.month}/${d.year} م';
}


// ═════════════════════════════ كشف حساب طالب ═════════════════════════════

Future<Uint8List> buildStudentStatementPdf({
  required String institute,
  required String studentName,
  required String cohortName,
  required String currency,
  required FeeSummary fee,
  required List<Payment> payments,
}) async {
  final doc = pw.Document();
  final theme = await _theme();

  pw.Widget c(String s, {bool head = false, bool bold = false}) => pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: pw.Center(
          child: _t(s,
              size: 10,
              bold: head || bold,
              color: head ? PdfColors.white : PdfColors.black,
              align: pw.TextAlign.center),
        ),
      );

  final rows = payments.reversed.toList();
  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(36, 32, 36, 32),
      theme: theme,
      textDirection: pw.TextDirection.rtl,
    ),
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    build: (ctx) => <pw.Widget>[
      pw.Center(child: _t(institute, size: 13, bold: true, color: _navy)),
      pw.SizedBox(height: 4),
      pw.Center(child: _t('كشف حساب رسوم الطالب', size: 18, bold: true, color: _navy)),
      pw.SizedBox(height: 8),
      _t('الطالب: $studentName', size: 12, bold: true),
      _t('الدفعة: $cohortName', size: 11),
      pw.SizedBox(height: 8),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.black, width: 0.8),
        children: <pw.TableRow>[
          // من اليمين: إجمالي الرسوم، الخصم، المستحق، المدفوع، المتبقي.
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: _navy),
            children: rtlPhysical(<pw.Widget>[
              c('إجمالي الرسوم', head: true),
              c('الخصم', head: true),
              c('المستحق', head: true),
              c('المدفوع', head: true),
              c('المتبقي', head: true),
            ]),
          ),
          pw.TableRow(
              children: rtlPhysical(<pw.Widget>[
            c(fmtMoney(fee.gross)),
            c(fmtMoney(fee.discount)),
            c(fmtMoney(fee.due), bold: true),
            c(fmtMoney(fee.paid), bold: true),
            c(fmtMoney(fee.remaining), bold: true),
          ])),
        ],
      ),
      pw.SizedBox(height: 4),
      _t('العملة: $currency', size: 9),
      pw.SizedBox(height: 12),
      _t('الدفعات المستلمة', size: 12, bold: true, color: _navy),
      pw.SizedBox(height: 4),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.black, width: 0.8),
        // عروض منطقية من اليمين: م، السند، التاريخ، المبلغ، الطريقة، البيان.
        columnWidths: rtlFlexWidths(const <double>[0.7, 1.2, 1.5, 1.5, 1.2, 3])
            .map((k, v) => MapEntry(k, pw.FlexColumnWidth(v))),
        children: <pw.TableRow>[
          pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(color: _navy),
            children: rtlPhysical(<pw.Widget>[
              c('م', head: true),
              c('رقم السند', head: true),
              c('التاريخ', head: true),
              c('المبلغ', head: true),
              c('الطريقة', head: true),
              c('البيان', head: true),
            ]),
          ),
          for (var i = 0; i < rows.length; i++)
            pw.TableRow(
                children: rtlPhysical(<pw.Widget>[
              c('${i + 1}'),
              c('${rows[i].receiptNo}'),
              c(_dmy(rows[i].date)),
              c(fmtMoney(rows[i].amount)),
              c(rows[i].method),
              c(rows[i].purpose),
            ])),
        ],
      ),
      pw.SizedBox(height: 14),
      _t(
        fee.settled
            ? 'الحالة: مسدَّد بالكامل'
            : 'الحالة: المتبقي ${fmtMoney(fee.remaining)} $currency',
        size: 11,
        bold: true,
        color: fee.settled ? PdfColors.green800 : PdfColors.red800,
      ),
    ],
  ));
  return doc.save();
}

// ═════════════════════════════ كشف رسوم الدفعة ═════════════════════════════

class FeeSheetRow {
  final int number;
  final String name;
  final FeeSummary fee;
  const FeeSheetRow(this.number, this.name, this.fee);
}

Future<Uint8List> buildCohortFeesPdf({
  required String institute,
  required String cohortName,
  required String currency,
  required List<FeeSheetRow> rows,
  bool debtorsOnly = false,
}) async {
  final doc = pw.Document();
  final theme = await _theme();

  pw.Widget c(String s, {bool head = false, bool bold = false, pw.Alignment? al}) =>
      pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
        child: pw.Align(
          alignment: al ?? pw.Alignment.center,
          child: _t(s,
              size: 10,
              bold: head || bold,
              color: head ? PdfColors.white : PdfColors.black,
              align: pw.TextAlign.center),
        ),
      );

  final list = debtorsOnly
      ? rows.where((r) => r.fee.hasFee && r.fee.remaining > 0).toList()
      : rows;
  double sum(double Function(FeeSummary) f) =>
      list.fold<double>(0, (a, r) => a + f(r.fee));

  String status(FeeSummary f) {
    if (!f.hasFee) return 'لم تُحدَّد الرسوم';
    if (f.remaining <= 0) return 'مسدَّد';
    if (f.paid > 0) return 'جزئي';
    return 'لم يسدّد';
  }

  doc.addPage(pw.MultiPage(
    pageTheme: pw.PageTheme(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 30),
      theme: theme,
      textDirection: pw.TextDirection.rtl,
    ),
    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
    build: (ctx) => <pw.Widget>[
      pw.Center(child: _t(institute, size: 13, bold: true, color: _navy)),
      pw.SizedBox(height: 4),
      pw.Center(
        child: _t(
          debtorsOnly ? 'كشف المتأخرين عن السداد — $cohortName' : 'كشف رسوم الدراسة — $cohortName',
          size: 17,
          bold: true,
          color: _navy,
        ),
      ),
      pw.SizedBox(height: 3),
      pw.Center(child: _t('العملة: $currency', size: 9)),
      pw.SizedBox(height: 10),
      pw.Table(
        border: pw.TableBorder.all(color: PdfColors.black, width: 0.8),
        defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
        // عروض منطقية من اليمين: م، الاسم، المستحق، المدفوع، المتبقي، الحالة.
        columnWidths:
            rtlFlexWidths(const <double>[0.7, 3.6, 1.6, 1.6, 1.6, 1.5])
                .map((k, v) => MapEntry(k, pw.FlexColumnWidth(v))),
        children: <pw.TableRow>[
          pw.TableRow(
            repeat: true,
            decoration: const pw.BoxDecoration(color: _navy),
            children: rtlPhysical(<pw.Widget>[
              c('م', head: true),
              c('اسم الطالب', head: true),
              c('المستحق', head: true),
              c('المدفوع', head: true),
              c('المتبقي', head: true),
              c('الحالة', head: true),
            ]),
          ),
          for (final r in list)
            pw.TableRow(
                children: rtlPhysical(<pw.Widget>[
              c('${r.number}'),
              c(r.name, al: pw.Alignment.centerRight),
              c(fmtMoney(r.fee.due)),
              c(fmtMoney(r.fee.paid)),
              c(r.fee.hasFee ? fmtMoney(r.fee.remaining) : '—', bold: true),
              c(status(r.fee)),
            ])),
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFDBE5F1)),
            children: rtlPhysical(<pw.Widget>[
              c(''),
              c('الإجمالي', bold: true),
              c(fmtMoney(sum((f) => f.due)), bold: true),
              c(fmtMoney(sum((f) => f.paid)), bold: true),
              c(fmtMoney(sum((f) => f.hasFee ? f.remaining : 0)), bold: true),
              c(''),
            ]),
          ),
        ],
      ),
    ],
  ));
  return doc.save();
}
