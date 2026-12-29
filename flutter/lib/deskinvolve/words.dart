import 'package:flutter/widgets.dart';

/// Every text of our own screens, in English and Hindi. Plain words, no technical terms.
class Words {
  const Words(this.hindi);

  final bool hindi;

  static const english = Words(false);

  static Words of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<WordsScope>()?.words ??
      english;

  String _(String en, String hi) => hindi ? hi : en;

  // Support: asking for help
  String get getHelp => _('Get help from Webinvolve', 'Webinvolve से मदद लें');
  String get yourName => _('Your name (optional)', 'आपका नाम (ज़रूरी नहीं)');
  String get sending =>
      _("We're letting the team know", 'हम टीम को बता रहे हैं');
  String get waiting => _('Waiting for Webinvolve', 'Webinvolve का इंतज़ार है');
  String get waitingMore => _(
        'Keep this window open. You will be asked before anyone can see your screen.',
        'यह विंडो खुली रखें। आपकी स्क्रीन देखने से पहले आपसे पूछा जाएगा।',
      );
  String get connecting =>
      _('Webinvolve is about to connect', 'Webinvolve जुड़ने वाला है');
  String get connectingMore => _(
        'A question will open. Press Accept to let them in.',
        'एक सवाल खुलेगा। अनुमति देने के लिए “स्वीकार करें” दबाएँ।',
      );
  String get ended => _(
        'Your request has ended. Press the button to ask again.',
        'आपका अनुरोध समाप्त हो गया। फिर से माँगने के लिए बटन दबाएँ।',
      );
  String get offline => _(
        'We could not send your request. Call Webinvolve and read out the ID and password below.',
        'आपका अनुरोध नहीं भेजा जा सका। Webinvolve को फ़ोन करें और नीचे दी गई आईडी और पासवर्ड बताएँ।',
      );
  String get busy => _(
        'Too many requests right now. Please call Webinvolve instead.',
        'अभी बहुत सारे अनुरोध हैं। कृपया Webinvolve को फ़ोन करें।',
      );
  String get cancel => _('Cancel', 'रद्द करें');

  // Support: ID and password
  String get readOut => _(
        'On the phone? Read these out to Webinvolve',
        'फ़ोन पर हैं? Webinvolve को ये बताएँ',
      );
  String get id => _('Your ID', 'आपकी आईडी');
  String get password => _('One-time password', 'एक बार का पासवर्ड');
  String get newPassword => _('Make a new password', 'नया पासवर्ड बनाएँ');
  String get copy => _('Copy ID and password', 'आईडी और पासवर्ड कॉपी करें');
  String get copied => _('Copied', 'कॉपी हो गया');

  /// What the Copy button puts on the clipboard.
  String copyText(String id, String password) =>
      '${this.id}: $id\n${this.password}: $password';

  // Support: is it ready, and if not, why
  String get ready => _('Ready', 'तैयार है');
  String get starting => _('Getting ready…', 'तैयार हो रहा है…');
  String get noServer => _(
        'Not ready: no connection to Webinvolve. Check that your internet is working. We keep trying.',
        'तैयार नहीं: Webinvolve से संपर्क नहीं हो रहा। देखें कि आपका इंटरनेट चल रहा है। हम कोशिश करते रहेंगे।',
      );
  String get paused => _(
        'Not ready: DeskInvolve Support is turned off.',
        'तैयार नहीं: DeskInvolve Support बंद है।',
      );
  String get turnOn => _('Turn on', 'चालू करें');
  String get needsPermission => _(
        'Not ready: your Mac has to allow DeskInvolve Support first.',
        'तैयार नहीं: पहले आपके Mac को DeskInvolve Support को अनुमति देनी होगी।',
      );
  String get showMe => _('Show me how', 'कैसे करें, दिखाएँ');

  String get scam => _(
        'Only let someone in if you contacted Webinvolve yourself. Never share bank details, card numbers or OTPs. If someone called you unexpectedly, close this app.',
        'किसी को तभी अनुमति दें जब आपने ख़ुद Webinvolve से संपर्क किया हो। बैंक की जानकारी, कार्ड नंबर या OTP कभी न बताएँ। अगर किसी ने अचानक फ़ोन किया है, तो यह ऐप बंद कर दें।',
      );

