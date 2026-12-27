const supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://geodzkquclvmfdhufgfo.supabase.co',
);

const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
  defaultValue: 'sb_publishable_qLgUtNtL2Hd9N3hzdAmZzg_l7NGS8S7',
);

const supabaseConfigured =
    supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
