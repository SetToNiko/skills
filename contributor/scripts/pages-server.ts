// Serves status page and QA page of one project, and keeps QA answers in files.
// Usage (kit:SKILL.md, section 1, "Status page" and "QA page"):
//   deno run --allow-net=127.0.0.1 --allow-read=<notes> --allow-write=<notes>/qa \
//     <kit>/scripts/pages-server.ts <notes> [port]
// Routes:
//   GET  /status, /qa                       pages <notes>/status.html, <notes>/qa.html
//   GET  /api/qa                            stories, items, results, reviews
//   PUT  /api/qa/<key>/results/<item id>    body {result, feedback}
//   POST /api/qa/<key>/review               body {approved, fail, blocked, notReviewed}
// "QA complete" writes <notes>/qa/<key>/review.json and adds one line to
// <notes>/qa/events.log; a background wait on that log tells Claude Code.

const notes = Deno.args[0];
const port = Number(Deno.args[1] ?? 4646);
if (!notes) {
  console.error("usage: pages-server.ts <notes dir> [port]");
  Deno.exit(2);
}
const qa = `${notes}/qa`;
const KEY = /^[A-Za-z0-9-]+$/;
const RESULTS = new Set(["approved", "fail", "blocked", "none"]);

async function readJson<T>(path: string, fallback: T): Promise<T> {
  try {
    return JSON.parse(await Deno.readTextFile(path)) as T;
  } catch {
    return fallback;
  }
}

// One write at a time per file; temp file then rename, so a reader never sees half a file.
const queues = new Map<string, Promise<void>>();
function writeJson(path: string, data: unknown): Promise<void> {
  const run = async () => {
    const tmp = `${path}.tmp`;
    await Deno.writeTextFile(tmp, JSON.stringify(data, null, 2) + "\n");
    await Deno.rename(tmp, path);
  };
  const next = (queues.get(path) ?? Promise.resolve()).then(run, run);
  queues.set(path, next);
  return next;
}

type Story = { key: string; summary?: string; order?: number };
type Item = { id: string; story: string };

async function allData() {
  const stories = await readJson<Story[]>(`${qa}/stories.json`, []);
  const items: Item[] = [];
  const results: Record<string, unknown> = {};
  const reviews: Record<string, unknown> = {};
  for (const s of stories) {
    if (!KEY.test(s.key)) continue;
    items.push(...await readJson<Item[]>(`${qa}/${s.key}/items.json`, []));
    Object.assign(results, await readJson(`${qa}/${s.key}/results.json`, {}));
    const review = await readJson(`${qa}/${s.key}/review.json`, null);
    if (review) reviews[s.key] = review;
  }
  return { stories, items, results, reviews };
}

async function page(name: string): Promise<Response> {
  let html = await Deno.readTextFile(`${notes}/${name}.html`);
  if (!/^\s*(<!--[\s\S]*?-->\s*)*<!doctype/i.test(html)) {
    html = `<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"></head><body>${html}</body></html>`;
  }
  return new Response(html, { headers: { "content-type": "text/html; charset=utf-8", "cache-control": "no-store" } });
}

const json = (data: unknown, status = 200) =>
  new Response(JSON.stringify(data), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });

Deno.serve({ hostname: "127.0.0.1", port }, async (req) => {
  const url = new URL(req.url);
  const parts = url.pathname.split("/").filter(Boolean);
  try {
    if (req.method === "GET" && (url.pathname === "/" || url.pathname === "/status")) return await page("status");
    if (req.method === "GET" && url.pathname === "/qa") return await page("qa");
    if (req.method === "GET" && url.pathname === "/api/qa") return json(await allData());

    if (parts[0] === "api" && parts[1] === "qa" && KEY.test(parts[2] ?? "")) {
      const key = parts[2];
      const stories = await readJson<Story[]>(`${qa}/stories.json`, []);
      if (!stories.some((s) => s.key === key)) return json({ error: "unknown story" }, 404);

      if (req.method === "PUT" && parts[3] === "results" && KEY.test(parts[4] ?? "") && parts[4].startsWith(key + "-")) {
        const body = await req.json();
        if (!RESULTS.has(body.result) || typeof body.feedback !== "string") return json({ error: "bad result" }, 400);
        const path = `${qa}/${key}/results.json`;
        const results = await readJson<Record<string, unknown>>(path, {});
        results[parts[4]] = { result: body.result, feedback: body.feedback.slice(0, 4000) };
        await writeJson(path, results);
        return json({ ok: true });
      }

      if (req.method === "POST" && parts[3] === "review") {
        const body = await req.json();
        const counts = Object.fromEntries(
          ["approved", "fail", "blocked", "notReviewed"].map((k) => [k, Number(body[k]) || 0]),
        );
        const requestedAt = new Date().toISOString();
        await writeJson(`${qa}/${key}/review.json`, { story: key, requestedAt, ...counts, handled: false });
        const line = `${requestedAt} QA complete ${key} approved=${counts.approved} fail=${counts.fail} blocked=${counts.blocked} notReviewed=${counts.notReviewed}\n`;
        await Deno.writeTextFile(`${qa}/events.log`, line, { append: true });
        return json({ ok: true });
      }
    }
    return json({ error: "not found" }, 404);
  } catch (e) {
    return json({ error: String(e) }, 500);
  }
});
