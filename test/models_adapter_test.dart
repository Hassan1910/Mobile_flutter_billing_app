import 'dart:io';

import 'package:billing_app/core/utils/pin_hasher.dart';
import 'package:billing_app/features/orders/data/models/order_item_model.dart';
import 'package:billing_app/features/orders/data/models/sale_order_model.dart';
import 'package:billing_app/features/orders/domain/entities/order_item.dart';
import 'package:billing_app/features/orders/domain/entities/sale_order.dart';
import 'package:billing_app/features/product/data/models/product_model.dart';
import 'package:billing_app/features/shop/data/models/shop_model.dart';
import 'package:billing_app/features/staff/data/models/staff_user_model.dart';
import 'package:billing_app/features/staff/domain/entities/staff_user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

class _LegacySaleOrder {
  final String id;
  final String invoiceNumber;
  final DateTime createdAt;
  final List<OrderItemModel> items;
  final double subtotal;
  final double discountAmount;
  final double taxRatePercent;
  final double taxAmount;
  final double grandTotal;
  final String paymentMethodName;
  final double amountTendered;
  final double changeDue;
  final String currencySymbol;

  const _LegacySaleOrder({
    required this.id,
    required this.invoiceNumber,
    required this.createdAt,
    required this.items,
    required this.subtotal,
    required this.discountAmount,
    required this.taxRatePercent,
    required this.taxAmount,
    required this.grandTotal,
    required this.paymentMethodName,
    required this.amountTendered,
    required this.changeDue,
    required this.currencySymbol,
  });
}

class _LegacySaleOrderWriterAdapter extends TypeAdapter<_LegacySaleOrder> {
  @override
  final int typeId = 3;

  @override
  _LegacySaleOrder read(BinaryReader reader) =>
      throw UnimplementedError('Write-only legacy adapter');

  @override
  void write(BinaryWriter writer, _LegacySaleOrder obj) {
    writer
      ..writeByte(13)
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
      ..write(obj.currencySymbol);
  }
}

class _LegacyProduct {
  final String id;
  final String name;
  final String barcode;
  final double price;
  final int stock;

  const _LegacyProduct({
    required this.id,
    required this.name,
    required this.barcode,
    required this.price,
    required this.stock,
  });
}

class _LegacyProductWriterAdapter extends TypeAdapter<_LegacyProduct> {
  @override
  final int typeId = 0;

  @override
  _LegacyProduct read(BinaryReader reader) =>
      throw UnimplementedError('Write-only legacy adapter');

  @override
  void write(BinaryWriter writer, _LegacyProduct obj) {
    writer
      ..writeByte(5)
      ..writeByte(0)
      ..write(obj.id)
      ..writeByte(1)
      ..write(obj.name)
      ..writeByte(2)
      ..write(obj.barcode)
      ..writeByte(3)
      ..write(obj.price)
      ..writeByte(4)
      ..write(obj.stock);
  }
}

class _LegacyShop {
  final String name;
  final String addressLine1;
  final String addressLine2;
  final String phoneNumber;
  final String upiId;
  final String footerText;

  const _LegacyShop({
    required this.name,
    required this.addressLine1,
    required this.addressLine2,
    required this.phoneNumber,
    required this.upiId,
    required this.footerText,
  });
}

class _LegacyShopWriterAdapter extends TypeAdapter<_LegacyShop> {
  @override
  final int typeId = 1;

  @override
  _LegacyShop read(BinaryReader reader) =>
      throw UnimplementedError('Write-only legacy adapter');

  @override
  void write(BinaryWriter writer, _LegacyShop obj) {
    writer
      ..writeByte(6)
      ..writeByte(0)
      ..write(obj.name)
      ..writeByte(1)
      ..write(obj.addressLine1)
      ..writeByte(2)
      ..write(obj.addressLine2)
      ..writeByte(3)
      ..write(obj.phoneNumber)
      ..writeByte(4)
      ..write(obj.upiId)
      ..writeByte(5)
      ..write(obj.footerText);
  }
}

