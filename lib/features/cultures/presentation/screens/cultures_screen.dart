import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../app_shell.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/validators.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../data/models/culture_model.dart';
import '../providers/culture_provider.dart';

const List<int> _kVarietyColorValues = [
  0xFF4CAF50, 0xFF8BC34A, 0xFFFFC107, 0xFFFF9800,
  0xFFFFEB3B, 0xFF2196F3, 0xFF9C27B0, 0xFFF44336,
  0xFFE91E63, 0xFF795548, 0xFF009688, 0xFF607D8B,
  0xFF00BCD4, 0xFF3F51B5, 0xFF76FF03, 0xFFFF5722,
];

class CulturesScreen extends ConsumerWidget {
  const CulturesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final culturesAsync = ref.watch(culturesListProvider);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.menu_rounded),
          onPressed: () => shellScaffoldKey.currentState?.openDrawer(),
        ),
        title: const Text(AppStrings.cultures),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => ref.invalidate(culturesListProvider),
          ),
        ],
      ),
      body: culturesAsync.when(
        loading: () => const LoadingWidget(),
        error: (e, _) => ErrorWidget2(
            message: e.toString(),
            onRetry: () => ref.invalidate(culturesListProvider)),
        data: (cultures) => cultures.isEmpty
            ? EmptyWidget(
                message: 'Aucune culture enregistrée',
                icon: Icons.grass_outlined,
                iconColor: AppColors.cultureColor,
                onAction: () => _showCultureForm(context, ref),
                actionLabel: 'Ajouter une culture',
              )
            : ListView.builder(
                padding: const EdgeInsets.only(top: 8, bottom: 100),
                itemCount: cultures.length,
                itemBuilder: (ctx, i) => _CultureCard(
                  culture: cultures[i],
                  onEdit: () =>
                      _showCultureForm(context, ref, culture: cultures[i]),
                  onDelete: () => _deleteCulture(context, ref, cultures[i]),
                  onAddVariete: () {
                    final id = cultures[i].id;
                    if (id == null) return;
                    _showVarieteForm(context, ref, id);
                  },
                  onDeleteVariete: (v) => _deleteVariete(context, ref, v),
                  onEditVariete: (v) {
                    final id = cultures[i].id;
                    if (id == null) return;
                    _showVarieteForm(context, ref, id, variete: v);
                  },
                ),
              ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'fab_cultures',
        onPressed: () => _showCultureForm(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle culture'),
      ),
    );
  }

  void _showCultureForm(BuildContext context, WidgetRef ref,
      {CultureModel? culture}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CultureForm(
          culture: culture,
          onSaved: () => ref.invalidate(culturesListProvider)),
    );
  }

  void _showVarieteForm(BuildContext context, WidgetRef ref, int cultureId,
      {VarieteModel? variete}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _VarieteForm(
        cultureId: cultureId,
        variete: variete,
        onSaved: () => ref.invalidate(culturesListProvider),
      ),
    );
  }

  Future<void> _deleteCulture(
      BuildContext context, WidgetRef ref, CultureModel culture) async {
    final id = culture.id;
    if (id == null) return;
    final confirm = await ConfirmDialog.show(
      context,
      title: 'Supprimer la culture',
      content: 'Supprimer "${culture.nom}" et toutes ses variétés ?',
    );
    if (confirm && context.mounted) {
      await ref.read(cultureRepositoryProvider).deleteCulture(id);
      ref.invalidate(culturesListProvider);
      if (context.mounted) showSnackBar(context, 'Culture supprimée');
    }
  }

  Future<void> _deleteVariete(
      BuildContext context, WidgetRef ref, VarieteModel variete) async {
    final id = variete.id;
    if (id == null) return;
    final confirm = await ConfirmDialog.show(
      context,
      title: 'Supprimer la variété',
      content: 'Supprimer "${variete.nom}" ?',
    );
    if (confirm && context.mounted) {
      await ref.read(cultureRepositoryProvider).deleteVariete(id);
      ref.invalidate(culturesListProvider);
    }
  }
}

// ── Culture card ──────────────────────────────────────────────────────────────

class _CultureCard extends StatelessWidget {
  final CultureModel culture;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAddVariete;
  final Function(VarieteModel) onDeleteVariete;
  final Function(VarieteModel) onEditVariete;

  const _CultureCard({
    required this.culture,
    required this.onEdit,
    required this.onDelete,
    required this.onAddVariete,
    required this.onDeleteVariete,
    required this.onEditVariete,
  });

