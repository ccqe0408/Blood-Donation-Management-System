// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Blood Donation';

  @override
  String get home => 'Home';

  @override
  String get events => 'Events';

  @override
  String get emergency => 'Appeals';

  @override
  String get profile => 'Profile';

  @override
  String get login => 'Sign in';

  @override
  String get register => 'Register';

  @override
  String get email => 'Email';

  @override
  String get password => 'Password';

  @override
  String get confirmPassword => 'Confirm Password';

  @override
  String get passwordsDoNotMatch => 'Passwords do not match';

  @override
  String get fullName => 'Full Name';

  @override
  String get icPassport => 'IC / Passport Number';

  @override
  String get identityCard => 'Identity Card';

  @override
  String get passport => 'Passport';

  @override
  String get icNumber => 'IC Number';

  @override
  String get passportNumber => 'Passport Number';

  @override
  String get selectCountry => 'Select Country';

  @override
  String get searchCountry => 'Search country...';

  @override
  String get forgotPassword => 'Forgot Password?';

  @override
  String get forgotPasswordMessage =>
      'Enter your email address and we will send you a link to reset your password.';

  @override
  String get resetLinkSent =>
      'Password reset link has been sent to your email.';

  @override
  String get send => 'Send';

  @override
  String get dateOfBirth => 'Date of Birth';

  @override
  String get bloodType => 'Blood Type';

  @override
  String get address => 'Address';

  @override
  String get addressLine1 => 'Address Line 1';

  @override
  String get addressLine2 => 'Address Line 2';

  @override
  String get postcode => 'Postcode';

  @override
  String get city => 'City';

  @override
  String get state => 'State';

  @override
  String get mobile => 'Mobile Number';

  @override
  String get race => 'Race';

  @override
  String get completeProfile => 'Complete Your Profile';

  @override
  String get completeProfileMessage =>
      'Please fill in your details to complete your profile.';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get book => 'Book Now';

  @override
  String get booked => 'Booked';

  @override
  String get eventDetails => 'Event Details';

  @override
  String get organizer => 'Organizer';

  @override
  String spotsLeft(int count) {
    return '$count spots left';
  }

  @override
  String get full => 'Full';

  @override
  String get emergencyBloodRequest => 'Blood Appeal';

  @override
  String get cannotOpenLink => 'Could not open this on this phone.';

  @override
  String shareEventText(
      String name, String when, String place, String link, String app) {
    return 'Join me to donate blood! 🩸\n$name\n$when\n$place\nDirections: $link\nOpen in the app: $app';
  }

  @override
  String shareAppealText(String hospital, String bloodType, String deadline,
      String donorTypes, String link, String app) {
    return 'Urgent: $hospital needs $bloodType blood before $deadline. Donors with $donorTypes can help. Please share. 🩸\nDirections: $link\nOpen in the app: $app';
  }

  @override
  String calendarEventDetails(String organizer) {
    return 'Blood donation organised by $organizer. Sleep well the night before, eat before you go, and bring your IC or passport.';
  }

  @override
  String get cannotOpenMaps => 'Could not open a maps app on this phone.';

  @override
  String get matchesYourBlood => 'Matches your blood type';

  @override
  String get donationHistory => 'Donation History';

  @override
  String get donationDate => 'Donation Date';

  @override
  String get noDonations => 'No donation records yet';

  @override
  String get myBookings => 'My Bookings';

  @override
  String get myQrCode => 'My QR Code';

  @override
  String get showToAdmin => 'Show this to the organizer';

  @override
  String get donationTips => 'Donation Tips';

  @override
  String get beforeDonation => 'Before Donation';

  @override
  String get duringDonation => 'During Donation';

  @override
  String get afterDonation => 'After Donation';

  @override
  String get mustDo => 'Must Do';

  @override
  String get dontDo => 'Don\'t Do';

  @override
  String get notifications => 'Notifications';

  @override
  String get noNotifications => 'No notifications yet';

  @override
  String get markAllRead => 'Mark All Read';

  @override
  String get language => 'Language';

  @override
  String get english => 'English';

  @override
  String get malay => 'Bahasa Melayu';

  @override
  String get logout => 'Sign out';

  @override
  String welcomeBack(String name) {
    return 'Welcome back, $name';
  }

  @override
  String urgentBloodNeeded(String bloodType) {
    return '$bloodType Blood Needed';
  }

  @override
  String get noAccount => 'Don\'t have an account?';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get registerNow => 'Register Now';

  @override
  String get cancelBooking => 'Cancel Booking';

  @override
  String get cancelBookingConfirm =>
      'Are you sure you want to cancel this booking?';

  @override
  String get cancelled => 'Cancelled';

  @override
  String get upcoming => 'Upcoming';

  @override
  String get past => 'Past';

  @override
  String get noUpcomingBookings => 'No upcoming bookings or pledges';

  @override
  String get noPastBookings => 'No past bookings or pledges';

  @override
  String get editProfile => 'Edit Profile';

  @override
  String get profileUpdated => 'Profile updated successfully';

  @override
  String get selectDateOfBirth => 'Select date of birth';

  @override
  String get tapToSelect => 'Tap to select';

  @override
  String get wholeBlood => 'Whole Blood';

  @override
  String get componentDonation => 'Component Donation';

  @override
  String get nextEligibleDate => 'Next eligible date';

  @override
  String get searchEvents => 'Search events...';

  @override
  String get filter => 'Filter';

  @override
  String get eligibleToDonate => 'Eligible to donate';

  @override
  String get recoveryPeriod => 'Recovery period';

  @override
  String get eventAvailable => 'Event available';

  @override
  String get alreadyBooked => 'Already Booked';

  @override
  String get viewMyBookings => 'View My Bookings';

  @override
  String get clearFilter => 'Clear Filter';

  @override
  String get selectDate => 'Select a date to filter events';

  @override
  String get compatibleDonors => 'Compatible Donors';

  @override
  String get appGuide => 'App Guide';

  @override
  String get guideRegisterTitle => 'How to Register?';

  @override
  String get guideRegisterStep1 =>
      'Tap \"Register Now\" on the sign-in screen and enter your email and password.';

  @override
  String get guideRegisterStep2 =>
      'Fill in your personal details: full name, IC/Passport, blood type, and contact info.';

  @override
  String get guideRegisterStep3 =>
      'Allow location access so we can recommend nearby blood donation events.';

  @override
  String get guideRegisterStep4 =>
      'You\'re all set! You can now browse events and start donating.';

  @override
  String get guideBookTitle => 'How to Book an Appointment?';

  @override
  String get guideBookStep1 =>
      'Go to the Events tab to see all upcoming blood donation events.';

  @override
  String get guideBookStep2 =>
      'Tap on an event to see its details — date, time, location, and available spots.';

  @override
  String get guideBookStep3 =>
      'Tap \"Book Now\" to reserve your slot. You\'ll receive a confirmation.';

  @override
  String get guideBookStep4 =>
      'On the day, show your QR code (from Home or Profile) to the event organizer.';

  @override
  String get guideEmergencyTitle => 'How Do Blood Appeals Work?';

  @override
  String get guideEmergencyStep1 =>
      'When a blood bank runs short of a blood type, it raises an appeal.';

  @override
  String get guideEmergencyStep2 =>
      'If your blood type can help and you live nearby, you get a notification.';

  @override
  String get guideEmergencyStep3 =>
      'Open the appeal in the Appeals tab, tap \"I\'ll donate\" and pick the day you will go.';

  @override
  String get guideEmergencyStep4 =>
      'Go to the blood bank with your IC. Your donation counts towards the appeal.';

  @override
  String get guideQrTitle => 'How to Use My QR Code?';

  @override
  String get guideQrStep1 =>
      'Your unique QR code can be found on the Home page or in your Profile.';

  @override
  String get guideQrStep2 =>
      'Show this QR code to the event organizer when you arrive for your donation.';

  @override
  String get guideQrStep3 =>
      'The organizer will scan it to verify your identity and record your donation.';

  @override
  String get guideNotifTitle => 'How Do Notifications Work?';

  @override
  String get guideNotifStep1 =>
      'You\'ll receive notifications for new events near you and for blood appeals.';

  @override
  String get guideNotifStep2 =>
      'Tap a notification to open the event or appeal directly.';

  @override
  String get guideNotifStep3 =>
      'Use \"Mark All Read\" to clear your unread notification badge.';

  @override
  String get stateFilter => 'State';

  @override
  String get allStates => 'All States';

  @override
  String get eventsMap => 'Events Map';

  @override
  String get errEmailOrPassword => 'Email or password incorrect';

  @override
  String get errAccountDisabled => 'This account has been disabled.';

  @override
  String get errTooManyAttempts =>
      'Too many failed attempts. Please try again later.';

  @override
  String get errNetwork => 'No connection. Check your internet and try again.';

  @override
  String get errEmailInUse =>
      'This email is already registered. Try signing in instead.';

  @override
  String get errInvalidEmail =>
      'That email address is not in the right format.';

  @override
  String get errWeakPassword =>
      'Password is too weak. Use at least 8 characters, with a letter and a number.';

  @override
  String get errRegistration =>
      'Registration failed. Please check your details and try again.';

  @override
  String get qrRefreshes =>
      'This code changes every 30 seconds, so please show it from the app rather than a screenshot.';

  @override
  String get errIdentityTaken =>
      'An account with this IC or passport number already exists. Sign in to it instead, or use Forgot Password if you no longer remember the password.';

  @override
  String get registrationFailed => 'Registration Failed';

  @override
  String get personalInfo => 'Personal Info';

  @override
  String get account => 'Account';

  @override
  String get icMustBe12 => 'IC must be exactly 12 digits';

  @override
  String get mobileInvalid =>
      'Enter a Malaysian mobile number, e.g. 12 345 6789';

  @override
  String get passwordRule =>
      'At least 8 characters, with a letter and a number';

  @override
  String get verifyEmailTitle => 'Verify your email';

  @override
  String verifyEmailBody(String email) {
    return 'We sent a link to $email. Open it so you can reset your password if you ever forget it.';
  }

  @override
  String get resendEmail => 'Resend';

  @override
  String get iHaveVerified => 'I\'ve verified';

  @override
  String verificationSent(String email) {
    return 'Verification email sent to $email. Check your spam folder too.';
  }

  @override
  String get notVerifiedYet =>
      'Not verified yet. Open the link in the email, then try again.';

  @override
  String get privacyNotice => 'Privacy notice';

  @override
  String get privacyAgree =>
      'I have read the privacy notice and agree to the blood bank using my personal data, including my health details, as it describes.';

  @override
  String get privacyAgreeRequired =>
      'You need to agree to the privacy notice to register.';

  @override
  String get readPrivacyNotice => 'Read the privacy notice';

  @override
  String get privacyPleaseAgree =>
      'Please read our privacy notice and agree to it to keep using the app.';

  @override
  String get privacyAccept => 'Agree and continue';

  @override
  String get privacyDecline => 'Decline';

  @override
  String get privacyDeclineMessage =>
      'Without your consent we cannot keep your donor account in use. You will be signed out. You can agree the next time you sign in, or delete your account from Profile.';

  @override
  String privacyVersion(String version) {
    return 'Version $version';
  }

  @override
  String get donationReminders => 'Donation reminders';

  @override
  String get donationRemindersDesc =>
      'The night before and 2 hours before a booked event, the night before and the morning of a day you pledged, and the day you can donate again';

  @override
  String get reminderNightBeforeTitle => 'You are donating blood tomorrow';

  @override
  String reminderNightBeforeBody(String time, String place) {
    return '$time at $place. Sleep well tonight, and eat a proper meal and drink plenty of water before you come.';
  }

  @override
  String reminderStartingSoonTitle(String time) {
    return 'Your blood donation is at $time';
  }

  @override
  String reminderStartingSoonBody(String event, String place) {
    return '$event · $place. Bring your IC or passport.';
  }

  @override
  String reminderPledgeTitle(String bloodType) {
    return 'Today you pledged to donate for the $bloodType appeal';
  }

  @override
  String reminderPledgeBody(String hospital) {
    return '$hospital is expecting you. Bring your IC or passport, and eat before you go.';
  }

  @override
  String pledgedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count donors have pledged',
      one: '1 donor has pledged',
    );
    return '$_temp0';
  }

  @override
  String get reminderEligibleTitle => 'You can donate blood again';

  @override
  String get reminderEligibleBody =>
      'Your recovery period is over. Find a blood donation event near you.';

  @override
  String get icBadDate =>
      'The first 6 digits of an IC are the date of birth (YYMMDD). Check the number.';

  @override
  String get dobFromIc => 'Taken from your IC number';

  @override
  String get required => 'Required';

  @override
  String get donationDetail => 'Donation Detail';

  @override
  String get donationNotFound => 'Donation record not found';

  @override
  String get donationCancelledTitle => 'Donation Cancelled';

  @override
  String get donationCancelledByAdmin =>
      'The blood bank cancelled this donation record.';

  @override
  String get donationInformation => 'Donation Information';

  @override
  String get donationTypeLabel => 'Donation Type';

  @override
  String get eventInformation => 'Event Information';

  @override
  String get noEmergencyRequests =>
      'No blood appeals right now. You will be notified when a blood bank needs your blood type.';

  @override
  String bloodTypeIncompatible(String bloodType) {
    return 'Your blood type ($bloodType) cannot be given for this appeal.';
  }

  @override
  String respondedMessage(String date) {
    return 'Thank you! You pledged to donate on $date.';
  }

  @override
  String get canYouDonate =>
      'Can you donate? Pick the day you will go to the blood bank.';

  @override
  String get iCanDonate => 'I\'ll donate';

  @override
  String get iCanNoLongerDonate => 'I can no longer go';

  @override
  String get noUpcomingEvents => 'No upcoming events';

  @override
  String get youCanDonateNow => 'You can donate now';

  @override
  String get nextDonationFrom => 'Next donation from';

  @override
  String get eligible => 'Eligible';

  @override
  String get deferredNextDonationFrom =>
      'Deferred at your last visit - next donation from';

  @override
  String get deferredLabel => 'Deferred from donating';

  @override
  String get contactBloodBank => 'Contact the blood bank';

  @override
  String donationsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count donations',
      one: '1 donation',
    );
    return '$_temp0';
  }

  @override
  String mlGiven(int ml) {
    return '$ml ml given';
  }

  @override
  String get today => 'Today';

  @override
  String get tomorrow => 'Tomorrow';

  @override
  String get needBloodType => 'Add your blood type to your profile first.';

  @override
  String tooYoung(int age) {
    return 'Donors must be at least $age years old.';
  }

  @override
  String tooOldFirstTime(int age) {
    return 'First-time donors must be $age or younger. If you have given blood before, ask the blood bank to add that donation to your record.';
  }

  @override
  String underweight(int kg) {
    return 'Donors must weigh at least $kg kg. Update your weight in your profile if it has changed.';
  }

  @override
  String get weightKg => 'Weight (kg)';

  @override
  String get weightInvalid => 'Enter your weight in kg, between 30 and 250.';

  @override
  String get papersToBring => 'Bring these on the day';

  @override
  String get paperParentalConsent =>
      'Written consent from your parent or guardian, as you are 17.';

  @override
  String get paperMedicalClearance =>
      'Your yearly medical check-up results or a doctor\'s letter saying you are fit to donate, as you are over 60.';

  @override
  String get papersCheckedOnSite =>
      'Staff check them at the registration desk; without them you cannot donate.';

  @override
  String get papersWillBring => 'I will bring them';

  @override
  String tooOld(int age) {
    return 'Donors must be $age or younger.';
  }

  @override
  String canDonateFrom(String date) {
    return 'You can donate again from $date.';
  }

  @override
  String get deleteAccount => 'Delete Account';

  @override
  String get deleteAccountQuestion => 'Delete Account?';

  @override
  String get deleteAccountWarning =>
      'This permanently deletes your profile and sign-in, and cancels your bookings and pledges. It cannot be undone. Any limit on when you may donate stays with your IC or passport, for your safety and the patients\'.';

  @override
  String get enterPasswordToConfirm => 'Please enter your password to confirm.';

  @override
  String get accountDeleted => 'Your account has been deleted.';

  @override
  String get incorrectPassword => 'Incorrect password.';

  @override
  String get delete => 'Delete';

  @override
  String get bloodTypeLocked =>
      'Waiting for the lab to confirm it. If it is wrong, contact the blood bank.';

  @override
  String get bloodTypeConfirmedByBank =>
      'Confirmed by the lab. If it is wrong, contact the blood bank.';

  @override
  String get confirmedByBloodBank => 'Lab confirmed';

  @override
  String get tipHydrateTitle => 'Stay Hydrated';

  @override
  String get tipHydrateDesc =>
      'Drink plenty of water before your donation — at least 2-3 glasses.';

  @override
  String get tipEatTitle => 'Eat Well';

  @override
  String get tipEatDesc =>
      'Have a healthy meal 2-3 hours before donating. Avoid fatty foods.';

  @override
  String get tipSleepTitle => 'Get Enough Sleep';

  @override
  String get tipSleepDesc => 'Aim for 7-8 hours of sleep the night before.';

  @override
  String get tipExerciseTitle => 'Avoid Heavy Exercise';

  @override
  String get tipExerciseDesc => 'Skip intense workouts on donation day.';

  @override
  String get tipIdTitle => 'Bring Your ID';

  @override
  String get tipIdDesc =>
      'Bring your IC/Passport and Blood Donor card if you have one.';

  @override
  String get tipRelaxTitle => 'Stay Relaxed';

  @override
  String get tipRelaxDesc =>
      'Take slow, deep breaths. The process takes about 10-15 minutes.';

  @override
  String get tipBallTitle => 'Squeeze the Ball';

  @override
  String get tipBallDesc =>
      'If given a stress ball, squeeze it regularly to help blood flow.';

  @override
  String get tipSpeakTitle => 'Speak Up';

  @override
  String get tipSpeakDesc =>
      'Tell the staff immediately if you feel dizzy, faint, or unwell.';

  @override
  String get tipRestTitle => 'Rest for 15 Minutes';

  @override
  String get tipRestDesc =>
      'Stay seated and relax after donating. Have a snack and drink.';

  @override
  String get tipFluidsTitle => 'Drink Fluids';

  @override
  String get tipFluidsDesc => 'Drink extra fluids for the next 24-48 hours.';

  @override
  String get tipBandageTitle => 'Keep Bandage On';

  @override
  String get tipBandageDesc => 'Keep the bandage on for at least 4-5 hours.';

  @override
  String get tipAlcoholTitle => 'Avoid Alcohol';

  @override
  String get tipAlcoholDesc =>
      'Do not consume alcohol for at least 24 hours after donating.';

  @override
  String get tipHealthyTitle => 'Be Healthy';

  @override
  String get tipHealthyDesc =>
      'You must be in good health and feeling well on the day.';

  @override
  String get tipAgeTitle => 'Age Requirement';

  @override
  String get tipAgeDesc =>
      'You must be 17 to 70 years old. At 17 you need written parental consent; first-time donors must be 60 or younger. Regular donors over 60 need a yearly medical check-up report or a doctor\'s letter.';

  @override
  String get tipWeightTitle => 'Weight Requirement';

  @override
  String get tipWeightDesc => 'You must weigh at least 45 kg.';

  @override
  String get tipWaitTitle => 'Wait Between Donations';

  @override
  String get tipWaitDesc =>
      'Wait at least 90 days between whole blood donations (14 days after a component donation).';

  @override
  String get tipSickTitle => 'Don\'t Donate If Sick';

  @override
  String get tipSickDesc => 'Do not donate if you have a cold, flu, or fever.';

  @override
  String get tipMedsTitle => 'Check Medications';

  @override
  String get tipMedsDesc =>
      'After antibiotics, wait 2 weeks from your last dose. Other medicines may also stop you from donating, so tell the staff what you take.';

  @override
  String get tipPregnancyTitle => 'Pregnancy';

  @override
  String get tipPregnancyDesc => 'Do not donate if pregnant or breastfeeding.';

  @override
  String get tipSurgeryTitle => 'Recent Surgery';

  @override
  String get tipSurgeryDesc =>
      'Wait at least 6 months after major surgery, or 3 months after minor surgery.';

  @override
  String get tipAcupunctureTitle => 'Acupuncture';

  @override
  String get tipAcupunctureDesc => 'Wait 3 months after acupuncture.';

  @override
  String get tipAskFirstTitle => 'Tattoo, Piercing or Childbirth';

  @override
  String get tipAskFirstDesc => 'Please ask the blood bank first.';

  @override
  String get tipsSource =>
      'Source: National Blood Centre (pdn.gov.my), updated 4 February 2026.';

  @override
  String get confirmWithPassword => 'Your password';

  @override
  String get bloodBank => 'Blood bank';

  @override
  String unitsProgress(int collected, int needed) {
    return '$collected of $needed donors have donated';
  }

  @override
  String get neededBy => 'Needed by';

  @override
  String get urgencyCritical => 'Critical';

  @override
  String get urgencyHigh => 'Urgent';

  @override
  String get notesForDonors => 'Notes from the blood bank';

  @override
  String get appealClosedMessage =>
      'This appeal is no longer taking donors. Thank you for your support.';

  @override
  String get appealFulfilledMessage =>
      'This appeal has all the donors it needs. Thank you!';

  @override
  String recoveringPastDeadline(String date) {
    return 'You can donate again from $date, after this appeal ends.';
  }

  @override
  String get appealNotFound => 'This appeal is no longer available.';

  @override
  String bookingTooClose(String date, int days) {
    return 'You already have a booking on $date. Donations must be at least $days days apart, so cancel that booking first.';
  }

  @override
  String deferredUntil(String date) {
    return 'You were deferred at your last visit. You can donate again from $date.';
  }

  @override
  String get deferredForGood =>
      'You were deferred from donating at your last visit. Please contact the blood bank before donating again.';

  @override
  String recoveryDaysLeft(int days) {
    return '$days days of recovery left';
  }

  @override
  String ofDays(int total) {
    return 'of $total days';
  }

  @override
  String get seeAll => 'See all';

  @override
  String get drivesNearYou => 'Events near you';

  @override
  String urgentNeed(String bloodType) {
    return '$bloodType needed urgently';
  }

  @override
  String get showMap => 'Map';

  @override
  String get sortSoonest => 'Soonest';

  @override
  String get sortNearest => 'Nearest';

  @override
  String get noMatchingEvents => 'No events match your search';

  @override
  String get done => 'Done';

  @override
  String get aboutEvent => 'About this event';

  @override
  String get calendarShort => 'Calendar';

  @override
  String get shareShort => 'Share';

  @override
  String get whereLabel => 'Where';

  @override
  String get yourNextBooking => 'Your next booking';

  @override
  String get retry => 'Retry';

  @override
  String get goBack => 'Go back';

  @override
  String get notNow => 'Not now';

  @override
  String get close => 'Close';

  @override
  String get openLabel => 'Open';

  @override
  String get errTryAgain => 'Something went wrong. Please try again.';

  @override
  String get errNotAllowed =>
      'This was not accepted. Close this page, open it again and retry.';

  @override
  String get finishRegistration => 'Finish registering';

  @override
  String get finishRegistrationBody =>
      'Your sign-in exists, but your details were not saved. Fill them in to carry on.';

  @override
  String get unknownBloodType => 'Unknown (not tested yet)';

  @override
  String get unknownBloodTypeNote =>
      'You will not get appeal notifications for now. The lab confirms your blood type after your first donation.';

  @override
  String get selfReported => 'Self-reported';

  @override
  String get remindersAskTitle => 'Shall we remind you?';

  @override
  String get remindersAskBody =>
      'This phone can remind you the evening before and shortly before you donate. Your phone will ask you to allow notifications.';

  @override
  String get remindersAskYes => 'Remind me';

  @override
  String get remindersOff =>
      'Notifications are turned off on this phone, so reminders cannot appear.';

  @override
  String get openSettings => 'Open settings';

  @override
  String get deactivatedTitle => 'Account deactivated';

  @override
  String get deactivatedBody =>
      'You cannot book events or pledge to appeals. You can still see your records and cancel what you have booked.';

  @override
  String get deactivatedReason =>
      'Your account is deactivated, so you cannot book or pledge. Please contact the blood bank.';

  @override
  String reasonLine(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get cannotConfirm => 'Cannot confirm right now';

  @override
  String get cannotConfirmBody =>
      'We could not check whether anything stops you donating. Check your connection and try again.';

  @override
  String get notEligibleNow => 'You cannot donate for now';

  @override
  String notThatDayYet(String date) {
    return 'You cannot donate on this day yet (from $date)';
  }

  @override
  String get statusAttended => 'Attended';

  @override
  String get statusEnded => 'Ended';

  @override
  String get eventCancelled => 'Event cancelled';

  @override
  String get eventNotFound => 'This event does not exist.';

  @override
  String get eventClosedNow => 'This event no longer takes bookings.';

  @override
  String get eventFullNow => 'The last place was just taken.';

  @override
  String get bookingDone => 'Booked. See you there!';

  @override
  String get bookingCancelled => 'Your booking is cancelled.';

  @override
  String tooCloseTitle(int days) {
    return 'Less than $days days apart';
  }

  @override
  String bookingNearPledge(String date) {
    return 'You pledged to donate for an appeal on $date. If you donate on one of these days, you may not be able to donate on the other.';
  }

  @override
  String pledgeNearBooking(String date) {
    return 'You have an event booked on $date. If you donate on one of these days, you may not be able to donate on the other.';
  }

  @override
  String get continueAnyway => 'Continue anyway';

  @override
  String lowStockNeed(String bloodType) {
    return '$bloodType stock is low';
  }

  @override
  String get appealTypeEmergency => 'Emergency';

  @override
  String get appealTypeLowInventory => 'Low inventory';

  @override
  String shareAppealTextNormal(String hospital, String bloodType,
      String deadline, String donorTypes, String link, String app) {
    return '$hospital needs $bloodType blood before $deadline. Donors with $donorTypes can help. Please share. 🩸\nDirections: $link\nOpen in the app: $app';
  }

  @override
  String get donorNotesTitle => 'Before you donate';

  @override
  String get donorNote1 => 'Bring your IC. Foreigners bring a passport.';

  @override
  String get donorNote2 =>
      'Eat a proper meal, drink plenty of water and get enough sleep.';

  @override
  String get donorNote3 => 'Feeling unwell? Please do not come.';

  @override
  String pledgeAtCounter(String bloodType) {
    return 'At the counter, show your QR code and tell the staff you are answering the $bloodType appeal.';
  }

  @override
  String get changeDate => 'Change date';

  @override
  String get pledgeDone => 'Thank you! Your pledge is saved.';

  @override
  String pledgeMoved(String date) {
    return 'Your pledge is now for $date.';
  }

  @override
  String get pledgeWithdrawn => 'Your pledge is withdrawn.';

  @override
  String get withdrawPledge => 'Withdraw pledge';

  @override
  String get withdrawPledgeConfirm =>
      'The blood bank is counting on you that day. Withdraw your pledge? You can pledge again while the appeal is open.';

  @override
  String appealNo(String number) {
    return 'No. $number';
  }

  @override
  String get statusPledged => 'Pledged';

  @override
  String pledgeFor(String bloodType) {
    return '$bloodType appeal';
  }

  @override
  String get appealStatusClosed => 'Appeal closed';

  @override
  String get appealStatusFulfilled => 'Appeal fulfilled';

  @override
  String get appealStatusExpired => 'Appeal ended';

  @override
  String get pledgeDayPassed => 'Day passed';

  @override
  String get yourNextPledge => 'Your next pledge';

  @override
  String get pledgesNotLoaded => 'Your pledges could not be loaded.';

  @override
  String get noticeWithdrawn => 'This notice was withdrawn';

  @override
  String get volume => 'Volume';

  @override
  String get eventLabel => 'Event';

  @override
  String get locationLabel => 'Location';

  @override
  String get historyTitle => 'Record history';

  @override
  String get historyCreated => 'Recorded';

  @override
  String get historyEdited => 'Corrected';

  @override
  String get historyCancelled => 'Cancelled';

  @override
  String get byStaff => 'Blood bank staff';

  @override
  String get reportProblem => 'Report a problem';

  @override
  String get reportAsk => 'What is wrong with this record?';

  @override
  String get reportReplyTime => 'The blood bank replies within 3 working days.';

  @override
  String get reportSent => 'Your report is sent.';

  @override
  String get reportAgain => 'Report again';

  @override
  String get reportTitle => 'Your report';

  @override
  String get reportSubmitted => 'Submitted';

  @override
  String get reportProcessing => 'Being looked at';

  @override
  String get reportMoreTime => 'More time needed';

  @override
  String get reportResolved => 'Answered';

  @override
  String reportDue(String date) {
    return 'Reply by $date';
  }

  @override
  String get reportCorrected => 'The record was corrected.';

  @override
  String get reportConfirmed => 'The record was checked and is correct.';

  @override
  String get helpContact => 'Help & Contact';

  @override
  String get helpIntro =>
      'Contact the blood bank about your record, your account or a donation.';

  @override
  String get phone => 'Phone';

  @override
  String get officeHours => 'Office hours';

  @override
  String get notProvided => 'Not provided yet';

  @override
  String get accountSettings => 'Account settings';

  @override
  String get nameWrongNote =>
      'Is your name or IC wrong? Ask the blood bank to correct it.';

  @override
  String get changePassword => 'Change password';

  @override
  String get currentPassword => 'Current password';

  @override
  String get newPassword => 'New password';

  @override
  String get passwordChanged => 'Your password is changed.';

  @override
  String get changeEmail => 'Change email';

  @override
  String get newEmail => 'New email';

  @override
  String currentEmail(String email) {
    return 'Current email: $email';
  }

  @override
  String get changeEmailNote =>
      'We send a link to the new address. Your email changes only once you open it; then sign in again with the new one.';

  @override
  String emailLinkSent(String email) {
    return 'Link sent to $email. Check your spam folder too.';
  }

  @override
  String get signOutQuestion => 'Sign out?';

  @override
  String get signOutMessage =>
      'You need your email and password to sign in again. Reminders on this phone stop.';

  @override
  String qrClockWrong(int minutes) {
    return 'This phone\'s time is off by about $minutes minutes, so staff may not be able to scan this code. Set the phone\'s time to automatic.';
  }

  @override
  String get fullOnlineNote =>
      'All online places are taken. Ask the blood bank first whether there are still places at the event.';

  @override
  String get nearestNeedsLocation =>
      '“Nearest” needs your location, which is turned off.';

  @override
  String get nearestNoPosition =>
      'Your location could not be found, so “Nearest” cannot be used.';

  @override
  String get locationBlockedInBrowser =>
      'Your browser blocks location for this site, so “Nearest” cannot be used. Allow it in the browser\'s site settings, then try again.';

  @override
  String get turnOnLocation => 'Turn on location';

  @override
  String reminderPledgeNightTitle(String bloodType) {
    return 'Tomorrow you pledged to donate for the $bloodType appeal';
  }

  @override
  String reminderPledgeNightBody(String hospital) {
    return '$hospital. Sleep well tonight, eat a proper meal and bring your IC or passport.';
  }

  @override
  String get checksTitle => 'Your checks that day';

  @override
  String get checkWeight => 'Weight';

  @override
  String get checkHaemoglobin => 'Haemoglobin';

  @override
  String get checkBloodPressure => 'Blood pressure';

  @override
  String checkRange(String range) {
    return 'National Blood Centre range: $range';
  }

  @override
  String checkAtLeast(String value) {
    return 'at least $value';
  }

  @override
  String checkMenWomen(String men, String women) {
    return '$men (men), $women (women)';
  }

  @override
  String get checksNote =>
      'These are only the numbers measured that day, not a diagnosis. If you have questions, contact the blood bank.';

  @override
  String get aftercareTitle => 'After your donation';

  @override
  String get aftercareUnwell => 'If you feel unwell, contact the blood bank.';

  @override
  String get callBloodBank => 'Call the blood bank';

  @override
  String get deferralLabel => 'Deferral';

  @override
  String get deferralDate => 'Date';

  @override
  String get reasonLabel => 'Reason';

  @override
  String get donateAgainFrom => 'You may donate again from';

  @override
  String get viewDetails => 'View details';

  @override
  String get deferralGone => 'This deferral was cancelled or no longer exists.';

  @override
  String get deferralsNotLoaded => 'Your deferrals could not be loaded.';

  @override
  String get deferralLowHaemoglobin => 'Low haemoglobin';

  @override
  String get deferralLowWeight => 'Under 45 kg';

  @override
  String get deferralBloodPressure => 'Blood pressure out of range';

  @override
  String get deferralUnwell => 'Unwell or recent illness';

  @override
  String get deferralMedication => 'On medication';

  @override
  String get deferralProcedure => 'Recent tattoo, piercing or surgery';

  @override
  String get deferralTravel => 'Recent travel abroad';

  @override
  String get deferralOther => 'Other';

  @override
  String get donationHours => 'Donation hours';

  @override
  String get contactBeforeGoing =>
      'Please contact the blood bank before you go.';
}
