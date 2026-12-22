// ابزارهای مشترک رابط کاربری
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../brand.dart';
import '../core/format.dart';
import '../data/database.dart';
import '../models/models.dart';

/// پس‌زمینهٔ برندشدهٔ صفحات ورود/راه‌اندازی اولیه (تصویر برند کودل، با یک‌لایه تیرگی
/// برای خوانا ماندن کارت وسط صفحه)؛ در صفحات معمولی برنامه استفاده نمی‌شود.
class BrandBackground extends StatelessWidget {
  const BrandBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Container(color: Brand.primaryDark),
        Opacity(
          opacity: 0.55,
          child: Image.asset(
            Brand.loginBackgroundAsset,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox(),
          ),
        ),
        Container(color: Brand.primaryDark.withValues(alpha: 0.35)),
        child,
      ],
    );
  }
}

void showMessage(BuildContext context, String text, {bool error = false}) {
  final m = ScaffoldMessenger.maybeOf(context);
  m?.hideCurrentSnackBar();
  m?.showSnackBar(
    SnackBar(
      content: Text(text),
      backgroundColor: error ? Colors.red.shade700 : null,
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// اجرای یک عملیات و نمایش خطای آن به کاربر
Future<T?> guard<T>(
  BuildContext context,
  Future<T> Function() action, {
  String? success,
}) async {
  try {
    final r = await action();
    if (success != null && context.mounted) showMessage(context, success);
    return r;
  } on AppException catch (e) {
    if (context.mounted) showMessage(context, e.message, error: true);
  } catch (e) {
    if (context.mounted) showMessage(context, 'خطا: $e', error: true);
  }
  return null;
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String body, {
  String ok = 'تأیید',
}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: const Text('انصراف'),
        ),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(ok)),
      ],
    ),
  );
  return r ?? false;
}

/// فیلد عددی مبلغ با پذیرش ارقام فارسی
class MoneyField extends StatelessWidget {
  const MoneyField({
    super.key,
    required this.controller,
    required this.label,
    this.onChanged,
    this.enabled = true,
    this.width,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<int>? onChanged;
  final bool enabled;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final field = TextField(
      controller: controller,
      enabled: enabled,
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.right,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9۰-۹٠-٩,٬]')),
      ],
      decoration: InputDecoration(labelText: label, suffixText: 'تومان'),
      onChanged: (v) => onChanged?.call(parseInt(v) ?? 0),
    );
    return width == null ? field : SizedBox(width: width, child: field);
  }
}

/// انتخاب حساب صندوق یا بانک
class AccountPicker extends StatelessWidget {
  const AccountPicker({
    super.key,
    required this.accounts,
    required this.value,
    required this.onChanged,
    this.label,
  });

  final List<MoneyAccount> accounts;
  final MoneyAccount? value;
  final ValueChanged<MoneyAccount?> onChanged;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final current = value == null
        ? null
        : accounts.where((a) => a.id == value!.id).firstOrNull;
    return DropdownButtonFormField<MoneyAccount>(
      value: current,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label ?? 'حساب کارت یا صندوق شعبه',
      ),
      items: [
        for (final a in accounts)
          DropdownMenuItem(
            value: a,
            child: Text(
              '${a.title} (${a.kindLabel})',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: onChanged,
    );
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
  });
  final String title;
  final Widget child;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                ...actions,
              ],
            ),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class StatusChip extends StatelessWidget {
  const StatusChip(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.withAlpha(31),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.bold),
      ),
    );
  }
}

Color garmentStatusColor(String s) {
  switch (s) {
    case GarmentStatus.ready:
      return Colors.green.shade700;
    case GarmentStatus.delivered:
      return Colors.blueGrey;
    case GarmentStatus.returned:
      return Colors.red.shade700;
    default:
      return Colors.orange.shade800;
  }
}

class KeyValue extends StatelessWidget {
  const KeyValue(
    this.label,
    this.value, {
    super.key,
    this.bold = false,
    this.color,
  });
  final String label;
  final String value;
  final bool bold;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontWeight: bold ? FontWeight.bold : FontWeight.normal,
      color: color,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: style),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(this.text, {super.key, this.icon = Icons.inbox_outlined});
  final String text;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Colors.grey),
            const SizedBox(height: 8),
            Text(text, style: const TextStyle(color: Colors.grey)),
          ],
        ),
      ),
    );
  }
}
