# PC Care + Supabase

## 1. Create the database objects

In Supabase, open **SQL Editor**, create a query, paste all of `supabase-schema.sql`, and run it.

The SQL creates the repair request table, admin profile and system settings tables, a private `pc-care-attachments` Storage bucket, row-level security policies, a public request-submission function, and a ticket lookup function. Public users can upload up to three JPG/PNG/WEBP images, up to 5 MB each, but cannot read uploaded images. Admins open attachments from the request details through short-lived signed URLs. Public users cannot read the requests table directly. Ticket lookup requires both the ticket number and the contact value entered with the request. If the database was created earlier, run the updated SQL again to add the settings/attachment columns and policies.

## 2. Create an administrator

In **Authentication → Users**, add an email and password for the administrator. Copy the user's UUID, then run the final bootstrap `insert` example in `supabase-schema.sql` with that UUID and a display name. Do not create an admin profile for a public user. Admin sign-in checks this profile before loading records. Configure the password recovery redirect URL in Supabase Auth URL Configuration to include the deployed `admin.html` URL.

## 3. Set the browser key

Copy `supabase-config.js` to a local copy if you want to keep your project settings separate. Set `url` to your Supabase Project URL and `publishableKey` to the project's publishable key (the older `anon` key also works). Never use the `secret` or `service_role` key in browser code.

## 4. Deploy with GitHub Pages

1. Push the project to a GitHub repository on the `main` branch. The workflow at `.github/workflows/deploy-pages.yml` deploys the site files on every push to `main`.
2. In the repository, open **Settings → Pages** and set **Build and deployment → Source** to **GitHub Actions**. The first deployment starts from the **Actions** tab; later pushes deploy automatically.
3. Keep `index.html`, `admin.html`, and `supabase-config.js` together in the repository root. The workflow publishes only these three files. The browser publishable/anon key in `supabase-config.js` is designed to be public; never put a `secret` or `service_role` key there.
4. After the first deployment, add the Pages address to Supabase **Authentication → URL Configuration**. For a project site, the address is `https://<github-user>.github.io/<repository>/`; set it as the **Site URL** and add both it and `https://<github-user>.github.io/<repository>/admin.html` under **Redirect URLs**. The admin URL is used for password recovery. Replace the placeholders with the actual GitHub username and repository name.

Do not open the pages as `file://`; use the deployed Pages URL or a local HTTP server so Supabase Auth redirects work.

## What works after configuration

With the SQL installed and `supabase-config.js` filled in, the public form uploads optional images to private Storage and writes through `submit_pc_care_request`; public tracking calls `track_pc_care_request` with the ticket number and the same contact value; admin sign-in and password recovery use Supabase Auth and check the admin profile; admin status changes and system settings write to the database under RLS. Dashboard totals and reports are calculated from repair requests. Without project values or the SQL setup, the site reports that the service is unavailable rather than showing fabricated requests. The browser loads Supabase JS from jsDelivr, so the deployed site needs internet access.

Do not share an administrator password or a secret/service-role key.
