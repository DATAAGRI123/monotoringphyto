import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'core/constants/app_colors.dart';
import 'core/constants/app_strings.dart';
import 'core/widgets/common_widgets.dart';
import 'core/widgets/sync_status_banner.dart';
import 'features/cultures/presentation/screens/cultures_screen.dart';
import 'features/monitoring/presentation/screens/monitoring_map_screen.dart';
import 'features/monitoring/presentation/screens/monitoring_screen.dart';
import 'features/monitoring/presentation/providers/monitoring_provider.dart';
import 'features/parcelles/presentation/screens/parcelles_screen.dart';
import 'features/ravageurs/presentation/screens/ravageurs_screen.dart';
import 'features/users/presentation/screens/users_screen.dart';
import 'core/services/storage_service.dart';
import 'features/users/presentation/providers/user_provider.dart';
import 'features/users/data/models/user_model.dart';

// Clé globale : tous les écrans s'en servent pour ouvrir le Drawer
final shellScaffoldKey = GlobalKey<ScaffoldState>();

// ── Index de contenu ──────────────────────────────────────────────────────────
// 0 = Carte surveillance   4 = Ravageurs
// 1 = Consultation         5 = Utilisateurs
// 2 = Parcelles
// 3 = Cultures

Color _accentForIndex(int i) {
  switch (i) {
    case 0:
    case 1:  return AppColors.monitoringColor;
    case 2:  return AppColors.parcelleColor;
    case 3:  return AppColors.cultureColor;
    case 4:  return AppColors.ravageurColor;
    case 5:  return AppColors.userColor;
    default: return AppColors.primary;
  }
}

List<Color> _gradientFor(Color accent) => [
  Color.lerp(Colors.black, accent, 0.18)!,
  Color.lerp(Colors.black, accent, 0.52)!,
  accent,
];

// ── AppShell ──────────────────────────────────────────────────────────────────

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _contentIndex = 1; // démarre sur Consultation
  int _lastNavIndex = 2; // dernier onglet surveillance sélectionné dans la TabBar

  int get _navBarIndex {
    if (_contentIndex == 0) return 1; // Carte
    if (_contentIndex == 1) return 2; // Consultation
    return _lastNavIndex;             // écran de gestion : garde l'onglet actif
  }

  void _onTabSelected(int i) {
    if (i == 0) {
      // Nouvelle surveillance → route modale
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SurveillanceFormScreen(
          onSaved: () => ref.invalidate(surveillancesListProvider),
        ),
      ));
    } else if (i == 1) {
      setState(() { _contentIndex = 0; _lastNavIndex = 1; });
    } else {
      setState(() { _contentIndex = 1; _lastNavIndex = 2; });
    }
  }

  void _onDrawerNavigate(int index) {
    setState(() => _contentIndex = index);
    shellScaffoldKey.currentState?.closeDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final isSuperUser = ref.watch(authProvider).isSuperUser;
    final accent = _accentForIndex(_contentIndex);

    return Scaffold(
      key: shellScaffoldKey,
      drawer: _AppDrawer(
        currentIndex: _contentIndex,
        isSuperUser: isSuperUser,
        accentColor: accent,
        onNavigate: _onDrawerNavigate,
      ),
      body: SyncStatusBanner(
        child: IndexedStack(
          index: _contentIndex,
          children: const [
            MonitoringMapScreen(),  // 0
            MonitoringScreen(),     // 1
            ParcellesScreen(),      // 2
            CulturesScreen(),       // 3
            RavageursScreen(),      // 4
            UsersScreen(),          // 5
          ],
        ),
      ),
      bottomNavigationBar: _FloatingNavBar(
        selectedIndex: _navBarIndex,
        onDestinationSelected: _onTabSelected,
      ),
    );
  }
}

// ── Floating navigation bar ───────────────────────────────────────────────────

