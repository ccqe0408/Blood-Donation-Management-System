/// The notice the Personal Data Protection Act 2010 asks for (section 7):
/// what the app collects, why, who sees it, and the donor's rights. The Act
/// wants it in both Malay and English. Health details are sensitive personal
/// data (section 40), so the donor agrees to them explicitly.
class PrivacyNotice {
  /// Raise this when the notice changes in substance: every donor is then
  /// asked to agree again.
  static const version = '2026-12-21';

  /// Where donors send questions, requests to see or correct their data, and
  /// complaints, until the blood bank's own address is set in the web console.
  static const contactEmail = 'qianer0408@gmail.com';

  static List<PrivacySection> sections(String language, {String email = contactEmail}) => language == 'ms' ? _ms(email) : _en(email);

  static List<PrivacySection> _en(String email) => [
    const PrivacySection('Who we are',
        'This app is run by the blood bank that organises the donation events and emergency appeals you see in it. '
        'We are responsible for the personal data you give us here.'),
    const PrivacySection('What we collect', '''• Who you are: name, IC or passport number (and passport country), date of birth, and race if you give it (optional, only for the blood bank's statistics).
• How to reach you: email, mobile number, home address.
• Your health as a donor: blood type, weight, your donations (each with the weight, haemoglobin and blood pressure measured that day, and the number of the blood bag), and any deferral staff record with its reason (such as low haemoglobin, blood pressure or recent illness) and notes. This is sensitive personal data.
• What you do in the app: bookings, check-ins, pledges to emergency appeals, and the notifications we send you.
• Your location, only if you allow it, to show events near you.
• A device token, so we can send notifications to your phone.'''),
    const PrivacySection('Why we use it', '''• To register you and know who you are at a donation, so the right record is kept.
• To check that giving blood is safe for you and for patients, and when you may give again.
• To manage your bookings, check-in and donation records.
• To tell you about events near you, urgent appeals for your blood type, and reminders.
• To produce statistics for the blood bank, which do not name you.'''),
    const PrivacySection('Where it comes from',
        'From you, and from blood bank staff: they record your donations, any deferral, and confirm your blood type from a lab result.'),
    const PrivacySection('Who sees it', '''• Authorised blood bank staff, through the admin app and web console.
• Google Firebase, which stores the data for us on servers in the United States. Google may only use it to provide that service.
• Authorities, only where the law requires it.
We do not sell your data or use it for advertising.'''),
    const PrivacySection('What you must give',
        'Your name, IC or passport, date of birth, contact details and health details are needed to register and to donate safely. '
        'Without them we cannot accept your donation. Your race and location are optional.'),
    const PrivacySection('Your rights', '''• See and correct your details any time under Profile → Edit profile. A blood type confirmed by the blood bank is corrected by them.
• Turn off reminders in Profile.
• Withdraw your consent by deleting your account in Profile. Your donation and deferral records stay with the blood bank as medical records, as the law requires.
• Ask us for a copy of your data, or complain, by email below.'''),
    const PrivacySection('Keeping it safe',
        'Only you and authorised staff can read your account; this is enforced on our servers. '
        'Data travels encrypted. We keep your account until you delete it. '
        'After you delete it we still keep any limit on your donating (the first day you may donate again, a permanent deferral, or a deactivated account) '
        'with your IC or passport number, without your name, for your safety and the patients\'.'),
    PrivacySection('Contact', 'Questions or requests: $email'),
    const PrivacySection('Changes',
        'If this notice changes, the app will ask you to read and agree to it again before you carry on.'),
  ];

