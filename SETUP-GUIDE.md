# Nail Salon Rush: getting it onto the App Store

This folder is the iPhone app. It wraps the game HTML in a native app (Capacitor),
adds Google AdMob ads, and has a Codemagic config that builds it on a cloud Mac
and uploads it to TestFlight. You never need a Mac.

**Never paste passwords, API keys or the .p8 key file into a chat.** Enter them
only on apple.com, codemagic.io and admob.google.com.

## What's in here

| Path | What it is |
|---|---|
| `game/` | The game. Keep **exactly one** `.html` file here (the version to ship). |
| `src/ad-config.js` | Ad unit IDs and how often ads show. Test ads are on. |
| `src/native-ads.js` | Connects the game's "Ad" buttons to real AdMob ads inside the app. |
| `scripts/prepare-web.mjs` | Copies the game into the app and adds the ad hook. Your game file is never changed. |
| `ios/` | The Xcode project (bundle ID `com.andrewbradin.nailsalonrush`, iPhone only, portrait). |
| `codemagic.yaml` | Cloud build: build, sign, upload to TestFlight. |
| `privacy/index.html` | Privacy policy, ready to host. |

### How ads work in the app
- **Rewarded video:** the game's existing "Ad · Refill patience" button (once per run, your "continue") and "Ad · Double cash" on the results screen now play a real video. The reward is only given if the video is watched to the end.
- **Interstitial:** a full-screen ad when tapping "Play again", at most every 3rd run, never in the first 2 runs of a session, at least 2 minutes apart, and never right after the player watched a rewarded video. Change these numbers in `src/ad-config.js`.
- **Privacy prompts on first launch:** Google's consent form (only shown in Europe/UK) then Apple's "Allow tracking?" prompt. Ads are tagged as *not* child-directed and limited to Teen content.
- In a normal web browser nothing changes: the game keeps its pretend ad panel.

---

## Step 1. Put this folder on GitHub (about 10 min)
Codemagic builds from a GitHub repo.
1. Install **GitHub Desktop** (desktop.github.com) and sign in.
2. *File > Add local repository…* and choose this `nail-salon-rush-ios` folder. When it says it isn't a repository, click **create a repository** here. Name `nail-salon-rush-ios`, leave the rest, click **Create repository**.
3. Click **Publish repository**. Keep **"Keep this code private"** ticked.

Later changes: edit files, then in GitHub Desktop write a summary, **Commit to main**, then **Push origin**.

