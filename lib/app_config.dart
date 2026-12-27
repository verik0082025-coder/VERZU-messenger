const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://b4c6067d7205cecc9974459ac7e92a17.supa.tatcloud.ru',
);

const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_Zn9GH1WNgC1QdSelWVXqVSOs824q',
);

final supabaseConfigured =
    supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
