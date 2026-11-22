import 'dart:convert';

class InvoiceItem {
  final String name;
  final double quantity;
  final double price;
  const InvoiceItem(this.name, this.quantity, this.price);
}

class InvoiceData {
  final String number;
  final DateTime date;
  final double total;
  final List<InvoiceItem> items;
  const InvoiceData(this.number, this.date, this.total, this.items);

  String get summary {
    final names = items.map((i) => i.name).where((n) => n.isNotEmpty).toList();
    if (names.isEmpty) return 'Invoice $number';
    final head = names.take(3).join(', ');
    return names.length > 3 ? '$head +${names.length - 3} more' : head;
  }
}

final _leftPattern = RegExp(r'^([A-Z]{2}\d{8})(\d{3})(\d{2})(\d{2})\d{4}([0-9A-Fa-f]{8})([0-9A-Fa-f]{8})');

InvoiceData? parseInvoiceLeftQr(String raw) {
  final m = _leftPattern.firstMatch(raw);
  if (m == null) return null;
  final year = int.parse(m.group(2)!) + 1911;
  final month = int.parse(m.group(3)!);
  final day = int.parse(m.group(4)!);
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final total = int.parse(m.group(6)!, radix: 16).toDouble();
  return InvoiceData(m.group(1)!, DateTime(year, month, day, 12), total, _parseItems(raw));
}

List<InvoiceItem> _parseItems(String raw) {
  final parts = raw.split(':');
  if (parts.length < 5) return const [];
  final encoding = parts[4].trim();
  final items = <InvoiceItem>[];
  for (var i = 5; i + 2 < parts.length; i += 3) {
    var name = parts[i].trim();
    if (encoding == '2') {
      try {
        name = utf8.decode(base64.decode(name));
      } catch (_) {
        name = '';
      }
    }
    final qty = double.tryParse(parts[i + 1].trim()) ?? 1;
    final price = double.tryParse(parts[i + 2].trim()) ?? 0;
    if (name.isNotEmpty) items.add(InvoiceItem(name, qty, price));
  }
  return items;
}
