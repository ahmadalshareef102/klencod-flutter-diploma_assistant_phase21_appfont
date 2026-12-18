import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/adaptive.dart';
import '../core/app_state.dart';
import '../core/certificate_templates.dart';
import '../core/db.dart';
import '../core/export_utils.dart';
import '../core/models.dart';
import '../core/print_settings.dart';
import '../core/theme.dart';
import '../core/utils.dart';
import '../core/widgets.dart';

/// المرحلة 19: اختيار قالب شهادة الطالب (7 قوالب) بأسلوب قوالب
/// بطاقة الهوية: معاينة حية ببيانات الطالب، اختيار ومعاينة كاملة،
/// وطباعة أو مشاركة شهادة طالب واحد أو شهادات الدفعة كلها.
/// لا تُصدر الشهادة قبل رصد درجات جميع المواد، ومخفية في وضع
/// عرض الطالب، وقفل الرقم السري يغطيها كغيرها.
class CertificateTemplateScreen extends StatefulWidget {
  /// طالب واحد، أو null لشهادات الدفعة كلها.
  final Student? student;
  const CertificateTemplateScreen({super.key, this.student});

  @override
  State<CertificateTemplateScreen> createState() =>
      _CertificateTemplateScreenState();
}

class _CertificateTemplateScreenState
    extends State<CertificateTemplateScreen> {
  int _selected = 1;
  bool _busy = false;
  bool _loaded = false;

  /// درجات كل طالب: studentId -> (courseId -> score)
  Map<int, Map<int, double>> _scores = <int, Map<int, double>>{};

  @override
  void initState() {
    super.initState();
    final saved = int.tryParse(
        AppScope.read(context).settings['certificate_template'] ?? '');
    if (saved != null && saved >= 1 && saved <= certificateTemplateCount) {
      _selected = saved;
    }
    _load();
  }

  Future<void> _load() async {
    final app = AppScope.read(context);
    if (app.cohortId != null) {
      final records = await AppDb.instance.gradeRecords(app.cohortId!);
      final map = <int, Map<int, double>>{};
      for (final r in records) {
        map.putIfAbsent(r['student_id'] as int, () => <int, double>{})[
            r['course_id'] as int] = (r['score'] as num).toDouble();
      }
      _scores = map;
    }
    if (mounted) setState(() => _loaded = true);
  }

  bool _complete(AppState app, Student s) {
    final scores = _scores[s.id] ?? const <int, double>{};
    return app.courses.isNotEmpty &&
        app.courses.every((c) => scores.containsKey(c.id));
  }

  double? _average(AppState app, Student s) {
    if (!_complete(app, s)) return null;
    final scores = _scores[s.id]!;
    final total =
        app.courses.fold<double>(0, (a, c) => a + (scores[c.id] ?? 0));
    return total / app.courses.length;
  }

  String _rating(AppState app, double score) {
    var bands = const <(String, double)>[
      ('ممتاز', 90),
      ('جيد جداً', 80),
      ('جيد', 70),
      ('مقبول', 60),
      ('راسب', 0),
    ];
    try {
      final raw = jsonDecode(app.settings['grade_scale'] ?? '');
      if (raw is List && raw.length == 5) {
        bands = <(String, double)>[
          for (final e in raw.whereType<Map>())
            ('${e['label']}', (e['min'] as num).toDouble()),
        ];
      }
    } catch (_) {}
    for (final b in bands) {
      if (score >= b.$2) return b.$1;
    }
    return 'راسب';
  }

  Student get _previewStudent {
    final app = AppScope.read(context);
    if (widget.student != null) return widget.student!;
    for (final s in app.students) {
      if (_complete(app, s)) return s;
    }
    return app.students.isNotEmpty
        ? app.students.first
        : const Student(cohortId: 0, number: 1, name: 'اسم الطالب');
  }

  Future<Uint8List?> _bytesOf(String? path) async {
    if (path == null || path.isEmpty) return null;
    final f = File(path);
    if (!await f.exists()) return null;
    try {
      return await f.readAsBytes();
    } catch (_) {
      return null;
    }
  }

  CertificateData _data(AppState app, Student s, Uint8List? logo) {
    final co = app.currentCohort;
    final isCourse = co?.isCourse ?? false;
    final firstName = app.courses.isEmpty ? '' : app.courses.first.name;
    final dates = app.courses
        .map((c) => c.startDate)
        .whereType<String>()
        .where((e) => e.isNotEmpty)
        .toList()
      ..sort();
    final ends = app.courses
        .map((c) => c.endDate)
        .whereType<String>()
        .where((e) => e.isNotEmpty)
        .toList()
      ..sort();
    final now = DateTime.now();
    final issue =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    final avg = _average(app, s);
    final prefix = app.settings['certificate_prefix'] ?? '';
    return CertificateData(
      institute: app.instituteName,
      instituteEn: app.settings['institute_en'] ??
          'Smart Skills Institute For Trining and Qualification',
      licenseText: app.settings['license_text'] ??
          'مرخص من وزارة التربية والتعليم والبحث العلمي برقم ( غ غ .. 47 - 22 - 0 )',
      logoBytes: logo,
      logoPath: app.instituteLogoPath,
      student: s,
      cohortName: co?.name ?? '',
      department: co?.department ?? '',
      programAr: (co?.programAr.isNotEmpty ?? false)
          ? co!.programAr
          : (isCourse
              ? firstName
              : (app.settings['diploma_name_ar'] ??
                  'دبلوم حاسوب - برامج تطبيقية')),
      programEn: (co?.programEn.isNotEmpty ?? false)
          ? co!.programEn
          : (isCourse
              ? firstName
              : (app.settings['diploma_name'] ??
                  'Computer Diploma - Application Programs')),
      isCourse: isCourse,
      average: avg,
      grade: avg == null ? '—' : _rating(app, avg),
      registration: prefix.isEmpty
          ? '${co?.id ?? 1}${s.number.toString().padLeft(4, '0')}'
          : '$prefix-${s.number.toString().padLeft(4, '0')}',
      startDate: dates.isEmpty ? '' : dates.first,
      endDate: ends.isEmpty ? '' : ends.last,
      issueDate: issue,
      trainingHours: app.courses.fold<int>(0, (a, c) => a + c.hours),
      registrar: app.settings['registrar_name'] ?? 'أ/ متعبة محمد فارع',
      trainer: (co?.trainer.isNotEmpty ?? false)
          ? co!.trainer
          : (app.settings['trainer_name'] ?? 'م/ أسامة محمد رامي'),
      director: app.settings['director_name'] ?? 'أ/ نبيل عبدالرزاق القنبولي',
      signTitle: (co?.signTitle.isNotEmpty ?? false)
          ? co!.signTitle
          : (isCourse
              ? 'مدرب الدورة'
              : 'قسم ${co?.department ?? ''}'.trim()),
      fontScale:
          PrintFontSettings.fromSettings(app.settings).certificateScale,
    );
  }

  Future<void> _confirm({required bool print}) async {
    final app = AppScope.read(context);
    if (app.studentMode || _busy || !_loaded) return;
    final single = widget.student;
    final List<Student> targets;
    if (single != null) {
      if (!_complete(app, single)) {
        showSnack(context, 'لا يمكن إصدار الشهادة قبل رصد درجات جميع المواد');
        return;
      }
      targets = <Student>[single];
    } else {
      targets = app.students.where((s) => _complete(app, s)).toList();
      if (targets.isEmpty) {
        showSnack(context,
            'لا طالب مكتمل الدرجات بعد؛ الشهادة لا تصدر قبل رصد جميع المواد');
        return;
      }
    }
    setState(() => _busy = true);
    try {
      await app.setSettingValue('certificate_template', '$_selected');
      final logo = await _bytesOf(app.instituteLogoPath);
      final items = <CertificateData>[
        for (final s in targets) _data(app, s, logo),
      ];
      final bytes = items.length == 1
          ? await buildCertificatePdf(_selected, items.first)
          : await buildCertificatesPdf(_selected, items);
      final name = single != null
          ? 'certificate_${single.number}_${fileStamp()}.pdf'
          : 'certificates_${fileStamp()}.pdf';
      if (print) {
        await printPdfBytes(bytes, name);
      } else {
        await shareBytes(bytes, name, 'application/pdf',
            text: single != null
                ? 'شهادة ${single.name}'
                : 'شهادات ${app.currentCohort?.name ?? ''}');
      }
      final skipped = single == null ? app.students.length - targets.length : 0;
      if (skipped > 0 && mounted) {
        showSnack(context,
            'صدرت ${targets.length} شهادة، وتخطّيت $skipped طالباً لم تكتمل درجاتهم');
      }
    } catch (e) {
      if (mounted) showSnack(context, 'تعذّر إنشاء الشهادة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _preview(int template) {
    final app = AppScope.read(context);
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
            'معاينة القالب $template — ${certificateTemplateNames[template - 1]}',
            textAlign: TextAlign.center),
        content: SizedBox(
          width: 640,
          child: CertificatePreview(
            template: template,
            data: _data(app, _previewStudent, null),
            logoPath: app.instituteLogoPath,
          ),
        ),
        actions: <Widget>[
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إغلاق')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    if (app.studentMode) {
      return Scaffold(
        appBar: AppBar(title: const Text('الشهادات')),
        body: const EmptyState(
          icon: Icons.lock_rounded,
          title: 'مخفية في وضع عرض الطالب',
          message: 'اخرج من وضع عرض الطالب بالرقم السري لعرض الشهادات.',
        ),
      );
    }
    final single = widget.student;
    final incompleteSingle =
        _loaded && single != null && !_complete(app, single);
    final readyCount =
        app.students.where((s) => _complete(app, s)).length;
    return Scaffold(
      appBar: AppBar(
          title: Text(single != null
              ? 'شهادة ${single.name}'
              : 'شهادات الدفعة')),
      body: Column(
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                'اختر قالب الشهادة\nاضغط مرة واحدة لاختيار قالب، واضغط مرة أخرى أو مطولاً للمعاينة.'
                '${single == null ? '\nالمكتملون الدرجات: $readyCount من ${app.students.length}، ومن لم تكتمل درجاته يُتخطى.' : ''}'
                '${incompleteSingle ? '\nلا يمكن إصدار الشهادة قبل رصد درجات جميع المواد.' : ''}',
                style: const TextStyle(fontSize: 13, height: 1.6),
              ),
            ),
          ),
          Expanded(
            child: !_loaded
                ? const Center(child: CircularProgressIndicator())
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 1.18,
                    ),
                    itemCount: certificateTemplateCount,
                    itemBuilder: (_, i) {
                      final template = i + 1;
                      final chosen = template == _selected;
                      return GestureDetector(
                        onTap: () {
                          if (chosen) {
                            _preview(template);
                          } else {
                            setState(() => _selected = template);
                          }
                        },
                        onLongPress: () => _preview(template),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerLow,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: chosen
                                  ? AppColors.primary
                                  : Theme.of(context)
                                      .colorScheme
                                      .outlineVariant,
                              width: chosen ? 2.4 : 1,
                            ),
                          ),
                          child: Column(
                            children: <Widget>[
                              Expanded(
                                child: Center(
                                  child: CertificatePreview(
                                    template: template,
                                    data: _data(app, _previewStudent, null),
                                    logoPath: app.instituteLogoPath,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  if (chosen)
                                    const Icon(Icons.check_circle_rounded,
                                        size: 16, color: AppColors.primary),
                                  if (chosen) const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                        'قالب $template — ${certificateTemplateNames[template - 1]}',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12.5)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _busy ? null : () => Navigator.pop(context),
                      child: const Text('إلغاء'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy || incompleteSingle
                          ? null
                          : () => _confirm(print: false),
                      icon: const Icon(Icons.ios_share_rounded, size: 18),
                      label: const Text('مشاركة'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton.icon(
                      onPressed: _busy || incompleteSingle
                          ? null
                          : () => _confirm(print: true),
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.print_rounded, size: 18),
                      label: const Text('موافق — طباعة'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// معاينة شهادة على الشاشة بألوان القالب نفسه في PDF.
class CertificatePreview extends StatelessWidget {
  final int template;
  final CertificateData data;
  final String? logoPath;

  const CertificatePreview({
    super.key,
    required this.template,
    required this.data,
    this.logoPath,
  });

  (Color, Color, Color) get _colors {
    switch (template) {
      case 3:
        return (Colors.white, const Color(0xFF1E3A5F),
            const Color(0xFFC99A2C));
      case 4:
        return (const Color(0xFFF4FBF7), const Color(0xFF0B6B4F),
            const Color(0xFFC99A2C));
      case 5:
        return (const Color(0xFFFFF8F3), const Color(0xFF6D1220),
            const Color(0xFFC99A2C));
      case 6:
        return (Colors.white, const Color(0xFF2563EB),
            const Color(0xFF94A3B8));
      case 7:
        return (const Color(0xFFFFFBEB), const Color(0xFF0F766E),
            const Color(0xFFB45309));
      default:
        return (const Color(0xFFFFFDF5), const Color(0xFF8A6D1F),
            const Color(0xFFC99A2C));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (template <= 1) {
      // النموذج الأصلي بخلفية المعهد المرفقة نفسها.
      return AspectRatio(
        aspectRatio: 841.89 / 595.28,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              Image.asset(
                data.isCourse
                    ? 'assets/cert/course_bg.jpg'
                    : 'assets/cert/cert_bg.jpg',
                fit: BoxFit.fill,
              ),
              Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(data.student.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final (bg, primary, accent) = _colors;
    final fem = data.student.gender == 'f';
    final avg = data.average == null
        ? '—'
        : data.average!.toStringAsFixed(2);
    return AspectRatio(
      aspectRatio: 841.89 / 595.28,
      child: FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: 842,
          height: 595,
          child: Container(
            color: bg,
            child: Stack(
              children: <Widget>[
                Positioned.fill(
                  child: Container(
                    margin: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                        border: Border.all(color: accent, width: 3)),
                  ),
                ),
                Positioned.fill(
                  child: Container(
                    margin: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                        border: Border.all(color: primary, width: 1)),
                  ),
                ),
                if (template == 3) ...<Widget>[
                  Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: Container(height: 26, color: primary)),
                  Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(height: 26, color: primary)),
                ],
                if (template == 6)
                  Positioned(
                      right: 0,
                      top: 90,
                      bottom: 90,
                      child: Container(width: 8, color: primary)),
                Padding(
                  padding: const EdgeInsets.fromLTRB(70, 44, 70, 36),
                  child: Column(
                    children: <Widget>[
                      if (logoPath != null &&
                          File(logoPath!).existsSync())
                        Image.file(File(logoPath!),
                            width: 64, height: 64, fit: BoxFit.contain),
                      Text(data.institute,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 25,
                              fontWeight: FontWeight.w800,
                              color: primary)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 36, vertical: 6),
                        decoration: BoxDecoration(
                            color: primary,
                            borderRadius: BorderRadius.circular(22)),
                        child: Text(
                            data.isCourse ? 'شهادة إتمام دورة' : 'شهادة دبلوم',
                            style: const TextStyle(
                                fontSize: 27,
                                fontWeight: FontWeight.w800,
                                color: Colors.white)),
                      ),
                      const SizedBox(height: 14),
                      Text(fem ? 'نشهد بأن الطالبة' : 'نشهد بأن الطالب',
                          style: const TextStyle(fontSize: 19)),
                      Text(data.student.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w800,
                              color: primary)),
                      Container(width: 340, height: 2, color: accent),
                      const SizedBox(height: 12),
                      Text(
                        '${fem ? 'قد أكملت' : 'قد أكمل'} بنجاح ${data.isCourse && !data.programAr.startsWith('دورة') ? 'دورة ' : ''}${data.programAr}'
                        '${data.cohortName.isEmpty ? '' : ' — ${data.cohortName}'}'
                        '، بعدد ${data.trainingHours} ساعة تدريبية، '
                        'بتقدير عام (${data.grade}) وبمعدل عام ($avg%).',
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20, height: 1.5),
                      ),
                      const Spacer(),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          _sig('المسجل', data.registrar, primary, accent),
                          Container(
                            width: 92,
                            height: 92,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(color: accent, width: 2),
                            ),
                            child: Text('ختم\nالمعهد',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: primary)),
                          ),
                          _sig(data.signTitle, data.trainer, primary, accent),
                          _sig('مدير المعهد', data.director, primary, accent),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sig(String title, String name, Color primary, Color accent) =>
      SizedBox(
        width: 180,
        child: Column(
          children: <Widget>[
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: primary)),
            const SizedBox(height: 30),
            Container(height: 1, color: accent),
            const SizedBox(height: 5),
            Text(name.isEmpty ? '—' : name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 15)),
          ],
        ),
      );
}
