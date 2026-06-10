import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/blocs/auth/auth_bloc.dart';
import '../../core/constants/app_constants.dart';
import '../../core/models/outlet_model.dart';
import '../../core/models/user_model.dart';
import '../../core/repositories/outlet_repository.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/services/sync_service.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/dialog_layout.dart';

class OutletManagementScreen extends StatefulWidget {
  const OutletManagementScreen({super.key});
  @override
  State<OutletManagementScreen> createState() => _OutletManagementScreenState();
}

class _OutletManagementScreenState extends State<OutletManagementScreen> {
  final _repo = OutletRepository();
  final _userRepo = UserRepository();
  final _syncService = SyncService();
  List<OutletModel> _outlets = [];
  List<UserModel> _assignableEmployees = [];
  bool _loading = true;

  Future<void> _syncNow() async {
    await _syncService.syncAll();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final outletsFuture = _repo.getAllOutlets(activeOnly: false);
    final usersFuture = _userRepo.getUsersByRoles(const [AppConstants.roleOutlet, AppConstants.roleFactory]);
    final outlets = await outletsFuture;
    final users = await usersFuture;
    if (mounted) {
      setState(() {
        _outlets = outlets;
        _assignableEmployees = users;
        _loading = false;
      });
    }
  }

  bool _isFactoryOutletTap(OutletModel outlet) {
    final marker = AppConstants.locationFactory.toLowerCase();
    final name = outlet.name.toLowerCase();
    final location = outlet.location.toLowerCase();
    final id = outlet.id.toLowerCase();
    return name == marker ||
        name.contains(marker) ||
        location == marker ||
        location.contains(marker) ||
        id.contains(marker);
  }

  List<String> _rolesForOutletTap(OutletModel outlet) {
    return _isFactoryOutletTap(outlet)
        ? const [AppConstants.roleOutlet, AppConstants.roleFactory]
        : const [AppConstants.roleOutlet];
  }

  List<UserModel> _scopedAssignableEmployees(OutletModel outlet) {
    final roles = _rolesForOutletTap(outlet);
    return _assignableEmployees.where((u) => roles.contains(u.role)).toList();
  }

