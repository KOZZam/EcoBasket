import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../theme/app_theme.dart';

/// The places in the flat navigation bar (decision D7), left to right. Home
/// is in the middle (plan W.9), unlike in Figma "3. home screen-1".
enum NavTab {
  search('Search', 'assets/icons/nav_search.svg'),
  scan('Scan', 'assets/icons/nav_scan.svg'),
  home('Home', 'assets/icons/nav_home.svg'),
  carts('My carts', 'assets/icons/nav_carts.svg'),
  settings('Settings', 'assets/icons/nav_profile.svg');

  const NavTab(this.label, this.icon);
  final String label;
  final String icon;
}

/// The lime bar floating at the bottom. The current tab gets a light
/// highlight, as in the Figma "Menu pannel".
class AppNavBar extends StatelessWidget {
  const AppNavBar({super.key, required this.current, required this.onTap});

  final NavTab current;
  final ValueChanged<NavTab> onTap;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          height: 62,
          decoration: BoxDecoration(
            color: AppColors.lime,
            borderRadius: BorderRadius.circular(31),
            boxShadow: const [
              BoxShadow(
                  color: AppColors.navyShadow,
                  blurRadius: 12,
                  offset: Offset(0, 4)),
            ],
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final tab in NavTab.values)
                Expanded(
                    child: _NavButton(
                  tab: tab,
                  selected: tab == current,
                  onTap: () => onTap(tab),
                )),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton(
      {required this.tab, required this.selected, required this.onTap});

  final NavTab tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tab.label,
      child: Semantics(
        button: true,
        selected: selected,
        child: InkResponse(
          onTap: onTap,
          radius: 30,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            constraints: const BoxConstraints(maxWidth: 60),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.highlight : Colors.transparent,
              borderRadius: BorderRadius.circular(25),
            ),
            child: SvgPicture.asset(tab.icon,
                height: 34, excludeFromSemantics: true),
          ),
        ),
      ),
    );
  }
}
