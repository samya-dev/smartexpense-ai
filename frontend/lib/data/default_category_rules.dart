import '../models/category_rule.dart';

const defaultCategoryRules = <CategoryRule>[
  CategoryRule(keyword: 'taxi', category: 'transport'),
  CategoryRule(keyword: 'bus', category: 'transport'),
  CategoryRule(keyword: 'tram', category: 'transport'),
  CategoryRule(keyword: 'train', category: 'transport'),
  CategoryRule(keyword: 'carburant', category: 'transport'),
  CategoryRule(keyword: 'tacos', category: 'food'),
  CategoryRule(keyword: 'café', category: 'food'),
  CategoryRule(keyword: 'cafe', category: 'food'),
  CategoryRule(keyword: 'resto', category: 'food'),
  CategoryRule(keyword: 'restaurant', category: 'food'),
  CategoryRule(keyword: 'livre', category: 'studies'),
  CategoryRule(keyword: 'polycopié', category: 'studies'),
  CategoryRule(keyword: 'eniad', category: 'studies'),
  CategoryRule(keyword: 'impression', category: 'studies'),
  CategoryRule(keyword: 'loyer', category: 'housing'),
  CategoryRule(keyword: 'fiber', category: 'housing'),
  CategoryRule(keyword: 'cinéma', category: 'leisure'),
  CategoryRule(keyword: 'pharmacie', category: 'health'),
];