  List<UserModel> _employeesForOutlet(String outletId) {
    return _assignableEmployees.where((u) => u.outletId == outletId).toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));
  }

  OutletModel? _findOutletById(String id) {
    for (final outlet in _outlets) {
      if (outlet.id == id) return outlet;
    }
    return null;
  }

  Future<void> _assignEmployeeToOutlet({
    required UserModel employee,
    required OutletModel outlet,
    String? role,
    bool updateOutletManager = true,
  }) async {
    final previousOutletId = employee.outletId;
    final effectiveRole = role ?? employee.role;

    await _userRepo.assignUserToOutlet(
      user: employee,
      outletId: outlet.id,
      role: effectiveRole,
    );

    // Clear stale manager linkage if employee moved away from their previous outlet.
    if (previousOutletId != null && previousOutletId != outlet.id) {
      final previousOutlet = _findOutletById(previousOutletId);
      if (previousOutlet != null && previousOutlet.managerId == employee.id) {
        await _repo.updateOutlet(previousOutlet.copyWith(clearManagerId: true));
      }
    }

    if (!updateOutletManager) return;

    final latestOutlet = await _repo.getOutletById(outlet.id) ?? outlet;
    final hasManager = latestOutlet.managerId != null && latestOutlet.managerId!.isNotEmpty;

    // Keep outlet.manager_id in sync with assignment for outlet-role employees.
    if (effectiveRole == AppConstants.roleOutlet) {
      await _repo.updateOutlet(latestOutlet.copyWith(managerId: employee.id));
    } else if (!hasManager) {
      // Fallback: if no manager is set yet, assign the first member added.
      await _repo.updateOutlet(latestOutlet.copyWith(managerId: employee.id));
    } else if (latestOutlet.managerId == employee.id) {
      await _repo.updateOutlet(latestOutlet.copyWith(clearManagerId: true));
    }
  }

  Future<void> _showAssignExistingDialog(OutletModel outlet) async {
    final candidates = _scopedAssignableEmployees(outlet).where((u) => u.outletId != outlet.id).toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));

    if (candidates.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No available employees to assign.'), backgroundColor: AppColors.warning),
      );
      return;
    }

    UserModel? selected = candidates.first;
    final selectedRole = selected.role;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              insetPadding: kWideDialogInsetPadding,
              title: Text('Assign Employee to ${outlet.name}'),
              content: dialogWideContent(
                context,
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<UserModel>(
                      initialValue: selected,
                      decoration: const InputDecoration(labelText: 'Employee', border: OutlineInputBorder()),
                      items: candidates
                          .map((u) => DropdownMenuItem<UserModel>(
                                value: u,
                                child: Text('${u.fullName} (${u.role.toUpperCase()})'),
                              ))
                          .toList(),
                      onChanged: (value) => setDialogState(() => selected = value),
                    ),
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Selected role: ${selected?.role.toUpperCase() ?? selectedRole.toUpperCase()}',
                        style: const TextStyle(color: AppColors.grey700),
                      ),
                    ),
                  ],
                ),
                maxWidth: 720,
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                ElevatedButton(onPressed: () => Navigator.pop(ctx, selected != null), child: const Text('Assign')),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true || selected == null) return;
    await _assignEmployeeToOutlet(employee: selected!, outlet: outlet);
    await _syncNow();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${selected!.fullName} assigned to ${outlet.name}.'), backgroundColor: AppColors.success),
      );
    }
  }

  Future<void> _showSelectEmployeesModal(OutletModel outlet) async {
    final candidates = _scopedAssignableEmployees(outlet).where((u) => u.outletId != outlet.id).toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));

    if (candidates.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No available employees to assign.'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final selectedIds = <String>{};

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            insetPadding: kWideDialogInsetPadding,
            title: Text('Select Employees for ${outlet.name}'),
            content: dialogWideContent(
              context,
              SizedBox(
                height: 360,
                child: ListView.separated(
                  itemCount: candidates.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final employee = candidates[i];
                    final selected = selectedIds.contains(employee.id);
                    return CheckboxListTile(
                      value: selected,
                      contentPadding: EdgeInsets.zero,
                      title: Text(employee.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text('${employee.phone} • ${employee.role.toUpperCase()}'),
                      onChanged: (value) {
                        setDialogState(() {
                          if (value == true) {
                            selectedIds.add(employee.id);
                          } else {
                            selectedIds.remove(employee.id);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
              maxWidth: 780,
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: selectedIds.isEmpty ? null : () => Navigator.pop(ctx, true),
                child: Text('Assign (${selectedIds.length})'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || selectedIds.isEmpty) return;

    final selectedEmployees = candidates.where((e) => selectedIds.contains(e.id)).toList();
    final latestOutlet = await _repo.getOutletById(outlet.id) ?? outlet;
    final hasCurrentManager = latestOutlet.managerId != null && latestOutlet.managerId!.isNotEmpty;
    var managerAssignedInBatch = hasCurrentManager;

    for (final employee in selectedEmployees) {
      final canSetManager = !managerAssignedInBatch && employee.role == AppConstants.roleOutlet;
      await _assignEmployeeToOutlet(
        employee: employee,
        outlet: outlet,
        updateOutletManager: canSetManager,
      );
      if (canSetManager) managerAssignedInBatch = true;
    }

    await _syncNow();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${selectedEmployees.length} employee(s) assigned to ${outlet.name}.'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _showReplaceMemberDialog({
    required OutletModel currentOutlet,
    required UserModel employee,
  }) async {
    final candidates = _scopedAssignableEmployees(currentOutlet)
        .where((u) => u.id != employee.id && u.outletId != currentOutlet.id)
        .toList()
      ..sort((a, b) => a.fullName.compareTo(b.fullName));

    if (candidates.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No replacement members available.'), backgroundColor: AppColors.warning),
      );
      return;
    }

    UserModel? selected = candidates.first;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            insetPadding: kWideDialogInsetPadding,
            title: Text('Replace ${employee.fullName}'),
            content: dialogWideContent(
              context,
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<UserModel>(
                    initialValue: selected,
                    decoration: const InputDecoration(labelText: 'Choose replacement member', border: OutlineInputBorder()),
                    items: candidates
                        .map((u) => DropdownMenuItem<UserModel>(
                              value: u,
                              child: Text('${u.fullName} (${u.role.toUpperCase()})'),
                            ))
                        .toList(),
                    onChanged: (value) => setDialogState(() => selected = value),
                  ),
                  const SizedBox(height: 10),
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'This keeps roles unchanged and swaps outlet member assignment only.',
                      style: TextStyle(color: AppColors.grey700),
                    ),
                  ),
                ],
              ),
              maxWidth: 720,
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              ElevatedButton(onPressed: () => Navigator.pop(ctx, selected != null), child: const Text('Replace')),
            ],
          );
        },
      ),
    );

    if (confirmed != true || selected == null) return;

    if (employee.outletId == currentOutlet.id) {
      await _userRepo.updateUser(employee.copyWith(clearOutletId: true));
      if (currentOutlet.managerId == employee.id) {
        await _repo.updateOutlet(currentOutlet.copyWith(clearManagerId: true));
      }
    }

    await _assignEmployeeToOutlet(employee: selected!, outlet: currentOutlet);
    await _syncNow();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${selected!.fullName} replaced ${employee.fullName}.'), backgroundColor: AppColors.success),
      );
    }
  }

  Future<void> _removeMemberFromOutlet({
    required OutletModel outlet,
    required UserModel employee,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('Remove Member'),
        content: Text('Remove ${employee.fullName} from ${outlet.name}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );

    if (confirmed != true) return;

    await _userRepo.updateUser(employee.copyWith(clearOutletId: true));
    if (outlet.managerId == employee.id) {
      await _repo.updateOutlet(outlet.copyWith(clearManagerId: true));
    }

    await _syncNow();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${employee.fullName} removed from ${outlet.name}.'), backgroundColor: AppColors.success),
      );
    }
  }

  Future<void> _openOutletDetails(OutletModel outlet) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final employees = _employeesForOutlet(outlet.id);
            final manager = employees.where((e) => e.id == outlet.managerId).cast<UserModel?>().firstWhere(
                  (e) => e != null,
                  orElse: () => null,
                );
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: SizedBox(
                  height: MediaQuery.of(context).size.height * 0.72,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(outlet.name, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(outlet.location, style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.grey700)),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.primarySurface,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.person_pin_circle, size: 18, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                manager != null
                                    ? 'Manager: ${manager.fullName} (${manager.role.toUpperCase()})'
                                    : 'Manager: Not assigned yet',
                                style: const TextStyle(
                                  color: AppColors.grey800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.secondarySurface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.touch_app, color: AppColors.secondaryDark, size: 18),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tap Assign Existing or Add Employee to attach staff to this outlet.',
                                style: TextStyle(color: AppColors.grey800),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () async {
                              await _showAssignExistingDialog(outlet);
                              setSheetState(() {});
                            },
                            icon: const Icon(Icons.person_add_alt_1),
                            label: const Text('Assign Existing'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final authState = context.read<AuthBloc>().state;
                              final current = authState is AuthAuthenticated ? authState.user : null;
                              if (current?.isManagerOrAdmin ?? false) {
                                await _showSelectEmployeesModal(outlet);
                              } else {
                                await _showAssignExistingDialog(outlet);
                              }
                              setSheetState(() {});
                            },
                            icon: const Icon(Icons.add_business),
                            label: const Text('Add Employee'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text('Employees under this outlet', style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 8),
                      Expanded(
                        child: employees.isEmpty
                            ? const Center(
                                child: Text('No assigned employees yet.', style: TextStyle(color: AppColors.grey500)),
                              )
                            : ListView.separated(
                                itemCount: employees.length,
                                separatorBuilder: (_, __) => const Divider(height: 1),
                                itemBuilder: (_, i) {
                                  final employee = employees[i];
                                  final roleColor = employee.role == AppConstants.roleFactory ? AppColors.primary : AppColors.info;
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(
                                      backgroundColor: roleColor.withAlpha(26),
                                      child: Text(
                                        employee.firstName[0].toUpperCase(),
                                        style: TextStyle(color: roleColor, fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    title: Text(employee.fullName, style: const TextStyle(fontWeight: FontWeight.w600)),
                                    subtitle: Text('${employee.phone} • ${employee.role.toUpperCase()}'),
                                    trailing: PopupMenuButton<String>(
                                      onSelected: (value) async {
                                        if (value == 'replace') {
                                          await _showReplaceMemberDialog(currentOutlet: outlet, employee: employee);
                                        } else if (value == 'remove') {
                                          await _removeMemberFromOutlet(outlet: outlet, employee: employee);
                                        }
                                        setSheetState(() {});
                                      },
                                      itemBuilder: (_) => const [
                                        PopupMenuItem<String>(
                                          value: 'replace',
                                          child: ListTile(
                                            dense: true,
                                            leading: Icon(Icons.swap_horiz),
                                            title: Text('Replace Member'),
                                          ),
                                        ),
                                        PopupMenuItem<String>(
                                          value: 'remove',
                                          child: ListTile(
                                            dense: true,
                                            leading: Icon(Icons.remove_circle_outline, color: AppColors.error),
                                            title: Text('Remove from Outlet'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _addOutlet() async {
    final nameCtrl = TextEditingController();
    final locationCtrl = TextEditingController();
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('Add Outlet'),
        content: dialogWideContent(
          context,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Outlet Name *', border: OutlineInputBorder()), textCapitalization: TextCapitalization.words),
              const SizedBox(height: 12),
              TextField(controller: locationCtrl, decoration: const InputDecoration(labelText: 'Location *', border: OutlineInputBorder()), textCapitalization: TextCapitalization.words),
            ],
          ),
          maxWidth: 680,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (nameCtrl.text.trim().isNotEmpty && locationCtrl.text.trim().isNotEmpty) Navigator.pop(context, true);
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
    if (result != true) return;
    await _repo.createOutlet(name: nameCtrl.text.trim(), location: locationCtrl.text.trim());
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${nameCtrl.text.trim()} created ✓'), backgroundColor: AppColors.success),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Outlets',
      showBack: true,
      onRefresh: _load,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addOutlet,
        icon: const Icon(Icons.add_business),
        label: const Text('Add Outlet'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _outlets.isEmpty
              ? const Center(child: Text('No outlets registered.', style: TextStyle(color: AppColors.grey500)))
              : ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _outlets.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final o = _outlets[i];
                    return ListTile(
                      onTap: () => _openOutletDetails(o),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.primarySurface,
                        child: Icon(Icons.store, color: AppColors.primary, size: 20),
                      ),
                      title: Text(o.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(o.location),
                          const SizedBox(height: 2),
                          Text(
                            'Tap to assign or edit employees',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.secondaryDark),
                          ),
                        ],
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: o.isActive,
                            onChanged: (val) async {
                              await _repo.updateOutlet(o.copyWith(isActive: val));
                              await _load();
                            },
                            activeThumbColor: AppColors.primary,
                          ),
                          const Icon(Icons.chevron_right, color: AppColors.grey500),
                        ],
                      ),
                    );
                  },
                ),
    );
  }
}