/// Amount helpers and the disbursement plan, ported from `PlotFinance.kt`.
abstract final class PlotFinance {
  /// Share of the total released at planting, irrigation and fertilization.
  /// Harvest receives whatever remains.
  static const double _milestoneShare = 0.2353;

  static double parseAmount(String raw) =>
      double.tryParse(raw.replaceAll(RegExp(r'[^0-9.]'), '')) ?? 0;

  /// Formats stored plot amounts (`25000` or `S/ 25 000`) like the Kotlin app.
  static String displayAmount(String raw) {
    final parsed = parseAmount(raw);
    if (parsed <= 0) return raw.trim().isEmpty ? 'S/ 0' : raw.trim();
    return formatAmount(parsed);
  }

  /// Formats a value like the Kotlin app: `S/ 8 500`.
  static String formatAmount(double value) {
    final digits = value.round().toString();
    final grouped = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) grouped.write(' ');
      grouped.write(digits[i]);
    }
    return 'S/ $grouped';
  }

  /// Harvest year shown on evidence screens, from Kotlin `PlotFinance.seasonYear`.
  static String seasonYear(String harvestDate) {
    final parsed = _parseDate(harvestDate);
    if (parsed != null) return parsed.year.toString();
    final match = RegExp(r'(19|20)\d{2}').firstMatch(harvestDate);
    if (match != null) return match.group(0)!;
    return DateTime.now().year.toString();
  }

  /// Kotlin `PlotFinance.cycleLabel`: `Nov 2026 to Mar 2027 · 4 milestones`,
  /// or `nov 2026 a mar 2027 · 4 hitos` in Spanish.
  static String cycleLabel(String harvestDate, {bool es = false}) {
    final milestones = es ? '4 hitos' : '4 milestones';
    final harvest = _parseDate(harvestDate);
    if (harvest == null) return es ? '6 meses · $milestones' : '6 months · $milestones';
    final start = DateTime.now();
    final to = es ? 'a' : 'to';
    return '${_monthAbbr(start, es: es)} ${start.year} $to '
        '${_monthAbbr(harvest, es: es)} ${harvest.year} · $milestones';
  }

  static DateTime? _parseDate(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return null;
    final iso = DateTime.tryParse(trimmed);
    if (iso != null) return iso;
    final match = RegExp(r'^(\d{1,2})\s+([A-Za-z]{3,})\s+(\d{4})$').firstMatch(trimmed);
    if (match == null) return null;
    const months = {
      'jan': 1,
      'feb': 2,
      'mar': 3,
      'apr': 4,
      'may': 5,
      'jun': 6,
      'jul': 7,
      'aug': 8,
      'sep': 9,
      'oct': 10,
      'nov': 11,
      'dec': 12,
      'ene': 1,
      'abr': 4,
      'ago': 8,
      'dic': 12,
    };
    final month = months[match.group(2)!.toLowerCase().substring(0, 3)];
    if (month == null) return null;
    return DateTime(int.parse(match.group(3)!), month, int.parse(match.group(1)!));
  }

  static String _monthAbbr(DateTime date, {bool es = false}) => es
      ? const [
          'ene',
          'feb',
          'mar',
          'abr',
          'may',
          'jun',
          'jul',
          'ago',
          'sep',
          'oct',
          'nov',
          'dic',
        ][date.month - 1]
      : const [
          'Jan',
          'Feb',
          'Mar',
          'Apr',
          'May',
          'Jun',
          'Jul',
          'Aug',
          'Sep',
          'Oct',
          'Nov',
          'Dec',
        ][date.month - 1];

  /// Planting, irrigation, fertilization and harvest amounts, in that order.
  static List<double> disbursement(double total) {
    final share = total * _milestoneShare;
    return [share, share, share, total - share * 3];
  }
}
