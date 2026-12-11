// One-click unsubscribe link used in our emails. Hands the token to the Supabase function.
const FN = 'https://mgxrfmotfrdiwvinwute.supabase.co/functions/v1/email-unsub';
export async function onRequest({ request }) {
  const t = new URL(request.url).searchParams.get('t') || '';
  const res = await fetch(`${FN}?t=${encodeURIComponent(t)}`, { method: request.method === 'POST' ? 'POST' : 'GET' });
  const type = res.headers.get('content-type') || 'text/html; charset=utf-8';
  return new Response(res.body, { status: res.status, headers: { 'content-type': type, 'cache-control': 'no-store', 'x-robots-tag': 'noindex' } });
}