void main() {
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('billing_hive_test_');
    Hive.init(tempDir.path);
  });

  tearDown(() async {
    await Hive.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('ProductModelAdapter round-trips all 7 fields', () async {
    Hive.registerAdapter(ProductModelAdapter(), override: true);
    final box = await Hive.openBox<ProductModel>('products_rt');

    const original = ProductModel(
      id: 'p1',
      name: 'Coffee Beans',
      barcode: '1234567890',
      price: 450.5,
      stock: 18,
      category: 'Beverages',
      lowStockThreshold: 4,
    );
    await box.put(original.id, original);
    await box.close();

    final reopened = await Hive.openBox<ProductModel>('products_rt');
    final restored = reopened.get('p1');
    expect(restored, isNotNull);
    expect(restored!.toEntity(), equals(original.toEntity()));
  });

  test('ProductModelAdapter reads legacy 5-field payload with defaults',
      () async {
    Hive.registerAdapter(_LegacyProductWriterAdapter(), override: true);
    final legacyBox = await Hive.openBox<_LegacyProduct>('products_old');
    await legacyBox.put(
      'legacy',
      const _LegacyProduct(
        id: 'old-1',
        name: 'Sugar 1kg',
        barcode: '111222',
        price: 95.0,
        stock: 12,
      ),
    );
    await legacyBox.close();

    Hive.registerAdapter(ProductModelAdapter(), override: true);
    final box = await Hive.openBox<ProductModel>('products_old');
    final migrated = box.get('legacy');

    expect(migrated, isNotNull);
    expect(migrated!.id, 'old-1');
    expect(migrated.name, 'Sugar 1kg');
    expect(migrated.barcode, '111222');
    expect(migrated.price, 95.0);
    expect(migrated.stock, 12);
    expect(migrated.category, 'General');
    expect(migrated.lowStockThreshold, 5);
  });

  test('ShopModelAdapter round-trips all 8 fields', () async {
    Hive.registerAdapter(ShopModelAdapter(), override: true);
    final box = await Hive.openBox<ShopModel>('shop_rt');

    const original = ShopModel(
      name: 'Corner Mart',
      addressLine1: '10 Moi Ave',
      addressLine2: 'Nairobi',
      phoneNumber: '+254700000000',
      upiId: 'corner@bank',
      footerText: 'Thanks!',
      currencySymbol: 'KSh',
      taxRatePercent: 16.0,
    );
    await box.put('shop_details', original);
    await box.close();

    final reopened = await Hive.openBox<ShopModel>('shop_rt');
    final restored = reopened.get('shop_details');
    expect(restored, isNotNull);
    expect(restored!.toEntity(), equals(original.toEntity()));
  });

  test('ShopModelAdapter reads legacy 6-field payload with defaults', () async {
    Hive.registerAdapter(_LegacyShopWriterAdapter(), override: true);
    final legacyBox = await Hive.openBox<_LegacyShop>('shop_old');
    await legacyBox.put(
      'shop_details',
      const _LegacyShop(
        name: 'Legacy Shop',
        addressLine1: 'Line 1',
        addressLine2: 'Line 2',
        phoneNumber: '555-0100',
        upiId: 'legacy@upi',
        footerText: 'See you!',
      ),
    );
    await legacyBox.close();

    Hive.registerAdapter(ShopModelAdapter(), override: true);
    final box = await Hive.openBox<ShopModel>('shop_old');
    final migrated = box.get('shop_details');

    expect(migrated, isNotNull);
    expect(migrated!.name, 'Legacy Shop');
    expect(migrated.currencySymbol, '₹');
    expect(migrated.taxRatePercent, 0.0);
  });

  test('SaleOrderModelAdapter and OrderItemModelAdapter round-trip with cashierName',
      () async {
    Hive.registerAdapter(OrderItemModelAdapter(), override: true);
    Hive.registerAdapter(SaleOrderModelAdapter(), override: true);

    final box = await Hive.openBox<SaleOrderModel>('orders_rt');
    final order = SaleOrder(
      id: 'ord-1',
      invoiceNumber: 'INV-0001',
      createdAt: DateTime(2026, 12, 24, 10, 30),
      items: const [
        OrderItem(
          productId: 'p1',
          productName: 'Milk 500ml',
          barcode: '999001',
          unitPrice: 60.0,
          quantity: 2,
        ),
        OrderItem(
          productId: 'p2',
          productName: 'Bread',
          barcode: '999002',
          unitPrice: 55.0,
          quantity: 1,
        ),
      ],
      subtotal: 175.0,
      discountAmount: 15.0,
      taxRatePercent: 16.0,
      taxAmount: 25.6,
      grandTotal: 185.6,
      paymentMethod: PaymentMethod.upi,
      amountTendered: 185.6,
      changeDue: 0.0,
      currencySymbol: 'KSh',
      cashierName: 'Amina',
    );

    await box.put(order.id, SaleOrderModel.fromEntity(order));
    await box.close();

    final reopened = await Hive.openBox<SaleOrderModel>('orders_rt');
    final restored = reopened.get('ord-1')?.toEntity();
    expect(restored, equals(order));
  });

  test('SaleOrderModelAdapter reads legacy 13-field payload defaulting cashierName',
      () async {
    Hive.registerAdapter(OrderItemModelAdapter(), override: true);
    Hive.registerAdapter(_LegacySaleOrderWriterAdapter(), override: true);
    final legacyBox = await Hive.openBox<_LegacySaleOrder>('orders_old');
    await legacyBox.put(
      'old-ord',
      _LegacySaleOrder(
        id: 'old-ord',
        invoiceNumber: 'INV-0099',
        createdAt: DateTime(2026, 12, 20, 9, 0),
        items: const [
          OrderItemModel(
            productId: 'p1',
            productName: 'Sugar',
            barcode: '111',
            unitPrice: 120.0,
            quantity: 1,
          ),
        ],
        subtotal: 120.0,
        discountAmount: 0.0,
        taxRatePercent: 0.0,
        taxAmount: 0.0,
        grandTotal: 120.0,
        paymentMethodName: 'cash',
        amountTendered: 120.0,
        changeDue: 0.0,
        currencySymbol: 'KSh',
      ),
    );
    await legacyBox.close();

    Hive.registerAdapter(SaleOrderModelAdapter(), override: true);
    final reopened = await Hive.openBox<SaleOrderModel>('orders_old');
    final restored = reopened.get('old-ord')?.toEntity();

    expect(restored, isNotNull);
    expect(restored!.invoiceNumber, 'INV-0099');
    expect(restored.cashierName, '');
  });

  test('StaffUserModelAdapter round-trips all 6 fields', () async {
    Hive.registerAdapter(StaffUserModelAdapter(), override: true);
    final box = await Hive.openBox<StaffUserModel>('staff_rt');

    final user = StaffUser(
      id: 'staff-1',
      name: 'Amina',
      role: StaffRole.cashier,
      pinHash: PinHasher.hash('5678'),
      isActive: true,
      createdAt: DateTime(2026, 12, 24, 8, 15),
    );

    await box.put(user.id, StaffUserModel.fromEntity(user));
    await box.close();

    final reopened = await Hive.openBox<StaffUserModel>('staff_rt');
    final restored = reopened.get('staff-1')?.toEntity();
    expect(restored, equals(user));
  });
}
