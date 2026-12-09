import 'package:flutter/material.dart';

/// iOS-style inset grouped section card.
///
/// Matches the Apple Maps "Preferences" look — dark surface card with rounded
/// corners, an optional section header label, and dividers between child items.
///
/// Usage:
/// ```dart
/// InsetGroupCard(
///   label: 'Directions',
///   children: [
///     InsetGroupRow(title: 'Driving', trailing: Icon(Icons.check)),
///     InsetGroupRow(title: 'Walking'),
///   ],
/// )
/// ```
class InsetGroupCard extends StatelessWidget {
  /// Optional section header text rendered above the card in dim gray.
  final String? label;

  /// The list of row widgets to render inside the card.
  final List<Widget> children;

  /// Card background color. Defaults to iOS dark secondary system grouped bg.
  final Color? color;

  const InsetGroupCard({
    super.key,
    this.label,
    required this.children,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section label
        if (label != null)
          Padding(
            padding: const EdgeInsets.only(left: 16, bottom: 8),
            child: Text(
              label!,
              style: TextStyle(
                color: Colors.white.withAlpha(100),
                fontSize: 13,
                fontWeight: FontWeight.w400,
                letterSpacing: -0.1,
              ),
            ),
          ),

        // Card body
        Container(
          decoration: BoxDecoration(
            color: color ?? const Color(0xFF2C2C2E),
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: _buildChildrenWithDividers(),
          ),
        ),
      ],
    );
  }

  List<Widget> _buildChildrenWithDividers() {
    final List<Widget> items = [];
    for (int i = 0; i < children.length; i++) {
      items.add(children[i]);
      if (i < children.length - 1) {
        items.add(
          Padding(
            padding: const EdgeInsets.only(left: 52),
            child: Divider(
              height: 0.5,
              thickness: 0.5,
              color: Colors.white.withAlpha(20),
            ),
          ),
        );
      }
    }
    return items;
  }
}

/// A standard row inside an [InsetGroupCard].
///
/// Renders an optional leading icon, title text, optional subtitle, and
/// optional trailing widget (checkmark, switch, chevron, etc.).
class InsetGroupRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? leadingIcon;
  final Color? leadingIconColor;
  final Widget? trailing;
  final VoidCallback? onTap;

  const InsetGroupRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leadingIcon,
    this.leadingIconColor,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            if (leadingIcon != null) ...[
              Icon(
                leadingIcon,
                color: leadingIconColor ?? Colors.white70,
                size: 22,
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                  if (subtitle != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        subtitle!,
                        style: TextStyle(
                          color: Colors.white.withAlpha(120),
                          fontSize: 13,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}
