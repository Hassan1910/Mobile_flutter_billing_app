// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'sale_order_model.dart';

// **************************************************************************
// TypeAdapterGenerator
// **************************************************************************

class SaleOrderModelAdapter extends TypeAdapter<SaleOrderModel> {
  @override
  final int typeId = 3;

  @override
  SaleOrderModel read(BinaryReader reader) {
    final numOfFields = reader.readByte();
    final fields = <int, dynamic>{
      for (int i = 0; i < numOfFields; i++) reader.readByte(): reader.read(),
    };
    final rawItems = fields[3] as List<dynamic>?;
    return SaleOrderModel(
      id: (fields[0] as String?) ?? '',
      invoiceNumber: (fields[1] as String?) ?? '',
      createdAt: (fields[2] as DateTime?) ?? DateTime.fromMillisecondsSinceEpoch(0),
      items: rawItems != null ? rawItems.cast<OrderItemModel>() : const [],
      subtotal: (fields[4] as num?)?.toDouble() ?? 0.0,
      discountAmount: (fields[5] as num?)?.toDouble() ?? 0.0,
      taxRatePercent: (fields[6] as num?)?.toDouble() ?? 0.0,
      taxAmount: (fields[7] as num?)?.toDouble() ?? 0.0,
      grandTotal: (fields[8] as num?)?.toDouble() ?? 0.0,
      paymentMethodName: (fields[9] as String?) ?? 'cash',
      amountTendered: (fields[10] as num?)?.toDouble() ?? 0.0,
      changeDue: (fields[11] as num?)?.toDouble() ?? 0.0,
      currencySymbol: (fields[12] as String?) ?? '₹',
      cashierName: (fields[13] as String?) ?? '',
    );
  }

  @override
  void write(BinaryWriter writer, SaleOrderModel obj) {
    writer
      ..writeByte(14)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.invoiceNumber)
      ..writeByte(2)
      ..write(obj.createdAt)
      ..writeByte(3)
      ..write(obj.items)
      ..writeByte(4)
      ..write(obj.subtotal)
      ..writeByte(5)
      ..write(obj.discountAmount)
      ..writeByte(6)
      ..write(obj.taxRatePercent)
      ..writeByte(7)
      ..write(obj.taxAmount)
      ..writeByte(8)
      ..write(obj.grandTotal)
      ..writeByte(9)
      ..write(obj.paymentMethodName)
      ..writeByte(10)
      ..write(obj.amountTendered)
      ..writeByte(11)
      ..write(obj.changeDue)
      ..writeByte(12)
      ..write(obj.currencySymbol)
      ..writeByte(13)
      ..write(obj.cashierName);
  }

  @override
  int get hashCode => typeId.hashCode;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SaleOrderModelAdapter &&
          runtimeType == other.runtimeType &&
          typeId == other.typeId;
}
