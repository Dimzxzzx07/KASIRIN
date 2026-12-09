import 'package:material_ui/material_ui.dart';

import '../core/constants.dart';
import '../core/utils.dart';

/// Shared widgets used across all KASIRIN screens.
class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;
  final VoidCallback? onTap;
  const StatCard({super.key, required this.label, required this.value, required this.icon, this.color, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, size: 18, color: c),
              const SizedBox(width: 6),
              Expanded(child: Text(label, style: TextStyle(fontSize: 11.5, color: Theme.of(context).hintColor), overflow: TextOverflow.ellipsis)),
            ]),
            const SizedBox(height: 8),
            FittedBox(child: Text(value, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: c))),
          ]),
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
      child: Row(children: [
        Container(width: 4, height: 16, decoration: BoxDecoration(color: appThemeYellow(), borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 8),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800))),
        if (trailing != null) trailing!,
      ]),
    );
  }
}

Color appThemeYellow() => const Color(0xFFF9A825);

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const EmptyState({super.key, required this.icon, required this.title, this.subtitle = ''});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 54, color: Theme.of(context).hintColor),
          const SizedBox(height: 10),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          if (subtitle.isNotEmpty)
            Text(subtitle, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).hintColor, fontSize: 12.5)),
        ]),
      ),
    );
  }
}

/// Sponsor footer — required on splash, lock, sidebar/menu, about, receipts
/// and every PDF report.
class SponsorFooter extends StatelessWidget {
  final bool compact;
  const SponsorFooter({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: compact ? 8 : 14, horizontal: 12),
      margin: const EdgeInsets.only(top: 8),
      width: double.infinity,
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF2A1F1B) : const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(Icons.workspace_premium_outlined, size: compact ? 13 : 16, color: const Color(0xFF5D4037)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            App.sponsorLine,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: compact ? 10 : 11.5,
              fontStyle: FontStyle.italic,
              color: const Color(0xFF5D4037),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ]),
    );
  }
}

class BadgePill extends StatelessWidget {
  final String text;
  final Color color;
  const BadgePill(this.text, {super.key, this.color = const Color(0xFFF9A825)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: .15), borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

Future<void> confirmDialog(BuildContext context, {
  required String title,
  required String message,
  required VoidCallback onYes,
  String yesText = 'Ya',
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(yesText)),
      ],
    ),
  );
  if (ok == true) onYes();
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
}

class MoneyText extends StatelessWidget {
  final num value;
  final bool bold;
  final Color? color;
  final double size;
  const MoneyText(this.value, {super.key, this.bold = true, this.color, this.size = 14});

  @override
  Widget build(BuildContext context) {
    return Text(rp(value),
        style: TextStyle(fontWeight: bold ? FontWeight.w800 : FontWeight.w500, color: color, fontSize: size));
  }
}
