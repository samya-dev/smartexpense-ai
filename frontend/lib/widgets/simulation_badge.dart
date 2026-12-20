import 'package:flutter/material.dart';
import '../core/app_colors.dart';

class SimulationBadge extends StatelessWidget {
  const SimulationBadge({super.key});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(color: AppColors.warning.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.warning.withValues(alpha: 0.35))),
        child: const Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.auto_awesome, size: 11, color: AppColors.warning),
          SizedBox(width: 5),
          Text('Simulation locale', style: TextStyle(color: AppColors.warning, fontSize: 10, fontWeight: FontWeight.w800)),
        ]),
      );
}
