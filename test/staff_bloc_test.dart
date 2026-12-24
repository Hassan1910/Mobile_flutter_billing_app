import 'dart:io';

import 'package:billing_app/core/data/hive_database.dart';
import 'package:billing_app/features/staff/data/models/staff_user_model.dart';
import 'package:billing_app/features/staff/data/repositories/staff_repository_impl.dart';
import 'package:billing_app/features/staff/domain/entities/staff_user.dart';
import 'package:billing_app/features/staff/presentation/bloc/staff_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

void main() {
  late Directory tempDir;
  late StaffRepositoryImpl repository;
  late StaffBloc bloc;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('billing_staff_test_');
    Hive.init(tempDir.path);
    if (!Hive.isAdapterRegistered(4)) {
      Hive.registerAdapter(StaffUserModelAdapter());
    }
    await Hive.openBox<StaffUserModel>(HiveDatabase.staffBoxName);
    await Hive.openBox(HiveDatabase.settingsBoxName);
    repository = StaffRepositoryImpl();
    bloc = StaffBloc(repository: repository);
  });

  tearDown(() async {
    await bloc.close();
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<StaffState> waitFor(bool Function(StaffState state) predicate) {
    if (predicate(bloc.state)) return Future.value(bloc.state);
    return bloc.stream.firstWhere(predicate).timeout(const Duration(seconds: 5));
  }

  test('InitStaffEvent seeds default Owner Admin and unlocks when requirePin is false',
      () async {
    final readyFuture = waitFor((s) => s.status == StaffStatus.ready);
    bloc.add(const InitStaffEvent());
    final ready = await readyFuture;

    expect(ready.status, StaffStatus.ready);
    expect(ready.users.length, 1);
    expect(ready.activeUser!.name, 'Owner');
    expect(ready.activeUser!.role, StaffRole.admin);
    expect(ready.isLocked, isFalse);
    expect(ready.anyAdminHasDefaultPin, isTrue);
  });

  test('InitStaffEvent starts locked when requirePinOnLaunch is true',
      () async {
    await repository.setRequirePinOnLaunch(true);
    final lockedFuture = waitFor((s) => s.status == StaffStatus.ready);
    bloc.add(const InitStaffEvent());
    await lockedFuture;

    expect(bloc.state.isLocked, isTrue);
    expect(bloc.state.requirePinOnLaunch, isTrue);

    final unlockedFuture = waitFor((s) => !s.isLocked);
    bloc.add(UnlockWithPinEvent(
      userId: bloc.state.activeUser!.id,
      pin: '1234',
    ));
    await unlockedFuture;
    expect(bloc.state.isLocked, isFalse);
  });

  test('creates Cashier, rejects bad PIN, switches on valid PIN, and locks',
      () async {
    final readyFuture = waitFor((s) => s.status == StaffStatus.ready);
    bloc.add(const InitStaffEvent());
    await readyFuture;

    final createdFuture = waitFor((s) => s.users.length == 2);
    bloc.add(const CreateStaffUserEvent(
      name: 'Amina',
      role: StaffRole.cashier,
      pin: '5678',
    ));
    await createdFuture;

    final cashier = bloc.state.users.firstWhere((u) => u.name == 'Amina');

    // Wrong PIN fails
    final errFuture = waitFor((s) => s.errorMessage != null);
    bloc.add(UnlockWithPinEvent(userId: cashier.id, pin: '0000'));
    await errFuture;
    expect(bloc.state.errorMessage, isNotNull);
    expect(bloc.state.activeUser!.name, 'Owner');

    // Correct PIN switches user
    final switchedFuture = waitFor((s) => s.activeUser?.name == 'Amina');
    bloc.add(UnlockWithPinEvent(userId: cashier.id, pin: '5678'));
    await switchedFuture;
    expect(bloc.state.activeUser!.name, 'Amina');
    expect(bloc.state.isAdmin, isFalse);

    // Lock terminal
    final lockedFuture = waitFor((s) => s.isLocked);
    bloc.add(const LockTerminalEvent());
    await lockedFuture;
    expect(bloc.state.isLocked, isTrue);
  });

  test('blocks deleting or demoting the last active Admin', () async {
    final readyFuture = waitFor((s) => s.status == StaffStatus.ready);
    bloc.add(const InitStaffEvent());
    await readyFuture;

    final owner = bloc.state.users.single;
    final delErrFuture = waitFor((s) => s.errorMessage != null);
    bloc.add(DeleteStaffUserEvent(owner.id));
    await delErrFuture;
    expect(bloc.state.users.length, 1);
    expect(bloc.state.errorMessage, contains('Admin'));

    final updErrFuture = waitFor((s) => s.errorMessage != null && s.users.single.role == StaffRole.admin);
    bloc.add(UpdateStaffUserEvent(
      user: owner.copyWith(role: StaffRole.cashier),
    ));
    await updErrFuture;
    expect(bloc.state.users.single.role, StaffRole.admin);
    expect(bloc.state.errorMessage, contains('Admin'));
  });
}
