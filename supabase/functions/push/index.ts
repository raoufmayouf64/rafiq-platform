// Rafiq push: one notification to one account's phones.
//
// The phone registers its address in public.devices when it signs in (see
// lib/push.dart). This function turns a row of that table into an FCM message.
// It is called by the database (public.push_to, over pg_net), never by the app,
// so the credential that can send never leaves the server.
//
// Where to send and with what word comes from public.push_config, one row that
// the app cannot read. The credential itself is a function secret, set once in
// the dashboard and never written to a table, the repo or a message:
//
//   FCM_SERVICE_ACCOUNT   the whole service-account JSON for the Firebase
//                         project, on one line. This is the route to use.
//   PUSH_SECRET           the same word public.push_config holds.
//
// GOOGLE_REFRESH_TOKEN (with GOOGLE_CLIENT_ID and GOOGLE_CLIENT_SECRET) is the
// older alternative and is only used when no service account is set.
//
// Deploy with JWT verification OFF: the caller is the database, and the only
// key it carries is the shared word.

const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

type Config = { url: string; secret: string };
type ServiceAccount = { client_email: string; private_key: string; token_uri?: string; project_id?: string };

let cachedToken: { token: string; until: number } | null = null;

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}

function b64url(bytes: Uint8Array | string): string {
  const raw = typeof bytes === 'string' ? new TextEncoder().encode(bytes) : bytes;
  let s = '';
  for (const b of raw) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

function pemToDer(pem: string): Uint8Array {
  const body = pem.replace(/-----[^-]+-----/g, '').replace(/\s+/g, '');
  const bin = atob(body);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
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

/// A service account proves who it is by signing a short-lived assertion with
/// its own key. That is the whole OAuth exchange, with no secret shared.
async function fromServiceAccount(sa: ServiceAccount): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const uri = sa.token_uri || 'https://oauth2.googleapis.com/token';
  const unsigned = `${b64url(JSON.stringify({ alg: 'RS256', typ: 'JWT' }))}.${b64url(
    JSON.stringify({ iss: sa.client_email, scope: SCOPE, aud: uri, iat: now, exp: now + 3600 }),
  )}`;
  const key = await crypto.subtle.importKey(
    'pkcs8',
    pemToDer(sa.private_key),
    { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = new Uint8Array(
    await crypto.subtle.sign('RSASSA-PKCS1-v1_5', key, new TextEncoder().encode(unsigned)),
  );
  const assertion = `${unsigned}.${b64url(sig)}`;
  const r = await fetch(uri, {
    method: 'POST',
    headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
    body: new URLSearchParams({
      grant_type: 'urn:ietf:params:oauth:grant-type:jwt-bearer',
      assertion,
    }),
  });
  const j = await r.json();
  if (!r.ok) throw new Error(`service account ${r.status} ${JSON.stringify(j)}`);
  cachedToken = { token: j.access_token, until: now * 1000 + (Number(j.expires_in) || 3600) * 1000 };
  return cachedToken.token;
}

async function fromRefreshToken(): Promise<string> {
  const now = Date.now();
  const form = new URLSearchParams({
    grant_type: 'refresh_token',
    client_id: Deno.env.get('GOOGLE_CLIENT_ID') ?? '',
    client_secret: Deno.env.get('GOOGLE_CLIENT_SECRET') ?? '',
    refresh_token: Deno.env.get('GOOGLE_REFRESH_TOKEN') ?? '',
  });
  const r = await fetch('https://oauth2.googleapis.com/token', { method: 'POST', body: form });
  const j = await r.json();
  if (!r.ok) throw new Error(`refresh token ${r.status} ${JSON.stringify(j)}`);
  cachedToken = { token: j.access_token, until: now + (Number(j.expires_in) || 3600) * 1000 };
  return cachedToken.token;
}

async function accessToken(): Promise<string> {
  if (cachedToken && cachedToken.until > Date.now() + 60_000) return cachedToken.token;
  const raw = Deno.env.get('FCM_SERVICE_ACCOUNT') ?? '';
  if (raw.trim()) return await fromServiceAccount(JSON.parse(raw) as ServiceAccount);
  if (Deno.env.get('GOOGLE_REFRESH_TOKEN')) return await fromRefreshToken();
  throw new Error('no sender credential: set FCM_SERVICE_ACCOUNT');
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);

  const cfg = await readConfig();
  if (!cfg) return json({ error: 'push_config missing or unreadable' }, 500);
  const word = cfg.secret || (Deno.env.get('PUSH_SECRET') ?? '');
  if (!word || req.headers.get('x-push-secret') !== word) return json({ error: 'unauthorized' }, 401);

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
    token = await accessToken();
  } catch (e) {
    return json({ error: String(e) }, 502);
  }

  const project = Deno.env.get('FCM_PROJECT') ?? 'rafiq-platform-cad61';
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
    const r = await fetch(`https://fcm.googleapis.com/v1/projects/${project}/messages:send`, {
      method: 'POST',
      headers: { Authorization: `Bearer ${token}`, 'Content-Type': 'application/json' },
      body: JSON.stringify(message),
    });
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
