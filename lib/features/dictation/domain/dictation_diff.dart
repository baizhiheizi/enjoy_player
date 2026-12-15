import 'dart:math' as math;
import 'dart:typed_data';

import 'package:enjoy_player/features/dictation/domain/dictation_models.dart';

final RegExp _punctRegExp = RegExp(r'''[’'.,!?;:"()[\]{}<>—–-]''');
const _space = 1;
const _punctuation = 2;
final _asciiKinds = Uint8List.fromList([
  for (var i = 0; i < 128; i++)
    if (i == 32 || (i >= 9 && i <= 13))
      _space
    else if (_punctRegExp.hasMatch(String.fromCharCode(i)))
      _punctuation
    else
      0,
]);

int _nonAsciiKind(int code) => switch (code) {
  0x2019 || 0x2013 || 0x2014 => _punctuation,
  0xa0 ||
  0x1680 ||
  >= 0x2000 && <= 0x200a ||
  0x2028 ||
  0x2029 ||
  0x202f ||
  0x205f ||
  0x3000 ||
  0xfeff => _space,
  _ => 0,
};

String dictationWordOf(String word) {
  return word.toLowerCase().replaceAll(_punctRegExp, '');
}

int _scanWords(
  String text,
  void Function(String raw, bool hasPunctuation)? emit,
) {
  final kinds = _asciiKinds;
  var count = 0;
  var start = 0;
  var hasContent = false;
  var hasPunctuation = false;
  for (var i = 0; i <= text.length; i++) {
    final code = i == text.length ? 32 : text.codeUnitAt(i);
    final kind = code < 128 ? kinds[code] : _nonAsciiKind(code);
    if (kind == _space) {
      if (hasContent) {
        count++;
        emit?.call(text.substring(start, i), hasPunctuation);
      }
      start = i + 1;
      hasContent = false;
      hasPunctuation = false;
    } else if (kind == _punctuation) {
      hasPunctuation = true;
    } else {
      hasContent = true;
    }
  }
  return count;
}

List<String> tokenizeDictationWords(String text) {
  final words = <String>[];
  _scanWords(text.trim(), (raw, _) => words.add(raw));
  return words;
}

int countDictationWords(String text) => _scanWords(text.trim(), null);

typedef _ScoringWord = ({String raw, String normalized});

List<_ScoringWord> _scoringWords(String text) {
  final words = <_ScoringWord>[];
  _scanWords(text.trim(), (raw, hasPunctuation) {
    final normalized = hasPunctuation
        ? dictationWordOf(raw)
        : raw.toLowerCase();
    words.add((raw: raw, normalized: normalized));
  });
  return words;
}

int Function(int, int) _editDistances(
  List<_ScoringWord> reference,
  List<_ScoringWord> answer,
  int m,
  int n,
) {
  var editBound = (m - n).abs();
  for (var i = 0; i < math.min(m, n); i++) {
    if (reference[i].normalized != answer[i].normalized) editBound++;
  }
  final banded = 2 * editBound + 3 < n + 1;
  final stride = banded ? 2 * editBound + 3 : n + 1;
  int offset(int row) => row * stride + (banded ? editBound + 1 - row : 0);
  final dp = Int32List((m + 1) * stride);
  if (banded) dp.fillRange(0, dp.length, editBound + 1);
  final firstColumnEnd = banded ? math.min(m, editBound) : m;
  final firstRowEnd = banded ? math.min(n, editBound) : n;
  for (var i = 0; i <= firstColumnEnd; i++) {
    dp[offset(i)] = i;
  }
  for (var j = 0; j <= firstRowEnd; j++) {
    dp[offset(0) + j] = j;
  }

  for (var i = 1; i <= m; i++) {
    final rowOffset = offset(i);
    final prevRowOffset = offset(i - 1);
    final refWord = reference[i - 1].normalized;
    final last = banded ? math.min(n, i + editBound) : n;
    for (var j = banded ? math.max(1, i - editBound) : 1; j <= last; j++) {
      if (refWord == answer[j - 1].normalized) {
        dp[rowOffset + j] = dp[prevRowOffset + j - 1];
      } else {
        dp[rowOffset + j] =
            1 +
            math.min(
              dp[prevRowOffset + j - 1],
              math.min(dp[prevRowOffset + j], dp[rowOffset + j - 1]),
            );
      }
    }
  }

  return (i, j) => dp[offset(i) + j];
}

DictationDiffResult computeDictationDiff(
  String referenceText,
  String userInput,
) {
  final reference = _scoringWords(referenceText);
  final answer = _scoringWords(userInput);
  var i = reference.length;
  var j = answer.length;
  if (i == 0 && j == 0) {
    return const DictationDiffResult(
      tokens: [],
      accuracy: 100,
      correctWords: 0,
      missedWords: 0,
      extraWords: 0,
    );
  }

  final reversedTokens = <DictationDiffToken>[];
  late final distance = _editDistances(reference, answer, i, j);
  var correct = 0;
  var missed = 0;
  var extra = 0;

  while (i > 0 || j > 0) {
    if (i > 0 &&
        j > 0 &&
        reference[i - 1].normalized == answer[j - 1].normalized) {
      reversedTokens.add(
        DictationDiffToken(
          word: reference[i - 1].raw,
          op: DictationWordDiffOp.correct,
        ),
      );
      i--;
      j--;
      correct++;
    } else if (j > 0 && (i == 0 || distance(i, j) == distance(i, j - 1) + 1)) {
      reversedTokens.add(
        DictationDiffToken(
          word: answer[j - 1].raw,
          op: DictationWordDiffOp.extra,
        ),
      );
      extra++;
      j--;
    } else if (i > 0 && (j == 0 || distance(i, j) == distance(i - 1, j) + 1)) {
      reversedTokens.add(
        DictationDiffToken(
          word: reference[i - 1].raw,
          op: DictationWordDiffOp.missed,
        ),
      );
      missed++;
      i--;
    } else {
      reversedTokens.add(
        DictationDiffToken(
          word: answer[j - 1].raw,
          op: DictationWordDiffOp.extra,
        ),
      );
      extra++;
      reversedTokens.add(
        DictationDiffToken(
          word: reference[i - 1].raw,
          op: DictationWordDiffOp.missed,
        ),
      );
      missed++;
      i--;
      j--;
    }
  }

  final tokens = reversedTokens.reversed.toList();
  final totalWords = reference.length;
  final accuracy = (totalWords + extra) > 0
      ? ((correct / (totalWords + extra)) * 100).round().clamp(0, 100)
      : 0;

  return DictationDiffResult(
    tokens: tokens,
    accuracy: accuracy,
    correctWords: correct,
    missedWords: missed,
    extraWords: extra,
  );
}
