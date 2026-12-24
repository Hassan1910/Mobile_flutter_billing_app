// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'staff_user_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class StaffUserModelAdapter extends TypeAdapter<StaffUserModel> {
  @override
  final int typeId = 4;

  @override
  StaffUserModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    return StaffUserModel(
      id: (fields[0] as String?) ?? '',
      name: (fields[1] as String?) ?? '',
      roleName: (fields[2] as String?) ?? 'cashier',
      pinHash: (fields[3] as String?) ?? '',
      isActive: (fields[4] as bool?) ?? true,
      createdAt:
          (fields[5] as DateTime?) ?? DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  @override
  void write(BinaryWriter writer, StaffUserModel obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.roleName)
      ..writeByte(3)
      ..write(obj.pinHash)
      ..writeByte(4)
      ..write(obj.isActive)
      ..writeByte(5)
      ..write(obj.createdAt);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is StaffUserModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
