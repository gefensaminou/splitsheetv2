// Same-origin image proxy for event flyers: /api/img?u=<image url>&r=<event page url>
// Lets the browser canvas draw and export scraped flyers without CORS taint.
// Only public https hosts, images only (jpeg/png/webp), 4 MB cap, referer limited to ticketing hosts.
const OK_REF = /(^|\.)(fatsoma\.com|skiddle\.com|eventbrite\.com|eventbrite\.co\.uk|dice\.fm|ra\.co|fixr\.co)$/i;
const BAD_HOST = /(^|\.)(localhost|local|internal|lan|home|corp)$/;

function publicHost(u) {
  const h = u.hostname.toLowerCase();
  if (u.protocol !== 'https:' || u.port || u.username || u.password) return false;
  if (!h.includes('.') || h.includes(':') || /^\d+\.\d+\.\d+\.\d+$/.test(h) || BAD_HOST.test(h)) return false;
  return true;
}
const fail = (s, m) => new Response(m, { status: s, headers: { 'cache-control': 'no-store' } });

export async function onRequestGet({ request }) {
  const q = new URL(request.url).searchParams;
  let u, ref = '';
  try { u = new URL(q.get('u') || ''); } catch (_) { return fail(400, 'bad url'); }
  try { const r = new URL(q.get('r') || ''); if (r.protocol === 'https:' && OK_REF.test(r.hostname)) ref = r.href; } catch (_) { /* no referer */ }
  try {
    for (let i = 0; i < 3; i++) {
      if (!publicHost(u)) return fail(400, 'host not allowed');
      const headers = { accept: 'image/jpeg,image/png,image/webp', 'user-agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36' };
      if (ref) headers.referer = ref;
      const r = await fetch(u.href, { redirect: 'manual', headers, signal: AbortSignal.timeout(8000) });
      if (r.status >= 300 && r.status < 400) {
        const loc = r.headers.get('location');
        if (!loc) return fail(502, 'redirect');
        u = new URL(loc, u);
        continue;
      }
      if (!r.ok) return fail(502, 'upstream ' + r.status);
      const ct = (r.headers.get('content-type') || '').split(';')[0].trim().toLowerCase();
      if (!/^image\/(jpeg|png|webp)$/.test(ct)) return fail(415, 'not an image');
      const len = Number(r.headers.get('content-length') || 0);
      if (len > 4_000_000) return fail(413, 'too big');
      const buf = await r.arrayBuffer();
      if (buf.byteLength > 4_000_000) return fail(413, 'too big');
      return new Response(buf, { status: 200, headers: { 'content-type': ct, 'cache-control': 'public, max-age=86400', 'x-content-type-options': 'nosniff' } });
    }
  } catch (_) { return fail(502, 'fetch failed'); }
  return fail(502, 'too many redirects');
}
