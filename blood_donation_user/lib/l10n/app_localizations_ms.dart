// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Malay (`ms`).
class AppLocalizationsMs extends AppLocalizations {
  AppLocalizationsMs([String locale = 'ms']) : super(locale);

  @override
  String get appTitle => 'Derma Darah';

  @override
  String get home => 'Utama';

  @override
  String get events => 'Acara';

  @override
  String get emergency => 'Rayuan';

  @override
  String get profile => 'Profil';

  @override
  String get login => 'Log Masuk';

  @override
  String get register => 'Daftar';

  @override
  String get email => 'Emel';

  @override
  String get password => 'Kata Laluan';

  @override
  String get confirmPassword => 'Sahkan Kata Laluan';

  @override
  String get passwordsDoNotMatch => 'Kata laluan tidak sepadan';

  @override
  String get fullName => 'Nama Penuh';

  @override
  String get icPassport => 'No. IC / Pasport';

  @override
  String get identityCard => 'Kad Pengenalan';

  @override
  String get passport => 'Pasport';

  @override
  String get icNumber => 'Nombor IC';

  @override
  String get passportNumber => 'Nombor Pasport';

  @override
  String get selectCountry => 'Pilih Negara';

  @override
  String get searchCountry => 'Cari negara...';

  @override
  String get forgotPassword => 'Lupa Kata Laluan?';

  @override
  String get forgotPasswordMessage =>
      'Masukkan alamat emel anda dan kami akan menghantar pautan untuk menetapkan semula kata laluan anda.';

  @override
  String get resetLinkSent =>
      'Pautan tetapan semula kata laluan telah dihantar ke emel anda.';

  @override
  String get send => 'Hantar';

  @override
  String get dateOfBirth => 'Tarikh Lahir';

  @override
  String get bloodType => 'Jenis Darah';

  @override
  String get address => 'Alamat';

  @override
  String get addressLine1 => 'Alamat Baris 1';

  @override
  String get addressLine2 => 'Alamat Baris 2';

  @override
  String get postcode => 'Poskod';

  @override
  String get city => 'Bandar';

  @override
  String get state => 'Negeri';

  @override
  String get mobile => 'No. Telefon';

  @override
  String get race => 'Bangsa';

  @override
  String get completeProfile => 'Lengkapkan Profil Anda';

  @override
  String get completeProfileMessage =>
      'Sila isi butiran anda untuk melengkapkan profil anda.';

  @override
  String get save => 'Simpan';

  @override
  String get cancel => 'Batal';

  @override
  String get book => 'Tempah Sekarang';

  @override
  String get booked => 'Ditempah';

  @override
  String get eventDetails => 'Butiran Acara';

  @override
  String get organizer => 'Penganjur';

  @override
  String spotsLeft(int count) {
    return '$count tempat lagi';
  }

  @override
  String get full => 'Penuh';

  @override
  String get emergencyBloodRequest => 'Rayuan Darah';

  @override
  String get cannotOpenLink => 'Tidak dapat membukanya pada telefon ini.';

  @override
  String shareEventText(
      String name, String when, String place, String link, String app) {
    return 'Jom derma darah bersama saya! 🩸\n$name\n$when\n$place\nArah: $link\nBuka dalam aplikasi: $app';
  }

  @override
  String shareAppealText(String hospital, String bloodType, String deadline,
      String donorTypes, String link, String app) {
    return 'Segera: $hospital memerlukan darah $bloodType sebelum $deadline. Penderma $donorTypes boleh membantu. Sila kongsi. 🩸\nArah: $link\nBuka dalam aplikasi: $app';
  }

  @override
  String calendarEventDetails(String organizer) {
    return 'Derma darah anjuran $organizer. Tidur secukupnya malam sebelumnya, makan sebelum pergi, dan bawa IC atau pasport anda.';
  }

  @override
  String get cannotOpenMaps =>
      'Tidak dapat membuka aplikasi peta pada telefon ini.';

  @override
  String get matchesYourBlood => 'Sepadan dengan jenis darah anda';

  @override
  String get donationHistory => 'Sejarah Derma';

  @override
  String get donationDate => 'Tarikh Derma';

  @override
  String get noDonations => 'Tiada rekod derma lagi';

  @override
  String get myBookings => 'Tempahan Saya';

  @override
  String get myQrCode => 'Kod QR Saya';

  @override
  String get showToAdmin => 'Tunjukkan kepada penganjur';

  @override
  String get donationTips => 'Tips Derma Darah';

  @override
  String get beforeDonation => 'Sebelum Derma';

  @override
  String get duringDonation => 'Semasa Derma';

  @override
  String get afterDonation => 'Selepas Derma';

  @override
  String get mustDo => 'Wajib Dilakukan';

  @override
  String get dontDo => 'Jangan Dilakukan';

  @override
  String get notifications => 'Pemberitahuan';

  @override
  String get noNotifications => 'Tiada pemberitahuan lagi';

  @override
  String get markAllRead => 'Tandai Semua Dibaca';

  @override
  String get language => 'Bahasa';

  @override
  String get english => 'English';

  @override
  String get malay => 'Bahasa Melayu';

  @override
  String get logout => 'Log Keluar';

  @override
  String welcomeBack(String name) {
    return 'Selamat kembali, $name';
  }

