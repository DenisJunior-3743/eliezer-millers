import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/models/user_model.dart';
import '../../core/models/outlet_model.dart';
import '../../core/repositories/user_repository.dart';
import '../../core/repositories/outlet_repository.dart';
import '../../core/services/auth_service.dart';
import '../../core/services/sync_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../shared/widgets/app_screen_wrapper.dart';
import '../shared/widgets/dialog_layout.dart';
import '../shared/widgets/app_text_field.dart';
import '../shared/widgets/app_button.dart';
import 'package:uuid/uuid.dart';

class EmployeeManagementScreen extends StatefulWidget {
  const EmployeeManagementScreen({super.key});
  @override
  State<EmployeeManagementScreen> createState() => _EmployeeManagementScreenState();
}

class _EmployeeManagementScreenState extends State<EmployeeManagementScreen> {
  final _userRepo = UserRepository();
  final _outletRepo = OutletRepository();
  final _authService = AuthService();
  final _syncService = SyncService();
  final _currency = NumberFormat('#,##0 UGX', 'en_US');

  List<UserModel> _users = [];
  List<OutletModel> _outlets = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final users = await _userRepo.getAllUsers();
    final outlets = await _outletRepo.getAllOutlets();
    if (mounted) setState(() { _users = users; _outlets = outlets; _loading = false; });
  }

  Future<void> _syncNow() async {
    await _syncService.syncAll();
  }

  Color _roleColor(String role) {
    switch (role) {
      case AppConstants.roleManager: return AppColors.error;
      case AppConstants.roleAdmin: return AppColors.info;
      case AppConstants.roleFactory: return AppColors.primary;
      default: return AppColors.accent;
    }
  }

  Future<void> _showEditEmployee(UserModel user) async {
    final formKey = GlobalKey<FormState>();
    final firstNameCtrl = TextEditingController(text: user.firstName);
    final lastNameCtrl = TextEditingController(text: user.lastName);
    final otherNameCtrl = TextEditingController(text: user.otherName ?? '');
    final phoneCtrl = TextEditingController(text: user.phone);
    final salaryCtrl = TextEditingController(text: user.salary.toStringAsFixed(user.salary % 1 == 0 ? 0 : 2));

    var role = user.role;
    OutletModel? selectedOutlet = user.outletId == null
        ? null
        : _outlets.where((o) => o.id == user.outletId).cast<OutletModel?>().firstWhere((o) => o != null, orElse: () => null);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            insetPadding: kWideDialogInsetPadding,
            title: Text('Edit ${user.fullName}'),
            content: dialogWideContent(
              context,
              Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppTextField(
                      controller: firstNameCtrl,
                      label: 'First Name *',
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    AppTextField(
                      controller: lastNameCtrl,
                      label: 'Last Name *',
                      textCapitalization: TextCapitalization.words,
                      validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 10),
                    AppTextField(
                      controller: otherNameCtrl,
                      label: 'Other Name (optional)',
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 10),
                    AppTextField(
                      controller: phoneCtrl,
                      label: 'Phone *',
                      prefixIcon: Icons.phone,
                      keyboardType: TextInputType.phone,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        if (!RegExp(AppConstants.ugPhonePattern).hasMatch(v.trim())) return 'Enter valid UG phone';
                        return null;
                      },
                    ),
                    const SizedBox(height: 10),
                    AppTextField(
                      controller: salaryCtrl,
                      label: 'Salary (UGX)',
                      prefixIcon: Icons.money,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: role,
                      decoration: const InputDecoration(labelText: 'Role', border: OutlineInputBorder()),
                      items: [
                        AppConstants.roleManager,
                        AppConstants.roleAdmin,
                        AppConstants.roleFactory,
                        AppConstants.roleOutlet,
                      ].map((r) => DropdownMenuItem(value: r, child: Text(r.toUpperCase()))).toList(),
                      onChanged: (r) => setDialogState(() {
                        if (r == null) return;
                        role = r;
                        if (role != AppConstants.roleOutlet) selectedOutlet = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    if (role == AppConstants.roleOutlet)
                      DropdownButtonFormField<OutletModel>(
                        initialValue: selectedOutlet,
                        decoration: const InputDecoration(labelText: 'Assign Outlet', border: OutlineInputBorder()),
                        items: _outlets.map((o) => DropdownMenuItem(value: o, child: Text(o.name))).toList(),
                        validator: (o) => role == AppConstants.roleOutlet && o == null ? 'Select outlet' : null,
                        onChanged: (o) => setDialogState(() => selectedOutlet = o),
                      ),
                  ],
                ),
              ),
              maxWidth: 760,
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
              ElevatedButton(
                onPressed: () {
                  if (formKey.currentState?.validate() ?? false) {
                    Navigator.pop(ctx, true);
                  }
                },
                child: const Text('Save'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true) return;

    final updated = user.copyWith(
      firstName: firstNameCtrl.text.trim(),
      lastName: lastNameCtrl.text.trim(),
      otherName: otherNameCtrl.text.trim().isEmpty ? null : otherNameCtrl.text.trim(),
      phone: phoneCtrl.text.trim(),
      salary: double.tryParse(salaryCtrl.text.trim()) ?? 0,
      role: role,
      outletId: role == AppConstants.roleOutlet ? selectedOutlet?.id : null,
      clearOutletId: role != AppConstants.roleOutlet,
    );

    await _userRepo.updateUser(updated);

    // Keep outlet manager link consistent when outlet assignment/role changes.
    if (user.outletId != null) {
      final previousOutlet = _outlets.where((o) => o.id == user.outletId).cast<OutletModel?>().firstWhere((o) => o != null, orElse: () => null);
      if (previousOutlet != null && previousOutlet.managerId == user.id && (updated.outletId != user.outletId || updated.role != AppConstants.roleOutlet)) {
        await _outletRepo.updateOutlet(previousOutlet.copyWith(clearManagerId: true));
      }
    }
    if (updated.role == AppConstants.roleOutlet && updated.outletId != null) {
      final newOutlet = _outlets.where((o) => o.id == updated.outletId).cast<OutletModel?>().firstWhere((o) => o != null, orElse: () => null);
      if (newOutlet != null && (newOutlet.managerId == null || newOutlet.managerId == updated.id)) {
        await _outletRepo.updateOutlet(newOutlet.copyWith(managerId: updated.id));
      }
    }

    await _syncNow();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Employee updated.'), backgroundColor: AppColors.success),
      );
    }
  }

  Future<void> _removeEmployee(UserModel user) async {
    if (user.outletId == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User is not assigned to an outlet.'), backgroundColor: AppColors.warning),
      );
      return;
    }

    final outlet = _outlets.where((o) => o.id == user.outletId).cast<OutletModel?>().firstWhere((o) => o != null, orElse: () => null);
    final outletName = outlet?.name ?? 'this outlet';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        insetPadding: kWideDialogInsetPadding,
        title: const Text('Deregister Member'),
        content: Text('Remove ${user.fullName} from $outletName assignment? They will remain active for reassignment.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Deregister')),
        ],
      ),
    );

    if (confirmed != true) return;

    await _userRepo.updateUser(user.copyWith(clearOutletId: true));
    if (outlet != null && outlet.managerId == user.id) {
      await _outletRepo.updateOutlet(outlet.copyWith(clearManagerId: true));
    }

    await _syncNow();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Member deregistered from outlet.'), backgroundColor: AppColors.success),
      );
    }
  }

  Future<void> _showAddEmployee() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddEmployeeScreen(
          outlets: _outlets,
          authService: _authService,
        ),
      ),
    );

    if (created == true) {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Employees',
      showBack: true,
      onRefresh: _load,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddEmployee,
        icon: const Icon(Icons.person_add),
        label: const Text('Add Employee'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _users.isEmpty
              ? const Center(child: Text('No employees yet.', style: TextStyle(color: AppColors.grey500)))
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minWidth: MediaQuery.of(context).size.width - 32),
                    child: DataTable(
                      headingRowColor: WidgetStateProperty.all(AppColors.primarySurface),
                      dataRowMinHeight: 52,
                      dataRowMaxHeight: 64,
                      columnSpacing: 24,
                      columns: const [
                        DataColumn(label: Text('#', style: TextStyle(fontWeight: FontWeight.w700))),
                        DataColumn(label: Text('Name', style: TextStyle(fontWeight: FontWeight.w700))),
                        DataColumn(label: Text('Phone', style: TextStyle(fontWeight: FontWeight.w700))),
                        DataColumn(label: Text('Role', style: TextStyle(fontWeight: FontWeight.w700))),
                        DataColumn(label: Text('Salary', style: TextStyle(fontWeight: FontWeight.w700)), numeric: true),
                        DataColumn(label: Text('Edit', style: TextStyle(fontWeight: FontWeight.w700))),
                        DataColumn(label: Text('Remove', style: TextStyle(fontWeight: FontWeight.w700))),
                      ],
                      rows: List.generate(_users.length, (i) {
                        final u = _users[i];
                        final rc = _roleColor(u.role);
                        return DataRow(cells: [
                          DataCell(
                            CircleAvatar(
                              radius: 16,
                              backgroundColor: rc.withAlpha(26),
                              child: Text(u.firstName[0].toUpperCase(),
                                  style: TextStyle(color: rc, fontWeight: FontWeight.bold, fontSize: 13)),
                            ),
                          ),
                          DataCell(Text(u.fullName,
                              style: const TextStyle(fontWeight: FontWeight.w600))),
                          DataCell(Text(u.phone)),
                          DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: rc.withAlpha(26),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(u.role.toUpperCase(),
                                  style: TextStyle(color: rc, fontSize: 10, fontWeight: FontWeight.bold)),
                            ),
                          ),
                          DataCell(Text(
                            _currency.format(u.salary),
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: u.salary > 0 ? AppColors.primary : AppColors.grey500,
                            ),
                          )),
                          DataCell(
                            IconButton(
                              tooltip: 'Edit employee',
                              icon: const Icon(Icons.edit, color: AppColors.secondaryDark),
                              onPressed: () => _showEditEmployee(u),
                            ),
                          ),
                          DataCell(
                            IconButton(
                              tooltip: 'Deregister from outlet',
                              icon: const Icon(Icons.delete_outline, color: AppColors.error),
                              onPressed: () => _removeEmployee(u),
                            ),
                          ),
                        ]);
                      }),
                    ),
                  ),
                ),
    );
  }
}

