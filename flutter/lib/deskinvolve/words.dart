import 'dart:io' show Platform;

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
  String get closedDoor => _(
        'Nobody can connect until you open Get help.',
        'जब तक आप “मदद लें” नहीं खोलते, कोई नहीं जुड़ सकता।',
      );
  String get back => _('Back', 'वापस');

  // Get help, first way: someone you know
  String get knownTitle => _(
        'Read these to the person helping you',
        'मदद करने वाले को ये पढ़कर बताइए',
      );
  String get id => _('Your ID', 'आपका ID');
  String get password => _('One-time password', 'एक बार का पासवर्ड');
  String get newPassword => _('Make a new password', 'नया पासवर्ड बनाएं');
  String get copy => _('Copy ID and password', 'ID और पासवर्ड कॉपी करें');
  String get copied => _('Copied', 'कॉपी हो गया');
  String get idIsEnough => _(
        'Usually the ID is enough. When you are asked, press Accept.',
        'ज़्यादातर सिर्फ़ ID काफ़ी है। पूछे जाने पर “स्वीकार करें” दबाइए।',
      );
  String get passwordLater => _(
        'You get a new password when they have left.',
        'उनके जाने के बाद नया पासवर्ड आ जाएगा।',
      );
  String get endHelpFirst => _(
        'This computer is still connected to another one. End that first.',
        'यह कंप्यूटर अभी किसी दूसरे कंप्यूटर से जुड़ा है। पहले उसे बंद कीजिए।',
      );
  String get slow => _(
        'This is taking longer than usual. Close DeskInvolve and open it again.',
        'इसमें ज़्यादा समय लग रहा है। DeskInvolve को बंद करके फिर से खोलिए।',
      );

  // "Back" while somebody is connected
  String get endAsk => _(
        'Someone is connected. End the session and go back?',
        'कोई जुड़ा हुआ है। कनेक्शन बंद करके वापस जाना है?',
      );
  String get endYes => _('End and go back', 'बंद करके वापस जाएं');
  String get endNo => _('Stay connected', 'जुड़े रहने दें');
  String get ending => _('Ending the session…', 'कनेक्शन बंद हो रहा है…');
  String get endingNow => _('Ending…', 'बंद हो रहा है…');
  String get notEnded => _(
        'The session is still open. Press Disconnect, or close DeskInvolve.',
        'कनेक्शन अभी बंद नहीं हुआ है। “डिस्कनेक्ट करें” दबाइए, या DeskInvolve बंद कर दीजिए।',
      );

  /// What the Copy button puts on the clipboard.
  String copyText(String id, String password) =>
      '${this.id}: $id\n${this.password}: $password';

  // Get help, second way: Webinvolve. Only these texts and About name Webinvolve's phone.
  static const phone = '+91\u00a078894\u00a002820';
  String get nobodyThere =>
      _('Nobody there to help you?', 'मदद करने वाला कोई नहीं है?');
  String get getHelp => _('Get help from Webinvolve', 'Webinvolve से मदद लें');
  String get yourName => _('Your name (optional)', 'आपका नाम (ज़रूरी नहीं)');
  String get sending => _('Telling Webinvolve…', 'Webinvolve को बता रहे हैं…');
  String get waiting => _(
        "We've got your request. Someone will be with you soon.",
        'आपका अनुरोध मिल गया है। कोई जल्द ही आपसे जुड़ेगा।',
      );
  String get waitingMore => _(
        "Please keep this window open. When we're ready, a question comes up here. Want to talk? Call $phone.",
        'यह विंडो खुली रखिए। हमारे तैयार होते ही यहां एक सवाल आएगा। बात करनी हो तो $phone पर कॉल कीजिए।',
      );
  String get connecting =>
      _('Webinvolve is about to connect', 'Webinvolve जुड़ने वाला है');
  String get connectingMore => _(
        "You'll see a question. Press Accept to let them in.",
        'एक सवाल आएगा। उन्हें आने देने के लिए “स्वीकार करें” दबाइए।',
      );
  String get missed => _(
        "Sorry, we didn't get through. Ask again, or call $phone.",
        'माफ़ कीजिए, हम जुड़ नहीं पाए। फिर से मांगिए या $phone पर कॉल कीजिए।',
      );
  String get askAgain => _('Ask again', 'फिर से मांगें');
  String get ended => _(
        'Sorry, nobody was free in time. Ask again, or call $phone.',
        'माफ़ कीजिए, समय पर कोई ख़ाली नहीं था। फिर से मांगिए या $phone पर कॉल कीजिए।',
      );
  String get offline => _(
        "Your request didn't reach us. Please call $phone and read out your ID.",
        'आपका अनुरोध हम तक नहीं पहुंचा। $phone पर कॉल कीजिए और अपना ID पढ़कर बताइए।',
      );
  String get busy => _(
        'Many people are asking right now. Please call $phone.',
        'अभी बहुत लोग मदद मांग रहे हैं। $phone पर कॉल कीजिए।',
      );
  String get cancel => _('Cancel', 'रद्द करें');

  // Get help: is it ready, and if not, why
  String get ready => _('Ready', 'तैयार है');
  String get starting => _('Getting ready…', 'तैयार हो रहा है…');
  String get noServer => _(
        'No connection. Check your internet. We keep trying.',
        'कनेक्शन नहीं है। अपना इंटरनेट देखिए। हम कोशिश करते रहेंगे।',
      );
  String get unreadable => _(
        "DeskInvolve can't read its settings. Restart the computer and try again.",
        'DeskInvolve अपनी सेटिंग्स नहीं पढ़ पा रहा है। कंप्यूटर रीस्टार्ट करके फिर कोशिश कीजिए।',
      );
  String get paused => _('DeskInvolve is turned off.', 'DeskInvolve बंद है।');
  String get turnOn => _('Turn on', 'चालू करें');
  String needsPermission({required bool screen, required bool control}) =>
      screen && control
          ? _(
              'Your Mac needs your OK for two things',
              'आपके Mac को दो चीज़ों के लिए आपकी हां चाहिए',
            )
          : _(
              'Your Mac needs your OK for one thing',
              'आपके Mac को एक चीज़ के लिए आपकी हां चाहिए',
            );
  String needsPermissionMore({required bool screen, required bool control}) =>
      screen && control
          ? _(
              'Then the person helping you can see your screen and use the mouse. You only do this once.',
              'फिर मदद करने वाला आपकी स्क्रीन देख सकेगा और माउस चला सकेगा। यह बस एक बार करना है।',
            )
          : screen
              ? _(
                  'Then the person helping you can see your screen. You only do this once.',
                  'फिर मदद करने वाला आपकी स्क्रीन देख सकेगा। यह बस एक बार करना है।',
                )
              : _(
                  'Then the person helping you can use the mouse. You only do this once.',
                  'फिर मदद करने वाला माउस चला सकेगा। यह बस एक बार करना है।',
                );
  String get notYet => _(
        'This works as soon as your computer is ready.',
        'आपका कंप्यूटर तैयार होते ही यह काम करेगा।',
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
        "Anyone with this password can connect while someone is signed in here, even if nobody is here to say yes. You'll see a bar on the screen while they're connected.",
        'जिसके पास यह पासवर्ड है, वह बिना पूछे जुड़ सकता है, चाहे यहां कोई बैठा न हो। इसके लिए इस कंप्यूटर में किसी का साइन इन रहना ज़रूरी है। जब तक वे जुड़े रहेंगे, स्क्रीन पर एक पट्टी दिखेगी।',
      );
  String get permanentHow => _(
        'You get a password for this computer only. We show it once.',
        'आपको सिर्फ़ इस कंप्यूटर का एक पासवर्ड मिलेगा। वह एक ही बार दिखेगा।',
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
  String get disconnectFirst => _(
        'Please press Disconnect first. Then turn it off.',
        'पहले “डिस्कनेक्ट करें” दबाइए। फिर इसे बंद कीजिए।',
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

  String get noName => _('No name given', 'नाम नहीं बताया');
  String get notChecked => _(
        'Name and ID as they gave them, not checked.',
        'नाम और ID उन्हीं के बताए हुए हैं, जांचे नहीं गए।',
      );
  String get acceptMore => _(
        'Press Accept to let them in. You can end it at any time.',
        'जोड़ने के लिए “स्वीकार करें” दबाइए। आप कभी भी बंद कर सकते हैं।',
      );
  String get accept => _('Accept', 'स्वीकार करें');
  String get acceptAgain => _(
        "That press didn't count, and nothing has happened. Please press Accept once more.",
        'वह क्लिक नहीं गिना गया, और कुछ हुआ भी नहीं है। “स्वीकार करें” एक बार और दबाइए।',
      );
  String get pressAgain => _(
        "That press didn't count, and nothing has happened. Please press once more.",
        'वह क्लिक नहीं गिना गया, और कुछ हुआ भी नहीं है। एक बार और दबाइए।',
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
      _('Your Mac needs your OK', 'आपके Mac को आपकी हां चाहिए');
  String get macIntro => _(
        'Press Open, then switch DeskInvolve on in the list. You only do this once.',
        '“खोलें” दबाइए, फिर सूची में DeskInvolve को चालू कीजिए। यह बस एक बार करना है।',
      );
  // The names macOS itself shows, so they follow the Mac's language and not ours.
  String macScreen(bool macHindi) => macHindi
      ? 'स्क्रीन और सिस्टम ऑडियो रिकॉर्डिंग'
      : 'Screen & System Audio Recording';
  String get macScreenWhy =>
      _('So they can see your screen', 'ताकि वे आपकी स्क्रीन देख सकें');
  String macControl(bool macHindi) =>
      macHindi ? 'ऐक्सेसिबिलिटी' : 'Accessibility';

  // From macOS 27.3 on. In quotes: exactly as in the settings of 27.3 (26C62).
  String macOverride(bool macHindi) => macHindi
      ? 'सिस्टम और ऐप सुरक्षा ओवरराइड'
      : 'System & App Protection Override';
  String macOverrideAll(bool macHindi) => macHindi
      ? 'सिस्टम सुरक्षाएँ ओवरराइड करें'
      : 'Override System Protections';
  String macChooseApps(bool macHindi) =>
      macHindi ? 'ऐप्स चुनें' : 'Choose Apps';
  String macOk(bool macHindi) => macHindi ? 'ठीक' : 'OK';
  List<String> macPoints(bool macHindi) => macHindi
      ? const [
          'अपने Mac, ऐप्स और सेटिंग को नियंत्रित करें',
          'सब कुछ रीड कर सकेगा और निगरानी कर सकेगा',
        ]
      : const [
          'Control Your Mac, Apps, and Settings',
          'Read and Monitor Everything',
        ];
  String macAllowOverride(bool macHindi) => macHindi
      ? 'सिस्टम और ऐप सुरक्षा ओवरराइड की अनुमति दें'
      : 'Allow System & App Protection Override';
  String get macIntroSteps => _(
        'Press Open and follow the steps. You only do this once.',
        '“खोलें” दबाइए और एक-एक करके बताए गए काम कीजिए। यह बस एक बार करना है।',
      );
  String macStep(int step, int last) =>
      _('Step $step of $last', '$last में से चरण $step');
  String get macStepAdd => _(
        'Click + and choose DeskInvolve.',
        '+ पर क्लिक कीजिए और DeskInvolve चुनिए।',
      );
  String get macStepAddMore => _(
        'If your Mac already asks about DeskInvolve, press Next.',
        'अगर आपका Mac पहले से DeskInvolve के बारे में पूछ रहा है, तो “आगे” दबाइए।',
      );
  String macStepChoose(bool macHindi) {
    final name = macOverrideAll(macHindi);
    return _('Choose “$name”.', '“$name” चुनिए।');
  }

  /// NOT VERIFIED on macOS 27.3: that "Choose Apps" is not enough. By its text it is for
  /// controlling single apps.
  String macStepChooseMore(bool macHindi) {
    final name = macChooseApps(macHindi);
    return _(
      'With “$name” they could not use the whole computer.',
      '“$name” से वे पूरा कंप्यूटर नहीं चला पाएंगे।',
    );
  }

  String macStepAllow(bool macHindi) {
    final (ok, allow) = (macOk(macHindi), macAllowOverride(macHindi));
    return _(
      'Confirm both points with “$ok”, then click “$allow”.',
      'दोनों बातों के लिए “$ok” दबाइए, फिर “$allow” पर क्लिक कीजिए।',
    );
  }

  String get macStepAllowMore => _(
        'Your Mac then asks for its password.',
        'इसके बाद आपका Mac अपना पासवर्ड पूछेगा।',
      );
  String get macOverrideNote => _(
        'This lets the person who helps you use your mouse and keyboard. macOS gives DeskInvolve wide access to this Mac, and it stays on until you turn it off. You can do that on the same page at any time: choose DeskInvolve and click “−”.',
        'इससे आपकी मदद करने वाला आपका माउस और कीबोर्ड चला सकता है। macOS इसके लिए DeskInvolve को इस Mac पर बहुत कुछ करने की अनुमति देता है, और वह तब तक चालू रहती है जब तक आप उसे बंद न करें। आप ऐसा उसी पेज पर कभी भी कर सकते हैं: DeskInvolve चुनकर “−” पर क्लिक कीजिए।',
      );
  String get next => _('Next', 'आगे');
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
  String get macKeysAsk => _(
        'For keyboard shortcuts on the other computer, your Mac needs one OK.',
        'दूसरे कंप्यूटर पर कीबोर्ड शॉर्टकट चलाने के लिए आपके Mac को एक हां चाहिए।',
      );
  String get macReopen => _(
        'If your Mac offers “Quit & Reopen”, choose it.',
        'अगर आपका Mac “Quit & Reopen” पूछे, तो उसे चुनें।',
      );
  String get showMe => _('Show me how', 'कैसे करें, दिखाएं');
  String get open => _('Open', 'खोलें');
  String get allowed => _('Allowed', 'अनुमति है');

  // Give help
  String get connectTitle => _(
        'Whose computer are you helping with?',
        'आप किसके कंप्यूटर में मदद कर रहे हैं?',
      );
  String get idHint => _('Their ID', 'उनका ID');
  String get connect => _('Connect', 'जुड़ें');
  String get howItWorks => _(
        "Ask them to press Get help and read you their ID. When you connect, they press Accept.",
        'उनसे “मदद लें” दबाकर अपना ID पढ़ने को कहिए। आपके जुड़ने पर वे “स्वीकार करें” दबाएंगे।',
      );
  String get notAnId => _(
        'That is not an ID yet. It is the big number on their screen.',
        'यह ID पूरा नहीं है। यह उनकी स्क्रीन पर दिख रहा बड़ा नंबर है।',
      );
  String get recent => _('Recent computers', 'हाल के कंप्यूटर');
  String get noRecent => _(
        'Nobody yet. Computers you help will show up here.',
        'अभी कोई नहीं। जिन कंप्यूटरों में आप मदद करेंगे, वे यहां दिखेंगे।',
      );
  String get more => _('More', 'अन्य विकल्प');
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
  String get picture => _('Picture', 'तस्वीर');
  String get smooth => _('Smooth', 'तेज़');
  String get balanced => _('Balanced', 'संतुलित');
  String get sharp => _('Sharp', 'साफ़');

  /// With the name of the choice, or it reads like one more choice.
  String get smoothWhy =>
      _('Smooth: for slow internet', 'तेज़: धीमे इंटरनेट के लिए');
  String get balancedWhy => _(
        'Balanced: good for most computers',
        'संतुलित: ज़्यादातर के लिए सही',
      );
  String get sharpWhy =>
      _('Sharp: clearest text and pictures', 'साफ़: सबसे साफ़ तस्वीर');
  String get myName =>
      _('Your name, as they will see it', 'आपका नाम, जैसा उन्हें दिखेगा');
  String theySee(String name) =>
      _('They will see your name: $name', 'उन्हें आपका नाम दिखेगा: $name');
  String get change => _('Change', 'बदलें');
  String get nameFirst => _(
        'What is your name? They will see it when you connect.',
        'आपका नाम क्या है? जुड़ते समय उन्हें यही दिखेगा।',
      );
  String get nameNotAllowed => _(
        'Use your own name, not the name of a company or this app.',
        'अपना खुद का नाम लिखें, किसी कंपनी या इस ऐप का नहीं।',
      );
  String askConnect(String id) => _('Connect to $id?', '$id से जुड़ना है?');
  String get askConnectMore => _(
        'This was opened by a link. Choose how to connect.',
        'यह एक लिंक से खुला है। चुनिए कि कैसे जुड़ना है।',
      );
  String get askThem => _('Ask them to accept', 'उनसे अनुमति मांगें');
  String get usePassword => _('Use password', 'पासवर्ड से जुड़ें');

  // DeskInvolve: before the other screen appears
  String get waitAccept => _(
        'Waiting for them to press Accept',
        'उनके “स्वीकार करें” दबाने का इंतज़ार है',
      );
  String get waitAcceptMore => _(
        'They have a question on their screen. Ask them to press Accept.',
        'उनकी स्क्रीन पर एक सवाल आया है। उनसे “स्वीकार करें” दबाने को कहिए।',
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
        "That password didn't work. It may have changed, so ask what they see now.",
        'यह पासवर्ड नहीं चला। शायद बदल गया है। पूछिए, अभी क्या दिख रहा है।',
      );
  String get tryAgain => _('Try again', 'फिर कोशिश करें');
  String get notConnected => _('Not connected', 'जुड़ नहीं पाए');

  /// This passes by itself, so the button says it instead of a message.
  static bool stillStarting(String refusal) =>
      refusal.contains('is still starting');
  String get startingButton => _('Starting…', 'शुरू हो रहा है…');

  /// Version 1.0.0 had a second app for getting help. Closing its window is enough only while it is
  /// not installed; the names of its menu are those the person sees there.
  /// [here] on "Get help", which goes on by itself.
  String oldApp({required bool mac, bool here = false}) {
    final quit = mac
        ? _(
            'The old DeskInvolveSupport app is still running. Quit it. If its icon is at the top of the screen, click that and choose “Stop service”.',
            'पुराना DeskInvolveSupport ऐप अब भी चल रहा है। उसे Quit कीजिए। अगर उसका आइकन स्क्रीन के ऊपर दिखे, तो उस पर क्लिक करके “सेवा रोकें” (Stop service) चुनिए।',
          )
        : _(
            'The old DeskInvolveSupport app is still running. Close it. If it is installed, uninstall it in Windows Settings, under Apps.',
            'पुराना DeskInvolveSupport ऐप अब भी चल रहा है। उसे बंद कीजिए। अगर वह इंस्टॉल है, तो Windows की सेटिंग्स में “ऐप्स” (Apps) से उसे अनइंस्टॉल कीजिए।',
          );
    final then = here
        ? _(
            'Your ID and password then show here a few seconds later.',
            'इसके कुछ सेकंड बाद आपकी ID और पासवर्ड यहीं दिख जाएंगे।',
          )
        : _('Then try again.', 'फिर दोबारा कोशिश कीजिए।');
    return '$quit $then';
  }

  String get cannotCheck => _(
        "DeskInvolve can't check this computer right now. Restart it, then try again.",
        'DeskInvolve अभी इस कंप्यूटर की जांच नहीं कर पा रहा है। कंप्यूटर रीस्टार्ट करके फिर कोशिश कीजिए।',
      );

  /// Upstream's messages about a connection, in plain words. Null: show it as it is.
  String? session(String text, {bool? mac}) {
    bool has(String part) => text.toLowerCase().contains(part.toLowerCase());
    // Why this computer may not connect now (`src/give_help.rs`).
    if (stillStarting(text)) {
      return _(
        'DeskInvolve is still starting. Give it a few seconds, then press Connect again.',
        'DeskInvolve अभी शुरू हो रहा है। कुछ सेकंड रुकिए, फिर “जुड़ें” दोबारा दबाइए।',
      );
    }
    if (has('is connected to this computer')) {
      return _(
        'Someone is connected to this computer, or wants to be. End that first, then press Connect.',
        'कोई इस कंप्यूटर से जुड़ा है या जुड़ना चाहता है। पहले उसे बंद कीजिए, फिर “जुड़ें” दबाइए।',
      );
    }
    if (has('Please wait a few seconds')) {
      return _(
        'One moment, please. Wait a few seconds, then press Connect again.',
        'एक पल रुकिए। कुछ सेकंड बाद “जुड़ें” दोबारा दबाइए।',
      );
    }
    if (has('open twice on this computer')) {
      return _(
        'DeskInvolve is open twice on this computer. Close the other window, then press Connect.',
        'इस कंप्यूटर पर DeskInvolve दो बार खुला है। दूसरी विंडो बंद कीजिए, फिर “जुड़ें” दबाइए।',
      );
    }
    if (has('cannot check this computer right now')) return cannotCheck;
    if (has('old DeskInvolveSupport app'))
      return oldApp(mac: mac ?? Platform.isMacOS);
    if (has('DeskInvolve on this computer stopped')) {
      return _(
        'DeskInvolve stopped for a moment on this computer. Please connect again.',
        'इस कंप्यूटर पर DeskInvolve एक पल के लिए रुक गया था। कृपया फिर से जुड़िए।',
      );
    }
    if (has('Another person is using this computer')) {
      return _(
        'Someone else is using this computer now. Connect again when you are back.',
        'अभी कोई और यह कंप्यूटर चला रहा है। वापस आकर फिर से जुड़िए।',
      );
    }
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

  // The bar over the other person's screen
  String get screens => _('Screens', 'स्क्रीन');
  String get allScreens => _('All', 'सभी');
  String get chat => _('Chat', 'चैट');
  String get end => _('End', 'बंद करें');
  String get showButtons => _('Show all buttons', 'सारे बटन दिखाएं');
  String get linkGood => _('Good', 'अच्छा');
  String get linkSlow => _('Slow', 'धीमा');
  String get linkReconnecting => _('Reconnecting', 'फिर जुड़ रहा है');
  String delay(String ms) => _('Delay: $ms ms', 'देरी: $ms ms');
  String codec(String name) => _('Codec: $name', 'कोडेक: $name');
  String get fit => _('Fit', 'विंडो में पूरा');
  String get actualSize => _('Actual size', 'असली आकार');
  String get fullScreen => _('Full screen', 'पूरी स्क्रीन');
  String get leaveFullScreen =>
      _('Leave full screen', 'पूरी स्क्रीन से बाहर आएं');
  String get watchOnly => _('Watch only', 'सिर्फ़ देखें');
  String get muteSound => _('Mute sound', 'आवाज़ बंद करें');
  String get swapKeys => _('Swap Ctrl and Cmd', 'Ctrl और Cmd बदलें');
  String get ctrlAltDel => _('Ctrl+Alt+Del', 'Ctrl+Alt+Del');
  String get askAdmin =>
      _('Ask for administrator rights', 'एडमिन की अनुमति मांगें');
  String get pasteTyping => _('Paste as typing', 'टाइप करके पेस्ट करें');
  String get refresh => _('Refresh', 'रिफ़्रेश करें');
  String get restartTheirs => _('Restart computer', 'कंप्यूटर रीस्टार्ट करें');
  String get restartAsk =>
      _('Restart their computer now?', 'उनका कंप्यूटर अभी रीस्टार्ट करें?');
  String get restart => _('Restart', 'रीस्टार्ट करें');

  // Installing on Windows
  String get installTitle =>
      _('Install DeskInvolve', 'DeskInvolve इंस्टॉल करें');
  String get installLine => _(
        'Ready to open next time, without a new download.',
        'अगली बार बिना नया डाउनलोड किए खुल जाएगा।',
      );
  String get runOnce => _('Just run it once', 'बस एक बार चलाएं');
  String get desktopShortcut => _('Desktop shortcut', 'डेस्कटॉप पर शॉर्टकट');
  String get options => _('Options', 'विकल्प');
  String get folder => _('Folder', 'फ़ोल्डर');
  String get startMenuShortcut =>
      _('Start menu shortcut', 'स्टार्ट मेन्यू में शॉर्टकट');
  String get installing => _('Installing…', 'इंस्टॉल हो रहा है…');
  String get installFailed => _(
        'It could not be installed. Try again. If it still fails, uninstall the old version first.',
        'इंस्टॉल नहीं हो पाया। फिर कोशिश करें। फिर भी न हो, तो पहले पुराना वर्शन अनइंस्टॉल करें।',
      );
  String get licenceLink => _('Licence', 'लाइसेंस');
  String get privacyLink => _('Privacy', 'प्राइवेसी');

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
  String get source => _('Source code', 'सोर्स कोड');
  String get otherLicences => _(
      'Licences of the parts inside', 'ऐप में शामिल दूसरे हिस्सों के लाइसेंस');
}

class WordsScope extends InheritedWidget {
  const WordsScope({super.key, required this.words, required super.child});

  final Words words;

  @override
  bool updateShouldNotify(WordsScope old) => words.hindi != old.words.hindi;
}
