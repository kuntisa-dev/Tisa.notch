import {createHash, createPrivateKey, createPublicKey, randomBytes, sign} from "node:crypto";
import {DatabaseSync} from "node:sqlite";
import {readFileSync, mkdirSync} from "node:fs";
import {join} from "node:path";
import {createService} from "../../ActivationService/worker/index.js";

const liveURL = "https://super-notch-activation.meng-sae-6937.chatgpt.site/v2/";
const hash = text => createHash("sha256").update(text).digest("hex");
const domainFor = live => "com.kuntisa.tisadynamicisland/" + (live ? "online" : "preview") + "/v2/";

export function ownerKey(folder) {
  const seed = readFileSync(join(folder, "issuer.key"));
  if (seed.length !== 32) throw Error("Owner key is missing or damaged.");
  // CryptoKit stores the Ed25519 seed. Use the standard Ed25519 PKCS#8 envelope for Node.
  const key = createPrivateKey({key:Buffer.concat([Buffer.from("302e020100300506032b657004220420","hex"),seed]),
                                type:"pkcs8", format:"der"});
  seed.fill(0);
  const pub = createPublicKey(key).export({type:"spki",format:"der"}).subarray(-32).toString("base64");
  if (pub !== "NI2iAMEOWrkfl+0VHr8NpPUdJISLSL3m8E4Z+1VnXNo=") throw Error("Wrong issuer key.");
  return key;
}

// Adapt the Worker’s D1 calls for a single local SQLite database.
function localService(db, owner) {
  if (!db.prepare("SELECT name FROM sqlite_master WHERE name='vouchers'").get()) {
    const sql = readFileSync(new URL("../../ActivationService/drizzle/0000_activation.sql", import.meta.url), "utf8");
    db.exec("BEGIN IMMEDIATE;" + sql + "COMMIT;");
  }
  if (!db.prepare("PRAGMA table_info(vouchers)").all().some(c => c.name === "deleted_at")) {
    db.exec(readFileSync(new URL("../../ActivationService/drizzle/0001_deleted_codes.sql", import.meta.url), "utf8"));
  }
  if (!db.prepare("PRAGMA table_info(vouchers)").all().some(c => c.name === "revision")) {
    const sql = readFileSync(new URL("../../ActivationService/drizzle/0002_access.sql", import.meta.url),"utf8");
    db.exec("BEGIN IMMEDIATE;" + sql + "COMMIT;");
  }
  if (!db.prepare("PRAGMA table_info(vouchers)").all().some(c => c.name === "last_seen")) {
    const sql = readFileSync(new URL("../../ActivationService/drizzle/0003_device_status.sql", import.meta.url),"utf8");
    db.exec("BEGIN IMMEDIATE;" + sql + "COMMIT;");
  }
  if (!db.prepare("PRAGMA table_info(vouchers)").all().some(c => c.name === "term_end")) {
    const sql = readFileSync(new URL("../../ActivationService/drizzle/0004_license_terms.sql", import.meta.url),"utf8");
    db.exec("BEGIN IMMEDIATE;" + sql + "COMMIT;");
  }
  const DB = {prepare(sql) {
    const stmt = db.prepare(sql);
    const bound = (...args) => ({
      first: () => stmt.get(...args), run: () => stmt.run(...args), all: () => ({results:stmt.all(...args)})
    });
    return {...bound(),bind:bound};
  }};
  const worker = createService(domainFor(false), owner);
  return request => worker.fetch(request, {DB});
}

