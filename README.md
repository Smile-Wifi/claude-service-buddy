# Service Buddy AI

A services marketplace for the Philippines. **Find. Book. Grow.**

Customers find and book local pros. Merchants list services, manage booking requests and generate ad posters and videos with AI.

| Layer | Tool |
|---|---|
| Frontend | Static `index.html` (HTML, CSS, JS), hosted on Vercel |
| Code | GitHub, deployed automatically by Vercel |
| Database, login, storage | Supabase (Postgres SQL, Auth, Storage bucket) |
| Backend | Vercel Python functions in `api/` |
| Poster generation | Meta Model API (Muse Image) |
| Poster to video | Hugging Face Inference Providers |

---

## Folder structure

```
service-buddy/
├── index.html              Customer app + merchant app (one page, hash #merchant)
├── admin.html              Admin page: verify GCash payments, set GCash details
├── config.js               Public settings: Supabase URL, anon key, API base
├── api/                    Vercel serverless functions (Python)
│   ├── _lib.py             Shared helpers: login check, Supabase REST, bucket upload
│   ├── poster.py           POST /api/poster  prompt -> Meta -> bucket -> file URL
│   └── video.py            POST /api/video   poster -> Hugging Face -> bucket -> file URL
├── supabase/
│   ├── schema.sql          Tables, triggers, Row Level Security, `ads` bucket
│   ├── seed.sql            Optional demo merchants and services
│   └── migrations/
│       └── 2026-12-05_manual_payments.sql   Plans, payments, admins, private proof bucket
├── docs/
│   └── prompts/
│       └── manual-payment-verification.md   Ready-to-paste prompt for AI app builders
├── requirements.txt        Python packages for api/ (huggingface_hub)
├── vercel.json             Function settings (60 second limit)
├── .env.example            Names of the secret variables to set in Vercel
├── .gitignore              Keeps .env and build files out of GitHub
└── README.md               This file
```

Where things live:

- **Public settings** (`config.js`): Supabase URL and anon key. Safe in the browser because Row Level Security protects the data.
- **Secrets** (Vercel environment variables only): `SUPABASE_SERVICE_ROLE_KEY`, `MODEL_API_KEY`, `HF_TOKEN`. Never commit these.
- **Database rules**: all in `supabase/schema.sql`, not in the frontend.

---

## Database overview

| Table | Purpose |
|---|---|
| `merchants` | One per merchant. `id` starts at 1007. `user_id` links to the login. Has `plan`. |
| `services` | What a merchant offers: name, category, hourly rate, active or paused. |
| `bookings` | Customer requests. Status: Pending, Confirmed, Declined, Completed. |
| `messages` | Customer inbox, filled automatically by a database trigger. |
| `admin_messages` | Merchant messages sent through Contact Admin. |
| `reviews` | One review per completed booking (UI not built yet). |
| `ad_assets` | Log of generated posters and videos, with the bucket path and URL. |
| `plans` | Plan prices (Pro 299, Premium 599). The amount of every payment comes from here. |
| `payments` | Merchant GCash payments: reference no., screenshot path, Pending / Approved / Rejected, admin note. |
| `payment_settings` | The GCash name and number shown to merchants (one row). |
| `admins` | Users allowed to open `admin.html` and review payments. |

Storage: private bucket **`payment-proofs`** (payment screenshots, signed links only) and public bucket **`ads`**.

Storage detail for ads: Files are saved under `<user id>/posters/…png` and `<user id>/videos/…mp4`.

---

## Workflows

### 1. Customer booking

```mermaid
sequenceDiagram
  participant C as Customer
  participant App as index.html
  participant DB as Supabase
  participant M as Merchant
  C->>App: Browse categories and services
  C->>App: Tap Book (asks to log in if needed)
  App->>DB: Insert booking
  DB->>DB: Trigger copies service name, price, merchant. Status = Pending
  DB-->>C: Inbox message: "Got your request"
  M->>App: Open Bookings, tap Accept or Decline
  App->>DB: Update status only
  DB-->>C: Inbox message: "Your booking is confirmed"
  M->>App: Mark done after the job
```

### 2. Becoming a merchant

1. Sign up or log in as a normal user.
2. Open the menu, then **Become a Provider** (or Join as a merchant).
3. Enter business name and mobile number. A `merchants` row is created and you get a Merchant id.
4. **Services**: add services with a category and hourly rate. Active services show up for customers.
5. **Bookings**: accept, decline and complete requests.

