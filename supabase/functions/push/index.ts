// Rafiq push: one notification to one account's phones.
//
// The phone registers its address in public.devices when it signs in (see
// lib/push.dart). This function turns a row of that table into an FCM message.
// It is called by the database (public.push_to, over pg_net), never by the app,
// so the credential that can send never leaves the server.
//
// Everything it needs is in public.push_config, one row: the shared word the
// database sends, and the sender's Google values. Nothing is typed into the
// dashboard except the code itself, and nothing here is readable by the app
// (that table has row level security on with no policy).
//
// Deploy with JWT verification OFF: the caller is the database, and the only
// key it carries is the shared word below.

const TOKEN_URL = 'https://oauth2.googleapis.com/token';

type Config = {
  url: string;
  secret: string;
  client_id: string;
  client_secret: string;
  refresh_token: string;
  project: string;
};

let cachedToken: { token: string; until: number } | null = null;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

async function readConfig(): Promise<Config | null> {
  const url = Deno.env.get('SUPABASE_URL') ?? '';
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  if (!url || !key) return null;
  const r = await fetch(`${url}/rest/v1/push_config?select=*&id=eq.1`, {
    headers: { apikey: key, Authorization: `Bearer ${key}` },
  });
  if (!r.ok) return null;
  const rows = (await r.json()) as Config[];
  return rows.length ? rows[0] : null;
}

async function accessToken(cfg: Config): Promise<string> {
  const now = Date.now();
  if (cachedToken && cachedToken.until > now + 60_000) return cachedToken.token;
  // The row wins; a function secret is the alternative place to keep them.
  const form = new URLSearchParams({
    grant_type: 'refresh_token',
    client_id: cfg.client_id || (Deno.env.get('GOOGLE_CLIENT_ID') ?? ''),
    client_secret: cfg.client_secret || (Deno.env.get('GOOGLE_CLIENT_SECRET') ?? ''),
    refresh_token: cfg.refresh_token || (Deno.env.get('GOOGLE_REFRESH_TOKEN') ?? ''),
  });
  const r = await fetch(TOKEN_URL, { method: 'POST', body: form });
  const j = await r.json();
  if (!r.ok) throw new Error(`google token ${r.status} ${JSON.stringify(j)}`);
  cachedToken = { token: j.access_token, until: now + (Number(j.expires_in) || 3600) * 1000 };
  return cachedToken.token;
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);

  const cfg = await readConfig();
  if (!cfg) return json({ error: 'push_config missing or unreadable' }, 500);
  const word = cfg.secret || (Deno.env.get('PUSH_SECRET') ?? '');
  if (!word || req.headers.get('x-push-secret') !== word) {
    return json({ error: 'unauthorized' }, 401);
  }

  let input: { to?: string; title?: string; body?: string; kind?: string; data?: Record<string, string> };
  try {
    input = await req.json();
  } catch {
    return json({ error: 'bad json' }, 400);
  }

  const to = (input.to ?? '').trim();
  const title = (input.title ?? '').trim();
  const body = (input.body ?? '').trim();
  if (!to || (!title && !body)) return json({ error: 'to, title or body required' }, 400);

  const url = Deno.env.get('SUPABASE_URL') ?? '';
  const key = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';

  const read = await fetch(`${url}/rest/v1/devices?select=token&teacher_id=eq.${to}`, {
    headers: { apikey: key, Authorization: `Bearer ${key}` },
  });
  if (!read.ok) return json({ error: `devices ${read.status}` }, 502);
  const rows = (await read.json()) as { token: string }[];
  if (rows.length === 0) return json({ sent: 0, reason: 'no device for that account' });

  let token: string;
  try {
    token = await accessToken(cfg);
  } catch (e) {
    return json({ error: String(e) }, 502);
  }

  let sent = 0;
  const failed: string[] = [];
  for (const row of rows) {
    const message = {
      message: {
        token: row.token,
        notification: { title: title || 'رفيق', body },
        android: { priority: 'HIGH' },
        data: { kind: input.kind ?? 'other', ...(input.data ?? {}) },
      },
    };
    const r = await fetch(
      `https://fcm.googleapis.com/v1/projects/${cfg.project || 'rafiq-platform-cad61'}/messages:send`,
      {
        method: 'POST',
        headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
        body: JSON.stringify(message),
      },
    );
    if (r.ok) {
      sent++;
      continue;
    }
    const text = await r.text();
    failed.push(`${r.status} ${text.slice(0, 160)}`);
    // A token FCM no longer knows belongs to a phone that was reinstalled or
    // signed out: drop it so the next send does not wait on it.
    if (r.status === 404 || text.includes('UNREGISTERED') || text.includes('INVALID_ARGUMENT')) {
      await fetch(`${url}/rest/v1/devices?token=eq.${encodeURIComponent(row.token)}`, {
        method: 'DELETE',
        headers: { apikey: key, Authorization: `Bearer ${key}` },
      });
    }
  }

  return json({ sent, total: rows.length, failed });
});
