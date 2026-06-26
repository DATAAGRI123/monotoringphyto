import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app_shell.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/services/sync_service.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../data/models/user_model.dart';
import '../providers/user_provider.dart';

class UsersScreen extends ConsumerWidget {
  const UsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final usersAsync = ref.watch(usersListProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(AppStrings.utilisateurs),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: AppStrings.deconnexion,
            onPressed: () async {
              final confirm = await ConfirmDialog.show(
                context,
                title: AppStrings.deconnexion,
                content: 'Voulez-vous vous déconnecter ?',
                confirmText: 'Déconnecter',
              );
              if (confirm && context.mounted) {
                ref.read(authProvider.notifier).logout();
              }
            },
          ),
        ],
      ),
      body: usersAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, _) => ErrorWidget2(message: e.toString()),
        data: (users) => CustomScrollView(
          slivers: [
            // ── Stats header ───────────────────────────────────────────
            SliverToBoxAdapter(
              child: _StatsHeader(users: users, currentUser: auth.currentUser),
            ),

            // ── Current user card ──────────────────────────────────────
            if (auth.currentUser != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                  child: _CurrentUserCard(user: auth.currentUser!),
                ),
              ),

            // ── Section header ─────────────────────────────────────────
            const SliverToBoxAdapter(
              child: SectionHeader(title: 'TOUS LES UTILISATEURS'),
            ),

            // ── Users list ─────────────────────────────────────────────
            if (users.isEmpty)
              const SliverFillRemaining(
                child: EmptyWidget(
                    message: 'Aucun utilisateur',
                    icon: Icons.person_off_outlined),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.only(bottom: 100),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (ctx, i) => _UserCard(
                      user: users[i],
                      isCurrentUser: users[i].id == auth.currentUser?.id,
                      canEdit: auth.isSuperUser,
                      onEdit: () => _showUserForm(context, ref, user: users[i]),
                      onDelete: auth.isSuperUser &&
                              users[i].id != auth.currentUser?.id
                          ? () => _deleteUser(context, ref, users[i])
                          : null,
                    ),
                    childCount: users.length,
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: auth.isSuperUser
          ? FloatingActionButton.extended(
              heroTag: 'fab_users',
              onPressed: () => _showUserForm(context, ref),
              icon: const Icon(Icons.person_add_rounded),
              label: const Text(AppStrings.ajouter),
            )
          : null,
    );
  }

  Future<void> _deleteUser(
      BuildContext context, WidgetRef ref, UserModel user) async {
    final id = user.id;
    if (id == null) return;
    final confirm = await ConfirmDialog.show(
      context,
      title: 'Supprimer l\'utilisateur',
      content: 'Supprimer ${user.nom} ?',
    );
    if (confirm && context.mounted) {
      await ref.read(userRepositoryProvider).delete(id);
      ref.invalidate(usersListProvider);
      if (context.mounted) showSnackBar(context, 'Utilisateur supprimé');
    }
  }

  void _showUserForm(BuildContext context, WidgetRef ref,
      {UserModel? user}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _UserForm(user: user, onSaved: () => ref.invalidate(usersListProvider)),
    );
  }
}

// ── Stats header ──────────────────────────────────────────────────────────────

class _StatsHeader extends StatelessWidget {
  final List<UserModel> users;
  final UserModel? currentUser;

  const _StatsHeader({required this.users, this.currentUser});

  @override
  Widget build(BuildContext context) {
    final superUsers =
        users.where((u) => u.isSuperUser).length;
    final admins = users.where((u) => u.role == 'admin').length;
    final agents = users.where((u) => u.role == 'agent').length;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B5E20), AppColors.primary, Color(0xFF388E3C)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.people_alt_rounded,
                  color: Colors.white, size: 20),
              const SizedBox(width: 8),
              const Text(
                'Tableau des utilisateurs',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 15),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${users.length} total',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              _StatPill(
                  label: 'Super Admin',
                  count: superUsers,
                  color: AppColors.userColor),
              const SizedBox(width: 8),
              _StatPill(label: 'Admin', count: admins, color: AppColors.error),
              const SizedBox(width: 8),
              _StatPill(
                  label: 'Agent', count: agents, color: AppColors.secondary),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _StatPill(
      {required this.label, required this.count, required this.color});

  @override
  Widget build(BuildContext context) => Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
              color: Colors.white.withValues(alpha: 0.25), width: 1),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  height: 1),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 10,
                  fontWeight: FontWeight.w500),
            ),
          ],
        ),
      );
}

// ── Current user card ─────────────────────────────────────────────────────────

class _CurrentUserCard extends StatelessWidget {
  final UserModel user;

  const _CurrentUserCard({required this.user});

