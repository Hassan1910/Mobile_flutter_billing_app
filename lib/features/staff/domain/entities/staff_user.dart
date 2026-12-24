import 'package:equatable/equatable.dart';
import '../../../../core/utils/pin_hasher.dart';

enum StaffRole { admin, cashier }

extension StaffRoleX on StaffRole {
  bool get isAdmin => this == StaffRole.admin;

  String get label => switch (this) {
        StaffRole.admin => 'Admin',
        StaffRole.cashier => 'Cashier',
      };

  static StaffRole fromName(String? value) {
    return StaffRole.values.firstWhere(
      (role) => role.name == value,
      orElse: () => StaffRole.cashier,
    );
  }
}

class StaffUser extends Equatable {
  final String id;
  final String name;
  final StaffRole role;
  final String pinHash;
  final bool isActive;
  final DateTime createdAt;

  const StaffUser({
    required this.id,
    required this.name,
    required this.role,
    required this.pinHash,
    this.isActive = true,
    required this.createdAt,
  });

  bool get hasDefaultPin => pinHash == PinHasher.hash(PinHasher.defaultAdminPin);

  StaffUser copyWith({
    String? id,
    String? name,
    StaffRole? role,
    String? pinHash,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return StaffUser(
      id: id ?? this.id,
      name: name ?? this.name,
      role: role ?? this.role,
      pinHash: pinHash ?? this.pinHash,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  List<Object?> get props => [id, name, role, pinHash, isActive, createdAt];
}
