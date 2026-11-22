import '../models/txn.dart';

const _incomeKeywords = <String, List<String>>{
  'Salary': ['salary', 'paycheck', 'payroll', 'wage', 'wages', 'part-time'],
  'Bonus': ['bonus', 'gift', 'prize', 'lottery', 'red envelope'],
  'Investment': ['dividend', 'interest', 'investment', 'stock sale', 'fund'],
};

const _expenseKeywords = <String, List<String>>{
  'Food': ['breakfast', 'brunch', 'lunch', 'dinner', 'supper', 'snack', 'drink', 'coffee', 'tea', 'meal', 'food', 'restaurant', 'starbucks', 'mcdonald', 'kfc', 'pizza', 'burger'],
  'Transport': ['mrt', 'metro', 'subway', 'bus', 'taxi', 'uber', 'train', 'hsr', 'gas', 'fuel', 'parking', 'flight', 'ticket', 'ubike'],
  'Shopping': ['buy', 'clothes', 'shirt', 'pants', 'shoes', 'supermarket', 'grocery', 'groceries', 'market', 'amazon', 'shopee', 'momo', 'tissue', 'shampoo', 'bag'],
  'Fun': ['movie', 'game', 'karaoke', 'ktv', 'netflix', 'spotify', 'youtube', 'travel', 'trip', 'concert', 'steam'],
  'Housing': ['rent', 'water bill', 'electricity', 'power bill', 'gas bill', 'internet', 'phone bill', 'mobile bill', 'furniture'],
  'Health': ['doctor', 'medicine', 'pharmacy', 'clinic', 'hospital', 'dentist', 'insurance', 'vitamin'],
  'Education': ['book', 'course', 'tuition', 'class', 'lesson', 'stationery', 'exam'],
};

class ParsedEntry {
  final String source;
  final Txn? txn;
  const ParsedEntry(this.source, this.txn);
}

final _numberPattern = RegExp(r'\$?\s*(\d+(?:\.\d+)?)\s*(?:dollars?|bucks?|nt|usd)?', caseSensitive: false);

bool _containsWord(String text, String keyword) =>
    RegExp('(^|[^a-z])${RegExp.escape(keyword)}', caseSensitive: false).hasMatch(text);

ParsedEntry parseQuickLine(String line, DateTime now) {
  var text = line.trim();
  if (text.isEmpty) return ParsedEntry(line, null);

  var date = now;
  const dayWords = {'today': 0, 'yesterday': 1, 'day before yesterday': 2};
  for (final e in dayWords.entries.toList().reversed) {
    final pattern = RegExp('\\b${e.key}\\b', caseSensitive: false);
    if (pattern.hasMatch(text)) {
      date = now.subtract(Duration(days: e.value));
      text = text.replaceAll(pattern, '');
      break;
    }
  }

  final matches = _numberPattern.allMatches(text).toList();
  if (matches.isEmpty) return ParsedEntry(line, null);
  final m = matches.last;
  final amount = double.parse(m.group(1)!);
  if (amount <= 0) return ParsedEntry(line, null);
  var rest = (text.substring(0, m.start) + text.substring(m.end)).trim();

  var type = TxnType.expense;
  String? category;

  if (rest.startsWith('+') || _containsWord(rest, 'income')) {
    type = TxnType.income;
    rest = rest
        .replaceFirst(RegExp(r'^\+'), '')
        .replaceAll(RegExp(r'\bincome\b', caseSensitive: false), '')
        .trim();
  }

  for (final e in _incomeKeywords.entries) {
    if (e.value.any((k) => _containsWord(rest, k))) {
      type = TxnType.income;
      category = e.key;
      break;
    }
  }

  if (type == TxnType.expense) {
    for (final cat in expenseCategories) {
      if (_containsWord(rest, cat.name)) {
        category = cat.name;
        break;
      }
    }
    if (category == null) {
      for (final e in _expenseKeywords.entries) {
        if (e.value.any((k) => _containsWord(rest, k))) {
          category = e.key;
          break;
        }
      }
    }
  }

  category ??= categoriesFor(type).last.name;

  return ParsedEntry(
    line,
    Txn(
      id: '',
      type: type,
      amount: amount,
      category: category,
      note: rest.replaceAll(RegExp(r'\s+'), ' '),
      date: date,
    ),
  );
}