  @override
  Widget build(BuildContext context) {
    final color = user.isSuperUser
        ? AppColors.userColor
        : user.isAdmin
            ? AppColors.error
            : AppColors.primary;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          _UserAvatar(user: user, color: color, size: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(user.nom,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 15)),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text('Vous',
                          style: TextStyle(fontSize: 10,
                              fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(user.email,
                    style: const TextStyle(
                        fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ),
          _RoleBadge(role: user.role),
        ],
      ),
    );
  }
}

// ── User avatar (local → réseau → initiale) ───────────────────────────────────

class _UserAvatar extends StatelessWidget {
  final UserModel user;
  final Color color;
  final double size;

  const _UserAvatar({required this.user, required this.color, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final localPath = user.photoPath;
    final hasLocal = localPath != null &&
        localPath.isNotEmpty &&
        File(localPath).existsSync();
    final netUrl = user.photoUrl;
    final hasNet = !hasLocal && netUrl != null && netUrl.isNotEmpty;
    final initial = user.nom.isNotEmpty ? user.nom[0].toUpperCase() : '?';

    Widget child;
    if (hasLocal) {
      child = Image.file(File(localPath), fit: BoxFit.cover);
    } else if (hasNet) {
      child = Image.network(netUrl, fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _initial(initial));
    } else {
      child = _initial(initial);
    }

    return ClipOval(
      child: SizedBox(width: size, height: size, child: child),
    );
  }

  Widget _initial(String initial) => Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [color.withValues(alpha: 0.7), color],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Text(initial,
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.4)),
        ),
      );
}

// ── User card ─────────────────────────────────────────────────────────────────

class _UserCard extends StatelessWidget {
  final UserModel user;
  final bool isCurrentUser;
  final bool canEdit;
  final VoidCallback onEdit;
  final VoidCallback? onDelete;

