import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/adaptive.dart';
import '../core/app_state.dart';
import '../core/db.dart';
import '../core/export_utils.dart';
import '../core/fees.dart';
import '../core/fees_pdf.dart';
import '../core/models.dart';
import '../core/notify.dart';
import '../core/platform.dart';
import '../core/student_documents.dart';
import '../core/widgets.dart';
import 'certificate_template_screen.dart';
import 'grades_screen.dart' show GradeBand, defaultGradeBands;

/// تواصل ومشاركة من بطاقة الطالب (المرحلة 10):
/// نتيجة وتذكير قسط عبر واتساب بصياغة قابلة للتعديل،
/// ومشاركة كشف الدرجات والشهادة وآخر إيصال PDF.
/// لا يُرسل شيء دون ضغط المستخدم ومراجعة النص.

List<GradeBand> _bands(AppState app) {
  try {
    final raw = jsonDecode(app.settings['grade_scale'] ?? '');
    if (raw is List) {
      final list = raw
          .whereType<Map>()
          .map((e) => GradeBand('${e['label']}', (e['min'] as num).toDouble()))
          .toList();
      if (list.length == 5) return list;
    }
  } catch (_) {}
  return defaultGradeBands;
}

String _rating(double score, List<GradeBand> bands) {
  for (final b in bands) {
    if (score >= b.min) return b.label;
  }
  return 'راسب';
}

Future<Map<int, double>> _scores(BuildContext context, Student s) async {
  final app = AppScope.read(context);
  if (app.cohortId == null) return <int, double>{};
  final records = await AppDb.instance.gradeRecords(app.cohortId!);
  return <int, double>{
    for (final r in records)
      if (r['student_id'] == s.id)
        r['course_id'] as int: (r['score'] as num).toDouble(),
  };
}

Future<String?> _phone(BuildContext context, Student s) async {
  var phone = s.phone.trim();
  if (phone.isEmpty) {
    final v = await askText(context,
        title: 'رقم هاتف ${s.name}',
        label: 'رقم الواتساب أو الجوال (مثال: 777123456)');
    if (v == null || v.trim().isEmpty) return null;
    phone = v.trim();
  }
  return phone;
}

/// يعرض الرسالة قابلة للتعديل، ثم يفتح واتساب أو الرسائل النصية.
Future<void> _sendEditable(
    BuildContext context, Student s, String title, String initial) async {
  final phone = await _phone(context, s);
  if (phone == null || !context.mounted) return;
  final ctrl = TextEditingController(text: initial);
  final how = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 16 + MediaQuery.of(ctx).viewInsets.bottom),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(title,
                style:
                    const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('راجع النص وعدّله إن أردت، فلن يُرسل شيء إلا بضغطك.',
                style: TextStyle(fontSize: 12)),
            const SizedBox(height: 8),
            TextField(
              controller: ctrl,
              maxLines: 10,
              minLines: 4,
              decoration: const InputDecoration(border: OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () => Navigator.pop(ctx, 'wa'),
              icon: const Icon(Icons.chat_rounded),
              label: const Text('إرسال عبر واتساب'),
            ),
            if (!isDesktop)
              OutlinedButton.icon(
                onPressed: () => Navigator.pop(ctx, 'sms'),
                icon: const Icon(Icons.sms_outlined),
                label: const Text('إرسال رسالة نصية'),
              ),
          ],
        ),
      ),
    ),
  );
  if (how == null) return;
  final msg = ctrl.text.trim();
  if (msg.isEmpty) return;
  final ok =
      how == 'wa' ? await openWhatsApp(phone, msg) : await openSms(phone, msg);
  if (!ok && context.mounted) showSnack(context, 'تعذّر فتح التطبيق');
}