class _FloatingNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const _FloatingNavBar({
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 28,
              offset: const Offset(0, 6),
            ),
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: NavigationBar(
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            shadowColor: Colors.transparent,
            elevation: 0,
            selectedIndex: selectedIndex,
            onDestinationSelected: onDestinationSelected,
            height: 66,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            animationDuration: const Duration(milliseconds: 250),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.add_circle_outline_rounded),
                selectedIcon: Icon(Icons.add_circle_rounded),
                label: 'Nouvelle',
              ),
              NavigationDestination(
                icon: Icon(Icons.map_outlined),
                selectedIcon: Icon(Icons.map_rounded),
                label: 'Carte',
              ),
              NavigationDestination(
                icon: Icon(Icons.list_alt_outlined),
                selectedIcon: Icon(Icons.list_alt_rounded),
                label: 'Consultation',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ── App Drawer ────────────────────────────────────────────────────────────────

class _AppDrawer extends ConsumerWidget {
  final int currentIndex;
  final bool isSuperUser;
  final Color accentColor;
  final ValueChanged<int> onNavigate;

  const _AppDrawer({
    required this.currentIndex,
    required this.isSuperUser,
    required this.accentColor,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).currentUser;

    return Drawer(
      backgroundColor: Colors.white,
      elevation: 0,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // ── Header animé ────────────────────────────────────────────────────
          AnimatedContainer(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeInOut,
            child: _DrawerHeader(user: user, accentColor: accentColor),
          ),

          // ── Items de navigation ─────────────────────────────────────────────
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              children: [
                const _SectionLabel('SURVEILLANCE'),
                _DrawerItem(
                  icon: Icons.map_rounded,
                  gradientColors: [
                    Color.lerp(Colors.black, AppColors.monitoringColor, 0.4)!,
                    AppColors.monitoringColor,
                  ],
                  title: 'Carte',
                  subtitle: 'Carte phytosanitaire',
                  selected: currentIndex == 0,
                  selectedColor: AppColors.monitoringColor,
                  onTap: () => onNavigate(0),
                ),
                _DrawerItem(
                  icon: Icons.list_alt_rounded,
                  gradientColors: [
                    Color.lerp(Colors.black, AppColors.monitoringColor, 0.4)!,
                    AppColors.monitoringColor,
                  ],
                  title: 'Consultations',
                  subtitle: 'Historique des surveillances',
                  selected: currentIndex == 1,
                  selectedColor: AppColors.monitoringColor,
                  onTap: () => onNavigate(1),
                ),
                const SizedBox(height: 4),
                const _SectionLabel('GESTION'),
                _DrawerItem(
                  icon: Icons.map_outlined,
                  gradientColors: const [Color(0xFF1B5E20), AppColors.parcelleColor],
                  title: 'Parcelles',
                  subtitle: 'Créer, modifier, supprimer',
                  selected: currentIndex == 2,
                  selectedColor: AppColors.parcelleColor,
                  onTap: () => onNavigate(2),
                ),
                _DrawerItem(
                  icon: Icons.eco_rounded,
                  gradientColors: const [Color(0xFF1B4A00), AppColors.cultureColor],
                  title: 'Cultures',
                  subtitle: 'Cultures et variétés',
                  selected: currentIndex == 3,
                  selectedColor: AppColors.cultureColor,
                  onTap: () => onNavigate(3),
                ),
                _DrawerItem(
                  icon: Icons.bug_report_rounded,
                  gradientColors: const [Color(0xFF4A0000), AppColors.ravageurColor],
                  title: 'Ravageurs',
                  subtitle: 'Créer, modifier, supprimer',
                  selected: currentIndex == 4,
                  selectedColor: AppColors.ravageurColor,
                  onTap: () => onNavigate(4),
                ),
                if (isSuperUser)
                  _DrawerItem(
                    icon: Icons.manage_accounts_rounded,
                    gradientColors: const [Color(0xFF1A0040), AppColors.userColor],
                    title: 'Utilisateurs',
                    subtitle: 'Gestion des comptes',
                    selected: currentIndex == 5,
                    selectedColor: AppColors.userColor,
                    onTap: () => onNavigate(5),
                  ),
                const Divider(height: 24, indent: 4, endIndent: 4),
                const _DrawerLogout(),
              ],
            ),
          ),

          // ── Footer ──────────────────────────────────────────────────────────
          Padding(
            padding: EdgeInsets.fromLTRB(
                16, 8, 16, MediaQuery.of(context).padding.bottom + 12),
            child: const Text(
              '© 2025 PhytoMonitor v1.0.0',
              style: TextStyle(
                  color: AppColors.textHint,
                  fontSize: 11,
                  fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Drawer header ─────────────────────────────────────────────────────────────

class _DrawerHeader extends ConsumerStatefulWidget {
  final UserModel? user;
  final Color accentColor;
  const _DrawerHeader({this.user, required this.accentColor});

  @override
  ConsumerState<_DrawerHeader> createState() => _DrawerHeaderState();
}

class _DrawerHeaderState extends ConsumerState<_DrawerHeader> {
  final _picker = ImagePicker();

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 600,
      );
      if (picked == null) return;
      // Copier vers stockage permanent (évite la disparition du cache)
      final permanentPath = await StorageService.persistImage(
        picked.path,
        subfolder: 'photos/users',
      );
      if (permanentPath == null) {
        if (mounted) showSnackBar(context, 'Impossible de lire la photo', isError: true);
        return;
      }
      await ref.read(authProvider.notifier).updatePhoto(permanentPath);
      if (mounted) {
        Navigator.pop(context);
        showSnackBar(context, 'Photo mise à jour');
      }
    } catch (e) {
      if (mounted) showSnackBar(context, 'Erreur: $e', isError: true);
    }
  }

  void _onAvatarTap() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _ProfileSheet(
        onCamera: () => _pickPhoto(ImageSource.camera),
        onGallery: () => _pickPhoto(ImageSource.gallery),
        onChangePassword: () {
          Navigator.pop(ctx);
          _showPasswordDialog();
        },
      ),
    );
  }

  void _showPasswordDialog() {
    showDialog(
      context: context,
      builder: (ctx) => _PasswordDialog(
        onSave: (current, next) async {
          final nav = Navigator.of(ctx);
          final ok = await ref
              .read(authProvider.notifier)
              .updatePassword(current, next);
          if (!mounted) return;
          if (ok) {
            nav.pop();
            showSnackBar(context, 'Mot de passe modifié avec succès');
          } else {
            showSnackBar(context, 'Mot de passe actuel incorrect',
                isError: true);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final role = user?.role ?? 'agent';
    final isSuperUser = role == 'superuser';
    final isAdmin = role == 'admin';
    final roleAccent = isSuperUser
        ? AppColors.userColor
        : isAdmin
            ? AppColors.error
            : AppColors.primary;

    final photoPath = user?.photoPath;
    final photoUrl  = user?.photoUrl;
    final hasLocalPhoto =
        photoPath != null && photoPath.isNotEmpty && File(photoPath).existsSync();
    final hasNetworkPhoto = !hasLocalPhoto && (photoUrl != null && photoUrl.isNotEmpty);
    final initial =
        (user?.nom.isNotEmpty == true) ? user!.nom[0].toUpperCase() : '?';

    // Gradient dynamique basé sur l'écran courant
    final gradient = _gradientFor(widget.accentColor);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeInOut,
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
          20, MediaQuery.of(context).padding.top + 28, 20, 28),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          // ── Avatar cliquable ───────────────────────────────────────────────
          GestureDetector(
            onTap: _onAvatarTap,
            child: Stack(
              alignment: Alignment.bottomRight,
              children: [
                Container(
                  width: 110,
                  height: 110,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: hasLocalPhoto
                        ? Image.file(File(photoPath), fit: BoxFit.cover)
                        : hasNetworkPhoto
                            ? Image.network(photoUrl, fit: BoxFit.cover,
                                loadingBuilder: (_, child, progress) =>
                                    progress == null ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                errorBuilder: (_, __, ___) => _AvatarPlaceholder(initial: initial, color: roleAccent),
                              )
                            : _AvatarPlaceholder(initial: initial, color: roleAccent),
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                        color: widget.accentColor.withValues(alpha: 0.7),
                        width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.20),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: Icon(Icons.camera_alt_rounded,
                      size: 16, color: widget.accentColor),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ── Nom ────────────────────────────────────────────────────────────
          Text(
            user?.nom ?? 'Utilisateur',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 18,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            user?.email ?? '',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.75),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),

          // ── Badge rôle ─────────────────────────────────────────────────────
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
              border:
                  Border.all(color: Colors.white.withValues(alpha: 0.40), width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isSuperUser
                      ? Icons.shield_rounded
                      : isAdmin
                          ? Icons.admin_panel_settings_outlined
                          : Icons.person_outline_rounded,
                  color: Colors.white,
                  size: 15,
                ),
                const SizedBox(width: 6),
                Text(
                  isSuperUser
                      ? AppStrings.superUser
                      : isAdmin
                          ? AppStrings.admin
                          : AppStrings.agent,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ── Section label ─────────────────────────────────────────────────────────────

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel(this.label);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: AppColors.textHint,
            letterSpacing: 1.2,
          ),
        ),
      );
}

// ── Drawer item ───────────────────────────────────────────────────────────────

class _DrawerItem extends StatelessWidget {
  final IconData icon;
  final List<Color> gradientColors;
  final String title;
  final String subtitle;
  final bool selected;
  final Color selectedColor;
  final VoidCallback onTap;

  const _DrawerItem({
    required this.icon,
    required this.gradientColors,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.selectedColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 2),
        child: Material(
          color: selected
              ? selectedColor.withValues(alpha: 0.08)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  GradientIconBox(
                    icon: icon,
                    colors: gradientColors,
                    size: 42,
                    iconSize: 20,
                    borderRadius: 11,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: selected
                                ? selectedColor
                                : AppColors.textPrimary,
                          ),
                        ),
                        Text(
                          subtitle,
                          style: const TextStyle(
                              fontSize: 11, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (selected)
                    Container(
                      width: 4,
                      height: 36,
                      decoration: BoxDecoration(
                        color: selectedColor,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    )
                  else
                    const Icon(Icons.chevron_right_rounded,
                        color: AppColors.textHint, size: 20),
                ],
              ),
            ),
          ),
        ),
      );
}

// ── Logout ────────────────────────────────────────────────────────────────────

class _DrawerLogout extends ConsumerWidget {
  const _DrawerLogout();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: () async {
            final notifier = ref.read(authProvider.notifier);
            // Confirmer d'abord (context encore valide, pas de gap async)
            final ok = await ConfirmDialog.show(
              context,
              title: AppStrings.deconnexion,
              content: 'Voulez-vous vous déconnecter ?',
              confirmText: 'Déconnecter',
            );
            if (!ok) return;
            shellScaffoldKey.currentState?.closeDrawer();
            await notifier.logout();
          },
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.logout_rounded,
                      color: AppColors.error, size: 20),
                ),
                const SizedBox(width: 12),
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.deconnexion,
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.error),
                    ),
                    Text(
                      'Quitter la session',
                      style: TextStyle(
                          fontSize: 11, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

// ── Feuille de profil ─────────────────────────────────────────────────────────

class _ProfileSheet extends StatelessWidget {
  final VoidCallback onCamera;
  final VoidCallback onGallery;
  final VoidCallback onChangePassword;

  const _ProfileSheet({
    required this.onCamera,
    required this.onGallery,
    required this.onChangePassword,
  });

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 20),
                decoration: BoxDecoration(
                  color: AppColors.textHint.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const Text(
              'Mon profil',
              style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textPrimary),
            ),
            const SizedBox(height: 20),
            const Text(
              'PHOTO DE PROFIL',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textHint,
                  letterSpacing: 1.2),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _SheetButton(
                    icon: Icons.camera_alt_rounded,
                    label: 'Caméra',
                    color: AppColors.monitoringColor,
                    onTap: onCamera,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SheetButton(
                    icon: Icons.photo_library_rounded,
                    label: 'Galerie',
                    color: AppColors.primary,
                    onTap: onGallery,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Text(
              'SÉCURITÉ',
              style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textHint,
                  letterSpacing: 1.2),
            ),
            const SizedBox(height: 10),
            _SheetButton(
              icon: Icons.lock_outline_rounded,
              label: 'Changer le mot de passe',
              color: AppColors.userColor,
              onTap: onChangePassword,
              fullWidth: true,
            ),
          ],
        ),
      ),
    );
  }
}

