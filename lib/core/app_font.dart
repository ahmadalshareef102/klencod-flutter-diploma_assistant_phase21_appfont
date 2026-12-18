/// إعداد خط التطبيق نفسه (المرحلة 21): نوع الخط وحجم خط الواجهة
/// وسماكته. يُحفظ في جدول settings فيدخل النسخ الاحتياطي والمزامنة
/// تلقائياً، ولا تغيير في مخطط قاعدة البيانات. منفصل تماماً عن
/// إعدادات خط الطباعة (المراحل 18-20) فلا يؤثر في الأوراق المطبوعة
/// ولا في قراءة تظليل الكوز.
class AppFontSettings {
  /// معرّف الخط: cairo | kufi | naskh | mohammad | system.
  final String familyId;

  /// نسبة حجم خط الواجهة من الحجم الأساسي.
  final double scale;

  /// سماكة متن الواجهة: false عادي، true أسمك.
  final bool boldBody;

  const AppFontSettings({
    this.familyId = 'cairo',
    this.scale = 1.0,
    this.boldBody = false,
  });

  static const double scaleMin = 0.85;
  static const double scaleMax = 1.25;

  /// الخطوط المتاحة: Cairo الأصلي في التطبيق، وNoto Kufi Arabic
  /// وNoto Naskh Arabic (خطان عربيان مفتوحان برخصة OFL)، وMohammad
  /// Bold خط المستخدم المعتمد، وخط الجهاز الافتراضي.
  static const List<(String, String, String?)> families =
      <(String, String, String?)>[
    ('cairo', 'Cairo — الافتراضي', 'Cairo'),
    ('kufi', 'Noto Kufi Arabic — كوفي', 'NotoKufiArabic'),
    ('naskh', 'Noto Naskh Arabic — نسخ', 'NotoNaskhArabic'),
    ('mohammad', 'Mohammad Bold — خطك المعتمد', 'MohammadBold'),
    ('system', 'خط الجهاز الافتراضي', null),
  ];

  static bool isKnownFamily(String id) =>
      families.any((f) => f.$1 == id);

  /// اسم عائلة الخط في Flutter، أو null لخط الجهاز.
  String? get fontFamily {
    for (final f in families) {
      if (f.$1 == familyId) return f.$3;
    }
    return 'Cairo';
  }

  String get familyLabel {
    for (final f in families) {
      if (f.$1 == familyId) return f.$2;
    }
    return families.first.$2;
  }

  static double _clampScale(double v) =>
      v.isNaN ? 1.0 : (v < scaleMin ? scaleMin : (v > scaleMax ? scaleMax : v));

  AppFontSettings copyWith({String? familyId, double? scale, bool? boldBody}) =>
      AppFontSettings(
        familyId: isKnownFamily(familyId ?? this.familyId)
            ? (familyId ?? this.familyId)
            : 'cairo',
        scale: _clampScale(scale ?? this.scale),
        boldBody: boldBody ?? this.boldBody,
      );

  factory AppFontSettings.fromSettings(Map<String, String> s) =>
      const AppFontSettings().copyWith(
        familyId: s['app_font_family'] ?? 'cairo',
        scale: double.tryParse((s['app_font_scale'] ?? '').trim()) ?? 1.0,
        boldBody: s['app_font_bold'] == '1',
      );

  Map<String, String> toSettings() => <String, String>{
        'app_font_family': familyId,
        'app_font_scale': scale.toStringAsFixed(2),
        'app_font_bold': boldBody ? '1' : '0',
      };
}
