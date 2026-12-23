export default {
  async fetch(request, env) {
    if (request.method !== "POST") {
      return new Response("Method Not Allowed", { status: 405 });
    }

    // 1. Verify lightweight app key
    const appKey = request.headers.get("X-Athir-Key");
    if (!appKey || appKey !== env.APP_SHARED_KEY) {
      return new Response("Unauthorized", { status: 401 });
    }

    // 2. Parse & size-limit payload (max 12 KB)
    const raw = await request.text();
    if (raw.length > 12000) {
      return new Response("Payload Too Large", { status: 413 });
    }

    let data;
    try {
      data = JSON.parse(raw);
    } catch {
      return new Response("Invalid JSON", { status: 400 });
    }

    const title = String(data.title || "Athir Report").slice(0, 140);
    const body = String(data.body || "").slice(0, 10000);
    const kind = data.kind === "crash" ? "crash" : "beta-router";

    // 3. Secondary server-side redaction safety net
    const cleanBody = body
      .replace(/(PassWord|PreSharedKey|X_HW_Token|Cookie)\s*[:=]\s*\S+/gi, "$1=[REDACTED]");

    // 4. Create GitHub Issue
    const ghRes = await fetch(
      `https://api.github.com/repos/${env.GITHUB_REPO}/issues`,
      {
        method: "POST",
        headers: {
          Authorization: `Bearer ${env.GITHUB_TOKEN}`,
          Accept: "application/vnd.github+json",
          "User-Agent": "Athir-Reports-Worker/1.0",
          "Content-Type": "application/json",
        },
        body: JSON.stringify({
          title,
          body: cleanBody,
          labels: [kind, "from-app"],
        }),
      }
    );

    if (!ghRes.ok) {
      return new Response("Upstream GitHub Error", { status: 502 });
    }

    const issue = await ghRes.json();
    return Response.json({
      ok: true,
      issueNumber: issue.number,
      url: issue.html_url,
    });
  },
};
