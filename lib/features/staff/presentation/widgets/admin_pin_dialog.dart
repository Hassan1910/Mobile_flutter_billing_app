import 'package:flutter/material.dart';
import '../../../../core/utils/pin_hasher.dart';
import '../../domain/entities/staff_user.dart';
import '../bloc/staff_bloc.dart';

Future<bool> requestAdminAuthorization(
  BuildContext context, {
  required String reason,
}) async {
  final staffBloc = maybeReadStaffBloc(context);
  if (staffBloc == null) return true;
  if (staffBloc.state.isAdmin) return true;

  String pin = '';
  String? errorText;

  final authorized = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (context, setState) {
          void attemptUnlock() {
            final trimmed = pin.trim();
            final matched = staffBloc.state.users.any(
              (user) =>
                  user.isActive &&
                  user.role.isAdmin &&
                  PinHasher.verify(trimmed, user.pinHash),
            );
            if (matched) {
              Navigator.of(dialogContext).pop(true);
            } else {
              setState(() {
                errorText = 'Invalid Admin PIN. Try again.';
              });
            }
          }

          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.admin_panel_settings_outlined),
                SizedBox(width: 8),
                Expanded(child: Text('Admin PIN Required')),
              ],
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  reason,
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 12),
                TextField(
                  autofocus: true,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  decoration: InputDecoration(
                    labelText: 'Admin PIN',
                    counterText: '',
                    errorText: errorText,
                  ),
                  onChanged: (value) => pin = value,
                  onSubmitted: (_) => attemptUnlock(),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: attemptUnlock,
                child: const Text('Authorize'),
              ),
            ],
          );
        },
      );
    },
  );

  return authorized ?? false;
}
