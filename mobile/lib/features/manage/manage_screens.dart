import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/api_exception.dart';
import '../../core/format.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/states.dart';
import '../tickets/buy_tickets_sheet.dart';
import '../tickets/ticketing.dart';
import 'manage_repository.dart';

void _toast(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

/// Venue tools home: the venues this person owns or works at.
class ManageHomeScreen extends ConsumerWidget {
  const ManageHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venues = ref.watch(myVenuesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Venue tools')),
      body: switch (venues) {
        AsyncData(:final value) when value.isEmpty => const EmptyState(
          icon: Icons.storefront_outlined,
          title: 'No venues yet',
          message: 'When a venue adds you as owner or staff, it shows up here.',
        ),
        AsyncData(:final value) => ListView(
          padding: const EdgeInsets.all(NSpace.lg),
          children: [
            for (final v in value)
              Card(
                child: ListTile(
                  title: Text(v.name),
                  subtitle: Text(
                    '${v.city} · ${v.isOwner ? 'Owner' : 'Staff'}'
                    '${v.isApproved ? '' : ' · ${v.status}'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.push('/manage/venues/${v.id}'),
                ),
              ),
          ],
        ),
        AsyncError(:final error) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(myVenuesProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class ManageVenueScreen extends ConsumerWidget {
  const ManageVenueScreen({super.key, required this.venueId});
  final String venueId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venue = ref
        .watch(myVenuesProvider)
        .value
        ?.where((v) => v.id == venueId)
        .firstOrNull;
    final upcoming = ref.watch(
      managedEventsProvider((venueId: venueId, past: false)),
    );
    final past = ref.watch(
      managedEventsProvider((venueId: venueId, past: true)),
    );
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(venue?.name ?? 'Venue')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/manage/venues/$venueId/new-event'),
        icon: const Icon(Icons.add),
        label: const Text('New event'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(managedEventsProvider)
            ..invalidate(payoutStatusProvider(venueId));
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            NSpace.lg,
            NSpace.lg,
            NSpace.lg,
            96,
          ),
          children: [
            if (venue != null && !venue.isApproved)
              _Notice(
                icon: Icons.hourglass_top,
                text:
                    'This venue is ${venue.status}. Events stay hidden from '
                    'the public until it is approved.',
              ),
            if (venue?.isOwner ?? false) _PayoutsCard(venueId: venueId),
            const SizedBox(height: NSpace.lg),
            Text('Upcoming', style: t.titleLarge),
            const SizedBox(height: NSpace.sm),
            ..._eventList(context, ref, upcoming, 'No upcoming events.'),
            const SizedBox(height: NSpace.xl),
            Text('Past', style: t.titleLarge),
            const SizedBox(height: NSpace.sm),
            ..._eventList(context, ref, past, 'Nothing yet.'),
          ],
        ),
      ),
    );
  }

  List<Widget> _eventList(
    BuildContext context,
    WidgetRef ref,
    AsyncValue<List<ManagedEvent>> events,
    String empty,
  ) => switch (events) {
    AsyncData(:final value) when value.isEmpty => [
      Text(
        empty,
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: NColors.textSecondary),
      ),
    ],
    AsyncData(:final value) => [
      for (final e in value) _EventStatsCard(venueId: venueId, item: e),
    ],
    AsyncError(:final error) => [Text(error.toString())],
    _ => [const LinearProgressIndicator()],
  };
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Card(
    color: NColors.surfaceHigh,
    child: Padding(
      padding: const EdgeInsets.all(NSpace.md),
      child: Row(
        children: [
          Icon(icon, color: NColors.warning),
          const SizedBox(width: NSpace.md),
          Expanded(child: Text(text)),
        ],
      ),
    ),
  );
}

class _PayoutsCard extends ConsumerStatefulWidget {
  const _PayoutsCard({required this.venueId});
  final String venueId;

  @override
  ConsumerState<_PayoutsCard> createState() => _PayoutsCardState();
}

class _PayoutsCardState extends ConsumerState<_PayoutsCard> {
  var _busy = false;

  Future<void> _onboard() async {
    setState(() => _busy = true);
    try {
      final url = await ref
          .read(manageRepositoryProvider)
          .onboardingLink(widget.venueId);
      await ref.read(launchCheckoutProvider)(Uri.parse(url));
    } on ApiException catch (e) {
      if (mounted) _toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(payoutStatusProvider(widget.venueId));
    final t = Theme.of(context).textTheme;
    final (icon, color, title, body, action) = switch (status) {
      AsyncData(:final value) when !value.paymentsAvailable => (
        Icons.info_outline,
        NColors.textSecondary,
        'Paid tickets are off',
        'Payments are not set up on this server yet. Free tickets work.',
        false,
      ),
      AsyncData(:final value) when value.chargesEnabled => (
        Icons.check_circle,
        NColors.success,
        'Payouts active',
        'Ticket money goes to your bank account through Stripe.',
        false,
      ),
      AsyncData(:final value) when value.connected => (
        Icons.pending_outlined,
        NColors.warning,
        'Payout setup in review',
        'Stripe is checking your details, or still needs something from you.',
        true,
      ),
      AsyncData() => (
        Icons.account_balance_outlined,
        NColors.accent,
        'Set up payouts to sell paid tickets',
        'Takes about 5 minutes on Stripe. You need ID and bank details.',
        true,
      ),
      _ => (
        Icons.account_balance_outlined,
        NColors.textMuted,
        'Payouts',
        '',
        false,
      ),
    };
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(NSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: color),
                const SizedBox(width: NSpace.md),
                Expanded(child: Text(title, style: t.titleMedium)),
              ],
            ),
            if (body.isNotEmpty) ...[
              const SizedBox(height: NSpace.sm),
              Text(
                body,
                style: t.bodyMedium?.copyWith(color: NColors.textSecondary),
              ),
            ],
            if (action) ...[
              const SizedBox(height: NSpace.md),
              FilledButton(
                onPressed: _busy ? null : _onboard,
                child: const Text('Continue on Stripe'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EventStatsCard extends StatelessWidget {
  const _EventStatsCard({required this.venueId, required this.item});
  final String venueId;
  final ManagedEvent item;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final e = item.event;
    final s = item.stats;
    return Card(
      margin: const EdgeInsets.only(bottom: NSpace.md),
      child: InkWell(
        borderRadius: const BorderRadius.all(NRadius.md),
        onTap: () => context.push('/manage/venues/$venueId/events/${e.id}'),
        child: Padding(
          padding: const EdgeInsets.all(NSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(e.title, style: t.titleMedium)),
                  if (item.status != 'published') _StatusChip(item.status),
                ],
              ),
              const SizedBox(height: NSpace.xs),
              Text(
                DateFormat.MMMEd().add_Hm().format(e.startsAt),
                style: t.bodySmall?.copyWith(color: NColors.textSecondary),
              ),
              const SizedBox(height: NSpace.md),
              StatsRow(stats: s),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip(this.status);
  final String status;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: NSpace.sm, vertical: 2),
    decoration: BoxDecoration(
      border: Border.all(color: NColors.warning),
      borderRadius: const BorderRadius.all(NRadius.pill),
    ),
    child: Text(
      status == 'draft' ? 'Draft' : 'Cancelled',
      style: Theme.of(context).textTheme.labelSmall
          ?.copyWith(color: NColors.warning),
    ),
  );
}

/// Sold, at the door, and revenue for one event.
class StatsRow extends StatelessWidget {
  const StatsRow({super.key, required this.stats});
  final EventStats stats;

  @override
  Widget build(BuildContext context) {
    final revenue = stats.sales.isEmpty
        ? '—'
        : stats.sales.map((l) => Fmt.money(l.gross, l.currency)).join(' + ');
    return Row(
      children: [
        _Stat(
          label: 'Sold',
          value: stats.capacity > 0
              ? '${stats.issued}/${stats.capacity}'
              : '${stats.issued}',
        ),
        _Stat(label: 'In the door', value: '${stats.checkedIn}'),
        _Stat(label: 'Revenue', value: revenue, flex: 2),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.flex = 1});
  final String label;
  final String value;
  final int flex;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Expanded(
      flex: flex,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: t.titleMedium, overflow: TextOverflow.ellipsis),
          Text(label, style: t.bodySmall?.copyWith(color: NColors.textMuted)),
        ],
      ),
    );
  }
}

class ManageEventScreen extends ConsumerWidget {
  const ManageEventScreen({
    super.key,
    required this.venueId,
    required this.eventId,
  });
  final String venueId;
  final String eventId;

  ManagedEvent? _find(WidgetRef ref) {
    for (final past in [false, true]) {
      final list = ref
          .watch(managedEventsProvider((venueId: venueId, past: past)))
          .value;
      final hit = list?.where((e) => e.event.id == eventId).firstOrNull;
      if (hit != null) return hit;
    }
    return null;
  }

  Future<void> _setStatus(
    BuildContext context,
    WidgetRef ref,
    String status,
  ) async {
    try {
      await ref.read(manageRepositoryProvider).updateEvent(eventId, {
        'status': status,
      });
      ref.invalidate(managedEventsProvider);
    } on ApiException catch (e) {
      if (context.mounted) _toast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final item = _find(ref);
    final tiers = ref.watch(managedTiersProvider(eventId));
    final t = Theme.of(context).textTheme;
    if (item == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final isDraft = item.status == 'draft';
    return Scaffold(
      appBar: AppBar(title: Text(item.event.title)),
      body: RefreshIndicator(
        onRefresh: () async {
          ref
            ..invalidate(managedEventsProvider)
            ..invalidate(managedTiersProvider(eventId));
        },
        child: ListView(
          padding: const EdgeInsets.all(NSpace.lg),
          children: [
            Text(
              DateFormat.MMMMEEEEd().add_Hm().format(item.event.startsAt),
              style: t.bodyMedium?.copyWith(color: NColors.textSecondary),
            ),
            const SizedBox(height: NSpace.lg),
            StatsRow(stats: item.stats),
            const SizedBox(height: NSpace.lg),
            FilledButton.icon(
              onPressed: () =>
                  context.push('/manage/venues/$venueId/events/$eventId/door'),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Open door scanner'),
            ),
            const SizedBox(height: NSpace.sm),
            OutlinedButton(
              onPressed: () =>
                  _setStatus(context, ref, isDraft ? 'published' : 'draft'),
              child: Text(
                isDraft ? 'Publish event' : 'Unpublish (back to draft)',
              ),
            ),
            const SizedBox(height: NSpace.xl),
            Row(
              children: [
                Expanded(child: Text('Ticket types', style: t.titleLarge)),
                TextButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    showDragHandle: true,
                    builder: (_) => TierFormSheet(
                      eventId: eventId,
                      currency: item.event.currency ?? 'PYG',
                    ),
                  ),
                  icon: const Icon(Icons.add),
                  label: const Text('Add'),
                ),
              ],
            ),
            ...switch (tiers) {
              AsyncData(:final value) when value.isEmpty => [
                Text(
                  'No ticket types yet. Add one to start selling, or leave '
                  'it empty for pay-at-the-door events.',
                  style: t.bodyMedium?.copyWith(color: NColors.textSecondary),
                ),
              ],
              AsyncData(:final value) => [
                for (final m in value)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.tier.name),
                    subtitle: Text(
                      '${Fmt.money(m.tier.price, m.tier.currency)} · '
                      '${m.sold}/${m.capacity} sold',
                    ),
                    trailing: Text(switch (m.tier.status) {
                      TierStatus.onSale => 'On sale',
                      TierStatus.soldOut => 'Sold out',
                      TierStatus.notStarted => 'Scheduled',
                      TierStatus.ended => 'Ended',
                    }),
                    onTap: () => _editCapacity(context, ref, m),
                  ),
              ],
              AsyncError(:final error) => [Text(error.toString())],
              _ => [const LinearProgressIndicator()],
            },
          ],
        ),
      ),
    );
  }

  Future<void> _editCapacity(
    BuildContext context,
    WidgetRef ref,
    ManagedTier m,
  ) async {
    final controller = TextEditingController(text: '${m.capacity}');
    final value = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${m.tier.name} capacity'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(helperText: '${m.sold} already sold'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () =>
                Navigator.pop(ctx, int.tryParse(controller.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (value == null) return;
    try {
      await ref.read(manageRepositoryProvider).updateTier(m.tier.id, {
        'capacity': value,
      });
      ref
        ..invalidate(managedTiersProvider(eventId))
        ..invalidate(managedEventsProvider);
    } on ApiException catch (e) {
      if (context.mounted) _toast(context, e.message);
    }
  }
}

class TierFormSheet extends ConsumerStatefulWidget {
  const TierFormSheet({
    super.key,
    required this.eventId,
    required this.currency,
  });
  final String eventId;
  final String currency;

  @override
  ConsumerState<TierFormSheet> createState() => _TierFormSheetState();
}

class _TierFormSheetState extends ConsumerState<TierFormSheet> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _price = TextEditingController(text: '0');
  final _capacity = TextEditingController(text: '100');
  final _max = TextEditingController(text: '6');
  var _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _price, _capacity, _max]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref.read(manageRepositoryProvider).createTier(widget.eventId, {
        'name': _name.text.trim(),
        'price': double.parse(_price.text.trim()),
        'currency': widget.currency,
        'capacity': int.parse(_capacity.text.trim()),
        'maxPerOrder': int.parse(_max.text.trim()),
      });
      ref
        ..invalidate(managedTiersProvider(widget.eventId))
        ..invalidate(managedEventsProvider)
        ..invalidate(eventTiersProvider(widget.eventId));
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) _toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String? _number(String? v, {bool decimal = false, int min = 0}) {
    final n = decimal ? double.tryParse(v ?? '') : int.tryParse(v ?? '');
    if (n == null || n < min) return 'Enter a number';
    return null;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      NSpace.lg,
      0,
      NSpace.lg,
      NSpace.lg + MediaQuery.of(context).viewInsets.bottom,
    ),
    child: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'New ticket type',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: NSpace.md),
          TextFormField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'General admission',
            ),
            validator: (v) =>
                (v?.trim().length ?? 0) < 2 ? 'Give it a name' : null,
          ),
          TextFormField(
            controller: _price,
            decoration: InputDecoration(
              labelText: 'Price (${widget.currency}), 0 for free',
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: (v) => _number(v, decimal: true),
          ),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _capacity,
                  decoration: const InputDecoration(labelText: 'How many'),
                  keyboardType: TextInputType.number,
                  validator: (v) => _number(v, min: 1),
                ),
              ),
              const SizedBox(width: NSpace.md),
              Expanded(
                child: TextFormField(
                  controller: _max,
                  decoration: const InputDecoration(labelText: 'Max per order'),
                  keyboardType: TextInputType.number,
                  validator: (v) => _number(v, min: 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: NSpace.lg),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Text('Add ticket type'),
          ),
        ],
      ),
    ),
  );
}

