import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/pin_hasher.dart';
import '../../domain/entities/staff_user.dart';
import '../bloc/staff_bloc.dart';

class StaffManagementPage extends StatefulWidget {
  const StaffManagementPage({super.key});

  @override
  State<StaffManagementPage> createState() => _StaffManagementPageState();
}

class _StaffManagementPageState extends State<StaffManagementPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: Icon(Icons.chevron_left,
              size: 28, color: Theme.of(context).primaryColor),
          onPressed: () => context.pop(),
        ),
        title: const Text('Staff & Roles',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        centerTitle: true,
      ),
      body: BlocConsumer<StaffBloc, StaffState>(
        listenWhen: (previous, current) =>
            (previous.errorMessage != current.errorMessage &&
                current.errorMessage != null) ||
            (previous.actionMessage != current.actionMessage &&
                current.actionMessage != null),
        listener: (context, state) {
          if (state.errorMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.errorMessage!),
                backgroundColor: Colors.red,
              ),
            );
          } else if (state.actionMessage != null) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(state.actionMessage!),
                backgroundColor: Colors.green,
              ),
            );
          }
        },
        builder: (context, state) {
          final surface = AppTheme.surface(context);
          final border = AppTheme.border(context);

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              if (state.anyAdminHasDefaultPin) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: Colors.orange.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded,
                          color: Colors.orange),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Security reminder: an Admin account is still using the default PIN (1234). Tap Edit to set a custom PIN.',
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(context).colorScheme.onSurface,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Container(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: border),
                ),
                child: SwitchListTile(
                  title: const Text(
                    'Require PIN on App Launch',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: const Text(
                    'Lock the POS terminal automatically whenever the app opens.',
                    style: TextStyle(fontSize: 12),
                  ),
                  value: state.requirePinOnLaunch,
                  onChanged: (value) {
                    context
                        .read<StaffBloc>()
                        .add(ToggleRequirePinOnLaunchEvent(value));
                  },
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'STAFF ACCOUNTS (${state.users.length})',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                  color: Theme.of(context)
                      .colorScheme
                      .onSurface
                      .withValues(alpha: 0.6),
                ),
              ),
              const SizedBox(height: 10),
              ...state.users.map((user) {
                final isCurrent = state.activeUser?.id == user.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isCurrent ? AppTheme.primaryColor : border,
                        width: isCurrent ? 1.5 : 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: user.role.isAdmin
                              ? AppTheme.primaryColor.withValues(alpha: 0.14)
                              : Colors.teal.withValues(alpha: 0.14),
                          child: Icon(
                            user.role.isAdmin
                                ? Icons.admin_panel_settings
                                : Icons.person,
                            color: user.role.isAdmin
                                ? AppTheme.primaryColor
                                : Colors.teal,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      user.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (isCurrent) ...[
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.teal.withValues(alpha: 0.14),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'ACTIVE',
                                        style: TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.teal,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 3),
                              Wrap(
                                spacing: 6,
                                children: [
                                  Text(
                                    user.role.label,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: user.role.isAdmin
                                          ? AppTheme.primaryColor
                                          : Colors.teal,
                                    ),
                                  ),
                                  Text(
                                    user.isActive ? '• Active' : '• Disabled',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: user.isActive
                                          ? Colors.green
                                          : Colors.red,
                                    ),
                                  ),
                                  if (user.role.isAdmin && user.hasDefaultPin)
                                    const Text(
                                      '• Default PIN',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.orange,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: 'Edit staff',
                          onPressed: () => _showStaffEditor(context, user: user),
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete_outline,
                              color: Colors.red),
                          tooltip: 'Delete staff',
                          onPressed: () => _confirmDelete(context, user),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showStaffEditor(context),
        backgroundColor: AppTheme.primaryColor,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add),
        label: const Text('Add Staff'),
      ),
    );
  }

  Future<void> _showStaffEditor(BuildContext context, {StaffUser? user}) async {
    final nameController = TextEditingController(text: user?.name ?? '');
    final pinController = TextEditingController();
    StaffRole role = user?.role ?? StaffRole.cashier;
    bool isActive = user?.isActive ?? true;
    String? errorText;
    final isEdit = user != null;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(isEdit ? 'Edit Staff Member' : 'Add Staff Member'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        hintText: 'e.g. Amina',
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Role',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: StaffRole.values.map((r) {
                        return ChoiceChip(
                          label: Text(r.label),
                          selected: role == r,
                          onSelected: (_) => setState(() => role = r),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: pinController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 6,
                      decoration: InputDecoration(
                        labelText:
                            isEdit ? 'New PIN (leave blank to keep)' : 'PIN',
                        hintText: '4-6 digits',
                        counterText: '',
                        errorText: errorText,
                      ),
                    ),
                    if (isEdit) ...[
                      const SizedBox(height: 8),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Active account'),
                        value: isActive,
                        onChanged: (v) => setState(() => isActive = v),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    final pin = pinController.text.trim();
                    if (name.isEmpty) {
                      setState(() => errorText = 'Name is required');
                      return;
                    }
                    if (!isEdit && !PinHasher.isValidPin(pin)) {
                      setState(() => errorText = 'PIN must be 4 to 6 digits');
                      return;
                    }
                    if (isEdit &&
                        pin.isNotEmpty &&
                        !PinHasher.isValidPin(pin)) {
                      setState(() => errorText = 'PIN must be 4 to 6 digits');
                      return;
                    }

                    final staffBloc = this.context.read<StaffBloc>();
                    if (isEdit) {
                      staffBloc.add(
                        UpdateStaffUserEvent(
                          user: user.copyWith(
                            name: name,
                            role: role,
                            isActive: isActive,
                          ),
                          newPin: pin.isEmpty ? null : pin,
                        ),
                      );
                    } else {
                      staffBloc.add(
                        CreateStaffUserEvent(
                          name: name,
                          role: role,
                          pin: pin,
                        ),
                      );
                    }
                    Navigator.of(dialogContext).pop();
                  },
                  child: Text(isEdit ? 'Save' : 'Create'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    pinController.dispose();
  }

  void _confirmDelete(BuildContext context, StaffUser user) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove Staff Member'),
        content: Text('Delete account for ${user.name}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              context.read<StaffBloc>().add(DeleteStaffUserEvent(user.id));
              Navigator.of(dialogContext).pop();
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
