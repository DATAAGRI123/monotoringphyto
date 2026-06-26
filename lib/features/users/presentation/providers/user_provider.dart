import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/services/connectivity_service.dart';
import '../../../../core/services/storage_service.dart';
import '../../data/models/user_model.dart';
import '../../data/repositories/user_repository.dart';

final userRepositoryProvider = Provider<UserRepository>((ref) => UserRepository());

// Auth state
class AuthState {
  final UserModel? currentUser;
  final bool isLoading;
  final String? error;

  const AuthState({this.currentUser, this.isLoading = false, this.error});

  bool get isLoggedIn => currentUser != null;
  bool get isSuperUser => currentUser?.isSuperUser ?? false;
  bool get isAdmin => currentUser?.isAdmin ?? false;

  AuthState copyWith({UserModel? currentUser, bool? isLoading, String? error, bool clearUser = false}) => AuthState(
        currentUser: clearUser ? null : (currentUser ?? this.currentUser),
        isLoading: isLoading ?? this.isLoading,
        error: error,
      );
}

class AuthNotifier extends StateNotifier<AuthState> {
  final UserRepository _repo;

  AuthNotifier(this._repo) : super(const AuthState()) {
    _loadSavedSession();
  }

  Future<void> _loadSavedSession() async {
    final prefs = await SharedPreferences.getInstance();
    final userId = prefs.getInt('user_id');
    if (userId != null) {
      final user = await _repo.getById(userId);
      if (user != null) state = state.copyWith(currentUser: user);
    }
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final user = await _repo.login(email, password);
      if (user != null && user.id != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('user_id', user.id!);
        state = AuthState(currentUser: user);
        return true;
      }
      state = state.copyWith(isLoading: false, error: 'Email ou mot de passe incorrect');
      return false;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('user_id');
    state = const AuthState();
  }

  Future<void> updatePhoto(String? photoPath) async {
    final user = state.currentUser;
    if (user == null || user.id == null) return;

    // Upload vers Firebase Storage si connecté
    String? photoUrl = user.photoUrl;
    if (photoPath != null && ConnectivityService.instance.isConnected) {
      photoUrl = await StorageService.instance.uploadFile(
        photoPath,
        StorageService.userPhotoPath(user.id!),
      );
    }

    final updated = user.copyWith(
      photoPath: photoPath,
      photoUrl: photoUrl,
      clearPhoto: photoPath == null,
    );
    await _repo.update(updated);
    state = state.copyWith(currentUser: updated);
  }

  /// Retourne true si le mot de passe a été changé avec succès.
  Future<bool> updatePassword(String currentPassword, String newPassword) async {
    final user = state.currentUser;
    if (user == null || user.id == null) return false;
    final verified = await _repo.login(user.email, currentPassword);
    if (verified == null) return false;
    await _repo.update(user, newPassword: newPassword);
    return true;
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.read(userRepositoryProvider));
});

// Users list
final usersListProvider = FutureProvider<List<UserModel>>((ref) async {
  final repo = ref.read(userRepositoryProvider);
  return repo.getAll();
});
