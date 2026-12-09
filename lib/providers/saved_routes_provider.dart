import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/saved_route_model.dart';
import '../services/database_service.dart';

/// State of the Saved Routes feature.
class SavedRoutesState {
  final List<SavedRoute> routes;
  final bool isLoading;
  final String? error;

  const SavedRoutesState({
    this.routes = const [],
    this.isLoading = false,
    this.error,
  });

  SavedRoutesState copyWith({
    List<SavedRoute>? routes,
    bool? isLoading,
    String? error,
  }) {
    return SavedRoutesState(
      routes: routes ?? this.routes,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

class SavedRoutesNotifier extends StateNotifier<SavedRoutesState> {
  SavedRoutesNotifier() : super(const SavedRoutesState(isLoading: true)) {
    loadRoutes();
  }

  /// Load all routes from the database.
  Future<void> loadRoutes() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final routes = await DatabaseService.instance.fetchAllRoutes();
      state = state.copyWith(routes: routes, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: 'Failed to load saved routes: $e');
    }
  }

  /// Save a new route and reload the list.
  Future<void> saveRoute(SavedRoute route) async {
    try {
      await DatabaseService.instance.insertRoute(route);
      await loadRoutes();
    } catch (e) {
      state = state.copyWith(error: 'Failed to save route: $e');
    }
  }

  /// Delete a route and reload the list.
  Future<void> deleteRoute(int id) async {
    try {
      await DatabaseService.instance.deleteRoute(id);
      await loadRoutes();
    } catch (e) {
      state = state.copyWith(error: 'Failed to delete route: $e');
    }
  }
  
  /// Rename a route and reload the list.
  Future<void> renameRoute(int id, String newName) async {
    try {
      await DatabaseService.instance.renameRoute(id, newName);
      await loadRoutes();
    } catch (e) {
      state = state.copyWith(error: 'Failed to rename route: $e');
    }
  }

  /// Record that a route was started (updates lastUsed and useCount).
  Future<void> logRouteUsage(int id) async {
    try {
      await DatabaseService.instance.updateLastUsed(id);
      await loadRoutes();
    } catch (e) {
      // Non-fatal, just log
      print('Failed to update route usage: $e');
    }
  }
}

/// Global provider for managing saved routes.
final savedRoutesProvider =
    StateNotifierProvider<SavedRoutesNotifier, SavedRoutesState>((ref) {
  return SavedRoutesNotifier();
});
