import 'package:equatable/equatable.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/entities/staff_user.dart';
import '../../domain/repositories/staff_repository.dart';

part 'staff_event.dart';
part 'staff_state.dart';

StaffState? maybeWatchStaffState(BuildContext context) {
  try {
    return BlocProvider.of<StaffBloc>(context, listen: true).state;
  } on ProviderNotFoundException {
    return null;
  } on FlutterError {
    return null;
  }
}

StaffBloc? maybeReadStaffBloc(BuildContext context) {
  try {
    return BlocProvider.of<StaffBloc>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  } on FlutterError {
    return null;
  }
}

class StaffBloc extends Bloc<StaffEvent, StaffState> {
  final StaffRepository repository;

  StaffBloc({required this.repository}) : super(const StaffState()) {
    on<InitStaffEvent>(_onInit);
    on<UnlockWithPinEvent>(_onUnlockWithPin);
    on<LockTerminalEvent>(_onLock);
    on<CreateStaffUserEvent>(_onCreateUser);
    on<UpdateStaffUserEvent>(_onUpdateUser);
    on<DeleteStaffUserEvent>(_onDeleteUser);
    on<ToggleRequirePinOnLaunchEvent>(_onToggleRequirePin);
  }

  Future<void> _onInit(InitStaffEvent event, Emitter<StaffState> emit) async {
    emit(state.copyWith(
      status: StaffStatus.loading,
      clearError: true,
      clearActionMessage: true,
    ));

    final result = await repository.getStaffUsers();
    final requirePin = repository.getRequirePinOnLaunch();
    final savedActiveId = repository.getActiveStaffId();

    await result.fold(
      (failure) async {
        emit(state.copyWith(
          status: StaffStatus.error,
          errorMessage: failure.message,
        ));
      },
      (users) async {
        final activeList = users.where((u) => u.isActive).toList();
        StaffUser? activeUser;
        if (savedActiveId != null) {
          activeUser =
              activeList.where((u) => u.id == savedActiveId).firstOrNull;
        }
        activeUser ??=
            activeList.where((u) => u.role.isAdmin).firstOrNull ??
                activeList.firstOrNull;

        if (activeUser != null) {
          await repository.setActiveStaffId(activeUser.id);
        }

        emit(state.copyWith(
          status: StaffStatus.ready,
          users: users,
          activeUser: activeUser,
          isLocked: requirePin && activeList.isNotEmpty,
          requirePinOnLaunch: requirePin,
          clearError: true,
        ));
      },
    );
  }

  Future<void> _onUnlockWithPin(
      UnlockWithPinEvent event, Emitter<StaffState> emit) async {
    emit(state.copyWith(clearError: true, clearActionMessage: true));
    final result = await repository.authenticate(
      userId: event.userId,
      pin: event.pin,
    );

    result.fold(
      (failure) => emit(state.copyWith(errorMessage: failure.message)),
      (user) => emit(state.copyWith(
        status: StaffStatus.ready,
        activeUser: user,
        isLocked: false,
        actionMessage: 'Signed in as ${user.name}',
        clearError: true,
      )),
    );
  }

  void _onLock(LockTerminalEvent event, Emitter<StaffState> emit) {
    emit(state.copyWith(
      isLocked: true,
      clearError: true,
      clearActionMessage: true,
    ));
  }

  Future<void> _onCreateUser(
      CreateStaffUserEvent event, Emitter<StaffState> emit) async {
    emit(state.copyWith(clearError: true, clearActionMessage: true));
    final result = await repository.createStaffUser(
      name: event.name,
      role: event.role,
      pin: event.pin,
    );

    await result.fold(
      (failure) async {
        emit(state.copyWith(errorMessage: failure.message));
      },
      (created) async {
        final usersResult = await repository.getStaffUsers();
        usersResult.fold(
          (failure) => emit(state.copyWith(errorMessage: failure.message)),
          (users) => emit(state.copyWith(
            users: users,
            actionMessage: 'Added ${created.name} (${created.role.label})',
            clearError: true,
          )),
        );
      },
    );
  }

  Future<void> _onUpdateUser(
      UpdateStaffUserEvent event, Emitter<StaffState> emit) async {
    emit(state.copyWith(clearError: true, clearActionMessage: true));
    final result = await repository.updateStaffUser(
      user: event.user,
      newPin: event.newPin,
    );

    await result.fold(
      (failure) async {
        emit(state.copyWith(errorMessage: failure.message));
      },
      (updated) async {
        final usersResult = await repository.getStaffUsers();
        usersResult.fold(
          (failure) => emit(state.copyWith(errorMessage: failure.message)),
          (users) {
            final currentActive = state.activeUser;
            StaffUser? nextActive = currentActive;
            if (currentActive?.id == updated.id) {
              nextActive = updated.isActive
                  ? updated
                  : users.where((u) => u.isActive && u.role.isAdmin).firstOrNull;
            }
            emit(state.copyWith(
              users: users,
              activeUser: nextActive,
              actionMessage: 'Updated ${updated.name}',
              clearError: true,
            ));
          },
        );
      },
    );
  }

  Future<void> _onDeleteUser(
      DeleteStaffUserEvent event, Emitter<StaffState> emit) async {
    emit(state.copyWith(clearError: true, clearActionMessage: true));
    final result = await repository.deleteStaffUser(event.userId);

    await result.fold(
      (failure) async {
        emit(state.copyWith(errorMessage: failure.message));
      },
      (_) async {
        final usersResult = await repository.getStaffUsers();
        await usersResult.fold(
          (failure) async => emit(state.copyWith(errorMessage: failure.message)),
          (users) async {
            StaffUser? nextActive = state.activeUser;
            if (nextActive?.id == event.userId) {
              nextActive = users
                      .where((u) => u.isActive && u.role.isAdmin)
                      .firstOrNull ??
                  users.where((u) => u.isActive).firstOrNull;
              await repository.setActiveStaffId(nextActive?.id);
            }
            emit(state.copyWith(
              users: users,
              activeUser: nextActive,
              actionMessage: 'Staff account removed',
              clearError: true,
            ));
          },
        );
      },
    );
  }

  Future<void> _onToggleRequirePin(
      ToggleRequirePinOnLaunchEvent event, Emitter<StaffState> emit) async {
    await repository.setRequirePinOnLaunch(event.value);
    emit(state.copyWith(
      requirePinOnLaunch: event.value,
      actionMessage: event.value
          ? 'PIN will be required on app launch'
          : 'Auto-unlock enabled on app launch',
      clearError: true,
    ));
  }
}