  @override
  String urgentBloodNeeded(String bloodType) {
    return 'Darah $bloodType Diperlukan';
  }

  @override
  String get noAccount => 'Belum ada akaun?';

  @override
  String get alreadyHaveAccount => 'Sudah ada akaun?';

  @override
  String get registerNow => 'Daftar Sekarang';

  @override
  String get cancelBooking => 'Batal Tempahan';

  @override
  String get cancelBookingConfirm =>
      'Adakah anda pasti mahu membatalkan tempahan ini?';

  @override
  String get cancelled => 'Dibatalkan';

  @override
  String get upcoming => 'Akan Datang';

  @override
  String get past => 'Lepas';

  @override
  String get noUpcomingBookings => 'Tiada tempahan atau ikrar akan datang';

  @override
  String get noPastBookings => 'Tiada tempahan atau ikrar lepas';

  @override
  String get editProfile => 'Sunting Profil';

  @override
  String get profileUpdated => 'Profil berjaya dikemas kini';

  @override
  String get selectDateOfBirth => 'Pilih tarikh lahir';

  @override
  String get tapToSelect => 'Tekan untuk pilih';

  @override
  String get wholeBlood => 'Darah Penuh';

  @override
  String get componentDonation => 'Derma Komponen';

  @override
  String get nextEligibleDate => 'Tarikh layak seterusnya';

  @override
  String get searchEvents => 'Cari acara...';

  @override
  String get filter => 'Filter';

  @override
  String get eligibleToDonate => 'Layak menderma';

  @override
  String get recoveryPeriod => 'Tempoh pemulihan';

  @override
  String get eventAvailable => 'Acara tersedia';

  @override
  String get alreadyBooked => 'Sudah Ditempah';

  @override
  String get viewMyBookings => 'Lihat Tempahan Saya';

  @override
  String get clearFilter => 'Padam Tapis';

  @override
  String get selectDate => 'Pilih tarikh untuk tapis acara';

  @override
  String get compatibleDonors => 'Penderma Serasi';

  @override
  String get appGuide => 'Panduan Aplikasi';

  @override
  String get guideRegisterTitle => 'Bagaimana Mendaftar?';

  @override
  String get guideRegisterStep1 =>
      'Tekan \"Daftar Sekarang\" di skrin log masuk dan masukkan emel serta kata laluan anda.';

  @override
  String get guideRegisterStep2 =>
      'Isi butiran peribadi: nama penuh, IC/Pasport, jenis darah, dan maklumat hubungan.';

  @override
  String get guideRegisterStep3 =>
      'Benarkan akses lokasi supaya kami boleh mencadangkan acara derma darah berdekatan.';

  @override
  String get guideRegisterStep4 =>
      'Sedia! Anda kini boleh melayari acara dan mula menderma.';

  @override
  String get guideBookTitle => 'Bagaimana Menempah Temujanji?';

  @override
  String get guideBookStep1 =>
      'Pergi ke tab Acara untuk melihat semua acara derma darah yang akan datang.';

  @override
  String get guideBookStep2 =>
      'Tekan acara untuk melihat butirannya — tarikh, masa, lokasi, dan tempat tersedia.';

  @override
  String get guideBookStep3 =>
      'Tekan \"Tempah Sekarang\" untuk menempah slot anda. Anda akan menerima pengesahan.';

  @override
  String get guideBookStep4 =>
      'Pada hari tersebut, tunjukkan kod QR anda (dari Utama atau Profil) kepada penganjur.';

  @override
  String get guideEmergencyTitle => 'Bagaimana Rayuan Darah Berfungsi?';

  @override
  String get guideEmergencyStep1 =>
      'Apabila bank darah kekurangan sesuatu jenis darah, ia akan membuat rayuan.';

  @override
  String get guideEmergencyStep2 =>
      'Jika jenis darah anda boleh membantu dan anda tinggal berdekatan, anda akan menerima pemberitahuan.';

  @override
  String get guideEmergencyStep3 =>
      'Buka rayuan di tab Rayuan, tekan \"Saya akan menderma\" dan pilih hari anda akan pergi.';

  @override
  String get guideEmergencyStep4 =>
      'Pergi ke bank darah dengan IC anda. Derma anda dikira untuk rayuan tersebut.';

  @override
  String get guideQrTitle => 'Bagaimana Menggunakan Kod QR Saya?';

  @override
  String get guideQrStep1 =>
      'Kod QR unik anda boleh didapati di halaman Utama atau dalam Profil anda.';

  @override
  String get guideQrStep2 =>
      'Tunjukkan kod QR ini kepada penganjur acara apabila anda tiba untuk menderma.';

  @override
  String get guideQrStep3 =>
      'Penganjur akan mengimbasnya untuk mengesahkan identiti anda dan merekod derma anda.';

  @override
  String get guideNotifTitle => 'Bagaimana Pemberitahuan Berfungsi?';

  @override
  String get guideNotifStep1 =>
      'Anda akan menerima pemberitahuan untuk acara baru berdekatan dan rayuan darah.';

  @override
  String get guideNotifStep2 =>
      'Tekan pemberitahuan untuk membuka acara atau rayuan secara terus.';

  @override
  String get guideNotifStep3 =>
      'Gunakan \"Tandai Semua Dibaca\" untuk mengosongkan lencana pemberitahuan belum dibaca.';

