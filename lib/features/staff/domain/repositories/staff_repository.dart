import 'package:fpdart/fpdart.dart';
import '../../../../core/error/failure.dart';
import '../entities/staff_user.dart';

abstract class StaffRepository {
  Future<Either<Failure, List<StaffUser>>> getStaffUsers();

  Future<Either<Failure, StaffUser>> createStaffUser({
    required String name,
    required StaffRole role,
    required String pin,
  });

  Future<Either<Failure, StaffUser>> updateStaffUser({
    required StaffUser user,
    String? newPin,
  });

  Future<Either<Failure, void>> deleteStaffUser(String id);

  Future<Either<Failure, StaffUser>> authenticate({
    required String userId,
    required String pin,
  });

  Future<Either<Failure, StaffUser>> verifyAnyAdminPin(String pin);

  String? getActiveStaffId();

  Future<void> setActiveStaffId(String? id);

  bool getRequirePinOnLaunch();

  Future<void> setRequirePinOnLaunch(bool value);
}
