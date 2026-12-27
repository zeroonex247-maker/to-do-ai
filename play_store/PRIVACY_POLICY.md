# Privacy Policy — To-Do AI

**Last Updated:** December 27, 2026

To-Do AI ("we", "our", "us") respects your privacy. This policy explains what data the To-Do AI Android app (`com.todoai.app`) and backend service collect, why we collect it, and how you control it.

## 1. Data We Collect
- **Account Information:** Email address, display name, timezone, and hashed password (using `scrypt` with per-user salts). Passwords are never stored in plain text. If you choose Google Sign-In, we receive your verified Google email, name, and account identifier.
- **Productivity Content:** Tasks, subtasks, lists, notes, recurring habits, completion dates, and focus timer session durations that you create.
- **Subscription Status:** Purchase product IDs, Google Play order IDs, renewal status, and hashed purchase tokens verified with Google Play Billing. We never see or store your card/UPI/bank details.
- **Preferences:** Theme preference, daily consistency goal, and reminder time.

## 2. How We Use Your Data
- To authenticate your account securely and sync your tasks/habits across devices.
- To calculate streaks, weekly consistency percentages, heatmaps, and focus stats.
- To verify and maintain your To-Do AI Pro entitlement via Google Play Billing.

## 3. Data Sharing & Advertising
- **Zero ads.** We do not sell, rent, or share your personal data with advertisers or data brokers.
- Data is only processed by essential infrastructure providers (your chosen cloud host and Google Play Billing for subscription verification).

## 4. Data Retention & Account Deletion
You can export your data as JSON or permanently delete your account at any time directly inside the app:
**Account → Delete Account → Delete Forever**

Deleting your account immediately removes your user profile, refresh tokens, lists, tasks, habits, completion logs, streak freezes, and subscription linkage from the backend database.

## 5. Security
All production traffic uses HTTPS/TLS. Access tokens expire every 15 minutes and use rotating hashed refresh tokens.

## 6. Contact
Replace with your support email before publishing: `support@yourdomain.com`