## Step 2. Register the app with Apple (about 10 min)
1. developer.apple.com > Account > **Certificates, IDs & Profiles > Identifiers > +**. Choose *App IDs > App*. Description `Nail Salon Rush`, **Explicit** Bundle ID `com.andrewbradin.nailsalonrush`. No extra capabilities needed. Register.
   (If you want a different bundle ID, tell me and I'll change it everywhere.)
2. appstoreconnect.apple.com > **Apps > + > New App**. Platform iOS, name `Nail Salon Rush` (must be unique on the store; add a word if taken), language English, bundle ID from the list, SKU `nailsalonrush1`, Full Access.
3. Open the app > **App Information** and copy the **Apple ID** number (about 10 digits). You need it in Step 4.

## Step 3. Make an App Store Connect API key (5 min)
This lets Codemagic sign and upload for you without your password.
1. App Store Connect > **Users and Access > Integrations > App Store Connect API**. If asked, request access first.
2. **Team Keys > +**. Name `Codemagic`, access **App Manager**. Generate.
3. Note the **Issuer ID** and **Key ID**, and **Download API Key** (`.p8`). You can only download it once; keep it somewhere safe.

## Step 4. Set up Codemagic (15 min)
1. Codemagic > **Team settings > Team integrations > Developer Portal > Manage keys > Add key**. Name it exactly **`nsr_asc_key`**, paste Issuer ID and Key ID, upload the `.p8`.
2. **Team settings > codemagic.yaml settings > Code signing identities**:
   - **iOS certificates** tab: *Generate certificate*, type **Apple Distribution**, pick the `nsr_asc_key` key. Give it any reference name. (Codemagic stores it; you don't need to download anything.)
   - **iOS provisioning profiles** tab: *Fetch profiles*. If there is no App Store profile for `com.andrewbradin.nailsalonrush`, create one at developer.apple.com > Profiles > + > **App Store Connect** > your App ID > the certificate Codemagic just made, then Fetch again and select it.
3. In GitHub (website or Desktop), open `codemagic.yaml` and replace `0000000000` after `APP_STORE_APPLE_ID:` with your Apple ID number from Step 2. Commit and push.
4. Codemagic > **Add application** > GitHub > `nail-salon-rush-ios` > it detects `codemagic.yaml`.
5. **Start new build**, branch `main`, workflow **iOS build to TestFlight**. Takes about 10–20 minutes. If it fails, send me the log of the failed step.

## Step 5. Test on your iPhone with TestFlight
1. App Store Connect > your app > **TestFlight**. The build appears after Apple processes it (10–30 min). Add yourself under **Internal Testing**.
2. Install the **TestFlight** app on your iPhone, accept the invite, install.
3. Check: the tracking prompt appears; "Refill patience" plays a video marked **Test Ad** and refills patience only if you finish it; "Double cash" works; after a few "Play again" taps an interstitial test ad appears.

## Step 6. Create your AdMob ads (can do any time before release)
1. admob.google.com > sign up (payments profile, tax info for Canada).
2. **Apps > Add app > iOS**, "Is the app listed on a supported app store?" **No** for now (link it after release).
3. Add two ad units: **Rewarded** (e.g. `Refill and double`) and **Interstitial** (e.g. `Between shifts`).
4. **Privacy & messaging**: create a **European regulations (GDPR)** message for the app. Optionally also an **IDFA explainer** message.
5. Copy the **App ID** (has a `~`) and the two **ad unit IDs** (have a `/`). These aren't secret; you can send them to me and I'll put them in, or:
   - `src/ad-config.js`: paste unit IDs into `LIVE`, set `USE_TEST_ADS = false`.
   - `ios/App/App/Info.plist`: replace the `GADApplicationIdentifier` value with your App ID.
   Do this only for the final release build, and **never tap your own live ads**.

## Step 7. Store listing and submit
In App Store Connect > your app:
- **Privacy Policy URL**: host `privacy/index.html` first (fill in the `[YOUR NAME]`, `[YOUR CONTACT EMAIL]`, `[DATE]` placeholders). Easiest: app.netlify.com/drop, drag the `privacy` folder in, and use the link it gives you. Use the same link (or your email) as the **Support URL**.
- **App Privacy** questionnaire ("nutrition label"). With AdMob, answer Yes to collecting data, and select:
  - *Identifiers > Device ID*: used for Third-Party Advertising, **used for tracking: Yes**, not linked to identity.
  - *Usage Data > Advertising Data* and *Product Interaction*: Third-Party Advertising and Analytics, not linked, tracking Yes for Advertising Data.
  - *Location > Coarse Location*: Third-Party Advertising, not linked.
  - *Diagnostics > Crash Data / Performance Data*: App Functionality, not linked, no tracking.
- **Age rating**: answer the questionnaire honestly (cartoon content, no gambling); it will likely come out 4+ or 9+. In **Age Rating > Age Suitability**, you can raise it to 13+.
- **Screenshots**: iPhone 6.9" (1320 × 2868) are required. Take them on your phone from the TestFlight build.
- **App icon**: the project still has Capacitor's placeholder icon. Send me a 1024 × 1024 PNG (no transparency, no rounded corners) and I'll generate every size.
- Pick the TestFlight build under **Build**, then **Add for Review > Submit**.

## Updating the game later
1. Put the new game HTML in `game/` and **delete the old one** (only one `.html` may be there).
2. Commit and push in GitHub Desktop.
3. Codemagic > Start new build. The build number goes up automatically.
4. Bump the version shown in the store (1.0 > 1.1) by editing `MARKETING_VERSION` in `ios/App/App.xcodeproj/project.pbxproj` (two places).

If the build says it can't find `function openRewardAd(` the game's ad code was renamed; send me the new game file and I'll adjust the hook.
