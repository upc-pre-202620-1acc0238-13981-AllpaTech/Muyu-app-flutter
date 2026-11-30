import 'package:flutter/material.dart';

import '../../../../core/designsystem/components/farmer_bottom_bar.dart';
import '../../../../core/designsystem/components/green_title_header.dart';
import '../../../../core/theme/muyu_colors.dart';
import 'farmer_visits_card.dart';

/// Full-screen visit list matching Kotlin `VisitRequestsScreen`.
class VisitRequestsScreen extends StatelessWidget {
  const VisitRequestsScreen({super.key, required this.plotId, required this.plotName});

  final int plotId;
  final String plotName;

  @override
  Widget build(BuildContext context) {
    final es = Localizations.localeOf(context).languageCode == 'es';
    return Scaffold(
      backgroundColor: MuyuColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              GreenTitleHeader(
                title: es ? 'Solicitudes de visita' : 'Visit requests',
                onBack: () => Navigator.pop(context),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, farmerScrollBottomInset),
                  children: [
                    Text(
                      plotName,
                      style: const TextStyle(
                        fontFamily: 'Urbanist',
                        fontWeight: FontWeight.w600,
                        fontSize: 18,
                        color: MuyuColors.forest,
                      ),
                    ),
                    const SizedBox(height: 16),
                    FarmerVisitsCard(plotId: plotId, embedded: false),
                  ],
                ),
              ),
            ],
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: FarmerBottomBar(
              selectedTab: FarmerTab.plot,
              onTabSelected: (_) => Navigator.pop(context),
            ),
          ),
        ],
      ),
    );
  }
}
