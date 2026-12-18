// Copy the Project URL and publishable key from Supabase > Project Settings > API.
// A publishable/anon key is intended for browser use. Never put a secret/service_role key here.
window.PC_CARE_SUPABASE = {
  url: "https://ujgwtyeiowpywvxfsgpy.supabase.co",
  publishableKey: "sb_publishable_eF4fARB_ukP9a4IYiR1IZg_KVX5uiAl"
};

const pcCareConfig = window.PC_CARE_SUPABASE;
if (window.supabase && pcCareConfig && pcCareConfig.url.startsWith("https://") &&
    !pcCareConfig.url.includes("YOUR_PROJECT_REF") &&
    pcCareConfig.publishableKey && !pcCareConfig.publishableKey.includes("YOUR_")) {
  window.pcCareSupabase = window.supabase.createClient(pcCareConfig.url, pcCareConfig.publishableKey);
}
