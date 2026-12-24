import 'package:app_settings/app_settings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/theme_cubit.dart';
import '../../../shop/presentation/bloc/shop_bloc.dart';
import '../../../staff/domain/entities/staff_user.dart';
import '../../../staff/presentation/bloc/staff_bloc.dart';
import '../../../staff/presentation/widgets/admin_pin_dialog.dart';
import '../../../staff/presentation/widgets/staff_switcher_sheet.dart';
import '../bloc/printer_bloc.dart';
import '../bloc/printer_event.dart';
import '../bloc/printer_state.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  @override
  void initState() {
    super.initState();
    context.read<PrinterBloc>().add(InitPrinterEvent());
  }

  Future<void> _openAdminRoute({
    required String route,
    required String reason,
  }) async {
    final authorized = await requestAdminAuthorization(context, reason: reason);
    if (!authorized || !mounted) return;
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final surface = AppTheme.surface(context);
    final border = AppTheme.border(context);
    final staffState = maybeWatchStaffState(context);
    final activeStaff = staffState?.activeUser;
    ThemeCubit? themeCubit;
    ThemeMode currentThemeMode = ThemeMode.light;
    try {
      themeCubit = BlocProvider.of<ThemeCubit>(context, listen: true);
      currentThemeMode = themeCubit.state;
    } on ProviderNotFoundException {
      themeCubit = null;
    } on FlutterError {
      themeCubit = null;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.chevron_left,
              size: 28, color: Theme.of(context).primaryColor),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Profile Section
            Container(
              width: double.infinity,
              color: surface,
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 24),
              child: BlocBuilder<ShopBloc, ShopState>(
                builder: (context, state) {
                  String shopName = 'My Retail Shop';
                  String initials = 'MR';
                  if (state is ShopLoaded && state.shop.name.isNotEmpty) {
                    shopName = state.shop.name;
                    final parts = shopName.trim().split(RegExp(r'\s+'));
                    initials = parts
                        .take(2)
                        .map((p) => p.isNotEmpty ? p[0].toUpperCase() : '')
                        .join('');
                    if (initials.isEmpty) initials = 'S';
                  }

                  return Column(
                    children: [
                      Container(
                        width: 84,
                        height: 84,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color:
                                  AppTheme.primaryColor.withValues(alpha: 0.2),
                              blurRadius: 15,
                              spreadRadius: 5,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        shopName.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (activeStaff != null) ...[
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(
                            color: AppTheme.subtleSurface(context),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: border),
                          ),
                          child: Wrap(
                            spacing: 10,
                            runSpacing: 6,
                            alignment: WrapAlignment.center,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    activeStaff.role.isAdmin
                                        ? Icons.admin_panel_settings
                                        : Icons.person,
                                    size: 16,
                                    color: activeStaff.role.isAdmin
                                        ? AppTheme.primaryColor
                                        : Colors.teal,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    '${activeStaff.name} • ${activeStaff.role.label}',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              TextButton.icon(
                                onPressed: () =>
                                    showStaffSwitcherSheet(context),
                                icon: const Icon(Icons.switch_account, size: 16),
                                label: const Text('Switch User'),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                              TextButton.icon(
                                onPressed: () => maybeReadStaffBloc(context)
                                    ?.add(const LockTerminalEvent()),
                                icon: const Icon(Icons.lock_outline, size: 16),
                                label: const Text('Lock'),
                                style: TextButton.styleFrom(
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),

            const SizedBox(height: 20),

            // Appearance Section
            if (themeCubit != null) ...[
              _buildSectionHeader('Appearance'),
              _buildListGroup(
                context,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Theme Mode',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              avatar: const Icon(Icons.light_mode, size: 16),
                              label: const Text('Light'),
                              selected: currentThemeMode == ThemeMode.light,
                              onSelected: (_) =>
                                  themeCubit!.setThemeMode(ThemeMode.light),
                            ),
                            ChoiceChip(
                              avatar: const Icon(Icons.dark_mode, size: 16),
                              label: const Text('Dark'),
                              selected: currentThemeMode == ThemeMode.dark,
                              onSelected: (_) =>
                                  themeCubit!.setThemeMode(ThemeMode.dark),
                            ),
                            ChoiceChip(
                              avatar: const Icon(Icons.brightness_auto,
                                  size: 16),
                              label: const Text('System'),
                              selected: currentThemeMode == ThemeMode.system,
                              onSelected: (_) =>
                                  themeCubit!.setThemeMode(ThemeMode.system),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
            ],

            // Management Section
            _buildSectionHeader('Management'),
            _buildListGroup(
              context,
              children: [
                _buildListItem(
                  context,
                  icon: Icons.analytics_outlined,
                  title: 'Sales & Analytics',
                  subtitle: 'View invoices, revenue, exports & receipts',
                  onTap: () => context.push('/orders'),
                ),
                _buildDivider(context),
                _buildListItem(
                  context,
                  icon: Icons.qr_code_scanner,
                  title: 'Products',
                  subtitle: 'Manage stock, barcodes & CSV import/export',
                  onTap: () => context.push('/products'),
                ),
                _buildDivider(context),
                _buildListItem(
                  context,
                  icon: Icons.manage_accounts_outlined,
                  title: 'Staff & Roles',
                  subtitle: 'Manage Admin/Cashier accounts & PINs',
                  onTap: () => _openAdminRoute(
                    route: '/staff',
                    reason: 'Manage staff accounts & PINs',
                  ),
                ),
                _buildDivider(context),
                _buildListItem(
                  context,
                  icon: Icons.storefront,
                  title: 'Shop Details',
                  subtitle: 'Edit business info, currency & tax',
                  onTap: () => _openAdminRoute(
                    route: '/shop',
                    reason: 'Edit shop, currency & tax settings',
                  ),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Hardware Section
            _buildSectionHeader('Hardware'),
            BlocConsumer<PrinterBloc, PrinterState>(
              listener: (context, state) {
                if (state.errorMessage != null) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                      content: Text(state.errorMessage!),
                      backgroundColor: Colors.red));
                } else if (state.status == PrinterStatus.connected) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Connected to printer'),
                      backgroundColor: Colors.green));
                } else if (state.status == PrinterStatus.disconnected) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('Printer disconnected'),
                      backgroundColor: Colors.orange));
                }
              },
              builder: (context, state) {
                final hasPrinter = state.connectedMac != null;
                return _buildListGroup(
                  context,
                  children: [
                    _buildListItem(
                      context,
                      icon: Icons.print,
                      title: 'Print Device',
                      subtitleWidget: Row(
                        children: [
                          Flexible(
                            child: Text(
                              hasPrinter
                                  ? (state.connectedName ?? 'Printer connected')
                                  : 'No printer selected',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey[500]),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (hasPrinter) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                  color: Colors.teal.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color:
                                          Colors.teal.withValues(alpha: 0.35))),
                              child: const Text(
                                'SAVED',
                                style: TextStyle(
                                    fontSize: 9,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.teal),
                              ),
                            ),
                          ]
                        ],
                      ),
                      trailingWidget: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (state.status == PrinterStatus.scanning ||
                              state.status == PrinterStatus.connecting)
                            const SizedBox(
                                width: 24,
                                height: 24,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                          else
                            IconButton(
                              icon: const Icon(Icons.bluetooth_searching),
                              tooltip: 'Select printer',
                              onPressed: () => _showPrinterPicker(context),
                              color: AppTheme.primaryColor,
                            ),
                          IconButton(
                            icon: const Icon(Icons.settings),
                            tooltip: 'Open Bluetooth settings',
                            onPressed: () {
                              AppSettings.openAppSettings(
                                  type: AppSettingsType.bluetooth);
                            },
                            color: Colors.grey,
                          ),
                        ],
                      ),
                      onTap: () => _showPrinterPicker(context),
                    ),
                    _buildDivider(context),
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 10),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => _showPrinterPicker(context),
                            icon: const Icon(Icons.list_alt, size: 18),
                            label: const Text('Select Printer'),
                          ),
                          if (hasPrinter) ...[
                            OutlinedButton.icon(
                              onPressed: () {
                                final shopState =
                                    context.read<ShopBloc>().state;
                                final shopName = shopState is ShopLoaded &&
                                        shopState.shop.name.isNotEmpty
                                    ? shopState.shop.name
                                    : 'My Retail Shop';
                                context
                                    .read<PrinterBloc>()
                                    .add(TestPrintEvent(shopName));
                              },
                              icon:
                                  const Icon(Icons.receipt_outlined, size: 18),
                              label: const Text('Test Print'),
                            ),
                            TextButton.icon(
                              onPressed: () => context
                                  .read<PrinterBloc>()
                                  .add(DisconnectPrinterEvent()),
                              icon: const Icon(Icons.link_off,
                                  size: 18, color: Colors.red),
                              label: const Text('Disconnect',
                                  style: TextStyle(color: Colors.red)),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              child: Text(
                "Pair your thermal printer in the phone's Bluetooth settings, then tap Select Printer to choose it explicitly.",
                style: TextStyle(
                    fontSize: 11,
                    fontStyle: FontStyle.italic,
                    color: Colors.grey[500]),
              ),
            ),

            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }

  void _showPrinterPicker(BuildContext context) {
    final printerBloc = context.read<PrinterBloc>();
    printerBloc.add(ScanPrintersEvent());

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.surface(context),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return BlocProvider.value(
          value: printerBloc,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppTheme.border(sheetContext),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Select Bluetooth Printer',
                        style: TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: const Icon(Icons.refresh),
                        onPressed: () => printerBloc.add(ScanPrintersEvent()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  BlocBuilder<PrinterBloc, PrinterState>(
                    builder: (context, state) {
                      if (state.status == PrinterStatus.scanning) {
                        return const Padding(
                          padding: EdgeInsets.symmetric(vertical: 32),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      if (state.devices.isEmpty) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Column(
                            children: [
                              Icon(Icons.bluetooth_disabled,
                                  size: 40, color: Colors.grey[400]),
                              const SizedBox(height: 8),
                              Text(
                                state.errorMessage ??
                                    'No paired Bluetooth devices found.',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () => AppSettings.openAppSettings(
                                    type: AppSettingsType.bluetooth),
                                icon: const Icon(Icons.settings),
                                label: const Text('Open Bluetooth Settings'),
                              ),
                            ],
                          ),
                        );
                      }

                      return ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight:
                              MediaQuery.of(sheetContext).size.height * 0.45,
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: state.devices.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, index) {
                            final device = state.devices[index];
                            final isSelected =
                                state.connectedMac == device.macAdress;
                            return ListTile(
                              leading: Icon(
                                Icons.print_rounded,
                                color: isSelected
                                    ? Colors.teal
                                    : AppTheme.primaryColor,
                              ),
                              title: Text(
                                device.name.isEmpty
                                    ? 'Unknown Device'
                                    : device.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                device.macAdress,
                                style: const TextStyle(fontSize: 12),
                              ),
                              trailing: isSelected
                                  ? const Icon(Icons.check_circle,
                                      color: Colors.teal)
                                  : const Icon(Icons.chevron_right),
                              onTap: () {
                                printerBloc.add(ConnectPrinterEvent(
                                  mac: device.macAdress,
                                  name: device.name.isEmpty
                                      ? device.macAdress
                                      : device.name,
                                ));
                                Navigator.of(sheetContext).pop();
                              },
                            );
                          },
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title.toUpperCase(),
          style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
              letterSpacing: 1.2),
        ),
      ),
    );
  }

  Widget _buildListGroup(BuildContext context, {required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppTheme.border(context)),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildDivider(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      color: AppTheme.border(context),
      indent: 64,
    );
  }

  Widget _buildListItem(
    BuildContext context, {
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? subtitleWidget,
    Widget? trailingWidget,
    IconData? trailingIcon = Icons.chevron_right,
    VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: AppTheme.primaryColor, size: 20),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w600, fontSize: 14)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style:
                            TextStyle(fontSize: 12, color: Colors.grey[500])),
                  ],
                  if (subtitleWidget != null) ...[
                    const SizedBox(height: 4),
                    subtitleWidget,
                  ]
                ],
              ),
            ),
            if (trailingWidget != null)
              trailingWidget
            else if (trailingIcon != null)
              Icon(trailingIcon, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }
}
