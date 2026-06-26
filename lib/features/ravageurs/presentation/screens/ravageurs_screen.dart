import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../app_shell.dart';
import '../../../../core/services/storage_service.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../cultures/data/models/culture_model.dart';
import '../../../cultures/presentation/providers/culture_provider.dart';
import '../../data/models/ravageur_model.dart';
import '../providers/ravageur_provider.dart';

class RavageursScreen extends ConsumerWidget {
  const RavageursScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ravageursAsync = ref.watch(ravageursListProvider);
    final culturesAsync = ref.watch(culturesListProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(AppStrings.ravageurs),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(ravageursListProvider),
          ),
        ],
      ),
      body: ravageursAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, _) => ErrorWidget2(message: e.toString()),
        data: (ravageurs) => ravageurs.isEmpty
            ? EmptyWidget(
                message: 'Aucun ravageur enregistré',
                icon: Icons.bug_report_outlined,
                iconColor: AppColors.ravageurColor,
                onAction: () => _showForm(context, ref,
                    cultures: culturesAsync.value ?? []),
                actionLabel: 'Ajouter un ravageur',
              )
            : ListView.builder(
                padding: const EdgeInsets.only(top: 8, bottom: 100),
                itemCount: ravageurs.length,
                itemBuilder: (ctx, i) => _RavageurCard(
                  ravageur: ravageurs[i],
                  onEdit: () => _showForm(context, ref,
                      ravageur: ravageurs[i],
                      cultures: culturesAsync.value ?? []),
                  onDelete: () => _delete(context, ref, ravageurs[i]),
                ),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_ravageurs',
        onPressed: () =>
            _showForm(context, ref, cultures: culturesAsync.value ?? []),
        icon: const Icon(Icons.bug_report_rounded),
        label: const Text('Nouveau ravageur'),
        backgroundColor: AppColors.ravageurColor,
      ),
    );
  }

  void _showForm(BuildContext context, WidgetRef ref,
      {RavageurModel? ravageur, required List<CultureModel> cultures}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _RavageurForm(
        ravageur: ravageur,
        cultures: cultures,
        onSaved: () => ref.invalidate(ravageursListProvider),
      ),
    );
  }

  Future<void> _delete(
      BuildContext context, WidgetRef ref, RavageurModel r) async {
    final id = r.id;
    if (id == null) return;
    final confirm = await ConfirmDialog.show(context,
        title: 'Supprimer le ravageur',
        content: 'Supprimer "${r.nom}" ?');
    if (confirm && context.mounted) {
      await ref.read(ravageurRepositoryProvider).delete(id);
      ref.invalidate(ravageursListProvider);
      if (context.mounted) showSnackBar(context, 'Ravageur supprimé');
    }
  }
}

// ── Ravageur card ─────────────────────────────────────────────────────────────

class _RavageurCard extends StatelessWidget {
  final RavageurModel ravageur;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _RavageurCard(
      {required this.ravageur, required this.onEdit, required this.onDelete});

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Photo ──────────────────────────────────────────────────
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 76,
                  height: 76,
                  child: () {
                    final localPath = ravageur.photoPath;
                    final hasLocal = localPath != null &&
                        localPath.isNotEmpty &&
                        File(localPath).existsSync();
                    final netUrl = ravageur.photoUrl;
                    final hasNet = !hasLocal &&
                        netUrl != null &&
                        netUrl.isNotEmpty;
                    const placeholder = ColoredBox(
                      color: Color(0xFFFF7043),
                      child: Center(
                        child: Icon(Icons.bug_report_rounded,
                            color: Colors.white, size: 38),
                      ),
                    );
                    if (hasLocal) {
                      return Image.file(File(localPath), fit: BoxFit.cover);
                    } else if (hasNet) {
                      return Image.network(netUrl, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => placeholder);
                    }
                    return placeholder;
                  }(),
                ),
              ),
              const SizedBox(width: 14),

              // ── Content ───────────────────────────────────────────────
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      ravageur.nom,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    if (ravageur.description != null &&
                        ravageur.description!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        ravageur.description!,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.4),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.eco_outlined,
                                  size: 12, color: AppColors.primary),
                              const SizedBox(width: 4),
                              Text(
                                '${ravageur.cultureIds.length} culture${ravageur.cultureIds.length != 1 ? 's' : ''}',
                                style: const TextStyle(
                                    color: AppColors.primary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              // ── Actions ───────────────────────────────────────────────
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ActionBtn(
                      icon: Icons.edit_outlined,
                      color: AppColors.primary,
                      onTap: onEdit),
                  _ActionBtn(
                      icon: Icons.delete_outline,
                      color: AppColors.error,
                      onTap: onDelete),
                ],
              ),
            ],
          ),
        ),
      );
}

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _ActionBtn(
      {required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon, color: color, size: 20),
        onPressed: onTap,
        padding: const EdgeInsets.all(6),
        constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
        style: IconButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
}

