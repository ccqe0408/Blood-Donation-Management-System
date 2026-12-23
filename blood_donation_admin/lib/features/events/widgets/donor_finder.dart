import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../config/errors.dart';
import '../../../config/theme.dart';
import '../../../models/models.dart';
import '../../../repositories/repositories.dart';
import '../../../shared/cplus.dart';
import 'scanner_page.dart';

/// Finds a donor by Blood No, IC/passport or their QR code, and hands the
/// donor to [onFound]. Used wherever staff on site pick a donor.
class DonorFinder extends StatefulWidget {
  final ValueChanged<UserModel> onFound;
  /// Off beside a camera that is already on.
  final bool withScanButton;
  const DonorFinder({super.key, required this.onFound, this.withScanButton = true});

  @override
  State<DonorFinder> createState() => DonorFinderState();
}

class DonorFinderState extends State<DonorFinder> {
  final _searchController = TextEditingController();
  bool _searching = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _say(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: AppTheme.error));

  /// Runs [look] and passes on who it found. "Not found" is only said when the
  /// server answered; with no connection that is what staff are told.
  Future<void> _find(Future<List<UserModel>> Function() look, {required String notFound}) async {
    if (_searching) return;
    setState(() => _searching = true);
    try {
      final found = await look();
      if (!mounted) return;
      if (found.isEmpty) return _say(notFound);
      final donor = found.length == 1 ? found.single : await _choose(found);
      if (donor == null || !mounted) return;
      _searchController.clear();
      FocusScope.of(context).unfocus();
      widget.onFound(donor);
    } catch (e) {
      if (mounted) _say(friendlyError(e));
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  /// Several people share the number: staff pick the one whose name and IC are
  /// on the card in front of them.
  Future<UserModel?> _choose(List<UserModel> found) => showDialog<UserModel>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${found.length} donors have this number'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(shrinkWrap: true, children: [
              const Text("Pick the one whose name and IC match the donor's identity card."),
              const SizedBox(height: 8),
              for (final d in found)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: BloodTypeTag(d.bloodType.isEmpty ? '?' : d.bloodType),
                  title: Text(d.fullName),
                  subtitle: Text('${d.bloodNo ?? 'No Blood No'}\n${DonorIdentity.mask(d.icPassport)}'),
                  onTap: () => Navigator.pop(ctx, d),
                ),
            ]),
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel'))],
        ),
      );

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    final users = context.read<UserRepository>();
    await _find(() => users.findDonors(query), notFound: 'Donor not found. Check the number.');
  }

  Future<void> _scan() async {
    final raw = await scanDonorQr(context);
    if (raw != null && mounted) await read(raw);
  }

  /// Looks up the donor a scanned code belongs to.
  Future<void> read(String raw) async {
    final users = context.read<UserRepository>();
    final qr = DonorQr.read(raw, DateTime.now());
    if (qr.userId == null) return _say(qr.problem!);
    await _find(() async {
      final donor = await users.getUserById(qr.userId!);
      return donor == null ? const [] : [donor];
    }, notFound: 'This QR code belongs to an account that no longer exists.');
  }

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Expanded(child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        decoration: const InputDecoration(labelText: 'Enter number', hintText: 'Blood No, IC or passport', prefixIcon: Icon(Icons.search)),
        onSubmitted: (_) => _search(),
      )),
      const SizedBox(width: 8),
      IconButton.outlined(
        onPressed: _searching ? null : _search,
        tooltip: 'Find donor',
        icon: _searching
            ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.search),
      ),
      if (widget.withScanButton) ...[
        const SizedBox(width: 8),
        IconButton.filled(
          onPressed: _searching ? null : _scan,
          icon: const Icon(Icons.qr_code_scanner),
          tooltip: 'Scan donor QR code',
          style: IconButton.styleFrom(backgroundColor: AppTheme.brand, foregroundColor: Colors.white),
        ),
      ],
    ]);
  }
}