  const _UserCard({
    required this.user,
    required this.isCurrentUser,
    required this.canEdit,
    required this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final color = user.isSuperUser
        ? AppColors.userColor
        : user.isAdmin
            ? AppColors.error
            : AppColors.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
        child: Row(
          children: [
            _UserAvatar(user: user, color: color, size: 44),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(user.nom,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14),
                            overflow: TextOverflow.ellipsis),
                      ),
                      if (isCurrentUser) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Text('Vous',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primary)),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(user.email,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                      overflow: TextOverflow.ellipsis),
                  if (user.telephone != null && user.telephone!.isNotEmpty) ...[
                    const SizedBox(height: 1),
                    Text(user.telephone!,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.textHint)),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                _RoleBadge(role: user.role),
                if (canEdit) ...[
                  const SizedBox(height: 6),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ActionBtn(
                          icon: Icons.edit_outlined,
                          color: AppColors.primary,
                          onTap: onEdit),
                      if (onDelete != null)
                        _ActionBtn(
                            icon: Icons.delete_outline,
                            color: AppColors.error,
                            onTap: onDelete!),
                    ],
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionBtn(
      {required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon, color: color, size: 18),
        onPressed: onTap,
        padding: const EdgeInsets.all(4),
        constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
        style: IconButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
}

// ── Role badge ────────────────────────────────────────────────────────────────

class _RoleBadge extends StatelessWidget {
  final String role;
  const _RoleBadge({required this.role});

  @override
  Widget build(BuildContext context) {
    final isSuperUser = role == 'superuser';
    final isAdmin = role == 'admin';
    final color = isSuperUser
        ? AppColors.userColor
        : isAdmin
            ? AppColors.error
            : AppColors.primary;
    final label = isSuperUser
        ? AppStrings.superUser
        : isAdmin
            ? AppStrings.admin
            : AppStrings.agent;
    final icon = isSuperUser
        ? Icons.shield_rounded
        : isAdmin
            ? Icons.admin_panel_settings_outlined
            : Icons.person_outline_rounded;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
                color: color, fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

// ── User form ─────────────────────────────────────────────────────────────────

class _UserForm extends ConsumerStatefulWidget {
  final UserModel? user;
  final VoidCallback onSaved;

  const _UserForm({this.user, required this.onSaved});

  @override
  ConsumerState<_UserForm> createState() => _UserFormState();
}

class _UserFormState extends ConsumerState<_UserForm> {
  final _formKey = GlobalKey<FormState>();
  late final _nomCtrl = TextEditingController(text: widget.user?.nom);
  late final _emailCtrl = TextEditingController(text: widget.user?.email);
  final _passCtrl = TextEditingController();
  late final _telCtrl = TextEditingController(text: widget.user?.telephone);
  late final _addrCtrl = TextEditingController(text: widget.user?.adresse);
  late String _role = widget.user?.role ?? 'agent';
  String? _photoPath;
  final _picker = ImagePicker();
  bool _loading = false;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _photoPath = widget.user?.photoPath;
  }

  @override
  void dispose() {
    _nomCtrl.dispose();
    _emailCtrl.dispose();
    _passCtrl.dispose();
    _telCtrl.dispose();
    _addrCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.userColor),
              title: const Text('Caméra'),
              onTap: () { Navigator.pop(ctx); _pick(ImageSource.camera); },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppColors.userColor),
              title: const Text('Galerie'),
              onTap: () { Navigator.pop(ctx); _pick(ImageSource.gallery); },
            ),
            if (_photoPath != null)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: AppColors.error),
                title: const Text('Supprimer la photo', style: TextStyle(color: AppColors.error)),
                onTap: () { Navigator.pop(ctx); setState(() => _photoPath = null); },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, imageQuality: 80, maxWidth: 600);
      if (picked == null) return;
      final permanent = await StorageService.persistImage(picked.path, subfolder: 'photos/users');
      if (permanent != null && mounted) setState(() => _photoPath = permanent);
    } catch (e) {
      if (mounted) showSnackBar(context, 'Erreur: $e', isError: true);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final repo = ref.read(userRepositoryProvider);
    final now = DateTime.now().toIso8601String();
    try {
      final duplicate = await repo.emailExists(
        _emailCtrl.text.trim(),
        excludeId: widget.user?.id,
      );
      if (duplicate) {
        if (mounted) showSnackBar(context, 'Un compte avec cet email existe déjà.', isError: true);
        return;
      }
      if (widget.user == null) {
        await repo.insert(UserModel(
          nom: _nomCtrl.text.trim(),
          email: _emailCtrl.text.trim(),
          passwordHash: _passCtrl.text,
          telephone: _telCtrl.text.trim(),
          adresse: _addrCtrl.text.trim(),
          role: _role,
          photoPath: _photoPath,
          createdAt: now,
          updatedAt: now,
        ));
      } else {
        await repo.update(
          widget.user!.copyWith(
            nom: _nomCtrl.text.trim(),
            email: _emailCtrl.text.trim(),
            telephone: _telCtrl.text.trim(),
            adresse: _addrCtrl.text.trim(),
            role: _role,
            photoPath: _photoPath,
            clearPhoto: _photoPath == null,
            updatedAt: now,
          ),
          newPassword: _passCtrl.text.isNotEmpty ? _passCtrl.text : null,
        );
      }
      // Forcer une synchronisation immédiate vers Firebase (filet de sécurité
      // si la première tentative dans insert/update a échoué).
      SyncService.instance.forceSync();
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.user != null;
    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 8,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isEdit ? 'Modifier l\'utilisateur' : 'Nouvel utilisateur',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              // ── Avatar cliquable ───────────────────────────────────────
              Center(
                child: GestureDetector(
                  onTap: _pickPhoto,
                  child: Stack(
                    alignment: Alignment.bottomRight,
                    children: [
                      CircleAvatar(
                        radius: 46,
                        backgroundColor: AppColors.userColor.withValues(alpha: 0.12),
                        backgroundImage: _photoPath != null &&
                                File(_photoPath!).existsSync()
                            ? FileImage(File(_photoPath!))
                            : null,
                        child: _photoPath == null ||
                                !File(_photoPath!).existsSync()
                            ? const Icon(Icons.person_rounded,
                                size: 46, color: AppColors.userColor)
                            : null,
                      ),
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: AppColors.userColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: const Icon(Icons.camera_alt_rounded,
                            color: Colors.white, size: 14),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nomCtrl,
                decoration: const InputDecoration(
                    labelText: AppStrings.nom,
                    prefixIcon: Icon(Icons.person_outline)),
                validator: (v) => Validators.required(v, 'Le nom'),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _emailCtrl,
                decoration: const InputDecoration(
                    labelText: AppStrings.email,
                    prefixIcon: Icon(Icons.email_outlined)),
                keyboardType: TextInputType.emailAddress,
                validator: Validators.email,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _passCtrl,
                obscureText: _obscure,
                decoration: InputDecoration(
                  labelText: isEdit
                      ? 'Nouveau mot de passe (optionnel)'
                      : AppStrings.motDePasse,
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                validator: isEdit ? null : Validators.password,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _telCtrl,
                decoration: const InputDecoration(
                    labelText: AppStrings.telephone,
                    prefixIcon: Icon(Icons.phone_outlined)),
                keyboardType: TextInputType.phone,
                validator: Validators.phone,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addrCtrl,
                decoration: const InputDecoration(
                    labelText: AppStrings.adresse,
                    prefixIcon: Icon(Icons.location_on_outlined)),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(_role),
                initialValue: _role,
                decoration: const InputDecoration(
                    labelText: AppStrings.role,
                    prefixIcon: Icon(Icons.badge_outlined)),
                items: const [
                  DropdownMenuItem(
                      value: 'agent', child: Text(AppStrings.agent)),
                  DropdownMenuItem(
                      value: 'admin', child: Text(AppStrings.admin)),
                  DropdownMenuItem(
                      value: 'superuser', child: Text(AppStrings.superUser)),
                ],
                onChanged: (v) => setState(() => _role = v!),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _loading ? null : _save,
                child: _loading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2))
                    : const Text(AppStrings.enregistrer),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
