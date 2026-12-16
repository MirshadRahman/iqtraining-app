import 'package:flutter/material.dart';

/// Everything you are likely to change lives in this file.
class AppConfig {
  static const appName = 'IQ Training';
  static const host = 'iqtraining.co.uk';
  static const baseUrl = 'https://iqtraining.co.uk';

  /// The learner API from the "IQ Training App" WordPress plugin.
  static const apiBase = '$baseUrl/wp-json/iq-app/v1';

  /// Appended to the web view user agent. The plugin's app mode looks for
  /// "IQTrainingApp" to hide the site header and footer.
  static const userAgentTag = 'IQTrainingApp/2.0';

  /// Pages the app opens in its signed-in web view.
  static const helpPath = '/user-dashboard/help/';
  static const accountPath = '/user-dashboard/my-account/';
  static const ordersPath = '/my-account/orders/';
  static const forgotPasswordUrl = '$baseUrl/login/';
  static const browseCoursesUrl = '$baseUrl/courses/';

  /// Sales pages that must not open inside the app (store rules on selling
  /// digital content). Exact matches only: LearnDash lessons also live under
  /// `/courses/<slug>/`, so /courses/ must not be blocked as a prefix.
  static const blockedExactPaths = <String>[
    '/',
    '/courses/',
    '/course-bundles/',
    '/teams-training/',
    '/membership/',
    '/shop/',
  ];
  static const blockedPathPrefixes = <String>['/product-category/'];

  /// External hosts that must stay inside the web view so the printed
  /// certificate checkout can finish (payment pages and their redirects).
  static const inAppHosts = <String>[
    'paypal.com',
    'stripe.com',
    'stripe.network',
    'klarna.com',
    'worldpay.com',
    'sagepay.com',
    'opayo.co.uk',
  ];

  /// Hides the website header, footer, chat bubble and language switcher in
  /// the web view; the app has its own navigation.
  static const hideChromeCss =
      '.elementor-location-header,.elementor-location-footer,'
      '#masthead,header.site-header,footer.site-footer,#iqa-chat,'
      '#gt_float_wrapper,.iqd-tabbar,.iqd-mbar,#cmplz-cookiebanner-container,'
      '.cmplz-cookiebanner,#cmplz-manage-consent,.cmplz-manage-consent,'
      // LearnDash focus-mode header (menu, progress, exit, avatar), its
      // sidebar and the WP admin bar: the app has its own top bar.
      // Doubled ids/classes so these outrank IQ Learn's
      // `body.iq-learn #ld-focus-header{display:flex!important}`.
      'html body #ld-focus-header#ld-focus-header,'
      'html body .ld-focus-header.ld-focus-header.ld-focus-header,'
      'html body #ld-focus-sidebar#ld-focus-sidebar,'
      'html body .ld-focus-sidebar.ld-focus-sidebar.ld-focus-sidebar,'
      '#wpadminbar,'
      // Quiz review: the coloured answer cards already show right/wrong, so
      // drop the overlapping "Correct"/"Incorrect" labels and response boxes.
      '.ld-quiz-question-item__status,.wpProQuiz_response'
      '{display:none!important}'
      'html{margin-top:0!important}'
      'html body .ld-focus .ld-focus-main.ld-focus-main{margin:0!important;padding-top:0!important}'
      'html body #ld-focus-content#ld-focus-content{padding-top:16px!important}';

  /// Runs after the page loads and whenever it changes: hides the LearnDash
  /// focus header and the quiz review "Correct"/"Incorrect" labels with
  /// inline !important styles, which no site stylesheet can override.
  static const quizCleanupJs = r'''
(function(){
  var LABELS = /^(correct|incorrect|correct answer|incorrect answer|your answer)$/i;
  function hide(el){ if(el && el.style) el.style.setProperty('display','none','important'); }
  function run(){
    document.querySelectorAll('#ld-focus-header,.ld-focus-header,#ld-focus-sidebar,.ld-focus-sidebar,#wpadminbar').forEach(hide);
    var main = document.querySelector('.ld-focus-main');
    if (main){ main.style.setProperty('margin-top','0','important'); main.style.setProperty('padding-top','0','important'); }
    var c = document.getElementById('ld-focus-content');
    if (c) c.style.setProperty('padding-top','16px','important');
    document.querySelectorAll('.wpProQuiz_content *').forEach(function(el){
      if (el.children.length) return;
      var t = (el.textContent||'').trim();
      if (t && LABELS.test(t)) hide(el);
    });
  }
  run();
  var pending=false;
  new MutationObserver(function(){
    if(pending) return; pending=true;
    setTimeout(function(){ pending=false; run(); }, 50);
  }).observe(document.documentElement,{childList:true,subtree:true,attributes:true,attributeFilter:['class','style']});
})();
''';
}

/// IQ Training brand colours.
class Brand {
  static const navy = Color(0xFF182449);
  static const navy2 = Color(0xFF24325F);
  static const teal = Color(0xFF347B7B);
  static const tealDark = Color(0xFF24605F);
  static const mint = Color(0xFF9ED8CE);
  static const mintSoft = Color(0xFFE6F3F0);
  static const bg = Color(0xFFF4F6F9);
  static const line = Color(0xFFE3E7EF);
  static const border = Color(0xFFD5DBE6);
  static const muted = Color(0xFF5A6478);
  static const grey = Color(0xFF9AA3B5);
  static const gold = Color(0xFF9A6B0E);
  static const goldSoft = Color(0xFFFBF3DD);
  static const red = Color(0xFFB4372F);
  static const green = Color(0xFF2FA57A);
}
