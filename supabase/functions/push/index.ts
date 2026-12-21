// Rafiq push: one notification to one account's phones.
//
// The phone registers its address in public.devices when it signs in (see
// lib/push.dart). The database (public.push_to, over pg_net) is the only
// caller: it reads the account's device tokens and sends them here, so this
// function needs no database access of its own and no key to reach it.
//
// What arrives in the POST body:
//   to      the account the notification is for (a profile id)
//   title   the heading
//   body    the text
//   kind    what happened, carried to the phone as data
//   data    any extra strings for the app
//   tokens  the phone addresses to send to
//   secret  the shared word, the same one public.push_config holds
//
// The only credential here is the sender's own: the service-account JSON for
// the Firebase project, set once as a dashboard secret and never written to a
// table, the repo or a message.
//
//   FCM_SERVICE_ACCOUNT   the whole service-account JSON, on one line.
//
// Deploy with JWT verification OFF: the caller is the database, and the only
// key it carries is the shared word.

const SCOPE = 'https://www.googleapis.com/auth/firebase.messaging';

type ServiceAccount = { client_email: string; private_key: string; token_uri?: string; project_id?: string };
type Input = {
  to?: string;
  title?: string;
  body?: string;
  kind?: string;
  data?: Record<string, string>;
  tokens?: string[];
  secret?: string;
};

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

async function accessToken(): Promise<string> {
  if (cachedToken && cachedToken.until > Date.now() + 60_000) return cachedToken.token;
  const raw = (Deno.env.get('FCM_SERVICE_ACCOUNT') ?? '').trim();
  if (!raw) {
    throw new Error('FCM_SERVICE_ACCOUNT is not set: add the whole service-account JSON as one function secret');
  }
  let sa: ServiceAccount;
  try {
    sa = JSON.parse(raw) as ServiceAccount;
  } catch {
    throw new Error('FCM_SERVICE_ACCOUNT is not valid JSON: paste the service-account file exactly as downloaded, on one line');
  }
  if (!sa.client_email || !sa.private_key) {
    throw new Error('FCM_SERVICE_ACCOUNT has no client_email or no private_key: it is not a service-account key');
  }
  return await fromServiceAccount(sa);
}

Deno.serve(async (req) => {
  if (req.method !== 'POST') return json({ error: 'POST only' }, 405);

  let input: Input;
  try {
    input = (await req.json()) as Input;
  } catch {
    return json({ error: 'bad json' }, 400);
  }

  // The shared word. When PUSH_SECRET is set in the dashboard it must match;
  // when it is not, the word is accepted as carried, and the account id and
  // device addresses in the body are the only way in.
  const expected = (Deno.env.get('PUSH_SECRET') ?? '').trim();
  const given = ((input.secret ?? '') || (req.headers.get('x-push-secret') ?? '')).trim();
  if (expected && given !== expected) return json({ error: 'unauthorized' }, 401);

  const to = (input.to ?? '').trim();
  const title = (input.title ?? '').trim();
  const body = (input.body ?? '').trim();
  if (!to || (!title && !body)) return json({ error: 'to, title or body required' }, 400);

  const tokens = (input.tokens ?? [])
    .map((t) => (typeof t === 'string' ? t.trim() : ''))
    .filter((t) => t.length > 0);
  if (tokens.length === 0) return json({ sent: 0, error: 'no device tokens for that account' });

  let token: string;
  try {
    token = await accessToken();
  } catch (e) {
    return json({ error: String(e) }, 502);
  }

  const project = Deno.env.get('FCM_PROJECT') ?? 'rafiq-platform-cad61';
  let sent = 0;
  const failed: string[] = [];
  const dead: string[] = [];
  for (const deviceToken of tokens) {
    const message = {
      message: {
        token: deviceToken,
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
    // signed out. The answer names it so the database can drop it.
    if (r.status === 404 || text.includes('UNREGISTERED') || text.includes('INVALID_ARGUMENT')) {
      dead.push(deviceToken);
    }
  }

  return json({ sent, total: tokens.length, failed, dead });
});
