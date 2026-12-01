import '../models/txn.dart';

const _incomeKeywords = <String, List<String>>{
  '薪水': ['salary', 'paycheck', 'payroll', 'wage', 'wages', 'part-time'],
  '獎金': ['bonus', 'gift', 'prize', 'lottery', 'red envelope'],
  '回饋': ['rebate', 'cashback', 'refund'],
  '投資': ['interest', 'investment', 'stock sale', 'fund', 'dividend'],
};

const _expenseKeywords = <String, List<String>>{
  '早餐': ['breakfast', 'brunch'],
  '午餐': ['lunch', 'meal', 'food', 'restaurant', 'mcdonald', 'kfc', 'pizza', 'burger'],
  '晚餐': ['dinner', 'supper'],
  '飲品': ['drink', 'coffee', 'tea', 'starbucks'],
  '點心': ['snack'],
  '交通': ['transport', 'mrt', 'metro', 'subway', 'bus', 'taxi', 'uber', 'train', 'hsr', 'gas', 'fuel', 'parking', 'flight', 'ticket', 'ubike'],
  '日用品': ['supermarket', 'grocery', 'groceries', 'tissue', 'shampoo'],
  '購物': ['buy', 'clothes', 'shirt', 'pants', 'shoes', 'market', 'amazon', 'shopee', 'momo', 'bag'],
  '娛樂': ['movie', 'game', 'karaoke', 'ktv', 'netflix', 'spotify', 'youtube', 'travel', 'trip', 'concert', 'steam'],
  '房租': ['rent', 'water bill', 'electricity', 'power bill', 'gas bill', 'internet', 'furniture'],
  '醫療': ['doctor', 'medicine', 'pharmacy', 'clinic', 'hospital', 'dentist', 'insurance', 'vitamin', 'health'],
  '社交': ['party', 'treat', 'wedding', 'funeral'],
  '數位': ['phone bill', 'mobile bill', 'subscription', 'icloud'],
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

  category ??= otherCategory;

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
