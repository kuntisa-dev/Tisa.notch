"use strict";
const $ = id => document.getElementById(id);
const dialog = document.querySelector("dialog");
const filters = [...document.querySelectorAll(".filter button")];
let all = [], filter = 0, page = 0, live = false, pending = false, requestID = 0;
const size = 10;
const session = location.hash.slice(1) || sessionStorage.getItem("session");
if (location.hash) {
  history.replaceState(null,"","/");
  sessionStorage.setItem("session",session);
}

async function api(action, data = {}) {
  const response = await fetch("/api/" + action, {
    method:"POST", headers:{"Content-Type":"application/json","Authorization":"Bearer " + session},
    body:JSON.stringify(data),signal:AbortSignal.timeout(30000)
  });
  if (response.status === 403) throw Error("Session closed. Reopen Super Notch Dashboard.command on your Mac.");
  if (response.status === 409 && action === "manage") throw Error("The license changed. Refresh and check its status.");
  if (response.status === 409) throw Error("This code was already redeemed. It can’t be deleted.");
  if (response.status === 404) throw Error("Code unavailable. Refresh the list to check its status.");
  if (!response.ok) throw Error("Couldn’t confirm with the activation service. Refresh before trying again.");
  return response.json();
}
const format = new Intl.DateTimeFormat(undefined,{month:"short",day:"numeric",year:"numeric",hour:"numeric",minute:"2-digit"});
const planLabels = {week:"1 week",month:"1 month",lifetime:"Lifetime",trial:"7-day trial"};
const planLabel = plan => planLabels[plan] || "Unknown";
const masked = item => item.suffix ? "SN2-••••-"+item.suffix : "#"+item.digest.slice(0,8);
const userKey = item => item.customer ? "name:"+item.customer.normalize().toLowerCase() : "code:"+item.digest;
const matches = (x,q) => [x.customer,x.note,x.plan,planLabel(x.plan),x.state,x.suffix || x.digest.slice(0,8)].some(s => s.toLowerCase().includes(q)) ||
  (q.startsWith("sn2-") && x.suffix && q.endsWith(x.suffix.toLowerCase()));
