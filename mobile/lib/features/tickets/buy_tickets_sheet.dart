import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api/api_exception.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../events/event.dart';
import 'ticketing.dart';

/// Opens Stripe Checkout. Swappable in tests.
final launchCheckoutProvider = Provider<Future<bool> Function(Uri)>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.inAppBrowserView),
);

/// Bottom bar on the event page: shows what's on sale and starts a purchase.
class TicketsCta extends ConsumerWidget {
  const TicketsCta({super.key, required this.event});
  final Event event;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tiers = ref.watch(eventTiersProvider(event.id));
    final (label, enabled) = switch (tiers) {
      AsyncData(:final value) when value.isEmpty => (
        event.priceFrom == null
            ? 'Free entry'
            : 'At the door · ${Fmt.price(event.priceFrom, event.currency)}',
        false,
      ),
      AsyncData(:final value)
          when value.any((t) => t.status == TierStatus.onSale) =>
        (_fromLabel(value), true),
      AsyncData(:final value)
          when value.every((t) => t.status == TierStatus.soldOut) =>
        ('Sold out', false),
      AsyncData(:final value)
          when value.any((t) => t.status == TierStatus.notStarted) =>
        (_startsLabel(value), false),
      AsyncData() => ('Sales closed', false),
      AsyncError() => ('Tickets unavailable · tap to retry', true),
      _ => ('Loading tickets…', false),
    };
    return SafeArea(
      minimum: const EdgeInsets.all(NSpace.lg),
      child: FilledButton(
        onPressed: !enabled
            ? null
            : () async {
                if (tiers is AsyncError) {
                  ref.invalidate(eventTiersProvider(event.id));
                  return;
                }
                final me = await ref.read(authControllerProvider.future);
                if (!context.mounted) return;
                if (me == null) {
                  unawaited(context.push('/auth?mode=login'));
                  return;
                }
                await showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => BuyTicketsSheet(event: event),
                );
              },
        child: Text(label),
      ),
    );
  }

  static String _fromLabel(List<TicketTier> tiers) {
    final onSale = tiers.where((t) => t.status == TierStatus.onSale).toList()
      ..sort((a, b) => a.price.compareTo(b.price));
    final cheapest = onSale.first;
    return cheapest.price == 0
        ? 'Get free tickets'
        : 'Get tickets · from ${Fmt.money(cheapest.price, cheapest.currency)}';
  }

  static String _startsLabel(List<TicketTier> tiers) {
    final starts = [
      for (final t in tiers)
        if (t.status == TierStatus.notStarted && t.salesStart != null)
          t.salesStart!,
    ]..sort();
    if (starts.isEmpty) return 'On sale soon';
    return 'On sale ${DateFormat.MMMd().add_Hm().format(starts.first)}';
  }
}

class BuyTicketsSheet extends ConsumerStatefulWidget {
  const BuyTicketsSheet({super.key, required this.event});
  final Event event;

  @override
  ConsumerState<BuyTicketsSheet> createState() => _BuyTicketsSheetState();
}

enum _Stage { picking, submitting, awaitingPayment, done }

