# Play Console → Policy → App content: the answers

Check each answer against what you know before you submit; you are the one declaring it.

## Privacy policy
    https://10nis.win/privacy

## App access
"All or some functionality is restricted" → **No**, all functionality is available without special access
(the app starts as a guest; Google sign-in is optional).

## Ads
**No**, the app does not contain ads.

## Content rating (IARC questionnaire)
- Category: **All other app types** (Utility / Productivity)
- Violence, sexuality, language, controlled substances, gambling: **No** to all
- Users can interact or exchange content: **No** (names and scores in a Mabar game are seen only by people who
  have that game's PIN; there is no chat or public profile)
- Shares the user's location: **No**
- Digital purchases: **No**

## Target audience and content
- Age groups: **13–15, 16–17, 18 and over** (do not tick under 13)
- Appeals to children: **No**

## News app / Health / Financial / Government / COVID-19
**No** to all. (The app does not read health or fitness sensors.)

## Advertising ID
Does the app use an advertising ID: **No**

## Data safety

**Does your app collect or share any of the required user data types?** Yes
**Is all of the user data encrypted in transit?** Yes
**Account creation methods:** OAuth (Google). The app can also be used without an account (guest).
**Delete account URL:** https://10nis.win/delete-account
**Can users ask for data deletion without deleting the account?** Yes (delete a session, note or racket in the app)

No data is **shared** with third parties (Supabase hosts the database as a service provider, which Play does not
count as sharing). Everything below is "Collected", "Not shared".

| Data type | Collected | Required or optional | Processed ephemerally | Purposes |
|---|---|---|---|---|
| Personal info → **Name** | Yes | Optional (Google sign-in, or names typed for Mabar) | No | App functionality, Account management |
| Personal info → **Email address** | Yes | Optional (Google sign-in; contact field in "Report a problem") | No | Account management, Developer communications |
| Personal info → **User IDs** | Yes | Required (an account id, also for guests) | No | App functionality, Account management |
| Photos and videos → **Photos** | Yes | Optional (profile picture: from Google, or one uploaded on 10nis.win) | No | App functionality |
| App activity → **Other user-generated content** | Yes | Optional (diary games, notes, coaching notes, rackets and strings, Mabar games, problem reports) | No | App functionality |
| App activity → **App interactions** | Yes | Required (anonymous counts of screens opened and actions) | No | Analytics |
| App info and performance → **Diagnostics** | Yes | Required (short error messages) | No | Analytics |
| Device or other IDs → **Device or other IDs** | Yes | Required (a random id made by the app for this install; not the advertising id) | No | Analytics |

Not collected: location, financial info, health and fitness, messages, contacts, calendar, audio, files, web
browsing, crash logs from a third-party SDK.

Note on photos: a photo you pick for the share picture stays on the phone and is not uploaded, so it does not
count as collected. Only the profile picture is stored: the Google picture's address, or a picture uploaded on the website.

## Permissions
The app asks for **Internet** only. No location, camera, contacts or notification permission.
