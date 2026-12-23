import {createServer} from "node:http";
import {randomBytes} from "node:crypto";
import {readFileSync} from "node:fs";
import {join} from "node:path";
import {homedir} from "node:os";
import {execFile} from "node:child_process";
import {pathToFileURL} from "node:url";
import {ownerKey,licenses} from "./licenses.mjs";

const files = new Map([
  ["/", ["index.html","text/html"]], ["/dashboard.css",["dashboard.css","text/css"]],
  ["/dashboard.js",["dashboard.js","text/javascript"]],
  ["/icon.png",["../../TisaDynamicIsland/Assets.xcassets/AppIcon.appiconset/icon_128.png","image/png"]]
]);

export async function start(store, port = 48371) {
  const session = randomBytes(32).toString("hex");
  const host = () => "127.0.0.1:" + server.address().port;
  const server = createServer(async (req,res) => {
    res.setHeader("Cache-Control","no-store");
    res.setHeader("Referrer-Policy","no-referrer");
    res.setHeader("X-Content-Type-Options","nosniff");
    res.setHeader("Cross-Origin-Resource-Policy","same-origin");
    res.setHeader("Content-Security-Policy",
      "default-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'; object-src 'none'");
    const send = (status, payload = {}) => {
      res.writeHead(status, {"Content-Type":"application/json"});
      res.end(JSON.stringify(payload));
    };
    try {
      if (req.headers.host !== host()) return send(403);
      const origin = "http://" + host();
      if (req.headers.origin && req.headers.origin !== origin) return send(403);
      if (req.method === "GET" && files.has(req.url)) {
        const [file,type] = files.get(req.url);
        const data = readFileSync(new URL(file,import.meta.url));
        res.writeHead(200,{"Content-Type": type});
        return res.end(data);
      }
      if (req.method !== "POST" || req.headers["content-type"] !== "application/json") return send(404);
      const mac = ["/v2/redeem","/v2/check","/v2/presence"].includes(req.url) && store.redeem;
      if (!mac && (req.headers.origin !== origin || req.headers.authorization !== "Bearer " + session))
        return send(403);
      let body = "";
      req.setEncoding("utf8");
      for await (const part of req) {
        body += part;
        if (body.length > 1024) return send(413);
      }
      if (mac) {
        const result = await store.redeem(new Request(origin + req.url, {
          method:"POST",headers:{"Content-Type":"application/json"},body
        }));
        return send(result.status, await result.json());
      }
      let input;
      try { input = JSON.parse(body); } catch { return send(400); }
      if (req.url === "/api/list") return send(200, {live:store.live,items:await store.list()});
      if (req.url === "/api/create" || req.url === "/api/edit") {
        const {customer = "", note, digest, plan = "lifetime"} = input || {};
        if (typeof note !== "string" || note.length > 80 || typeof customer !== "string" || customer.length > 64)
          return send(400);
        if (!["week","month","lifetime"].includes(plan)) return send(400);
        if (req.url === "/api/create") return send(201, await store.generate(note.trim(),customer.trim(),plan));
        if (typeof digest !== "string" || !/^[0-9a-f]{64}$/.test(digest)) return send(400);
        return send(await store.edit(digest,customer.trim(),note.trim()) ? 200 : 404);
      }
      if (!["/api/reveal","/api/delete","/api/manage"].includes(req.url)) return send(404);
      if (typeof input?.digest !== "string" || !/^[0-9a-f]{64}$/.test(input.digest)) return send(400);
      if (req.url === "/api/manage") {
        const {digest,action,revision} = input;
        if (!["suspend","resume","revoke"].includes(action) || !Number.isSafeInteger(revision) || revision<0)
          return send(400);
        return send(await store.manage(digest,action,revision) ? 200 : 409);
      }
      if (req.url === "/api/delete") {
        return send(await store.deleteUnused(input.digest) ? 200 : 409);
      }
      if (req.url === "/api/reveal") {
        const code = store.reveal(input.digest);
        return code ? send(200,{code}) : send(404);
      }
      return send(404);
    } catch { return send(503); }
  });
  await new Promise((resolve,reject) => server.once("error",reject).listen(port,"127.0.0.1",resolve));
  return {server, url:"http://"+host()+"/#"+session};
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  process.umask(0o077);
  try {
    const folder = join(homedir(),"Library","Application Support","Super Notch Licensing");
    const store = licenses({folder,key:ownerKey(folder),live:process.argv.includes("--live")});
    const {server,url} = await start(store);
    console.log("Super Notch · "+(store.live ? "Customer codes" : "Local preview")+"\nKeep this window open. Press Control-C to stop.");
    execFile("/usr/bin/open",[url],error => {
      if (error) console.error("Could not open your browser. Restart the dashboard from Finder.");
    });
    process.once("SIGINT",() => server.close(() => { store.close(); process.exit(0); }));
  } catch (err) {
    console.error(err.code === "EADDRINUSE" ? "Dashboard already open. Stop it with Control-C before restarting."
      : "Unable to start. Check Node, the owner key and the Super Notch Licensing folder.");
    process.exitCode = 1;
  }
}
