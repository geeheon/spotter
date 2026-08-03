import 'enums.dart';

class EquipmentItem {
  final String name;
  final LoadType loadType;
  final double incrementKg;

  const EquipmentItem({
    required this.name,
    required this.loadType,
    required this.incrementKg,
  });

  factory EquipmentItem.fromMap(Map<String, dynamic> m) => EquipmentItem(
        name: m['name'] as String? ?? '',
        loadType: loadTypeFromName(m['load_type'] as String?),
        incrementKg: (m['increment_kg'] as num?)?.toDouble() ?? 2.5,
      );

  Map<String, dynamic> toMap() => {
        'name': name,
        'load_type': loadType.name,
        'increment_kg': incrementKg,
      };
}

class Equipment {
  final List<EquipmentItem> items;

  /// Names of gym-library equipment the owner has (matches itemvalue in
  /// assets/gymlib/equipment.json). Empty = not configured yet, in which
  /// case the exercise library shows everything.
  final List<String> gymItems;

  const Equipment({this.items = const [], this.gymItems = const []});

  factory Equipment.fromMap(Map<String, dynamic> m) => Equipment(
        items: ((m['items'] as List?) ?? [])
            .map((e) => EquipmentItem.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
        gymItems:
            ((m['gym_items'] as List?) ?? []).whereType<String>().toList(),
      );

  Map<String, dynamic> toMap() => {
        'items': items.map((e) => e.toMap()).toList(),
        'gym_items': gymItems,
      };

  Equipment copyWith({List<EquipmentItem>? items, List<String>? gymItems}) =>
      Equipment(
          items: items ?? this.items, gymItems: gymItems ?? this.gymItems);
}
