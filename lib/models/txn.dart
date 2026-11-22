import 'package:material_ui/material_ui.dart';

enum TxnType { expense, income }

class Category {
  final String name;
  final IconData icon;
  final Color color;
  const Category(this.name, this.icon, this.color);
}

const expenseCategories = <Category>[
  Category('Food', Icons.restaurant, Color(0xFFEF6C00)),
  Category('Transport', Icons.directions_bus, Color(0xFF1E88E5)),
  Category('Shopping', Icons.shopping_bag, Color(0xFFD81B60)),
  Category('Fun', Icons.sports_esports, Color(0xFF8E24AA)),
  Category('Housing', Icons.home, Color(0xFF6D4C41)),
  Category('Health', Icons.local_hospital, Color(0xFFE53935)),
  Category('Education', Icons.school, Color(0xFF3949AB)),
  Category('Other', Icons.more_horiz, Color(0xFF757575)),
];

const incomeCategories = <Category>[
  Category('Salary', Icons.work, Color(0xFF43A047)),
  Category('Bonus', Icons.card_giftcard, Color(0xFF00897B)),
  Category('Investment', Icons.trending_up, Color(0xFF00ACC1)),
  Category('Other', Icons.more_horiz, Color(0xFF757575)),
];

List<Category> categoriesFor(TxnType type) =>
    type == TxnType.expense ? expenseCategories : incomeCategories;

Category categoryOf(TxnType type, String name) {
  final list = categoriesFor(type);
  return list.firstWhere((c) => c.name == name, orElse: () => list.last);
}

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
        category: json['category'] as String,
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
        category: json['category'] as String,
        note: (json['note'] as String?) ?? '',
        day: (json['day'] as num).toInt(),
        startMonth: (json['startMonth'] as num).toInt(),
        lastMonth: (json['lastMonth'] as num).toInt(),
      );
}
