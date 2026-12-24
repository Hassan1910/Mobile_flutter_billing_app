import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/staff_user.dart';
import '../bloc/staff_bloc.dart';

Future<void> showStaffSwitcherSheet(BuildContext context) async {
  final staffBloc = maybeReadStaffBloc(context);
  if (staffBloc == null) return;

  await showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppTheme.surface(context),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return BlocProvider.value(
        value: staffBloc,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: BlocBuilder<StaffBloc, StaffState>(
              builder: (context, state) {
                final activeUsers = state.activeUsers;
                final current = state.activeUser;

                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 44,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppTheme.border(context),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Switch Staff User',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (current != null)
                              Text(
                                'Signed in: ${current.name} • ${current.role.label}',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurface
                                      .withValues(alpha: 0.65),
                                ),
                              ),
                          ],
                        ),
                        OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(sheetContext).pop();
                            staffBloc.add(const LockTerminalEvent());
                          },
                          icon: const Icon(Icons.lock_outline, size: 16),
                          label: const Text('Lock'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight:
                            MediaQuery.of(sheetContext).size.height * 0.45,
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: activeUsers.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (_, index) {
                          final user = activeUsers[index];
                          final isCurrent = user.id == current?.id;
                          return ListTile(
                            leading: CircleAvatar(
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
                            title: Text(
                              user.name,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                            subtitle: Text(user.role.label),
                            trailing: isCurrent
                                ? const Icon(Icons.check_circle,
                                    color: Colors.teal)
                                : const Icon(Icons.pin_outlined),
                            onTap: isCurrent
                                ? null
                                : () async {
                                    Navigator.of(sheetContext).pop();
                                    final pin = await _promptPinForUser(
                                      context,
                                      user,
                                    );
                                    if (pin != null && pin.isNotEmpty) {
                                      staffBloc.add(
                                        UnlockWithPinEvent(
                                          userId: user.id,
                                          pin: pin,
                                        ),
                                      );
                                    }
                                  },
                          );
                        },
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

Future<String?> _promptPinForUser(BuildContext context, StaffUser user) async {
  String pin = '';
  return showDialog<String>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Text('Enter PIN for ${user.name}'),
        content: TextField(
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: '4-6 digit PIN',
            counterText: '',
          ),
          onChanged: (value) => pin = value.trim(),
          onSubmitted: (_) => Navigator.of(dialogContext).pop(pin),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(pin),
            child: const Text('Switch'),
          ),
        ],
      );
    },
  );
}