let usersView = false, selected = null, editing = null;
function groups() {
  const map = new Map();
  for (const item of all) {
    if (!item.customer && !item.redeemed) continue;
    const key = userKey(item);
    if (!map.has(key)) map.set(key,{key,name:item.customer || masked(item),codes:[],used:0,last:0});
    const group = map.get(key);
    group.codes.push(item);
    if (item.redeemed) {
      group.used++;
      group.last = Math.max(group.last,item.redeemed);
    }
  }
  return [...map.values()];
}
function button(label,action,style="") {
  const el = document.createElement("button");
  el.textContent = label;
  el.className = style;
  el.onclick = action;
  return el;
}
function userState(user) {
  const active = user.codes.filter(x=>x.state === "active");
  if (active.some(x=>x.redeemed)) return "active";
  if (user.codes.some(x=>x.state === "suspended")) return "suspended";
  if (active.length) return "pending";
  return user.codes.some(x=>x.state === "expired") ? "expired" : "revoked";
}
function statusCell(row,active,state) {
  const pill = document.createElement("span");
  pill.textContent = usersView ? (active ? "Activated" : "Pending") : (active ? "Redeemed" : "Unused");
  pill.className = "pill " + (active ? "green" : "orange");
  if (["suspended","revoked","expired"].includes(state)) {
    pill.textContent = state[0].toUpperCase()+state.slice(1);
    pill.className = "pill " + state;
  }
  row.insertCell().append(pill);
}
function userRow(row,user) {
  const identity = row.insertCell();
  identity.className = "person";
  const avatar = document.createElement("span");
  avatar.className = "avatar";
  avatar.setAttribute("aria-hidden","true");
  avatar.textContent = user.key.startsWith("code:") ? "?" : [...user.name.replace(/^@/,"")][0]?.toUpperCase() || "@";
  const name = document.createElement("b");
  name.textContent = user.name;
  name.title = user.name;
  identity.append(avatar,name);
  row.insertCell().textContent = user.codes.length;
  statusCell(row,userState(user)==="active",userState(user));
  row.insertCell().textContent = user.used;
  const registered = user.codes.filter(x=>x.redeemed);
  const devices = row.insertCell();
  if (registered.length) {
    const count = registered.filter(x=>presence(x).connection==="Online").length;
    const label = count ? count+" online" : registered.some(x=>presence(x).connection==="Offline") ? "Offline" : "Unknown";
    devices.append(button(label,()=>{
      showDevices();
      $("deviceSearch").value = user.codes[0].customer || user.codes[0].suffix || user.codes[0].digest.slice(0,8);
      renderDevices();
    }, "signal "+(count?"online":label.toLowerCase())));
  } else devices.textContent = "—";
  const actions = row.insertCell();
  actions.append(button("View codes",()=>switchView(false,user.key)));
  const resumable = user.codes.filter(x=>x.state==="suspended");
  const eligible = user.codes.filter(x=>x.state==="active");
  if (eligible.length) actions.append(button("Suspend",()=>manage("suspend",eligible,user.name)));
  if (resumable.length) actions.append(button("Resume",()=>manage("resume",resumable,user.name)));
}
function codeRow(row,item) {
  const reference = row.insertCell();
  reference.textContent = masked(item);
  const plan = document.createElement("small");
  plan.className = "plan";
  plan.textContent = planLabel(item.plan);
  reference.append(plan);
  const edit = button("",()=>openForm(item),"identity");
  edit.title = "Edit user and order note";
  const name = document.createElement("b");
  name.textContent = item.customer || "Add user";
  edit.append(name);
  if (item.note) {
    const note = document.createElement("small");
    note.textContent = item.note;
    note.title = item.note;
    edit.append(note);
  }
  row.insertCell().append(edit);
  statusCell(row,item.redeemed,item.state);
  for (const date of [item.issued,item.redeemed])
    row.insertCell().textContent = date ? format.format(new Date(date*1000)) : "—";
  const action = row.insertCell();
  if (item.termEnd) {
    const end = document.createElement("small");
    end.className = "plan";
    end.textContent = (item.state==="expired"?"Ended ":"Ends ")+format.format(new Date(item.termEnd*1000));
    row.cells[4].append(end);
  }
  if (item.state === "revoked" || item.state === "expired") return;
  if (item.redeemed || item.state === "suspended") {
    const paused = item.state === "suspended";
    action.append(button(paused ? "Resume" : "Suspend",()=>manage(paused?"resume":"suspend",[item])));
    if (item.redeemed) action.append(button("Revoke",()=>manage("revoke",[item]),"revoke"));
    else action.append(button("Delete",()=>confirmRemoval(item),"remove"));
    return;
  }
  if (item.available) {
    const view = button("View code",async () => {
      view.disabled = true;
      try { showCode((await api("reveal",{digest:item.digest})).code,item.plan); }
      catch (e) { error(e.message); }
      finally { view.disabled = false; }
    });
    action.append(view);
  }
  action.append(button("Delete",()=>confirmRemoval(item),"remove"));
}
// A redemption identifies an installation. A separate opt-in report establishes presence.
let deviceView = true, devicePage = 0, deviceFilter = "all", focusedDevice = null;
let fetchedAt = performance.now(), connected = false;
const deviceButtons = [...document.querySelectorAll(".deviceFilters button")];
function presence(item) {
  const d = item.device;
  if (!connected || !d) return {connection:"Unknown",activity:"—",filter:"unknown",age:null};
  const now = d.asOf + (performance.now()-fetchedAt)/1000;
  const age = Math.max(0,Math.floor(now-d.seen));
  if (age >= 150) return {connection:"Offline",activity:"—",filter:"offline",age};
  const busy = d.used && now-d.used < 120;
  return {connection:"Online",activity:busy?"In use":"Idle",filter:busy?"busy":"idle",age};
}
function relative(age) {
  if (age===null) return "—";
  if (age<60) return "Just now";
  if (age<3600) return Math.floor(age/60)+" min ago";
  if (age<86400) return Math.floor(age/3600)+" hr ago";
  return Math.floor(age/86400)+"d ago";
}
const when = time => time ? format.format(new Date(time*1000)) : "—";
const deviceName = item => item.device?.family || "Mac";
const licenseName = item => item.state==="active" ? planLabel(item.plan) :
  item.state.charAt(0).toUpperCase()+item.state.slice(1);
