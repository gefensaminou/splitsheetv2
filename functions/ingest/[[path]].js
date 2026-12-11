// PostHog reverse proxy. The browser talks to splitsheet.co.uk/ingest/*, which keeps ad blockers
// from dropping the events. Set POSTHOG_REGION=us in Pages settings if the PostHog project is US.
export async function onRequest({ request, env }) {
  const region = (env.POSTHOG_REGION || 'eu').toLowerCase() === 'us' ? 'us' : 'eu';
  const apiHost = `${region}.i.posthog.com`;
  const assetHost = `${region}-assets.i.posthog.com`;
  const url = new URL(request.url);
  const path = url.pathname.replace(/^\/ingest/, '') || '/';
  const host = path.startsWith('/static/') ? assetHost : apiHost;
  const headers = new Headers(request.headers);
  headers.set('host', host);
  headers.delete('cookie');
  const res = await fetch(`https://${host}${path}${url.search}`, {
    method: request.method,
    headers,
    body: request.method === 'GET' || request.method === 'HEAD' ? undefined : request.body,
    redirect: 'follow',
  });
  const out = new Headers(res.headers);
  out.delete('set-cookie');
  return new Response(res.body, { status: res.status, headers: out });
}
