/// A Malaysian mobile number as typed after +60, without the leading 0
/// (12 345 6789, or 11 2345 6789 for 011 numbers); null when it is not one.
String? malaysianMobile(String typed) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('0')) digits = digits.substring(1);
  return RegExp(r'^1\d{8,9}$').hasMatch(digits) ? digits : null;
}
