import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Saved venues and events, kept on device until accounts sync them.
class SavedItems {
  const SavedItems({this.venues = const {}, this.events = const {}});
  final Set<String> venues;
  final Set<String> events;
}

final savedProvider = AsyncNotifierProvider<SavedController, SavedItems>(
  SavedController.new,
);

class SavedController extends AsyncNotifier<SavedItems> {
  static const _venuesKey = 'saved_venues';
  static const _eventsKey = 'saved_events';

  @override
  Future<SavedItems> build() async {
    final prefs = await SharedPreferences.getInstance();
    return SavedItems(
      venues: (prefs.getStringList(_venuesKey) ?? const []).toSet(),
      events: (prefs.getStringList(_eventsKey) ?? const []).toSet(),
    );
  }

  Future<void> toggleVenue(String id) => _toggle(_venuesKey, id, venue: true);
  Future<void> toggleEvent(String id) => _toggle(_eventsKey, id, venue: false);

  Future<void> _toggle(String key, String id, {required bool venue}) async {
    final current = state.value ?? const SavedItems();
    final set = {...(venue ? current.venues : current.events)};
    set.contains(id) ? set.remove(id) : set.add(id);
    state = AsyncData(
      venue
          ? SavedItems(venues: set, events: current.events)
          : SavedItems(venues: current.venues, events: set),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, set.toList());
  }
}
