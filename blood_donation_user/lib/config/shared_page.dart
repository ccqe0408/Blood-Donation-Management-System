/// Remembers the event or appeal somebody opened from a shared link while
/// they still have to sign in, register or fill in their details, and takes
/// them there once they are in, rather than to the home page.
class SharedPage {
  String? _waiting;

  static final _page = RegExp(r'^/(events|emergency)/[^/]+$');

  /// Where to go from [path], given that the sign-in rules say [to] (null to
  /// stay). [ready] is whether the donor may use the app already, and [shown]
  /// the page on screen now.
  ///
  /// The page is forgotten only when the donor leaves it: the session often
  /// changes twice in a row, and the second time would otherwise undo the first.
  String? redirect(String path, String? to, {required bool ready, required String shown}) {
    if (!ready) {
      if (_page.hasMatch(path)) _waiting = path;
      return to;
    }
    if (to == null && shown == _waiting && path != _waiting) _waiting = null;
    return _waiting != null && (to ?? path) == '/home' ? _waiting : to;
  }
}
