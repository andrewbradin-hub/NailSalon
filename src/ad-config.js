// All ad settings live here.
//
// While USE_TEST_ADS is true the app only ever shows Google's demo ads, so you
// can tap them freely while testing. Before the public release:
//   1. Paste your real AdMob ad unit IDs into LIVE below.
//   2. Set USE_TEST_ADS to false.
//   3. Put your real AdMob *app* ID in ios/App/App/Info.plist (GADApplicationIdentifier).
// Never tap your own live ads: AdMob can suspend the account for it.
export const USE_TEST_ADS = true;

const TEST = {
  // Google's official iOS demo ad units (developers.google.com/admob/ios/test-ads)
  rewarded: 'ca-app-pub-3940256099942544/1712485313',
  interstitial: 'ca-app-pub-3940256099942544/4411468910',
};

const LIVE = {
  rewarded: 'ca-app-pub-XXXXXXXXXXXXXXXX/XXXXXXXXXX',
  interstitial: 'ca-app-pub-XXXXXXXXXXXXXXXX/XXXXXXXXXX',
};

export const AD_UNITS = USE_TEST_ADS ? TEST : LIVE;

// Interstitial pacing: shown when the player taps "Play again", at most once
// every INTERSTITIAL_EVERY runs, never in the first FREE_RUNS runs of a
// session, never within MIN_GAP_MS of the previous one, and never right after
// the player chose to watch a rewarded ad.
export const INTERSTITIAL_EVERY = 3;
export const FREE_RUNS = 2;
export const MIN_GAP_MS = 120_000;
export const REWARD_GRACE_MS = 90_000;