// ── Ravageur form ─────────────────────────────────────────────────────────────

class _RavageurForm extends ConsumerStatefulWidget {
  final RavageurModel? ravageur;
  final List<CultureModel> cultures;
  final VoidCallback onSaved;

  const _RavageurForm(
      {this.ravageur, required this.cultures, required this.onSaved});

  @override
  ConsumerState<_RavageurForm> createState() => _RavageurFormState();
}

class _RavageurFormState extends ConsumerState<_RavageurForm> {
  final _formKey = GlobalKey<FormState>();
  late final _nomCtrl = TextEditingController(text: widget.ravageur?.nom);
  late final _descCtrl =
      TextEditingController(text: widget.ravageur?.description);
  late String? _photoPath = widget.ravageur?.photoPath;
  final List<int> _selectedCultureIds = [];
  bool _loading = false;
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    if (widget.ravageur?.cultureIds != null) {
      _selectedCultureIds.addAll(widget.ravageur!.cultureIds);
    }
  }

  @override
  void dispose() {
    _nomCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(
          source: source, imageQuality: 75, maxWidth: 800);
      if (picked == null) return;
      final permanent = await StorageService.persistImage(
        picked.path,
        subfolder: 'photos/ravageurs',
      );
      if (permanent != null) setState(() => _photoPath = permanent);
    } catch (e) {
      if (mounted) showSnackBar(context, 'Erreur: $e', isError: true);
    }
  }

  void _showImageSourceDialog() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            ListTile(
              leading: const GradientIconBox(
                icon: Icons.camera_alt_rounded,
                colors: [Color(0xFF1565C0), AppColors.info],
                size: 40,
                iconSize: 20,
              ),
              title: const Text(AppStrings.camera,
                  style: TextStyle(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.camera);
              },
            ),
            ListTile(
              leading: const GradientIconBox(
                icon: Icons.photo_library_rounded,
                colors: [Color(0xFF6A1B9A), AppColors.userColor],
                size: 40,
                iconSize: 20,
              ),
              title: const Text(AppStrings.galerie,
                  style: TextStyle(fontWeight: FontWeight.w600)),
              onTap: () {
                Navigator.pop(ctx);
                _pickImage(ImageSource.gallery);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final now = DateTime.now().toIso8601String();
    try {
      final repo = ref.read(ravageurRepositoryProvider);
      if (widget.ravageur == null) {
        await repo.insert(RavageurModel(
          nom: _nomCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          photoPath: _photoPath,
          cultureIds: _selectedCultureIds,
          createdAt: now,
          updatedAt: now,
        ));
      } else {
        await repo.update(widget.ravageur!.copyWith(
          nom: _nomCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          photoPath: _photoPath,
          cultureIds: _selectedCultureIds,
        ));
      }
      widget.onSaved();
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) showSnackBar(context, e.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 8,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.ravageur == null
                      ? 'Nouveau ravageur'
                      : 'Modifier le ravageur',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),

                // ── Photo picker ───────────────────────────────────────
                GestureDetector(
                  onTap: _showImageSourceDialog,
                  child: Container(
                    height: 130,
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFDDE8DD)),
                    ),
                    child: _photoPath != null &&
                            File(_photoPath!).existsSync()
                        ? Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(15),
                                child: Image.file(File(_photoPath!),
                                    fit: BoxFit.cover,
                                    width: double.infinity),
                              ),
                              Positioned(
                                bottom: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color:
                                        Colors.black.withValues(alpha: 0.55),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Icon(
                                      Icons.edit_outlined,
                                      color: Colors.white,
                                      size: 16),
                                ),
                              ),
                            ],
                          )
                        : const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo_outlined,
                                  size: 40, color: AppColors.textHint),
                              SizedBox(height: 8),
                              Text(AppStrings.selectionnerPhoto,
                                  style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13)),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _nomCtrl,
                  decoration: const InputDecoration(
                      labelText: AppStrings.nomRavageur,
                      prefixIcon: Icon(Icons.bug_report_outlined)),
                  validator: (v) => Validators.required(v, 'Le nom'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descCtrl,
                  decoration: const InputDecoration(
                      labelText: AppStrings.description,
                      prefixIcon: Icon(Icons.description_outlined)),
                  maxLines: 3,
                ),
                const SizedBox(height: 16),
                const Text('Cultures attaquées',
                    style: TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: widget.cultures.map((c) {
                    final selected = _selectedCultureIds.contains(c.id);
                    return FilterChip(
                      label: Text(c.nom),
                      selected: selected,
                      onSelected: (v) => setState(() {
                        if (v && c.id != null) {
                          _selectedCultureIds.add(c.id!);
                        } else if (c.id != null) {
                          _selectedCultureIds.remove(c.id);
                        }
                      }),
                      selectedColor:
                          AppColors.ravageurColor.withValues(alpha: 0.18),
                      checkmarkColor: AppColors.ravageurColor,
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _loading ? null : _save,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.ravageurColor),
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
