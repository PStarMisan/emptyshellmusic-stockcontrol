import 'package:flutter/material.dart';

import '../../core/app_scope.dart';
import '../../core/config.dart';
import '../../core/theme.dart';
import '../../data/models.dart';
import '../../widgets/ui.dart';
import '../admin/admin_page.dart';
import '../catalog/catalog_page.dart';
import '../dashboard/dashboard_page.dart';
import '../history/my_history_page.dart';
import '../inventory/inventory_list_page.dart';
import '../operations/operations_page.dart';
import '../profile/profile_page.dart';
import '../purchases/purchases_page.dart';
import '../requests/requests_page.dart';
import '../scanner/scanner_page.dart';

class Destination {
  final String label;
  final IconData icon, selectedIcon;
  final Widget Function() page;
  const Destination(this.label, this.icon, this.selectedIcon, this.page);
}

List<Destination> destinationsFor(UserRole role) {
  final dashboard = Destination('Дашборд', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, () => const DashboardPage());
  final catalog = Destination('Каталог', Icons.inventory_2_outlined, Icons.inventory_2_rounded, () => const CatalogPage());
  final operations = Destination('Операции', Icons.swap_vert_circle_outlined, Icons.swap_vert_circle_rounded, () => const OperationsPage());
  final scanner = Destination('Сканер', Icons.qr_code_scanner_outlined, Icons.qr_code_scanner_rounded, () => const ScannerPage());
  final purchases = Destination('Закупки', Icons.local_shipping_outlined, Icons.local_shipping_rounded, () => const PurchasesPage());
  final deliveries = Destination('Поставки', Icons.local_shipping_outlined, Icons.local_shipping_rounded, () => const PurchasesPage());
  final requests = Destination('Заявки', Icons.assignment_outlined, Icons.assignment_rounded, () => const RequestsPage());
  final myRequests = Destination('Мои заявки', Icons.assignment_outlined, Icons.assignment_rounded, () => const RequestsPage(mine: true));
  final inventory = Destination('Инвентаризация', Icons.fact_check_outlined, Icons.fact_check_rounded, () => const InventoryListPage());
  final admin = Destination('Управление', Icons.admin_panel_settings_outlined, Icons.admin_panel_settings_rounded, () => const AdminPage());
  final history = Destination('Моя история', Icons.history_outlined, Icons.history_rounded, () => const MyHistoryPage());
  final profile = Destination('Профиль', Icons.person_outline_rounded, Icons.person_rounded, () => const ProfilePage());
  return switch (role) {
    UserRole.manager => [dashboard, catalog, operations, purchases, requests, inventory, admin, profile],
    UserRole.storekeeper => [operations, scanner, catalog, requests, inventory, deliveries, profile],
    UserRole.buyer => [purchases, dashboard, catalog, requests, profile],
    UserRole.employee => [myRequests, history, catalog, profile],
  };
}

/// Адаптивная оболочка: нижняя навигация на телефоне, боковое меню на планшете/десктопе/web
class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final items = destinationsFor(app.role);
    if (_index >= items.length) _index = 0;
    return LayoutBuilder(builder: (context, c) {
      final wide = c.maxWidth >= AppBreakpoints.tablet;
      final extended = c.maxWidth >= AppBreakpoints.desktop;
      final content = Column(children: [
        const OfflineBanner(),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOut,
            child: KeyedSubtree(key: ValueKey(_index), child: items[_index].page()),
          ),
        ),
      ]);
      if (wide) {
        return Scaffold(
          body: Row(children: [
            _SideMenu(items: items, index: _index, extended: extended, onSelect: (i) => setState(() => _index = i)),
            const VerticalDivider(width: 1),
            Expanded(child: content),
          ]),
        );
      }
      // Телефон: не более 5 вкладок, остальные — в «Ещё»
      const maxTabs = 5;
      final overflow = items.length > maxTabs;
      final visible = overflow ? items.sublist(0, maxTabs - 1) : items;
      final selected = _index < visible.length ? _index : visible.length;
      return Scaffold(
        body: content,
        bottomNavigationBar: NavigationBar(
          selectedIndex: selected.clamp(0, overflow ? maxTabs - 1 : visible.length - 1),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          height: 68,
          onDestinationSelected: (i) {
            if (overflow && i == maxTabs - 1) {
              _openMore(items.sublist(maxTabs - 1), maxTabs - 1);
            } else {
              setState(() => _index = i);
            }
          },
          destinations: [
            for (final d in visible)
              NavigationDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: d.label),
            if (overflow)
              const NavigationDestination(icon: Icon(Icons.menu_rounded), selectedIcon: Icon(Icons.menu_open_rounded), label: 'Ещё'),
          ],
        ),
      );
    });
  }

  void _openMore(List<Destination> rest, int offset) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < rest.length; i++)
            ListTile(
              leading: Icon(rest[i].icon),
              title: Text(rest[i].label),
              selected: _index == offset + i,
              onTap: () {
                Navigator.pop(c);
                setState(() => _index = offset + i);
              },
            ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }
}

class _SideMenu extends StatelessWidget {
  const _SideMenu({required this.items, required this.index, required this.extended, required this.onSelect});
  final List<Destination> items;
  final int index;
  final bool extended;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    final t = Theme.of(context).textTheme;
    return NavigationRail(
      extended: extended,
      minExtendedWidth: 236,
      selectedIndex: index,
      onDestinationSelected: onSelect,
      labelType: extended ? NavigationRailLabelType.none : NavigationRailLabelType.all,
      leading: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: extended
            ? SizedBox(
                width: 200,
                child: Row(children: [
                  const _Logo(),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(AppConfig.appName, style: t.titleSmall?.copyWith(fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                      Text('${app.role.title} · ${AppConfig.appSubtitle}', style: t.labelSmall, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                ]),
              )
            : const _Logo(),
      ),
      trailing: Expanded(
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.lg),
            child: Tooltip(
              message: app.profile?.fullName ?? '',
              child: UserAvatar(app.profile, radius: 18),
            ),
          ),
        ),
      ),
      destinations: [
        for (final d in items)
          NavigationRailDestination(icon: Icon(d.icon), selectedIcon: Icon(d.selectedIcon), label: Text(d.label)),
      ],
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(gradient: AppColors.brandGradient, borderRadius: BorderRadius.circular(12)),
        child: const Icon(Icons.graphic_eq_rounded, color: Colors.white),
      );
}
