part of 'staff_bloc.dart';

enum StaffStatus { initial, loading, ready, error }

class StaffState extends Equatable {
  final StaffStatus status;
  final List<StaffUser> users;
  final StaffUser? activeUser;
  final bool isLocked;
  final bool requirePinOnLaunch;
  final String? errorMessage;
  final String? actionMessage;

  const StaffState({
    this.status = StaffStatus.initial,
    this.users = const [],
    this.activeUser,
    this.isLocked = false,
    this.requirePinOnLaunch = false,
    this.errorMessage,
    this.actionMessage,
  });

  bool get isAdmin => activeUser?.role.isAdmin ?? true;

  String get activeStaffName => activeUser?.name ?? '';

  List<StaffUser> get activeUsers => users.where((u) => u.isActive).toList();

  bool get anyAdminHasDefaultPin =>
      users.any((u) => u.isActive && u.role.isAdmin && u.hasDefaultPin);

  StaffState copyWith({
    StaffStatus? status,
    List<StaffUser>? users,
    StaffUser? activeUser,
    bool clearActiveUser = false,
    bool? isLocked,
    bool? requirePinOnLaunch,
    String? errorMessage,
    bool clearError = false,
    String? actionMessage,
    bool clearActionMessage = false,
  }) {
    return StaffState(
      status: status ?? this.status,
      users: users ?? this.users,
      activeUser: clearActiveUser ? null : (activeUser ?? this.activeUser),
      isLocked: isLocked ?? this.isLocked,
      requirePinOnLaunch: requirePinOnLaunch ?? this.requirePinOnLaunch,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      actionMessage:
          clearActionMessage ? null : (actionMessage ?? this.actionMessage),
    );
  }

  @override
  List<Object?> get props => [
        status,
        users,
        activeUser,
        isLocked,
        requirePinOnLaunch,
        errorMessage,
        actionMessage,
      ];
}
