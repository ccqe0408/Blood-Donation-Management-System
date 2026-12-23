import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';

/// "Emergency · APL-2026-0012" on a dark ground, the number counted over every
/// appeal as in the web console. The type alone until the number is known.
class AppealNumber extends StatefulWidget {
  final AppealModel appeal;
  const AppealNumber({super.key, required this.appeal});
  @override
  State<AppealNumber> createState() => _AppealNumberState();
}

class _AppealNumberState extends State<AppealNumber> {
  late final _all = context.read<AppealRepository>().appealsStream();

  @override
  Widget build(BuildContext context) => StreamBuilder<List<AppealModel>>(
        stream: _all,
        builder: (context, snap) {
          final number = sequenceNumbers((snap.data ?? const []).map((a) => (id: a.id, createdAt: a.createdAt)), 'APL')[widget.appeal.id];
          return Text([widget.appeal.typeLabel, if (number != null) number].join(' · '), style: const TextStyle(fontSize: 13, color: AppTheme.nightMuted));
        },
      );
}
