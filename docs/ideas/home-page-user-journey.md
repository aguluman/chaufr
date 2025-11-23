
## Recommended Landing Page UX (CTA behavior)

These notes describe how the primary calls-to-action on the landing page should behave and inform users:

- **Hero CTAs**: use clear, separated actions such as `Login`, `Sign up`, `Request a Driver`, and `Become a Driver`. `Request a Driver` should be the primary action visually.
- **`Become a Driver`**: this action should expose public-facing information about driver onboarding and (optionally) a public list of ride requests that drivers may respond to. It should not force a driver to sign up or sign in before viewing the listing — drivers can browse first, then sign up when they want to apply.
- **`Request a Driver`**: this action should require a logged-in user because requesting a driver creates a booking tied to an account. If a visitor is not authenticated they should be redirected to the login/signup flow and then returned to the request flow after successful authentication.
- **Routing/Access**: implement redirect-to-login on protected pages (like `Request`) and allow public read-only pages (like driver listings or onboarding docs) to remain open.

If you'd like, I can implement the redirect flow for `/request` so unauthenticated users are sent to `/auth/login` and then brought back after logging in.