  // Support: permanent access
  String get permanent =>
      _('Allow permanent access', 'हमेशा के लिए अनुमति दें');
  String get permanentExplained => _(
        'Webinvolve can then connect to this computer at any time, even when nobody is here to press Accept. You will still see a bar on the screen while they are connected.',
        'इसके बाद Webinvolve इस कंप्यूटर से कभी भी जुड़ सकता है, चाहे “स्वीकार करें” दबाने के लिए यहाँ कोई न हो। जब वे जुड़े होंगे, स्क्रीन पर एक पट्टी फिर भी दिखेगी।',
      );
  String get permanentHow => _(
        'This makes a private password for this computer only. It is shown once. Give it to Webinvolve and to nobody else.',
        'इससे केवल इस कंप्यूटर के लिए एक निजी पासवर्ड बनता है। यह सिर्फ़ एक बार दिखता है। इसे केवल Webinvolve को दें, और किसी को नहीं।',
      );
  String get permanentOn => _(
        'Permanent access is ON for this computer.',
        'इस कंप्यूटर पर हमेशा की अनुमति चालू है।',
      );
  String get permanentMake =>
      _('Allow and show the password', 'अनुमति दें और पासवर्ड दिखाएँ');
  String get permanentOff =>
      _('Turn off permanent access', 'हमेशा की अनुमति बंद करें');
  String get permanentOnce => _(
        'Give this password to Webinvolve now. It will not be shown again.',
        'यह पासवर्ड अभी Webinvolve को दें। यह दोबारा नहीं दिखेगा।',
      );
  String get permanentInstall => _(
        'Install DeskInvolve Support on this computer first, so that it starts together with the computer.',
        'पहले इस कंप्यूटर पर DeskInvolve Support इंस्टॉल करें, ताकि यह कंप्यूटर के साथ चालू हो।',
      );
  String get install => _('Install', 'इंस्टॉल करें');
  String get failed => _(
        'That did not work. Please try again.',
        'यह नहीं हो पाया। कृपया फिर कोशिश करें।',
      );
  String get copyPassword => _('Copy password', 'पासवर्ड कॉपी करें');
  String get done => _('Done', 'हो गया');
  String get close => _('Close', 'बंद करें');

  // Support: someone wants in, someone is in
  String get wantsToConnect =>
      _('Webinvolve wants to connect', 'Webinvolve जुड़ना चाहता है');
  String wants(String kind) {
    switch (kind) {
      case 'file':
        return _(
          'They want to send or fetch files on this computer.',
          'वे इस कंप्यूटर पर फ़ाइलें भेजना या लेना चाहते हैं।',
        );
      case 'camera':
        return _(
          'They want to see your camera.',
          'वे आपका कैमरा देखना चाहते हैं।',
        );
      case 'terminal':
        return _(
          'They want to type commands on this computer.',
          'वे इस कंप्यूटर पर कमांड चलाना चाहते हैं।',
        );
      case 'port':
        return _(
          'They want to use a network connection of this computer.',
          'वे इस कंप्यूटर का नेटवर्क कनेक्शन इस्तेमाल करना चाहते हैं।',
        );
      default:
        return _(
          'They will see your screen and can use your mouse and keyboard.',
          'वे आपकी स्क्रीन देखेंगे और आपका माउस और कीबोर्ड चला सकेंगे।',
        );
    }
  }

  String get person => _('Name they gave', 'उन्होंने यह नाम बताया');
  String get theirId => _('Their ID', 'उनकी आईडी');
  String get acceptOnly => _(
        'Accept only if you asked Webinvolve for help.',
        'केवल तभी स्वीकार करें जब आपने Webinvolve से मदद माँगी हो।',
      );
  String get accept => _('Accept', 'स्वीकार करें');
  String get reject => _('Reject', 'मना करें');
  String get connected =>
      _('Webinvolve is connected', 'Webinvolve जुड़ा हुआ है');
  String get hasLeft =>
      _('Webinvolve has disconnected', 'Webinvolve अब जुड़ा नहीं है');
  String get disconnect => _('Disconnect', 'डिस्कनेक्ट करें');
  String get details => _('Details and chat', 'जानकारी और चैट');

