import 'package:fpdart/fpdart.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/data/hive_database.dart';
import '../../../../core/error/failure.dart';
import '../../../../core/utils/pin_hasher.dart';
import '../../domain/entities/staff_user.dart';
import '../../domain/repositories/staff_repository.dart';
import '../models/staff_user_model.dart';

class StaffRepositoryImpl implements StaffRepository {
  static const String _activeStaffKey = 'active_staff_id';
  static const String _requirePinOnLaunchKey = 'require_pin_on_launch';
  static const String _defaultAdminId = 'default-admin';

  final Uuid _uuid;

  StaffRepositoryImpl({Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  List<StaffUser> _sorted(Iterable<StaffUser> users) {
    final list = users.toList()
      ..sort((a, b) {
        if (a.role != b.role) {
          return a.role.isAdmin ? -1 : 1;
        }
        return a.createdAt.compareTo(b.createdAt);
      });
    return list;
  }

  @override
  Future<Either<Failure, List<StaffUser>>> getStaffUsers() async {
    try {
      final box = HiveDatabase.staffBox;
      if (box.isEmpty) {
        final owner = StaffUser(
          id: _defaultAdminId,
          name: 'Owner',
          role: StaffRole.admin,
          pinHash: PinHasher.hash(PinHasher.defaultAdminPin),
          isActive: true,
          createdAt: DateTime.now(),
        );
        await box.put(owner.id, StaffUserModel.fromEntity(owner));
      }
      final users = box.values.map((model) => model.toEntity());
      return Right(_sorted(users));
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, StaffUser>> createStaffUser({
    required String name,
    required StaffRole role,
    required String pin,
  }) async {
    final trimmedName = name.trim();
    if (trimmedName.isEmpty) {
      return const Left(CacheFailure('Staff name cannot be empty.'));
    }
    if (!PinHasher.isValidPin(pin)) {
      return const Left(CacheFailure('PIN must be 4 to 6 digits.'));
    }
    try {
      final user = StaffUser(
        id: _uuid.v4(),
        name: trimmedName,
        role: role,
        pinHash: PinHasher.hash(pin),
        isActive: true,
        createdAt: DateTime.now(),
      );
      await HiveDatabase.staffBox
          .put(user.id, StaffUserModel.fromEntity(user));
      return Right(user);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, StaffUser>> updateStaffUser({
    required StaffUser user,
    String? newPin,
  }) async {
    final trimmedName = user.name.trim();
    if (trimmedName.isEmpty) {
      return const Left(CacheFailure('Staff name cannot be empty.'));
    }
    if (newPin != null && newPin.trim().isNotEmpty && !PinHasher.isValidPin(newPin)) {
      return const Left(CacheFailure('PIN must be 4 to 6 digits.'));
    }

    try {
      final box = HiveDatabase.staffBox;
      final existingModel = box.get(user.id);
      if (existingModel == null) {
        return const Left(CacheFailure('Staff user not found.'));
      }

      final updated = user.copyWith(
        name: trimmedName,
        pinHash: (newPin != null && newPin.trim().isNotEmpty)
            ? PinHasher.hash(newPin)
            : user.pinHash,
      );

      final allAfterUpdate = box.values.map((m) {
        return m.id == updated.id ? updated : m.toEntity();
      });
      final activeAdminCount =
          allAfterUpdate.where((u) => u.isActive && u.role.isAdmin).length;
      if (activeAdminCount == 0) {
        return const Left(
          CacheFailure('At least one active Admin account is required.'),
        );
      }

      await box.put(updated.id, StaffUserModel.fromEntity(updated));
      return Right(updated);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, void>> deleteStaffUser(String id) async {
    try {
      final box = HiveDatabase.staffBox;
      final target = box.get(id);
      if (target == null) {
        return const Left(CacheFailure('Staff user not found.'));
      }

      final remainingActiveAdmins = box.values
          .map((m) => m.toEntity())
          .where((u) => u.id != id && u.isActive && u.role.isAdmin)
          .length;
      if (remainingActiveAdmins == 0) {
        return const Left(
          CacheFailure('At least one active Admin account is required.'),
        );
      }

      await box.delete(id);
      return const Right(null);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, StaffUser>> authenticate({
    required String userId,
    required String pin,
  }) async {
    try {
      final model = HiveDatabase.staffBox.get(userId);
      if (model == null) {
        return const Left(CacheFailure('Staff account not found.'));
      }
      final user = model.toEntity();
      if (!user.isActive) {
        return const Left(CacheFailure('This staff account is deactivated.'));
      }
      if (!PinHasher.verify(pin, user.pinHash)) {
        return const Left(CacheFailure('Incorrect PIN. Please try again.'));
      }
      await setActiveStaffId(user.id);
      return Right(user);
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  Future<Either<Failure, StaffUser>> verifyAnyAdminPin(String pin) async {
    try {
      final admins = HiveDatabase.staffBox.values
          .map((m) => m.toEntity())
          .where((u) => u.isActive && u.role.isAdmin);
      for (final admin in admins) {
        if (PinHasher.verify(pin, admin.pinHash)) {
          return Right(admin);
        }
      }
      return const Left(CacheFailure('Invalid Admin PIN.'));
    } catch (e) {
      return Left(CacheFailure(e.toString()));
    }
  }

  @override
  String? getActiveStaffId() {
    return HiveDatabase.settingsBox.get(_activeStaffKey) as String?;
  }

  @override
  Future<void> setActiveStaffId(String? id) async {
    if (id == null) {
      await HiveDatabase.settingsBox.delete(_activeStaffKey);
    } else {
      await HiveDatabase.settingsBox.put(_activeStaffKey, id);
    }
  }

  @override
  bool getRequirePinOnLaunch() {
    return (HiveDatabase.settingsBox.get(_requirePinOnLaunchKey) as bool?) ??
        false;
  }

  @override
  Future<void> setRequirePinOnLaunch(bool value) async {
    await HiveDatabase.settingsBox.put(_requirePinOnLaunchKey, value);
  }
}
