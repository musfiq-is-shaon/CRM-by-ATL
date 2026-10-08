import 'package:flutter/material.dart';

import 'ops/ops_hero_header.dart';

/// Legacy alias — prefer [OpsHeroHeader] / [OpsModuleScaffold].
class ModuleHeroHeader extends StatelessWidget {
  const ModuleHeroHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.blockColor,
    this.trailing,
    this.bottom,
    this.allCaps = true,
    this.minHeight,
  });

  final String title;
  final String? subtitle;
  final Color? blockColor;
  final Widget? trailing;
  final Widget? bottom;
  final bool allCaps;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    return OpsHeroHeader(
      title: title,
      subtitle: subtitle,
      blockColor: blockColor,
      trailing: trailing,
      bottom: bottom,
      allCaps: allCaps,
      minHeight: minHeight ?? 180,
    );
  }
}
