import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../../theme/muyu_colors.dart';
import '../../theme/muyu_theme.dart';

/// Space the catalog list leaves so the last card clears this bar.
const merchantScrollBottomInset = 140.0;

/// Merchant tabs, matching `MerchantTab` in the Kotlin `MerchantBottomBar`.
enum MerchantTab { catalog, myPlots, alerts, payments, profile }

extension MerchantTabUi on MerchantTab {
  String label(AppLocalizations l10n) => switch (this) {
    MerchantTab.catalog => l10n.navCatalog,
    MerchantTab.myPlots => l10n.navMyPlots,
    MerchantTab.alerts => l10n.navAlerts,
    MerchantTab.payments => l10n.navPayments,
    MerchantTab.profile => l10n.navProfile,
  };

  IconData get icon => switch (this) {
    MerchantTab.catalog => Icons.shopping_cart,
    MerchantTab.myPlots => Icons.landscape,
    MerchantTab.alerts => Icons.notifications,
    MerchantTab.payments => Icons.account_balance_wallet,
    MerchantTab.profile => Icons.person,
  };
}

/// Dark green merchant navigation bar, reusable on every merchant screen.
class MerchantBottomBar extends StatelessWidget {
  const MerchantBottomBar({
    super.key,
    required this.selectedTab,
    required this.onTabSelected,
    this.unreadAlerts = 0,
  });

  final MerchantTab selectedTab;
  final ValueChanged<MerchantTab> onTabSelected;
  final int unreadAlerts;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MuyuColors.navBar,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 70,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                for (final tab in MerchantTab.values)
                  Expanded(
                    child: _MerchantNavTab(
                      tab: tab,
                      selected: tab == selectedTab,
                      badgeCount: tab == MerchantTab.alerts ? unreadAlerts : 0,
                      onTap: () => onTabSelected(tab),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MerchantNavTab extends StatelessWidget {
  const _MerchantNavTab({
    required this.tab,
    required this.selected,
    required this.badgeCount,
    required this.onTap,
  });

  final MerchantTab tab;
  final bool selected;
  final int badgeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = tab.label(AppLocalizations.of(context));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        height: 56,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (selected)
              Container(
                width: 62,
                height: 56,
                decoration: BoxDecoration(
                  color: MuyuColors.navSelected,
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(tab.icon, size: 28, color: Colors.white, semanticLabel: label),
                    if (badgeCount > 0)
                      Positioned(
                        right: -10,
                        top: -7,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          alignment: Alignment.center,
                          decoration: const BoxDecoration(
                            color: Color(0xFFC63939),
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            badgeCount > 9 ? '9+' : '$badgeCount',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.clip,
                  style: const TextStyle(
                    fontFamily: MuyuFonts.urbanist,
                    fontWeight: FontWeight.w600,
                    fontSize: 11,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
