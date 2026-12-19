import 'package:material_ui/material_ui.dart';

enum TxnType { expense, income }

class Category {
  final String name;
  final IconData icon;
  const Category(this.name, this.icon);
}

const expenseCategories = <Category>[
  Category('早餐', Icons.bakery_dining),
  Category('午餐', Icons.rice_bowl),
  Category('晚餐', Icons.restaurant),
  Category('飲品', Icons.local_cafe),
  Category('點心', Icons.cookie),
  Category('交通', Icons.directions_bus),
  Category('購物', Icons.shopping_bag),
  Category('娛樂', Icons.sports_esports),
  Category('日用品', Icons.local_grocery_store),
  Category('房租', Icons.house),
  Category('醫療', Icons.medical_services),
  Category('社交', Icons.groups),
  Category('數位', Icons.devices),
  Category('其他', Icons.more_horiz),
];

const _legacyCategoryNames = <String, String>{
  'Breakfast': '早餐',
  'Lunch': '午餐',
  'Dinner': '晚餐',
  'Drinks': '飲品',
  'Snacks': '點心',
  'Trasportations': '交通',
  'Transport': '交通',
  'Shopping': '購物',
  'Entertainment': '娛樂',
  'Fun': '娛樂',
  'Basic commodities': '日用品',
  'Rent': '房租',
  'Housing': '房租',
  'Medical': '醫療',
  'Health': '醫療',
  'Social Expense': '社交',
  'Digital items': '數位',
  'Other': '其他',
  'Salary': '薪水',
  'Bonus': '獎金',
  'Rebate': '回饋',
  'Investment': '投資',
  'Financial investment': '投資',
};

const incomeCategories = <Category>[
  Category('薪水', Icons.payments),
  Category('獎金', Icons.emoji_events),
  Category('回饋', Icons.currency_exchange),
  Category('投資', Icons.trending_up),
  Category('其他', Icons.more_horiz),
];

List<Category> categoriesFor(TxnType type) =>
    type == TxnType.expense ? expenseCategories : incomeCategories;

Category categoryOf(TxnType type, String name) {
  final list = categoriesFor(type);
  return list.firstWhere(
    (c) => c.name == name,
    orElse: () => list.firstWhere((c) => c.name == otherCategory),
  );
}

int compareByCategory(Txn a, Txn b) {
  if (a.type != b.type) return a.type.index.compareTo(b.type.index);
  final list = categoriesFor(a.type);
  final byCategory = list
      .indexOf(categoryOf(a.type, a.category))
      .compareTo(list.indexOf(categoryOf(b.type, b.category)));
  if (byCategory != 0) return byCategory;
  final byAdded = a.addedAt.compareTo(b.addedAt);
  return byAdded != 0 ? byAdded : a.id.compareTo(b.id);
}

const otherCategory = '其他';

String migrateCategory(String name) => _legacyCategoryNames[name] ?? name;

class Txn {
  final String id;
  final TxnType type;
  final double amount;
  final String category;
  final String note;
  final DateTime date;
  final String? recurringId;

  const Txn({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.note,
    required this.date,
    this.recurringId,
  });

  int get addedAt => int.tryParse(id.split('-').first) ?? date.microsecondsSinceEpoch;

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'category': category,
        'note': note,
        'date': date.toIso8601String(),
        if (recurringId != null) 'recurringId': recurringId,
      };

  factory Txn.fromJson(Map<String, dynamic> json) => Txn(
        id: json['id'] as String,
        type: TxnType.values.byName(json['type'] as String),
        amount: (json['amount'] as num).toDouble(),
        category: migrateCategory(json['category'] as String),
        note: (json['note'] as String?) ?? '',
        date: DateTime.parse(json['date'] as String),
        recurringId: json['recurringId'] as String?,
      );
}

int monthKey(DateTime d) => d.year * 12 + d.month - 1;

DateTime monthFromKey(int key) => DateTime(key ~/ 12, key % 12 + 1);

class Recurring {
  final String id;
  final TxnType type;
  final double amount;
  final String category;
  final String note;
  final int day;
  final int startMonth;
  final int lastMonth;

  const Recurring({
    required this.id,
    required this.type,
    required this.amount,
    required this.category,
    required this.note,
    required this.day,
    required this.startMonth,
    required this.lastMonth,
  });

  DateTime dueDate(int month) {
    final m = monthFromKey(month);
    final lastDay = DateTime(m.year, m.month + 1, 0).day;
    return DateTime(m.year, m.month, day > lastDay ? lastDay : day, 12);
  }

  Recurring copyWith({int? lastMonth}) => Recurring(
        id: id,
        type: type,
        amount: amount,
        category: category,
        note: note,
        day: day,
        startMonth: startMonth,
        lastMonth: lastMonth ?? this.lastMonth,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type.name,
        'amount': amount,
        'category': category,
        'note': note,
        'day': day,
        'startMonth': startMonth,
        'lastMonth': lastMonth,
      };

  factory Recurring.fromJson(Map<String, dynamic> json) => Recurring(
        id: json['id'] as String,
        type: TxnType.values.byName(json['type'] as String),
        amount: (json['amount'] as num).toDouble(),
        category: migrateCategory(json['category'] as String),
        note: (json['note'] as String?) ?? '',
        day: (json['day'] as num).toInt(),
        startMonth: (json['startMonth'] as num).toInt(),
        lastMonth: (json['lastMonth'] as num).toInt(),
      );
}
