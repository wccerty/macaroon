import { engine } from "./engine.mjs";

const $ = id => document.getElementById(id);
const statusNames = { active: "有效", expired: "已过期", revoked: "已撤销", exhausted: "已用尽" };
let session, execute;

function message(title, detail, tone = "") {
  $("decision").className = tone;
  $("decision").querySelector("b").textContent = title;
  $("decision").querySelector("p").textContent = detail;
}
function log(label, detail, bad) {
  const row = document.createElement("li");
  row.className = bad ? "bad" : "";
  for (const [tag, value] of [["time", "+" + session.now + " s"], ["b", label], ["span", detail]]) {
    const field = document.createElement(tag);
    field.textContent = value;
    row.append(field);
  }
  $("history").prepend(row);
  if ($("history").children.length > 20) $("history").lastChild.remove();
  $("history").scrollTop = 0;
}
function render() {
  const s = session;
  const active = s.status === "active";
  $("status").textContent = statusNames[s.status];
  $("status").className = active ? "" : "off";
  $("methods").textContent = s.delegated ? "GET" : "GET + POST";
  $("tier").textContent = s.delegated ? "收窄副本" : "根凭证";
  $("route").textContent = s.delegated ? "/reports/sales" : "/reports";
  $("ceiling").textContent = "含子目录 · 每批 " + s.limit + " 行";
  $("hint").textContent = s.delegated ? "已限定 GET 和销售目录 · 与原件共享额度" :
    "仅 GET · 每批 60 行 · 有效期缩至 5 分钟";
  $("narrow").disabled = !active || s.delegated || s.now >= 300;
  $("revoke").disabled = !active;
  $("step").disabled = $("expire").disabled = s.now >= s.expires;
  $("clock").textContent = "T + " + s.now + " s";
  $("expiry").textContent = "剩余 " + (s.expires - s.now) + " 秒";
  $("count").textContent = $("countBar").value = s.requests;
  $("rows").textContent = $("rowsBar").value = s.units;
  $("token").textContent = s.token;
  $("preview").textContent = s.conditions + " 条签名条件 · " + $("methods").textContent +
    " · " + $("route").textContent + " · 第 " + s.expires + " 秒过期";
}
function issue() {
  const seed = Array.from(crypto.getRandomValues(new Uint8Array(48)), b => b.toString(16).padStart(2, "0")).join("");
  session = execute("issue", {seed});
  if (session.result !== "issued") throw new Error("Issue failed");
  $("request").reset();
  $("history").replaceChildren();
  render();
  log("签发", "新凭证 · 3 次访问，共 120 行");
  message("准备就绪", "试试默认的 40 行请求。通过后扣减一次访问和 40 行额度。");
}
function act(action, fields = {}) {
  const reply = execute(action, { now: session.now, ...fields });
  if (reply.result === "error") {
    message("输入无效", "请检查参数或重新签发。", "bad");
    return;
  }
  session = reply;
  render();
  if (action === "verify") {
    const allowed = reply.result === "allowed";
    const reasons = { denied:"租户、请求方法、目录或每批上限与凭证不符。",
      quota:"本次申请超过共享的剩余行数。", invalid:"请求字段无效。",
      revoked:"凭证已经撤销。", expired:"凭证已经过期。", exhausted:"次数或行数已经用尽。" };
    const detail = allowed ? "扣减 1 次访问和 " + fields.units + " 行。剩余 " + reply.requests +
      " 次、" + reply.units + " 行。" : (reasons[reply.result] || "验证未通过。") + "未扣减额度。";
    const label = allowed ? "允许" : "拒绝";
    log(label, fields.verb + " · " + fields.tenant + " · " + fields.units + " 行", !allowed);
    message(label + (allowed ? " / ALLOW" : " / DENY"), detail, allowed ? "good" : "bad");
  } else if (action === "narrow") {
    log("收窄", "仅销售目录，只读，每批最多 60 行");
    message("已生成受限副本", "试试 POST 或库存目录。原有的共享额度不会重置。");
  } else if (action === "revoke") {
    log("撤销", "原件与副本同时失效", true);
    message("已撤销", "再次验证可观察拒绝结果。重新签发将开始新会话。", "bad");
  } else {
    log("时钟", "推进至第 " + reply.now + " 秒");
    message("模拟时钟已更新", "凭证状态为“" + statusNames[reply.status] + "”。仅手动推进时间。");
  }
}

try {
  const response = await fetch("./engine.wasm");
  if (!response.ok) throw new Error("Engine not available");
  execute = await engine(await response.arrayBuffer());
  issue();
  $("issue").onclick = issue;
  $("reset").onclick = () => {
    $("request").reset();
    message("请求参数已恢复", "凭证状态和已用额度保持不变。");
  };
  $("narrow").onclick = () => act("narrow");
  $("revoke").onclick = () => act("revoke");
  $("step").onclick = () => act("time", {now: Math.min(session.now + 60, session.expires)});
  $("expire").onclick = () => act("time", {now: session.expires});
  $("request").onsubmit = event => {
    event.preventDefault();
    act("verify", {tenant:$("tenant").value, verb:$("verb").value, path:$("path").value, units:$("units").valueAsNumber});
  };
  $("engine").textContent = "Wasm 本地运行中";
  $("panel").inert = false;
} catch {
  $("engine").textContent = "引擎加载失败，请使用支持 Wasm GC 的浏览器并通过 HTTPS 或 localhost 访问。";
  $("engine").className = "off";
  $("panel").hidden = true;
}
