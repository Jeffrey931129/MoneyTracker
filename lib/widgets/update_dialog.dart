import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:ota_update/ota_update.dart';

import '../updater.dart';

Future<void> showUpdateDialog(BuildContext context, AppRelease release) async {
  final install = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Update available: v${release.version}'),
      content: release.notes.trim().isEmpty
          ? null
          : ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: SingleChildScrollView(child: Text(release.notes.trim())),
            ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Later')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Update')),
      ],
    ),
  );
  if (install != true || !context.mounted) return;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DownloadDialog(release: release),
  );
}

Future<void> checkForUpdateManually(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final result = await checkForUpdate();
    if (!context.mounted) return;
    if (result.update == null) {
      messenger.showSnackBar(
        SnackBar(content: Text('You are on the latest version (v${result.currentVersion})')),
      );
    } else {
      await showUpdateDialog(context, result.update!);
    }
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Could not check for updates')));
  }
}

class _DownloadDialog extends StatefulWidget {
  final AppRelease release;
  const _DownloadDialog({required this.release});

  @override
  State<_DownloadDialog> createState() => _DownloadDialogState();
}

class _DownloadDialogState extends State<_DownloadDialog> {
  OtaUpdate _ota = OtaUpdate();
  StreamSubscription<OtaEvent>? _sub;
  double? _progress;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  void _start() {
    _sub?.cancel();
    _ota = OtaUpdate();
    setState(() {
      _progress = null;
      _error = null;
    });
    try {
      _sub = _ota
          .execute(widget.release.apkUrl, destinationFilename: 'money_tracker.apk')
          .listen(_onEvent, onError: (e) => _fail('$e'));
    } catch (e) {
      _fail('$e');
    }
  }

  void _onEvent(OtaEvent event) {
    if (!mounted) return;
    switch (event.status) {
      case OtaStatus.DOWNLOADING:
        setState(() => _progress = (double.tryParse(event.value ?? '') ?? 0) / 100);
      case OtaStatus.INSTALLING:
      case OtaStatus.INSTALLATION_DONE:
      case OtaStatus.CANCELED:
        Navigator.of(context).pop();
      case OtaStatus.PERMISSION_NOT_GRANTED_ERROR:
        _fail('Permission to install apps was not granted');
      default:
        _fail(event.value ?? event.status.name);
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() => _error = message);
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final failed = _error != null;
    return AlertDialog(
      title: Text(failed ? 'Update failed' : 'Downloading v${widget.release.version}'),
      content: failed
          ? Text(_error!)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                LinearProgressIndicator(value: _progress),
                const SizedBox(height: 12),
                Text(_progress == null ? 'Starting...' : '${(_progress! * 100).round()}%'),
              ],
            ),
      actions: [
        TextButton(
          onPressed: () {
            if (!failed) _ota.cancel();
            Navigator.of(context).pop();
          },
          child: Text(failed ? 'Close' : 'Cancel'),
        ),
        if (failed) FilledButton(onPressed: _start, child: const Text('Retry')),
      ],
    );
  }
}
