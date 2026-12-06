import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/theme/tokens.dart';
import '../../core/widgets/cover_image.dart';
import '../../core/widgets/states.dart';
import 'ticketing.dart';

class TicketsScreen extends ConsumerWidget {
  const TicketsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context).textTheme;
    final tickets = ref.watch(myTicketsProvider);
    return Scaffold(
      appBar: AppBar(title: Text('Tickets', style: t.headlineMedium)),
      body: switch (tickets) {
        AsyncData(value: null) => EmptyState(
          icon: Icons.qr_code_2_rounded,
          title: 'Sign in to see your tickets',
          message: 'Tickets you buy show up here with a QR code that works offline at the door.',
          action: FilledButton(
            onPressed: () => context.push('/auth?mode=login'),
            child: const Text('Sign in'),
          ),
        ),
        AsyncData(:final value?) when value.tickets.isEmpty => RefreshIndicator(
          onRefresh: () => ref.refresh(myTicketsProvider.future),
          child: ListView(
            children: [
              SizedBox(
                height: 420,
                child: EmptyState(
                  icon: Icons.qr_code_2_rounded,
                  title: 'No tickets yet',
                  message: 'Tickets you buy show up here with a QR code that works offline at the door.',
                  action: OutlinedButton(
                    onPressed: () => context.go('/tonight'),
                    child: const Text('Find something tonight'),
                  ),
                ),
              ),
            ],
          ),
        ),
        AsyncData(:final value?) => RefreshIndicator(
          onRefresh: () => ref.refresh(myTicketsProvider.future),
          child: _TicketList(data: value),
        ),
        AsyncError(:final error) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(myTicketsProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }
}

class _TicketList extends StatelessWidget {
  const _TicketList({required this.data});
  final MyTickets data;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final now = DateTime.now();
    final upcoming = data.tickets.where((x) => !x.isPastAt(now)).toList();
    final past = data.tickets.where((x) => x.isPastAt(now)).toList();
    return ListView(
      padding: const EdgeInsets.all(NSpace.lg),
      children: [
        if (data.cachedAt != null)
          Padding(
            padding: const EdgeInsets.only(bottom: NSpace.md),
            child: Text(
              'Offline · saved ${DateFormat.MMMd().add_Hm().format(data.cachedAt!)}. '
              'QR codes still work.',
              style: t.bodySmall?.copyWith(color: NColors.warning),
            ),
          ),
        for (final ticket in upcoming) _TicketCard(ticket: ticket),
        if (past.isNotEmpty) ...[
          const SizedBox(height: NSpace.lg),
          Text('Past', style: t.titleMedium),
          const SizedBox(height: NSpace.sm),
          for (final ticket in past) _TicketCard(ticket: ticket, past: true),
        ],
      ],
    );
  }
}

class _TicketCard extends StatelessWidget {
  const _TicketCard({required this.ticket, this.past = false});
  final MyTicket ticket;
  final bool past;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final when = DateFormat.MMMEd().add_Hm().format(ticket.startsAt);
    return Opacity(
      opacity: past ? 0.55 : 1,
      child: Card(
        margin: const EdgeInsets.only(bottom: NSpace.md),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              fullscreenDialog: true,
              builder: (_) => TicketQrScreen(ticket: ticket),
            ),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                height: 112,
                child: CoverImage(url: ticket.coverImageUrl, gradient: false),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(NSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ticket.eventTitle,
                        style: t.titleMedium,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: NSpace.xs),
                      Text(
                        '$when · ${ticket.venueName}',
                        style: t.bodySmall?.copyWith(
                          color: NColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: NSpace.xs),
                      Text(
                        ticket.isUsed
                            ? '${ticket.tierName} · checked in'
                            : ticket.tierName,
                        style: t.bodySmall?.copyWith(
                          color: ticket.isUsed
                              ? NColors.textMuted
                              : NColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(right: NSpace.md),
                child: Icon(Icons.qr_code_2_rounded, color: NColors.accent),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen QR for the door. The page is light so scanners read it in a
/// dark room.
class TicketQrScreen extends StatefulWidget {
  const TicketQrScreen({super.key, required this.ticket});
  final MyTicket ticket;

  @override
  State<TicketQrScreen> createState() => _TicketQrScreenState();
}

class _TicketQrScreenState extends State<TicketQrScreen> {
  @override
  void initState() {
    super.initState();
    // Keep the system bars light-on-white while the QR is shown.
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.dark);
  }

  @override
  void dispose() {
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ticket = widget.ticket;
    final t = Theme.of(context).textTheme;
    const ink = Color(0xFF0B0B10);
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: ink,
        title: Text(
          ticket.tierName,
          style: t.titleMedium?.copyWith(color: ink),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(NSpace.xl),
          children: [
            Text(
              ticket.eventTitle,
              style: t.headlineSmall?.copyWith(color: ink),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: NSpace.xs),
            Text(
              '${DateFormat.MMMMEEEEd().add_Hm().format(ticket.startsAt)}\n'
              '${ticket.venueName} · ${ticket.venueAddress}',
              style: t.bodyMedium?.copyWith(color: Colors.black54),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: NSpace.xl),
            Center(
              child: Semantics(
                label: 'Ticket QR code',
                child: QrImageView(
                  data: ticket.code,
                  size: 280,
                  backgroundColor: Colors.white,
                  errorCorrectionLevel: QrErrorCorrectLevel.M,
                ),
              ),
            ),
            const SizedBox(height: NSpace.lg),
            Text(
              ticket.isUsed
                  ? 'Checked in ${DateFormat.Hm().format(ticket.checkedInAt!)}'
                  : 'Show this at the door. Turn your brightness up.',
              style: t.bodyMedium?.copyWith(
                color: ticket.isUsed ? NColors.danger : Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: NSpace.sm),
            SelectableText(
              // Full code, for the door to type in if the QR won't scan.
              ticket.code,
              style: t.bodyLarge?.copyWith(
                color: Colors.black54,
                fontFamily: 'monospace',
                letterSpacing: 1,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
