import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/print_settings.dart';
import '../core/widgets.dart';

/// المرحلة 18: إعدادات خط الطباعة — حجم خط الكوز والاختبار والمراجعة والسند
/// وتباعد الأسطر وسماكة المتن، مع معاينة حية قبل الطباعة.
/// تُحفظ في settings فتدخل النسخ الاحتياطي والمزامنة.
class PrintSettingsScreen extends StatefulWidget {
  const PrintSettingsScreen({super.key});

  @override
  State<PrintSettingsScreen> createState() => _PrintSettingsScreenState();
}

class _PrintSettingsScreenState extends State<PrintSettingsScreen> {
  PrintFontSettings? _v;

  PrintFontSettings get v => _v ??= AppScope.read(context).printFontSettings;

  Future<void> _save(PrintFontSettings next) async {
    setState(() => _v = next);
    await AppScope.read(context).setPrintFontSettings(next);
  }

  Widget _slider({
    required String title,
    required String subtitle,
    required double value,
    required double min,
    required double max,
    required String Function(double) label,
    required PrintFontSettings Function(double) apply,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 15, fontWeight: FontWeight.w700)),
            ),
            Text(label(value),
                style: const TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        Text(subtitle,
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 12.5)),
        Slider(
          value: value,
          min: min,
          max: max,
          divisions: ((max - min) * 20).round(),
          label: label(value),
          onChanged: (x) => setState(() => _v = apply(x)),
          onChangeEnd: (x) => _save(apply(x)),
        ),
      ],
    );
  }

  Widget _presets() {
    Widget chip(String text, PrintFontSettings p) => ChoiceChip(
          label: Text(text),
          selected: v.quizScale == p.quizScale &&
              v.examScale == p.examScale &&
              v.reviewScale == p.reviewScale &&
              v.certificateScale == p.certificateScale &&
              v.receiptScale == p.receiptScale,
          onSelected: (_) => _save(p.copyWith(
              lineHeight: v.lineHeight, boldBody: v.boldBody)),
        );
    return Wrap(
      spacing: 8,
      children: <Widget>[
        chip('صغير', const PrintFontSettings(
            quizScale: 0.80, examScale: 0.90, reviewScale: 0.90, certificateScale: 0.90, receiptScale: 0.90)),
        chip('متوسط (الافتراضي)', const PrintFontSettings()),
        chip('كبير', const PrintFontSettings(
            quizScale: 1.05, examScale: 1.10, reviewScale: 1.10, certificateScale: 1.10, receiptScale: 1.15)),
      ],
    );
  }

  Widget _preview() {
    final cs = Theme.of(context).colorScheme;
    Widget option(String text) => Expanded(
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: <Widget>[
                Icon(Icons.circle_outlined, size: 15 * v.quizScale + 4),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(text,
                      style: TextStyle(
                        fontSize: 14 * v.quizScale,
                        height: v.lineHeight,
                        fontWeight:
                            v.boldBody ? FontWeight.w700 : FontWeight.w400,
                      )),
                ),
              ],
            ),
          ),
        );
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text('معاينة قبل الطباعة',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('الأحجام نسبية كما ستظهر في الورقة المطبوعة تقريباً.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
          const Divider(height: 22),
          Text('كوز قصير — ما وظيفة نظام التشغيل؟',
              style: TextStyle(
                  fontSize: 16 * v.quizScale,
                  height: v.lineHeight,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          Row(children: <Widget>[
            option('أ) إدارة موارد الحاسوب'),
            option('ب) طباعة الأوراق'),
          ]),
          const SizedBox(height: 6),
          Row(children: <Widget>[
            option('ج) حذف البرامج'),
            option('د) إطفاء الشاشة'),
          ]),
          const Divider(height: 22),
          Text('ورقة اختبار — اختر الإجابة الصحيحة مما يلي:',
              style: TextStyle(
                  fontSize: 16 * v.examScale, height: v.lineHeight)),
          const SizedBox(height: 6),
          Text('سند قبض — استلمت من الأخ: وائل حسن علي عقلان',
              style: TextStyle(
                  fontSize: 16 * v.receiptScale,
                  height: v.lineHeight,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text('ورقة مراجعة — إجابتك صحيحة، الدرجة 1/1',
              style: TextStyle(
                  fontSize: 14 * v.reviewScale,
                  height: v.lineHeight,
                  fontWeight: v.boldBody ? FontWeight.w700 : FontWeight.w400)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.studentMode) {
      return Scaffold(
        appBar: AppBar(title: const Text('إعدادات خط الطباعة')),
        body: const EmptyState(
          icon: Icons.lock_outline,
          title: 'وضع عرض الطالب',
          message: 'إعدادات الطباعة مخفية في وضع عرض الطالب.',
        ),
      );
    }
    String pct(double x) => '${(x * 100).round()}%';
    return Scaffold(
      appBar: AppBar(title: const Text('إعدادات خط الطباعة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: <Widget>[
          _preview(),
          const SectionTitle('أحجام جاهزة'),
          AppCard(child: _presets()),
          const SectionTitle('حجم الخط'),
          AppCard(
            child: Column(
              children: <Widget>[
                _slider(
                  title: 'خط الكوز القصير',
                  subtitle:
                      'الأسئلة والخيارات في ورقة ربع A4. الافتراضي 90% أصغر من السابق، ومواضع الفقاعات والباركود ثابتة لا تتغير.',
                  value: v.quizScale,
                  min: PrintFontSettings.quizMin,
                  max: PrintFontSettings.quizMax,
                  label: pct,
                  apply: (x) => v.copyWith(quizScale: x),
                ),
                const Divider(height: 8),
                _slider(
                  title: 'خط ورقة الاختبار',
                  subtitle: 'الأسئلة والخيارات ونموذج الإجابة.',
                  value: v.examScale,
                  min: PrintFontSettings.examMin,
                  max: PrintFontSettings.examMax,
                  label: pct,
                  apply: (x) => v.copyWith(examScale: x),
                ),
                const Divider(height: 8),
                _slider(
                  title: 'خط ورقة المراجعة',
                  subtitle: 'جدول مراجعة أسئلة الطالب وإجاباته.',
                  value: v.reviewScale,
                  min: PrintFontSettings.reviewMin,
                  max: PrintFontSettings.reviewMax,
                  label: pct,
                  apply: (x) => v.copyWith(reviewScale: x),
                ),
                const Divider(height: 8),
                _slider(
                  title: 'خط الشهادة',
                  subtitle: 'قوالب الشهادات الجديدة. النموذج الأصلي للمعهد بخلفيته الثابتة لا يتغير.',
                  value: v.certificateScale,
                  min: PrintFontSettings.certificateMin,
                  max: PrintFontSettings.certificateMax,
                  label: pct,
                  apply: (x) => v.copyWith(certificateScale: x),
                ),
                const Divider(height: 8),
                _slider(
                  title: 'خط سند القبض',
                  subtitle:
                      'بيانات السند: الاسم والمبلغ كتابة والبيان. الافتراضي أكبر من السابق، واسم المعهد وشعاره وعنوانه وأرقامه تأتي من الإعدادات.',
                  value: v.receiptScale,
                  min: PrintFontSettings.receiptMin,
                  max: PrintFontSettings.receiptMax,
                  label: pct,
                  apply: (x) => v.copyWith(receiptScale: x),
                ),
              ],
            ),
          ),
          const SectionTitle('التباعد والسماكة'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _slider(
                  title: 'تباعد الأسطر',
                  subtitle: 'في الأوراق الثلاث. الأكبر أوضح لكنه يطيل الورقة.',
                  value: v.lineHeight,
                  min: PrintFontSettings.lineMin,
                  max: PrintFontSettings.lineMax,
                  label: (x) => x.toStringAsFixed(2),
                  apply: (x) => v.copyWith(lineHeight: x),
                ),
                const Divider(height: 8),
                const Text('سماكة خط المتن (Cairo)',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text('لخيارات الكوز ومتن المراجعة. الخط المتاح في التطبيق هو Cairo بوزنيه العادي والعريض.',
                    style: TextStyle(
                        color:
                            Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12.5)),
                const SizedBox(height: 8),
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const <ButtonSegment<bool>>[
                    ButtonSegment<bool>(value: false, label: Text('عادي')),
                    ButtonSegment<bool>(value: true, label: Text('عريض')),
                  ],
                  selected: <bool>{v.boldBody},
                  onSelectionChanged: (s) =>
                      _save(v.copyWith(boldBody: s.first)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => _save(const PrintFontSettings()),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('استعادة الأحجام الافتراضية'),
          ),
          const SizedBox(height: 8),
          const Text(
            'تُحفظ الإعدادات فوراً وتدخل النسخ الاحتياطي والمزامنة، وتظهر في معاينة الطباعة عند طباعة أي ورقة. النص الطويل يصغر تلقائياً ليناسب خليته دون قص عند كل الأحجام.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
