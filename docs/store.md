# The stores: Google Play and the App Store

This has the answers and the texts for the consoles of the two stores. I put them into
Google Play Console and App Store Connect by hand. The plan does not send the apps to the
stores.

The name of the game is in one place: `priv/static/js/version.js` (`NAME`). The version
of the server, the page and the two apps is in the same file (`VERSION`). The address of
the game server for the apps is in `app/app.config.json`.

## 1. The apps

| | |
|---|---|
| Name | Colony |
| Package name (Android) and bundle ID (iOS) | `com.sntran.colony` |
| Category | Game, Puzzle (Google Play: Puzzle; App Store: Games, Puzzle) |
| Price | Free. No purchases in the app. No ads. |
| Contact email | `privacy@example.com` (a placeholder: I must change it) |
| Privacy policy | `https://<the server>/privacy` (the same text is in the app) |
| Android target API | 36 |
| Languages | English |

### The builds

- **Android.** The workflow `.github/workflows/android.yml` builds a signed App Bundle
  (`app-release.aab`) when the repository has these secrets: `ANDROID_KEYSTORE_BASE64`
  (the upload key, a `.jks` file in base64), `ANDROID_KEYSTORE_PASSWORD`,
  `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`. The bundle is in the artifact of the run.
  I upload it to a test track of Google Play Console. Play App Signing keeps the key of
  the app.
- **iOS.** The workflow `.github/workflows/ios.yml`, started by hand ("Run workflow"),
  signs a build and sends it to TestFlight when the repository has these secrets:
  `APP_STORE_CONNECT_API_KEY_BASE64` (the `.p8` file in base64),
  `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APPLE_TEAM_ID`. The key
  needs the role "App Manager". First make the app in App Store Connect with the bundle ID
  `com.sntran.colony`.
- With no secrets, the two workflows only build the apps for the emulator and the
  simulator, and make the screenshots.
- The build number is the number of the run of the workflow. The version is `VERSION`.

To make a new version: change `VERSION` in `priv/static/js/version.js`, and `PROTOCOL` if
the messages change. An app with an old `PROTOCOL` shows "Update the app."

## 2. The age rating

### Google Play (the questionnaire of IARC)

| Question | Answer |
|---|---|
| Category | Game |
| Violence (of any kind) | No |
| Fear, horror | No |
| Sexuality, nudity | No |
| Gambling, simulated gambling | No |
| Bad language | No |
| Controlled substances (drugs, alcohol, tobacco) | No |
| Crude humor | No |
| Users interact or exchange content (text, voice, pictures) | No. The players see the bodies and the names of the other players. They cannot write, speak or send pictures. The server makes all names. |
| The app shares the location of the user | No. The position is a position in the world of the game, not on Earth. |
| Purchases of digital goods | No |
| Unrestricted access to the internet (a web browser) | No |

The expected rating: PEGI 3, ESRB Everyone, USK 0.

### App Store (the age rating of App Store Connect)

| Question | Answer |
|---|---|
| Parental controls | No |
| Age assurance | No |
| Unrestricted web access | No |
| User-generated content | No |
| Messaging and chat | No |
| Advertising | No |
| Cartoon or fantasy violence | None |
| Realistic violence | None |
| Prolonged graphic or sadistic violence | None |
| Profanity or crude humor | None |
| Mature or suggestive themes | None |
| Horror or fear themes | None |
| Medical or treatment information | None |
| Alcohol, tobacco or drug use or references | None |
| Simulated gambling | None |
| Sexual content or nudity | None |
| Graphic sexual content and nudity | None |
| Contests | None |
| Gambling | No |

The expected rating: 4+.

## 3. The data

The privacy text (`priv/static/privacy.html`) tells the same, for a person.

What the game keeps:

1. **A secret random number** that the phone makes and keeps. The server knows a person by
   it. With it, the server keeps a random name ("Amber Nettle 32").
2. **The game.** The position of the body in the world while a person plays, the locked
   bodies and the food. The world keeps the names, the locks and the food as its history
   (the records and the story). All players see them.
3. **The network address** of each connection, in the logs of the server, for 14 days. The
   limit of joins for each address (10 each minute) uses it, in the memory of the server.

The game has no account, no email address, no chat, no ads, no analytics and no tracking.
It sends no data to another company. The tunnel of Cloudflare carries the connection: it is
a service provider of the game, not a third party that gets the data for itself. All
connections use HTTPS.

"Forget me" (in "About") renames all the bodies of the person to a new random name in the
world, the records and the later copies, and the server forgets the secret number. The
copies of the world from before keep the old name, for 7 days (each hour) or 90 days (each
day).