function node(tag,style,text) {
  const el = document.createElement(tag);
  if (style) el.className = style;
  if (text) el.textContent = text;
  return el;
}
function symbol(id,style="") {
  const svg = document.createElementNS("http://www.w3.org/2000/svg","svg");
  const use = document.createElementNS(svg.namespaceURI,"use");
  use.setAttribute("href","#"+id);
  svg.setAttribute("class",style);
  svg.setAttribute("aria-hidden","true");
  svg.append(use);
  return svg;
}
const artwork = item => deviceName(item).startsWith("MacBook") ? "mac-art" : "desktop-art";
function deviceRow(item) {
  const row = $("deviceRows").insertRow();
  const d = item.device, p = presence(item);
  const identity = button("",()=>openDevice(item),"deviceLink");
  const title = node("span");
  title.append(node("b","",deviceName(item)),node("small","",d ? "macOS "+d.os+" · v"+d.app : masked(item)));
  identity.append(symbol(artwork(item),"mac"),title);
  row.insertCell().append(identity);
  const customer = row.insertCell();
  customer.textContent = item.customer || "Unassigned";
  customer.title = item.customer || masked(item);
  if (!item.customer) customer.className = "muted";
  row.insertCell().append(node("span","signal "+p.connection.toLowerCase(),p.connection));
  const activity = node("span","activity "+p.filter,p.activity);
  if (p.filter==="busy") activity.prepend(symbol("i-activity"));
  row.insertCell().append(activity);
  const seen = row.insertCell();
  seen.textContent = relative(p.age);
  seen.title = when(d?.seen);
  row.insertCell().append(node("span","tag "+item.state,licenseName(item)));
  const more = button("",()=>openDevice(item),"detailsLink");
  more.append(symbol("i-arrow"));
  more.setAttribute("aria-label","View device "+masked(item));
  row.insertCell().append(more);
  row.onclick = e => { if (!e.target.closest("button")) openDevice(item); };
}
function openDevice(item) {
  focusedDevice = item.digest;
  populateSheet(item);
  $("deviceSheet").showModal();
}
function populateSheet(item) {
  const d = item.device, p = presence(item);
  document.querySelector(".sheetArt use").setAttribute("href","#"+artwork(item));
  $("deviceTitle").textContent = deviceName(item);
  $("deviceSubtitle").textContent = (item.customer || "Unassigned")+" · "+masked(item);
  const details = [
    ["Connection",p.connection],["App activity",p.activity],["Last seen",when(d?.seen)],
    ["Last interaction",when(d?.used)],["macOS",d?.os],["Super Notch",d?.app],
    ["Plan",planLabel(item.plan)],["Access",item.state==="active" ? "Active" : licenseName(item)],["Activated",when(item.redeemed)]
  ];
  if (item.termEnd) details.push(["Access ends",when(item.termEnd)]);
  $("deviceFacts").replaceChildren(...details.flatMap(([label,value])=>[node("dt","",label),node("dd","",value || "—")]));
}
$("deviceSheet").onclose = () => { focusedDevice = null; };
$("openLicense").onclick = () => {
  const item = all.find(x=>x.digest===focusedDevice);
  $("deviceSheet").close();
  if (item) switchView(false,userKey(item));
};
document.querySelectorAll(".closeSheet").forEach(b=>b.onclick=()=>b.closest("dialog").close());
$("about").onclick = () => $("explain").showModal();
function showDevices() {
  usersView = false;
  deviceView = true;
  selected = null;
  deviceFilter = "all";
  devicePage = 0;
  $("deviceSearch").value = "";
  render();
}
$("devicesTab").onclick = showDevices;
$("deviceSearch").oninput = () => { devicePage = 0; renderDevices(); };
$("dPrev").onclick = () => { devicePage--; renderDevices(); };
$("dNext").onclick = () => { devicePage++; renderDevices(); };
deviceButtons.forEach(b => b.onclick=()=>{
  deviceFilter = b.dataset.kind;
  devicePage = 0;
  renderDevices();
});
function renderDevices() {
  const devices = all.filter(x=>x.redeemed).sort((a,b)=>(b.device?.seen||0)-(a.device?.seen||0)||b.redeemed-a.redeemed);
  const count = kind => devices.filter(item=>presence(item).filter===kind).length;
  const metrics = [devices.length,count("idle")+count("busy"),count("busy"),count("offline")];
  ["totalDevices","onlineDevices","busyDevices","offlineDevices"].forEach((id,i)=>{
    $(id).textContent = connected ? metrics[i] : "—";
  });
  deviceButtons.forEach(b=>b.setAttribute("aria-pressed",String(b.dataset.kind===deviceFilter)));
  const q = $("deviceSearch").value.trim().toLowerCase();
  const filtered = devices.filter(x=>{
    const p = presence(x);
    if (deviceFilter!=="all" && deviceFilter!==p.filter && deviceFilter!==p.connection.toLowerCase()) return false;
    return !q || matches(x,q) || [deviceName(x),x.device?.os,x.device?.app].some(v=>v?.toLowerCase().includes(q));
  });
  devicePage = Math.max(0,Math.min(devicePage,Math.ceil(filtered.length/size)-1));
  const start = devicePage*size, end = Math.min(start+size,filtered.length);
  $("deviceRows").replaceChildren();
  filtered.slice(start,end).forEach(deviceRow);
  $("deviceCount").textContent = filtered.length ? (start+1)+"–"+end+" of "+filtered.length : "0 devices";
  $("dPrev").disabled = !devicePage;
  $("dNext").disabled = end>=filtered.length;
  $("noDevices").hidden = !!filtered.length;
  $("noDevices").querySelector("h3").textContent = devices.length ? "No matches" : "No activated Macs yet";
  $("noDevices").querySelector("p").textContent = devices.length ? "Try another filter or search." :
    "Redeem a code in Super Notch to see the installation here.";
  if (focusedDevice) {
    const current = all.find(x=>x.digest===focusedDevice);
    if (current) populateSheet(current);
    else $("deviceSheet").close();
  }
}

