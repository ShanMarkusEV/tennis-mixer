// Cloudflare Pages Function: everything under /android/ answers 404.
// The android/ folder holds the Flutter app's source. It lives in this repo, so Pages uploads it with the
// site; this keeps it from being served on 10nis.win.
export async function onRequest({request, env}) {
  const nf = await env.ASSETS.fetch(new URL('/404.html', request.url));
  return new Response(nf.body, {status: 404, headers: nf.headers});
}
