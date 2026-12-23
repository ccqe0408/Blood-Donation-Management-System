import '../../../config/constants.dart';
import '../../../models/appeal_model.dart';
import '../../../shared/list_controls.dart';

const appealStatuses = {'active': 'Active', 'fulfilled': 'Fulfilled', 'expired': 'Expired', 'closed': 'Closed'};

/// What appeals can be narrowed down by; the blood banks are those that have
/// raised one, however their names were typed.
List<FilterGroup> appealFilterGroups(Iterable<AppealModel> appeals) {
  final banks = {for (final a in appeals) AppealModel.placeKey(a.hospital): a.hospital};
  final keys = banks.keys.toList()..sort();
  return [
    FilterGroup('bloodType', 'Blood type', {for (final t in AppConstants.bloodTypes) t: t}),
    const FilterGroup('type', 'Type', {'emergency': 'Emergency', 'low_inventory': 'Low inventory'}),
    const FilterGroup('urgency', 'Urgency', {'critical': 'Critical', 'high': 'Urgent', 'normal': 'Normal'}),
    const FilterGroup('status', 'Status', appealStatuses),
    FilterGroup('hospital', 'Blood bank', {for (final k in keys) k: banks[k]!}),
  ];
}

bool appealMatches(AppealModel a, {required String number, required DateTime now, String query = '', Map<String, String> chosen = const {}}) {
  final q = query.trim().toLowerCase();
  if (q.isNotEmpty && ![a.hospital, a.hospitalAddress, number, a.bloodType].any((s) => s.toLowerCase().contains(q))) return false;
  bool fits(String key, String value) => chosen[key] == null || chosen[key] == value;
  return fits('bloodType', a.bloodType) &&
      fits('type', a.type == 'low_inventory' ? 'low_inventory' : 'emergency') &&
      fits('urgency', switch (a.urgency) { 'critical' || 'high' => a.urgency, _ => 'normal' }) &&
      fits('status', a.displayStatus(now)) &&
      fits('hospital', AppealModel.placeKey(a.hospital));
}
