import 'package:jan_ghani_final/core/widget/app_toast.dart';
import 'package:jan_ghani_final/core/widget/responsive.dart';
import 'package:jan_ghani_final/core/color/branch_color.dart';
import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:jan_ghani_final/core/color/app_color.dart';
import 'package:jan_ghani_final/core/widget/branch_ui.dart';
import 'package:jan_ghani_final/core/widget/app_icon.dart';

import '../../../authentication/presentation/provider/auth_provider.dart';
import '../../../store_user/data/model/user_model.dart';
import '../../../store_user/presentation/provider/user_provider.dart';
import '../../domain/permission_catalog.dart';
import '../provider/permissions_provider.dart';

/// Jis role ke paas hamesha full access hota hai (yahan edit nahi hota).
bool _isFullAccessRole(String role) => role == 'store_owner';

/// Owner-only. Har user ke liye module-wise access set karta hai.
/// Save DB par persist hota hai (`branch_user_permissions`) aur sidebar
/// isi state se granted modules filter karta hai.
class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen> {
  String? _selectedUserId;
  String  _search = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(userProvider.notifier).loadUsers();
      ref.read(permissionsProvider.notifier)
          .loadForStore(ref.read(authProvider).storeId);
    });
  }

  @override
  Widget build(BuildContext context) {
    final state  = ref.watch(userProvider);
    final perms  = ref.watch(permissionsProvider);

    final activeUsers =
        state.allUsers.where((u) => u.deletedAt == null).toList();

    final users = activeUsers
        .where((u) =>
            _search.isEmpty ||
            u.fullName.toLowerCase().contains(_search) ||
            u.username.toLowerCase().contains(_search))
        .toList()
      ..sort((a, b) => a.fullName.toLowerCase().compareTo(b.fullName.toLowerCase()));

    final selected = _selectedUserId == null
        ? null
        : activeUsers.firstWhereOrNull((u) => u.id == _selectedUserId);

    final customCount = activeUsers
        .where((u) => perms.byUser.containsKey(u.id))
        .length;
    final adminCount =
        activeUsers.where((u) => _isFullAccessRole(u.role)).length;

    final list = _UserListPanel(
      users:      users,
      selectedId: selected?.id,
      showSearch: activeUsers.length > 6,
      onSearch: (v) => setState(() => _search = v.toLowerCase().trim()),
      onSelect: (u) => setState(() => _selectedUserId = u.id),
    );
    final editor = selected == null
        ? const _EmptyEditor()
        // Key: user badalne par module search khali ho jaye.
        : _PermissionEditor(key: ValueKey(selected.id), user: selected);
    // Phone par editor poori screen leta hai.
    final phoneEditor = context.isMobileWidth && selected != null;

    return Scaffold(
      backgroundColor: AppColor.grey100,
      appBar: BranchAppBar(
        title:    'Permissions',
        subtitle: 'Choose what each user can see and do',
        actions: [BranchRefreshButton(onPressed: _refresh)],
      ),
      body: state.isLoading && state.allUsers.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: EdgeInsets.all(context.isMobileWidth ? 10 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Load fail ho to defaults dikhte hain — user ko batana zaroori.
                  if (perms.errorMessage != null && !perms.loaded) ...[
                    _ErrorBanner(
                        message: perms.errorMessage!, onRetry: _refresh),
                    const SizedBox(height: 12),
                  ],
                  if (!phoneEditor) ...[
                    ResponsiveRow(
                      childrenAreExpanded: true,
                      mobileColumns: 3,
                      children: [
                        BranchStatCard(
                          title: 'Users',
                          value: '${activeUsers.length}',
                          iconAsset: 'ic_top_customers',
                        ),
                        BranchStatCard(
                          title: 'Custom access',
                          value: '$customCount',
                          iconAsset: 'ic_custom_access',
                          color: BranchColor.accent,
                        ),
                        BranchStatCard(
                          title: 'Full access',
                          value: '$adminCount',
                          iconAsset: 'ic_admin',
                          color: AppColor.success,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Expanded(
                    child: !context.isMobileWidth
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              SizedBox(width: 290, child: list),
                              const SizedBox(width: 12),
                              Expanded(child: editor),
                            ],
                          )
                        : selected == null
                            ? list
                            // Android back: pehle list par wapas.
                            : PopScope(
                                canPop: false,
                                onPopInvokedWithResult: (didPop, _) {
                                  if (!didPop) {
                                    setState(() => _selectedUserId = null);
                                  }
                                },
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Align(
                                      alignment: Alignment.centerLeft,
                                      child: TextButton.icon(
                                        onPressed: () => setState(
                                            () => _selectedUserId = null),
                                        icon: const Icon(
                                            Icons.arrow_back_rounded,
                                            size: 18),
                                        label: const Text('Users'),
                                      ),
                                    ),
                                    Expanded(child: editor),
                                  ],
                                ),
                              ),
                  ),
                ],
              ),
            ),
    );
  }

  void _refresh() {
    ref.read(userProvider.notifier).loadUsers();
    ref
        .read(permissionsProvider.notifier)
        .loadForStore(ref.read(authProvider).storeId, force: true);
  }
}