class _SheetButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  final bool fullWidth;

  const _SheetButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    this.fullWidth = false,
  });

  @override
  Widget build(BuildContext context) {
    final content = Material(
      color: color.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          child: Row(
            mainAxisAlignment: fullWidth
                ? MainAxisAlignment.start
                : MainAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 12),
              Text(label,
                  style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: color)),
            ],
          ),
        ),
      ),
    );
    return fullWidth
        ? SizedBox(width: double.infinity, child: content)
        : content;
  }
}

// ── Dialog mot de passe ───────────────────────────────────────────────────────

class _PasswordDialog extends StatefulWidget {
  final Future<void> Function(String current, String next) onSave;
  const _PasswordDialog({required this.onSave});

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _formKey = GlobalKey<FormState>();
  final _currentCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _loading = false;

  @override
  void dispose() {
    _currentCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    await widget.onSave(_currentCtrl.text, _newCtrl.text);
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.lock_outline_rounded, color: AppColors.userColor, size: 22),
          SizedBox(width: 10),
          Text('Mot de passe'),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: _currentCtrl,
              obscureText: _obscureCurrent,
              decoration: InputDecoration(
                labelText: 'Mot de passe actuel',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscureCurrent
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () =>
                      setState(() => _obscureCurrent = !_obscureCurrent),
                ),
              ),
              validator: (v) =>
                  (v == null || v.isEmpty) ? 'Champ requis' : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _newCtrl,
              obscureText: _obscureNew,
              decoration: InputDecoration(
                labelText: 'Nouveau mot de passe',
                prefixIcon: const Icon(Icons.lock_reset_outlined),
                suffixIcon: IconButton(
                  icon: Icon(_obscureNew
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () =>
                      setState(() => _obscureNew = !_obscureNew),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Champ requis';
                if (v.length < 6) return 'Minimum 6 caractères';
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _confirmCtrl,
              obscureText: _obscureConfirm,
              decoration: InputDecoration(
                labelText: 'Confirmer le mot de passe',
                prefixIcon: const Icon(Icons.check_circle_outline),
                suffixIcon: IconButton(
                  icon: Icon(_obscureConfirm
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Champ requis';
                if (v != _newCtrl.text) {
                  return 'Les mots de passe ne correspondent pas';
                }
                return null;
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _loading ? null : () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _loading ? null : _submit,
          style:
              FilledButton.styleFrom(backgroundColor: AppColors.userColor),
          child: _loading
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Text('Enregistrer'),
        ),
      ],
    );
  }
}

// ── Avatar placeholder (initiale) ─────────────────────────────────────────────

class _AvatarPlaceholder extends StatelessWidget {
  final String initial;
  final Color color;

  const _AvatarPlaceholder({required this.initial, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withValues(alpha: 0.8), color],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Text(
            initial,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 40,
            ),
          ),
        ),
      );
}
