import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../models/txn.dart';
import '../parsers/invoice_parser.dart';
import '../store.dart';
import 'edit_txn_page.dart';

class InvoiceScanPage extends StatefulWidget {
  const InvoiceScanPage({super.key});

  @override
  State<InvoiceScanPage> createState() => _InvoiceScanPageState();
}

class _InvoiceScanPageState extends State<InvoiceScanPage> {
  final _controller = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _handled = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_handled) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      final invoice = parseInvoiceLeftQr(raw);
      if (invoice == null) continue;
      _handled = true;
      await _controller.stop();
      if (!mounted) return;

      final store = StoreScope.of(context);
      final duplicated = store.txns.any((t) => t.note.contains(invoice.number));
      if (duplicated) {
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Already recorded?'),
            content: Text('Invoice ${invoice.number} is already in your records. Add it anyway?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Scan again')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add anyway')),
            ],
          ),
        );
        if (!mounted) return;
        if (proceed != true) {
          _handled = false;
          await _controller.start();
          return;
        }
      }

      if (!mounted) return;
      Navigator.of(context).pushReplacement(MaterialPageRoute(
        builder: (_) => EditTxnPage(
          draft: Txn(
            id: '',
            type: TxnType.expense,
            amount: invoice.total,
            category: 'Shopping',
            note: '${invoice.summary} (${invoice.number})',
            date: invoice.date,
          ),
        ),
      ));
      return;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan E-Invoice'),
        actions: [
          IconButton(
            tooltip: 'Flashlight',
            icon: const Icon(Icons.flash_on),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Cannot open camera: ${error.errorCode.name}\nPlease allow camera permission.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Text(
                'Point at the LEFT QR code on the e-invoice',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
