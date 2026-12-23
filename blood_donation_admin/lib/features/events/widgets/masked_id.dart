import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../auth/bloc/auth_bloc.dart';
import '../../auth/bloc/auth_state.dart';

/// "IC: ******-**-5678" with an eye to show the full number while staff
/// check it against the card, and hide it again. Showing it is kept in the
/// activity log, as in the web console.
class MaskedId extends StatefulWidget {
  final UserModel donor;
  const MaskedId(this.donor, {super.key});

  @override
  State<MaskedId> createState() => _MaskedIdState();
}

class _MaskedIdState extends State<MaskedId> {
  bool _shown = false;
  bool _noted = false;

  void _toggle() {
    setState(() => _shown = !_shown);
    final auth = context.read<AuthBloc>().state;
    if (_shown && !_noted && auth is AuthAuthenticated) {
      _noted = true;
      context.read<UserRepository>().noteIdViewed(widget.donor, auth.userId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.donor.icPassport;
    final label = widget.donor.idType == 'passport' ? 'Passport' : 'IC';
    if (id.isEmpty) return Text('$label: N/A');
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Flexible(child: Text('$label: ${_shown ? DonorIdentity.format(id) : DonorIdentity.mask(id)}')),
      IconButton(
        iconSize: 20,
        tooltip: _shown ? 'Hide number' : 'Show full number',
        icon: Icon(_shown ? Icons.visibility_off_outlined : Icons.visibility_outlined),
        onPressed: _toggle,
      ),
    ]);
  }
}