/// Minimal event creation: details can be edited later.
class EventFormScreen extends ConsumerStatefulWidget {
  const EventFormScreen({super.key, required this.venueId});
  final String venueId;

  @override
  ConsumerState<EventFormScreen> createState() => _EventFormScreenState();
}

class _EventFormScreenState extends ConsumerState<EventFormScreen> {
  final _form = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _lineup = TextEditingController();
  late DateTime _start = _defaultStart();
  var _hours = 6;
  var _busy = false;

  static DateTime _defaultStart() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day + 1, 23);
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _lineup.dispose();
    super.dispose();
  }

  Future<void> _pickStart() async {
    final day = await showDatePicker(
      context: context,
      initialDate: _start,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (day == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_start),
    );
    if (time == null) return;
    setState(
      () => _start = DateTime(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ),
    );
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final event = await ref.read(manageRepositoryProvider).createEvent(
        widget.venueId,
        {
          'title': _title.text.trim(),
          'description': _description.text.trim(),
          'startsAt': _start.toUtc().toIso8601String(),
          'endsAt': _start
              .add(Duration(hours: _hours))
              .toUtc()
              .toIso8601String(),
          'lineup': [
            for (final a in _lineup.text.split(','))
              if (a.trim().isNotEmpty) a.trim(),
          ],
          'status': 'draft',
        },
      );
      ref.invalidate(managedEventsProvider);
      if (mounted) {
        context.pushReplacement(
          '/manage/venues/${widget.venueId}/events/${event.id}',
        );
      }
    } on ApiException catch (e) {
      if (mounted) _toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('New event')),
    body: Form(
      key: _form,
      child: ListView(
        padding: const EdgeInsets.all(NSpace.lg),
        children: [
          TextFormField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Title'),
            validator: (v) =>
                (v?.trim().length ?? 0) < 2 ? 'Give it a title' : null,
          ),
          const SizedBox(height: NSpace.md),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.schedule, color: NColors.accent),
            title: Text(DateFormat.MMMMEEEEd().add_Hm().format(_start)),
            subtitle: const Text('Doors open'),
            onTap: _pickStart,
          ),
          DropdownButtonFormField<int>(
            initialValue: _hours,
            decoration: const InputDecoration(labelText: 'Length'),
            items: [
              for (final h in [3, 4, 5, 6, 7, 8, 10, 12])
                DropdownMenuItem(value: h, child: Text('$h hours')),
            ],
            onChanged: (h) => setState(() => _hours = h ?? 6),
          ),
          const SizedBox(height: NSpace.md),
          TextFormField(
            controller: _lineup,
            decoration: const InputDecoration(
              labelText: 'Line-up',
              helperText: 'Separate artists with commas',
            ),
          ),
          const SizedBox(height: NSpace.md),
          TextFormField(
            controller: _description,
            decoration: const InputDecoration(labelText: 'About'),
            maxLines: 4,
          ),
          const SizedBox(height: NSpace.xl),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: const Text('Save as draft'),
          ),
          const SizedBox(height: NSpace.sm),
          Text(
            'Add ticket types, then publish when it is ready.',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: NColors.textSecondary),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );
}
