# Prompt: manual GCash payment verification

Paste the text in the box into Lovable (or any AI app builder). Change the words in [brackets] first.
It builds the same flow used in this project: customer pays by GCash, uploads a screenshot and the reference number, an admin checks it by hand and approves.

```
Build a manual payment verification feature for my [APP NAME] app. Stack: React, Tailwind, Supabase (Postgres, Auth, Storage). Mobile-first, Philippine peso (₱), simple English.

GOAL
People pay me by GCash outside the app. In the app they submit proof of payment. An admin checks it against the real GCash transaction history and approves or rejects it. Approval unlocks [WHAT THEY PAID FOR, e.g. a Pro plan for 30 days / a booking / wallet credit]. No payment gateway, no webhooks.

USER FLOW
1. The user picks what to pay for. The app shows the exact amount, the admin's GCash name and GCash number (editable by the admin in settings).
2. The user pays in the GCash app.
3. Back in my app the user enters the 13-digit GCash reference number, optionally the name on their GCash, and uploads a screenshot of the receipt (image only, max 5 MB).
4. The submission shows as "Pending". The user sees a history of their payments with status and any admin note.
5. The admin opens a separate /admin page, sees Pending payments, each with: user, item, amount, reference number in large text, screenshot (tap to enlarge), time submitted.
6. The admin checks GCash > Transactions for the same reference number and amount, then taps Approve, or Reject with a required reason.
7. Approve: unlock [WHAT THEY PAID FOR] and send the user an inbox/notification message. Reject: send the reason to the user, who may submit again.

DATABASE (Supabase SQL, with Row Level Security on every table)
- admins(user_id)
- payment_settings(id = 1 only, gcash_name, gcash_number)
- prices table for each payable item (the amount is stored here)
- payments(id, user_id, item, amount, reference_no, sender_name, screenshot_path, status Pending/Approved/Rejected, admin_note, reviewed_by, reviewed_at, created_at)
- Private storage bucket "payment-proofs": images only, 5 MB limit, files saved under <user id>/<timestamp>.<ext>

SECURITY RULES (important)
- Amount is set by a database trigger from the prices table. Never trust the amount sent by the browser.
- reference_no must match exactly 13 digits (strip spaces before saving).
- A partial unique index allows each reference number only once while status is Pending or Approved. Rejected ones may be resubmitted. Show a clear message on duplicates.
- Users can only insert their own payments and read their own. Only admins can read all and update.
- A trigger lets admins change only status and admin_note, only while status is Pending, and fills reviewed_by and reviewed_at. Rejecting requires a note.
- Approval logic runs in a database trigger (security definer), not in the browser. Users must not be able to unlock anything themselves: revoke their direct update rights on the unlocked column.
- Screenshots are private. The admin page loads them through short-lived signed URLs (15 minutes).
- The /admin page only works for users listed in admins.

SCREENS
- User: "Pay" screen (amount, GCash details, form, upload), "My payments" list with status pills.
- Admin (/admin): tabs Pending, Approved, Rejected, Settings. Cards with large reference number, screenshot, Approve and Reject buttons with a reason box. Settings edits the GCash name and number.
- Friendly empty states and error messages. Toasts for success. Disable buttons while uploading.

DO NOT BUILD
Automatic verification, GCash API or webhook, refunds, card payments.

DELIVER
The SQL (tables, triggers, policies, bucket), the React components, and short steps to make myself an admin with my email.
```

## After you paste it

1. Run the SQL it gives you in the Supabase SQL Editor.
2. Make yourself admin: `insert into admins (user_id) select id from auth.users where email = 'YOU@EXAMPLE.COM';`
3. Open /admin and set your GCash name and number in Settings.
4. Test with two accounts: submit a payment with one, approve it with the admin.
5. Check that a second submission with the same reference number is refused.

## Reminder about manual checking

Screenshots can be edited. Always match the reference number and amount in your own GCash transaction history before you approve.
