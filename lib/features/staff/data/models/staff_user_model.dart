import 'package:hive/hive.dart';
import '../../domain/entities/staff_user.dart';

part 'staff_user_model.g.dart';

@HiveType(typeId: 4)
class StaffUserModel {
  @HiveField(0)
  final String id;
  @HiveField(1)
  final String name;
  @HiveField(2)
  final String roleName;
  @HiveField(3)
  final String pinHash;
  @HiveField(4, defaultValue: true)
  final bool isActive;
  @HiveField(5)
  final DateTime createdAt;

  const StaffUserModel({
    required this.id,
    required this.name,
    required this.roleName,
    required this.pinHash,
    this.isActive = true,
    required this.createdAt,
  });

  factory StaffUserModel.fromEntity(StaffUser user) {
    return StaffUserModel(
      id: user.id,
      name: user.name,
      roleName: user.role.name,
      pinHash: user.pinHash,
      isActive: user.isActive,
      createdAt: user.createdAt,
    );
  }

  StaffUser toEntity() {
    return StaffUser(
      id: id,
      name: name,
      role: StaffRoleX.fromName(roleName),
      pinHash: pinHash,
      isActive: isActive,
      createdAt: createdAt,
    );
  }
}