function switchView(users,key=null) {
  deviceView = false;
  usersView = users;
  selected = key;
  $("search").value = "";
  choose(0);
}
$("codesTab").onclick = () => switchView(false);
$("usersTab").onclick = $("back").onclick = () => switchView(true);
function render() {
  $("devicesTab").setAttribute("aria-pressed",String(deviceView));
  $("devices").hidden = !deviceView;
  $("licenses").hidden = deviceView;
  if (deviceView) {
    $("codesTab").setAttribute("aria-pressed","false");
    $("usersTab").setAttribute("aria-pressed","false");
    document.querySelector("h1").textContent = "Devices";
    document.title = "Devices · Super Notch";
    $("description").textContent = connected ? "See which installations are connected and in use." : "Waiting for the activation service.";
    renderDevices();
    return;
  }
  $("deviceRows").replaceChildren();
  document.title = (usersView ? "Users" : "Codes")+" · Super Notch";
  const directory = groups();
  const group = directory.find(u=>u.key===selected);
  if (selected && !group) { selected = null; usersView = true; }
  const rows = usersView ? directory : group?.codes || all;
  const active = row => usersView ? userState(row)==="active" : !!row.redeemed;
  const used = rows.filter(active).length;
  $("selection").hidden = !group;
  $("selectedUser").textContent = group?.name || "";
  $("codesTab").setAttribute("aria-pressed",String(!usersView));
  $("usersTab").setAttribute("aria-pressed",String(usersView));
  document.querySelector("h1").textContent = usersView ? "Users" : "License codes";
  if (!$("newCode").disabled) $("description").textContent = usersView ?
    "Users are grouped by the name or handle you enter." :
    live ? "One Pro code unlocks one Mac." : "Test codes work in the local Mac preview only.";
  const labels = usersView ? ["All users","Pending","Activated"] : ["All codes","Unused","Redeemed"];
  filters.forEach((b,i)=>b.textContent=labels[i]);
  $("totalLabel").textContent = usersView ? "Total users" : "Total issued";
  $("unusedLabel").textContent = labels[1];
  $("usedLabel").textContent = labels[2];
  $("issued").textContent = rows.length;
  $("unused").textContent = usersView ? rows.filter(u=>userState(u)==="pending").length : rows.length-used;
  $("used").textContent = used;
  const query = $("search").value.trim().toLowerCase();
  const items = rows.filter(row => (!filter || (filter===2 ? active(row) : usersView ? userState(row)==="pending" : !row.redeemed)) &&
    (!query || (usersView ? row.codes.some(x=>matches(x,query)) : matches(row,query))));
  const headers = usersView ? ["User","Codes issued","Status","Redeemed","Devices",""] :
    ["Code","User / Order note","Status","Issued","Redeemed",""];
  document.querySelector("#licenses table").classList.toggle("users",usersView);
  document.querySelectorAll("#licenses th").forEach((th,i)=>th.textContent=headers[i]);
  page = Math.min(page,Math.max(0,Math.ceil(items.length/size)-1));
  const body = document.querySelector("#licenses tbody");
  body.replaceChildren();
  for (const item of items.slice(page*size,(page+1)*size)) {
    (usersView ? userRow : codeRow)(body.insertRow(),item);
  }
  $("empty").hidden = !!items.length;
  $("empty").querySelector("b").textContent = rows.length ? "No matches" : usersView ? "No users yet" : "No codes yet";
  $("empty").querySelector("span").textContent = rows.length ? "Try another search or filter." :
    usersView ? "Add a name to a code or wait for a redemption." : "Generate your first code to see it here.";
  $("count").textContent = items.length ? (page*size+1)+"–"+Math.min(items.length,(page+1)*size)+" of "+items.length : usersView ? "0 users" : "0 codes";
  $("prev").disabled = page === 0;
  $("next").disabled = (page+1)*size >= items.length;
}
function error(text) {
  $("error").hidden = !text;
  $("error").textContent = text;
}
async function refresh() {
  const id = ++requestID;
  $("reload").disabled = true;
  try {
    const result = await api("list");
    if (id !== requestID) return;
    connected = true;
    fetchedAt = performance.now();
    all = result.items;
    live = result.live;
    $("mode").textContent = live ? "Super Notch Pro" : "Local preview";
    $("description").textContent = live ? "One Pro code unlocks one Mac." : "Test codes work in the local Mac preview only.";
    $("info").textContent = live ? "Order notes stay on your Mac." : "Private test data · Customer activation is offline";
    $("updated").textContent = "Updated " + new Date().toLocaleTimeString([], {hour:"numeric",minute:"2-digit",second:"2-digit"});
    $("newCode").disabled = false;
    error("");
    render();
  } catch (e) {
    if (id !== requestID) return;
    connected = false;
    if (deviceView) renderDevices();
    $("mode").textContent = "Disconnected";
    $("description").textContent = "Check the dashboard is running on your Mac.";
    $("newCode").disabled = true;
    error(e.message);
  } finally { if (id === requestID) $("reload").disabled = false; }
}
function choose(i) {
  page = 0;
  filter = i;
  filters.forEach((b,index) => b.setAttribute("aria-pressed", String(index===i)));
  render();
}
filters.forEach((b,i) => b.onclick = () => choose(i));
$("search").oninput = () => choose(filter);
$("prev").onclick = () => { page--; render(); };
$("next").onclick = () => { page++; render(); };
$("reload").onclick = refresh;

