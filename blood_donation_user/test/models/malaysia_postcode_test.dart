import 'package:blood_donation_user/models/malaysia_postcode.dart';
import 'package:blood_donation_user/shared/malaysian_mobile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a postcode gives its state', () {
    expect(MalaysiaPostcode.stateOf('81310'), 'Johor'); // UTM Skudai
    expect(MalaysiaPostcode.stateOf('50603'), 'Kuala Lumpur');
    expect(MalaysiaPostcode.stateOf('47500'), 'Selangor');
    expect(MalaysiaPostcode.stateOf('10000'), 'Penang');
    expect(MalaysiaPostcode.stateOf('01000'), 'Perlis');
    expect(MalaysiaPostcode.stateOf('88000'), 'Sabah');
    expect(MalaysiaPostcode.stateOf('93050'), 'Sarawak');
    expect(MalaysiaPostcode.stateOf('62502'), 'Putrajaya');
  });

  test('Pahang hill resorts inside other ranges are found first', () {
    expect(MalaysiaPostcode.stateOf('39000'), 'Pahang'); // Cameron Highlands
    expect(MalaysiaPostcode.stateOf('69000'), 'Pahang'); // Genting Highlands
  });

  test('a shared, unknown or incomplete postcode leaves the state alone', () {
    expect(MalaysiaPostcode.stateOf('68100'), isNull);
    expect(MalaysiaPostcode.stateOf('99999'), isNull);
    expect(MalaysiaPostcode.stateOf('8131'), isNull);
  });

  test("an event's state comes from its address, postcode first", () {
    // The street is named after another state; the postcode settles it.
    expect(MalaysiaPostcode.stateOfAddress('Jalan Pahang, 53000 Kuala Lumpur'), 'Kuala Lumpur');
    expect(MalaysiaPostcode.stateOfAddress('Jalan Johor, 75000 Melaka'), 'Melaka');
    expect(MalaysiaPostcode.stateOfAddress('Universiti Teknologi Malaysia, 81310 Skudai, Johor'), 'Johor');
    // No postcode: a named state, then a well-known town.
    expect(MalaysiaPostcode.stateOfAddress('Dewan Besar, Ipoh, Perak'), 'Perak');
    expect(MalaysiaPostcode.stateOfAddress('Sunway Pyramid, Subang'), 'Selangor');
    // A phone number or year is not a postcode, and nothing known means null.
    expect(MalaysiaPostcode.stateOfAddress('Lot 123456, Somewhere'), isNull);
  });

  test('a Malaysian mobile number, with or without its leading 0', () {
    expect(malaysianMobile('0123456789'), '123456789');
    expect(malaysianMobile('12-345 6789'), '123456789');
    expect(malaysianMobile('1123456789'), '1123456789');
    expect(malaysianMobile('0312345678'), isNull); // a landline
    expect(malaysianMobile('12345'), isNull);
  });
}
