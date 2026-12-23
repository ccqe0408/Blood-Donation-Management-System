import 'package:flutter/material.dart';
import '../../config/theme.dart';

/// The app's four places. Scanning is not one of them: it starts from the
/// event or blood bank the donor is at. Same floating pill as the donor app's tab bar.
class AdminTabBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  /// Appeals still asking donors to come.
  final int openAppeals;
  const AdminTabBar({super.key, required this.currentIndex, required this.onTap, this.openAppeals = 0});

  static const _items = [
    (Icons.today_outlined, Icons.today_rounded, 'Today'),
    (Icons.calendar_month_outlined, Icons.calendar_month_rounded, 'Events'),
    (Icons.water_drop_outlined, Icons.water_drop_rounded, 'Appeals'),
    (Icons.person_outline_rounded, Icons.person_rounded, 'Account'),
  ];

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
            for (var i = 0; i < _items.length; i++) Expanded(child: _tab(i)),
          ]),
        ),
      ),
    );
  }

  Widget _pressable(int i, Widget child) => Semantics(
        selected: i == currentIndex,
        button: true,
        label: _items[i].$3,
        excludeSemantics: true,
        onTap: () => onTap(i),
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => onTap(i), child: child),
      );

  Widget _tab(int i) {
    final selected = i == currentIndex;
    final fg = selected ? Colors.white : AppTheme.muted;
    final (icon, activeIcon, label) = _items[i];
    return _pressable(
      i,
      AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(color: selected ? AppTheme.brand : Colors.transparent, borderRadius: BorderRadius.circular(999)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Badge(
            isLabelVisible: label == 'Appeals' && openAppeals > 0,
            label: Text('$openAppeals'),
            child: Icon(selected ? activeIcon : icon, size: 21, color: fg),
          ),
          const SizedBox(height: 2),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: fg)),
        ]),
      ),
    );
  }
}
