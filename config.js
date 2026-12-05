// Public values only. The anon key is safe in the browser because Row Level Security protects the data.
// Use the PUBLISHABLE key from Supabase > Project Settings > API Keys (starts with sb_publishable_...)
// NEVER put the Secret key (sb_secret_...) here.
window.APP_CONFIG = {
  SUPABASE_URL: "https://gdrpbkamdivvczecpsky.supabase.co",
  SUPABASE_ANON_KEY: "sb_publishable_EJL9Rm61M1OZV38loUMn0g_xE1tyNfY",
  API_BASE: ""   // leave empty when the frontend and /api are on the same Vercel project
};