### 3. AI Marketing (poster, then video)

```mermaid
flowchart LR
  A[Pick a service and mood] --> B[Create prompt<br/>store name added automatically]
  B --> C{Render poster}
  C -->|Quick preview| D[Poster drawn in browser<br/>no API]
  C -->|Render poster| E[/api/poster/]
  E --> F[Meta Muse Image]
  F --> G[(Supabase bucket: ads)]
  G --> H[Poster URL shown in app]
  D --> I[Poster to video]
  H --> I
  I --> J[/api/video/]
  J --> K[Hugging Face image-to-video]
  K --> L[(Supabase bucket: ads)]
  L --> M[Video URL shown in app]
```

Both `/api` calls send the user's Supabase login token. The function checks it, confirms the user is a merchant, then uses the service role key to save the file and log it in `ad_assets`.

### 4. Manual GCash payment (plan upgrade)

```mermaid
sequenceDiagram
  participant M as Merchant
  participant App as index.html
  participant DB as Supabase
  participant A as Admin (admin.html)
  M->>App: Subscription > Pay (Pro or Premium)
  App-->>M: Amount + admin GCash name and number
  M->>M: Pays in the GCash app
  M->>App: 13-digit reference no. + screenshot
  App->>DB: Upload to private bucket, insert payment (Pending)
  DB->>DB: Amount set from plans table. Same reference no. refused twice
  A->>DB: Open Pending, view screenshot by signed link
  A->>A: Match reference no. and amount in GCash Transactions
  A->>DB: Approve, or Reject with a reason
  DB->>DB: Trigger sets plan for 30 days, sends inbox message
  DB-->>M: "Payment received. Your plan is active"
```

Merchants cannot change their own plan. Direct updates to the plan column are blocked, so only an approved payment can change it.

### 5. Development and deployment

```mermaid
flowchart LR
  A[Edit code locally] --> B[Push branch to GitHub]
  B --> C[Vercel builds a preview URL]
  C --> D{Works?}
  D -->|No| A
  D -->|Yes| E[Merge to main]
  E --> F[Vercel deploys production]
```

Database changes are separate from code deploys: run the SQL in the Supabase SQL Editor. For changes after the first setup, add a new file under `supabase/migrations/` (for example `2026-12-10_add_reviews_ui.sql`) instead of editing `schema.sql`, so there is a record of what ran and when.

---

## First-time setup

1. **Supabase**: create a project.
   - SQL Editor: run `supabase/schema.sql`, then `supabase/seed.sql` (optional).
   - For quick testing, turn off Authentication > Providers > Email > "Confirm email".
2. **config.js**: paste the Project URL and anon key (Project Settings > API).
3. **GitHub**: create a repo and push this folder.
4. **Vercel**: import the repo. Framework: Other. No build command.
   Add these environment variables (see `.env.example`):

   | Variable | Where to get it |
   |---|---|
   | `SUPABASE_URL` | Supabase > Project Settings > API |
   | `SUPABASE_SERVICE_ROLE_KEY` | Same page (keep secret) |
   | `MODEL_API_KEY` | Meta Model API dashboard |
   | `HF_TOKEN` | Hugging Face > Settings > Access Tokens |
   | `META_IMAGE_MODEL` (optional) | Default `muse-image`. Confirm in Meta docs |
   | `HF_VIDEO_MODEL` (optional) | Default `Wan-AI/Wan2.2-I2V-A14B`. Use a model your provider serves |

5. **Redeploy** so the variables take effect.
6. **Payments**: in the SQL Editor run `supabase/migrations/2026-12-05_manual_payments.sql`. Sign up in the app, then run the two commented lines at the bottom of that file (make yourself admin, set your GCash name and number). Open `/admin.html` to review payments.
7. **Test**: sign up as a customer, then sign up a second account as a merchant, add a service, and book it from the customer account.

---

## Known gaps

- Plans last 30 days after approval but nothing downgrades them automatically yet (add a scheduled job).
- Payment checks are manual: edited screenshots are possible, so always match the reference number and amount in your own GCash history.
- Customers cannot leave reviews in the UI yet (table and rules are ready).
- Merchant phone numbers are publicly readable.
- `/api` functions have a 60 second limit, which may be short for some video models.
- Posters from image models can misspell text. The in-browser quick preview always spells the store name correctly.
- Not yet tested against live Supabase, Meta or Hugging Face accounts.