### Google Play: data safety

| Question | Answer |
|---|---|
| Does the app collect or share any of the required user data types? | Yes |
| Is all of the user data encrypted in transit? | Yes |
| Do you provide a way for users to request that their data is deleted? | Yes: "Forget me" in the app, and the contact email |
| Data shared with third parties | None |

The data types that the app collects:

| Data type | Collected | Shared | Ephemeral | Required | Purposes |
|---|---|---|---|---|---|
| Device or other IDs (the secret random number of the game) | Yes | No | No | Required | App functionality |
| App activity: other actions (the locks and the food in the game) | Yes | No | No | Required | App functionality |

The network addresses in the logs are for the security of the server (the limit of
joins). Google Play has no data type for a network address that does not give a location.
If the console asks, I tell it in "Device or other IDs" with the purpose "Fraud
prevention, security, and compliance".

### App Store: the privacy labels

- **Data Used to Track You:** none.
- **Data Linked to You:**
  - Identifiers, User ID (the secret random number and the name): App Functionality.
  - Usage Data, Product Interaction (the locks and the food in the world): App
    Functionality.
- **Data Not Linked to You:** none.

The logs of the server keep the network addresses for 14 days, only for the security of
the server. Apple does not ask about a network address that the app does not use for a
location.

## 4. The texts

### Google Play

**Short description** (80 characters or fewer, now 59):

> Bring the colony across the rivers. Your body is the bridge.

**Full description** (4,000 characters or fewer):

> Colony is a game for many players in one world that does not end.
>
> You are one ant of a colony. A river stops the colony. Walk to the bank, and lock your
> body into the bridge. Then you are a new body, and you lock again. Body by body, the
> players build the bridge, and the colony crosses. Then the next river comes.
>
> Workers carry food from the piles to the nest. The food makes new bodies. A guide shows
> where your body is necessary: an open cell of the bridge, a pile, or the nest.
>
> - One world for all players. The bridges that you build stay.
> - No account. The game gives you a random name.
> - No text to read and no chat: signs only.
> - The world keeps its story: the crossings, the bridges and the names of the bodies in
>   them. Share a picture of the story.
> - No ads. No purchases. No tracking.

### App Store

**Subtitle** (30 characters or fewer, now 23):

> Your body is the bridge

**Promotional text** (170 characters or fewer):

> One world for all players. Lock your body into the bridge, and bring the colony across
> the rivers.

**Description:** the full description of Google Play.

**Keywords** (100 characters or fewer):

> ants,colony,bridge,river,multiplayer,cooperative,swarm,puzzle,world,io

**Support URL:** the address of the game server. **Marketing URL:** none.

## 5. The pictures

The icons and the feature graphic come from `priv/static/icon.svg`:

```sh
mix colony.icons --out tmp/icons
```

The screenshots come from the play script `test/play/store.mjs`. It starts a server with
helpers, opens the game in Chromium, and makes the pictures at the sizes of the stores.
The pictures of plan 0007 are in `docs/playtests/0007/store/`.

| Store | Picture | Size (pixels) | File |
|---|---|---|---|
| Google Play | App icon (PNG, 1 MB or less) | 512 × 512 | `icon-512.png` |
| Google Play | Feature graphic (PNG with no alpha, or JPEG) | 1024 × 500 | `feature-1024x500.png` |
| Google Play | Phone screenshots (2 to 8) | 1080 × 1920 | `play-phone-*.jpg` |
| Google Play | 10-inch tablet screenshots (not necessary) | 1440 × 2560 | `play-tablet-*.jpg` |
| App Store | App icon (PNG with no alpha) | 1024 × 1024 | `icon-1024.png` |
| App Store | iPhone 6.9-inch screenshots (1 to 10) | 1320 × 2868 | `ios-iphone-*.jpg` |
| App Store | iPad 13-inch screenshots (1 to 10) | 2064 × 2752 | `ios-ipad-*.jpg` |

The PNG files of `Colony.Icon` have no alpha (RGB, 8 bits). The app of iOS also works on
an iPad: thus the App Store asks for the pictures of the iPad.

## 6. Before a send to the stores

These are open items for me, the owner:

1. Put the true address of the game server in `app/app.config.json`.
2. Put the true contact email in `priv/static/privacy.html` and in this file.
3. Make the upload key of Android and the API key of App Store Connect, and put them in the
   secrets of the repository (section 1).
4. Make the apps in the two consoles, and put in the answers of sections 2, 3 and 4.