// ══════════════════════════════════════════════════════════════
//  Shared bits
// ══════════════════════════════════════════════════════════════
BoxDecoration _panelBox() => BoxDecoration(
      color:        AppColor.white,
      borderRadius: BorderRadius.circular(12),
      border:       Border.all(color: BranchColor.line),
    );

class _Avatar extends StatelessWidget {
  final String name;
  final bool   filled;
  final double size;
  const _Avatar({required this.name, this.filled = false, this.size = 38});

  @override
  Widget build(BuildContext context) {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .take(2)
        .map((w) => w[0].toUpperCase())
        .join();

    return Container(
      width:  size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled
            ? BranchColor.navy
            : BranchColor.navy.withValues(alpha: 0.08),
        shape: BoxShape.circle,
      ),
      child: Text(initials,
          style: TextStyle(
              fontSize:   size * 0.34,
              fontWeight: FontWeight.w700,
              color: filled ? BranchColor.accent : BranchColor.navy)),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color  color;
  const _Badge(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color:        color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
      );
}

/// User ke access ki qisam: full / custom / role default.
_Badge _accessBadge(UserModel u, PermissionsState perms) {
  if (_isFullAccessRole(u.role)) return const _Badge('Full', AppColor.success);
  if (perms.isDirty(u.id)) {
    return const _Badge('Unsaved', AppColor.warningDark);
  }
  if (perms.byUser.containsKey(u.id)) {
    return const _Badge('Custom', Color(0xFF9A7124));
  }
  return const _Badge('Default', AppColor.textSecondary);
}

class _ErrorBanner extends StatelessWidget {
  final String       message;
  final VoidCallback onRetry;
  const _ErrorBanner({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
        decoration: BoxDecoration(
          color:        AppColor.error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 18, color: AppColor.error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12.5)),
            ),
            TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      );
}

class _SearchField extends StatelessWidget {
  final String               hint;
  final ValueChanged<String> onChanged;
  const _SearchField({required this.hint, required this.onChanged});

  @override
  Widget build(BuildContext context) => TextField(
        onChanged: onChanged,
        style: const TextStyle(fontSize: 13),
        cursorHeight: 14,
        decoration: InputDecoration(
          hintText: hint,
          prefixIcon: const AppIcon('ic_search',
              size: 18, color: AppColor.grey400),
          prefixIconConstraints:
              const BoxConstraints(minWidth: 40, minHeight: 40),
          isDense: true,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        ),
      );
}

// ══════════════════════════════════════════════════════════════
//  Left: user list
// ══════════════════════════════════════════════════════════════
class _UserListPanel extends ConsumerWidget {
  final List<UserModel>         users;
  final String?                 selectedId;
  final bool                    showSearch;
  final ValueChanged<String>    onSearch;
  final ValueChanged<UserModel> onSelect;

