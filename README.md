# Clawberry for iPhone

> **Codemagic:** this repo builds in the cloud with `codemagic.yaml`. Press **Start new build**, workflow **iOS build to TestFlight**. It signs the app, raises the build number and uploads to TestFlight. The Mac steps below are only needed for building by hand. The bundle ID here is `com.andrewbradin.nailsalonrush`, reused from the existing App Store Connect app.

Version 1.0.0 · Build 2 · iOS 17 and later · Portrait

**Start with Clawberry.xcodeproj on a Mac.** Keep the Clawberry folder beside the project. This ZIP contains source code and release materials. Apple accepts a signed app build. No signing identity or developer account is included.

## Export a signed IPA on a Mac

You can upload directly from Xcode using the steps below. If you need a separate IPA, first complete steps 1–4. Open Terminal in this folder and run `bash Export-IPA.command`. Enter your team ID, registered bundle ID and build number. Xcode will manage signing and export a file named **Clawberry.ipa** inside **build/Release…/Export**. The helper prints its path and does not upload it. Never enter a password or private key into the helper.

## Build and upload with Xcode

1. Install the current release of Xcode with an iOS SDK and iPhone simulator. Use Xcode 26 or newer with at least the iOS 26 SDK. On Windows, transfer the unzipped project to a Mac or a hosted macOS machine with Xcode.
2. Open **Clawberry.xcodeproj**. Select the Clawberry scheme and an iPhone simulator. Press **Run**. The first launch should show Pip the Cat. No package installation or web server is needed.
3. Sign in under **Xcode → Settings → Accounts** with an Apple Account on an active Apple Developer Program team. Select the blue project icon, then **Targets → Clawberry → Signing & Capabilities**. Under **All**, leave automatic signing on, choose your team and keep the bundle ID `com.andrewbradin.nailsalonrush`. The availability of the store name has not been confirmed. Keep the registered ID stable after release.
4. Run on a physical iPhone and complete the checks below. In [App Store Connect](https://appstoreconnect.apple.com/), create an iOS app under **Apps → + → New App** using the exact registered bundle ID. Choose your primary language, an available name and a unique internal SKU. For an existing app, use its existing record and identifier instead.
5. Set the version and build number under **General**. Increase the build number for every new upload of the same version. Choose **Any iOS Device (arm64)** or a connected iPhone as the destination, then **Product → Archive**. In Organizer, validate the archive and choose **Distribute App**. Select **TestFlight & App Store** or **App Store Connect → Upload** as shown by your Xcode release. Review signing details and upload.
6. After processing, test the actual build in TestFlight. Fill in the listing, add screenshots and URLs, complete the declarations and select the processed build in the iOS version record. Submit for review when ready. Uploading alone does not publish the game.

## Before submitting

- Review **AppStore/Listing.md**. Fill in the seller, copyright owner, support contact and review contact using your own details. Check rights to the title, fonts, art and audio.
- Replace the contact in **AppStore/support-template.html** and rename it **support.html**. Review **AppStore/privacy.html**. Host both pages at public HTTPS URLs and enter the correct URLs in App Store Connect. Neither page has been published.
- Complete pricing, territories, age rating, content rights, export compliance and App Privacy. This build declares no non-exempt encryption. It uses Google AdMob, so App Privacy must declare what AdMob collects and that it is used for tracking. See **Ads** below.
- Capture screenshots from the finished app. Use the [current screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/screenshot-specifications/) to select a large iPhone simulator. Simulator's **File → Save Screen** or the optional screenshot command below captures the screen without the simulator frame. Check for personal details before submitting.

## Ads

One build does both jobs. Copies installed from TestFlight, Xcode or App Review show Google's **test** ads. Copies downloaded from the App Store show live ads. There is nothing to switch before release.

Before release, publish a European regulations message for the app in AdMob → **Privacy & messaging**. Without one, Google's consent check can fail and no live ads will load.

Never tap your own live ads.

In App Store Connect → **App Privacy**, declare for third-party advertising: Device ID, Advertising Data, Product Interaction and Coarse Location, plus Crash and Performance Data. Mark Device ID and Advertising Data as used for tracking. Check this against [Google's current disclosure list](https://developers.google.com/admob/ios/privacy/data-disclosure).

## Device checks

- Allow or refuse the tracking prompt on first launch. Watch a video marked **Test Ad** to the end for Refill, Continue and Double cash and confirm each reward. Close one early and confirm there is no reward. Finish three games without watching a rewarded video, tap Play again and confirm a test ad appears, then the next game starts. Turn on airplane mode and confirm the panel says no ad is available and Cancel still works.

- Launch offline. Finish or skip the tutorial. Tap **Play endless**. Check the smallest supported phone and a large phone for clipped buttons, safe areas, swipe painting and legible clues.
- Pause by switching apps, then resume. Check sound with the mute switch, haptics, the bear's sleep cue and the patience timer.
- Cancel a refill, then claim it once. After scoring, let patience run out. Try Continue, then double the payout. Check the wallet, wood and stone. Confirm the same bonus cannot be collected twice.
- Earn three perfect sets across two runs. Pick the berry, select Mint and check the studio roof. Try Continue and double cash and verify each berry counts once. Lavender and Honey unlock at three and six berries picked.
- Repair the South Bank bridge, edit your village, change its name and reopen after quitting. Confirm scores, purchases and land persist. A terminated run is not resumable. Completed progress saves locally. This app has a new bundle identifier and save key. Progress from earlier prototypes and browser saves does not transfer automatically.
- Share a scorecard and a village photo. Try cancelling, saving an image and declining photo access. Test **Village sign → Privacy policy** and the public support and privacy links.
- Test a fresh install and an update through TestFlight. Keep the archive and debug symbols for the released version.

## Optional Mac commands

Run from this directory in Terminal. The Xcode steps above are enough for a normal upload.

```bash
bash Tools/build.sh check
bash Tools/build.sh screenshot
```

The first command compiles an unsigned simulator release and checks the bundle. The second captures an already running simulator in **build/screenshots**. Boot only one simulator or set **SIMULATOR_UDID**.

To export a signed IPA locally, sign in to Xcode first. Replace the example values with your own, run the commands below and look in the printed **build/Release…/Export** folder. The script allows Xcode to manage signing and provisioning. Use **archive** instead of **ipa** to stop at the archive. Neither command uploads anything.

```bash
export TEAM_ID="YOURTEAMID"
export BUNDLE_ID="com.yourstudio.clawberry"
export BUILD_NUMBER=2
bash Tools/build.sh ipa
```

## What is inside

The UIKit host loads **Clawberry/Web/index.html** from the app bundle using WebKit. It handles local saves, haptics, interruption pauses and the system share sheet. The game includes its own fonts, pixel sprites and sound. Refill, Continue and Double cash play a rewarded video, and a full-screen ad can appear between games, through Google AdMob (**Clawberry/GameAds.swift**). There is no payment integration, signing secret or remote game dependency.

The game logic was checked in a browser at six phone sizes with simulated native messages. The Xcode project, bundle references and property lists were checked statically. The Swift app, Mac tools, real iOS features and App Store validation still require a Mac and device testing.

[Apple SDK requirements](https://developer.apple.com/news/upcoming-requirements/) · [Apple Developer Program](https://developer.apple.com/programs/) · [Upload builds](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/) · [Review guidelines](https://developer.apple.com/app-store/review/guidelines/)
