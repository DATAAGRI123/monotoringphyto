import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Surveille en permanence la connexion réseau.
/// Expose un [Stream<bool>] et une méthode [isConnected] synchrone.
class ConnectivityService {
  static final ConnectivityService instance = ConnectivityService._internal();
  ConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();
  final StreamController<bool> _controller =
      StreamController<bool>.broadcast();

  bool _isConnected = false;
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  /// Démarre l'écoute de la connectivité. Appeler une seule fois au lancement.
  Future<void> init() async {
    // Vérification initiale
    final results = await _connectivity.checkConnectivity();
    _isConnected = _hasConnection(results);
    _controller.add(_isConnected);

    // Écoute des changements
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      final connected = _hasConnection(results);
      if (connected != _isConnected) {
        _isConnected = connected;
        _controller.add(_isConnected);
      }
    });
  }

  bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((r) =>
        r == ConnectivityResult.mobile ||
        r == ConnectivityResult.wifi ||
        r == ConnectivityResult.ethernet);
  }

  /// `true` si le téléphone est actuellement connecté.
  bool get isConnected => _isConnected;

  /// Stream qui émet `true` quand la connexion est établie, `false` quand perdue.
  Stream<bool> get onConnectivityChanged => _controller.stream;

  void dispose() {
    _subscription?.cancel();
    _controller.close();
  }
}