  @override
  String get stateFilter => 'Negeri';

  @override
  String get allStates => 'Semua Negeri';

  @override
  String get eventsMap => 'Peta Acara';

  @override
  String get errEmailOrPassword => 'E-mel atau kata laluan salah';

  @override
  String get errAccountDisabled => 'Akaun ini telah dinyahaktifkan.';

  @override
  String get errTooManyAttempts =>
      'Terlalu banyak percubaan gagal. Sila cuba lagi kemudian.';

  @override
  String get errNetwork =>
      'Tiada sambungan. Semak internet anda dan cuba lagi.';

  @override
  String get errEmailInUse => 'E-mel ini sudah didaftarkan. Cuba log masuk.';

  @override
  String get errInvalidEmail => 'Format e-mel tidak betul.';

  @override
  String get errWeakPassword =>
      'Kata laluan terlalu lemah. Gunakan sekurang-kurangnya 8 aksara, dengan huruf dan nombor.';

  @override
  String get errRegistration =>
      'Pendaftaran gagal. Sila semak butiran anda dan cuba lagi.';

  @override
  String get qrRefreshes =>
      'Kod ini bertukar setiap 30 saat, jadi sila tunjukkan dari aplikasi, bukan tangkapan skrin.';

  @override
  String get errIdentityTaken =>
      'Akaun dengan nombor IC atau pasport ini sudah wujud. Sila log masuk ke akaun tersebut, atau gunakan Lupa Kata Laluan jika anda terlupa kata laluan.';

  @override
  String get registrationFailed => 'Pendaftaran Gagal';

  @override
  String get personalInfo => 'Maklumat Peribadi';

  @override
  String get account => 'Akaun';

  @override
  String get icMustBe12 => 'No. IC mesti tepat 12 digit';

  @override
  String get mobileInvalid =>
      'Masukkan nombor telefon bimbit Malaysia, cth. 12 345 6789';

  @override
  String get passwordRule =>
      'Sekurang-kurangnya 8 aksara, dengan huruf dan nombor';

  @override
  String get verifyEmailTitle => 'Sahkan e-mel anda';

  @override
  String verifyEmailBody(String email) {
    return 'Kami telah menghantar pautan ke $email. Bukanya supaya anda boleh menetapkan semula kata laluan jika terlupa.';
  }

  @override
  String get resendEmail => 'Hantar semula';

  @override
  String get iHaveVerified => 'Saya sudah sahkan';

  @override
  String verificationSent(String email) {
    return 'E-mel pengesahan dihantar ke $email. Semak juga folder spam.';
  }

  @override
  String get notVerifiedYet =>
      'Belum disahkan. Buka pautan dalam e-mel, kemudian cuba lagi.';

  @override
  String get privacyNotice => 'Notis privasi';

  @override
  String get privacyAgree =>
      'Saya telah membaca notis privasi dan bersetuju pusat darah menggunakan data peribadi saya, termasuk butiran kesihatan saya, seperti yang diterangkan.';

  @override
  String get privacyAgreeRequired =>
      'Anda perlu bersetuju dengan notis privasi untuk mendaftar.';

  @override
  String get readPrivacyNotice => 'Baca notis privasi';

  @override
  String get privacyPleaseAgree =>
      'Sila baca notis privasi kami dan bersetuju untuk terus menggunakan aplikasi.';

  @override
  String get privacyAccept => 'Setuju dan teruskan';

  @override
  String get privacyDecline => 'Tolak';

  @override
  String get privacyDeclineMessage =>
      'Tanpa persetujuan anda, kami tidak dapat meneruskan penggunaan akaun penderma anda. Anda akan dilog keluar. Anda boleh bersetuju apabila log masuk kali seterusnya, atau padam akaun anda di Profil.';

  @override
  String privacyVersion(String version) {
    return 'Versi $version';
  }

  @override
  String get donationReminders => 'Peringatan derma';

  @override
  String get donationRemindersDesc =>
      'Malam sebelum dan 2 jam sebelum acara yang ditempah, malam sebelum dan pagi hari ikrar anda, dan hari anda boleh menderma semula';

  @override
  String get reminderNightBeforeTitle => 'Anda menderma darah esok';

  @override
  String reminderNightBeforeBody(String time, String place) {
    return '$time di $place. Tidur secukupnya malam ini, dan makan dengan baik serta minum banyak air sebelum datang.';
  }

  @override
  String reminderStartingSoonTitle(String time) {
    return 'Derma darah anda pada $time';
  }

  @override
  String reminderStartingSoonBody(String event, String place) {
    return '$event · $place. Bawa IC atau pasport anda.';
  }

  @override
  String reminderPledgeTitle(String bloodType) {
    return 'Hari ini anda berikrar untuk menderma bagi rayuan $bloodType';
  }

  @override
  String reminderPledgeBody(String hospital) {
    return '$hospital menanti anda. Bawa IC atau pasport, dan makan sebelum pergi.';
  }

