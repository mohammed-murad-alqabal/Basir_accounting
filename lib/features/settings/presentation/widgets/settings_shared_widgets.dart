import 'package:basir_accounting_system/core/theme/tokens/index.dart';
import 'package:basir_accounting_system/shared/widgets/index.dart';
import 'package:flutter/material.dart';

/// يعرض عنوان قسم الإعدادات داخل صف مع أيقونة اختيارية، ويضبط لون العنوان والأيقونة وفق سمة التطبيق.
class SettingsSectionHeader extends StatelessWidget {
  /// إنشاء عنوان قسم الإعدادات
  const SettingsSectionHeader({required this.title, super.key, this.icon});

  /// عنوان القسم
  final String title;

  /// أيقونة اختيارية بجانب العنوان
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: Spacing.sm),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: Spacing.xs),
          ],
          Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }
}

/// يعرض عناصر المجموعة داخل بطاقة زجاجية بترتيب عمودي، ويضع فاصلًا بين كل عنصرين متجاورين.
class SettingsGroupCard extends StatelessWidget {
  /// إنشاء بطاقة مجموعة الإعدادات
  const SettingsGroupCard({required this.children, super.key});

  /// قائمة العناصر (Tiles) داخل المجموعة
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => GlassCard(
    child: Column(
      children: [
        for (var i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1) const Divider(height: 1),
        ],
      ],
    ),
  );
}
