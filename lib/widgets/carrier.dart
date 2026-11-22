import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:screen_brightness/screen_brightness.dart';

import '../store.dart';

final _carrierPattern = RegExp(r'^/[0-9A-Z.+\-]{7}$');

Future<void> editCarrier(BuildContext context) async {
  final store = StoreScope.of(context);
  final current = store.carrier;
  final result = await showDialog<String>(
    context: context,
    builder: (_) => _CarrierDialog(initial: current),
  );
  if (result == null) return;
  await store.setCarrier(result.isEmpty ? null : result);
}

class _CarrierDialog extends StatefulWidget {
  final String? initial;
  const _CarrierDialog({required this.initial});

  @override
  State<_CarrierDialog> createState() => _CarrierDialogState();
}

class _CarrierDialogState extends State<_CarrierDialog> {
  late final _controller = TextEditingController(text: widget.initial ?? '/');
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final code = _controller.text.trim().toUpperCase();
    if (!_carrierPattern.hasMatch(code)) {
      setState(() => _error = 'Format: / followed by 7 characters');
      return;
    }
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mobile barcode'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.characters,
        inputFormatters: [
          LengthLimitingTextInputFormatter(8),
          TextInputFormatter.withFunction(
            (_, v) => v.copyWith(text: v.text.toUpperCase()),
          ),
        ],
        decoration: InputDecoration(
          hintText: '/ABC1234',
          errorText: _error,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        if (widget.initial != null)
          TextButton(onPressed: () => Navigator.pop(context, ''), child: const Text('Remove')),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}

Future<void> showCarrier(BuildContext context) async {
  final code = StoreScope.of(context).carrier;
  if (code == null) {
    await editCarrier(context);
    return;
  }
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, _, _) => _CarrierSheet(code: code),
    transitionBuilder: (_, animation, _, child) => SlideTransition(
      position: Tween(begin: const Offset(0, -1), end: Offset.zero)
          .animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
      child: child,
    ),
  );
}

class _CarrierSheet extends StatefulWidget {
  final String code;
  const _CarrierSheet({required this.code});

  @override
  State<_CarrierSheet> createState() => _CarrierSheetState();
}

class _CarrierSheetState extends State<_CarrierSheet> {
  @override
  void initState() {
    super.initState();
    ScreenBrightness.instance.setApplicationScreenBrightness(1.0).catchError((_) {});
  }

  @override
  void dispose() {
    ScreenBrightness.instance.resetApplicationScreenBrightness().catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: GestureDetector(
        onVerticalDragEnd: (d) {
          if ((d.primaryVelocity ?? 0) < 0) Navigator.pop(context);
        },
        child: Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BarcodeWidget(
                    barcode: Barcode.code39(),
                    data: widget.code,
                    height: 110,
                    drawText: false,
                    color: Colors.black,
                    backgroundColor: Colors.white,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.code,
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
