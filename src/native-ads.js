// Native AdMob bridge for Nail Salon Rush.
//
// The game file is left untouched. This script is added after it at build
// time and only does anything inside the iPhone app; in a normal browser the
// game keeps its own pretend "Ad" panel.
//
// Hooks used from the game:
//   openRewardAd(kind, grant)  - called by "Refill patience" (once per run)
//                                and "Double cash" on the results screen;
//                                routed here via window.__nativeRewardAd
//   window.closeRewardAd(claim)- closes the game's ad panel and unpauses
//   window.startRun()          - starts a new shift
// and the #resultNext ("Play again") and #adPanel elements.
import { Capacitor } from '@capacitor/core';
import {
  AdMob, AdmobConsentStatus, MaxAdContentRating,
  RewardAdPluginEvents, InterstitialAdPluginEvents,
} from '@capacitor-community/admob';
import {
  USE_TEST_ADS, AD_UNITS, INTERSTITIAL_EVERY, FREE_RUNS, MIN_GAP_MS, REWARD_GRACE_MS,
} from './ad-config.js';

const native = Capacitor.isNativePlatform();
const $ = (id) => document.getElementById(id);

let ready = false;          // AdMob initialised and allowed to request ads
let showing = false;        // a full-screen ad is on screen
let interstitialLoaded = false;
let runsThisSession = 0;
let lastInterstitial = 0;
let lastReward = 0;

function log(...a) { console.log('[ads]', ...a); }

function toast(text) {
  const d = document.createElement('div');
  d.textContent = text;
  d.setAttribute('role', 'status');
  Object.assign(d.style, {
    position: 'fixed', left: '50%', bottom: '18%', transform: 'translateX(-50%)',
    background: 'rgba(40,20,40,.92)', color: '#fff', padding: '10px 16px',
    borderRadius: '12px', font: '600 14px system-ui, sans-serif', zIndex: 99999,
    maxWidth: '80vw', textAlign: 'center',
  });
  document.body.appendChild(d);
  setTimeout(() => d.remove(), 2200);
}

async function setUp() {
  // 1. Google consent (GDPR etc.). Shows Google's form only where the law needs it.
  let consent = { canRequestAds: true };
  try {
    consent = await AdMob.requestConsentInfo();
    if (consent.isConsentFormAvailable && consent.status === AdmobConsentStatus.REQUIRED) {
      consent = await AdMob.showConsentForm();
    }
  } catch (e) { log('consent check failed', e); }

  // 2. Apple's "Allow tracking?" prompt (App Tracking Transparency).
  //    Ads still work if the player says no; they are just not personalised.
  try {
    const t = await AdMob.trackingAuthorizationStatus();
    if (t.status === 'notDetermined') await AdMob.requestTrackingAuthorization();
  } catch (e) { log('tracking prompt failed', e); }

  if (consent.canRequestAds === false) { log('consent not given, no ads'); return; }

  // 3. Start the SDK. The audience is 13+, so ads are NOT child-directed.
  await AdMob.initialize({
    initializeForTesting: USE_TEST_ADS,
    tagForChildDirectedTreatment: false,
    tagForUnderAgeOfConsent: false,
    maxAdContentRating: MaxAdContentRating.Teen,
  });
  ready = true;
  preloadInterstitial();
}

// ---------- Rewarded ads ----------
function showRewarded() {
  return new Promise(async (resolve, reject) => {
    if (!ready) return reject(new Error('ads not ready'));
    let rewarded = false;
    const subs = [];
    const done = (fn) => { subs.forEach((s) => s.remove()); showing = false; fn(); };
    subs.push(await AdMob.addListener(RewardAdPluginEvents.Rewarded, () => { rewarded = true; }));
    subs.push(await AdMob.addListener(RewardAdPluginEvents.Dismissed, () => done(() => resolve(rewarded))));
    subs.push(await AdMob.addListener(RewardAdPluginEvents.FailedToShow, (e) => done(() => reject(e))));
    try {
      await AdMob.prepareRewardVideoAd({ adId: AD_UNITS.rewarded, isTesting: USE_TEST_ADS });
      showing = true;
      await AdMob.showRewardVideoAd();
    } catch (e) { done(() => reject(e)); }
  });
}

function hookRewarded() {
  // Called by the game's openRewardAd (hook added by scripts/prepare-web.mjs).
  // Return true when we handled it, false to let the game show its own panel.
  window.__nativeRewardAd = (kind, grant, gameOpen) => {
    if (showing) return true;
    if (!ready) { toast('No video available right now. Try again in a moment.'); return true; }
    // Let the game pause itself and remember where the player was, but hide
    // its pretend ad panel: the real ad covers the screen instead.
    gameOpen(kind, () => {});
    const panel = $('adPanel');
    if (panel) panel.hidden = true;
    showRewarded().then((earned) => {
      window.closeRewardAd(false);
      if (earned) { lastReward = Date.now(); grant(); }
    }).catch((e) => {
      log('rewarded failed', e);
      window.closeRewardAd(false);
      toast('No video available right now. Try again in a moment.');
    });
    return true;
  };
}

// ---------- Interstitial between shifts ----------
async function preloadInterstitial() {
  if (!ready || interstitialLoaded) return;
  try {
    await AdMob.prepareInterstitial({ adId: AD_UNITS.interstitial, isTesting: USE_TEST_ADS });
    interstitialLoaded = true;
  } catch (e) { log('interstitial load failed', e); setTimeout(preloadInterstitial, 60_000); }
}

function interstitialDue() {
  const now = Date.now();
  return ready && interstitialLoaded && !showing
    && runsThisSession > FREE_RUNS
    && runsThisSession % INTERSTITIAL_EVERY === 0
    && now - lastInterstitial > MIN_GAP_MS
    && now - lastReward > REWARD_GRACE_MS;
}

function showInterstitialThen(next) {
  return new Promise(async (resolve) => {
    const subs = [];
    const done = () => {
      subs.forEach((s) => s.remove()); showing = false; interstitialLoaded = false;
      preloadInterstitial(); next(); resolve();
    };
    subs.push(await AdMob.addListener(InterstitialAdPluginEvents.Dismissed, done));
    subs.push(await AdMob.addListener(InterstitialAdPluginEvents.FailedToShow, done));
    showing = true; lastInterstitial = Date.now();
    try { await AdMob.showInterstitial(); } catch (e) { log('interstitial show failed', e); done(); }
  });
}

function hookInterstitial() {
  const btn = $('resultNext');
  if (!btn || typeof window.startRun !== 'function') {
    log('no Play again button / startRun; interstitials not wired');
    return;
  }
  // Listen on the document in the capture phase, so this runs before the
  // game's own "Play again" handler and can hold the next shift until the
  // ad is closed.
  document.addEventListener('click', (e) => {
    if (!e.target.closest || !e.target.closest('#resultNext')) return;
    const practice = ($('resultTitle')?.textContent || '').toLowerCase().includes('practice');
    if (practice) return;
    runsThisSession++;
    if (!interstitialDue()) return;
    e.stopPropagation();
    e.preventDefault();
    showInterstitialThen(() => window.startRun());
  }, true);
}

if (native) {
  hookRewarded();
  hookInterstitial();
  setUp().catch((e) => log('AdMob setup failed', e));
}
