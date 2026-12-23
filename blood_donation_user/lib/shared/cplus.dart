import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../config/theme.dart';

/// Design C+ building blocks (DESIGN.md, app conventions). The same file is in
/// both Flutter apps.

/// Blood types are stored as "O-" and shown with a real minus sign "O−".
String displayBloodType(String type) => type.replaceAll('-', '−');

/// A white card: 24 px corners, hairline edge, soft shadow.
class CPlusCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final EdgeInsetsGeometry margin;
  final VoidCallback? onTap;
  final double radius;
  const CPlusCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.margin = EdgeInsets.zero,
    this.onTap,
    this.radius = AppTheme.radiusCard,
  });

  @override
  Widget build(BuildContext context) {
    final body = Padding(padding: padding, child: child);
    return Container(
      margin: margin,
      decoration: AppTheme.cardDecoration(radius: radius),
      // Its own Material so list rows inside show their ink on top of the
      // white fill, clipped to the corners.
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? body : InkWell(onTap: onTap, child: body),
      ),
    );
  }
}

/// The one coloured card per screen: the app's hero gradient, 24 px corners,
/// 22 px padding and a soft glow in the top-right corner.
class HeroCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(22)});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.bottomLeft,
            end: Alignment.topRight,
            colors: [AppTheme.night, AppTheme.nightEnd],
          ),
        ),
        child: Stack(children: [
          Positioned(
            top: -110,
            right: -90,
            child: IgnorePointer(
              child: Container(
                width: 260,
                height: 260,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [AppTheme.heroGlow, Color(0x00FFFFFF)], stops: [0, 0.7]),
                ),
              ),
            ),
          ),
          Padding(
            padding: padding,
            // Light text and icon buttons: the app theme's ink would vanish here.
            child: Theme(
              data: Theme.of(context).copyWith(
                iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: AppTheme.nightMuted)),
              ),
              child: DefaultTextStyle.merge(
                style: const TextStyle(color: Colors.white),
                child: IconTheme.merge(data: const IconThemeData(color: Colors.white), child: child),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

/// The hairline that separates the hero card's footer.
class HeroDivider extends StatelessWidget {
  const HeroDivider({super.key});
  @override
  Widget build(BuildContext context) => const Divider(color: AppTheme.nightHairline, height: 1, thickness: 1);
}

/// A secondary button on the dark card: translucent white pill.
class NightButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  const NightButton({super.key, required this.label, this.onPressed, this.icon});

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: icon == null ? const SizedBox.shrink() : Icon(icon, size: 16),
      label: Text(label),
      style: TextButton.styleFrom(
        foregroundColor: Colors.white,
        backgroundColor: const Color(0x1AFFFFFF),
        shape: const StadiumBorder(),
        minimumSize: const Size(0, 40),
        padding: EdgeInsets.fromLTRB(icon == null ? 18 : 14, 0, 18, 0),
        textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 14, fontWeight: FontWeight.w500),
      ),
    );
  }
}

enum ChipTone { ok, wait, info, crimson, muted }

/// Status is a neutral pill with a 6 px coloured dot and a word, never a
/// tinted block. On the hero card it turns translucent white.
class StatusChip extends StatelessWidget {
  final String label;
  final ChipTone tone;
  final bool onNight;
  /// A dot colour of its own, for statuses that already carry one.
  final Color? color;
  const StatusChip({super.key, required this.label, this.tone = ChipTone.muted, this.onNight = false, this.color});

  Color get _dot {
    if (color != null) return color!;
    switch (tone) {
      case ChipTone.ok: return onNight ? AppTheme.okOnNight : AppTheme.ok;
      case ChipTone.wait: return onNight ? AppTheme.waitOnNight : AppTheme.wait;
      case ChipTone.info: return onNight ? AppTheme.infoOnNight : AppTheme.info;
      case ChipTone.crimson: return onNight ? AppTheme.nightRose : AppTheme.crimson;
      case ChipTone.muted: return onNight ? AppTheme.nightMuted : AppTheme.muted;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(9, 4, 11, 4),
      decoration: BoxDecoration(
        color: onNight ? const Color(0x24FFFFFF) : AppTheme.card,
        borderRadius: BorderRadius.circular(999),
        border: onNight ? null : Border.all(color: AppTheme.hairlineStrong),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: _dot, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, height: 1.2, color: onNight ? Colors.white : AppTheme.inkSecondary),
          ),
        ),
      ]),
    );
  }
}

/// Blood-type tag: soft crimson pill; solid crimson for an urgent appeal's
/// type; translucent white on the hero card.
class BloodTypeTag extends StatelessWidget {
  final String type;
  final bool urgent;
  final bool onNight;
  final double height;
  const BloodTypeTag(this.type, {super.key, this.urgent = false, this.onNight = false, this.height = 30});

