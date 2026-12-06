# HostelDesk — Supabase setup

This repository now includes `schema.sql`, a first secure database foundation. It is **not yet wired into the current browser app**; `index.html` still uses localStorage. Do not treat the hosted prototype as a multi-user production system.

## Apply the schema
1. Create a Supabase project at https://supabase.com/dashboard.
2. Open **SQL Editor → New query**.
3. Paste the contents of `schema.sql` and run it.
4. In **Authentication → Providers**, enable Email (and configure email confirmation).
5. Create your own admin account using Supabase Auth. The app integration must create each building with `owner_id = auth.uid()`; RLS will deny cross-account access.

## Browser key safety
- The Supabase **publishable/anon** key is intended for client use only when RLS policies are enabled and tested.
- Never place a `service_role` or secret key in HTML, JavaScript, GitHub, or browser storage.
- Configure redirect URLs and production domain in Auth settings.
- Test two separate users: each must see only their own buildings and associated rows.

## Schema scope
Buildings, rooms, students, fee payments, expenses, attendance, and reservations. The existing localStorage data is not automatically migrated. Before migration, export a backup and map the current local records to these relational tables; validate totals and partial-payment history.

## Still required before production
- Implement Supabase Auth sign-in/sign-out and session expiry in the UI.
- Replace localStorage reads/writes with authenticated database CRUD and loading/error states.
- Add server-side validation, transactional payment/receipt handling, and migration/import tooling.
- Review RLS policies with adversarial tests; verify room/student cross-building foreign-key consistency.
- Set backups, retention, privacy notice, and deploy/test on the real domain.

This scaffold intentionally does not claim live cloud sync or authentication until a project is configured and integration is implemented/tested.
