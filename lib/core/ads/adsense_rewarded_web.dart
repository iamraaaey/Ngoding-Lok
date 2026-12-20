import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

/// Real rewarded ads on Flutter web via the AdSense "Ad Placement API"
/// (H5 Games Ads). Requires the publisher snippet in web/index.html:
///
///   <script async
///     src="https://pagead2.googlesyndication.com/pagead/js/adsbygoogle.js?client=ca-pub-XXXX"
///     crossorigin="anonymous" data-ad-frequency-hint="30s"></script>
///
/// plus the `adBreak`/`adConfig` shim (already present in index.html). When
/// the snippet is missing or the account has no fill, [isAvailable] is false
/// or [showRewardedAd] reports unavailable. The caller decides what happens
/// then; it never substitutes a fake ad card.
class AdSenseRewarded {
  AdSenseRewarded._();

  /// True when web/index.html has been given a real AdSense publisher ID.
  /// The page sets this flag before Flutter boots, so the app can distinguish
  /// "the network is still loading" from "there is no live ad integration".
  static bool get isConfigured => _flag('__NGECODE_ADSENSE_CONFIGURED__');

  /// Reads a flag that the scripts in web/index.html set.
  static bool _flag(String name) {
    final value = globalContext.getProperty<JSAny?>(name.toJS);
    return value != null &&
        value.isA<JSBoolean>() &&
        (value as JSBoolean).toDart;
  }

  /// True only when the adBreak shim exists and the real adsbygoogle.js
  /// script has finished loading. The page sets an explicit load flag because
  /// the fallback adBreak shim exists even before the network script arrives.
  static bool get isAvailable {
    if (!isConfigured || !_flag('__NGECODE_ADSENSE_LOADED__')) return false;
    if (!globalContext.has('adBreak')) return false;
    final ads = globalContext.getProperty<JSAny?>('adsbygoogle'.toJS);
    return ads != null && ads.isA<JSObject>();
  }

  /// Waits for the async AdSense script to finish loading. Without this wait,
  /// a player who taps Hint during the first page load is incorrectly told
  /// that no live ad is available before `adsbygoogle.js` has initialized.
  /// Gives up at once when the script was blocked, as ad blockers do.
  static Future<bool> waitUntilAvailable({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (!isConfigured) return false;
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (isAvailable) return true;
      if (_flag('__NGECODE_ADSENSE_BLOCKED__')) return false;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    return isAvailable;
  }

  /// Requests a rewarded ad break. [onRewarded] fires only when AdSense
  /// reports the ad was fully viewed; [onDismissed] when the player closed
  /// it early; [onUnavailable] when there is no fill. Exactly one of the
  /// three is invoked.
  static void showRewardedAd({
    required VoidCallback onRewarded,
    required VoidCallback onDismissed,
    required ValueChanged<String> onUnavailable,
  }) {
    if (!isAvailable) {
      onUnavailable('AdSense is not configured on this page.');
      return;
    }

    var settled = false;
    Timer? timeout;
    void settle(void Function() action) {
      if (settled) return;
      settled = true;
      timeout?.cancel();
      action();
    }

    // Belt-and-braces: if AdSense never offers an ad (adBreakDone not firing),
    // release the caller instead of hanging the hint flow. An ad that has
    // started may take longer than this.
    timeout = Timer(const Duration(seconds: 12), () {
      settle(() => onUnavailable('No sponsor ad is available right now.'));
    });

    final options = JSObject()
      ..setProperty('type'.toJS, 'reward'.toJS)
      ..setProperty('name'.toJS, 'hint_unlock'.toJS)
      // The player already opted in by tapping "Get Hint (Ad)", so show the
      // ad as soon as AdSense says one is ready.
      ..setProperty(
        'beforeReward'.toJS,
        ((JSFunction showAdFn) {
          // Too late: the caller has already moved on.
          if (settled) return;
          timeout?.cancel();
          showAdFn.callAsFunction();
        }).toJS,
      )
      ..setProperty('adViewed'.toJS, (() => settle(onRewarded)).toJS)
      ..setProperty('adDismissed'.toJS, (() => settle(onDismissed)).toJS)
      ..setProperty(
        'adBreakDone'.toJS,
        ((JSObject placementInfo) {
          final status = placementInfo.getProperty<JSAny?>('breakStatus'.toJS);
          final statusText = status != null && status.isA<JSString>()
              ? (status as JSString).toDart
              : 'unknown';
          switch (statusText) {
            case 'viewed':
              settle(onRewarded);
            case 'dismissed':
              settle(onDismissed);
            default:
              settle(
                () => onUnavailable(
                  'No sponsor ad is available right now ($statusText).',
                ),
              );
          }
        }).toJS,
      );

    globalContext.callMethod('adBreak'.toJS, options);
  }
}
