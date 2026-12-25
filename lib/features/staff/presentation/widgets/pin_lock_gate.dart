import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/entities/staff_user.dart';
import '../bloc/staff_bloc.dart';

class PinLockGate extends StatefulWidget {
  final Widget child;

  const PinLockGate({
    super.key,
    required this.child,
  });

  @override
  State<PinLockGate> createState() => _PinLockGateState();
}

class _PinLockGateState extends State<PinLockGate> {
  String? _selectedUserId;
  String _pin = '';

  void _onDigit(String digit, StaffState state) {
    if (_pin.length >= 6) return;
    setState(() {
      _pin += digit;
    });
  }

  void _onBackspace() {
    if (_pin.isEmpty) return;
    setState(() {
      _pin = _pin.substring(0, _pin.length - 1);
    });
  }

  void _onClear() {
    if (_pin.isEmpty) return;
    setState(() {
      _pin = '';
    });
  }

  void _submit(StaffState state) {
    final activeUsers = state.activeUsers;
    if (activeUsers.isEmpty || _pin.length < 4) return;
    final targetId = _selectedUserId ??
        state.activeUser?.id ??
        activeUsers.first.id;
    context.read<StaffBloc>().add(
          UnlockWithPinEvent(userId: targetId, pin: _pin),
        );
    setState(() {
      _pin = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<StaffBloc, StaffState>(
      listenWhen: (previous, current) =>
          previous.isLocked != current.isLocked && !current.isLocked,
      listener: (context, state) {
        setState(() {
          _pin = '';
          _selectedUserId = state.activeUser?.id;
        });
      },
      builder: (context, state) {
        if (!state.isLocked) {
          return widget.child;
        }

        final activeUsers = state.activeUsers;
        final selectedId = _selectedUserId != null &&
                activeUsers.any((u) => u.id == _selectedUserId)
            ? _selectedUserId!
            : (state.activeUser?.id ??
                (activeUsers.isNotEmpty ? activeUsers.first.id : ''));
        final surface = AppTheme.surface(context);
        final border = AppTheme.border(context);

        return Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.14),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.lock_rounded,
                          color: AppTheme.primaryColor,
                          size: 32,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Terminal Locked',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Select your profile and enter your PIN to continue.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (activeUsers.isNotEmpty)
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          alignment: WrapAlignment.center,
                          children: activeUsers.map((user) {
                            final selected = user.id == selectedId;
                            return ChoiceChip(
                              avatar: Icon(
                                user.role.isAdmin
                                    ? Icons.admin_panel_settings_outlined
                                    : Icons.person_outline,
                                size: 16,
                                color: selected
                                    ? AppTheme.primaryColor
                                    : null,
                              ),
                              label: Text('${user.name} (${user.role.label})'),
                              selected: selected,
                              onSelected: (_) {
                                setState(() {
                                  _selectedUserId = user.id;
                                  _pin = '';
                                });
                              },
                            );
                          }).toList(),
                        ),
                      const SizedBox(height: 20),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(6, (index) {
                          final filled = index < _pin.length;
                          return Container(
                            width: 14,
                            height: 14,
                            margin: const EdgeInsets.symmetric(horizontal: 6),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: filled
                                  ? AppTheme.primaryColor
                                  : Colors.transparent,
                              border: Border.all(
                                color: filled
                                    ? AppTheme.primaryColor
                                    : border,
                                width: 2,
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 12),
                      if (state.errorMessage != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Text(
                            state.errorMessage!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: border),
                        ),
                        child: Column(
                          children: [
                            for (final row in const [
                              ['1', '2', '3'],
                              ['4', '5', '6'],
                              ['7', '8', '9'],
                            ]) ...[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceEvenly,
                                children: row
                                    .map((digit) => _KeypadButton(
                                          label: digit,
                                          onTap: () => _onDigit(digit, state),
                                        ))
                                    .toList(),
                              ),
                              const SizedBox(height: 10),
                            ],
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                _KeypadButton(
                                  label: 'CLR',
                                  isAction: true,
                                  onTap: _onClear,
                                ),
                                _KeypadButton(
                                  label: '0',
                                  onTap: () => _onDigit('0', state),
                                ),
                                _KeypadButton(
                                  icon: Icons.backspace_outlined,
                                  isAction: true,
                                  onTap: _onBackspace,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _pin.length >= 4 && activeUsers.isNotEmpty
                              ? () => _submit(state)
                              : null,
                          icon: const Icon(Icons.lock_open_rounded),
                          label: const Text('Unlock'),
                        ),
                      ),
                      if (state.anyAdminHasDefaultPin) ...[
                        const SizedBox(height: 12),
                        Text(
                          'Default Owner PIN is 1234 — change it in Staff & Roles.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.55),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KeypadButton extends StatelessWidget {
  final String? label;
  final IconData? icon;
  final bool isAction;
  final VoidCallback onTap;

  const _KeypadButton({
    this.label,
    this.icon,
    this.isAction = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final border = AppTheme.border(context);
    return SizedBox(
      width: 76,
      height: 56,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          padding: EdgeInsets.zero,
        ),
        onPressed: onTap,
        child: icon != null
            ? Icon(icon, size: 22)
            : Text(
                label ?? '',
                style: TextStyle(
                  fontSize: isAction ? 13 : 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
      ),
    );
  }
}
