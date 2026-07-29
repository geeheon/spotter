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

  const Equipment({this.items = const []});

  factory Equipment.fromMap(Map<String, dynamic> m) => Equipment(
        items: ((m['items'] as List?) ?? [])
            .map((e) => EquipmentItem.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );

  Map<String, dynamic> toMap() =>
      {'items': items.map((e) => e.toMap()).toList()};
}
