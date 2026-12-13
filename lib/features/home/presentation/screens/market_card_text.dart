String? distinctMarketCardSummary(String title, String candidate) {
  final summary = candidate.trim();
  if (summary.isEmpty) return null;

  final normalizedTitle = _normalizeMarketText(title);
  final normalizedSummary = _normalizeMarketText(summary);
  if (normalizedSummary.isEmpty ||
      (normalizedTitle.isNotEmpty &&
          (normalizedSummary == normalizedTitle ||
              normalizedSummary.startsWith('$normalizedTitle ') ||
              normalizedTitle.startsWith('$normalizedSummary ')))) {
    return null;
  }
  return summary;
}

String _normalizeMarketText(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[\u064B-\u065F\u0670\u06D6-\u06ED]'), '')
      .replaceAll(RegExp(r"""[.,،؛:!?؟…«»"“”‘’()\[\]{}<>ـ_\-—–]+"""), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
