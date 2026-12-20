// node tools/bug_helper/test.mjs          checks the helper against a GitHub that is not real
// node tools/bug_helper/test.mjs serve    the same, and stays up on http://127.0.0.1:8791 for tools/bugs_test.gd
import http from "node:http";
import worker from "./worker.js";

const seen = [];
let github = 201;
const fake = http.createServer((req, res) => {
  let all = "";
  req.on("data", (d) => (all += d)).on("end", () => {
    seen.push({ url: req.url, key: req.headers.authorization, body: JSON.parse(all) });
    res.writeHead(github, { "content-type": "application/json" }).end(JSON.stringify({ number: seen.length }));
  });
}).listen(8792, "127.0.0.1");

const limiter = (most) => {
  const counts = {};
  return { limit: async ({ key }) => ({ success: (counts[key] = (counts[key] || 0) + 1) <= most }) };
};
const env = (each = 100) => ({ REPO: "me/game", GITHUB_TOKEN: "secret-key", API: "http://127.0.0.1:8792", EACH: limiter(each), ALL: limiter(200) });
const call = (body, e = env(), more = {}) => worker.fetch(new Request("http://x/", {
  method: "POST", headers: { "content-type": "application/json", "cf-connecting-ip": "1.2.3.4" }, body: typeof body === "string" ? body : JSON.stringify(body), ...more }), e);

let bad = 0;
const check = (what, ok) => { console.log(ok ? "ok  " : "BAD ", what); if (!ok) bad++; };

if (process.argv[2] === "serve") {
  const e = env();
  http.createServer((req, res) => {
    let all = "";
    req.on("data", (d) => (all += d)).on("end", async () => {
      if (req.url === "/seen") return res.end(JSON.stringify(seen));
      const got = await worker.fetch(new Request("http://x/", { method: req.method, headers: { "content-type": req.headers["content-type"] || "" }, body: req.method === "POST" ? all : undefined }), e);
      res.writeHead(got.status).end(await got.text());
    });
  }).listen(8791, "127.0.0.1", () => console.log("up"));
} else {
  const full = { kind: "bug", version: "1.1", pc: { Memory: "32 GB" }, settings: { blood: true }, log: "C:\\Users\\someone\\game 10.0.0.7" };
  let r = await call({ ...full, text: "@everyone fell through #1 ```\n![x](http://evil.example/a.png)" });
  const sent = seen.at(-1);
  check("a bug makes an issue", r.status === 201 && (await r.json()).number === 1 && sent.url === "/repos/me/game/issues");
  check("the key goes to GitHub only", sent.key === "Bearer secret-key" && !JSON.stringify(sent.body).includes("secret-key"));
  check("title can't call people or other issues", !/[@#]/.test(sent.body.title));
  check("the text can't leave its block", (sent.body.body.match(/```/g) || []).length === 8);
  check("links, folders and addresses are out", !/evil|someone|10\.0\.0\.7/.test(sent.body.body));
  check("a crash needs no text", (await call({ ...full, kind: "crash", text: "" })).status === 201 && seen.at(-1).body.labels.includes("crash"));
  check("a bug does", (await call({ ...full, text: " " })).status === 400);
  check("not json", (await call("hello")).status === 400);
  check("another kind", (await call({ ...full, kind: "x", text: "long enough" })).status === 400);
  check("too big", (await call({ ...full, text: "long enough", log: "x".repeat(70000) })).status === 413);
  check("get", (await worker.fetch(new Request("http://x/"), env())).status === 405);
  const tight = env(3);
  const all = [];
  for (let i = 0; i < 5; i++) all.push((await call({ ...full, text: "long enough" }, tight)).status);
  check("three a minute: " + all, all.join() === "201,201,201,429,429");
  github = 401;
  r = await call({ ...full, text: "long enough" });
  check("GitHub says no", r.status === 502 && !(await r.text()).includes("secret"));
  fake.close();
  console.log(bad ? bad + " BAD" : "all good");
  process.exitCode = bad ? 1 : 0;
}
