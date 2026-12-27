# Google Play Data Safety Form — Answers Guide

Use these exact responses when completing **App content → Data safety** in Google Play Console:

| Question | Answer |
|---|---|
| Does your app collect or share any of the required user data types? | **Yes** |
| Is all of the user data collected by your app encrypted in transit? | **Yes** (HTTPS enforced by `network_security_config.xml`) |
| Do you provide a way for users to request that their data is deleted? | **Yes** (In-app: Account → Delete Account + web request URL) |

## Data Types Collected (Not Shared with Third Parties)
1. **Personal info → Name** — Collected, Required (account profile), Account management & App functionality
2. **Personal info → Email address** — Collected, Required (login/auth), Account management & App functionality
3. **Personal info → User IDs** — Collected, Required, Account management & App functionality
4. **Financial info → Purchase history** — Collected (Play order ID / entitlement status), Optional (only if user buys Pro), App functionality
5. **App activity → App interactions** — Collected (task/habit completions & focus duration for streak stats), Optional, App functionality

## Data NOT Collected
- Location, Contacts, SMS/Call logs, Photos/Media, Audio/Microphone, Health data, Device/Advertising IDs.
