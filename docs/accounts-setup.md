# Setting up accounts (Supabase)

Plan task A.2. About 30 minutes. The app's code is ready. Until these steps are done, the
live site simply shows no account option.

Screen names are as of December 2026; Supabase sometimes moves things around.

## 1. Create the project

1. Sign up at [supabase.com](https://supabase.com) with **admin@acreative.at**.
2. Create an organisation ("A. Creative", Free plan) and a project:
   - Name: `ecobasket`
   - Region: **Central EU (Frankfurt)**, so account data stays in the EU, as the privacy policy says.
   - Database password: let your password manager generate one and save it there. The app never needs it.

## 2. Create the tables

1. In the project, open **SQL Editor › New query**.
2. Paste all of [`supabase/schema.sql`](../supabase/schema.sql) and click **Run**. It should say "Success. No rows returned".
3. Check **Table Editor**: `user_state` and `saved_carts` exist, and both show "RLS enabled".

## 3. Sign-in by code

**Authentication › Sign In / Providers › Email**
- Email provider: on. Confirm email: on.
- Email OTP length: 6. Email OTP expiration: 3600 seconds (the app says "works for one hour").

**Authentication › Emails › Templates.** On the Free plan the templates are locked until
your own email sender is set up, so **do step 4 first**, then come back here. Change **both "Confirm signup" and "Magic Link"**. The
default emails send a link, but EcoBasket needs the code, because a link would open Safari
rather than the app on the Home Screen.

- Subject: `Your EcoBasket code`
- Body:

```html
<h2>Your EcoBasket code</h2>
<p>Enter this code in EcoBasket to sign in:</p>
<p style="font-size:28px;font-weight:bold;letter-spacing:6px">{{ .Token }}</p>
<p>It works for one hour. If you didn't ask for it, you can ignore this email.</p>
<p>EcoBasket by A. Creative · <a href="https://ecobasket.acreative.at/privacy.html">Privacy policy</a></p>
```

**Authentication › URL Configuration:** Site URL `https://ecobasket.acreative.at`.

## 4. Send the emails from your own address

Supabase's built-in email is only for testing: it sends a few emails an hour, and only to
members of your Supabase team. For real users, use your Google mailbox:

1. In your Google account for admin@acreative.at: turn on 2-Step Verification, then create an
   **App password** (Security › App passwords), named "Supabase".
2. In Supabase: **Authentication › Emails › SMTP Settings › Enable custom SMTP**
   - Sender email: `admin@acreative.at` (or an alias such as `noreply@acreative.at`, if you add one in Google)
   - Sender name: `EcoBasket`
   - Host `smtp.gmail.com`, port `465`, username `admin@acreative.at`, password: the app password.
3. **Authentication › Rate Limits:** the defaults are fine to start.

The privacy policy names Google (Gmail) as the sender. If you choose another email service,
tell me so I can update the policy.

## 5. Data processing agreement

**Organization settings › Legal Documents › Data Processing Addendum:** request and sign it.
The privacy policy refers to it (Art. 28 GDPR). Keep the signed PDF in `private/`.

## 6. Connect the app

1. **Project Settings › API Keys:** copy the **Project URL** (`https://….supabase.co`) and the
   **Publishable key** (`sb_publishable_…`).
   Never copy the **secret** key (`sb_secret_…` or `service_role`) anywhere: it bypasses all
   protection.
2. On GitHub: **KOZZam/EcoBasket › Settings › Secrets and variables › Actions › Variables › New
   repository variable**, twice:
   - `SUPABASE_URL` = the Project URL
   - `SUPABASE_PUBLISHABLE_KEY` = the publishable key
3. The next publish includes accounts. You can also send me both values in the chat (they are
   public by design) and I'll build a test version first.

## Good to know

- **Free plan:** 50,000 monthly active users and 500 MB of database, which is plenty.
  **A free project is paused after 7 days without any use**, and you can resume it from the
  dashboard. Once people use it daily, that doesn't happen. The Pro plan ($25 a month) never pauses.
- **Requests for a copy of someone's data:** in Table Editor, filter `saved_carts` and `user_state`
  by the person's `user_id`, which you find under **Authentication › Users**. Export as CSV and
  email it within a month.
- **Deleting a person on request:** Authentication › Users › … › Delete user. Their data goes with it.