  @override
  Widget build(BuildContext context) {
    final Color bg = onNight ? const Color(0x2EFFFFFF) : (urgent ? AppTheme.crimson : AppTheme.crimsonSoft);
    final Color fg = onNight ? Colors.white : (urgent ? Colors.white : AppTheme.crimson);
    return Container(
      height: height,
      constraints: BoxConstraints(minWidth: height + 6),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      // Sized to its text: a plain alignment would stretch the tag in a Wrap.
      child: Center(
        widthFactor: 1,
        child: Text(
          type.isEmpty ? '–' : displayBloodType(type),
          style: TextStyle(color: fg, fontWeight: FontWeight.w600, fontSize: height >= 30 ? 14 : 12, height: 1),
        ),
      ),
    );
  }
}

/// A round 40 px button (notifications, back) on the ground colour.
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;
  final bool dot;
  final Widget? badge;
  const RoundIconButton({super.key, required this.icon, required this.tooltip, this.onPressed, this.dot = false, this.badge});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: AppTheme.card,
        shape: const CircleBorder(side: BorderSide(color: AppTheme.hairline)),
        elevation: 0,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onPressed,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Stack(alignment: Alignment.center, children: [
              Icon(icon, size: 20, color: AppTheme.ink),
              if (dot) Positioned(top: 10, right: 11, child: Container(width: 7, height: 7, decoration: const BoxDecoration(color: AppTheme.crimson, shape: BoxShape.circle))),
              if (badge != null) Positioned(top: 4, right: 2, child: badge!),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Initials in a soft brand circle.
class InitialsAvatar extends StatelessWidget {
  final String name;
  final double size;
  final bool onNight;
  const InitialsAvatar({super.key, required this.name, this.size = 40, this.onNight = false});

  static String initialsOf(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts[1].substring(0, 1)).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: onNight ? const Color(0x26FFFFFF) : AppTheme.brandSoft,
        shape: BoxShape.circle,
      ),
      child: Text(
        initialsOf(name),
        style: TextStyle(fontWeight: FontWeight.w600, fontSize: size * 0.34, color: onNight ? Colors.white : AppTheme.brandPressed),
      ),
    );
  }
}

/// Recovery ring on the hero card: 5 px accent stroke with round caps.
class RecoveryRing extends StatelessWidget {
  final double progress; // 0..1
  final Widget center;
  final double size;
  const RecoveryRing({super.key, required this.progress, required this.center, this.size = 96});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _RingPainter(progress.clamp(0.0, 1.0)),
        child: Center(child: center),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  _RingPainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 5.0;
    final rect = Rect.fromLTWH(stroke / 2, stroke / 2, size.width - stroke, size.height - stroke);
    final track = Paint()
      ..color = const Color(0x2EFFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    canvas.drawArc(rect, 0, math.pi * 2, false, track);
    if (progress <= 0) return;
    final arc = Paint()
      ..color = AppTheme.heroAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * progress, false, arc);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

/// A thin 4 px progress bar (crimson for an appeal).
class ThinBar extends StatelessWidget {
  final double value;
  final Color color;
  const ThinBar({super.key, required this.value, this.color = AppTheme.crimson});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(2),
      child: LinearProgressIndicator(value: value.clamp(0.0, 1.0), minHeight: 4, color: color, backgroundColor: AppTheme.sunken),
    );
  }
}

/// A section heading above a card: title on the left, an optional action.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
        if (action != null)
          GestureDetector(
            onTap: onAction,
            child: Text(action!, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: AppTheme.brand)),
          ),
      ]),
    );
  }
}

class FloatingTabItem {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final int badge;
  const FloatingTabItem({required this.icon, required this.activeIcon, required this.label, this.badge = 0});
}

/// Floating pill tab bar, 14 px from the edges and the bottom inset; the
/// active tab is a brand pill with a white icon and label.
class FloatingTabBar extends StatelessWidget {
  final List<FloatingTabItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;
  const FloatingTabBar({super.key, required this.items, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: const Color(0xEBFFFFFF),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: AppTheme.hairline),
            boxShadow: AppTheme.floatShadow,
          ),
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(child: _Tab(item: items[i], selected: i == currentIndex, onTap: () => onTap(i))),
          ]),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  final FloatingTabItem item;
  final bool selected;
  final VoidCallback onTap;
  const _Tab({required this.item, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : AppTheme.muted;
    return Semantics(
      selected: selected,
      button: true,
      label: item.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(vertical: 7),
          decoration: BoxDecoration(color: selected ? AppTheme.brand : Colors.transparent, borderRadius: BorderRadius.circular(999)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Badge(
              isLabelVisible: item.badge > 0,
              label: Text('${item.badge}'),
              child: Icon(selected ? item.activeIcon : item.icon, size: 21, color: fg),
            ),
            const SizedBox(height: 2),
            Text(
              item.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: fg),
            ),
          ]),
        ),
      ),
    );
  }
}

/// The product mark: a brand square with a white drop.
class BrandMark extends StatelessWidget {
  final double size;
  const BrandMark({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.bottomLeft, end: Alignment.topRight, colors: [AppTheme.night, AppTheme.nightEnd]),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(Icons.water_drop_rounded, color: Colors.white, size: size * 0.5),
    );
  }
}