export function licenses({folder, key, live = false}) {
  mkdirSync(folder, {recursive:true, mode:0o700});
  const db = new DatabaseSync(join(folder,live ? "customers.sqlite" : "preview.sqlite"));
  // Local owner-only records. The service receives neither full codes nor private notes.
  db.exec(`CREATE TABLE IF NOT EXISTS orders(
    digest TEXT PRIMARY KEY, code TEXT, suffix TEXT NOT NULL, note TEXT NOT NULL)`);
  if (!db.prepare("PRAGMA table_info(orders)").all().some(c => c.name === "customer")) {
    db.exec("ALTER TABLE orders ADD COLUMN customer TEXT NOT NULL DEFAULT ''");
  }
  const pub = createPublicKey(key).export({type:"spki",format:"der"}).subarray(-32).toString("base64");
  const service = live ? request => fetch(request) : localService(db, pub);
  const domain = domainFor(live);
  const authorize = msg => sign(null, Buffer.from(domain + msg), key).toString("base64");

  async function call(path, data) {
    const request = new Request((live ? liveURL : "http://127.0.0.1:48371/v2/") + path, {
      ...(data && {method:"POST", headers:{"Content-Type":"application/json"}, body:JSON.stringify(data)}),
      redirect:"error", signal:AbortSignal.timeout(12000)
    });
    const response = await service(request);
    if (["delete","manage"].includes(path) && response.status === 409) return {conflict:true};
    if (!response.ok || !response.headers.get("content-type")?.includes("application/json"))
      throw Error("Service unavailable.");
    return response.json();
  }

  async function list() {
    let cursor = "";
    const items = [];
    const lookup = db.prepare("SELECT customer, note, suffix, code IS NOT NULL AS available FROM orders WHERE digest=?");
    const forget = db.prepare("UPDATE orders SET code=NULL WHERE digest=? AND code IS NOT NULL");
    do {
      const timestamp = Date.now();
      const authorization = authorize("inventory/" + timestamp + "/" + cursor);
      const page = await call("inventory", {timestamp,cursor,authorization});
      for (const {digest, issued_at, redeemed_at, plan, access, revision,
                  device_family,os_version,app_version,last_seen,last_use,term_end} of page.items) {
        const device = last_seen ? {family:device_family,os:os_version,app:app_version,
          seen:last_seen,used:last_use,asOf:page.asOf} : null;
        if (redeemed_at) forget.run(digest);
        const local = lookup.get(digest);
        const termEnd = term_end ?? (plan === "trial" && redeemed_at ? redeemed_at + 604800 : null);
        const state = access !== "revoked" && termEnd && termEnd <= page.asOf ? "expired" : access;
        items.push({digest,device,plan,state,revision,termEnd,issued:issued_at,redeemed:redeemed_at, customer:local?.customer || "", note:local?.note || "",
                    suffix:local?.suffix || "", available:!!local?.available});
      }
      if (page.next !== null && (!/^[0-9a-f]{64}$/.test(page.next) || page.next <= cursor))
        throw Error("Bad inventory cursor.");
      cursor = page.next;
    } while (cursor);
    return items.sort((a,b) => b.issued-a.issued);
  }

  async function generate(note, customer = "", plan = "lifetime") {
    if (!["week","month","lifetime"].includes(plan)) throw Error("Unknown plan.");
    const {publicKey} = await call("key");
    if (typeof publicKey !== "string" || !/^[A-Za-z0-9+/]{43}=$/.test(publicKey))
      throw Error("Service unavailable.");
    const random = randomBytes(16).toString("hex").toUpperCase();
    const code = "SN2-" + random.match(/.{4}/g).join("-");
    const digest = hash(hash("SN2"+random));
    const authorization = authorize((plan === "lifetime" ? "issue" : plan) + "/" + digest + "/" + publicKey);
    // A lost HTTP response must not lose an accepted code. Only registered entries appear in list().
    db.prepare("INSERT INTO orders(digest,code,suffix,note,customer) VALUES (?,?,?,?,?)")
      .run(digest,code,random.slice(-4),note,customer);
    const result = await call("issue", {digest, authorization, plan});
    if (result.digest !== digest) throw Error("Registration failed.");
    return {code,digest};
  }

  return {
    list, generate, live,
    async manage(digest,action,revision) {
      const timestamp = Date.now();
      const authorization = authorize("manage/" + [timestamp,digest,revision,action].join("/"));
      const result = await call("manage",{digest,action,revision,timestamp,authorization});
      if (result.conflict) return false;
      if (result.digest !== digest || result.revision !== revision+1) throw Error("Change not confirmed.");
      return true;
    },
    async deleteUnused(digest) {
      const timestamp = Date.now();
      const authorization = authorize("delete/" + timestamp + "/" + digest);
      const result = await call("delete", {digest,timestamp,authorization});
      if (result.conflict) return false;
      if (result.deleted !== digest) throw Error("Deletion could not be confirmed.");
      db.prepare("DELETE FROM orders WHERE digest=?").run(digest);
      return true;
    },
    async edit(digest, customer, note) {
      // Older command-issued licenses can be assigned without storing their original code.
      if (!(await list()).some(item => item.digest === digest)) return false;
      db.prepare(`INSERT INTO orders(digest,code,suffix,note,customer) VALUES (?,NULL,'',?,?)
        ON CONFLICT(digest) DO UPDATE SET customer=excluded.customer,note=excluded.note`)
        .run(digest,note,customer);
      return true;
    },
    reveal: digest => db.prepare("SELECT code FROM orders WHERE digest=?").get(digest)?.code,
    // Only the Mac app's redemption route is reachable without the dashboard session.
    redeem: live ? null : service,
    close: () => db.close()
  };
}
