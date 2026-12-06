import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/theme/tokens.dart';
import '../manage_repository.dart';
import 'door_controller.dart';
import 'door_store.dart';

final doorStoreProvider = Provider((ref) => DoorStore());

/// Shows the camera preview. Swapped for a placeholder in tests.
final doorCameraProvider = Provider<Widget Function(void Function(String))>(
  (ref) =>
      (onCode) => MobileScanner(
        onDetect: (capture) {
          for (final b in capture.barcodes) {
            final v = b.rawValue;
            if (v != null) onCode(v);
          }
        },
      ),
);

class DoorScannerScreen extends ConsumerStatefulWidget {
  const DoorScannerScreen({super.key, required this.eventId});
  final String eventId;

  @override
  ConsumerState<DoorScannerScreen> createState() => _DoorScannerScreenState();
}

class _DoorScannerScreenState extends ConsumerState<DoorScannerScreen> {
  late final DoorController _door = DoorController(
    eventId: widget.eventId,
    repo: ref.read(manageRepositoryProvider),
    store: ref.read(doorStoreProvider),
  );
  Timer? _clear;
  var _showResult = false;

  @override
  void initState() {
    super.initState();
    _door.addListener(_changed);
    unawaited(_guard(_door.start));
  }

  @override
  void dispose() {
    _clear?.cancel();
    _door
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _guard(Future<void> Function() fn) async {
    try {
      await fn();
    } on ApiException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.message)));
      }
    }
  }

  Future<void> _onCode(String code) => _guard(() async {
    final outcome = await _door.scan(code);
    if (outcome == null || !mounted) return;
    unawaited(
      outcome.admitted
          ? HapticFeedback.mediumImpact()
          : HapticFeedback.heavyImpact(),
    );
    setState(() => _showResult = true);
    _clear?.cancel();
    _clear = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _showResult = false);
    });
  });

  Future<void> _manualEntry() async {
    final controller = TextEditingController();
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Enter ticket code'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Code under the QR'),
          onSubmitted: (v) => Navigator.pop(ctx, v),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Check'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (code != null) await _onCode(code);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final last = _door.last;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Door'),
        actions: [
          IconButton(
            tooltip: 'Type a code',
            icon: const Icon(Icons.keyboard),
            onPressed: _manualEntry,
          ),
          IconButton(
            tooltip: 'Sync now',
            icon: const Icon(Icons.sync),
            onPressed: () => _guard(_door.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          _StatusBar(door: _door),
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                ref.watch(doorCameraProvider)(
                  (code) => unawaited(_onCode(code)),
                ),
                if (_showResult && last != null) _ResultOverlay(outcome: last),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(NSpace.lg),
            child: Text(
              'Point the camera at the guest\'s QR code.',
              style: t.bodyMedium?.copyWith(color: NColors.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBar extends StatelessWidget {
  const _StatusBar({required this.door});
  final DoorController door;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final listAt = door.listAt;
    return Container(
      width: double.infinity,
      color: door.offline ? NColors.warning : NColors.surfaceHigh,
      padding: const EdgeInsets.symmetric(
        horizontal: NSpace.lg,
        vertical: NSpace.sm,
      ),
      child: DefaultTextStyle(
        style: t.bodyMedium!.copyWith(
          color: door.offline ? NColors.onAccent : NColors.textPrimary,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${door.checkedIn} of ${door.total} in',
              style: t.titleMedium?.copyWith(
                color: door.offline ? NColors.onAccent : null,
              ),
            ),
            Text(
              door.offline
                  ? 'Offline · checking against the list from '
                        '${listAt == null ? 'never' : DateFormat.Hm().format(listAt)}'
                        ' · ${door.pendingCount} to upload'
                  : 'Online${door.pendingCount > 0 ? ' · ${door.pendingCount} to upload' : ''}',
            ),
            if (door.conflicts > 0)
              Text(
                '${door.conflicts} ticket(s) let in offline had already been '
                'used at another door.',
                style: t.bodySmall?.copyWith(color: NColors.danger),
              ),
          ],
        ),
      ),
    );
  }
}

class _ResultOverlay extends StatelessWidget {
  const _ResultOverlay({required this.outcome});
  final ScanOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final (color, icon, title) = switch (outcome.result) {
      CheckInResult.admitted => (NColors.success, Icons.check_circle, 'Let in'),
      CheckInResult.alreadyCheckedIn => (
        NColors.danger,
        Icons.block,
        'Already used',
      ),
      CheckInResult.voided => (NColors.danger, Icons.block, 'Refunded ticket'),
      CheckInResult.wrongEvent => (
        NColors.warning,
        Icons.event_busy,
        'Ticket for another event',
      ),
      CheckInResult.notFound => (
        NColors.danger,
        Icons.help_outline,
        'Not a valid ticket',
      ),
    };
    final t = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      label: title,
      child: ColoredBox(
        color: color.withValues(alpha: 0.92),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 96, color: NColors.onAccent),
              const SizedBox(height: NSpace.md),
              Text(
                title,
                style: t.headlineMedium?.copyWith(color: NColors.onAccent),
              ),
              if (outcome.tierName != null)
                Text(
                  outcome.tierName!,
                  style: t.titleMedium?.copyWith(color: NColors.onAccent),
                ),
              if (outcome.offline)
                Text(
                  'Checked offline',
                  style: t.bodyMedium?.copyWith(color: NColors.onAccent),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
