import 'package:flutter/material.dart';

import '../brand.dart';
import '../core/app_state.dart';
import '../core/format.dart';
import '../models/models.dart';
import '../widgets/ui.dart';
import 'delivery_screen.dart';
import 'drafts_screen.dart';
import 'invoices_screen.dart';
import 'manual_work_screen.dart';
import 'order_screen.dart';
import 'report_screen.dart';
import 'settings/settings_screen.dart';

/// قاب اصلی برنامه با منوی کناری
class ShellScreen extends StatefulWidget {
  const ShellScreen({super.key, required this.state});
  final AppState state;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  int _index = 0;

  /// باز کردن یک فاکتور (موقت یا دائم) در صفحهٔ ثبت سفارش
  Future<void> openInvoice(Invoice? invoice) async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => OrderScreen(state: widget.state, invoice: invoice),
    ));
    widget.state.dataChanged();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final pages = <_Page>[
      _Page('خانه', Icons.home_outlined, () => _Dashboard(state: state, onNew: () => openInvoice(null))),
      _Page('فاکتورها', Icons.receipt_long_outlined, () => InvoicesScreen(state: state, onOpen: openInvoice)),
      _Page('موقت‌ها', Icons.edit_note, () => DraftsScreen(state: state, onOpen: openInvoice)),
      _Page('قفسه و تحویل', Icons.grid_view, () => DeliveryScreen(state: state)),
      _Page('خرده‌کاری', Icons.handyman_outlined, () => ManualWorkScreen(state: state)),
      _Page('گزارش پرداخت', Icons.bar_chart, () => ReportScreen(state: state)),
      if (state.isAdmin) _Page('تنظیمات', Icons.settings_outlined, () => SettingsScreen(state: state)),
    ];
    if (_index >= pages.length) _index = 0;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Brand.primary,
        foregroundColor: Colors.white,
        title: Text('${Brand.appTitle} — ${state.settings.branchName}'),
        actions: [
          IconButton(
            tooltip: state.settings.darkTheme ? 'تم روشن' : 'تم تاریک',
            icon: Icon(state.settings.darkTheme ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () {
              final s = BranchSettings.fromJson(state.settings.toJson())..darkTheme = !state.settings.darkTheme;
              state.saveSettings(s);
            },
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(child: Text(state.userName)),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Center(child: StatusChip('آفلاین', color: Colors.white)),
          ),
          IconButton(
            tooltip: 'خروج از حساب کاربری',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              if (await confirm(context, 'خروج', 'از حساب کاربری خارج می‌شوید؟')) state.signOut();
            },
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => openInvoice(null),
        icon: const Icon(Icons.add),
        label: const Text('فاکتور جدید'),
      ),
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: _index,
            labelType: NavigationRailLabelType.all,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              for (final p in pages) NavigationRailDestination(icon: Icon(p.icon), label: Text(p.title)),
            ],
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: ListenableBuilder(
              listenable: state,
              builder: (_, __) => KeyedSubtree(
                key: ValueKey('${pages[_index].title}-${state.revision}'),
                child: pages[_index].build(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Page {
  _Page(this.title, this.icon, this.build);
  final String title;
  final IconData icon;
  final Widget Function() build;
}

class _Dashboard extends StatelessWidget {
  const _Dashboard({required this.state, required this.onNew});
  final AppState state;
  final VoidCallback onNew;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, int>>(
      future: state.db.dashboardStats(),
      builder: (context, snap) {
        final s = snap.data ?? const {};
        Widget tile(String title, String value, IconData icon) => SizedBox(
              width: 230,
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Row(children: [
                    Icon(icon, size: 34, color: Brand.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(title, style: const TextStyle(color: Colors.grey)),
                        Text(value, style: Theme.of(context).textTheme.titleLarge),
                      ]),
                    ),
                  ]),
                ),
              ),
            );
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('${state.settings.complexName} — شعبه ${state.settings.branchName}',
                style: Theme.of(context).textTheme.headlineSmall),
            Text('امروز: ${jalaliDate(DateTime.now())}', style: const TextStyle(color: Colors.grey)),
            const SizedBox(height: 20),
            Wrap(spacing: 12, runSpacing: 12, children: [
              tile('فاکتورهای امروز', faDigits(s['todayInvoices'] ?? 0), Icons.receipt_long),
              tile('دریافتی امروز', money(s['todayIncome'] ?? 0), Icons.payments_outlined),
              tile('لباس داخل قفسه', faDigits(s['onShelf'] ?? 0), Icons.grid_view),
              tile('فاکتور موقت', faDigits(s['drafts'] ?? 0), Icons.edit_note),
            ]),
            const SizedBox(height: 24),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: onNew,
                icon: const Icon(Icons.add),
                label: const Text('ثبت فاکتور جدید'),
              ),
            ),
          ],
        );
      },
    );
  }
}
