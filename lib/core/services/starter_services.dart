import '../database/database.dart';
import 'record_import.dart';

/// A service many parlours offer. It has no price: each parlour enters its own.
typedef StarterService = ({String category, String? type, String name});

/// Common services by category and service type. A draft: the owner still has
/// to review it (subtask 13.3.1 in docs/FEATURE_PLAN.md).
const _starterList = <String, Map<String?, List<String>>>{
  'Threading': {
    null: ['Eyebrows', 'Upper Lip', 'Forehead', 'Chin', 'Full Face Threading'],
  },
  'Waxing': {
    'Normal Wax': ['Full Arms', 'Half Arms', 'Underarms', 'Full Legs', 'Half Legs', 'Full Body'],
    'Rica Wax': ['Full Arms', 'Half Arms', 'Underarms', 'Full Legs', 'Half Legs', 'Full Body'],
  },
  'Facial & Skin': {
    null: ['Clean-Up', 'Fruit Facial', 'Gold Facial', 'Face Bleach', 'De-Tan'],
  },
  'Hair': {
    null: [
      'Haircut',
      'Hair Wash & Blow Dry',
      'Hair Spa',
      'Root Touch-Up',
      'Hair Colour',
      'Hair Straightening',
      'Keratin Treatment',
    ],
  },
  'Hands & Feet': {
    null: ['Manicure', 'Pedicure', 'Nail Polish'],
  },
  'Make-Up': {
    null: ['Party Make-Up', 'Engagement Make-Up', 'Bridal Make-Up', 'Hairstyling', 'Saree Draping'],
  },
  'Mehndi': {
    null: ['Mehndi, One Hand', 'Mehndi, Both Hands', 'Bridal Mehndi'],
  },
};

final List<StarterService> starterServices = [
  for (final MapEntry(key: category, value: types) in _starterList.entries)
    for (final MapEntry(key: type, value: names) in types.entries)
      for (final name in names) (category: category, type: type, name: name),
];

/// The common services this parlour doesn't have yet.
Future<List<StarterService>> missingStarterServices() async {
  final saved = await savedServices();
  return [
    for (final s in starterServices)
      if (!saved.containsKey(serviceKey(s.category, s.type, s.name))) s,
  ];
}

/// Adds the services that were given a price, all or none. One added in the
/// meantime is left out.
Future<int> addStarterServices(Map<StarterService, double> prices) async {
  final saved = await savedServices();
  final rows = [
    for (final s in starterServices)
      if (prices[s] case final price? when !saved.containsKey(serviceKey(s.category, s.type, s.name)))
        ServiceRow(s.category, s.type, s.name, price, null, null),
  ];
  if (rows.isEmpty) return 0;
  // An inactive service type would hide them.
  final hidden = await inactiveServiceTypes();
  for (final row in rows) {
    if (hidden.contains(serviceTypeKey(row.category, row.type))) {
      throw ImportException('The service type "${row.type}" is inactive. Activate it first.');
    }
  }
  await ImportPreview(ImportKind.services, services: rows, duplicates: const [], errors: const [])
      .save();
  return rows.length;
}