class _BuyTicketsSheetState extends ConsumerState<BuyTicketsSheet>
    with WidgetsBindingObserver {
  final _qty = <String, int>{};
  var _stage = _Stage.picking;
  String? _error;
  Order? _order;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Coming back from the browser: check right away instead of waiting.
    if (state == AppLifecycleState.resumed &&
        _stage == _Stage.awaitingPayment) {
      unawaited(_checkOrder());
    }
  }

  int get _count => _qty.values.fold(0, (a, b) => a + b);

  Future<void> _buy(List<TicketTier> tiers) async {
    setState(() {
      _stage = _Stage.submitting;
      _error = null;
    });
    final repo = ref.read(ticketingRepositoryProvider);
    try {
      final result = await repo.createOrder(widget.event.id, _qty);
      _order = result.order;
      final url = result.checkoutUrl;
      if (url == null) return _finish();
      setState(() => _stage = _Stage.awaitingPayment);
      _poll = Timer.periodic(
        const Duration(seconds: 3),
        (_) => unawaited(_checkOrder()),
      );
      final opened = await ref.read(launchCheckoutProvider)(Uri.parse(url));
      if (!opened) throw ApiException('Couldn\'t open the payment page.');
    } on ApiException catch (e) {
      _poll?.cancel();
      if (!mounted) return;
      ref.invalidate(eventTiersProvider(widget.event.id));
      setState(() {
        _stage = _Stage.picking;
        _error = e.message;
      });
    }
  }

  Future<void> _checkOrder() async {
    final id = _order?.id;
    if (id == null || _stage != _Stage.awaitingPayment) return;
    try {
      final order = await ref.read(ticketingRepositoryProvider).order(id);
      if (!mounted) return;
      _order = order;
      switch (order.status) {
        case OrderStatus.paid:
          _finish();
        case OrderStatus.pending:
          break;
        case _:
          _poll?.cancel();
          ref.invalidate(eventTiersProvider(widget.event.id));
          setState(() {
            _stage = _Stage.picking;
            _error = 'The payment didn\'t go through. Nothing was charged.';
          });
      }
    } on ApiException {
      // Offline for a moment; the next tick retries.
    }
  }

  Future<void> _cancel() async {
    _poll?.cancel();
    final id = _order?.id;
    if (id != null) {
      try {
        await ref.read(ticketingRepositoryProvider).cancel(id);
      } on ApiException {
        // The hold expires on its own if this fails.
      }
    }
    ref.invalidate(eventTiersProvider(widget.event.id));
    if (mounted) {
      setState(() {
        _stage = _Stage.picking;
        _order = null;
      });
    }
  }

  void _finish() {
    _poll?.cancel();
    ref.invalidate(myTicketsProvider);
    ref.invalidate(eventTiersProvider(widget.event.id));
    if (mounted) setState(() => _stage = _Stage.done);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tiers = ref.watch(eventTiersProvider(widget.event.id));
    return Padding(
      padding: EdgeInsets.fromLTRB(
        NSpace.lg,
        0,
        NSpace.lg,
        NSpace.lg + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        child: switch (_stage) {
          _Stage.done => _Done(
            onView: () {
              Navigator.of(context).pop();
              context.go('/tickets');
            },
          ),
          _Stage.awaitingPayment => _Awaiting(
            order: _order!,
            onCancel: _cancel,
          ),
          _ => switch (tiers) {
            AsyncData(:final value) => _Picker(
              title: widget.event.title,
              tiers: value,
              qty: _qty,
              error: _error,
              busy: _stage == _Stage.submitting,
              onChanged: (id, n) => setState(() => _qty[id] = n),
              onBuy: _count == 0 ? null : () => _buy(value),
            ),
            AsyncError(:final error) => Padding(
              padding: const EdgeInsets.all(NSpace.xl),
              child: Text(error.toString(), style: t.bodyLarge),
            ),
            _ => const Padding(
              padding: EdgeInsets.all(NSpace.xxl),
              child: Center(child: CircularProgressIndicator()),
            ),
          },
        },
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({
    required this.title,
    required this.tiers,
    required this.qty,
    required this.error,
    required this.busy,
    required this.onChanged,
    required this.onBuy,
  });

  final String title;
  final List<TicketTier> tiers;
  final Map<String, int> qty;
  final String? error;
  final bool busy;
  final void Function(String tierId, int quantity) onChanged;
  final VoidCallback? onBuy;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final currency = tiers.isEmpty ? 'USD' : tiers.first.currency;
    final subtotal = tiers.fold<double>(
      0,
      (sum, tier) => sum + tier.price * (qty[tier.id] ?? 0),
    );
    final count = qty.values.fold(0, (a, b) => a + b);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: t.titleLarge),
        const SizedBox(height: NSpace.md),
        for (final tier in tiers)
          _TierRow(
            tier: tier,
            quantity: qty[tier.id] ?? 0,
            onChanged: busy ? null : (n) => onChanged(tier.id, n),
          ),
        if (error != null) ...[
          const SizedBox(height: NSpace.md),
          Text(error!, style: t.bodyMedium?.copyWith(color: NColors.danger)),
        ],
        const SizedBox(height: NSpace.lg),
        if (subtotal > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: NSpace.sm),
            child: Text(
              'A small service fee is added at checkout. '
              'Tickets are held for you for 30 minutes.',
              style: t.bodySmall?.copyWith(color: NColors.textSecondary),
            ),
          ),
        FilledButton(
          onPressed: busy ? null : onBuy,
          child: busy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(
                  count == 0
                      ? 'Choose tickets'
                      : subtotal == 0
                      ? 'Get $count free ${count == 1 ? 'ticket' : 'tickets'}'
                      : 'Continue to payment · ${Fmt.money(subtotal, currency)}',
                ),
        ),
      ],
    );
  }
}

