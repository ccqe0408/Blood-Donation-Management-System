import 'package:flutter/material.dart';
import '../config/theme.dart';

/// One thing a list can be narrowed down by, and its choices: the stored
/// value and the word shown for it.
class FilterGroup {
  final String key;
  final String title;
  final Map<String, String> options;
  const FilterGroup(this.key, this.title, this.options);
}

/// The top of a list: tabs with how many each holds, a search box that is
/// always there, a filter button, and the filters chosen as chips that a tap
/// removes. While something is typed the whole list is searched, so the tabs
/// step aside.
class ListControls extends StatelessWidget {
  /// Value, word and count of each tab.
  final List<(String, String, int)> tabs;
  final String tab;
  final ValueChanged<String> onTab;
  final TextEditingController search;
  final String hint;
  /// What is searched, "events" or "appeals".
  final String what;
  final List<FilterGroup> groups;
  final Map<String, String> chosen;
  /// The words on a chip where they are not the option's own (a date range).
  final Map<String, String> labels;
  /// Called with null to remove the filter.
  final Future<void> Function(String key, String? value) onFilter;

  const ListControls({
    super.key, required this.tabs, required this.tab, required this.onTab, required this.search, required this.hint,
    required this.what, required this.groups, required this.chosen, required this.onFilter, this.labels = const {},
  });

  void _openFilters(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (_) => _FilterSheet(groups: groups, chosen: chosen, onFilter: onFilter),
      );

  @override
  Widget build(BuildContext context) {
    final searching = search.text.trim().isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: searching ? IconButton(icon: const Icon(Icons.clear), tooltip: 'Clear search', onPressed: search.clear) : null,
            ),
          )),
          const SizedBox(width: 8),
          Badge(
            isLabelVisible: chosen.isNotEmpty,
            label: Text('${chosen.length}'),
            child: IconButton.outlined(onPressed: () => _openFilters(context), tooltip: 'Filters', icon: const Icon(Icons.tune)),
          ),
        ]),
        const SizedBox(height: 10),
        if (searching)
          Text('Searching all $what', style: const TextStyle(fontSize: 13, color: AppTheme.muted))
        else
          SegmentedButton<String>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
            segments: [
              for (final (value, label, count) in tabs)
                ButtonSegment(value: value, label: FittedBox(child: Text('$label $count', maxLines: 1))),
            ],
            selected: {tab},
            onSelectionChanged: (v) => onTab(v.first),
          ),
        if (chosen.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final group in groups)
              if (chosen[group.key] != null)
                InputChip(
                  label: Text(labels[group.key] ?? group.options[chosen[group.key]] ?? chosen[group.key]!),
                  deleteIcon: const Icon(Icons.close, size: 16),
                  deleteButtonTooltipMessage: 'Remove filter',
                  onPressed: () => onFilter(group.key, null),
                  onDeleted: () => onFilter(group.key, null),
                ),
          ]),
        ],
      ]),
    );
  }
}

class _FilterSheet extends StatefulWidget {
  final List<FilterGroup> groups;
  final Map<String, String> chosen;
  final Future<void> Function(String key, String? value) onFilter;
  const _FilterSheet({required this.groups, required this.chosen, required this.onFilter});
  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  Future<void> _pick(String key, String value) async {
    await widget.onFilter(key, widget.chosen[key] == value ? null : value);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final group in widget.groups) ...[
          Text(group.title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final MapEntry(key: value, value: label) in group.options.entries)
              ChoiceChip(
                label: Text(label, style: TextStyle(color: widget.chosen[group.key] == value ? Colors.white : AppTheme.inkSecondary)),
                selected: widget.chosen[group.key] == value,
                onSelected: (_) => _pick(group.key, value),
              ),
          ]),
          const SizedBox(height: 18),
        ],
        ElevatedButton(onPressed: () => Navigator.pop(context), child: const Text('Show results')),
      ]),
    );
  }
}

/// An empty list: says whether the search and filters caused it, and clears them.
class NothingFound extends StatelessWidget {
  final bool narrowed;
  final String empty;
  final VoidCallback onClear;
  const NothingFound({super.key, required this.narrowed, required this.empty, required this.onClear});

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(narrowed ? 'Nothing matches your search and filters.' : empty,
                textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)),
            if (narrowed) TextButton(onPressed: onClear, child: const Text('Clear filters')),
          ]),
        ),
      );
}
