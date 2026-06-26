import 'dart:async';
import 'package:flutter/material.dart';
import '../services/connectivity_service.dart';
import '../services/sync_service.dart';

/// Bandeau discret affiché en bas de l'écran indiquant l'état de la
/// connexion et le nombre d'enregistrements en attente de synchronisation.
///
/// Usage : wrappez votre Scaffold.body avec [SyncStatusBanner] :
/// ```dart
/// body: SyncStatusBanner(child: MonContent()),
/// ```
class SyncStatusBanner extends StatefulWidget {
  final Widget child;
  const SyncStatusBanner({super.key, required this.child});

  @override
  State<SyncStatusBanner> createState() => _SyncStatusBannerState();
}

class _SyncStatusBannerState extends State<SyncStatusBanner>
    with SingleTickerProviderStateMixin {
  late StreamSubscription<bool> _connectivitySub;
  bool _isConnected = false;
  int  _pendingCount = 0;
  late AnimationController _animController;
  late Animation<double>   _fadeAnim;

  @override
  void initState() {
    super.initState();
    _isConnected = ConnectivityService.instance.isConnected;
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeInOut);

    _refreshPending();

    _connectivitySub =
        ConnectivityService.instance.onConnectivityChanged.listen((connected) {
      if (mounted) {
        setState(() => _isConnected = connected);
        _refreshPending();
        // Affiche le bandeau 3 secondes puis le cache si tout est synchro
        _animController.forward();
        if (connected) {
          Future.delayed(const Duration(seconds: 3), () {
            if (mounted && _pendingCount == 0) _animController.reverse();
          });
        }
      }
    });

    // Affiche le bandeau uniquement si hors-ligne ou si données en attente
    if (!_isConnected || _pendingCount > 0) {
      _animController.forward();
    }
  }

  Future<void> _refreshPending() async {
    final count = await SyncService.instance.pendingCount();
    if (mounted) setState(() => _pendingCount = count);
  }

  @override
  void dispose() {
    _connectivitySub.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: FadeTransition(
            opacity: _fadeAnim,
            child: _buildBanner(context),
          ),
        ),
      ],
    );
  }

  Widget _buildBanner(BuildContext context) {
    final isOffline = !_isConnected;
    final color  = isOffline ? const Color(0xFFD32F2F) : const Color(0xFF388E3C);
    final icon   = isOffline ? Icons.cloud_off_rounded : Icons.cloud_done_rounded;
    final label  = isOffline
        ? 'Hors-ligne · $_pendingCount modification(s) en attente'
        : _pendingCount > 0
            ? 'Synchronisation en cours...'
            : 'Connecté · Données synchronisées';

    return Material(
      color: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color,
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.4),
              blurRadius: 8,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              if (!isOffline && _pendingCount > 0)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              if (isOffline)
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(60, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: () => SyncService.instance.forceSync(),
                  child: const Text('Réessayer',
                      style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
