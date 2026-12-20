// The web helper for bug reports: takes a report from the game and puts it on GitHub as an issue.
// It runs on Cloudflare. The GitHub key is a secret there (GITHUB_TOKEN) and is never in the game or in this repo.
// Nothing about the sender is kept or passed on.

const MOST_BYTES = 64 * 1024;

const answer = (status, body) => new Response(JSON.stringify(body), {
  status,
  headers: { "content-type": "application/json", "cache-control": "no-store" },
});

// Plain text only: no control characters, and it can't close the block it is shown in.
export function plain(value, most) {
  return String(value ?? "")
    .replace(/\r/g, "")
    .replace(/[\u0000-\u0008\u000b-\u001f\u007f\u200b-\u200f\u202a-\u202e\u2060-\u2069]/g, "")
    .replace(/`{3,}/g, "'''")
    .slice(0, most);
}

// The game takes these out already. Once more, in case somebody has an older version.
export function hide(text) {
  return text
    .replace(/\b(https?|wss?):\/\/(?!godotengine\.org)[^\s"']+/gi, "<link>")
    .replace(/[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}/g, "<mail>")
    .replace(/[a-z]:[\\/]+users[\\/]+[^\\/\n"':]+/gi, "<home>")
    .replace(/\b\d{1,3}(\.\d{1,3}){3}\b/g, "<address>")
    .replace(/\b(?=[A-Za-z_-]*\d)[A-Za-z0-9_-]{24,}\b/g, "<code>");
}

const block = (text) => "```text\n" + (text || "(nothing)") + "\n```";

function table(values) {
  if (!values || typeof values !== "object" || Array.isArray(values)) return "";
  return Object.entries(values).slice(0, 80)
    .map(([key, value]) => `${plain(key, 40)}: ${plain(typeof value === "object" ? "" : value, 160)}`.replace(/\n/g, " "))
    .join("\n");
}

export function issue(report) {
  const crash = report.kind === "crash";
  const text = hide(plain(report.text, 2000)).trim();
  const first = text.split("\n")[0].slice(0, 70).replace(/[@#]/g, "");
  return {
    title: `${crash ? "Crash" : "Bug"}: ${first || "no description"}`,
    labels: ["bug", "from the game", ...(crash ? ["crash"] : [])],
    body: [
      "Sent from the game. The text below was written by a player.",
      "", block(text),
      "", `**Game:** \`${plain(report.version, 60).replace(/[`\n]/g, "")}\``,
      "", "<details><summary>PC</summary>", "", block(hide(table(report.pc))), "", "</details>",
      "", "<details><summary>Settings</summary>", "", block(hide(table(report.settings))), "", "</details>",
      "", "<details><summary>Log</summary>", "", block(hide(plain(report.log, 24000))), "", "</details>",
    ].join("\n"),
  };
}

export default {
  async fetch(request, env) {
    if (request.method !== "POST") return answer(405, { error: "post only" });
    if (!(request.headers.get("content-type") || "").startsWith("application/json")) return answer(415, { error: "json only" });
    if (Number(request.headers.get("content-length") || 0) > MOST_BYTES) return answer(413, { error: "too big" });

    const from = request.headers.get("cf-connecting-ip") || "unknown";
    for (const [limit, key] of [[env.EACH, from], [env.ALL, "all"]]) {
      if (limit && !(await limit.limit({ key })).success) return answer(429, { error: "too many" });
    }

    const raw = await request.text();
    if (raw.length > MOST_BYTES) return answer(413, { error: "too big" });
    let report;
    try {
      report = JSON.parse(raw);
    } catch {
      return answer(400, { error: "not json" });
    }
    if (!report || typeof report !== "object" || !["bug", "crash"].includes(report.kind)) return answer(400, { error: "not a report" });
    if (report.kind === "bug" && plain(report.text, 2000).trim().length < 4) return answer(400, { error: "no text" });

    const made = await fetch(`${env.API || "https://api.github.com"}/repos/${env.REPO}/issues`, {
      method: "POST",
      headers: {
        authorization: `Bearer ${env.GITHUB_TOKEN}`,
        accept: "application/vnd.github+json",
        "x-github-api-version": "2022-11-28",
        "user-agent": "grimtown-bug-helper",
        "content-type": "application/json",
      },
      body: JSON.stringify(issue(report)),
    });
    if (made.status !== 201) {
      console.log("github said", made.status);
      return answer(502, { error: "github" });
    }
    return answer(201, { number: (await made.json()).number });
  },
};
