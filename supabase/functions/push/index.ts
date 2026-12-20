// Rafiq push: one notification to one account's phones.
//
// The phone registers its address in public.devices when it signs in (see
// lib/push.dart). This function turns a row of that table into an FCM message.
// It is called by the database (public.push_to, over pg_net), never by the app,
// so the credential that can send stays on the server.
//
// Secrets it needs, set once in the Supabase dashboard:
//   GOOGLE_CLIENT_ID / GOOGLE_CLIENT_SECRET / GOOGLE_REFRESH_TOKEN
//     the Firebase project's own sender (project rafiq-platform-cad61)
//   PUSH_SECRET
//     the shared word the database sends in x-push-secret
// SUPABASE_URL and SUPABASE_SERVICE_ROLE_KEY are provided by Supabase itself.

const TOKEN_URL = 'https://oauth2.googleapis.com/token';
const PROJECT = Deno.env.get('FCM_PROJECT') ?? 'rafiq-platform-cad61';
const SEND_URL = `https://fcm.googleapis.com/v1/projects/${PROJECT}/messages:send`;

let cached: { token: string; until: number } | null = null;

async function accessToken(): Promise<string> {
  const now = Date.now();
  if (cached && cached.until > now + 60_000) return cached.token;
  const form = new URLSearchParams({
    grant_type: 'refresh_token',
    client_id: Deno.env.get('GOOGLE_CLIENT_ID') ?? '',
    client_secret: Deno.env.get('GOOGLE_CLIENT_SECRET') ?? '',
    refresh_token: Deno.env.get('GOOGLE_REFRESH_TOKEN') ?? '',
  });
  const r = await fetch(TOKEN_URL, { method: 'POST', body: form });
  const j = await r.json();
  if (!r.ok) throw new Error(`token ${r.status} ${JSON.stringify(j)}`);
  cached = { token: j.access_token, until: now + (Number(j.expires_in) || 3600) * 1000 };
  return cached.token;
}

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);

  const secret = Deno.env.get('PUSH_SECRET') ?? '';
  if (!secret || req.headers.get('x-push-secret') !== secret) return json({ error: 'unauthorized' }, 401);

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
  if (!url || !key) return json({ error: 'server not configured' }, 500);

  const read = await fetch(`${url}/rest/v1/devices?select=token&teacher_id=eq.${to}`, {
    headers: { apikey: key, Authorization: `Bearer ${key}` },
  });
  if (!read.ok) return json({ error: `devices ${read.status}` }, 502);
  const rows = (await read.json()) as { token: string }[];
  if (rows.length === 0) return json({ sent: 0, reason: 'no device for that account' });

  let token: string;
  try {
    token = await accessToken();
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
    const r = await fetch(SEND_URL, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(message),
    });
    if (r.ok) {
      sent++;
      continue;
    }
    const text = await r.text();
    failed.push(`${r.status} ${text.slice(0, 120)}`);
    // A token FCM no longer knows is a phone that was reinstalled or signed
    // out: drop it so the next send does not wait on it.
    if (r.status === 404 || text.includes('UNREGISTERED') || text.includes('INVALID_ARGUMENT')) {
      await fetch(`${url}/rest/v1/devices?token=eq.${encodeURIComponent(row.token)}`, {
        method: 'DELETE',
        headers: { apikey: key, Authorization: `Bearer ${key}` },
      });
    }
  }

  return json({ sent, total: rows.length, failed });
});