Future<void> sendStudentResult(BuildContext context, Student s) async {
  final app = AppScope.read(context);
  final scores = await _scores(context, s);
  if (!context.mounted) return;
  if (scores.isEmpty) {
    showSnack(context, 'لا درجات مرصودة لهذا الطالب بعد');
    return;
  }
  final bands = _bands(app);
  final msg = buildResultMessage(
    studentName: s.name,
    institute: app.instituteName,
    courseNames: app.courses.map((c) => c.name).toList(),
    scores: app.courses.map((c) => scores[c.id]).toList(),
    rating: (v) => _rating(v, bands),
  );
  await _sendEditable(context, s, 'إرسال نتيجة ${s.name}', msg);
}

Future<void> sendInstallmentReminder(BuildContext context, Student s) async {
  final app = AppScope.read(context);
  if (app.cohortId == null) return;
  final rows = await AppDb.instance.feeRows(app.cohortId!);
  if (!context.mounted) return;
  final fee = buildFeeSummaries(<Student>[s], rows, app.cohortFee)[s.id!];
  if (fee == null || !fee.hasFee) {
    showSnack(context, 'لا رسوم مسجلة لهذا الطالب');
    return;
  }
  if (fee.remaining <= 0) {
    showSnack(context, 'رسوم هذا الطالب مسددة كاملة');
    return;
  }
  final msg = buildReminderMessage(
      studentName: s.name,
      institute: app.instituteName,
      currency: app.currency,
      fee: fee);
  await _sendEditable(context, s, 'تذكير قسط ${s.name}', msg);
}

Future<void> _sharePdf(BuildContext context, Uint8List bytes, String name,
        String title, Student s) =>
    shareBytes(bytes, name, 'application/pdf', text: '$title — ${s.name}');

Future<void> shareStudentTranscript(BuildContext context, Student s) async {
  final app = AppScope.read(context);
  final scores = await _scores(context, s);
  if (!context.mounted) return;
  final bytes = await buildStudentTranscript(
    institute: app.instituteName,
    student: s,
    courses: app.courses,
    scores: scores,
    rating: (v) => _rating(v, _bands(app)),
    cohort: app.currentCohort?.name ?? '',
    registrar: app.settings['registrar_name'] ?? 'أ/ متعبة محمد فارع',
    trainer: app.settings['trainer_name'] ?? 'م/ أسامة محمد رامي',
    director: app.settings['director_name'] ?? 'أ/ نبيل عبدالرزاق القنبولي',
  );
  if (!context.mounted) return;
  await _sharePdf(context, bytes, 'transcript_${s.number}.pdf', 'كشف درجات', s);
}

Future<void> shareStudentCertificate(BuildContext context, Student s) async {
  // المرحلة 19: اختيار قالب الشهادة ثم الطباعة أو المشاركة من شاشته.
  await Navigator.of(context).push(AppRoute<void>(
      builder: (_) => CertificateTemplateScreen(student: s)));
}

Future<void> shareLastReceipt(BuildContext context, Student s) async {
  final app = AppScope.read(context);
  if (app.cohortId == null) return;
  final pays = await AppDb.instance.paymentsOf(s.id!);
  if (!context.mounted) return;
  if (pays.isEmpty) {
    showSnack(context, 'لا دفعات مسجلة لهذا الطالب بعد');
    return;
  }
  final payments = pays.map(Payment.fromMap).toList();
  final p = payments.last;
  final rows = await AppDb.instance.feeRows(app.cohortId!);
  if (!context.mounted) return;
  final fee = buildFeeSummaries(<Student>[s], rows, app.cohortFee)[s.id!];
  final upto =
      payments.where((x) => x.id <= p.id).fold<double>(0, (a, x) => a + x.amount);
  final bytes = await buildReceiptPdf(
    payment: p,
    studentName: s.name,
    remainingAfter: fee == null || !fee.hasFee ? null : fee.due - upto,
    institute: ReceiptInstituteData(
      name: app.instituteName,
      nameEn: app.instituteNameEn,
      address: app.instituteAddress,
      phones: app.institutePhones,
      logoBytes: await app.instituteLogoBytes(),
    ),
    fonts: app.printFontSettings,
  );
  if (!context.mounted) return;
  await _sharePdf(
      context, bytes, 'receipt_${p.receiptNo}.pdf', 'سند قبض رقم ${p.receiptNo}', s);
}
