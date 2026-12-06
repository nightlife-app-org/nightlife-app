import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/states.dart';
import '../manage/manage_repository.dart';
import '../tickets/ticketing.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text('Profile', style: t.headlineMedium)),
      body: switch (auth) {
        AsyncData(value: null) => EmptyState(
          icon: Icons.person_outline,
          title: 'Your nights, in one place',
          message: 'Sign in to buy tickets, sync saved venues and get alerts for events you follow.',
          action: Column(
            children: [
              FilledButton(
                onPressed: () => context.push('/auth?mode=register'),
                child: const Text('Create account'),
              ),
              const SizedBox(height: NSpace.md),
              OutlinedButton(
                onPressed: () => context.push('/auth?mode=login'),
                child: const Text('Sign in'),
              ),
            ],
          ),
        ),
        AsyncData(:final value?) => ListView(
          padding: const EdgeInsets.all(NSpace.lg),
          children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: NColors.accent.withValues(alpha: 0.2),
              child: Text(
                value.displayName.characters.first.toUpperCase(),
                style: t.headlineMedium?.copyWith(color: NColors.accent),
              ),
            ),
            const SizedBox(height: NSpace.md),
            Text(
              value.displayName,
              style: t.titleLarge,
              textAlign: TextAlign.center,
            ),
            Text(
              value.email,
              style: t.bodyMedium?.copyWith(color: NColors.textSecondary),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: NSpace.xl),
            const Divider(),
            const _VenueToolsTile(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sign out'),
              onTap: () async {
                await ref.read(ticketsCacheProvider).clear();
                await ref.read(authControllerProvider.notifier).logout();
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: NColors.danger),
              title: const Text(
                'Delete account',
                style: TextStyle(color: NColors.danger),
              ),
              onTap: () => _confirmDelete(context, ref),
            ),
          ],
        ),
        AsyncError(:final error) => ErrorState(
          error: error,
          onRetry: () => ref.invalidate(authControllerProvider),
        ),
        _ => const Center(child: CircularProgressIndicator()),
      },
    );
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your account?'),
        content: const Text(
          'This permanently removes your profile and signs you out on every device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Delete',
              style: TextStyle(color: NColors.danger),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(authControllerProvider.notifier).deleteAccount();
      await ref.read(ticketsCacheProvider).clear();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    }
  }
}

/// Shown only to people who own or work at a venue.
class _VenueToolsTile extends ConsumerWidget {
  const _VenueToolsTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final venues = ref.watch(myVenuesProvider).value ?? const [];
    if (venues.isEmpty) return const SizedBox.shrink();
    return ListTile(
      leading: const Icon(Icons.storefront_outlined, color: NColors.accent),
      title: const Text('Venue tools'),
      subtitle: Text(
        venues.length == 1 ? venues.first.name : '${venues.length} venues',
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.push('/manage'),
    );
  }
}
