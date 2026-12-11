# SplitSheet

Recap cards for promoters. Type your numbers, or drop a ticket CSV, and get:

- **For the story:** a set of three cards. 1 · The turnout, 2 · How it sold (percentages only), 3 · Big up (top rep or crew).
- **For the GC:** the money breakdown for you and your partners.
- **Your run:** a recap of a whole series or term (needs a free account).

It is one static page (`index.html`) plus `config.js`. There's no build step. Accounts, saved events, analytics and bug reports run on Supabase. Without Supabase set up, the site still works: cards need no login, and accounts fall back to a device-only preview.

```
index.html            the whole site
config.js             your keys and contact details (all safe to be public)
og-image.png          the link preview image for WhatsApp, Instagram and iMessage
supabase/schema.sql   database tables, security rules and analytics views
apple-touch-icon.png  the square icon iMessage and iPhone home screens use
_headers              security headers for Cloudflare Pages
```

## Launch checklist

### 1. Supabase (accounts, My events, analytics, bug reports)
Done already: the project `splitsheet` (London, ref `mgxrfmotfrdiwvinwute`) exists, `supabase/schema.sql` has been applied, and the keys are in `config.js`. What's left is in the dashboard:

1. (Done) Project created.
2. (Done) Schema applied.
3. Go to **Authentication > Sign In / Providers** and check that **Email** is on.
4. Go to **Authentication > Email Templates > Magic Link** and add the code to the email, so people in Instagram's or WhatsApp's in-app browser can type it in instead of opening a link:
   ```html
   <h2>Your SplitSheet sign-in</h2>
   <p>Your code: <strong>{{ .Token }}</strong></p>
   <p>Or <a href="{{ .ConfirmationURL }}">tap here to sign in</a>.</p>
   ```
5. Go to **Authentication > URL Configuration**. Set **Site URL** to `https://splitsheet.co.uk`, and add `https://splitsheet.co.uk/*` and your preview URL to the redirect URLs.
6. (Done) Keys in `config.js`.
7. Before real traffic, set up custom SMTP (Resend or Postmark both have free tiers) under **Authentication > SMTP**. Supabase's built-in email is rate-limited to a few emails an hour.

### 2. Hosting on Cloudflare Pages (free, and it includes the analytics)
1. In Cloudflare, go to **Workers & Pages > Create > Pages > Connect to Git** and pick this repo. Leave the build command empty and set the output directory to `/`.
2. Add `splitsheet.co.uk` under **Custom domains**.
3. Go to **Analytics & Logs > Web Analytics**, add the site and copy the token into `cloudflareBeaconToken` in `config.js`.

### 3. Fill in before launch
In `config.js`:
- `legal.operator`: your name, or your company name and number.
- `legal.email`: the contact email used in the privacy policy and terms.
- `supportEmail` and `supportHandle`: where bug reports go, and the handle shown in the footer.

Until these are filled in, the privacy policy and terms show yellow "add before launch" markers. I'm not a lawyer: the privacy policy and terms are a sensible starting point for a small UK site with no tracking cookies, but get them checked before you take payments or run sponsor deals.

## Reading your numbers

Open Supabase's **SQL Editor** and run any of these:

```sql
select * from funnel_daily;          -- visits per day, and how far each got
select * from template_leaderboard;  -- which looks, typefaces and cards people export
select * from csv_failures;          -- CSV imports that broke, per day
select * from feedback order by at desc;  -- bug reports and look requests
```

Cloudflare Web Analytics shows page views, countries, devices and referrers (for example how many came from Instagram).

What gets logged: event names such as `view_main`, `view_app`, `csv_import`, `download`, `download_all`, `video`, `caption`, `share_open`, `signed_in`, `save_night`, `photo_added` and `feedback`, plus each visit's look settings. Each visit gets a random ID that is never stored on the device, so there are no cookies and nothing to consent to.

## Notes
- CSV files are read in the browser and never uploaded. Name, email and phone columns are ignored.
- Photos added to cards are resized in the browser and are not saved to accounts.
- On phones and in-app browsers (Instagram, WhatsApp), downloads open a save sheet. People press and hold a card to save it, or tap "Save or share", which opens the native share sheet.

## Pages and URLs

Every page has its own path. They are all served by the one `index.html` through the `_redirects` rule, and the page picks the right view from the URL.

| URL | Page |
|---|---|
| `/` | Home |
| `/how` | How it works |
| `/create/event`, `/create/studio`, `/create/export` | Wizard steps 2 to 4 |
| `/create`, `/create/story`, `/create/build` | The card studio: role, story angle, then the editor |
| `/events` | My events (signed in) |
| `/wall` | Global wall |
| `/leeds`, `/manchester`, any city | City wall |
| `/@handle` | Personal wall |
| `/privacy`, `/terms` | Legal |

Old `/#make`, `/#build`, `/#events` and `/#how` links still work: they are rewritten to the new paths on load. Page names that are reserved and can never be a city: `create`, `how`, `events`, `privacy`, `terms`, `wall`.

## Explore, emails, analytics and share links (setup)

- **PostHog:** put the project key (`phc_...`) in `config.js` as `posthogKey`. Events go through `/ingest` (see `functions/ingest/[[path]].js`). If the PostHog project is US, set `POSTHOG_REGION=us` in the Pages environment.
- **Emails:** Supabase functions `email-send` and `email-unsub`. Needs the `RESEND_API_KEY` secret (and optionally `MAIL_FROM`, default `SplitSheet <hello@splitsheet.co.uk>`; the domain must be verified in Resend). The Thursday 17:00 UTC send is a pg_cron job (`weekly-lineup-email`).
- **Explore / share links:** tables `events_feed`, `shared_receipts`, `account_prefs`, storage bucket `public-receipts`. `/r/<id>` is served by `functions/r/[id].js` so link previews carry the right title and image.