  const _UserListPanel({
    required this.users,
    required this.selectedId,
    required this.showSearch,
    required this.onSearch,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final perms = ref.watch(permissionsProvider);

    return Container(
      decoration: _panelBox(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Text('Users',
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: BranchColor.navy)),
          ),
          if (showSearch)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: _SearchField(hint: 'Search user...', onChanged: onSearch),
            ),
          const Divider(height: 1, color: BranchColor.lineSoft),
          Expanded(
            child: users.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text('Koi user nahi mila',
                          style: TextStyle(
                              fontSize: 12.5,
                              color: AppColor.textSecondary)),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(8),
                    itemCount: users.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 4),
                    itemBuilder: (_, i) {
                      final u        = users[i];
                      final isActive = u.id == selectedId;

                      return Material(
                        color: isActive
                            ? BranchColor.navy.withValues(alpha: 0.07)
                            : Colors.transparent,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                              color: isActive
                                  ? BranchColor.navy
                                  : Colors.transparent),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => onSelect(u),
                          child: Padding(
                            padding: const EdgeInsets.all(10),
                            child: Row(
                              children: [
                                _Avatar(name: u.fullName, filled: isActive),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        u.fullName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color: BranchColor.navy,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        u.roleLabel,
                                        style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColor.textSecondary),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _accessBadge(u, perms),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════
//  Empty state (no user selected)
// ══════════════════════════════════════════════════════════════
class _EmptyEditor extends StatelessWidget {
  const _EmptyEditor();

  @override
  Widget build(BuildContext context) => Container(
        decoration: _panelBox(),
        child: const _CenterMessage(
          icon:  Icons.verified_user_outlined,
          title: 'Pick someone to edit',
          text:  'Us user ka module-wise access yahan dikhega',
        ),
      );
}

class _CenterMessage extends StatelessWidget {
  final IconData icon;
  final String   title;
  final String   text;
  const _CenterMessage(
      {required this.icon, required this.title, required this.text});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: BranchColor.navy.withValues(alpha: 0.08),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 34, color: BranchColor.navy),
              ),
              const SizedBox(height: 16),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: BranchColor.navy)),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Text(text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: AppColor.textSecondary)),
              ),
            ],
          ),
        ),
      );
}

// ══════════════════════════════════════════════════════════════
//  Right: access editor
// ══════════════════════════════════════════════════════════════
class _PermissionEditor extends ConsumerStatefulWidget {
  final UserModel user;
  const _PermissionEditor({super.key, required this.user});

  @override
  ConsumerState<_PermissionEditor> createState() => _PermissionEditorState();
}

class _PermissionEditorState extends ConsumerState<_PermissionEditor> {
  String _query = '';

  /// Search se match hone wale groups (group ka naam ya module ka naam).
  List<(PermGroup, List<PermModule>)> get _visible => [
        for (final g in PermissionCatalog.groups)
          if (g.title.toLowerCase().contains(_query))
            (g, g.modules)
          else if (g.modules
              .any((m) => m.label.toLowerCase().contains(_query)))
            (
              g,
              g.modules
                  .where((m) => m.label.toLowerCase().contains(_query))
                  .toList()
            ),
      ];

  @override
  Widget build(BuildContext context) {
    final user    = widget.user;
    final perms   = ref.watch(permissionsProvider);
    final granted = perms.keysFor(user.id, user.role);
    final locked  = _isFullAccessRole(user.role);
    final total   = PermissionCatalog.allKeys.length;
    // DB mein purani/anjaan keys hon to ginti total se upar na jaye.
    final count   = PermissionCatalog.allKeys.where(granted.contains).length;
    final visible = _visible;

    return Container(
      decoration: _panelBox(),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Header ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Row(
              children: [
                _Avatar(name: user.fullName, filled: true, size: 44),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: BranchColor.navy),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Flexible(
                            child: Text(user.roleLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 12.5,
                                    color: AppColor.textSecondary)),
                          ),
                          const SizedBox(width: 8),
                          _accessBadge(user, perms),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: context.isMobileWidth ? 90 : 180,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('$count / $total',
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: BranchColor.navy)),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : count / total,
                          minHeight: 6,
                          color: BranchColor.accent,
                          backgroundColor: BranchColor.lineSoft,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: BranchColor.lineSoft),

