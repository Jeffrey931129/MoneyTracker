import 'package:material_ui/material_ui.dart';

const _plus = '+';
final _minus = String.fromCharCode(0x2212);
final _times = String.fromCharCode(0x00D7);
final _divide = String.fromCharCode(0x00F7);
const _backspace = 'DEL';
final _operators = [_plus, _minus, _times, _divide];
final _operatorSplit = RegExp('[${_operators.join()}]');

double? evaluateExpression(String expr) {
  var s = expr;
  while (s.isNotEmpty && _operators.contains(s[s.length - 1])) {
    s = s.substring(0, s.length - 1);
  }
  if (s.isEmpty) return null;
  final nums = <double>[];
  final ops = <String>[];
  final buf = StringBuffer();
  for (final ch in s.split('')) {
    if (_operators.contains(ch)) {
      final n = double.tryParse(buf.toString());
      if (n == null) return null;
      nums.add(n);
      ops.add(ch);
      buf.clear();
    } else {
      buf.write(ch);
    }
  }
  final last = double.tryParse(buf.toString());
  if (last == null) return null;
  nums.add(last);

  var sum = 0.0;
  var term = nums[0];
  var sign = 1.0;
  for (var i = 0; i < ops.length; i++) {
    final op = ops[i];
    final n = nums[i + 1];
    if (op == _times) {
      term *= n;
    } else if (op == _divide) {
      if (n == 0) return null;
      term /= n;
    } else {
      sum += sign * term;
      sign = op == _plus ? 1 : -1;
      term = n;
    }
  }
  return sum + sign * term;
}

String amountText(double v) {
  final s = v.toStringAsFixed(4).replaceFirst(RegExp(r'\.?0+$'), '');
  return s == '-0' ? '0' : s;
}

bool hasOperator(String expr) => _operators.any((o) => expr.contains(o));

class CalculatorKeypad extends StatelessWidget {
  final String expression;
  final bool provisional;
  final ValueChanged<String> onChanged;
  final VoidCallback onSave;

  const CalculatorKeypad({
    super.key,
    required this.expression,
    this.provisional = false,
    required this.onChanged,
    required this.onSave,
  });

  void _press(String key) {
    var e = expression;
    switch (key) {
      case 'AC':
        e = '';
      case _backspace:
        if (e.isNotEmpty) e = e.substring(0, e.length - 1);
      case '=':
        final v = evaluateExpression(e);
        if (v != null) e = amountText(v);
      default:
        if (provisional && !_operators.contains(key)) e = '';
        if (_operators.contains(key)) {
          if (e.isEmpty) return;
          if (_operators.contains(e[e.length - 1])) {
            e = e.substring(0, e.length - 1);
          }
          e += key;
        } else if (key == '.') {
          final current = e.split(_operatorSplit).last;
          if (current.contains('.')) return;
          e += current.isEmpty ? '0.' : '.';
        } else {
          final current = e.split(_operatorSplit).last;
          if (key == '00' && (current.isEmpty || current == '0')) return;
          if (current == '0') e = e.substring(0, e.length - 1);
          final dot = current.indexOf('.');
          if (dot >= 0 && current.length - dot - 1 + key.length > 4) return;
          if (current.replaceAll('.', '').length + key.length > 14) return;
          e += key;
        }
    }
    onChanged(e);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    const h = 52.0;
    const gap = 6.0;

    Widget key(String label, {Color? bg, Color? fg, double height = h, VoidCallback? onTap}) {
      final color = fg ?? scheme.onSurface;
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(gap / 2),
          child: Material(
            color: bg ?? scheme.surfaceContainerHighest,
            shape: const StadiumBorder(),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: onTap ?? () => _press(label),
              child: SizedBox(
                height: height,
                child: Center(
                  child: label == _backspace
                      ? Icon(Icons.backspace_outlined, color: color)
                      : Text(label, style: text.titleLarge?.copyWith(color: color)),
                ),
              ),
            ),
          ),
        ),
      );
    }

    Widget op(String label) =>
        key(label, bg: scheme.secondaryContainer, fg: scheme.onSecondaryContainer);
    Widget ctl(String label) =>
        key(label, bg: scheme.tertiaryContainer, fg: scheme.onTertiaryContainer);

    final calc = hasOperator(expression);
    return Padding(
      padding: const EdgeInsets.fromLTRB(5, 0, 5, 5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(children: [key('7'), key('8'), key('9'), op(_divide), ctl('AC')]),
          Row(children: [key('4'), key('5'), key('6'), op(_times), ctl(_backspace)]),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    Row(children: [key('1'), key('2'), key('3'), op(_plus)]),
                    Row(children: [key('00'), key('0'), key('.'), op(_minus)]),
                  ],
                ),
              ),
              Expanded(
                child: Row(
                  children: [
                    key(
                      calc ? '=' : 'OK',
                      height: h * 2 + gap,
                      bg: scheme.primary,
                      fg: scheme.onPrimary,
                      onTap: calc ? null : onSave,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
