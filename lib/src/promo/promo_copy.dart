class PromoCopy {
  const PromoCopy({
    required this.wordmark,
    required this.summary,
    required this.trustLine,
  });

  final String wordmark;

  /// Contains `{plan}` and `{money}`.
  final String summary;
  final String trustLine;

  static const PromoCopy ar = PromoCopy(
    wordmark: 'قسّمها',
    summary: 'قسّمها على {plan} بقيمة {money}',
    trustLine: 'بدون فوائد · متوافق مع الشريعة',
  );

  static const PromoCopy en = PromoCopy(
    wordmark: 'Qasimha',
    summary: 'Split into {plan} of {money}',
    trustLine: 'Interest-free · Sharia-compliant',
  );

  static PromoCopy of(String lang) => lang == 'en' ? en : ar;
}

String planPhrase(String lang, int n, String frequency) {
  if (lang == 'en') {
    final word = switch (frequency) {
      'monthly' => 'monthly ',
      'weekly' => 'weekly ',
      'biweekly' || 'fortnightly' => 'fortnightly ',
      _ => '',
    };
    return '$n $word${n == 1 ? 'payment' : 'payments'}';
  }
  final freq = switch (frequency) {
    'monthly' => n == 2 ? 'شهريتين' : 'شهرية',
    'weekly' => n == 2 ? 'أسبوعيتين' : 'أسبوعية',
    'biweekly' || 'fortnightly' => 'كل أسبوعين',
    _ => '',
  };
  final suffix = freq.isEmpty ? '' : ' $freq';
  if (n == 1) return 'دفعة واحدة$suffix';
  if (n == 2) return 'دفعتين$suffix';
  if (n <= 10) return '$n دفعات$suffix';
  return '$n دفعة$suffix';
}