          if (locked)
            Expanded(
              child: _CenterMessage(
                icon:  Icons.shield_outlined,
                title: 'Full access to everything',
                text:  '${user.roleLabel}s always have full access. Change '
                    "this person's role on the Users screen to restrict them.",
              ),
            )
          else ...[
            _toolbar(context),
            // ── Module list ───────────────────────────────────
            Expanded(
              child: ColoredBox(
                color: AppColor.grey100,
                child: visible.isEmpty
                    ? const Center(
                        child: Text('Koi module nahi mila',
                            style: TextStyle(
                                fontSize: 12.5,
                                color: AppColor.textSecondary)),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: visible.length,
                        separatorBuilder: (_, __) =>
                            const SizedBox(height: 12),
                        itemBuilder: (_, i) => _GroupCard(
                          user:    user,
                          group:   visible[i].$1,
                          modules: visible[i].$2,
                          granted: granted,
                        ),
                      ),
              ),
            ),
            _footer(context, perms),
          ],
        ],
      ),
    );
  }

  // ── Search + bulk actions ───────────────────────────────────
  Widget _toolbar(BuildContext context) {
    final user     = widget.user;
    final notifier = ref.read(permissionsProvider.notifier);

    final search = _SearchField(
      hint: 'Search module...',
      onChanged: (v) => setState(() => _query = v.toLowerCase().trim()),
    );
    final actions = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _BulkButton(
          icon: Icons.done_all_rounded,
          label: 'Grant all',
          onPressed: () => notifier.grantAll(user.id, user.role),
        ),
        _BulkButton(
          icon: Icons.remove_done_rounded,
          label: 'Revoke all',
          onPressed: () => notifier.revokeAll(user.id, user.role),
        ),
        _BulkButton(
          icon: Icons.restart_alt_rounded,
          label: 'Role defaults',
          onPressed: () => notifier.resetToRoleDefaults(user.id, user.role),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (_, box) => box.maxWidth < 640
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [search, const SizedBox(height: 8), actions],
              )
            : Row(
                children: [
                  Expanded(child: search),
                  const SizedBox(width: 12),
                  actions,
                ],
              ),
      ),
    );
  }

  // ── Save bar ────────────────────────────────────────────────
  Widget _footer(BuildContext context, PermissionsState perms) {
    final user   = widget.user;
    final dirty  = perms.isDirty(user.id);
    final saving = perms.isSaving(user.id);
    final color  = dirty ? AppColor.warningDark : AppColor.textSecondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: dirty
            ? AppColor.warningDark.withValues(alpha: 0.07)
            : AppColor.white,
        border: const Border(top: BorderSide(color: BranchColor.line)),
      ),
      child: Row(
        children: [
          Icon(
            dirty
                ? Icons.pending_outlined
                : Icons.check_circle_outline_rounded,
            size: 16,
            color: color,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              dirty ? 'Unsaved changes' : 'All changes saved',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, color: color),
            ),
          ),
          ElevatedButton.icon(
            onPressed: (dirty && !saving) ? _save : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: BranchColor.navy,
              foregroundColor: Colors.white,
              disabledBackgroundColor: AppColor.grey200,
              disabledForegroundColor: AppColor.grey500,
              elevation: 0,
              minimumSize: const Size(0, 42),
              padding: const EdgeInsets.symmetric(horizontal: 20),
            ),
            icon: saving
                ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.save_outlined, size: 16),
            label: Text(saving ? 'Saving...' : 'Save changes',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final user      = widget.user;
    final ok = await ref
        .read(permissionsProvider.notifier)
        .save(user.id, user.role);
    if (!mounted) return;
    ok
        ? AppToast.success('${user.fullName} ka access save ho gaya')
        : AppToast.error(ref.read(permissionsProvider).errorMessage ??
            'Save nahi ho saka, dobara koshish karein');
  }
}

class _BulkButton extends StatelessWidget {
  final IconData     icon;
  final String       label;
  final VoidCallback onPressed;
  const _BulkButton(
      {required this.icon, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 12),
        ),
        icon: Icon(icon, size: 16),
        label: Text(label,
            style:
                const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      );
}

// ── Group card ────────────────────────────────────────────────
class _GroupCard extends ConsumerWidget {
  final UserModel        user;
  final PermGroup        group;
  /// Search ke baad dikhne wale modules.
  final List<PermModule> modules;
  final Set<String>      granted;

  const _GroupCard({
    required this.user,
    required this.group,
    required this.modules,
    required this.granted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // "All" switch hamesha poore group par chalta hai, search se qata nazar.
    final keys = [
      for (final m in group.modules)
        for (final a in m.actions) m.actionKey(a),
    ];
    final count = keys.where(granted.contains).length;
    final bool? all =
        count == 0 ? false : (count == keys.length ? true : null);

    void setAll() => ref
        .read(permissionsProvider.notifier)
        .toggleGroup(user.id, user.role, group, all != true);

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: _panelBox(),
      child: Column(
        children: [
          InkWell(
            onTap: setAll,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 2, 10, 2),
              child: Row(
                children: [
                  Icon(group.icon, size: 18, color: BranchColor.navy),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(group.title,
                        style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: BranchColor.navy)),
                  ),
                  Text('$count of ${keys.length}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColor.textSecondary)),
                  const SizedBox(width: 6),
                  Checkbox(
                    value: all,
                    tristate: true,
                    onChanged: (_) => setAll(),
                  ),
                ],
              ),
            ),
          ),
          for (final m in modules) ...[
            const Divider(height: 1, color: BranchColor.lineSoft),
            _ModuleRow(user: user, module: m, granted: granted),
          ],
        ],
      ),
    );
  }
}