$("newCode").onclick = () => openForm();
function openForm(item = null) {
  editing = item;
  $("title").textContent = item ? "Edit user details" : live ? "Generate a Pro code" : "Generate a test code";
  $("help").textContent = "Names and notes stay on your Mac. Use the same handle to group a customer’s codes.";
  $("plans").hidden = !!item;
  $("generate").elements.plan.value = "lifetime";
  describePlan();
  $("generate").hidden = false;
  $("result").hidden = true;
  $("problem").textContent = "";
  $("note").value = item?.note || "";
  $("customer").value = item?.customer || all.find(x=>userKey(x)===selected)?.customer || "";
  $("knownUsers").replaceChildren(...groups().filter(u=>u.key.startsWith("name:")).map(u=>new Option(u.name,u.name)));
  $("generate").querySelector("button").textContent = item ? "Save changes" : "Generate code";
  dialog.showModal();
  $("customer").focus();
}
function describePlan() {
  $("terms").textContent = {
    week:"Seven days from first redemption. No automatic renewal.",
    month:"One calendar month from first redemption. If the day is missing, access ends on the last day of the month.",
    lifetime:"No expiry. Pro checks online every seven days."
  }[$("generate").elements.plan.value];
}
$("plans").onchange = describePlan;
function showCode(code,plan) {
  $("generate").hidden = true;
  $("result").hidden = false;
  $("help").textContent = live ? "Send this code privately to one customer." :
    "Open Super Notch Local Preview on this Mac. In Settings → Super Notch Pro, paste the code and click Unlock Pro.";
  $("code").textContent = code;
  $("title").textContent = (live ? "Pro · " : "Test · ") + planLabel(plan);
  $("copy").querySelector("span").textContent = "Copy code";
  $("problem").textContent = "";
  if (!dialog.open) dialog.showModal();
  $("copy").focus();
}
$("generate").onsubmit = async e => {
  e.preventDefault();
  if (pending) return;
  const button = $("generate").querySelector("button");
  pending = button.disabled = $("dismiss").disabled = true;
  button.textContent = editing ? "Saving…" : "Generating…";
  try {
    const details = {plan:$("generate").elements.plan.value,note:$("note").value,customer:$("customer").value};
    if (editing) {
      await api("edit",{...details,digest:editing.digest});
      dialog.close();
    } else {
      const result = await api("create",details);
      showCode(result.code,details.plan);
      switchView(false);
    }
    await refresh();
  } catch (e) { $("problem").textContent = e.message; }
  finally {
    pending = button.disabled = $("dismiss").disabled = false;
    button.textContent = editing ? "Save changes" : "Generate code";
  }
};
dialog.oncancel = e => { if (pending) e.preventDefault(); };
dialog.onclose = () => { $("code").textContent = $("customer").value = $("note").value = ""; };
$("dismiss").onclick = () => dialog.close();
$("copy").onclick = async () => {
  try {
    await navigator.clipboard.writeText($("code").textContent);
    $("copy").querySelector("span").textContent = "Copied";
  } catch { $("problem").textContent = "Select the code and press ⌘C to copy."; }
};
const manageDialog = $("manageDialog");
function manage(action,items,user) {
  const verb = {suspend:"Suspend", resume:"Resume", revoke:"Revoke"}[action];
  const count = items.length + (items.length===1 ? " code" : " codes");
  $("manageTitle").textContent = verb + (user ? " user?" : " license?");
  $("manageTarget").textContent = user ? user+" · "+count :
    [masked(items[0]),items[0].customer,items[0].note].filter(Boolean).join(" · ");
  $("impact").textContent = {
    suspend:"Access pauses at the next check, within seven days. Expiry dates stay the same.",
    resume:"The customer can select Check now in Super Notch Pro to restore access. Expired codes stay expired.",
    revoke:"Access ends permanently at the next check, within seven days. This can’t be undone."
  }[action];
  $("manageError").textContent = "";
  const confirm = $("confirmChange");
  confirm.textContent = verb;
  confirm.classList.toggle("danger",action==="revoke");
  confirm.disabled = false;
  confirm.onclick = async () => {
    $("cancelChange").disabled = confirm.disabled = true;
    let changed = 0;
    try {
      for (const {digest,revision} of items) {
        await api("manage",{digest,revision,action});
        changed++;
      }
      manageDialog.close();
    } catch(e) {
      $("manageError").textContent = (items.length>1 ? changed+" of "+items.length+" confirmed. " : "")+e.message;
    } finally {
      $("cancelChange").disabled = false;
      await refresh();
    }
  };
  manageDialog.showModal();
  $("cancelChange").focus();
}
$("cancelChange").onclick = () => manageDialog.close();
manageDialog.oncancel = e => { if ($("cancelChange").disabled) e.preventDefault(); };
const deleteDialog = $("deleteDialog");
function confirmRemoval(item) {
  $("deleteTarget").textContent = [masked(item),item.customer,item.note].filter(Boolean).join(" · ");
  $("deleteError").textContent = "";
  $("confirmDelete").disabled = false;
  $("confirmDelete").onclick = async () => {
    $("cancelDelete").disabled = $("confirmDelete").disabled = true;
    try {
      await api("delete",{digest:item.digest});
      all = all.filter(x => x.digest !== item.digest);
      render();
      deleteDialog.close();
    } catch (e) {
      $("deleteError").textContent = e.message;
    } finally {
      $("cancelDelete").disabled = false;
      await refresh();
    }
  };
  deleteDialog.showModal();
  $("cancelDelete").focus();
}
$("cancelDelete").onclick = () => deleteDialog.close();
deleteDialog.oncancel = e => { if ($("cancelDelete").disabled) e.preventDefault(); };

refresh();
setInterval(() => {
  if (!document.hidden && !$("reload").disabled && !document.querySelector("dialog[open]:not(#deviceSheet)")) refresh();
},20000);
document.addEventListener("visibilitychange",()=>{ if (!document.hidden && deviceView) refresh(); });
window.addEventListener("focus", () => { if (!document.querySelector("dialog[open]")) refresh(); });