  // Mac permissions
  String get macTitle =>
      _('Allow this on your Mac', 'अपने Mac पर यह अनुमति दें');
  String get macIntro => _(
        'Your Mac asks once for each of these. Press Open, then switch on the app in the list.',
        'आपका Mac हर एक के लिए एक बार पूछता है। “खोलें” दबाएँ, फिर सूची में ऐप को चालू करें।',
      );
  String get macScreen => _('Screen Recording', 'स्क्रीन रिकॉर्डिंग');
  String get macScreenWhy => _(
        'So Webinvolve can see your screen',
        'ताकि Webinvolve आपकी स्क्रीन देख सके',
      );
  String get macControl => _('Accessibility', 'ऐक्सेसिबिलिटी');
  String get macControlWhy => _(
        'So Webinvolve can use the mouse and keyboard',
        'ताकि Webinvolve माउस और कीबोर्ड चला सके',
      );
  String get macKeys => _('Input Monitoring', 'इनपुट मॉनिटरिंग');
  String get macKeysWhy => _(
        'So your keyboard shortcuts reach the other computer',
        'ताकि आपके कीबोर्ड शॉर्टकट दूसरे कंप्यूटर तक पहुँचें',
      );
  String get macReopen => _(
        'If your Mac offers “Quit & Reopen”, choose it.',
        'अगर आपका Mac “Quit & Reopen” पूछे, तो उसे चुनें।',
      );
  String get open => _('Open', 'खोलें');
  String get allowed => _('Allowed', 'अनुमति है');

  // Team
  String get connectTitle =>
      _('Connect to a computer', 'किसी कंप्यूटर से जुड़ें');
  String get idHint =>
      _('ID shown on the other computer', 'दूसरे कंप्यूटर पर दिख रही आईडी');
  String get connect => _('Connect', 'जुड़ें');
  String get notAnId => _(
        'Please enter the ID shown in DeskInvolve Support. It is a number.',
        'कृपया DeskInvolve Support में दिख रही आईडी लिखें। वह एक संख्या है।',
      );
  String get recent => _('Recent computers', 'हाल के कंप्यूटर');
  String get noRecent => _(
        'Computers you connect to will appear here.',
        'आप जिन कंप्यूटरों से जुड़ेंगे, वे यहाँ दिखेंगे।',
      );
  String get online => _('Online', 'ऑनलाइन');
  String get notOnline => _('Offline', 'ऑफ़लाइन');
  String get files => _('Files', 'फ़ाइलें');
  String get forget => _('Remove from this list', 'इस सूची से हटाएँ');
  String get smooth => _('Smooth', 'तेज़');
  String get balanced => _('Balanced', 'संतुलित');
  String get sharp => _('Sharp', 'साफ़');
  String get smoothWhy => _('For slow internet', 'धीमे इंटरनेट के लिए');
  String get balancedWhy =>
      _('Good for most computers', 'ज़्यादातर के लिए सही');
  String get sharpWhy => _('Clearest text and pictures', 'सबसे साफ़ तस्वीर');
  String get staffName => _(
        'Your name, as the customer will see it',
        'आपका नाम, जैसा ग्राहक को दिखेगा',
      );
  String askConnect(String id) => _('Connect to $id?', '$id से जुड़ना है?');
  String get askConnectMore => _(
        'A link asked for this. The person at that computer has to press Accept.',
        'एक लिंक से यह माँगा गया है। उस कंप्यूटर पर बैठे व्यक्ति को “स्वीकार करें” दबाना होगा।',
      );

  // Both
  String get update => _('A new version is ready.', 'नया वर्शन तैयार है।');
  String get download => _('Download', 'डाउनलोड करें');
  String get about => _('About', 'ऐप के बारे में');
  String get version => _('Version', 'वर्शन');
  String get website => _('Website', 'वेबसाइट');
  String get licence => _(
        'Free software under the AGPL-3.0 licence, without warranty.',
        'AGPL-3.0 लाइसेंस वाला स्वतंत्र सॉफ़्टवेयर, बिना किसी वारंटी के।',
      );
  String get readLicence => _('Read the licence', 'लाइसेंस पढ़ें');
  String basedOn(String version) =>
      _('Based on RustDesk $version', 'RustDesk $version पर आधारित');
  String get source =>
      _('Source code of this exact version', 'इसी वर्शन का सोर्स कोड');
}

class WordsScope extends InheritedWidget {
  const WordsScope({super.key, required this.words, required super.child});

  final Words words;

  @override
  bool updateShouldNotify(WordsScope old) => words.hindi != old.words.hindi;
}
