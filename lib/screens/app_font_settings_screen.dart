import 'package:flutter/material.dart';

import '../core/app_font.dart';
import '../core/app_state.dart';
import '../core/widgets.dart';

/// المرحلة 21: إعداد خط التطبيق نفسه — نوع الخط وحجم خط الواجهة
/// وسماكته، بمعاينة حية وتطبيق فوري على كل الشاشات دون إعادة
/// تشغيل. يُحفظ في settings فيدخل النسخ الاحتياطي والمزامنة،
/// ومنفصل عن إعدادات خط الطباعة فلا يؤثر في الأوراق المطبوعة.
class AppFontSettingsScreen extends StatefulWidget {
  const AppFontSettingsScreen({super.key});

  @override
  State<AppFontSettingsScreen> createState() =>
      _AppFontSettingsScreenState();
}

class _AppFontSettingsScreenState extends State<AppFontSettingsScreen> {
  AppFontSettings? _v;

  AppFontSettings get v => _v ??= AppScope.read(context).appFontSettings;

  Future<void> _save(AppFontSettings next) async {
    setState(() => _v = next);
    await AppScope.read(context).setAppFontSettings(next);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('خط التطبيق')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: <Widget>[
          const SectionTitle('معاينة حية'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('مساعد مدرس دبلوم الحاسوب',
                    style: TextStyle(
                        fontFamily: v.fontFamily,
                        fontSize: 19 * v.scale,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Text(
                    'طالب: وائل حسن علي علي عقلان — الدفعة الأولى، '
                    'حضور اليوم 100%، والمعدل 97.5 بتقدير ممتاز.',
                    style: TextStyle(
                        fontFamily: v.fontFamily,
                        fontSize: 15 * v.scale,
                        fontWeight:
                            v.boldBody ? FontWeight.w600 : FontWeight.w400)),
                const SizedBox(height: 6),
                Text('أرقام وحروف: 0123456789 — Abc — صح / خطأ / اختر',
                    style: TextStyle(
                        fontFamily: v.fontFamily,
                        fontSize: 13 * v.scale,
                        color: cs.onSurfaceVariant)),
              ],
            ),
          ),
          const SectionTitle('نوع الخط'),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (final f in AppFontSettings.families) ...<Widget>[
                  RadioListTile<String>(
                    value: f.$1,
                    groupValue: v.familyId,
                    onChanged: (id) {
                      if (id != null) _save(v.copyWith(familyId: id));
                    },
                    title: Text(f.$2),
                    subtitle: Text('معاينة: بسم الله الرحمن الرحيم 123',
                        style: TextStyle(fontFamily: f.$3, fontSize: 15)),
                  ),
                  if (f != AppFontSettings.families.last)
                    const Divider(height: 1),
                ],
              ],
            ),
          ),
          const SectionTitle('حجم خط الواجهة'),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    for (final (label, scale) in <(String, double)>[
                      ('صغير', 0.9),
                      ('متوسط', 1.0),
                      ('كبير', 1.15),
                    ])
                      ChoiceChip(
                        label: Text(label),
                        selected: (v.scale - scale).abs() < 0.001,
                        onSelected: (_) => _save(v.copyWith(scale: scale)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    const Expanded(
                        child: Text('الحجم',
                            style: TextStyle(
                                fontSize: 15, fontWeight: FontWeight.w700))),
                    Text('${(v.scale * 100).round()}%',
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                  ],
                ),
                Slider(
                  value: v.scale,
                  min: AppFontSettings.scaleMin,
                  max: AppFontSettings.scaleMax,
                  divisions: 8,
                  label: '${(v.scale * 100).round()}%',
                  onChanged: (x) => setState(() => _v = v.copyWith(scale: x)),
                  onChangeEnd: (x) => _save(v.copyWith(scale: x)),
                ),
                Text(
                    'يطبَّق فوراً على كل الشاشات دون إعادة تشغيل، '
                    'وبحد أعلى آمن حتى لا يتداخل النص في الرئيسية '
                    'وبطاقات الطلاب والقوائم.',
                    style:
                        TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                const Divider(height: 24),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('متن أسمك'),
                  subtitle: const Text('يرفع سماكة نصوص الواجهة درجة واحدة'),
                  value: v.boldBody,
                  onChanged: (b) => _save(v.copyWith(boldBody: b)),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => _save(const AppFontSettings()),
            icon: const Icon(Icons.restart_alt_rounded),
            label: const Text('استعادة الافتراضي (Cairo — 100%)'),
          ),
          const SizedBox(height: 12),
          Text(
              'هذا الإعداد لخط شاشات التطبيق فقط؛ خطوط الأوراق المطبوعة '
              '(الكوز والاختبار والمراجعة والشهادة والسند) من «إعدادات '
              'خط الطباعة» وتبقى كما هي.',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
        ],
      ),
    );
  }
}