class _TierRow extends StatelessWidget {
  const _TierRow({
    required this.tier,
    required this.quantity,
    required this.onChanged,
  });

  final TicketTier tier;
  final int quantity;
  final ValueChanged<int>? onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final max = tier.maxSelectable;
    final note = switch (tier.status) {
      TierStatus.onSale when tier.available <= 10 =>
        'Only ${tier.available} left',
      TierStatus.onSale => null,
      TierStatus.soldOut => 'Sold out',
      TierStatus.notStarted => 'Not on sale yet',
      TierStatus.ended => 'Sales ended',
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: NSpace.sm),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(tier.name, style: t.titleMedium),
                Text(
                  Fmt.money(tier.price, tier.currency),
                  style: t.bodyMedium?.copyWith(color: NColors.accent),
                ),
                if (tier.description.isNotEmpty)
                  Text(
                    tier.description,
                    style: t.bodySmall?.copyWith(color: NColors.textSecondary),
                  ),
                if (note != null)
                  Text(
                    note,
                    style: t.bodySmall?.copyWith(color: NColors.warning),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove one ${tier.name}',
            onPressed: onChanged == null || quantity == 0
                ? null
                : () => onChanged!(quantity - 1),
            icon: const Icon(Icons.remove_circle_outline),
          ),
          SizedBox(
            width: 28,
            child: Text(
              '$quantity',
              style: t.titleMedium,
              textAlign: TextAlign.center,
            ),
          ),
          IconButton(
            tooltip: 'Add one ${tier.name}',
            onPressed: onChanged == null || quantity >= max
                ? null
                : () => onChanged!(quantity + 1),
            icon: const Icon(Icons.add_circle_outline),
          ),
        ],
      ),
    );
  }
}

class _Awaiting extends StatelessWidget {
  const _Awaiting({required this.order, required this.onCancel});
  final Order order;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: NSpace.lg),
        const CircularProgressIndicator(),
        const SizedBox(height: NSpace.lg),
        Text('Finish paying in the browser', style: t.titleLarge),
        const SizedBox(height: NSpace.sm),
        Text(
          'Total ${Fmt.money(order.total, order.currency)}, including a '
          '${Fmt.money(order.fee, order.currency)} service fee. '
          'Your tickets appear here as soon as the payment clears.',
          style: t.bodyMedium?.copyWith(color: NColors.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: NSpace.lg),
        TextButton(onPressed: onCancel, child: const Text('Cancel order')),
      ],
    );
  }
}

class _Done extends StatelessWidget {
  const _Done({required this.onView});
  final VoidCallback onView;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: NSpace.lg),
        const Icon(
          Icons.check_circle_rounded,
          size: 56,
          color: NColors.success,
        ),
        const SizedBox(height: NSpace.md),
        Text('You\'re in', style: t.headlineSmall, textAlign: TextAlign.center),
        const SizedBox(height: NSpace.sm),
        Text(
          'Your tickets are in the Tickets tab and work offline at the door.',
          style: t.bodyMedium?.copyWith(color: NColors.textSecondary),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: NSpace.xl),
        FilledButton(onPressed: onView, child: const Text('View tickets')),
      ],
    );
  }
}
