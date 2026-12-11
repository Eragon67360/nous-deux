# Google Play Console answers

What to enter in the Play Console for `com.nousdeux.android`, written from the app's code (version 0.3.6+25). Update this file, the privacy policy and the Console together whenever the app starts collecting something new.

## Before you submit

1. **Closed test before production.** Personal developer accounts created after 13 November 2023 must run a closed test with at least 12 testers who stay opted in for 14 days in a row before they can apply for production. The Console's Dashboard says whether this applies to your account.
2. **The build.** Releasing `dev` to `main` without `[skip ci]` runs the Android workflow. It publishes the signed bundle to the internal testers, with the line from `app/release_note.json` as release notes; then promote it to « Tests fermés - Alpha » in the Console and send it for review. The upload also sends every change waiting in the Console for review: Play refuses `changesNotSentForReview` for this app ("Changes are sent for review automatically"). Before releasing, finish or discard anything pending on the Publishing overview.

## Store settings

| Field | Value |
| --- | --- |
| App name | Nous Deux |
| Default language | French (France), `fr-FR`; add English (United States), `en-US` |
| App or game | App |
| Free or paid | Free |
| Category | Lifestyle |
| Tags | Calendar, Communication, Health & Fitness, Lifestyle (French Console: Agenda, Communication, Santé et remise en forme, Style de vie). Play has no Couples tag. |
| Contact email | `thomas-moser@orange.fr` (the address on the site) |
| Website | https://nous-deux.app (this field goes live as soon as it's saved, without review) |

## App content

### Privacy policy
- `https://nous-deux.app/fr/politique-de-confidentialite`
- In English: `https://nous-deux.app/en/politique-de-confidentialite`

### Ads
**No**, the app doesn't contain ads.

### App access
**All or some functionality is restricted.** Add two credentials, `review1@nous-deux.app` and `review2@nous-deux.app`, each with its password from Proton Pass (create them with `scripts/create-email-account.sh`, see `docs/SELF_HOSTING.md`). Both accounts need no 2-step verification. Each credential gets the same instructions in "Toute autre information requise" (500 characters at most), and the box saying the details give full access is ticked:

> On the sign-in screen, tap "Sign in with email" (French: "Se connecter avec un e-mail"). Most features (calendar, cycle, location, lists, notes) appear only once two accounts are paired, so sign in with the other account on a second device. On one device choose "Generate a code", on the other "I have a code" and type the 6 characters or scan the QR code. To pair again, use Settings > Leave couple.

**Pre-launch report robots.** After each upload to a testing track, Google runs the build on a few test phones, each signed in to its own Gmail account. The crawler taps "Continue with Google", so every phone becomes a new user, and types the login above into the onboarding name field. They never come back, but each leaves a profile, a waiting couple and whatever it tapped in (23 accounts from 15 to 17 November 2026, deleted). About an hour after an upload, list them with `scripts/delete-play-robots.sh nous-deux` and delete them with `--delete`. The real `review1`/`review2` accounts never match.

### Content rating (IARC questionnaire)
- **Category:** Utility, Productivity, Communication, or Other.
- **Violence, fear, sexual content, crude language, drugs, alcohol, tobacco, gambling:** No to all. The cycle guide is health information, not sexual content.
- **Users can interact or exchange content:** Yes, but only with the one partner they pair with. There is no public content and no contact with strangers.
- **Shares the user's current location with other users:** Yes, with their partner, only after they turn it on.
- **Digital purchases:** No.
- **Unrestricted internet or web browser:** No. The app only opens specific links (guide sources, the policy, the source code), in the phone's browser or an in-app browser view; there is no address bar.

### Target audience and content
- **Age groups:** 18 and over only.
- **Appeals to children:** No.

This keeps the app outside the Families policy. The app pairs adults and stores health data.

### Advertising ID
**No**, the app doesn't use the advertising ID. The built app doesn't request `com.google.android.gms.permission.AD_ID`.

### Health apps declaration
- **Feature to select:** menstrual cycle or reproductive health tracking. The exact label can differ in the Console.
- **What to say:**
  - The app keeps period dates, daily symptoms and mood, and private notes, only if the person turns cycle tracking on. It asks for explicit consent first.
  - The person chooses what their partner sees.
  - It isn't a medical device and doesn't diagnose; the guide says it doesn't replace medical advice.
  - It doesn't use Health Connect.

### Government apps, financial features, news app
**No** to each.

### Sensitive permissions
None of the permissions with their own Play declaration are used: no background location, no exact alarms, no SMS or call log, no broad photo or file access. The built app requests:
- **Fine location:** sharing where you are with your partner, only after you turn it on.
- **Camera:** scanning the pairing QR code.
- **Calendar read and write:** following phone calendars: the events of the ones the person chooses are copied into the couple's calendar and kept up to date, also in the background (docs/CALENDAR_SYNC.md).
- **Notifications and push (FCM):** reminders and your partner's notes.
- **Network, wake lock, vibrate.**