  static List<PrivacySection> _ms(String email) => [
    const PrivacySection('Siapa kami',
        'Aplikasi ini dikendalikan oleh pusat darah yang menganjurkan acara derma dan rayuan kecemasan dalam aplikasi ini. '
        'Kami bertanggungjawab atas data peribadi yang anda berikan di sini.'),
    const PrivacySection('Apa yang kami kumpul', '''• Siapa anda: nama, nombor IC atau pasport (dan negara pasport), tarikh lahir, dan bangsa jika anda berikan (pilihan, hanya untuk statistik pusat darah).
• Cara menghubungi anda: e-mel, nombor telefon bimbit, alamat rumah.
• Kesihatan anda sebagai penderma: jenis darah, berat badan, rekod derma (setiap satu dengan berat badan, hemoglobin dan tekanan darah yang diukur pada hari itu, serta nombor beg darah), serta sebarang penangguhan yang direkod oleh kakitangan beserta sebab (seperti hemoglobin rendah, tekanan darah atau baru sakit) dan catatan. Ini ialah data peribadi sensitif.
• Apa yang anda lakukan dalam aplikasi: tempahan, daftar masuk, ikrar kepada rayuan kecemasan, dan pemberitahuan yang kami hantar.
• Lokasi anda, hanya jika anda benarkan, untuk menunjukkan acara berhampiran.
• Token peranti, supaya kami boleh menghantar pemberitahuan ke telefon anda.'''),
    const PrivacySection('Mengapa kami menggunakannya', '''• Untuk mendaftar dan mengenal pasti anda semasa menderma, supaya rekod yang betul disimpan.
• Untuk memastikan menderma darah selamat bagi anda dan pesakit, dan bila anda boleh menderma semula.
• Untuk mengurus tempahan, daftar masuk dan rekod derma anda.
• Untuk memaklumkan acara berhampiran, rayuan segera bagi jenis darah anda, dan peringatan.
• Untuk menghasilkan statistik bagi pusat darah, tanpa menamakan anda.'''),
    const PrivacySection('Dari mana datangnya',
        'Daripada anda, dan daripada kakitangan pusat darah: mereka merekod derma anda, sebarang penangguhan, dan mengesahkan jenis darah anda daripada keputusan makmal.'),
    const PrivacySection('Siapa yang melihatnya', '''• Kakitangan pusat darah yang diberi kuasa, melalui aplikasi admin dan konsol web.
• Google Firebase, yang menyimpan data untuk kami di pelayan di Amerika Syarikat. Google hanya boleh menggunakannya untuk menyediakan perkhidmatan itu.
• Pihak berkuasa, hanya apabila dikehendaki oleh undang-undang.
Kami tidak menjual data anda atau menggunakannya untuk pengiklanan.'''),
    const PrivacySection('Apa yang wajib diberi',
        'Nama, IC atau pasport, tarikh lahir, butiran hubungan dan butiran kesihatan anda diperlukan untuk mendaftar dan menderma dengan selamat. '
        'Tanpanya kami tidak dapat menerima derma anda. Bangsa dan lokasi anda adalah pilihan.'),
    const PrivacySection('Hak anda', '''• Lihat dan betulkan butiran anda pada bila-bila masa di Profil → Edit profil. Jenis darah yang disahkan oleh pusat darah dibetulkan oleh mereka.
• Matikan peringatan di Profil.
• Tarik balik persetujuan anda dengan memadam akaun di Profil. Rekod derma dan penangguhan anda kekal dengan pusat darah sebagai rekod perubatan, seperti yang dikehendaki undang-undang.
• Minta salinan data anda, atau buat aduan, melalui e-mel di bawah.'''),
    const PrivacySection('Keselamatan',
        'Hanya anda dan kakitangan yang diberi kuasa boleh membaca akaun anda; ini dikuatkuasakan pada pelayan kami. '
        'Data dihantar secara tersulit. Kami menyimpan akaun anda sehingga anda memadamnya. '
        'Selepas anda memadamnya, kami masih menyimpan had derma anda (tarikh paling awal anda boleh menderma semula, penangguhan kekal, atau akaun yang dinyahaktifkan) '
        'bersama nombor IC atau pasport anda, tanpa nama anda, demi keselamatan anda dan pesakit.'),
    PrivacySection('Hubungi', 'Soalan atau permintaan: $email'),
    const PrivacySection('Perubahan',
        'Jika notis ini berubah, aplikasi akan meminta anda membaca dan bersetuju sekali lagi sebelum meneruskan.'),
  ];
}

class PrivacySection {
  final String title;
  final String body;
  const PrivacySection(this.title, this.body);
}
