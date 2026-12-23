import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ms.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
      : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
    delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ms')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Blood Donation'**
  String get appTitle;

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @events.
  ///
  /// In en, this message translates to:
  /// **'Events'**
  String get events;

  /// No description provided for @emergency.
  ///
  /// In en, this message translates to:
  /// **'Appeals'**
  String get emergency;

  /// No description provided for @profile.
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get profile;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Sign in'**
  String get login;

  /// No description provided for @register.
  ///
  /// In en, this message translates to:
  /// **'Register'**
  String get register;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @fullName.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullName;

  /// No description provided for @icPassport.
  ///
  /// In en, this message translates to:
  /// **'IC / Passport Number'**
  String get icPassport;

  /// No description provided for @identityCard.
  ///
  /// In en, this message translates to:
  /// **'Identity Card'**
  String get identityCard;

  /// No description provided for @passport.
  ///
  /// In en, this message translates to:
  /// **'Passport'**
  String get passport;

  /// No description provided for @icNumber.
  ///
  /// In en, this message translates to:
  /// **'IC Number'**
  String get icNumber;

  /// No description provided for @passportNumber.
  ///
  /// In en, this message translates to:
  /// **'Passport Number'**
  String get passportNumber;

  /// No description provided for @selectCountry.
  ///
  /// In en, this message translates to:
  /// **'Select Country'**
  String get selectCountry;

  /// No description provided for @searchCountry.
  ///
  /// In en, this message translates to:
  /// **'Search country...'**
  String get searchCountry;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @forgotPasswordMessage.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address and we will send you a link to reset your password.'**
  String get forgotPasswordMessage;

  /// No description provided for @resetLinkSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset link has been sent to your email.'**
  String get resetLinkSent;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @dateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Date of Birth'**
  String get dateOfBirth;

  /// No description provided for @bloodType.
  ///
  /// In en, this message translates to:
  /// **'Blood Type'**
  String get bloodType;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @addressLine1.
  ///
  /// In en, this message translates to:
  /// **'Address Line 1'**
  String get addressLine1;

  /// No description provided for @addressLine2.
  ///
  /// In en, this message translates to:
  /// **'Address Line 2'**
  String get addressLine2;

  /// No description provided for @postcode.
  ///
  /// In en, this message translates to:
  /// **'Postcode'**
  String get postcode;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @state.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get state;

  /// No description provided for @mobile.
  ///
  /// In en, this message translates to:
  /// **'Mobile Number'**
  String get mobile;

  /// No description provided for @race.
  ///
  /// In en, this message translates to:
  /// **'Race'**
  String get race;

  /// No description provided for @completeProfile.
  ///
  /// In en, this message translates to:
  /// **'Complete Your Profile'**
  String get completeProfile;

  /// No description provided for @completeProfileMessage.
  ///
  /// In en, this message translates to:
  /// **'Please fill in your details to complete your profile.'**
  String get completeProfileMessage;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @book.
  ///
  /// In en, this message translates to:
  /// **'Book Now'**
  String get book;

  /// No description provided for @booked.
  ///
  /// In en, this message translates to:
  /// **'Booked'**
  String get booked;

  /// No description provided for @eventDetails.
  ///
  /// In en, this message translates to:
  /// **'Event Details'**
  String get eventDetails;

  /// No description provided for @organizer.
  ///
  /// In en, this message translates to:
  /// **'Organizer'**
  String get organizer;

  /// No description provided for @spotsLeft.
  ///
  /// In en, this message translates to:
  /// **'{count} spots left'**
  String spotsLeft(int count);

  /// No description provided for @full.
  ///
  /// In en, this message translates to:
  /// **'Full'**
  String get full;

  /// No description provided for @emergencyBloodRequest.
  ///
  /// In en, this message translates to:
  /// **'Blood Appeal'**
  String get emergencyBloodRequest;

  /// No description provided for @cannotOpenLink.
  ///
  /// In en, this message translates to:
  /// **'Could not open this on this phone.'**
  String get cannotOpenLink;

  /// No description provided for @shareEventText.
  ///
  /// In en, this message translates to:
  /// **'Join me to donate blood! 🩸\n{name}\n{when}\n{place}\nDirections: {link}\nOpen in the app: {app}'**
  String shareEventText(
      String name, String when, String place, String link, String app);

  /// No description provided for @shareAppealText.
  ///
  /// In en, this message translates to:
  /// **'Urgent: {hospital} needs {bloodType} blood before {deadline}. Donors with {donorTypes} can help. Please share. 🩸\nDirections: {link}\nOpen in the app: {app}'**
  String shareAppealText(String hospital, String bloodType, String deadline,
      String donorTypes, String link, String app);

  /// No description provided for @calendarEventDetails.
  ///
  /// In en, this message translates to:
  /// **'Blood donation organised by {organizer}. Sleep well the night before, eat before you go, and bring your IC or passport.'**
  String calendarEventDetails(String organizer);

  /// No description provided for @cannotOpenMaps.
  ///
  /// In en, this message translates to:
  /// **'Could not open a maps app on this phone.'**
  String get cannotOpenMaps;

  /// No description provided for @matchesYourBlood.
  ///
  /// In en, this message translates to:
  /// **'Matches your blood type'**
  String get matchesYourBlood;

  /// No description provided for @donationHistory.
  ///
  /// In en, this message translates to:
  /// **'Donation History'**
  String get donationHistory;

  /// No description provided for @donationDate.
  ///
  /// In en, this message translates to:
  /// **'Donation Date'**
  String get donationDate;

  /// No description provided for @noDonations.
  ///
  /// In en, this message translates to:
  /// **'No donation records yet'**
  String get noDonations;

  /// No description provided for @myBookings.
  ///
  /// In en, this message translates to:
  /// **'My Bookings'**
  String get myBookings;

  /// No description provided for @myQrCode.
  ///
  /// In en, this message translates to:
  /// **'My QR Code'**
  String get myQrCode;

  /// No description provided for @showToAdmin.
  ///
  /// In en, this message translates to:
  /// **'Show this to the organizer'**
  String get showToAdmin;

  /// No description provided for @donationTips.
  ///
  /// In en, this message translates to:
  /// **'Donation Tips'**
  String get donationTips;

  /// No description provided for @beforeDonation.
  ///
  /// In en, this message translates to:
  /// **'Before Donation'**
  String get beforeDonation;

  /// No description provided for @duringDonation.
  ///
  /// In en, this message translates to:
  /// **'During Donation'**
  String get duringDonation;

  /// No description provided for @afterDonation.
  ///
  /// In en, this message translates to:
  /// **'After Donation'**
  String get afterDonation;

  /// No description provided for @mustDo.
  ///
  /// In en, this message translates to:
  /// **'Must Do'**
  String get mustDo;

  /// No description provided for @dontDo.
  ///
  /// In en, this message translates to:
  /// **'Don\'t Do'**
  String get dontDo;

  /// No description provided for @notifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get notifications;

  /// No description provided for @noNotifications.
  ///
  /// In en, this message translates to:
  /// **'No notifications yet'**
  String get noNotifications;

  /// No description provided for @markAllRead.
  ///
  /// In en, this message translates to:
  /// **'Mark All Read'**
  String get markAllRead;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @malay.
  ///
  /// In en, this message translates to:
  /// **'Bahasa Melayu'**
  String get malay;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Sign out'**
  String get logout;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back, {name}'**
  String welcomeBack(String name);

  /// No description provided for @urgentBloodNeeded.
  ///
  /// In en, this message translates to:
  /// **'{bloodType} Blood Needed'**
  String urgentBloodNeeded(String bloodType);

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get noAccount;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// No description provided for @registerNow.
  ///
  /// In en, this message translates to:
  /// **'Register Now'**
  String get registerNow;

  /// No description provided for @cancelBooking.
  ///
  /// In en, this message translates to:
  /// **'Cancel Booking'**
  String get cancelBooking;

  /// No description provided for @cancelBookingConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to cancel this booking?'**
  String get cancelBookingConfirm;

  /// No description provided for @cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelled;

  /// No description provided for @upcoming.
  ///
  /// In en, this message translates to:
  /// **'Upcoming'**
  String get upcoming;

  /// No description provided for @past.
  ///
  /// In en, this message translates to:
  /// **'Past'**
  String get past;

  /// No description provided for @noUpcomingBookings.
  ///
  /// In en, this message translates to:
  /// **'No upcoming bookings or pledges'**
  String get noUpcomingBookings;

  /// No description provided for @noPastBookings.
  ///
  /// In en, this message translates to:
  /// **'No past bookings or pledges'**
  String get noPastBookings;

  /// No description provided for @editProfile.
  ///
  /// In en, this message translates to:
  /// **'Edit Profile'**
  String get editProfile;

  /// No description provided for @profileUpdated.
  ///
  /// In en, this message translates to:
  /// **'Profile updated successfully'**
  String get profileUpdated;

  /// No description provided for @selectDateOfBirth.
  ///
  /// In en, this message translates to:
  /// **'Select date of birth'**
  String get selectDateOfBirth;

  /// No description provided for @tapToSelect.
  ///
  /// In en, this message translates to:
  /// **'Tap to select'**
  String get tapToSelect;

  /// No description provided for @wholeBlood.
  ///
  /// In en, this message translates to:
  /// **'Whole Blood'**
  String get wholeBlood;

  /// No description provided for @componentDonation.
  ///
  /// In en, this message translates to:
  /// **'Component Donation'**
  String get componentDonation;

  /// No description provided for @nextEligibleDate.
  ///
  /// In en, this message translates to:
  /// **'Next eligible date'**
  String get nextEligibleDate;

  /// No description provided for @searchEvents.
  ///
  /// In en, this message translates to:
  /// **'Search events...'**
  String get searchEvents;

  /// No description provided for @filter.
  ///
  /// In en, this message translates to:
  /// **'Filter'**
  String get filter;

  /// No description provided for @eligibleToDonate.
  ///
  /// In en, this message translates to:
  /// **'Eligible to donate'**
  String get eligibleToDonate;

  /// No description provided for @recoveryPeriod.
  ///
  /// In en, this message translates to:
  /// **'Recovery period'**
  String get recoveryPeriod;

  /// No description provided for @eventAvailable.
  ///
  /// In en, this message translates to:
  /// **'Event available'**
  String get eventAvailable;

  /// No description provided for @alreadyBooked.
  ///
  /// In en, this message translates to:
  /// **'Already Booked'**
  String get alreadyBooked;

  /// No description provided for @viewMyBookings.
  ///
  /// In en, this message translates to:
  /// **'View My Bookings'**
  String get viewMyBookings;

  /// No description provided for @clearFilter.
  ///
  /// In en, this message translates to:
  /// **'Clear Filter'**
  String get clearFilter;

  /// No description provided for @selectDate.
  ///
  /// In en, this message translates to:
  /// **'Select a date to filter events'**
  String get selectDate;

  /// No description provided for @compatibleDonors.
  ///
  /// In en, this message translates to:
  /// **'Compatible Donors'**
  String get compatibleDonors;

  /// No description provided for @appGuide.
  ///
  /// In en, this message translates to:
  /// **'App Guide'**
  String get appGuide;

  /// No description provided for @guideRegisterTitle.
  ///
  /// In en, this message translates to:
  /// **'How to Register?'**
  String get guideRegisterTitle;

  /// No description provided for @guideRegisterStep1.
  ///
  /// In en, this message translates to:
  /// **'Tap \"Register Now\" on the sign-in screen and enter your email and password.'**
  String get guideRegisterStep1;

  /// No description provided for @guideRegisterStep2.
  ///
  /// In en, this message translates to:
  /// **'Fill in your personal details: full name, IC/Passport, blood type, and contact info.'**
  String get guideRegisterStep2;

  /// No description provided for @guideRegisterStep3.
  ///
  /// In en, this message translates to:
  /// **'Allow location access so we can recommend nearby blood donation events.'**
  String get guideRegisterStep3;

  /// No description provided for @guideRegisterStep4.
  ///
  /// In en, this message translates to:
  /// **'You\'re all set! You can now browse events and start donating.'**
  String get guideRegisterStep4;

  /// No description provided for @guideBookTitle.
  ///
  /// In en, this message translates to:
  /// **'How to Book an Appointment?'**
  String get guideBookTitle;

  /// No description provided for @guideBookStep1.
  ///
  /// In en, this message translates to:
  /// **'Go to the Events tab to see all upcoming blood donation events.'**
  String get guideBookStep1;

  /// No description provided for @guideBookStep2.
  ///
  /// In en, this message translates to:
  /// **'Tap on an event to see its details — date, time, location, and available spots.'**
  String get guideBookStep2;

  /// No description provided for @guideBookStep3.
  ///
  /// In en, this message translates to:
  /// **'Tap \"Book Now\" to reserve your slot. You\'ll receive a confirmation.'**
  String get guideBookStep3;

  /// No description provided for @guideBookStep4.
  ///
  /// In en, this message translates to:
  /// **'On the day, show your QR code (from Home or Profile) to the event organizer.'**
  String get guideBookStep4;

  /// No description provided for @guideEmergencyTitle.
  ///
  /// In en, this message translates to:
  /// **'How Do Blood Appeals Work?'**
  String get guideEmergencyTitle;

  /// No description provided for @guideEmergencyStep1.
  ///
  /// In en, this message translates to:
  /// **'When a blood bank runs short of a blood type, it raises an appeal.'**
  String get guideEmergencyStep1;

  /// No description provided for @guideEmergencyStep2.
  ///
  /// In en, this message translates to:
  /// **'If your blood type can help and you live nearby, you get a notification.'**
  String get guideEmergencyStep2;

  /// No description provided for @guideEmergencyStep3.
  ///
  /// In en, this message translates to:
  /// **'Open the appeal in the Appeals tab, tap \"I\'ll donate\" and pick the day you will go.'**
  String get guideEmergencyStep3;

  /// No description provided for @guideEmergencyStep4.
  ///
  /// In en, this message translates to:
  /// **'Go to the blood bank with your IC. Your donation counts towards the appeal.'**
  String get guideEmergencyStep4;

  /// No description provided for @guideQrTitle.
  ///
  /// In en, this message translates to:
  /// **'How to Use My QR Code?'**
  String get guideQrTitle;

  /// No description provided for @guideQrStep1.
  ///
  /// In en, this message translates to:
  /// **'Your unique QR code can be found on the Home page or in your Profile.'**
  String get guideQrStep1;

  /// No description provided for @guideQrStep2.
  ///
  /// In en, this message translates to:
  /// **'Show this QR code to the event organizer when you arrive for your donation.'**
  String get guideQrStep2;

  /// No description provided for @guideQrStep3.
  ///
  /// In en, this message translates to:
  /// **'The organizer will scan it to verify your identity and record your donation.'**
  String get guideQrStep3;

  /// No description provided for @guideNotifTitle.
  ///
  /// In en, this message translates to:
  /// **'How Do Notifications Work?'**
  String get guideNotifTitle;

  /// No description provided for @guideNotifStep1.
  ///
  /// In en, this message translates to:
  /// **'You\'ll receive notifications for new events near you and for blood appeals.'**
  String get guideNotifStep1;

  /// No description provided for @guideNotifStep2.
  ///
  /// In en, this message translates to:
  /// **'Tap a notification to open the event or appeal directly.'**
  String get guideNotifStep2;

  /// No description provided for @guideNotifStep3.
  ///
  /// In en, this message translates to:
  /// **'Use \"Mark All Read\" to clear your unread notification badge.'**
  String get guideNotifStep3;

  /// No description provided for @stateFilter.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get stateFilter;

  /// No description provided for @allStates.
  ///
  /// In en, this message translates to:
  /// **'All States'**
  String get allStates;

  /// No description provided for @eventsMap.
  ///
  /// In en, this message translates to:
  /// **'Events Map'**
  String get eventsMap;

  /// No description provided for @errEmailOrPassword.
  ///
  /// In en, this message translates to:
  /// **'Email or password incorrect'**
  String get errEmailOrPassword;

  /// No description provided for @errAccountDisabled.
  ///
  /// In en, this message translates to:
  /// **'This account has been disabled.'**
  String get errAccountDisabled;

  /// No description provided for @errTooManyAttempts.
  ///
  /// In en, this message translates to:
  /// **'Too many failed attempts. Please try again later.'**
  String get errTooManyAttempts;

  /// No description provided for @errNetwork.
  ///
  /// In en, this message translates to:
  /// **'No connection. Check your internet and try again.'**
  String get errNetwork;

  /// No description provided for @errEmailInUse.
  ///
  /// In en, this message translates to:
  /// **'This email is already registered. Try signing in instead.'**
  String get errEmailInUse;

  /// No description provided for @errInvalidEmail.
  ///
  /// In en, this message translates to:
  /// **'That email address is not in the right format.'**
  String get errInvalidEmail;

  /// No description provided for @errWeakPassword.
  ///
  /// In en, this message translates to:
  /// **'Password is too weak. Use at least 8 characters, with a letter and a number.'**
  String get errWeakPassword;

  /// No description provided for @errRegistration.
  ///
  /// In en, this message translates to:
  /// **'Registration failed. Please check your details and try again.'**
  String get errRegistration;

  /// No description provided for @qrRefreshes.
  ///
  /// In en, this message translates to:
  /// **'This code changes every 30 seconds, so please show it from the app rather than a screenshot.'**
  String get qrRefreshes;

  /// No description provided for @errIdentityTaken.
  ///
  /// In en, this message translates to:
  /// **'An account with this IC or passport number already exists. Sign in to it instead, or use Forgot Password if you no longer remember the password.'**
  String get errIdentityTaken;

  /// No description provided for @registrationFailed.
  ///
  /// In en, this message translates to:
  /// **'Registration Failed'**
  String get registrationFailed;

  /// No description provided for @personalInfo.
  ///
  /// In en, this message translates to:
  /// **'Personal Info'**
  String get personalInfo;

  /// No description provided for @account.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get account;

  /// No description provided for @icMustBe12.
  ///
  /// In en, this message translates to:
  /// **'IC must be exactly 12 digits'**
  String get icMustBe12;

  /// No description provided for @mobileInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter a Malaysian mobile number, e.g. 12 345 6789'**
  String get mobileInvalid;

  /// No description provided for @passwordRule.
  ///
  /// In en, this message translates to:
  /// **'At least 8 characters, with a letter and a number'**
  String get passwordRule;

  /// No description provided for @verifyEmailTitle.
  ///
  /// In en, this message translates to:
  /// **'Verify your email'**
  String get verifyEmailTitle;

  /// No description provided for @verifyEmailBody.
  ///
  /// In en, this message translates to:
  /// **'We sent a link to {email}. Open it so you can reset your password if you ever forget it.'**
  String verifyEmailBody(String email);

  /// No description provided for @resendEmail.
  ///
  /// In en, this message translates to:
  /// **'Resend'**
  String get resendEmail;

  /// No description provided for @iHaveVerified.
  ///
  /// In en, this message translates to:
  /// **'I\'ve verified'**
  String get iHaveVerified;

  /// No description provided for @verificationSent.
  ///
  /// In en, this message translates to:
  /// **'Verification email sent to {email}. Check your spam folder too.'**
  String verificationSent(String email);

  /// No description provided for @notVerifiedYet.
  ///
  /// In en, this message translates to:
  /// **'Not verified yet. Open the link in the email, then try again.'**
  String get notVerifiedYet;

  /// No description provided for @privacyNotice.
  ///
  /// In en, this message translates to:
  /// **'Privacy notice'**
  String get privacyNotice;

  /// No description provided for @privacyAgree.
  ///
  /// In en, this message translates to:
  /// **'I have read the privacy notice and agree to the blood bank using my personal data, including my health details, as it describes.'**
  String get privacyAgree;

  /// No description provided for @privacyAgreeRequired.
  ///
  /// In en, this message translates to:
  /// **'You need to agree to the privacy notice to register.'**
  String get privacyAgreeRequired;

  /// No description provided for @readPrivacyNotice.
  ///
  /// In en, this message translates to:
  /// **'Read the privacy notice'**
  String get readPrivacyNotice;

  /// No description provided for @privacyPleaseAgree.
  ///
  /// In en, this message translates to:
  /// **'Please read our privacy notice and agree to it to keep using the app.'**
  String get privacyPleaseAgree;

  /// No description provided for @privacyAccept.
  ///
  /// In en, this message translates to:
  /// **'Agree and continue'**
  String get privacyAccept;

  /// No description provided for @privacyDecline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get privacyDecline;

  /// No description provided for @privacyDeclineMessage.
  ///
  /// In en, this message translates to:
  /// **'Without your consent we cannot keep your donor account in use. You will be signed out. You can agree the next time you sign in, or delete your account from Profile.'**
  String get privacyDeclineMessage;

  /// No description provided for @privacyVersion.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String privacyVersion(String version);

  /// No description provided for @donationReminders.
  ///
  /// In en, this message translates to:
  /// **'Donation reminders'**
  String get donationReminders;

  /// No description provided for @donationRemindersDesc.
  ///
  /// In en, this message translates to:
  /// **'The night before and 2 hours before a booked event, the night before and the morning of a day you pledged, and the day you can donate again'**
  String get donationRemindersDesc;

  /// No description provided for @reminderNightBeforeTitle.
  ///
  /// In en, this message translates to:
  /// **'You are donating blood tomorrow'**
  String get reminderNightBeforeTitle;

  /// No description provided for @reminderNightBeforeBody.
  ///
  /// In en, this message translates to:
  /// **'{time} at {place}. Sleep well tonight, and eat a proper meal and drink plenty of water before you come.'**
  String reminderNightBeforeBody(String time, String place);

  /// No description provided for @reminderStartingSoonTitle.
  ///
  /// In en, this message translates to:
  /// **'Your blood donation is at {time}'**
  String reminderStartingSoonTitle(String time);

  /// No description provided for @reminderStartingSoonBody.
  ///
  /// In en, this message translates to:
  /// **'{event} · {place}. Bring your IC or passport.'**
  String reminderStartingSoonBody(String event, String place);

  /// No description provided for @reminderPledgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Today you pledged to donate for the {bloodType} appeal'**
  String reminderPledgeTitle(String bloodType);

  /// No description provided for @reminderPledgeBody.
  ///
  /// In en, this message translates to:
  /// **'{hospital} is expecting you. Bring your IC or passport, and eat before you go.'**
  String reminderPledgeBody(String hospital);

  /// No description provided for @pledgedCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 donor has pledged} other{{count} donors have pledged}}'**
  String pledgedCount(int count);

  /// No description provided for @reminderEligibleTitle.
  ///
  /// In en, this message translates to:
  /// **'You can donate blood again'**
  String get reminderEligibleTitle;

  /// No description provided for @reminderEligibleBody.
  ///
  /// In en, this message translates to:
  /// **'Your recovery period is over. Find a blood donation event near you.'**
  String get reminderEligibleBody;

  /// No description provided for @icBadDate.
  ///
  /// In en, this message translates to:
  /// **'The first 6 digits of an IC are the date of birth (YYMMDD). Check the number.'**
  String get icBadDate;

  /// No description provided for @dobFromIc.
  ///
  /// In en, this message translates to:
  /// **'Taken from your IC number'**
  String get dobFromIc;

  /// No description provided for @required.
  ///
  /// In en, this message translates to:
  /// **'Required'**
  String get required;

  /// No description provided for @donationDetail.
  ///
  /// In en, this message translates to:
  /// **'Donation Detail'**
  String get donationDetail;

  /// No description provided for @donationNotFound.
  ///
  /// In en, this message translates to:
  /// **'Donation record not found'**
  String get donationNotFound;

  /// No description provided for @donationCancelledTitle.
  ///
  /// In en, this message translates to:
  /// **'Donation Cancelled'**
  String get donationCancelledTitle;

  /// No description provided for @donationCancelledByAdmin.
  ///
  /// In en, this message translates to:
  /// **'The blood bank cancelled this donation record.'**
  String get donationCancelledByAdmin;

  /// No description provided for @donationInformation.
  ///
  /// In en, this message translates to:
  /// **'Donation Information'**
  String get donationInformation;

  /// No description provided for @donationTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Donation Type'**
  String get donationTypeLabel;

  /// No description provided for @eventInformation.
  ///
  /// In en, this message translates to:
  /// **'Event Information'**
  String get eventInformation;

  /// No description provided for @noEmergencyRequests.
  ///
  /// In en, this message translates to:
  /// **'No blood appeals right now. You will be notified when a blood bank needs your blood type.'**
  String get noEmergencyRequests;

  /// No description provided for @bloodTypeIncompatible.
  ///
  /// In en, this message translates to:
  /// **'Your blood type ({bloodType}) cannot be given for this appeal.'**
  String bloodTypeIncompatible(String bloodType);

  /// No description provided for @respondedMessage.
  ///
  /// In en, this message translates to:
  /// **'Thank you! You pledged to donate on {date}.'**
  String respondedMessage(String date);

  /// No description provided for @canYouDonate.
  ///
  /// In en, this message translates to:
  /// **'Can you donate? Pick the day you will go to the blood bank.'**
  String get canYouDonate;

  /// No description provided for @iCanDonate.
  ///
  /// In en, this message translates to:
  /// **'I\'ll donate'**
  String get iCanDonate;

  /// No description provided for @iCanNoLongerDonate.
  ///
  /// In en, this message translates to:
  /// **'I can no longer go'**
  String get iCanNoLongerDonate;

  /// No description provided for @noUpcomingEvents.
  ///
  /// In en, this message translates to:
  /// **'No upcoming events'**
  String get noUpcomingEvents;

  /// No description provided for @youCanDonateNow.
  ///
  /// In en, this message translates to:
  /// **'You can donate now'**
  String get youCanDonateNow;

  /// No description provided for @nextDonationFrom.
  ///
  /// In en, this message translates to:
  /// **'Next donation from'**
  String get nextDonationFrom;

  /// No description provided for @eligible.
  ///
  /// In en, this message translates to:
  /// **'Eligible'**
  String get eligible;

  /// No description provided for @deferredNextDonationFrom.
  ///
  /// In en, this message translates to:
  /// **'Deferred at your last visit - next donation from'**
  String get deferredNextDonationFrom;

  /// No description provided for @deferredLabel.
  ///
  /// In en, this message translates to:
  /// **'Deferred from donating'**
  String get deferredLabel;

  /// No description provided for @contactBloodBank.
  ///
  /// In en, this message translates to:
  /// **'Contact the blood bank'**
  String get contactBloodBank;

  /// No description provided for @donationsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 donation} other{{count} donations}}'**
  String donationsCount(int count);

  /// No description provided for @mlGiven.
  ///
  /// In en, this message translates to:
  /// **'{ml} ml given'**
  String mlGiven(int ml);

  /// No description provided for @today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get today;

  /// No description provided for @tomorrow.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow'**
  String get tomorrow;

  /// No description provided for @needBloodType.
  ///
  /// In en, this message translates to:
  /// **'Add your blood type to your profile first.'**
  String get needBloodType;

  /// No description provided for @tooYoung.
  ///
  /// In en, this message translates to:
  /// **'Donors must be at least {age} years old.'**
  String tooYoung(int age);

  /// No description provided for @tooOldFirstTime.
  ///
  /// In en, this message translates to:
  /// **'First-time donors must be {age} or younger. If you have given blood before, ask the blood bank to add that donation to your record.'**
  String tooOldFirstTime(int age);

  /// No description provided for @underweight.
  ///
  /// In en, this message translates to:
  /// **'Donors must weigh at least {kg} kg. Update your weight in your profile if it has changed.'**
  String underweight(int kg);

  /// No description provided for @weightKg.
  ///
  /// In en, this message translates to:
  /// **'Weight (kg)'**
  String get weightKg;

  /// No description provided for @weightInvalid.
  ///
  /// In en, this message translates to:
  /// **'Enter your weight in kg, between 30 and 250.'**
  String get weightInvalid;

  /// No description provided for @papersToBring.
  ///
  /// In en, this message translates to:
  /// **'Bring these on the day'**
  String get papersToBring;

  /// No description provided for @paperParentalConsent.
  ///
  /// In en, this message translates to:
  /// **'Written consent from your parent or guardian, as you are 17.'**
  String get paperParentalConsent;

  /// No description provided for @paperMedicalClearance.
  ///
  /// In en, this message translates to:
  /// **'Your yearly medical check-up results or a doctor\'s letter saying you are fit to donate, as you are over 60.'**
  String get paperMedicalClearance;

  /// No description provided for @papersCheckedOnSite.
  ///
  /// In en, this message translates to:
  /// **'Staff check them at the registration desk; without them you cannot donate.'**
  String get papersCheckedOnSite;

  /// No description provided for @papersWillBring.
  ///
  /// In en, this message translates to:
  /// **'I will bring them'**
  String get papersWillBring;

  /// No description provided for @tooOld.
  ///
  /// In en, this message translates to:
  /// **'Donors must be {age} or younger.'**
  String tooOld(int age);

  /// No description provided for @canDonateFrom.
  ///
  /// In en, this message translates to:
  /// **'You can donate again from {date}.'**
  String canDonateFrom(String date);

  /// No description provided for @deleteAccount.
  ///
  /// In en, this message translates to:
  /// **'Delete Account'**
  String get deleteAccount;

  /// No description provided for @deleteAccountQuestion.
  ///
  /// In en, this message translates to:
  /// **'Delete Account?'**
  String get deleteAccountQuestion;

  /// No description provided for @deleteAccountWarning.
  ///
  /// In en, this message translates to:
  /// **'This permanently deletes your profile and sign-in, and cancels your bookings and pledges. It cannot be undone. Any limit on when you may donate stays with your IC or passport, for your safety and the patients\'.'**
  String get deleteAccountWarning;

  /// No description provided for @enterPasswordToConfirm.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password to confirm.'**
  String get enterPasswordToConfirm;

  /// No description provided for @accountDeleted.
  ///
  /// In en, this message translates to:
  /// **'Your account has been deleted.'**
  String get accountDeleted;

  /// No description provided for @incorrectPassword.
  ///
  /// In en, this message translates to:
  /// **'Incorrect password.'**
  String get incorrectPassword;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @bloodTypeLocked.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the lab to confirm it. If it is wrong, contact the blood bank.'**
  String get bloodTypeLocked;

  /// No description provided for @bloodTypeConfirmedByBank.
  ///
  /// In en, this message translates to:
  /// **'Confirmed by the lab. If it is wrong, contact the blood bank.'**
  String get bloodTypeConfirmedByBank;

  /// No description provided for @confirmedByBloodBank.
  ///
  /// In en, this message translates to:
  /// **'Lab confirmed'**
  String get confirmedByBloodBank;

  /// No description provided for @tipHydrateTitle.
  ///
  /// In en, this message translates to:
  /// **'Stay Hydrated'**
  String get tipHydrateTitle;

  /// No description provided for @tipHydrateDesc.
  ///
  /// In en, this message translates to:
  /// **'Drink plenty of water before your donation — at least 2-3 glasses.'**
  String get tipHydrateDesc;

  /// No description provided for @tipEatTitle.
  ///
  /// In en, this message translates to:
  /// **'Eat Well'**
  String get tipEatTitle;

  /// No description provided for @tipEatDesc.
  ///
  /// In en, this message translates to:
  /// **'Have a healthy meal 2-3 hours before donating. Avoid fatty foods.'**
  String get tipEatDesc;

  /// No description provided for @tipSleepTitle.
  ///
  /// In en, this message translates to:
  /// **'Get Enough Sleep'**
  String get tipSleepTitle;

  /// No description provided for @tipSleepDesc.
  ///
  /// In en, this message translates to:
  /// **'Aim for 7-8 hours of sleep the night before.'**
  String get tipSleepDesc;

  /// No description provided for @tipExerciseTitle.
  ///
  /// In en, this message translates to:
  /// **'Avoid Heavy Exercise'**
  String get tipExerciseTitle;

  /// No description provided for @tipExerciseDesc.
  ///
  /// In en, this message translates to:
  /// **'Skip intense workouts on donation day.'**
  String get tipExerciseDesc;

  /// No description provided for @tipIdTitle.
  ///
  /// In en, this message translates to:
  /// **'Bring Your ID'**
  String get tipIdTitle;

  /// No description provided for @tipIdDesc.
  ///
  /// In en, this message translates to:
  /// **'Bring your IC/Passport and Blood Donor card if you have one.'**
  String get tipIdDesc;

  /// No description provided for @tipRelaxTitle.
  ///
  /// In en, this message translates to:
  /// **'Stay Relaxed'**
  String get tipRelaxTitle;

  /// No description provided for @tipRelaxDesc.
  ///
  /// In en, this message translates to:
  /// **'Take slow, deep breaths. The process takes about 10-15 minutes.'**
  String get tipRelaxDesc;

  /// No description provided for @tipBallTitle.
  ///
  /// In en, this message translates to:
  /// **'Squeeze the Ball'**
  String get tipBallTitle;

  /// No description provided for @tipBallDesc.
  ///
  /// In en, this message translates to:
  /// **'If given a stress ball, squeeze it regularly to help blood flow.'**
  String get tipBallDesc;

  /// No description provided for @tipSpeakTitle.
  ///
  /// In en, this message translates to:
  /// **'Speak Up'**
  String get tipSpeakTitle;

  /// No description provided for @tipSpeakDesc.
  ///
  /// In en, this message translates to:
  /// **'Tell the staff immediately if you feel dizzy, faint, or unwell.'**
  String get tipSpeakDesc;

  /// No description provided for @tipRestTitle.
  ///
  /// In en, this message translates to:
  /// **'Rest for 15 Minutes'**
  String get tipRestTitle;

  /// No description provided for @tipRestDesc.
  ///
  /// In en, this message translates to:
  /// **'Stay seated and relax after donating. Have a snack and drink.'**
  String get tipRestDesc;

  /// No description provided for @tipFluidsTitle.
  ///
  /// In en, this message translates to:
  /// **'Drink Fluids'**
  String get tipFluidsTitle;

  /// No description provided for @tipFluidsDesc.
  ///
  /// In en, this message translates to:
  /// **'Drink extra fluids for the next 24-48 hours.'**
  String get tipFluidsDesc;

  /// No description provided for @tipBandageTitle.
  ///
  /// In en, this message translates to:
  /// **'Keep Bandage On'**
  String get tipBandageTitle;

  /// No description provided for @tipBandageDesc.
  ///
  /// In en, this message translates to:
  /// **'Keep the bandage on for at least 4-5 hours.'**
  String get tipBandageDesc;

  /// No description provided for @tipAlcoholTitle.
  ///
  /// In en, this message translates to:
  /// **'Avoid Alcohol'**
  String get tipAlcoholTitle;

  /// No description provided for @tipAlcoholDesc.
  ///
  /// In en, this message translates to:
  /// **'Do not consume alcohol for at least 24 hours after donating.'**
  String get tipAlcoholDesc;

  /// No description provided for @tipHealthyTitle.
  ///
  /// In en, this message translates to:
  /// **'Be Healthy'**
  String get tipHealthyTitle;

  /// No description provided for @tipHealthyDesc.
  ///
  /// In en, this message translates to:
  /// **'You must be in good health and feeling well on the day.'**
  String get tipHealthyDesc;

  /// No description provided for @tipAgeTitle.
  ///
  /// In en, this message translates to:
  /// **'Age Requirement'**
  String get tipAgeTitle;

  /// No description provided for @tipAgeDesc.
  ///
  /// In en, this message translates to:
  /// **'You must be 17 to 70 years old. At 17 you need written parental consent; first-time donors must be 60 or younger. Regular donors over 60 need a yearly medical check-up report or a doctor\'s letter.'**
  String get tipAgeDesc;

  /// No description provided for @tipWeightTitle.
  ///
  /// In en, this message translates to:
  /// **'Weight Requirement'**
  String get tipWeightTitle;

  /// No description provided for @tipWeightDesc.
  ///
  /// In en, this message translates to:
  /// **'You must weigh at least 45 kg.'**
  String get tipWeightDesc;

  /// No description provided for @tipWaitTitle.
  ///
  /// In en, this message translates to:
  /// **'Wait Between Donations'**
  String get tipWaitTitle;

  /// No description provided for @tipWaitDesc.
  ///
  /// In en, this message translates to:
  /// **'Wait at least 90 days between whole blood donations (14 days after a component donation).'**
  String get tipWaitDesc;

  /// No description provided for @tipSickTitle.
  ///
  /// In en, this message translates to:
  /// **'Don\'t Donate If Sick'**
  String get tipSickTitle;

  /// No description provided for @tipSickDesc.
  ///
  /// In en, this message translates to:
  /// **'Do not donate if you have a cold, flu, or fever.'**
  String get tipSickDesc;

  /// No description provided for @tipMedsTitle.
  ///
  /// In en, this message translates to:
  /// **'Check Medications'**
  String get tipMedsTitle;

  /// No description provided for @tipMedsDesc.
  ///
  /// In en, this message translates to:
  /// **'After antibiotics, wait 2 weeks from your last dose. Other medicines may also stop you from donating, so tell the staff what you take.'**
  String get tipMedsDesc;

  /// No description provided for @tipPregnancyTitle.
  ///
  /// In en, this message translates to:
  /// **'Pregnancy'**
  String get tipPregnancyTitle;

  /// No description provided for @tipPregnancyDesc.
  ///
  /// In en, this message translates to:
  /// **'Do not donate if pregnant or breastfeeding.'**
  String get tipPregnancyDesc;

  /// No description provided for @tipSurgeryTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent Surgery'**
  String get tipSurgeryTitle;

  /// No description provided for @tipSurgeryDesc.
  ///
  /// In en, this message translates to:
  /// **'Wait at least 6 months after major surgery, or 3 months after minor surgery.'**
  String get tipSurgeryDesc;

  /// No description provided for @tipAcupunctureTitle.
  ///
  /// In en, this message translates to:
  /// **'Acupuncture'**
  String get tipAcupunctureTitle;

  /// No description provided for @tipAcupunctureDesc.
  ///
  /// In en, this message translates to:
  /// **'Wait 3 months after acupuncture.'**
  String get tipAcupunctureDesc;

  /// No description provided for @tipAskFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'Tattoo, Piercing or Childbirth'**
  String get tipAskFirstTitle;

  /// No description provided for @tipAskFirstDesc.
  ///
  /// In en, this message translates to:
  /// **'Please ask the blood bank first.'**
  String get tipAskFirstDesc;

  /// No description provided for @tipsSource.
  ///
  /// In en, this message translates to:
  /// **'Source: National Blood Centre (pdn.gov.my), updated 4 February 2026.'**
  String get tipsSource;

  /// No description provided for @confirmWithPassword.
  ///
  /// In en, this message translates to:
  /// **'Your password'**
  String get confirmWithPassword;

  /// No description provided for @bloodBank.
  ///
  /// In en, this message translates to:
  /// **'Blood bank'**
  String get bloodBank;

  /// No description provided for @unitsProgress.
  ///
  /// In en, this message translates to:
  /// **'{collected} of {needed} donors have donated'**
  String unitsProgress(int collected, int needed);

  /// No description provided for @neededBy.
  ///
  /// In en, this message translates to:
  /// **'Needed by'**
  String get neededBy;

  /// No description provided for @urgencyCritical.
  ///
  /// In en, this message translates to:
  /// **'Critical'**
  String get urgencyCritical;

  /// No description provided for @urgencyHigh.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get urgencyHigh;

  /// No description provided for @notesForDonors.
  ///
  /// In en, this message translates to:
  /// **'Notes from the blood bank'**
  String get notesForDonors;

  /// No description provided for @appealClosedMessage.
  ///
  /// In en, this message translates to:
  /// **'This appeal is no longer taking donors. Thank you for your support.'**
  String get appealClosedMessage;

  /// No description provided for @appealFulfilledMessage.
  ///
  /// In en, this message translates to:
  /// **'This appeal has all the donors it needs. Thank you!'**
  String get appealFulfilledMessage;

  /// No description provided for @recoveringPastDeadline.
  ///
  /// In en, this message translates to:
  /// **'You can donate again from {date}, after this appeal ends.'**
  String recoveringPastDeadline(String date);

  /// No description provided for @appealNotFound.
  ///
  /// In en, this message translates to:
  /// **'This appeal is no longer available.'**
  String get appealNotFound;

  /// No description provided for @bookingTooClose.
  ///
  /// In en, this message translates to:
  /// **'You already have a booking on {date}. Donations must be at least {days} days apart, so cancel that booking first.'**
  String bookingTooClose(String date, int days);

  /// No description provided for @deferredUntil.
  ///
  /// In en, this message translates to:
  /// **'You were deferred at your last visit. You can donate again from {date}.'**
  String deferredUntil(String date);

  /// No description provided for @deferredForGood.
  ///
  /// In en, this message translates to:
  /// **'You were deferred from donating at your last visit. Please contact the blood bank before donating again.'**
  String get deferredForGood;

  /// No description provided for @recoveryDaysLeft.
  ///
  /// In en, this message translates to:
  /// **'{days} days of recovery left'**
  String recoveryDaysLeft(int days);

  /// No description provided for @ofDays.
  ///
  /// In en, this message translates to:
  /// **'of {total} days'**
  String ofDays(int total);

  /// No description provided for @seeAll.
  ///
  /// In en, this message translates to:
  /// **'See all'**
  String get seeAll;

  /// No description provided for @drivesNearYou.
  ///
  /// In en, this message translates to:
  /// **'Events near you'**
  String get drivesNearYou;

  /// No description provided for @urgentNeed.
  ///
  /// In en, this message translates to:
  /// **'{bloodType} needed urgently'**
  String urgentNeed(String bloodType);

  /// No description provided for @showMap.
  ///
  /// In en, this message translates to:
  /// **'Map'**
  String get showMap;

  /// No description provided for @sortSoonest.
  ///
  /// In en, this message translates to:
  /// **'Soonest'**
  String get sortSoonest;

  /// No description provided for @sortNearest.
  ///
  /// In en, this message translates to:
  /// **'Nearest'**
  String get sortNearest;

  /// No description provided for @noMatchingEvents.
  ///
  /// In en, this message translates to:
  /// **'No events match your search'**
  String get noMatchingEvents;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @aboutEvent.
  ///
  /// In en, this message translates to:
  /// **'About this event'**
  String get aboutEvent;

  /// No description provided for @calendarShort.
  ///
  /// In en, this message translates to:
  /// **'Calendar'**
  String get calendarShort;

  /// No description provided for @shareShort.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get shareShort;

  /// No description provided for @whereLabel.
  ///
  /// In en, this message translates to:
  /// **'Where'**
  String get whereLabel;

  /// No description provided for @yourNextBooking.
  ///
  /// In en, this message translates to:
  /// **'Your next booking'**
  String get yourNextBooking;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @goBack.
  ///
  /// In en, this message translates to:
  /// **'Go back'**
  String get goBack;

  /// No description provided for @notNow.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notNow;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @openLabel.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get openLabel;

  /// No description provided for @errTryAgain.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errTryAgain;

  /// No description provided for @errNotAllowed.
  ///
  /// In en, this message translates to:
  /// **'This was not accepted. Close this page, open it again and retry.'**
  String get errNotAllowed;

  /// No description provided for @finishRegistration.
  ///
  /// In en, this message translates to:
  /// **'Finish registering'**
  String get finishRegistration;

  /// No description provided for @finishRegistrationBody.
  ///
  /// In en, this message translates to:
  /// **'Your sign-in exists, but your details were not saved. Fill them in to carry on.'**
  String get finishRegistrationBody;

  /// No description provided for @unknownBloodType.
  ///
  /// In en, this message translates to:
  /// **'Unknown (not tested yet)'**
  String get unknownBloodType;

  /// No description provided for @unknownBloodTypeNote.
  ///
  /// In en, this message translates to:
  /// **'You will not get appeal notifications for now. The lab confirms your blood type after your first donation.'**
  String get unknownBloodTypeNote;

  /// No description provided for @selfReported.
  ///
  /// In en, this message translates to:
  /// **'Self-reported'**
  String get selfReported;

  /// No description provided for @remindersAskTitle.
  ///
  /// In en, this message translates to:
  /// **'Shall we remind you?'**
  String get remindersAskTitle;

  /// No description provided for @remindersAskBody.
  ///
  /// In en, this message translates to:
  /// **'This phone can remind you the evening before and shortly before you donate. Your phone will ask you to allow notifications.'**
  String get remindersAskBody;

  /// No description provided for @remindersAskYes.
  ///
  /// In en, this message translates to:
  /// **'Remind me'**
  String get remindersAskYes;

  /// No description provided for @remindersOff.
  ///
  /// In en, this message translates to:
  /// **'Notifications are turned off on this phone, so reminders cannot appear.'**
  String get remindersOff;

  /// No description provided for @openSettings.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get openSettings;

  /// No description provided for @deactivatedTitle.
  ///
  /// In en, this message translates to:
  /// **'Account deactivated'**
  String get deactivatedTitle;

  /// No description provided for @deactivatedBody.
  ///
  /// In en, this message translates to:
  /// **'You cannot book events or pledge to appeals. You can still see your records and cancel what you have booked.'**
  String get deactivatedBody;

  /// No description provided for @deactivatedReason.
  ///
  /// In en, this message translates to:
  /// **'Your account is deactivated, so you cannot book or pledge. Please contact the blood bank.'**
  String get deactivatedReason;

  /// No description provided for @reasonLine.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String reasonLine(String reason);

  /// No description provided for @cannotConfirm.
  ///
  /// In en, this message translates to:
  /// **'Cannot confirm right now'**
  String get cannotConfirm;

  /// No description provided for @cannotConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'We could not check whether anything stops you donating. Check your connection and try again.'**
  String get cannotConfirmBody;

  /// No description provided for @notEligibleNow.
  ///
  /// In en, this message translates to:
  /// **'You cannot donate for now'**
  String get notEligibleNow;

  /// No description provided for @notThatDayYet.
  ///
  /// In en, this message translates to:
  /// **'You cannot donate on this day yet (from {date})'**
  String notThatDayYet(String date);

  /// No description provided for @statusAttended.
  ///
  /// In en, this message translates to:
  /// **'Attended'**
  String get statusAttended;

  /// No description provided for @statusEnded.
  ///
  /// In en, this message translates to:
  /// **'Ended'**
  String get statusEnded;

  /// No description provided for @eventCancelled.
  ///
  /// In en, this message translates to:
  /// **'Event cancelled'**
  String get eventCancelled;

  /// No description provided for @eventNotFound.
  ///
  /// In en, this message translates to:
  /// **'This event does not exist.'**
  String get eventNotFound;

  /// No description provided for @eventClosedNow.
  ///
  /// In en, this message translates to:
  /// **'This event no longer takes bookings.'**
  String get eventClosedNow;

  /// No description provided for @eventFullNow.
  ///
  /// In en, this message translates to:
  /// **'The last place was just taken.'**
  String get eventFullNow;

  /// No description provided for @bookingDone.
  ///
  /// In en, this message translates to:
  /// **'Booked. See you there!'**
  String get bookingDone;

  /// No description provided for @bookingCancelled.
  ///
  /// In en, this message translates to:
  /// **'Your booking is cancelled.'**
  String get bookingCancelled;

  /// No description provided for @tooCloseTitle.
  ///
  /// In en, this message translates to:
  /// **'Less than {days} days apart'**
  String tooCloseTitle(int days);

  /// No description provided for @bookingNearPledge.
  ///
  /// In en, this message translates to:
  /// **'You pledged to donate for an appeal on {date}. If you donate on one of these days, you may not be able to donate on the other.'**
  String bookingNearPledge(String date);

  /// No description provided for @pledgeNearBooking.
  ///
  /// In en, this message translates to:
  /// **'You have an event booked on {date}. If you donate on one of these days, you may not be able to donate on the other.'**
  String pledgeNearBooking(String date);

  /// No description provided for @continueAnyway.
  ///
  /// In en, this message translates to:
  /// **'Continue anyway'**
  String get continueAnyway;

  /// No description provided for @lowStockNeed.
  ///
  /// In en, this message translates to:
  /// **'{bloodType} stock is low'**
  String lowStockNeed(String bloodType);

  /// No description provided for @appealTypeEmergency.
  ///
  /// In en, this message translates to:
  /// **'Emergency'**
  String get appealTypeEmergency;

  /// No description provided for @appealTypeLowInventory.
  ///
  /// In en, this message translates to:
  /// **'Low inventory'**
  String get appealTypeLowInventory;

  /// No description provided for @shareAppealTextNormal.
  ///
  /// In en, this message translates to:
  /// **'{hospital} needs {bloodType} blood before {deadline}. Donors with {donorTypes} can help. Please share. 🩸\nDirections: {link}\nOpen in the app: {app}'**
  String shareAppealTextNormal(String hospital, String bloodType,
      String deadline, String donorTypes, String link, String app);

  /// No description provided for @donorNotesTitle.
  ///
  /// In en, this message translates to:
  /// **'Before you donate'**
  String get donorNotesTitle;

  /// No description provided for @donorNote1.
  ///
  /// In en, this message translates to:
  /// **'Bring your IC. Foreigners bring a passport.'**
  String get donorNote1;

  /// No description provided for @donorNote2.
  ///
  /// In en, this message translates to:
  /// **'Eat a proper meal, drink plenty of water and get enough sleep.'**
  String get donorNote2;

  /// No description provided for @donorNote3.
  ///
  /// In en, this message translates to:
  /// **'Feeling unwell? Please do not come.'**
  String get donorNote3;

  /// No description provided for @pledgeAtCounter.
  ///
  /// In en, this message translates to:
  /// **'At the counter, show your QR code and tell the staff you are answering the {bloodType} appeal.'**
  String pledgeAtCounter(String bloodType);

  /// No description provided for @changeDate.
  ///
  /// In en, this message translates to:
  /// **'Change date'**
  String get changeDate;

  /// No description provided for @pledgeDone.
  ///
  /// In en, this message translates to:
  /// **'Thank you! Your pledge is saved.'**
  String get pledgeDone;

  /// No description provided for @pledgeMoved.
  ///
  /// In en, this message translates to:
  /// **'Your pledge is now for {date}.'**
  String pledgeMoved(String date);

  /// No description provided for @pledgeWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'Your pledge is withdrawn.'**
  String get pledgeWithdrawn;

  /// No description provided for @withdrawPledge.
  ///
  /// In en, this message translates to:
  /// **'Withdraw pledge'**
  String get withdrawPledge;

  /// No description provided for @withdrawPledgeConfirm.
  ///
  /// In en, this message translates to:
  /// **'The blood bank is counting on you that day. Withdraw your pledge? You can pledge again while the appeal is open.'**
  String get withdrawPledgeConfirm;

  /// No description provided for @appealNo.
  ///
  /// In en, this message translates to:
  /// **'No. {number}'**
  String appealNo(String number);

  /// No description provided for @statusPledged.
  ///
  /// In en, this message translates to:
  /// **'Pledged'**
  String get statusPledged;

  /// No description provided for @pledgeFor.
  ///
  /// In en, this message translates to:
  /// **'{bloodType} appeal'**
  String pledgeFor(String bloodType);

  /// No description provided for @appealStatusClosed.
  ///
  /// In en, this message translates to:
  /// **'Appeal closed'**
  String get appealStatusClosed;

  /// No description provided for @appealStatusFulfilled.
  ///
  /// In en, this message translates to:
  /// **'Appeal fulfilled'**
  String get appealStatusFulfilled;

  /// No description provided for @appealStatusExpired.
  ///
  /// In en, this message translates to:
  /// **'Appeal ended'**
  String get appealStatusExpired;

  /// No description provided for @pledgeDayPassed.
  ///
  /// In en, this message translates to:
  /// **'Day passed'**
  String get pledgeDayPassed;

  /// No description provided for @yourNextPledge.
  ///
  /// In en, this message translates to:
  /// **'Your next pledge'**
  String get yourNextPledge;

  /// No description provided for @pledgesNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'Your pledges could not be loaded.'**
  String get pledgesNotLoaded;

  /// No description provided for @noticeWithdrawn.
  ///
  /// In en, this message translates to:
  /// **'This notice was withdrawn'**
  String get noticeWithdrawn;

  /// No description provided for @volume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get volume;

  /// No description provided for @eventLabel.
  ///
  /// In en, this message translates to:
  /// **'Event'**
  String get eventLabel;

  /// No description provided for @locationLabel.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get locationLabel;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'Record history'**
  String get historyTitle;

  /// No description provided for @historyCreated.
  ///
  /// In en, this message translates to:
  /// **'Recorded'**
  String get historyCreated;

  /// No description provided for @historyEdited.
  ///
  /// In en, this message translates to:
  /// **'Corrected'**
  String get historyEdited;

  /// No description provided for @historyCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get historyCancelled;

  /// No description provided for @byStaff.
  ///
  /// In en, this message translates to:
  /// **'Blood bank staff'**
  String get byStaff;

  /// No description provided for @reportProblem.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get reportProblem;

  /// No description provided for @reportAsk.
  ///
  /// In en, this message translates to:
  /// **'What is wrong with this record?'**
  String get reportAsk;

  /// No description provided for @reportReplyTime.
  ///
  /// In en, this message translates to:
  /// **'The blood bank replies within 3 working days.'**
  String get reportReplyTime;

  /// No description provided for @reportSent.
  ///
  /// In en, this message translates to:
  /// **'Your report is sent.'**
  String get reportSent;

  /// No description provided for @reportAgain.
  ///
  /// In en, this message translates to:
  /// **'Report again'**
  String get reportAgain;

  /// No description provided for @reportTitle.
  ///
  /// In en, this message translates to:
  /// **'Your report'**
  String get reportTitle;

  /// No description provided for @reportSubmitted.
  ///
  /// In en, this message translates to:
  /// **'Submitted'**
  String get reportSubmitted;

  /// No description provided for @reportProcessing.
  ///
  /// In en, this message translates to:
  /// **'Being looked at'**
  String get reportProcessing;

  /// No description provided for @reportMoreTime.
  ///
  /// In en, this message translates to:
  /// **'More time needed'**
  String get reportMoreTime;

  /// No description provided for @reportResolved.
  ///
  /// In en, this message translates to:
  /// **'Answered'**
  String get reportResolved;

  /// No description provided for @reportDue.
  ///
  /// In en, this message translates to:
  /// **'Reply by {date}'**
  String reportDue(String date);

  /// No description provided for @reportCorrected.
  ///
  /// In en, this message translates to:
  /// **'The record was corrected.'**
  String get reportCorrected;

  /// No description provided for @reportConfirmed.
  ///
  /// In en, this message translates to:
  /// **'The record was checked and is correct.'**
  String get reportConfirmed;

  /// No description provided for @helpContact.
  ///
  /// In en, this message translates to:
  /// **'Help & Contact'**
  String get helpContact;

  /// No description provided for @helpIntro.
  ///
  /// In en, this message translates to:
  /// **'Contact the blood bank about your record, your account or a donation.'**
  String get helpIntro;

  /// No description provided for @phone.
  ///
  /// In en, this message translates to:
  /// **'Phone'**
  String get phone;

  /// No description provided for @officeHours.
  ///
  /// In en, this message translates to:
  /// **'Office hours'**
  String get officeHours;

  /// No description provided for @notProvided.
  ///
  /// In en, this message translates to:
  /// **'Not provided yet'**
  String get notProvided;

  /// No description provided for @accountSettings.
  ///
  /// In en, this message translates to:
  /// **'Account settings'**
  String get accountSettings;

  /// No description provided for @nameWrongNote.
  ///
  /// In en, this message translates to:
  /// **'Is your name or IC wrong? Ask the blood bank to correct it.'**
  String get nameWrongNote;

  /// No description provided for @changePassword.
  ///
  /// In en, this message translates to:
  /// **'Change password'**
  String get changePassword;

  /// No description provided for @currentPassword.
  ///
  /// In en, this message translates to:
  /// **'Current password'**
  String get currentPassword;

  /// No description provided for @newPassword.
  ///
  /// In en, this message translates to:
  /// **'New password'**
  String get newPassword;

  /// No description provided for @passwordChanged.
  ///
  /// In en, this message translates to:
  /// **'Your password is changed.'**
  String get passwordChanged;

  /// No description provided for @changeEmail.
  ///
  /// In en, this message translates to:
  /// **'Change email'**
  String get changeEmail;

  /// No description provided for @newEmail.
  ///
  /// In en, this message translates to:
  /// **'New email'**
  String get newEmail;

  /// No description provided for @currentEmail.
  ///
  /// In en, this message translates to:
  /// **'Current email: {email}'**
  String currentEmail(String email);

  /// No description provided for @changeEmailNote.
  ///
  /// In en, this message translates to:
  /// **'We send a link to the new address. Your email changes only once you open it; then sign in again with the new one.'**
  String get changeEmailNote;

  /// No description provided for @emailLinkSent.
  ///
  /// In en, this message translates to:
  /// **'Link sent to {email}. Check your spam folder too.'**
  String emailLinkSent(String email);

  /// No description provided for @signOutQuestion.
  ///
  /// In en, this message translates to:
  /// **'Sign out?'**
  String get signOutQuestion;

  /// No description provided for @signOutMessage.
  ///
  /// In en, this message translates to:
  /// **'You need your email and password to sign in again. Reminders on this phone stop.'**
  String get signOutMessage;

  /// No description provided for @qrClockWrong.
  ///
  /// In en, this message translates to:
  /// **'This phone\'s time is off by about {minutes} minutes, so staff may not be able to scan this code. Set the phone\'s time to automatic.'**
  String qrClockWrong(int minutes);

  /// No description provided for @fullOnlineNote.
  ///
  /// In en, this message translates to:
  /// **'All online places are taken. Ask the blood bank first whether there are still places at the event.'**
  String get fullOnlineNote;

  /// No description provided for @nearestNeedsLocation.
  ///
  /// In en, this message translates to:
  /// **'“Nearest” needs your location, which is turned off.'**
  String get nearestNeedsLocation;

  /// No description provided for @nearestNoPosition.
  ///
  /// In en, this message translates to:
  /// **'Your location could not be found, so “Nearest” cannot be used.'**
  String get nearestNoPosition;

  /// No description provided for @locationBlockedInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Your browser blocks location for this site, so “Nearest” cannot be used. Allow it in the browser\'s site settings, then try again.'**
  String get locationBlockedInBrowser;

  /// No description provided for @turnOnLocation.
  ///
  /// In en, this message translates to:
  /// **'Turn on location'**
  String get turnOnLocation;

  /// No description provided for @reminderPledgeNightTitle.
  ///
  /// In en, this message translates to:
  /// **'Tomorrow you pledged to donate for the {bloodType} appeal'**
  String reminderPledgeNightTitle(String bloodType);

  /// No description provided for @reminderPledgeNightBody.
  ///
  /// In en, this message translates to:
  /// **'{hospital}. Sleep well tonight, eat a proper meal and bring your IC or passport.'**
  String reminderPledgeNightBody(String hospital);

  /// No description provided for @checksTitle.
  ///
  /// In en, this message translates to:
  /// **'Your checks that day'**
  String get checksTitle;

  /// No description provided for @checkWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get checkWeight;

  /// No description provided for @checkHaemoglobin.
  ///
  /// In en, this message translates to:
  /// **'Haemoglobin'**
  String get checkHaemoglobin;

  /// No description provided for @checkBloodPressure.
  ///
  /// In en, this message translates to:
  /// **'Blood pressure'**
  String get checkBloodPressure;

  /// No description provided for @checkRange.
  ///
  /// In en, this message translates to:
  /// **'National Blood Centre range: {range}'**
  String checkRange(String range);

  /// No description provided for @checkAtLeast.
  ///
  /// In en, this message translates to:
  /// **'at least {value}'**
  String checkAtLeast(String value);

  /// No description provided for @checkMenWomen.
  ///
  /// In en, this message translates to:
  /// **'{men} (men), {women} (women)'**
  String checkMenWomen(String men, String women);

  /// No description provided for @checksNote.
  ///
  /// In en, this message translates to:
  /// **'These are only the numbers measured that day, not a diagnosis. If you have questions, contact the blood bank.'**
  String get checksNote;

  /// No description provided for @aftercareTitle.
  ///
  /// In en, this message translates to:
  /// **'After your donation'**
  String get aftercareTitle;

  /// No description provided for @aftercareUnwell.
  ///
  /// In en, this message translates to:
  /// **'If you feel unwell, contact the blood bank.'**
  String get aftercareUnwell;

  /// No description provided for @callBloodBank.
  ///
  /// In en, this message translates to:
  /// **'Call the blood bank'**
  String get callBloodBank;

  /// No description provided for @deferralLabel.
  ///
  /// In en, this message translates to:
  /// **'Deferral'**
  String get deferralLabel;

  /// No description provided for @deferralDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get deferralDate;

  /// No description provided for @reasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason'**
  String get reasonLabel;

  /// No description provided for @donateAgainFrom.
  ///
  /// In en, this message translates to:
  /// **'You may donate again from'**
  String get donateAgainFrom;

  /// No description provided for @viewDetails.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get viewDetails;

  /// No description provided for @deferralGone.
  ///
  /// In en, this message translates to:
  /// **'This deferral was cancelled or no longer exists.'**
  String get deferralGone;

  /// No description provided for @deferralsNotLoaded.
  ///
  /// In en, this message translates to:
  /// **'Your deferrals could not be loaded.'**
  String get deferralsNotLoaded;

  /// No description provided for @deferralLowHaemoglobin.
  ///
  /// In en, this message translates to:
  /// **'Low haemoglobin'**
  String get deferralLowHaemoglobin;

  /// No description provided for @deferralLowWeight.
  ///
  /// In en, this message translates to:
  /// **'Under 45 kg'**
  String get deferralLowWeight;

  /// No description provided for @deferralBloodPressure.
  ///
  /// In en, this message translates to:
  /// **'Blood pressure out of range'**
  String get deferralBloodPressure;

  /// No description provided for @deferralUnwell.
  ///
  /// In en, this message translates to:
  /// **'Unwell or recent illness'**
  String get deferralUnwell;

  /// No description provided for @deferralMedication.
  ///
  /// In en, this message translates to:
  /// **'On medication'**
  String get deferralMedication;

  /// No description provided for @deferralProcedure.
  ///
  /// In en, this message translates to:
  /// **'Recent tattoo, piercing or surgery'**
  String get deferralProcedure;

  /// No description provided for @deferralTravel.
  ///
  /// In en, this message translates to:
  /// **'Recent travel abroad'**
  String get deferralTravel;

  /// No description provided for @deferralOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get deferralOther;

  /// No description provided for @donationHours.
  ///
  /// In en, this message translates to:
  /// **'Donation hours'**
  String get donationHours;

  /// No description provided for @contactBeforeGoing.
  ///
  /// In en, this message translates to:
  /// **'Please contact the blood bank before you go.'**
  String get contactBeforeGoing;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ms'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ms':
      return AppLocalizationsMs();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