## Data safety

### Overview questions
| Question | Answer |
| --- | --- |
| Does your app collect or share any of the required user data types? | Yes |
| Is all of the user data collected by your app encrypted in transit? | Yes (HTTPS to `api.nous-deux.app`, `errors.nous-deux.app`, Firebase and OpenFreeMap) |
| Which account creation methods does your app support? | OAuth: Google and Apple. Email and password accounts exist only for reviewers and testers, created by us; nobody can create one in the app. |
| Delete account URL | `https://nous-deux.app/fr/suppression-compte` |
| Can users request that some data is deleted without deleting their account? | Yes. They can delete all their cycle data, turn off location sharing (which erases their last position), leave the couple (which deletes what it shared), and delete events and list items. The deletion page explains how, under "Deleting only some of your data". |

### Data collected
Nothing is **shared** in Play's sense:
- what a partner sees is shared at the user's own request;
- the server is your own;
- Firebase (push), OpenFreeMap (map tiles) and Google/Apple (sign-in) act as service providers. The map is MapLibre, which sends no telemetry.

Nothing is processed only temporarily (ephemeral) either; everything below is stored. Gender is no longer collected (2026-11-17): the app stopped asking (#124), and the server cleared the stored values and drops what builds up to 26 still send (migration `20261117100000_gender_cleared`), so **Personal info › Other info** is no longer declared.

| Category › type | Required or optional | Purposes | What it is |
| --- | --- | --- | --- |
| Personal info › Name | Required | App functionality, Account management | Display name entered at onboarding |
| Personal info › Email address | Required | Account management | From Google or Apple sign-in |
| Personal info › User IDs | Required | App functionality, Account management | Account id |
| Health and fitness › Health info | Optional | App functionality | Period dates, daily symptoms (preset or written by the person) and mood, private cycle notes |
| Location › Precise location | Optional | App functionality | Latest position only, no history; erased when sharing stops |
| Photos and videos › Photos | Optional | App functionality | Profile photo |
| Messages › Other in-app messages | Optional | App functionality | Little notes, latest one per person: a preset or, since build 26, a text the person writes (40 characters at most). The push never carries the text. |
| Calendar › Calendar events | Optional | App functionality | Shared calendar events, including ones copied from a followed phone calendar (title and times only) and kept up to date |
| App activity › Other user-generated content | Optional | App functionality | Shared lists and items, the date the relationship started |
| Device or other IDs | Optional | App functionality | Push notification token; a random id of the phone that follows calendars |
| App info and performance › Crash logs | Required | Analytics | Crash and error reports to our GlitchTip (`errors.nous-deux.app`), kept 30 days: what failed and where in the code, the app version. No account, name, IP address or location; there's no setting to turn them off. |
| App info and performance › Diagnostics | Required | Analytics | Sent with each report: phone model, system version, memory, storage, battery, network, language, time zone |

**Not collected:**
- **Phone number:** phone sign-in is hidden in this build.
- **Financial info, contacts, audio, files and documents, web browsing.**
- **App activity › App interactions, and app info and performance › Other app performance data:** there's no analytics; crash reports carry no device or install id (filtered before they're stored).

## Store listing

### Short description (80 characters at most)
- **fr-FR:** Votre espace à deux : calendrier, cycle, position, listes et petits mots.
- **en-US:** A space for just the two of you: calendar, cycle, location, lists, notes.

### Full description

**fr-FR**

> Nous Deux réunit vos deux vies sur le même écran, et rien d'autre.
>
> Calendrier : un agenda pour deux, chaque événement garde la couleur de la personne qui l'a ajouté. Reliez un agenda de votre téléphone et ses événements restent à jour, changez de mois d'un glissement et suivez le compte à rebours jusqu'au prochain rendez-vous.
>
> Cycle : la personne qui suit son cycle choisit ce que son partenaire voit. Dates, ressenti du jour, avec vos propres mots si vous voulez, et un guide pour chacun des deux, écrit à partir de sources de santé publique. Les notes restent privées.
>
> Position : en direct, seulement quand vous l'activez. Aucun historique.
>
> Listes : courses, choses à faire, idées, cochées des deux côtés en direct.
>
> Petits mots : « Je pense à toi », « Bonne nuit », « J'arrive », ou vos propres mots, envoyés d'un geste.
>
> Vos jours : le compte de vos jours ensemble.
>
> Pas de fil d'actualité, pas de publicité, pas d'inconnus. L'application est gratuite. Vos données sont sur nos propres serveurs en Allemagne et ne sont jamais revendues. Vous pouvez supprimer votre compte depuis l'application.

**en-US**

