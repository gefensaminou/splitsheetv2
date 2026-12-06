// SplitSheet settings. Fill these in before launch. See README.md.
// Everything here is safe to be public: the Supabase anon key only works within the
// row-level security rules in supabase/schema.sql.
window.SPLITSHEET_CONFIG = {
  // Supabase project (Settings > API). Leave blank to run in device-only preview mode.
  supabaseUrl: '',
  supabaseAnonKey: '',

  // Cloudflare Web Analytics site token (Analytics & Logs > Web Analytics). Leave blank to switch off.
  cloudflareBeaconToken: '',

  // The link people share. Opens straight into a blank card.
  quickLink: 'https://splitsheet.co.uk/#make',

  // Where bug reports go if the database is not set up, and the handle shown in the footer.
  supportEmail: '',
  supportHandle: '', // e.g. '@splitsheet.uk'

  // Shown in the privacy policy and terms. Both must be filled in before launch.
  legal: {
    operator: '', // your full name, or your company name and number
    email: '',
    updated: '6 December 2026'
  }
};
