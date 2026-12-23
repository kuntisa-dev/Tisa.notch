// Exercise the real Worker with an ephemeral owner and database. No HTTP listener or production key.
import {DatabaseSync} from "node:sqlite";
import {readFileSync} from "node:fs";
import {createInterface} from "node:readline";

const owner = process.argv[2];
const db = new DatabaseSync(":memory:");
db.exec(readFileSync("ActivationService/drizzle/0000_activation.sql","utf8"));
db.exec(readFileSync("ActivationService/drizzle/0001_deleted_codes.sql","utf8"));
db.exec(readFileSync("ActivationService/drizzle/0002_access.sql","utf8"));
db.exec(readFileSync("ActivationService/drizzle/0003_device_status.sql","utf8"));
db.exec(readFileSync("ActivationService/drizzle/0004_license_terms.sql","utf8"));
const DB = {prepare(sql) {
  const stmt = db.prepare(sql);
  const bound = (...args) => ({ first: async () => stmt.get(...args), run: async () => stmt.run(...args) });
  return {...bound(),bind:bound};
}};
const source = readFileSync("ActivationService/worker/index.js","utf8")
    .replace(/const OWNER = "[^"]+"/, 'const OWNER = "' + owner + '"');
const worker = (await import("data:text/javascript;base64," + Buffer.from(source).toString("base64"))).default;
for await (const line of createInterface({input:process.stdin})) {
  const {path,...body} = JSON.parse(line);
  const request = new Request("https://test.invalid/v2/"+path, path==="key" ? {} : {
    method:"POST",body:JSON.stringify(body),headers:{"Content-Type":"application/json"}
  });
  const response = await worker.fetch(request,{DB});
  console.log(JSON.stringify({status:response.status,body:await response.json()}));
}
