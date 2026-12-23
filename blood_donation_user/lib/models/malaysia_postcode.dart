/// The state a Malaysian postcode belongs to, from Pos Malaysia's ranges as
/// listed on Wikipedia's "Postal codes in Malaysia" (October 2026).
class MalaysiaPostcode {
  // Checked in order: the small Pahang and Putrajaya blocks sit inside other
  // states' ranges, so they come first.
  static const _ranges = <(int, int, String)>[
    (39000, 39200, 'Pahang'), // Cameron Highlands
    (49000, 49000, 'Pahang'), // Fraser's Hill
    (69000, 69000, 'Pahang'), // Genting Highlands
    (62300, 62988, 'Putrajaya'),
    (1000, 2999, 'Perlis'),
    (5000, 9810, 'Kedah'),
    (10000, 14400, 'Penang'),
    (15000, 18500, 'Kelantan'),
    (20000, 24300, 'Terengganu'),
    (25000, 28800, 'Pahang'),
    (30000, 36810, 'Perak'),
    (40000, 48300, 'Selangor'),
    (50000, 60000, 'Kuala Lumpur'),
    (63000, 68099, 'Selangor'),
    (70000, 73509, 'Negeri Sembilan'),
    (75000, 78309, 'Melaka'),
    (79000, 86900, 'Johor'),
    (87000, 87033, 'Labuan'),
    (88000, 91309, 'Sabah'),
    (93000, 98859, 'Sarawak'),
  ];

  /// The state for a 5-digit [postcode], or null when it is not one, falls
  /// outside every range, or is shared (68100 is both Kuala Lumpur and Selangor).
  static String? stateOf(String postcode) {
    if (!RegExp(r'^\d{5}$').hasMatch(postcode)) return null;
    final n = int.parse(postcode);
    for (final (from, to, state) in _ranges) {
      if (n >= from && n <= to) return state;
    }
    return null;
  }

  static const _states = [
    'Johor', 'Kedah', 'Kelantan', 'Kuala Lumpur', 'Labuan', 'Melaka',
    'Negeri Sembilan', 'Pahang', 'Penang', 'Perak', 'Perlis', 'Putrajaya',
    'Sabah', 'Sarawak', 'Selangor', 'Terengganu',
  ];

  /// The state an [address] is in: from its postcode when it has one, since a
  /// street name can be a state's ("Jalan Pahang" is in Kuala Lumpur); else
  /// from a state or well-known town named in it; else null.
  static String? stateOfAddress(String address) {
    for (final m in RegExp(r'(?<!\d)\d{5}(?!\d)').allMatches(address)) {
      final state = stateOf(m.group(0)!);
      if (state != null) return state;
    }
    final text = address.toLowerCase();
    for (final state in _states) {
      if (text.contains(state.toLowerCase())) return state;
    }
    const towns = {
      'Johor': ['johor bahru', 'skudai', 'tebrau', 'iskandar', 'pasir gudang', 'gelang patah', 'tampoi'],
      'Kuala Lumpur': ['bukit bintang', 'klcc', 'setapak', 'ampang'],
      'Selangor': ['subang', 'shah alam', 'petaling', 'mid valley', 'batu caves', 'selayang', 'sungai buloh', 'kepong'],
    };
    for (final MapEntry(key: state, value: names) in towns.entries) {
      if (names.any(text.contains)) return state;
    }
    return null;
  }
}
