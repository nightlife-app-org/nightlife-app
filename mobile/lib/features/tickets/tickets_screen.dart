import 'package:material_ui/material_ui.dart';

import '../../core/widgets/states.dart';

/// Tickets bought in-app will live here and work offline at the door
/// (roadmap phase 3: Stripe checkout, QR tickets, wallet passes).
class TicketsScreen extends StatelessWidget {
  const TicketsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('Tickets', style: Theme.of(context).textTheme.headlineMedium),
    ),
    body: const EmptyState(
      icon: Icons.qr_code_2_rounded,
      title: 'No tickets yet',
      message: 'Tickets you buy show up here with a QR code that works offline at the door.',
    ),
  );
}
