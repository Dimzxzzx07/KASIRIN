import 'package:flutter/material.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';

/// Official sponsor footer used across screens, receipts and reports.
class SponsorFooter extends StatelessWidget {
  final bool withLogo;
  final bool compact;
  const SponsorFooter({super.key, this.withLogo = true, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (withLogo && !compact)
          Image.asset('assets/images/logo_ambalan.png', width: 44, height: 44),
        Text(
          AppConstants.sponsorFull,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: compact ? 9 : 11,
            color: c.subtext,
            fontStyle: FontStyle.italic,
          ),
        ),
      ],
    );
  }
}

/// Thin transparent watermark stacked at the bottom of rich screens.
class WatermarkBanner extends StatelessWidget {
  const WatermarkBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return Opacity(
      opacity: 0.35,
      child: Text(
        'Logo Ambalan Habibie & Ainun - ${AppConstants.watermarkText}',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 8, letterSpacing: 1.2, color: c.subtext),
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final String? sub;
  final VoidCallback? onTap;
  const StatCard({super.key, required this.label, required this.value,
      required this.icon, required this.color, this.sub, this.onTap});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: c.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: c.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(label,
                    style: TextStyle(fontSize: 11, color: c.subtext,
                        fontWeight: FontWeight.w600),
                    overflow: TextOverflow.ellipsis),
              ),
            ]),
            const SizedBox(height: 8),
            Text(value,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800,
                    color: c.text)),
            if (sub != null) ...[
              const SizedBox(height: 2),
              Text(sub!, style: TextStyle(fontSize: 10, color: c.subtext)),
            ],
          ],
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? action;
  const SectionHeader({super.key, required this.title, this.action});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Container(width: 4, height: 18, color: c.accentDeep,
              margin: const EdgeInsets.only(right: 8)),
          Expanded(
            child: Text(title,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
                    color: c.text)),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const EmptyState({super.key, required this.icon, required this.title,
      required this.subtitle});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: c.subtext.withOpacity(0.5)),
            const SizedBox(height: 12),
            Text(title, style: TextStyle(fontWeight: FontWeight.w700,
                fontSize: 16, color: c.text)),
            const SizedBox(height: 6),
            Text(subtitle, textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, color: c.subtext)),
          ],
        ),
      ),
    );
  }
}

/// Colored status chip.
class StatusChip extends StatelessWidget {
  final String label;
  final Color color;
  const StatusChip({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Text(label,
          style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: color)),
    );
  }
}

class MoneyText extends StatelessWidget {
  final num value;
  final Color? color;
  final bool bold;
  final double fontSize;
  const MoneyText(this.value, {super.key, this.color, this.bold = true,
      this.fontSize = 14});

  @override
  Widget build(BuildContext context) {
    final KP c = KP.of(context);
    return Text(
      'Rp${_thousand(value.round())}',
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: bold ? FontWeight.w800 : FontWeight.w500,
        color: color ?? c.text,
      ),
    );
  }

  static String _thousand(int n) => n
      .toString()
      .replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (Match m) => '.');
}

class ProductImage extends StatelessWidget {
  final String imageUrl;
  final String imagePath;
  final double size;
  final double radius;
  const ProductImage({super.key, required this.imageUrl, this.imagePath = '',
      this.size = 48, this.radius = 10});

  @override
  Widget build(BuildContext context) {
    final Widget placeholder = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: const Color(0xFFE8DDC8)),
      ),
      child: const Icon(Icons.inventory_2_outlined, color: Color(0xFF8D6E63)),
    );
    if (imageUrl.isEmpty) return placeholder;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Image.network(
        imageUrl,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext c, Object e, StackTrace? s) => placeholder,
        loadingBuilder: (BuildContext c, Widget w, ImageChunkEvent? p) =>
            placeholder,
      ),
    );
  }
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(message),
    backgroundColor: error
        ? Theme.of(context).colorScheme.error
        : null,
  ));
}

Future<bool> confirmDialog(BuildContext context, String title, String message,
    {String confirmLabel = 'Ya, lanjutkan'}) async {
  final bool? ok = await showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal')),
        ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(confirmLabel)),
      ],
    ),
  );
  return ok ?? false;
}

Future<String?> inputDialog(BuildContext context, String title,
    {String hint = '', String initial = '', TextInputType? keyboard,
    int maxLines = 1}) async {
  final TextEditingController ctrl =
      TextEditingController(text: initial);
  final String? result = await showDialog<String>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        keyboardType: keyboard,
        maxLines: maxLines,
        autofocus: true,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
        ElevatedButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Simpan')),
      ],
    ),
  );
  return (result == null || result.isEmpty) ? null : result;
}