  @override
  String pledgedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count penderma telah berikrar',
      one: '1 penderma telah berikrar',
    );
    return '$_temp0';
  }

  @override
  String get reminderEligibleTitle => 'Anda boleh menderma darah semula';

  @override
  String get reminderEligibleBody =>
      'Tempoh pemulihan anda sudah tamat. Cari acara derma darah berhampiran anda.';

  @override
  String get icBadDate =>
      '6 digit pertama IC ialah tarikh lahir (YYMMDD). Semak nombor tersebut.';

  @override
  String get dobFromIc => 'Diambil daripada nombor IC anda';

  @override
  String get required => 'Wajib';

  @override
  String get donationDetail => 'Butiran Derma';

  @override
  String get donationNotFound => 'Rekod derma tidak dijumpai';

  @override
  String get donationCancelledTitle => 'Derma Dibatalkan';

  @override
  String get donationCancelledByAdmin =>
      'Pusat darah telah membatalkan rekod derma ini.';

  @override
  String get donationInformation => 'Maklumat Derma';

  @override
  String get donationTypeLabel => 'Jenis Derma';

  @override
  String get eventInformation => 'Maklumat Acara';

  @override
  String get noEmergencyRequests =>
      'Tiada rayuan darah buat masa ini. Anda akan dimaklumkan apabila bank darah memerlukan jenis darah anda.';

  @override
  String bloodTypeIncompatible(String bloodType) {
    return 'Jenis darah anda ($bloodType) tidak boleh diberikan untuk rayuan ini.';
  }

  @override
  String respondedMessage(String date) {
    return 'Terima kasih! Anda berjanji untuk menderma pada $date.';
  }

  @override
  String get canYouDonate =>
      'Boleh anda menderma? Pilih hari anda akan pergi ke bank darah.';

  @override
  String get iCanDonate => 'Saya akan menderma';

  @override
  String get iCanNoLongerDonate => 'Saya tidak dapat pergi lagi';

  @override
  String get noUpcomingEvents => 'Tiada acara akan datang';

  @override
  String get youCanDonateNow => 'Anda boleh menderma sekarang';

  @override
  String get nextDonationFrom => 'Derma seterusnya dari';

  @override
  String get eligible => 'Layak';

  @override
  String get deferredNextDonationFrom =>
      'Ditangguhkan semasa lawatan terakhir - derma seterusnya dari';

  @override
  String get deferredLabel => 'Ditangguhkan daripada menderma';

  @override
  String get contactBloodBank => 'Hubungi pusat darah';

  @override
  String donationsCount(int count) {
    return '$count derma';
  }

  @override
  String mlGiven(int ml) {
    return '$ml ml didermakan';
  }

  @override
  String get today => 'Hari ini';

  @override
  String get tomorrow => 'Esok';

  @override
  String get needBloodType =>
      'Sila tambah jenis darah anda dalam profil dahulu.';

  @override
  String tooYoung(int age) {
    return 'Penderma mesti berumur sekurang-kurangnya $age tahun.';
  }

  @override
  String tooOldFirstTime(int age) {
    return 'Penderma kali pertama mestilah berumur $age tahun atau ke bawah. Jika anda pernah menderma darah, minta pusat darah menambah derma itu ke rekod anda.';
  }

  @override
  String underweight(int kg) {
    return 'Penderma mestilah seberat sekurang-kurangnya $kg kg. Kemas kini berat anda dalam profil jika ia telah berubah.';
  }

  @override
  String get weightKg => 'Berat (kg)';

  @override
  String get weightInvalid =>
      'Masukkan berat anda dalam kg, antara 30 dan 250.';

  @override
  String get papersToBring => 'Bawa dokumen ini pada hari tersebut';

  @override
  String get paperParentalConsent =>
      'Kebenaran bertulis daripada ibu bapa atau penjaga, kerana anda berumur 17 tahun.';

  @override
  String get paperMedicalClearance =>
      'Keputusan pemeriksaan kesihatan tahunan atau surat doktor yang menyatakan anda sihat untuk menderma, kerana anda berumur lebih 60 tahun.';

  @override
  String get papersCheckedOnSite =>
      'Petugas akan memeriksanya di kaunter pendaftaran; tanpanya anda tidak boleh menderma.';

  @override
  String get papersWillBring => 'Saya akan bawa';

  @override
  String tooOld(int age) {
    return 'Penderma mesti berumur $age tahun atau ke bawah.';
  }

  @override
  String canDonateFrom(String date) {
    return 'Anda boleh menderma semula mulai $date.';
  }

  @override
  String get deleteAccount => 'Padam Akaun';

  @override
  String get deleteAccountQuestion => 'Padam Akaun?';

  @override
  String get deleteAccountWarning =>
      'Ini memadam profil dan log masuk anda secara kekal, serta membatalkan tempahan dan ikrar anda. Tindakan ini tidak boleh dibatalkan. Had bila anda boleh menderma kekal dengan IC atau pasport anda, demi keselamatan anda dan pesakit.';

  @override
  String get enterPasswordToConfirm =>
      'Sila masukkan kata laluan anda untuk mengesahkan.';

  @override
  String get accountDeleted => 'Akaun anda telah dipadam.';

  @override
  String get incorrectPassword => 'Kata laluan salah.';

  @override
  String get delete => 'Padam';

  @override
  String get bloodTypeLocked =>
      'Menunggu pengesahan makmal. Jika salah, sila hubungi pusat darah.';

  @override
  String get bloodTypeConfirmedByBank =>
      'Disahkan oleh makmal. Jika salah, sila hubungi pusat darah.';

  @override
  String get confirmedByBloodBank => 'Disahkan makmal';

  @override
  String get tipHydrateTitle => 'Minum Air Secukupnya';

  @override
  String get tipHydrateDesc =>
      'Minum banyak air sebelum menderma — sekurang-kurangnya 2-3 gelas.';

  @override
  String get tipEatTitle => 'Makan dengan Baik';

  @override
  String get tipEatDesc =>
      'Ambil makanan sihat 2-3 jam sebelum menderma. Elakkan makanan berlemak.';

  @override
  String get tipSleepTitle => 'Tidur Secukupnya';

  @override
  String get tipSleepDesc => 'Tidur 7-8 jam pada malam sebelumnya.';

  @override
  String get tipExerciseTitle => 'Elakkan Senaman Berat';

  @override
  String get tipExerciseDesc => 'Elakkan senaman berat pada hari menderma.';

  @override
  String get tipIdTitle => 'Bawa Kad Pengenalan';

  @override
  String get tipIdDesc => 'Bawa IC/Pasport dan kad penderma darah jika ada.';

  @override
  String get tipRelaxTitle => 'Bertenang';

  @override
  String get tipRelaxDesc =>
      'Tarik nafas perlahan dan dalam. Proses ini mengambil masa kira-kira 10-15 minit.';

  @override
  String get tipBallTitle => 'Picit Bola';

  @override
  String get tipBallDesc =>
      'Jika diberi bola tekanan, picit secara berkala untuk membantu aliran darah.';

  @override
  String get tipSpeakTitle => 'Beritahu Kakitangan';

  @override
  String get tipSpeakDesc =>
      'Beritahu kakitangan segera jika anda berasa pening, lemah atau tidak sihat.';

  @override
  String get tipRestTitle => 'Rehat selama 15 Minit';

  @override
  String get tipRestDesc =>
      'Duduk dan berehat selepas menderma. Ambil snek dan minuman.';

  @override
  String get tipFluidsTitle => 'Minum Cecair';

  @override
  String get tipFluidsDesc =>
      'Minum lebih banyak cecair dalam tempoh 24-48 jam berikutnya.';

  @override
  String get tipBandageTitle => 'Kekalkan Pembalut';

  @override
  String get tipBandageDesc => 'Kekalkan pembalut sekurang-kurangnya 4-5 jam.';

  @override
  String get tipAlcoholTitle => 'Elakkan Alkohol';

  @override
  String get tipAlcoholDesc =>
      'Jangan minum alkohol sekurang-kurangnya 24 jam selepas menderma.';

  @override
  String get tipHealthyTitle => 'Sihat';

  @override
  String get tipHealthyDesc =>
      'Anda mesti sihat dan berasa baik pada hari tersebut.';

  @override
  String get tipAgeTitle => 'Syarat Umur';

  @override
  String get tipAgeDesc =>
      'Anda mesti berumur 17 hingga 70 tahun. Pada umur 17 anda perlukan kebenaran bertulis ibu bapa; penderma kali pertama mestilah berumur 60 tahun atau ke bawah. Penderma tetap yang berumur lebih 60 tahun perlukan laporan pemeriksaan perubatan tahunan atau surat doktor.';

  @override
  String get tipWeightTitle => 'Syarat Berat Badan';

  @override
  String get tipWeightDesc =>
      'Berat badan anda mesti sekurang-kurangnya 45 kg.';

  @override
  String get tipWaitTitle => 'Tempoh Antara Derma';

  @override
  String get tipWaitDesc =>
      'Tunggu sekurang-kurangnya 90 hari antara derma darah penuh (14 hari selepas derma komponen).';

  @override
  String get tipSickTitle => 'Jangan Menderma Jika Sakit';

  @override
  String get tipSickDesc =>
      'Jangan menderma jika anda selsema, influenza atau demam.';

  @override
  String get tipMedsTitle => 'Semak Ubat-ubatan';

  @override
  String get tipMedsDesc =>
      'Selepas antibiotik, tunggu 2 minggu dari dos terakhir. Ubat lain juga mungkin menghalang anda daripada menderma, jadi maklumkan ubat anda kepada kakitangan.';

  @override
  String get tipPregnancyTitle => 'Kehamilan';

  @override
  String get tipPregnancyDesc => 'Jangan menderma jika hamil atau menyusu.';

  @override
  String get tipSurgeryTitle => 'Pembedahan Baru-baru Ini';

  @override
  String get tipSurgeryDesc =>
      'Tunggu sekurang-kurangnya 6 bulan selepas pembedahan besar, atau 3 bulan selepas pembedahan kecil.';

  @override
  String get tipAcupunctureTitle => 'Akupunktur';

  @override
  String get tipAcupunctureDesc => 'Tunggu 3 bulan selepas akupunktur.';

  @override
  String get tipAskFirstTitle => 'Tatu, Tindik atau Bersalin';

  @override
  String get tipAskFirstDesc => 'Sila tanya pusat darah dahulu.';

  @override
  String get tipsSource =>
      'Sumber: Pusat Darah Negara (pdn.gov.my), dikemas kini 4 Februari 2026.';

  @override
  String get confirmWithPassword => 'Kata laluan anda';

  @override
  String get bloodBank => 'Bank darah';

  @override
  String unitsProgress(int collected, int needed) {
    return '$collected daripada $needed penderma telah menderma';
  }

  @override
  String get neededBy => 'Diperlukan sebelum';

  @override
  String get urgencyCritical => 'Kritikal';

  @override
  String get urgencyHigh => 'Segera';

  @override
  String get notesForDonors => 'Nota daripada bank darah';

  @override
  String get appealClosedMessage =>
      'Rayuan ini tidak lagi menerima penderma. Terima kasih atas sokongan anda.';

  @override
  String get appealFulfilledMessage =>
      'Rayuan ini telah mendapat semua penderma yang diperlukan. Terima kasih!';

  @override
  String recoveringPastDeadline(String date) {
    return 'Anda boleh menderma semula mulai $date, selepas rayuan ini tamat.';
  }

  @override
  String get appealNotFound => 'Rayuan ini tidak lagi tersedia.';

  @override
  String bookingTooClose(String date, int days) {
    return 'Anda sudah mempunyai tempahan pada $date. Derma mesti sekurang-kurangnya $days hari selang, jadi batalkan tempahan itu dahulu.';
  }

  @override
  String deferredUntil(String date) {
    return 'Anda ditangguhkan semasa lawatan terakhir. Anda boleh menderma semula mulai $date.';
  }

  @override
  String get deferredForGood =>
      'Anda ditangguhkan daripada menderma semasa lawatan terakhir. Sila hubungi pusat darah sebelum menderma semula.';

  @override
  String recoveryDaysLeft(int days) {
    return '$days hari pemulihan lagi';
  }

  @override
  String ofDays(int total) {
    return '/ $total hari';
  }

  @override
  String get seeAll => 'Lihat semua';

  @override
  String get drivesNearYou => 'Acara berdekatan';

  @override
  String urgentNeed(String bloodType) {
    return '$bloodType diperlukan segera';
  }

  @override
  String get showMap => 'Peta';

  @override
  String get sortSoonest => 'Paling awal';

  @override
  String get sortNearest => 'Paling dekat';

  @override
  String get noMatchingEvents => 'Tiada acara yang sepadan dengan carian anda';

  @override
  String get done => 'Selesai';

  @override
  String get aboutEvent => 'Tentang acara ini';

  @override
  String get calendarShort => 'Kalendar';

  @override
  String get shareShort => 'Kongsi';

  @override
  String get whereLabel => 'Lokasi';

  @override
  String get yourNextBooking => 'Tempahan anda seterusnya';

  @override
  String get retry => 'Cuba lagi';

  @override
  String get goBack => 'Kembali';

  @override
  String get notNow => 'Bukan sekarang';

  @override
  String get close => 'Tutup';

  @override
  String get openLabel => 'Buka';

  @override
  String get errTryAgain => 'Sesuatu tidak kena. Sila cuba lagi.';

  @override
  String get errNotAllowed =>
      'Ini tidak diterima. Tutup halaman ini, buka semula dan cuba lagi.';

  @override
  String get finishRegistration => 'Selesaikan pendaftaran';

  @override
  String get finishRegistrationBody =>
      'Log masuk anda sudah ada, tetapi butiran anda belum disimpan. Isi butiran untuk meneruskan.';

  @override
  String get unknownBloodType => 'Tidak diketahui (belum diuji)';

  @override
  String get unknownBloodTypeNote =>
      'Anda tidak akan menerima pemberitahuan rayuan buat masa ini. Makmal akan mengesahkan jenis darah anda selepas derma pertama.';

  @override
  String get selfReported => 'Dilaporkan sendiri';

  @override
  String get remindersAskTitle => 'Mahu kami ingatkan anda?';

  @override
  String get remindersAskBody =>
      'Telefon ini boleh mengingatkan anda pada malam sebelumnya dan sejurus sebelum anda menderma. Telefon anda akan meminta kebenaran untuk pemberitahuan.';

  @override
  String get remindersAskYes => 'Ingatkan saya';

  @override
  String get remindersOff =>
      'Pemberitahuan dimatikan pada telefon ini, jadi peringatan tidak akan muncul.';

  @override
  String get openSettings => 'Buka tetapan';

  @override
  String get deactivatedTitle => 'Akaun dinyahaktifkan';

  @override
  String get deactivatedBody =>
      'Anda tidak boleh menempah acara atau berikrar untuk rayuan. Anda masih boleh melihat rekod dan membatalkan tempahan anda.';

  @override
  String get deactivatedReason =>
      'Akaun anda dinyahaktifkan, jadi anda tidak boleh menempah atau berikrar. Sila hubungi pusat darah.';

  @override
  String reasonLine(String reason) {
    return 'Sebab: $reason';
  }

  @override
  String get cannotConfirm => 'Tidak dapat disahkan sekarang';

  @override
  String get cannotConfirmBody =>
      'Kami tidak dapat menyemak sama ada ada apa-apa yang menghalang anda menderma. Semak sambungan anda dan cuba lagi.';

  @override
  String get notEligibleNow => 'Anda belum boleh menderma';

  @override
  String notThatDayYet(String date) {
    return 'Anda belum boleh menderma pada hari ini (mulai $date)';
  }

  @override
  String get statusAttended => 'Hadir';

  @override
  String get statusEnded => 'Tamat';

  @override
  String get eventCancelled => 'Acara dibatalkan';

  @override
  String get eventNotFound => 'Acara ini tidak wujud.';

  @override
  String get eventClosedNow => 'Acara ini tidak lagi menerima tempahan.';

  @override
  String get eventFullNow => 'Tempat terakhir baru sahaja diambil.';

  @override
  String get bookingDone => 'Tempahan berjaya. Jumpa di sana!';

  @override
  String get bookingCancelled => 'Tempahan anda telah dibatalkan.';

  @override
  String tooCloseTitle(int days) {
    return 'Kurang daripada $days hari selang';
  }

  @override
  String bookingNearPledge(String date) {
    return 'Anda berikrar untuk menderma bagi satu rayuan pada $date. Jika anda menderma pada salah satu hari ini, anda mungkin tidak boleh menderma pada hari yang satu lagi.';
  }

  @override
  String pledgeNearBooking(String date) {
    return 'Anda ada tempahan acara pada $date. Jika anda menderma pada salah satu hari ini, anda mungkin tidak boleh menderma pada hari yang satu lagi.';
  }

  @override
  String get continueAnyway => 'Teruskan juga';

  @override
  String lowStockNeed(String bloodType) {
    return 'Stok darah $bloodType rendah';
  }

  @override
  String get appealTypeEmergency => 'Kecemasan';

  @override
  String get appealTypeLowInventory => 'Stok rendah';

  @override
  String shareAppealTextNormal(String hospital, String bloodType,
      String deadline, String donorTypes, String link, String app) {
    return '$hospital memerlukan darah $bloodType sebelum $deadline. Penderma $donorTypes boleh membantu. Sila kongsi. 🩸\nArah: $link\nBuka dalam aplikasi: $app';
  }

  @override
  String get donorNotesTitle => 'Sebelum menderma';

  @override
  String get donorNote1 => 'Bawa IC anda. Warga asing bawa pasport.';

  @override
  String get donorNote2 =>
      'Makan dengan baik, minum banyak air dan tidur secukupnya.';

  @override
  String get donorNote3 => 'Tidak sihat? Sila jangan datang.';

  @override
  String pledgeAtCounter(String bloodType) {
    return 'Di kaunter, tunjukkan kod QR anda dan beritahu kakitangan bahawa anda menyahut rayuan $bloodType.';
  }

  @override
  String get changeDate => 'Tukar tarikh';

  @override
  String get pledgeDone => 'Terima kasih! Ikrar anda telah disimpan.';

  @override
  String pledgeMoved(String date) {
    return 'Ikrar anda kini pada $date.';
  }

  @override
  String get pledgeWithdrawn => 'Ikrar anda telah ditarik balik.';

  @override
  String get withdrawPledge => 'Tarik balik ikrar';

  @override
  String get withdrawPledgeConfirm =>
      'Pusat darah menanti anda pada hari itu. Tarik balik ikrar anda? Anda boleh berikrar semula selagi rayuan masih dibuka.';

  @override
  String appealNo(String number) {
    return 'No. $number';
  }

  @override
  String get statusPledged => 'Berikrar';

  @override
  String pledgeFor(String bloodType) {
    return 'Rayuan $bloodType';
  }

  @override
  String get appealStatusClosed => 'Rayuan ditutup';

  @override
  String get appealStatusFulfilled => 'Rayuan dipenuhi';

  @override
  String get appealStatusExpired => 'Rayuan tamat';

  @override
  String get pledgeDayPassed => 'Hari telah berlalu';

  @override
  String get yourNextPledge => 'Ikrar anda seterusnya';

  @override
  String get pledgesNotLoaded => 'Ikrar anda tidak dapat dimuatkan.';

  @override
  String get noticeWithdrawn => 'Pemberitahuan ini telah ditarik balik';

  @override
  String get volume => 'Isipadu';

  @override
  String get eventLabel => 'Acara';

  @override
  String get locationLabel => 'Lokasi';

  @override
  String get historyTitle => 'Sejarah rekod';

  @override
  String get historyCreated => 'Direkodkan';

  @override
  String get historyEdited => 'Dibetulkan';

  @override
  String get historyCancelled => 'Dibatalkan';

  @override
  String get byStaff => 'Kakitangan pusat darah';

  @override
  String get reportProblem => 'Laporkan masalah';

  @override
  String get reportAsk => 'Apa yang salah dengan rekod ini?';

  @override
  String get reportReplyTime =>
      'Pusat darah akan membalas dalam 3 hari bekerja.';

  @override
  String get reportSent => 'Laporan anda telah dihantar.';

  @override
  String get reportAgain => 'Lapor semula';

  @override
  String get reportTitle => 'Laporan anda';

  @override
  String get reportSubmitted => 'Dihantar';

  @override
  String get reportProcessing => 'Sedang diproses';

  @override
  String get reportMoreTime => 'Perlukan lebih masa';

  @override
  String get reportResolved => 'Selesai';

  @override
  String reportDue(String date) {
    return 'Balasan sebelum $date';
  }

  @override
  String get reportCorrected => 'Rekod telah dibetulkan.';

  @override
  String get reportConfirmed => 'Rekod telah disemak dan betul.';

  @override
  String get helpContact => 'Bantuan & Hubungi';

  @override
  String get helpIntro =>
      'Hubungi pusat darah tentang rekod, akaun atau derma anda.';

  @override
  String get phone => 'Telefon';

  @override
  String get officeHours => 'Waktu pejabat';

  @override
  String get notProvided => 'Belum disediakan';

  @override
  String get accountSettings => 'Tetapan akaun';

  @override
  String get nameWrongNote =>
      'Nama atau IC anda salah? Minta pusat darah membetulkannya.';

  @override
  String get changePassword => 'Tukar kata laluan';

  @override
  String get currentPassword => 'Kata laluan semasa';

  @override
  String get newPassword => 'Kata laluan baharu';

  @override
  String get passwordChanged => 'Kata laluan anda telah ditukar.';

  @override
  String get changeEmail => 'Tukar e-mel';

  @override
  String get newEmail => 'E-mel baharu';

  @override
  String currentEmail(String email) {
    return 'E-mel semasa: $email';
  }

  @override
  String get changeEmailNote =>
      'Kami menghantar pautan ke alamat baharu. E-mel anda hanya bertukar setelah anda membukanya; kemudian log masuk semula dengan e-mel baharu.';

  @override
  String emailLinkSent(String email) {
    return 'Pautan dihantar ke $email. Semak juga folder spam.';
  }

  @override
  String get signOutQuestion => 'Log keluar?';

  @override
  String get signOutMessage =>
      'Anda perlukan e-mel dan kata laluan untuk log masuk semula. Peringatan pada telefon ini akan berhenti.';

  @override
  String qrClockWrong(int minutes) {
    return 'Masa telefon ini tersasar kira-kira $minutes minit, jadi kakitangan mungkin tidak dapat mengimbas kod ini. Tetapkan masa telefon kepada automatik.';
  }

  @override
  String get fullOnlineNote =>
      'Tempat dalam talian sudah penuh. Tanya pusat darah dahulu sama ada masih ada tempat di acara.';

  @override
  String get nearestNeedsLocation =>
      '“Paling dekat” memerlukan lokasi anda, yang kini dimatikan.';

  @override
  String get nearestNoPosition =>
      'Lokasi anda tidak dapat dikesan, jadi “Paling dekat” tidak boleh digunakan.';

  @override
  String get locationBlockedInBrowser =>
      'Pelayar anda menyekat lokasi untuk laman ini, jadi “Paling dekat” tidak boleh digunakan. Benarkan dalam tetapan laman pelayar, kemudian cuba lagi.';

  @override
  String get turnOnLocation => 'Hidupkan lokasi';

  @override
  String reminderPledgeNightTitle(String bloodType) {
    return 'Esok anda berikrar untuk menderma bagi rayuan $bloodType';
  }

  @override
  String reminderPledgeNightBody(String hospital) {
    return '$hospital. Tidur secukupnya malam ini, makan dengan baik dan bawa IC atau pasport.';
  }

  @override
  String get checksTitle => 'Pemeriksaan anda pada hari itu';

  @override
  String get checkWeight => 'Berat badan';

  @override
  String get checkHaemoglobin => 'Hemoglobin';

  @override
  String get checkBloodPressure => 'Tekanan darah';

  @override
  String checkRange(String range) {
    return 'Julat Pusat Darah Negara: $range';
  }

  @override
  String checkAtLeast(String value) {
    return 'sekurang-kurangnya $value';
  }

  @override
  String checkMenWomen(String men, String women) {
    return '$men (lelaki), $women (perempuan)';
  }

  @override
  String get checksNote =>
      'Ini hanya bacaan yang diukur pada hari itu, bukan diagnosis. Jika ada soalan, hubungi pusat darah.';

  @override
  String get aftercareTitle => 'Selepas anda menderma';

  @override
  String get aftercareUnwell => 'Jika rasa tidak sihat, hubungi pusat darah.';

  @override
  String get callBloodBank => 'Telefon pusat darah';

  @override
  String get deferralLabel => 'Penangguhan';

  @override
  String get deferralDate => 'Tarikh';

  @override
  String get reasonLabel => 'Sebab';

  @override
  String get donateAgainFrom => 'Boleh menderma semula mulai';

  @override
  String get viewDetails => 'Lihat butiran';

  @override
  String get deferralGone =>
      'Penangguhan ini telah dibatalkan atau tidak lagi wujud.';

  @override
  String get deferralsNotLoaded => 'Penangguhan anda tidak dapat dimuatkan.';

  @override
  String get deferralLowHaemoglobin => 'Hemoglobin rendah';

  @override
  String get deferralLowWeight => 'Berat badan kurang 45 kg';

  @override
  String get deferralBloodPressure => 'Tekanan darah tidak normal';

  @override
  String get deferralUnwell => 'Kurang sihat atau baru sembuh';

  @override
  String get deferralMedication => 'Sedang mengambil ubat';

  @override
  String get deferralProcedure =>
      'Baru bertatu, bertindik atau menjalani pembedahan';

  @override
  String get deferralTravel => 'Baru pulang dari luar negara';

  @override
  String get deferralOther => 'Lain-lain';

  @override
  String get donationHours => 'Waktu menderma';

  @override
  String get contactBeforeGoing => 'Sila hubungi pusat darah sebelum pergi.';
}
