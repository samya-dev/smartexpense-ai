import 'package:flutter/material.dart';
import '../core/app_colors.dart';
import '../models/expense.dart';

class ExpenseListTile extends StatelessWidget {
  const ExpenseListTile({super.key, required this.expense, this.onDelete, this.compact = false});
  final Expense expense;
  final VoidCallback? onDelete;
  final bool compact;

  IconData get _icon => switch (expense.category) {
        'food' => Icons.restaurant_rounded,
        'transport' => Icons.directions_bus_rounded,
        'studies' => Icons.auto_stories_rounded,
        'housing' => Icons.home_rounded,
        'leisure' => Icons.movie_rounded,
        'health' => Icons.health_and_safety_rounded,
        _ => Icons.shopping_bag_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final color = AppColors.category(expense.category);
    final time = '${expense.date.day}/${expense.date.month} • ${expense.date.hour.toString().padLeft(2, '0')}:${expense.date.minute.toString().padLeft(2, '0')}';
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 7 : 9),
      child: Row(children: [
        Container(width: 43, height: 43, decoration: BoxDecoration(color: color.withValues(alpha: 0.13), borderRadius: BorderRadius.circular(15)), child: Icon(_icon, color: color, size: 20)),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(expense.description, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13)),
          const SizedBox(height: 3),
          Text('${categoryLabel(expense.category)} • $time${expense.isRecurring ? ' • recurring' : ''}', maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 10)),
        ])),
        const SizedBox(width: 8),
        Text('-${expense.amountMad.toStringAsFixed(2)}', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w900)),
        const SizedBox(width: 4),
        Text('MAD', style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontSize: 9)),
        if (onDelete != null) IconButton(onPressed: onDelete, icon: const Icon(Icons.delete_outline_rounded, size: 18), color: AppColors.error),
      ]),
    );
  }
}