> Nous Deux puts your two lives on one screen, and nothing else.
>
> Calendar: one calendar for two, where each event keeps the colour of whoever added it. Link a calendar from your phone and its events stay up to date, swipe between months and count down to your next date.
>
> Cycle: whoever tracks their cycle chooses what their partner sees. Dates, how you feel each day, in your own words if you like, and a guide for each of you, written from public health sources. Notes stay private.
>
> Location: live, only when you turn it on. No history.
>
> Lists: groceries, to-dos, ideas, ticked off on both phones at once.
>
> Little notes: "Thinking of you", "Good night", "On my way", or your own words, sent with one tap.
>
> Your days: how many days you've been together.
>
> No feed, no ads, no strangers. The app is free. Your data lives on our own servers in Germany and is never sold. You can delete your account from the app.

The quoted note labels are the app's own, in both languages. The App Store description is the same text (see [APP_STORE_CONNECT.md](APP_STORE_CONNECT.md)).

### Graphics
Everything is in `app/store/play/out/`, rendered by `python3 app/store/play/render.py` (headless Chrome) from the HTML in `app/store/play/src/`, the captions in `app/store/copy/<lang>.json` and the app captures in `website/public/screenshots/`.

| Asset | French (default) | English (en-US) |
| --- | --- | --- |
| App icon, 512×512 | `icon-512.png` | inherited from French |
| Feature graphic, 1024×500 | `fr/feature.png` | `en/feature.png` |
| Phone screenshots, 1080×1920, in this order | `fr/01-nous` … `fr/05-listes` | `en/01-us` … `en/05-lists` (English captures since 2026-11-17; before, they showed the French app) |

- **Build 26 captures (2026-11-17):** both sets were replaced by renders of the build 26 captures (#117; files uploaded as `*-1117.png`; `05-listes` matched the identical library image). Saved in the listing and shown on `/publishing` as 2 changes not yet sent for review; the next « Envoyer … pour examen », or the next CI upload of a release, sends them.
- **Order:** uploading several screenshots at once lands them in a random order. Upload them one at a time, or reorder them in the asset panel.
- **AI content declaration:** "Don't label". The graphics are app captures laid out in HTML and CSS, with no generated images.
- **Later:** captures from an Android phone would look more natural than the iPhone ones inside the frames.

## Closed testing
1. Create the closed testing track and add testers as an email list or a Google Group. A group is easier to share from social media: people join the group, then open the opt-in link.
2. Set the feedback channel to the contact email.
3. Publish the build from internal testing to closed testing. The 14-day clock counts from when each tester opts in, so recruit at least 12 early and add a few spares.
4. Testers open the opt-in link (`https://play.google.com/apps/testing/com.nousdeux.android`) and tap « Devenir testeur » first. The store page link shows "Not found" until they have, and a change to the tester lists can take a few hours to reach them.

## Production access

Requested on 2026-12-11 at 16:14 Paris, once the Dashboard ticked all three conditions (a published closed test, 12 testers, 14 days). Google says the review takes seven days or less and emails the account owner. After approval, production still needs its own release (promote a build to « Production »).

The questionnaire has three steps, 300 characters per text answer. What was sent, approved by Thomas:

| Question | Answer |
| --- | --- |
| How did you recruit testers? | Through a Google Group we shared with friends, family and couples we know, linked from the beta page on our website (nous-deux.app/beta). From 25 November we also used Testers Community, a free test-for-test exchange between developers. We did not use a paid testing service. |
| How easy was it? | Difficult (« Difficile ») |
| Tester engagement | Couples who know us used the app as intended: paired phones, little notes, shared calendar and lists, cycle and pill tracking. Exchange testers mostly tried it alone, so they saw sign-in and solo screens but rarely paired. Real users install it as a couple, so shared features should see more use. |
| Feedback and how it was collected | Collected via the in-app Send feedback button (opens email), the test's feedback address, direct messages and crash reports in our own GlitchTip. Testers asked for notes that open from the notification and stay on screen, their own words in notes, a centred note on small screens and month swiping. |
| Intended audience | Adults in a relationship (the app is rated 18+), living together or apart, who want a private space for the two of them. The app is in English and French. |
| Value for users | One private space for two: a shared calendar that can follow each phone's calendar, little notes, shared lists, a countdown to the next plan, cycle and pill tracking shared only by choice, and live location only when turned on. Free, no ads, data hosted in Germany. |
| Installs in the first year | 0 to 10,000 |
| Changes made from the test | Builds 21 to 30 shipped during the test: notes open from their notification and stay until answered, users write their own notes, layout fixes for small screens, Android fixes for phone calendar import and reminders in release builds, crash fixes from GlitchTip, and an in-app Send feedback button. |
| Why it is ready | Testers' reports are fixed. Play's Android vitals show no crash or ANR over the last 28 days, and our GlitchTip has no unresolved issue. Every release runs the automated tests (762 in build 30). The app has in-app account deletion, a privacy policy, and the findings of a security review are fixed. |
