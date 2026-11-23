import 'package:flutter/material.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/theme/theme_extensions.dart';

/// Readable status colors for chips sitting on the solid card faces.
/// Kept off the theme accent so a coral or mint card does not swallow the label.
enum StatusTone { good, active, warn, bad, muted }

abstract final class StatusInk {
  static Color foreground(bool dark, StatusTone tone) {
    return switch (tone) {
      StatusTone.good =>
        dark ? const Color(0xFF86EFAC) : const Color(0xFF166534),
      StatusTone.active =>
        dark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8),
      StatusTone.warn =>
        dark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
      StatusTone.bad =>
        dark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
      StatusTone.muted =>
        dark ? const Color(0xFFE7E2DA) : const Color(0xFF3F3A44),
    };
  }

  static Color background(bool dark, StatusTone tone) =>
      foreground(dark, tone).withValues(alpha: dark ? 0.20 : 0.14);
}

class StatusBadge extends StatelessWidget {
  final String status;
  final String type; // 'task', 'sale', 'category', 'expense', 'leave', or 'approval'

  /// Shorter chip for dense rows such as the recent-task stack.
  final bool compact;

  const StatusBadge({
    super.key,
    required this.status,
    required this.type,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final bg = _backgroundColor(context);
    final fg = _foregroundColor(context);
    return Container(
      constraints: BoxConstraints(
        minHeight: compact ? 22 : AppSizes.chipHeight,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : AppSpacing.md,
        vertical: compact ? 2 : AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: fg.withValues(alpha: 0.22)),
      ),
      child: Text(
        _getDisplayText(),
        style: AppTypography.caption(context)?.copyWith(
              fontSize: compact ? 11 : null,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.15,
              color: fg,
            ),
      ),
    );
  }

  StatusTone get _tone {
    switch (type) {
      case 'task':
        switch (status.toLowerCase()) {
          case 'pending':
            return StatusTone.bad;
          case 'in_progress':
            return StatusTone.active;
          case 'completed':
            return StatusTone.good;
          case 'cancelled':
            return StatusTone.muted;
          default:
            return StatusTone.muted;
        }
      case 'sale':
        switch (status.toLowerCase()) {
          case 'lead':
          case 'negotiation':
            return StatusTone.active;
          case 'prospect':
          case 'proposal':
            return StatusTone.warn;
          case 'closed':
          case 'closed_won':
            return StatusTone.good;
          case 'closed_lost':
            return StatusTone.muted;
          default:
            return StatusTone.muted;
        }
      case 'category':
        switch (status.toLowerCase()) {
          case 'hot':
            return StatusTone.bad;
          case 'warm':
            return StatusTone.warn;
          case 'cold':
            return StatusTone.active;
          default:
            return StatusTone.muted;
        }
      case 'expense':
        switch (status.toLowerCase()) {
          case 'unpaid':
            return StatusTone.warn;
          case 'paid':
            return StatusTone.good;
          default:
            return StatusTone.muted;
        }
      case 'leave':
        switch (status.toLowerCase()) {
          case 'approved':
          case 'accept':
            return StatusTone.good;
          case 'rejected':
          case 'denied':
            return StatusTone.bad;
          case 'pending':
          case 'submitted':
            return StatusTone.warn;
          default:
            return StatusTone.muted;
        }
      case 'approval':
        final key = status.toLowerCase();
        if (key.contains('approv') || key == 'accepted' || key == 'paid') {
          return StatusTone.good;
        }
        if (key.contains('reject') ||
            key.contains('cancel') ||
            key.contains('declin')) {
          return StatusTone.bad;
        }
        if (key.contains('pending') ||
            key.contains('submit') ||
            key == 'draft' ||
            key == 'sent') {
          return StatusTone.warn;
        }
        return StatusTone.muted;
      default:
        return StatusTone.muted;
    }
  }

  Color _foregroundColor(BuildContext context) {
    final dark = context.themeDark;
    return StatusInk.foreground(dark, _tone);
  }

  Color _backgroundColor(BuildContext context) {
    final dark = context.themeDark;
    return StatusInk.background(dark, _tone);
  }

  String _getDisplayText() {
    if (type == 'leave') {
      switch (status.toLowerCase()) {
        case 'approved':
        case 'accept':
          return 'Approved';
        case 'rejected':
        case 'denied':
          return 'Rejected';
        case 'submitted':
          return 'Submitted';
        case 'pending':
          return 'Pending';
        case 'cancelled':
        case 'canceled':
          return 'Cancelled';
        default:
          if (status.isEmpty) return status;
          return status[0].toUpperCase() + status.substring(1).toLowerCase();
      }
    }
    if (status.isEmpty) {
      return '—';
    }
    switch (status.toLowerCase()) {
      case 'in_progress':
        return 'In Progress';
      case 'closed_won':
        return 'Closed Won';
      case 'closed_lost':
        return 'Closed Lost';
      default:
        return status.substring(0, 1).toUpperCase() + status.substring(1);
    }
  }
}
