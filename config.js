// Public values only. The publishable key is safe in the browser because Row Level Security protects the data.
// Use the PUBLISHABLE key from Supabase > Project Settings > API Keys (starts with sb_publishable_...)
// NEVER put the Secret key (sb_secret_...) here.
(function () {
  // Paste your real key ONCE here, in the quotes below.
  var PUBLISHABLE_KEY = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImdkcnBia2FtZGl2dmN6ZWNwc2t5Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY0Njc2OTQsImV4cCI6MjExMjA0MzY5NH0.FfxqVTLJR2CcBpFk78tsvVqbmuXhlFJzQyxrkOwGmS0";

  window.APP_CONFIG = {
    SUPABASE_URL: "https://gdrpbkamdivvczecpsky.supabase.co",
    // Both names point to the SAME key, so index.html and marketing.html
    // both work no matter which name they read.
    SUPABASE_ANON_KEY: PUBLISHABLE_KEY,
    SUPABASE_PUBLISHABLE_KEY: PUBLISHABLE_KEY,
    API_BASE: "" // leave empty when the frontend and /api are on the same Vercel project
  };
})();