  @override
  Widget build(BuildContext context) => Card(
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding:
                const EdgeInsets.fromLTRB(14, 6, 8, 6),
            childrenPadding: EdgeInsets.zero,
            leading: const GradientIconBox(
              icon: Icons.eco_rounded,
              colors: [Color(0xFF66BB6A), AppColors.primary],
            ),
            title: Text(
              culture.nom,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 15),
            ),
            subtitle: Text(
              '${culture.varietes.length} variété${culture.varietes.length != 1 ? 's' : ''}',
              style: const TextStyle(
                  fontSize: 12, color: AppColors.textSecondary),
            ),
            trailing: Row(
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
                const Icon(Icons.keyboard_arrow_down_rounded,
                    color: AppColors.textSecondary, size: 20),
              ],
            ),
            children: [
              const Divider(height: 1, indent: 16, endIndent: 16),
              if (culture.varietes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Column(
                    children: culture.varietes.map((v) {
                      final color = v.colorValue != null
                          ? Color(v.colorValue!)
                          : AppColors.textSecondary;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: color.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Icon(Icons.grass_rounded,
                                  color: color, size: 16),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(v.nom,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600)),
                            ),
                            _ActionBtn(
                                icon: Icons.edit_outlined,
                                color: AppColors.primary,
                                size: 18,
                                onTap: () => onEditVariete(v)),
                            _ActionBtn(
                                icon: Icons.close_rounded,
                                color: AppColors.error,
                                size: 18,
                                onTap: () => onDeleteVariete(v)),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
                child: InkWell(
                  onTap: onAddVariete,
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 11),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.18),
                          style: BorderStyle.solid),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_rounded,
                            color: AppColors.primary, size: 18),
                        SizedBox(width: 6),
                        Text('Ajouter une variété',
                            style: TextStyle(
                                color: AppColors.primary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
}

// ── Small icon button helper ─────────────────────────────────────────────────

class _ActionBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final double size;
  final VoidCallback onTap;

  const _ActionBtn({
    required this.icon,
    required this.color,
    required this.onTap,
    this.size = 20,
  });

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(icon, color: color, size: size),
        onPressed: onTap,
        padding: const EdgeInsets.all(6),
        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
        style: IconButton.styleFrom(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        ),
      );
}

// ── Culture form ──────────────────────────────────────────────────────────────

class _CultureForm extends ConsumerStatefulWidget {
  final CultureModel? culture;
  final VoidCallback onSaved;
  const _CultureForm({this.culture, required this.onSaved});

  @override
  ConsumerState<_CultureForm> createState() => _CultureFormState();
}

class _CultureFormState extends ConsumerState<_CultureForm> {
  final _formKey = GlobalKey<FormState>();
  late final _nomCtrl = TextEditingController(text: widget.culture?.nom);
  bool _loading = false;

  @override
  void dispose() {
    _nomCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final repo = ref.read(cultureRepositoryProvider);
    final now = DateTime.now().toIso8601String();
    try {
      if (widget.culture == null) {
        await repo.insertCulture(CultureModel(
            nom: _nomCtrl.text.trim(),
            createdAt: now,
            updatedAt: now));
      } else {
        await repo
            .updateCulture(widget.culture!.copyWith(nom: _nomCtrl.text.trim()));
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.culture == null
                    ? 'Nouvelle culture'
                    : 'Modifier la culture',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nomCtrl,
                decoration: const InputDecoration(
                    labelText: AppStrings.nomCulture,
                    prefixIcon: Icon(Icons.eco_outlined)),
                validator: (v) => Validators.required(v, 'Le nom'),
                autofocus: true,
              ),
              const SizedBox(height: 20),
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
      );
}

// ── Variété form ──────────────────────────────────────────────────────────────

class _VarieteForm extends ConsumerStatefulWidget {
  final int cultureId;
  final VarieteModel? variete;
  final VoidCallback onSaved;
  const _VarieteForm(
      {required this.cultureId, this.variete, required this.onSaved});

  @override
  ConsumerState<_VarieteForm> createState() => _VarieteFormState();
}

class _VarieteFormState extends ConsumerState<_VarieteForm> {
  final _formKey = GlobalKey<FormState>();
  late final _nomCtrl = TextEditingController(text: widget.variete?.nom);
  int? _selectedColor;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _selectedColor = widget.variete?.colorValue;
  }

  @override
  void dispose() {
    _nomCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final repo = ref.read(cultureRepositoryProvider);
      if (widget.variete == null) {
        await repo.insertVariete(VarieteModel(
          nom: _nomCtrl.text.trim(),
          cultureId: widget.cultureId,
          colorValue: _selectedColor,
        ));
      } else {
        await repo.updateVariete(widget.variete!.copyWith(
          nom: _nomCtrl.text.trim(),
          colorValue: _selectedColor,
          clearColor: _selectedColor == null,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.variete == null
                    ? 'Ajouter une variété'
                    : 'Modifier la variété',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nomCtrl,
                decoration: const InputDecoration(
                    labelText: AppStrings.nomVariete,
                    prefixIcon: Icon(Icons.grain)),
                validator: (v) => Validators.required(v, 'Le nom'),
                autofocus: true,
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  const Text('Couleur sur la carte',
                      style: TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 13)),
                  const Spacer(),
                  if (_selectedColor != null)
                    TextButton(
                      onPressed: () =>
                          setState(() => _selectedColor = null),
                      style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(60, 30)),
                      child: const Text('Effacer',
                          style: TextStyle(fontSize: 12)),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: _kVarietyColorValues.map((cv) {
                  final selected = _selectedColor == cv;
                  return GestureDetector(
                    onTap: () => setState(
                        () => _selectedColor = selected ? null : cv),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Color(cv),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color:
                              selected ? Colors.white : Colors.transparent,
                          width: 2.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                              color: Color(cv).withValues(alpha: selected ? 0.5 : 0.2),
                              blurRadius: selected ? 8 : 3,
                              spreadRadius: selected ? 1 : 0),
                        ],
                      ),
                      child: selected
                          ? const Icon(Icons.check,
                              color: Colors.white, size: 18)
                          : null,
                    ),
                  );
                }).toList(),
              ),
              const SizedBox(height: 22),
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
      );
}
