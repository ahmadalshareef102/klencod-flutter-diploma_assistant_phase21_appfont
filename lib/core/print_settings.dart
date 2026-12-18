/// إعدادات خط الطباعة القابلة للتعديل (المرحلة 18).
///
/// تُحفظ في جدول settings فتدخل النسخ الاحتياطي والمزامنة تلقائياً،
/// ولا تغيير في مخطط قاعدة البيانات. الأحجام نسب مئوية من الحجم
/// الأساسي لكل ورقة، بحدود آمنة حتى لا يُقصّ النص عند أكبر حجم
/// ولا يصغر عن المقروء عند أصغر حجم. هندسة فقاعات الكوز وعلامات
/// زواياه وباركوده ثابتة لا تتغير بتغير الخط، فلا تتأثر قراءة
/// التظليل بالتصوير.
class PrintFontSettings {
  /// نسبة خط أسئلة الكوز وخياراته (الافتراضي أصغر من السابق بطلب
  /// المستخدم: 90% — سؤال نحو 7.6 وخيار حتى 6.8 بدل 8.5 و7.5).
  final double quizScale;

  /// نسبة خط ورقة الاختبار ونموذج الإجابة.
  final double examScale;

  /// نسبة خط ورقة مراجعة أسئلة الطالب.
  final double reviewScale;

  /// نسبة خط الشهادة بقوالبها (المرحلة 19).
  final double certificateScale;

  /// نسبة خط بيانات سند القبض (المرحلة 20).
  final double receiptScale;

  /// تباعد الأسطر في الأوراق الثلاث.
  final double lineHeight;

  /// سماكة خط متن الأسئلة والخيارات: false عادي Cairo، true عريض.
  /// الخط الوحيد المتاح في التطبيق أصلاً هو Cairo بوزنيه، فلا حزم
  /// ولا خطوط جديدة.
  final bool boldBody;

  const PrintFontSettings({
    this.quizScale = 0.90,
    this.examScale = 1.0,
    this.reviewScale = 1.0,
    this.certificateScale = 1.0,
    this.receiptScale = 1.0,
    this.lineHeight = 1.3,
    this.boldBody = false,
  });

  static const double quizMin = 0.75;
  static const double quizMax = 1.15;
  static const double examMin = 0.85;
  static const double examMax = 1.20;
  static const double reviewMin = 0.80;
  static const double reviewMax = 1.25;
  static const double certificateMin = 0.85;
  static const double certificateMax = 1.20;
  static const double receiptMin = 0.85;
  static const double receiptMax = 1.30;
  static const double lineMin = 1.1;
  static const double lineMax = 1.6;

  static double _clamp(double v, double lo, double hi) =>
      v.isNaN ? lo : (v < lo ? lo : (v > hi ? hi : v));

  PrintFontSettings copyWith({
    double? quizScale,
    double? examScale,
    double? reviewScale,
    double? certificateScale,
    double? receiptScale,
    double? lineHeight,
    bool? boldBody,
  }) =>
      PrintFontSettings(
        quizScale: _clamp(quizScale ?? this.quizScale, quizMin, quizMax),
        examScale: _clamp(examScale ?? this.examScale, examMin, examMax),
        reviewScale:
            _clamp(reviewScale ?? this.reviewScale, reviewMin, reviewMax),
        certificateScale: _clamp(certificateScale ?? this.certificateScale,
            certificateMin, certificateMax),
        receiptScale:
            _clamp(receiptScale ?? this.receiptScale, receiptMin, receiptMax),
        lineHeight: _clamp(lineHeight ?? this.lineHeight, lineMin, lineMax),
        boldBody: boldBody ?? this.boldBody,
      );

  factory PrintFontSettings.fromSettings(Map<String, String> s) {
    double read(String key, double fallback) =>
        double.tryParse((s[key] ?? '').trim()) ?? fallback;
    return const PrintFontSettings().copyWith(
      quizScale: read('print_quiz_font_scale', 0.90),
      examScale: read('print_exam_font_scale', 1.0),
      reviewScale: read('print_review_font_scale', 1.0),
      certificateScale: read('print_certificate_font_scale', 1.0),
      receiptScale: read('print_receipt_font_scale', 1.0),
      lineHeight: read('print_line_height', 1.3),
      boldBody: s['print_bold_body'] == '1',
    );
  }

  Map<String, String> toSettings() => <String, String>{
        'print_quiz_font_scale': quizScale.toStringAsFixed(2),
        'print_exam_font_scale': examScale.toStringAsFixed(2),
        'print_review_font_scale': reviewScale.toStringAsFixed(2),
        'print_certificate_font_scale': certificateScale.toStringAsFixed(2),
        'print_receipt_font_scale': receiptScale.toStringAsFixed(2),
        'print_line_height': lineHeight.toStringAsFixed(2),
        'print_bold_body': boldBody ? '1' : '0',
      };
}
