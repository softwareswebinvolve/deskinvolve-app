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

  // The first screen
  String get hello =>
      _('Hello! What would you like to do?', 'नमस्ते! आज क्या करना है?');
  String get chooseGet => _('Get help', 'मदद लें');
  String get chooseGetMore => _(
        'Let someone you trust see your screen',
        'किसी भरोसेमंद को अपनी स्क्रीन दिखाएं',
      );
  String get chooseGive => _('Give help', 'मदद करें');
  String get chooseGiveMore =>
      _("Connect to someone's computer", 'किसी के कंप्यूटर से जुड़ें');
  String get back => _('Back', 'वापस');

  // Get help, first way: someone you know
  String get knownTitle =>
      _('Someone you know is helping you', 'आपका कोई जानने वाला मदद कर रहा है');
  String get id => _('Your ID', 'आपका ID');
  String get password => _('One-time password', 'एक बार का पासवर्ड');
  String get newPassword => _('Make a new password', 'नया पासवर्ड बनाएं');
  String get copy => _('Copy ID and password', 'ID और पासवर्ड कॉपी करें');
  String get copied => _('Copied', 'कॉपी हो गया');
  String get shareCarefully => _(
        'Share these only with someone you trust.',
        'इन्हें सिर्फ़ उसी को दें जिस पर आपको भरोसा है।',
      );

  /// What the Copy button puts on the clipboard.
  String copyText(String id, String password) =>
      '${this.id}: $id\n${this.password}: $password';

  // Get help, second way: Webinvolve. Only these texts and About name Webinvolve's phone.
  static const phone = '+91 78894 02820';
  String get or => _('or', 'या');
  String get getHelp => _('Get help from Webinvolve', 'Webinvolve से मदद लें');
  String get yourName => _('Your name (optional)', 'आपका नाम (ज़रूरी नहीं)');
  String get sending => _('Telling Webinvolve…', 'Webinvolve को बता रहे हैं…');
  String get waiting => _('Waiting for Webinvolve', 'Webinvolve का इंतज़ार है');
  String get waitingMore => _(
        'Keep this window open. Not on the phone with us? Call $phone. You will be asked before anyone can see your screen.',
        'यह विंडो खुली रखें। अभी हमसे फ़ोन पर बात नहीं हो रही? $phone पर कॉल करें। स्क्रीन दिखने से पहले आपसे पूछा जाएगा।',
      );
  String get connecting =>
      _('Webinvolve is about to connect', 'Webinvolve जुड़ने वाला है');
  String get connectingMore => _(
        'A question will open. Press Accept to let them in.',
        'एक सवाल खुलेगा। अनुमति देने के लिए “स्वीकार करें” दबाएं।',
      );
  String get missed => _(
        'Not connected yet. Call $phone or ask again.',
        'अभी तक जुड़ नहीं पाए। $phone पर कॉल करें या फिर से मदद मांगें।',
      );
  String get askAgain => _('Ask again', 'फिर से मांगें');
  String get ended => _(
        'Nobody could take your request in time. Call $phone or ask again.',
        'समय पर कोई आपका अनुरोध नहीं ले पाया। $phone पर कॉल करें या फिर से मदद मांगें।',
      );
  String get offline => _(
        'We could not send your request. Call $phone and read out your ID and password.',
        'आपका अनुरोध नहीं भेजा जा सका। $phone पर कॉल करें और अपना ID और पासवर्ड बताएं।',
      );
  String get busy => _(
        'Too many requests right now. Please call $phone.',
        'अभी बहुत सारे अनुरोध हैं। कृपया $phone पर कॉल करें।',
      );
  String get cancel => _('Cancel', 'रद्द करें');

  // Get help: is it ready, and if not, why
  String get ready => _('Ready', 'तैयार है');
  String get starting => _('Getting ready…', 'तैयार हो रहा है…');
  String get noServer => _(
        'No connection. Check your internet. We keep trying.',
        'कनेक्शन नहीं है। अपना इंटरनेट देखें। हम कोशिश करते रहेंगे।',
      );
  String get unreadable => _(
        'DeskInvolve cannot read its settings. Restart the computer and try again.',
        'DeskInvolve अपनी सेटिंग्स नहीं पढ़ पा रहा है। कंप्यूटर रीस्टार्ट करें और फिर कोशिश करें।',
      );
  String get paused => _('DeskInvolve is turned off.', 'DeskInvolve बंद है।');
  String get turnOn => _('Turn on', 'चालू करें');
  String get needsPermission => _(
        'First, allow two things on your Mac',
        'पहले अपने Mac पर दो अनुमतियां दें',
      );
  String get needsPermissionMore => _(
        'Until then nobody can help you on this Mac.',
        'तब तक इस Mac पर कोई आपकी मदद नहीं कर सकता।',
      );
  String get notYet => _(
        'This works as soon as your computer is ready.',
        'आपका कंप्यूटर तैयार होते ही यह काम करेगा।',
      );

  String get scam => _(
        'Someone called you unexpectedly? Close this app: nobody can connect while it is closed. Never share bank details, card numbers or OTPs.',
        'किसी ने अचानक फ़ोन किया है? यह ऐप बंद कर दें: बंद रहने पर कोई नहीं जुड़ सकता। बैंक की जानकारी, कार्ड नंबर या OTP कभी न बताएं।',
      );
  String get scamPermanent => _(
        'Permanent access is on, so closing this app does not keep people out. Turn it off below if you are unsure. Never share bank details, card numbers or OTPs.',
        'हमेशा की अनुमति चालू है, इसलिए ऐप बंद करने से कोई नहीं रुकेगा। शक हो तो नीचे से इसे बंद करें। बैंक की जानकारी, कार्ड नंबर या OTP कभी न बताएं।',
      );

  String get scamUnknown => _(
        'Permanent access may be on, so closing this app may not keep people out. Never share bank details, card numbers or OTPs.',
        'हमेशा की अनुमति चालू हो सकती है, इसलिए ऐप बंद करने पर भी कोई जुड़ सकता है। बैंक की जानकारी, कार्ड नंबर या OTP कभी न बताएं।',
      );

  // Get help: permanent access
  String get permanent => _('Allow permanent access', 'हमेशा की अनुमति दें');
  String get permanentIsOn =>
      _('Permanent access is on', 'हमेशा की अनुमति चालू है');
  String get permanentUnknown => _(
        'Cannot check permanent access now',
        'हमेशा की अनुमति की जांच अभी नहीं हो सकती',
      );
  String get permanentExplained => _(
        'Someone with this password can connect whenever anyone is signed in on this computer, even when nobody is here to press Accept. A bar stays on the screen while they are connected.',
        'जिसके पास यह पासवर्ड है, वह तब भी जुड़ सकता है जब “स्वीकार करें” दबाने के लिए यहां कोई न हो, बशर्ते इस कंप्यूटर पर कोई साइन इन हो। जुड़े रहने तक स्क्रीन पर एक पट्टी दिखती है।',
      );
  String get permanentHow => _(
        'This makes a private password for this computer only. It is shown once. Give it only to someone you fully trust.',
        'इससे सिर्फ़ इस कंप्यूटर के लिए एक निजी पासवर्ड बनता है। यह एक ही बार दिखता है। इसे सिर्फ़ उसी को दें जिस पर पूरा भरोसा है।',
      );
  String get permanentMake =>
      _('Allow and show the password', 'अनुमति दें और पासवर्ड दिखाएं');
  String get permanentOff =>
      _('Turn off permanent access', 'हमेशा की अनुमति बंद करें');
  String get permanentOffFailed => _(
        'Permanent access was not turned off and may still be on. If the main window shows “Turn on”, press it, or restart this computer. Then try again.',
        'हमेशा की अनुमति बंद नहीं हुई और अब भी चालू हो सकती है। मुख्य विंडो में “चालू करें” दिखे तो उसे दबाएं, या कंप्यूटर रीस्टार्ट करें। फिर दोबारा कोशिश करें।',
      );
  String get permanentOnce => _(
        'Copy or write down this password now. It will not be shown again.',
        'यह पासवर्ड अभी कॉपी करें या लिख लें। यह दोबारा नहीं दिखेगा।',
      );
  String get permanentInstall => _(
        'First install DeskInvolve, so that it starts with the computer.',
        'पहले DeskInvolve इंस्टॉल करें, ताकि यह कंप्यूटर के साथ चालू हो।',
      );
  String get permanentInstallMac => _(
        'Drag DeskInvolve onto Applications. Then open it from Applications.',
        'DeskInvolve को Applications पर खींचें। फिर उसे Applications से खोलें।',
      );
  String get permanentBusy => _(
        'Someone is connected right now. You can change this when they have left.',
        'अभी कोई जुड़ा हुआ है। उनके जाने के बाद आप इसे बदल सकते हैं।',
      );
  String get install => _('Install', 'इंस्टॉल करें');
  String get failed => _(
        'That did not work. Please try again.',
        'यह नहीं हो पाया। कृपया फिर कोशिश करें।',
      );
  String get copyPassword => _('Copy password', 'पासवर्ड कॉपी करें');
  String get done => _('Done', 'हो गया');
  String get close => _('Close', 'बंद करें');

  // Get help: someone wants in, someone is in. Nobody's name or ID is proven, and the texts
  // must never suggest that it is.
  String wantsTo(String kind) {
    switch (kind) {
      case 'camera':
        return _('Someone wants to use your camera',
            'कोई आपका कैमरा इस्तेमाल करना चाहता है');
      case 'terminal':
        return _('Someone wants to type commands on this computer',
            'कोई इस कंप्यूटर पर कमांड चलाना चाहता है');
      case 'port':
        return _('Someone wants to use your network',
            'कोई आपका नेटवर्क इस्तेमाल करना चाहता है');
      default:
        return _('Someone wants to connect', 'कोई जुड़ना चाहता है');
    }
  }

  String wants(String kind) {
    switch (kind) {
      case 'file':
        return _(
          'They want to send or fetch files on this computer.',
          'वे इस कंप्यूटर पर फ़ाइलें भेजना या लेना चाहते हैं।',
        );
      case 'camera':
        return _(
          'They will see and may record what your camera shows.',
          'कैमरे में जो दिखता है, वे उसे देखेंगे और रिकॉर्ड भी कर सकते हैं।',
        );
      case 'terminal':
        return _(
          'With commands they can change or delete anything on it.',
          'कमांड से वे इसमें कुछ भी बदल या मिटा सकते हैं।',
        );
      case 'port':
        return _(
          'They can reach other devices and services through this computer.',
          'वे इस कंप्यूटर के ज़रिए दूसरे डिवाइस और सेवाओं तक पहुंच सकते हैं।',
        );
      default:
        return _(
          'They will see your screen and can use your mouse and keyboard.',
          'वे आपकी स्क्रीन देखेंगे और आपका माउस और कीबोर्ड चला सकेंगे।',
        );
    }
  }

  String get person =>
      _('Name they gave (not checked)', 'उनका बताया नाम (जांचा नहीं गया)');
  String get noName => _('No name given', 'नाम नहीं बताया');
  String get theirId =>
      _('ID they gave (not checked)', 'उनका बताया ID (जांचा नहीं गया)');
  String get acceptOnly => _(
        'Accept only if you know them and expected this. If they called you out of the blue, press Reject.',
        'तभी स्वीकार करें जब आप उन्हें जानते हों और आपको इसका इंतज़ार था। अचानक फ़ोन आया है तो “मना करें” दबाएं।',
      );
  String get accept => _('Accept', 'स्वीकार करें');
  String get acceptAgain => _(
        'Nothing has happened yet. Please press Accept again.',
        'अभी कुछ नहीं हुआ है। कृपया “स्वीकार करें” दोबारा दबाएं।',
      );
  String get pressAgain => _(
        'Nothing has happened yet. Please press again.',
        'अभी कुछ नहीं हुआ है। कृपया दोबारा दबाएं।',
      );
  String get restartComputer => _(
        'Please restart this computer.',
        'कृपया इस कंप्यूटर को रीस्टार्ट करें।',
      );
  String get reject => _('Reject', 'मना करें');
  String get connected => _('Someone is connected', 'कोई जुड़ा हुआ है');
  String get hasLeft => _('They have left', 'वे जा चुके हैं');
  String get nameNotChecked => _('Name not checked', 'नाम जांचा नहीं गया');
  String get disconnect => _('Disconnect', 'डिस्कनेक्ट करें');
  String get details => _('Details and chat', 'जानकारी और चैट');

  // Mac permissions
  String get macTitle =>
      _('Allow this on your Mac', 'अपने Mac पर यह अनुमति दें');
  String get macIntro => _(
        'Press Open, then switch on the app in the list. Your Mac asks for each of these once.',
        '“खोलें” दबाएं, फिर सूची में ऐप को चालू करें। आपका Mac हर एक के लिए एक बार पूछता है।',
      );
  // The names macOS itself shows, so they follow the Mac's language and not ours.
  String macScreen(bool macHindi) => macHindi
      ? 'स्क्रीन और सिस्टम ऑडियो रिकॉर्डिंग'
      : 'Screen & System Audio Recording';
  String get macScreenWhy =>
      _('So they can see your screen', 'ताकि वे आपकी स्क्रीन देख सकें');
  String macControl(bool macHindi) =>
      macHindi ? 'ऐक्सेसिबिलिटी' : 'Accessibility';
  String get macControlWhy => _(
        'So they can use the mouse and keyboard',
        'ताकि वे माउस और कीबोर्ड चला सकें',
      );
  String macKeys(bool macHindi) =>
      macHindi ? 'इनपुट मॉनिटरिंग' : 'Input Monitoring';
  String get macKeysWhy => _(
        'So your keyboard shortcuts reach the other computer',
        'ताकि आपके कीबोर्ड शॉर्टकट दूसरे कंप्यूटर तक पहुंचें',
      );
  String get macReopen => _(
        'If your Mac offers “Quit & Reopen”, choose it.',
        'अगर आपका Mac “Quit & Reopen” पूछे, तो उसे चुनें।',
      );
  String get showMe => _('Show me how', 'कैसे करें, दिखाएं');
  String get open => _('Open', 'खोलें');
  String get allowed => _('Allowed', 'अनुमति है');

  // Give help
  String get connectTitle =>
      _('Connect to a computer', 'किसी कंप्यूटर से जुड़ें');
  String get idHint =>
      _('ID shown on the other computer', 'दूसरे कंप्यूटर पर दिख रहा ID');
  String get connect => _('Connect', 'जुड़ें');
  String get howItWorks => _(
        'They press Accept, or you type their password.',
        'वे “स्वीकार करें” दबाएंगे, या आप उनका पासवर्ड लिखेंगे।',
      );
  String get notAnId => _(
        'Enter the ID shown in DeskInvolve. It is a number.',
        'DeskInvolve में दिख रहा ID लिखें। वह एक संख्या है।',
      );
  String get recent => _('Recent computers', 'हाल के कंप्यूटर');
  String get noRecent => _(
        'Computers you connect to will appear here.',
        'आप जिन कंप्यूटरों से जुड़ेंगे, वे यहां दिखेंगे।',
      );
  String get online => _('Online', 'ऑनलाइन');
  String get notOnline => _('Offline', 'ऑफ़लाइन');
  String get files => _('Files', 'फ़ाइलें');
  String get remove => _('Remove', 'हटाएं');
  String removeAsk(String name) =>
      _('Remove $name from this list?', '$name को इस सूची से हटाएं?');
  String get removeMore => _(
        'Nothing changes on that computer. You can connect again with its ID.',
        'उस कंप्यूटर पर कुछ नहीं बदलेगा। आप उसके ID से फिर जुड़ सकते हैं।',
      );
  String get smooth => _('Smooth', 'तेज़');
  String get balanced => _('Balanced', 'संतुलित');
  String get sharp => _('Sharp', 'साफ़');
  String get smoothWhy => _('For slow internet', 'धीमे इंटरनेट के लिए');
  String get balancedWhy =>
      _('Good for most computers', 'ज़्यादातर के लिए सही');
  String get sharpWhy => _('Clearest text and pictures', 'सबसे साफ़ तस्वीर');
  String get myName =>
      _('Your name, as they will see it', 'आपका नाम, जैसा उन्हें दिखेगा');
  String get nameFirst => _(
        'Enter your name first. The other person will see it.',
        'पहले अपना नाम लिखें। सामने वाले को यही दिखेगा।',
      );
  String get nameNotAllowed => _(
        'Use your own name, not the name of a company or this app.',
        'अपना खुद का नाम लिखें, किसी कंपनी या इस ऐप का नहीं।',
      );
  String askConnect(String id) => _('Connect to $id?', '$id से जुड़ना है?');
  String get askConnectMore => _(
        'A link asked for this. Choose how to connect.',
        'एक लिंक ने यह मांगा है। चुनें कि कैसे जुड़ना है।',
      );
  String get askThem => _('Ask them to accept', 'उनसे अनुमति मांगें');
  String get usePassword => _('Use password', 'पासवर्ड से जुड़ें');

  // DeskInvolve: before the other screen appears
  String get waitAccept => _(
        'Waiting for them to press Accept',
        'उनके “स्वीकार करें” दबाने का इंतज़ार है',
      );
  String get waitAcceptMore => _(
        'A question is on their screen now.',
        'उनकी स्क्रीन पर अभी एक सवाल दिख रहा है।',
      );
  String get passwordInstead =>
      _('Use a password instead', 'इसकी जगह पासवर्ड लिखें');
  String get theirPassword => _(
        'Password shown on the other computer',
        'दूसरे कंप्यूटर पर दिख रहा पासवर्ड',
      );
  String get checkingPassword =>
      _('Checking the password…', 'पासवर्ड जांच रहे हैं…');
  String get wrongPassword => _(
        'That password is not right. Ask for the one on their screen now.',
        'यह पासवर्ड सही नहीं है। उनकी स्क्रीन पर अभी दिख रहा पासवर्ड पूछें।',
      );
  String get tryAgain => _('Try again', 'फिर कोशिश करें');
  String get notConnected => _('Not connected', 'जुड़ नहीं पाए');

  /// Upstream's messages about a connection, in plain words. Null: show it as it is.
  String? session(String text) {
    bool has(String part) => text.toLowerCase().contains(part.toLowerCase());
    if (has('ID does not exist')) {
      return _(
        'No computer has this ID. Please check the number.',
        'इस ID का कोई कंप्यूटर नहीं है। कृपया नंबर देख लें।',
      );
    }
    if (has('is offline') || text == 'Offline') {
      return _(
        'That computer is not reachable. Ask them to open DeskInvolve and check their internet.',
        'वह कंप्यूटर अभी नहीं मिल रहा। उनसे DeskInvolve खोलने और इंटरनेट देखने को कहें।',
      );
    }
    if (has('Closed manually by the peer')) {
      return _(
        'They ended the connection or pressed Reject.',
        'उन्होंने कनेक्शन बंद किया या “मना करें” दबाया।',
      );
    }
    if (has('Too many wrong') || has('try 1 minute later')) {
      return _(
        'Too many wrong passwords. Wait a minute, then try again.',
        'बहुत बार ग़लत पासवर्ड डाला गया। एक मिनट रुककर फिर कोशिश करें।',
      );
    }
    if (has('due to inactivity')) {
      return _(
        'The connection was closed because nothing happened for a while.',
        'काफ़ी देर कुछ न होने से कनेक्शन बंद हो गया।',
      );
    }
    if (has('could not be made private')) {
      return _(
        'This connection could not be made private, so it was stopped. Please try again.',
        'यह कनेक्शन निजी नहीं बन पाया, इसलिए रोक दिया गया। कृपया फिर कोशिश करें।',
      );
    }
    if (has('Please use your own name')) return nameNotAllowed;
    if (has('Nobody at the other computer accepted')) {
      return _(
        'Nobody pressed Accept on the other computer. Ask them to stay there and try again.',
        'दूसरे कंप्यूटर पर किसी ने “स्वीकार करें” नहीं दबाया। उनसे वहीं रहने को कहें और फिर कोशिश करें।',
      );
    }
    if (has('could not show its connection window')) {
      return _(
        'The other computer could not show its connection window. Please try again.',
        'दूसरा कंप्यूटर अपनी कनेक्शन विंडो नहीं दिखा पाया। कृपया फिर कोशिश करें।',
      );
    }
    if (has('blocked by the peer') ||
        has('not allowed') ||
        has('No permission')) {
      return _(
        'The other computer does not allow this.',
        'दूसरा कंप्यूटर इसकी अनुमति नहीं देता।',
      );
    }
    if (has('rendezvous') || has('Key mismatch')) {
      return _(
        'No connection to DeskInvolve. Check your internet and try again.',
        'DeskInvolve से संपर्क नहीं हो रहा। अपना इंटरनेट देखें और फिर कोशिश करें।',
      );
    }
    if (has('timeout') ||
        has('timed out') ||
        has('Reset by the peer') ||
        has('Failed to connect') ||
        has('Failed to make direct') ||
        has('deadline')) {
      return _(
        'The connection was lost. Trying again may help.',
        'कनेक्शन टूट गया। फिर कोशिश करने से बात बन सकती है।',
      );
    }
    return null;
  }

  // Both
  String get update => _('A new version is ready.', 'नया वर्शन तैयार है।');
  String get download => _('Download', 'डाउनलोड करें');
  String get about => _('About', 'ऐप के बारे में');
  String get version => _('Version', 'वर्शन');
  String get website => _('Website', 'वेबसाइट');
  String get callUs => _('Webinvolve: $phone', 'Webinvolve: $phone');
  String get licence => _(
        'Free software under the AGPL-3.0 licence, without warranty.',
        'AGPL-3.0 लाइसेंस वाला स्वतंत्र सॉफ़्टवेयर, बिना किसी वारंटी के।',
      );
  String get readLicence => _('Read the licence', 'लाइसेंस पढ़ें');
  String basedOn(String version) => _(
        'Based on RustDesk $version, changed by Webinvolve since 29 December 2026.',
        'RustDesk $version पर आधारित, 29 दिसंबर 2026 से Webinvolve ने बदलाव किए हैं।',
      );
  String get source =>
      _('Source code of this exact version', 'इसी वर्शन का सोर्स कोड');
}

class WordsScope extends InheritedWidget {
  const WordsScope({super.key, required this.words, required super.child});

  final Words words;

  @override
  bool updateShouldNotify(WordsScope old) => words.hindi != old.words.hindi;
}
