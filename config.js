// SplitSheet settings. Fill these in before launch. See README.md.
// Everything here is safe to be public: the Supabase anon key only works within the
// row-level security rules in supabase/schema.sql.
window.SPLITSHEET_CONFIG = {
  // Supabase project (Settings > API). Leave blank to run in device-only preview mode.
  supabaseUrl: 'https://mgxrfmotfrdiwvinwute.supabase.co',
  supabaseAnonKey: 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1neHJmbW90ZnJkaXd2aW53dXRlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY1ODUwNTksImV4cCI6MjExMjE2MTA1OX0.GLcTpvLY-w-RGgCcNlkIfR-0jGXncViUJpayHxZVSyQ',

  // PostHog project key (public, starts with phc_). Events go through /ingest on our own domain.
  // Leave blank to switch analytics off. posthogPersistence 'memory' sets no cookies, so no banner is needed.
  posthogKey: 'phc_mz4TfM97jkoPNjo3kN5q4h6mVBCUaszwsnSCq7URHBKQ',
  posthogUiHost: 'https://eu.posthog.com',
  posthogPersistence: 'memory',

  // Cloudflare Web Analytics site token (Analytics & Logs > Web Analytics). Leave blank to switch off.
  cloudflareBeaconToken: '',

  // The link people share. Opens straight into a blank card.
  quickLink: 'https://splitsheet.co.uk/create',

  // Where bug reports go if the database is not set up, and the handle shown in the footer.
  supportEmail: '',
  supportHandle: '', // e.g. '@splitsheet.uk'

  // Shown in the privacy policy and terms. Both must be filled in before launch.
  legal: {
    operator: 'SplitSheet', // your full name, or your company name and number
    email: 'jeff@splitsheet.co.uk',
    updated: '11 December 2026'
  }
};
