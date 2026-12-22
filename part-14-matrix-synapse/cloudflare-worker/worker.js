// Part 14 — Matrix (Cloudflare Worker serving /.well-known/matrix/*)
// Blog post: https://cslev.vip/blog/raspberry-pi-self-hosting-part-14/
// Not on the Pi: paste into a Cloudflare Worker (dash.cloudflare.com > Workers & Pages)
// and add the route <your-matrix-domain>/.well-known/matrix/*
export default {
  async fetch(request, env, ctx) {
    const url = new URL(request.url);
    // Serve the .well-known/matrix/server file
    if (url.pathname === "/.well-known/matrix/server") {
      return new Response(
        JSON.stringify({ "m.server": "<your-matrix-federation-domain>:443" }),
        {
          headers: {
            "content-type": "application/json",
            "Access-Control-Allow-Origin": "*"
          }
        }
      );
    }
    // Optionally, handle /.well-known/matrix/client as well:
    if (url.pathname === "/.well-known/matrix/client") {
      return new Response(
        JSON.stringify({
          "m.homeserver": { "base_url": "https://<your-matrix-domain>" }
        }),
        {
          headers: {
            "content-type": "application/json",
            "Access-Control-Allow-Origin": "*"
          }
        }
      );
    }
    return new Response("Not found", { status: 404 });
  },
};
