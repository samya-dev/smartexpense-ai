class Expense {
  final String id;
  final String description;
  final double amountMad;
  final DateTime date;
  final String category;
  final bool isRecurring;

  const Expense({
    required this.id,
    required this.description,
    required this.amountMad,
    required this.date,
    required this.category,
    this.isRecurring = false,
  });

  Map<String, Object?> toMap() => {
        'id': id,
        'description': description,
        'amount_mad': amountMad,
        'spent_at': date.toIso8601String(),
        'category': category,
        'is_recurring': isRecurring ? 1 : 0,
      };

  factory Expense.fromMap(Map<String, Object?> map) => Expense(
        id: map['id'] as String,
        description: map['description'] as String,
        amountMad: (map['amount_mad'] as num).toDouble(),
        date: DateTime.parse(map['spent_at'] as String),
        category: map['category'] as String,
        isRecurring: (map['is_recurring'] as num).toInt() == 1,
      );
}

const expenseCategories = <String>[
  'food', 'transport', 'studies', 'housing', 'leisure', 'health', 'other'
];

String categoryLabel(String category) => switch (category) {
      'food' => 'Food',
      'transport' => 'Transport',
      'studies' => 'Studies',
      'housing' => 'Housing',
      'leisure' => 'Leisure',
      'health' => 'Health',
      _ => 'Other',
    };
