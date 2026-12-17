/// Lightweight extractive summary generator that works without network access.
class OfflineDocumentSummarizer {
  const OfflineDocumentSummarizer();

  String summarize(String source, {int maxSentences = 7}) {
    final text = source.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (text.length < 80) {
      throw const FormatException(
        'Tài liệu chưa có đủ nội dung đọc được để tóm tắt offline.',
      );
    }
    final sentences = text
        .split(RegExp(r'(?<=[.!?。])\s+'))
        .map((sentence) => sentence.trim())
        .where((sentence) => sentence.length >= 25)
        .toList(growable: false);
    if (sentences.isEmpty) {
      throw const FormatException('Không tìm thấy câu văn để tóm tắt.');
    }

    const stopWords = {
      'va',
      'la',
      'cua',
      'cho',
      'trong',
      'mot',
      'nhung',
      'cac',
      'duoc',
      'voi',
      'den',
      'tu',
      'nay',
      'co',
      'khong',
      'khi',
      've',
      'theo',
      'tai',
    };
    final frequency = <String, int>{};
    for (final word in _words(text)) {
      if (word.length > 2 && !stopWords.contains(word)) {
        frequency.update(word, (count) => count + 1, ifAbsent: () => 1);
      }
    }
    final scored = <({int index, double score})>[];
    for (var index = 0; index < sentences.length; index++) {
      final words = _words(sentences[index]);
      final lexicalScore = words.fold<double>(
        0,
        (score, word) => score + (frequency[word] ?? 0),
      );
      final positionBoost = index == 0 ? 1.35 : (index < 3 ? 1.1 : 1.0);
      scored.add((
        index: index,
        score: lexicalScore / words.length * positionBoost,
      ));
    }
    final selected = scored.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    final indexes = selected
        .take(maxSentences)
        .map((item) => item.index)
        .toSet();
    return [
      for (var i = 0; i < sentences.length; i++)
        if (indexes.contains(i)) sentences[i],
    ].join('\n\n');
  }

  List<String> _words(String text) => text
      .toLowerCase()
      .replaceAll('đ', 'd')
      .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList(growable: false);
}
