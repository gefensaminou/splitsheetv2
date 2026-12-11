// /r/<id>: the normal page, with the link-preview tags rewritten for this receipt so WhatsApp,
// iMessage and X show the event title and the receipt picture.
const SB = 'https://mgxrfmotfrdiwvinwute.supabase.co';
const KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Im1neHJmbW90ZnJkaXd2aW53dXRlIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTY1ODUwNTksImV4cCI6MjExMjE2MTA1OX0.GLcTpvLY-w-RGgCcNlkIfR-0jGXncViUJpayHxZVSyQ';

const strip = (s) => String(s || '').replace(/\p{Extended_Pictographic}\uFE0F?/gu, '').replace(/\s{2,}/g, ' ').trim();
const day = (iso) => {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(iso || '')) return '';
  return new Date(iso + 'T12:00:00Z').toLocaleDateString('en-GB', { weekday: 'short', day: 'numeric', month: 'short', year: 'numeric', timeZone: 'UTC' });
};

export async function onRequest({ request, env, params }) {
  const id = String(params.id || '').toLowerCase();
  const page = await env.ASSETS.fetch(new URL('/', request.url));
  if (!/^[a-z0-9]{8,12}$/.test(id)) return page;
  let row = null;
  try {
    const r = await fetch(SB + '/rest/v1/rpc/get_shared_receipt', {
      method: 'POST',
      headers: { apikey: KEY, authorization: 'Bearer ' + KEY, 'content-type': 'application/json' },
      body: JSON.stringify({ p_id: id }),
    });
    const j = await r.json();
    row = Array.isArray(j) ? j[0] : null;
  } catch (e) { /* fall through to the normal page */ }
  if (!row) return page;

  const title = strip(row.title) + (row.city ? ' // ' + strip(row.city) : '') + ' ' + (row.emoji || '');
  const desc = [strip(row.venue), day(row.event_date), 'Printed via SplitSheet'].filter(Boolean).join(' • ');
  const img = row.has_img ? SB + '/storage/v1/object/public/public-receipts/og/' + id + '.jpg' : 'https://splitsheet.co.uk/og-receipt.png';
  const type = row.has_img ? 'image/jpeg' : 'image/png';
  const url = 'https://splitsheet.co.uk/r/' + id;
  const set = (v) => ({ element(e) { e.setAttribute('content', v); } });

  const out = new HTMLRewriter()
    .on('title', { element(e) { e.setInnerContent(title.trim()); } })
    .on('meta[name="description"]', set(desc))
    .on('meta[property="og:title"]', set(title.trim()))
    .on('meta[property="og:description"]', set(desc))
    .on('meta[property="og:url"]', set(url))
    .on('meta[property="og:image"]', set(img))
    .on('meta[property="og:image:type"]', set(type))
    .on('meta[property="og:image:alt"]', set('SplitSheet receipt for ' + strip(row.title)))
    .on('meta[name="twitter:title"]', set(title.trim()))
    .on('meta[name="twitter:description"]', set(desc))
    .on('meta[name="twitter:image"]', set(img))
    .on('link[rel="canonical"]', { element(e) { e.setAttribute('href', url); } })
    .transform(page);
  const h = new Headers(out.headers);
  h.set('cache-control', 'public, max-age=300');
  return new Response(out.body, { status: 200, headers: h });
}
