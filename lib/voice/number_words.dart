const _units = {
  'zero': 0, 'oh': 0, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
  'six': 6, 'seven': 7, 'eight': 8, 'nine': 9,
};
const _teens = {
  'ten': 10, 'eleven': 11, 'twelve': 12, 'thirteen': 13, 'fourteen': 14,
  'fifteen': 15, 'sixteen': 16, 'seventeen': 17, 'eighteen': 18, 'nineteen': 19,
};
const _tens = {
  'twenty': 20, 'thirty': 30, 'forty': 40, 'fifty': 50, 'sixty': 60,
  'seventy': 70, 'eighty': 80, 'ninety': 90,
};

bool _isNumStart(String w) =>
    _units.containsKey(w) ||
    _teens.containsKey(w) ||
    _tens.containsKey(w) ||
    w == 'hundred' ||
    w == 'thousand';

/// Replaces spoken number words in [input] with digits, leaving everything
/// else untouched. "five by five sixty five kilos rpe seven" becomes
/// "5 by 5 65 kilos rpe 7". Handles tens+units (sixty five = 65), hundreds
/// (one hundred thirty five = 135), decimals (sixty two point five = 62.5),
/// and "and a half".
String normalizeNumberWords(String input) {
  var pre = input.toLowerCase();
  pre = pre.replaceAll(RegExp(r'\band\s+a\s+half\b'), ' point five');
  pre = pre.replaceAll(RegExp(r'\ba\s+half\b'), ' point five');
  final tokens = pre
      .replaceAll(',', ' ')
      .split(RegExp(r'\s+'))
      .where((t) => t.isNotEmpty)
      .toList();

  final out = <String>[];
  var i = 0;
  while (i < tokens.length) {
    if (_isNumStart(tokens[i])) {
      final res = _consumeNumber(tokens, i);
      out.add(_fmtNum(res.$1));
      i += res.$2;
    } else {
      out.add(tokens[i]);
      i++;
    }
  }
  return out.join(' ');
}

(num, int) _consumeNumber(List<String> tokens, int start) {
  var result = 0;
  var current = 0;
  var any = false;
  var dec = 0.0;
  String? prev; // category of the previous word: unit/teen/ten/hundred/thousand
  var j = start;
  while (j < tokens.length) {
    final w = tokens[j];
    if (_units.containsKey(w)) {
      // A unit may extend a tens/hundred/thousand (twenty-five, one hundred
      // five), but after another unit or a teen it starts a new number
      // ("five sixty" -> 5, 60).
      if (prev == 'unit' || prev == 'teen') break;
      current += _units[w]!;
      any = true;
      prev = 'unit';
      j++;
    } else if (_teens.containsKey(w)) {
      if (prev != null && prev != 'hundred' && prev != 'thousand') break;
      current += _teens[w]!;
      any = true;
      prev = 'teen';
      j++;
    } else if (_tens.containsKey(w)) {
      if (prev != null && prev != 'hundred' && prev != 'thousand') break;
      current += _tens[w]!;
      any = true;
      prev = 'ten';
      j++;
    } else if (w == 'hundred') {
      if (!(prev == null || prev == 'unit' || prev == 'teen')) break;
      current = (current == 0 ? 1 : current) * 100;
      any = true;
      prev = 'hundred';
      j++;
    } else if (w == 'thousand') {
      result += (current == 0 ? 1 : current) * 1000;
      current = 0;
      any = true;
      prev = 'thousand';
      j++;
    } else if (w == 'and' &&
        any &&
        j + 1 < tokens.length &&
        _isNumStart(tokens[j + 1])) {
      j++; // skip the conjunction in "a hundred and thirty"
    } else if (w == 'point' && any) {
      j++;
      final sb = StringBuffer();
      while (j < tokens.length && _units.containsKey(tokens[j])) {
        sb.write(_units[tokens[j]]);
        j++;
      }
      if (sb.isNotEmpty) dec = double.parse('0.${sb.toString()}');
      break;
    } else {
      break;
    }
  }
  return ((result + current) + dec, j - start);
}

String _fmtNum(num v) {
  final d = v.toDouble();
  if (d == d.roundToDouble()) return d.toInt().toString();
  return d.toString();
}
