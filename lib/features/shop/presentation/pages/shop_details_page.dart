import 'package:billing_app/core/widgets/input_label.dart';
import 'package:billing_app/core/widgets/primary_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import '../../domain/entities/shop.dart';
import '../bloc/shop_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/app_validators.dart';

class ShopDetailsPage extends StatefulWidget {
  const ShopDetailsPage({super.key});

  @override
  State<ShopDetailsPage> createState() => _ShopDetailsPageState();
}

class _ShopDetailsPageState extends State<ShopDetailsPage> {
  static const List<String> _presetCurrencies = ['₹', r'$', 'KSh', '€', '£'];

  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _address1Controller;
  late TextEditingController _address2Controller;
  late TextEditingController _phoneController;
  late TextEditingController _upiController;
  late TextEditingController _footerController;
  late TextEditingController _currencyController;
  late TextEditingController _taxRateController;
  bool _initialized = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _address1Controller = TextEditingController();
    _address2Controller = TextEditingController();
    _phoneController = TextEditingController();
    _upiController = TextEditingController();
    _footerController = TextEditingController();
    _currencyController = TextEditingController(text: '₹');
    _taxRateController = TextEditingController(text: '0');

    // Load shop data
    context.read<ShopBloc>().add(LoadShopEvent());
  }

  void _updateControllers(Shop shop) {
    if (!_initialized) {
      _initialized = true;
      _nameController.text = shop.name;
      _address1Controller.text = shop.addressLine1;
      _address2Controller.text = shop.addressLine2;
      _phoneController.text = shop.phoneNumber;
      _upiController.text = shop.upiId;
      _footerController.text = shop.footerText;
      _currencyController.text =
          shop.currencySymbol.trim().isEmpty ? '₹' : shop.currencySymbol;
      _taxRateController.text = _formatRate(shop.taxRatePercent);
      setState(() {});
    }
  }

  String _formatRate(double rate) {
    if (rate == rate.truncateToDouble()) {
      return rate.toInt().toString();
    }
    return rate.toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _address1Controller.dispose();
    _address2Controller.dispose();
    _phoneController.dispose();
    _upiController.dispose();
    _footerController.dispose();
    _currencyController.dispose();
    _taxRateController.dispose();
    super.dispose();
  }

  void _saveShop() {
    if (_formKey.currentState!.validate()) {
      final parsedTax = double.tryParse(_taxRateController.text.trim()) ?? 0.0;
      final currency = _currencyController.text.trim().isEmpty
          ? '₹'
          : _currencyController.text.trim();
      final shop = Shop(
        name: _nameController.text.trim(),
        addressLine1: _address1Controller.text.trim(),
        addressLine2: _address2Controller.text.trim(),
        phoneNumber: _phoneController.text.trim(),
        upiId: _upiController.text.trim(),
        footerText: _footerController.text.trim(),
        currencySymbol: currency,
        taxRatePercent: parsedTax,
      );

      context.read<ShopBloc>().add(UpdateShopEvent(shop));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
        appBar: AppBar(
          title: const Text('Shop Details'),
        ),
        body: BlocConsumer<ShopBloc, ShopState>(
          listener: (context, state) {
            if (state is ShopLoaded) {
              _updateControllers(state.shop);
            } else if (state is ShopOperationSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text('Shop details saved!'),
                  backgroundColor: Colors.green));
              context.pop();
            } else if (state is ShopError) {
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                  content: Text(state.message), backgroundColor: Colors.red));
            }
          },
          buildWhen: (previous, current) =>
              current is ShopLoading || current is ShopLoaded,
          builder: (context, state) {
            if (state is ShopLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 120),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('General Information',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: AppTheme.primaryColor.withValues(alpha: 0.8),
                        )),
                    const SizedBox(
                      height: 5,
                    ),
                    Text(
                      'These details will appear on your digital and printed receipts.',
                      style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                    ),
                    const SizedBox(height: 24),
                    const InputLabel(text: 'Shop Name'),
                    _buildTextField(
                      controller: _nameController,
                      hint: 'e.g. QuickMart Superstore',
                      validator: AppValidators.required('Required'),
                    ),
                    const SizedBox(height: 15),
                    const InputLabel(text: 'Address Line 1 (Optional)'),
                    _buildTextField(
                      controller: _address1Controller,
                      hint: 'e.g. 123 Market Street',
                    ),
                    const SizedBox(height: 15),
                    const InputLabel(text: 'Address Line 2 (Optional)'),
                    _buildTextField(
                      controller: _address2Controller,
                      hint: 'e.g. City - Postal Code',
                    ),
                    const SizedBox(height: 15),
                    const InputLabel(text: 'Phone Number (Optional)'),
                    _buildTextField(
                      controller: _phoneController,
                      hint: 'e.g. +254 700 000000',
                      keyboardType: TextInputType.phone,
                    ),
                    const SizedBox(height: 15),
                    const InputLabel(text: 'UPI ID (Optional)'),
                    _buildTextField(
                      controller: _upiController,
                      hint: 'e.g. merchant@bank',
                      textCapitalization: TextCapitalization.none,
                    ),
                    const SizedBox(height: 24),
                    Text('Billing & Tax Defaults',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: AppTheme.primaryColor.withValues(alpha: 0.8),
                        )),
                    const SizedBox(height: 12),
                    const InputLabel(text: 'Currency Symbol'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _presetCurrencies.map((symbol) {
                        final selected =
                            _currencyController.text.trim() == symbol;
                        return ChoiceChip(
                          label: Text(symbol),
                          selected: selected,
                          onSelected: (_) {
                            setState(() {
                              _currencyController.text = symbol;
                            });
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 10),
                    _buildTextField(
                      controller: _currencyController,
                      hint: 'e.g. ₹, KSh, \$',
                      textCapitalization: TextCapitalization.none,
                      onChanged: (_) => setState(() {}),
                      validator: AppValidators.required(
                          'Please enter a currency symbol'),
                    ),
                    const SizedBox(height: 15),
                    const InputLabel(text: 'Default Tax Rate (%)'),
                    _buildTextField(
                      controller: _taxRateController,
                      hint: '0',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      textCapitalization: TextCapitalization.none,
                      suffixText: '%',
                      validator: AppValidators.percentage,
                    ),
                    const SizedBox(height: 15),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const InputLabel(text: 'Receipt Footer Text'),
                        Text('Max 120 chars',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey[400])),
                      ],
                    ),
                    _buildTextField(
                      controller: _footerController,
                      hint: 'Thank you! Visit again.',
                      maxLines: 2,
                      maxLength: 120,
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        bottomNavigationBar: PrimaryButton(
          onPressed: _saveShop,
          icon: Icons.save,
          label: 'Save Details',
        ));
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    TextInputType? keyboardType,
    int maxLines = 1,
    int? maxLength,
    String? suffixText,
    TextCapitalization textCapitalization = TextCapitalization.words,
    ValueChanged<String>? onChanged,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      maxLength: maxLength,
      textCapitalization: textCapitalization,
      onChanged: onChanged,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        suffixText: suffixText,
      ),
    );
  }
}
