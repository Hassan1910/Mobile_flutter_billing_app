part of 'staff_bloc.dart';

abstract class StaffEvent extends Equatable {
  const StaffEvent();

  @override
  List<Object?> get props => [];
}

class InitStaffEvent extends StaffEvent {
  const InitStaffEvent();
}

class UnlockWithPinEvent extends StaffEvent {
  final String userId;
  final String pin;

  const UnlockWithPinEvent({
    required this.userId,
    required this.pin,
  });

  @override
  List<Object?> get props => [userId, pin];
}

class LockTerminalEvent extends StaffEvent {
  const LockTerminalEvent();
}

class CreateStaffUserEvent extends StaffEvent {
  final String name;
  final StaffRole role;
  final String pin;

  const CreateStaffUserEvent({
    required this.name,
    required this.role,
    required this.pin,
  });

  @override
  List<Object?> get props => [name, role, pin];
}

class UpdateStaffUserEvent extends StaffEvent {
  final StaffUser user;
  final String? newPin;

  const UpdateStaffUserEvent({
    required this.user,
    this.newPin,
  });

  @override
  List<Object?> get props => [user, newPin];
}

class DeleteStaffUserEvent extends StaffEvent {
  final String userId;

  const DeleteStaffUserEvent(this.userId);

  @override
  List<Object?> get props => [userId];
}

class ToggleRequirePinOnLaunchEvent extends StaffEvent {
  final bool value;

  const ToggleRequirePinOnLaunchEvent(this.value);

  @override
  List<Object?> get props => [value];
}