// ── Module row ────────────────────────────────────────────────
/// Switch = screen dikhe ya nahi (`view`). Chips = baqi actions.
class _ModuleRow extends ConsumerWidget {
  final UserModel   user;
  final PermModule  module;
  final Set<String> granted;

  const _ModuleRow({
    required this.user,
    required this.module,
    required this.granted,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifier = ref.read(permissionsProvider.notifier);
    final viewKey  = module.actionKey(PermAction.view);
    final moduleOn = granted.contains(viewKey);

    final title = Row(
      children: [
        Transform.scale(
          scale: 0.75,
          child: Switch(
            value: moduleOn,
            onChanged: (v) =>
                notifier.toggle(user.id, user.role, viewKey, v),
          ),
        ),
        const SizedBox(width: 6),
        Icon(module.icon,
            size: 17,
            color: moduleOn ? BranchColor.navy : AppColor.grey400),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            module.label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color:
                  moduleOn ? AppColor.textPrimary : AppColor.textSecondary,
            ),
          ),
        ),
      ],
    );

    // `view` switch se control hota hai, is liye uska alag chip nahi.
    final chips = Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final a in module.actions)
          if (a != PermAction.view && a != PermAction.minusSale)
            _ActionChip(
              action: a,
              selected: granted.contains(module.actionKey(a)),
              // Module band ho tab bhi dabaya ja sakta hai: provider
              // `view` khud on kar deta hai.
              onTap: (v) => notifier.toggle(
                  user.id, user.role, module.actionKey(a), v),
            ),
      ],
    );

    final row = Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 12, 4),
      child: LayoutBuilder(
        builder: (_, box) => box.maxWidth < 620
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title,
                  if (module.actions.length > 1)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(8, 0, 0, 8),
                      child: chips,
                    ),
                ],
              )
            : Row(
                children: [
                  SizedBox(width: 260, child: title),
                  const SizedBox(width: 12),
                  Expanded(child: chips),
                ],
              ),
      ),
    );

    if (!module.actions.contains(PermAction.minusSale)) return row;
    final minusKey = module.actionKey(PermAction.minusSale);

    return Column(
      children: [
        row,
        // Ulta switch: ON = block (yani minusSale grant NAHI).
        _SettingRow(
          title: 'Block minus stock sale',
          text: 'On: stock se zyada sale nahi hogi. '
              'Off: stock minus mein bhi sale ho jayegi.',
          value: !granted.contains(minusKey),
          onChanged: moduleOn
              ? (block) =>
                  notifier.toggle(user.id, user.role, minusKey, !block)
              : null,
        ),
      ],
    );
  }
}

// ── Setting switch (module ke neeche) ─────────────────────────
class _SettingRow extends StatelessWidget {
  final String              title;
  final String              text;
  final bool                value;
  final ValueChanged<bool>? onChanged;

  const _SettingRow({
    required this.title,
    required this.text,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(14, 0, 12, 10),
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        decoration: BoxDecoration(
          color:        AppColor.grey100,
          borderRadius: BorderRadius.circular(10),
          border:       Border.all(color: BranchColor.lineSoft),
        ),
        child: Row(
          children: [
            const Icon(Icons.block_rounded,
                size: 17, color: BranchColor.navy),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: AppColor.textPrimary)),
                  const SizedBox(height: 2),
                  Text(text,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColor.textSecondary)),
                ],
              ),
            ),
            Transform.scale(
              scale: 0.75,
              child: Switch(value: value, onChanged: onChanged),
            ),
          ],
        ),
      );
}

// ── Action chip (Add / Edit / Delete / Export ...) ────────────
class _ActionChip extends StatelessWidget {
  final PermAction         action;
  final bool               selected;
  final ValueChanged<bool> onTap;

  const _ActionChip({
    required this.action,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final accent =
        action == PermAction.delete ? AppColor.error : BranchColor.navy;
    final fg = selected ? Colors.white : AppColor.textSecondary;

    return Material(
      color: selected ? accent : AppColor.white,
      shape: StadiumBorder(
          side: BorderSide(color: selected ? accent : BranchColor.line)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onTap(!selected),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(selected ? Icons.check_rounded : action.icon,
                  size: 14, color: fg),
              const SizedBox(width: 5),
              Text(action.label,
                  style: TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: fg)),
            ],
          ),
        ),
      ),
    );
  }
}
