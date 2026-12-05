// Public values only. The publishable key is safe in the browser because Row Level Security protects the data.
// Use the PUBLISHABLE key from Supabase > Project Settings > API Keys (starts with sb_publishable_...)
// NEVER put the Secret key (sb_secret_...) here.
(function () {
  // Paste your real key ONCE here, in the quotes below.
  var PUBLISHABLE_KEY = "sb_publishable_EJL9Rm61M1OZV38loUMn0g_xE1tyNfY";

  window.APP_CONFIG = {
    SUPABASE_URL: "https://gdrpbkamdivvczecpsky.supabase.co",
    // Both names point to the SAME key, so index.html and marketing.html
    // both work no matter which name they read.
    SUPABASE_ANON_KEY: "sb_publishable_EJL9Rm61M1OZV38loUMn0g_xE1tyNfY";
    SUPABASE_PUBLISHABLE_KEY: "sb_publishable_EJL9Rm61M1OZV38loUMn0g_xE1tyNfY";
    API_BASE: "" // leave empty when the frontend and /api are on the same Vercel project
  };
})();
