// Supabase Edge Function: ota-manifest
// Serves Expo Updates v1 manifest responses from public.ota_releases so phones
// download and apply JS/UI/logic patches silently without installing an APK.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const PROTOCOL_HEADERS = {
  'expo-protocol-version': '1',
  'expo-sfv-version': '0',
  'cache-control': 'private, max-age=0',
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type, expo-platform, expo-runtime-version, expo-protocol-version, expo-current-update-id, expo-embedded-update-id',
};

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: PROTOCOL_HEADERS });
  }

  try {
    const url = new URL(req.url);
    const platform = (
      req.headers.get('expo-platform') ??
      url.searchParams.get('platform') ??
      'android'
    )
      .trim()
      .toLowerCase();
    const runtimeVersion = (
      req.headers.get('expo-runtime-version') ??
      url.searchParams.get('runtimeVersion') ??
      '2.2.0'
    ).trim();
    const currentUpdateId = (
      req.headers.get('expo-current-update-id') ?? ''
    ).trim();

    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
    if (!supabaseUrl || !serviceRoleKey) {
      return new Response(
        JSON.stringify({ error: 'Missing Supabase server credentials' }),
        {
          status: 500,
          headers: { ...PROTOCOL_HEADERS, 'Content-Type': 'application/json' },
        }
      );
    }

    const adminClient = createClient(supabaseUrl, serviceRoleKey);

    const { data: release, error } = await adminClient
      .from('ota_releases')
      .select('update_id, version_label, release_notes, manifest, created_at')
      .eq('platform', platform)
      .eq('runtime_version', runtimeVersion)
      .eq('is_active', true)
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle();

    if (error) {
      return new Response(JSON.stringify({ error: error.message }), {
        status: 500,
        headers: { ...PROTOCOL_HEADERS, 'Content-Type': 'application/json' },
      });
    }

    // Optional plain browser health check
    if (url.searchParams.get('health') === '1') {
      return new Response(
        JSON.stringify({
          ok: true,
          platform,
          runtimeVersion,
          hasActiveRelease: Boolean(release),
          latestUpdateId: release?.update_id ?? null,
          versionLabel: release?.version_label ?? null,
        }),
        {
          status: 200,
          headers: { ...PROTOCOL_HEADERS, 'Content-Type': 'application/json' },
        }
      );
    }

    if (
      !release ||
      !release.manifest ||
      (currentUpdateId &&
        currentUpdateId.toLowerCase() ===
          String(release.update_id).toLowerCase())
    ) {
      return new Response(null, {
        status: 204,
        headers: PROTOCOL_HEADERS,
      });
    }

    return new Response(JSON.stringify(release.manifest), {
      status: 200,
      headers: {
        ...PROTOCOL_HEADERS,
        'Content-Type': 'application/json; charset=utf-8',
      },
    });
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { ...PROTOCOL_HEADERS, 'Content-Type': 'application/json' },
    });
  }
});