class AddEmployeeScreen extends StatefulWidget {
  final List<OutletModel> outlets;
  final AuthService authService;
  final OutletModel? initialOutlet;

  const AddEmployeeScreen({
    super.key,
    required this.outlets,
    required this.authService,
    this.initialOutlet,
  });

  @override
  State<AddEmployeeScreen> createState() => _AddEmployeeScreenState();
}

class _AddEmployeeScreenState extends State<AddEmployeeScreen> {
  final formKey = GlobalKey<FormState>();
  final firstNameCtrl = TextEditingController();
  final lastNameCtrl = TextEditingController();
  final otherNameCtrl = TextEditingController();
  final usernameCtrl = TextEditingController();
  final phoneCtrl = TextEditingController();
  final salaryCtrl = TextEditingController();
  final passwordCtrl = TextEditingController();
  String role = AppConstants.roleOutlet;
  String gender = 'male';
  OutletModel? selectedOutlet;
  bool _obscurePassword = true;
  bool submitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialOutlet != null) {
      selectedOutlet = widget.initialOutlet;
      role = AppConstants.roleOutlet;
    }
  }

  @override
  void dispose() {
    firstNameCtrl.dispose();
    lastNameCtrl.dispose();
    otherNameCtrl.dispose();
    usernameCtrl.dispose();
    phoneCtrl.dispose();
    salaryCtrl.dispose();
    passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!formKey.currentState!.validate()) return;
    setState(() => submitting = true);
    final newUser = UserModel(
      id: const Uuid().v4(),
      firstName: firstNameCtrl.text.trim(),
      lastName: lastNameCtrl.text.trim(),
      otherName: otherNameCtrl.text.trim().isEmpty ? null : otherNameCtrl.text.trim(),
      gender: gender,
      phone: phoneCtrl.text.trim(),
      salary: double.tryParse(salaryCtrl.text.trim()) ?? 0,
      role: role,
      outletId: selectedOutlet?.id,
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
    );
    try {
      await widget.authService.createAccount(newUser, usernameCtrl.text.trim(), passwordCtrl.text);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${newUser.fullName} added ✓'), backgroundColor: AppColors.success),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScreenWrapper(
      title: 'Add Employee',
      showBack: true,
      showHeaderSection: false,
      body: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(26),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Employee Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final compact = constraints.maxWidth < 420;
                      if (compact) {
                        return Column(
                          children: [
                            AppTextField(controller: firstNameCtrl, label: 'First Name *', textCapitalization: TextCapitalization.words, validator: (v) => v == null || v.isEmpty ? 'Required' : null),
                            const SizedBox(height: 10),
                            AppTextField(controller: lastNameCtrl, label: 'Last Name *', textCapitalization: TextCapitalization.words, validator: (v) => v == null || v.isEmpty ? 'Required' : null),
                          ],
                        );
                      }

                      return Row(children: [
                        Expanded(child: AppTextField(controller: firstNameCtrl, label: 'First Name *', textCapitalization: TextCapitalization.words, validator: (v) => v == null || v.isEmpty ? 'Required' : null)),
                        const SizedBox(width: 10),
                        Expanded(child: AppTextField(controller: lastNameCtrl, label: 'Last Name *', textCapitalization: TextCapitalization.words, validator: (v) => v == null || v.isEmpty ? 'Required' : null)),
                      ]);
                    },
                  ),
                  const SizedBox(height: 10),
                  AppTextField(controller: otherNameCtrl, label: 'Other Name (optional)', textCapitalization: TextCapitalization.words),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: phoneCtrl,
                    label: 'Phone *',
                    prefixIcon: Icons.phone,
                    keyboardType: TextInputType.phone,
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Required';
                      if (!RegExp(AppConstants.ugPhonePattern).hasMatch(v)) return 'Enter valid UG phone';
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  AppTextField(controller: salaryCtrl, label: 'Salary (UGX)', prefixIcon: Icons.money, keyboardType: TextInputType.number),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      const Text('Gender: ', style: TextStyle(fontWeight: FontWeight.w600)),
                      ChoiceChip(label: const Text('Male'), selected: gender == 'male', onSelected: (_) => setState(() => gender = 'male')),
                      ChoiceChip(label: const Text('Female'), selected: gender == 'female', onSelected: (_) => setState(() => gender = 'female')),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withAlpha(26),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Account Credentials', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 16),
                  AppTextField(
                    controller: usernameCtrl,
                    label: 'Username *',
                    prefixIcon: Icons.person,
                    textCapitalization: TextCapitalization.none,
                    validator: (v) {
                      if (v == null || v.isEmpty) return 'Required';
                      if (v.length < 3) return 'Min 3 characters';
                      return null;
                    },
                  ),
                  const SizedBox(height: 10),
                  AppTextField(
                    controller: passwordCtrl,
                    label: 'Password *',
                    hint: 'Password looks saved',
                    prefixIcon: Icons.lock,
                    obscureText: _obscurePassword,
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility : Icons.visibility_off,
                        color: AppColors.grey600,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                    validator: (v) => (v?.length ?? 0) < 6 ? 'Min 6 chars' : null,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Role', border: OutlineInputBorder()),
                    items: [
                      AppConstants.roleManager,
                      AppConstants.roleAdmin,
                      AppConstants.roleFactory,
                      AppConstants.roleOutlet,
                    ].map((r) => DropdownMenuItem(value: r, child: Text(r.toUpperCase()))).toList(),
                    onChanged: (r) => setState(() {
                      role = r!;
                      if (role != AppConstants.roleOutlet) selectedOutlet = null;
                    }),
                  ),
                  const SizedBox(height: 10),
                  if (role == AppConstants.roleOutlet)
                    DropdownButtonFormField<OutletModel>(
                      initialValue: selectedOutlet,
                      decoration: const InputDecoration(labelText: 'Assign Outlet', border: OutlineInputBorder()),
                      items: widget.outlets.map((o) => DropdownMenuItem(value: o, child: Text(o.name))).toList(),
                      onChanged: (o) => setState(() => selectedOutlet = o),
                    ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: submitting ? 'Creating...' : 'Create Account',
                    isFullWidth: true,
                    icon: Icons.person_add,
                    onPressed: submitting ? null : _submit,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}