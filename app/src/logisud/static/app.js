const STATUSES = ["pending", "in_transit", "delivered", "incident"];
const PAGE_SIZE = 50;
const label = (status) => status.replace("_", " ");
const weight = new Intl.NumberFormat("en", { minimumFractionDigits: 2, maximumFractionDigits: 2 });
const day = new Intl.DateTimeFormat("en-GB", { day: "numeric", month: "short" });
const moment = new Intl.DateTimeFormat("en-GB", { dateStyle: "medium", timeStyle: "short" });

const state = { hostname: null };

async function request(path, options = {}) {
  const response = await fetch(path, options);
  const body = await response.json().catch(() => null);
  if (!response.ok) {
    throw new Error(errorMessage(body?.detail) || response.statusText);
  }
  return body;
}

function errorMessage(detail) {
  if (typeof detail === "string") return detail;
  if (Array.isArray(detail)) return detail.map((item) => `${item.loc.at(-1)}: ${item.msg}`).join("; ");
  return "";
}

function element(tag, { text, className, ...attributes } = {}, children = []) {
  const node = document.createElement(tag);
  if (text !== undefined) node.textContent = text;
  if (className) node.className = className;
  Object.entries(attributes).forEach(([name, value]) => node.setAttribute(name, value));
  node.append(...children);
  return node;
}

function showError(error) {
  const banner = document.getElementById("error");
  banner.textContent = error ? error.message : "";
  banner.hidden = !error;
}

function showHost(hostname) {
  if (hostname === state.hostname) return;
  const host = document.getElementById("host");
  host.textContent = hostname;
  if (state.hostname !== null) {
    host.classList.remove("flash");
    void host.offsetWidth;
    host.classList.add("flash");
  }
  state.hostname = hostname;
}

async function loadInfo() {
  const info = await request("/api/info");
  document.title = info.title;
  document.getElementById("title").textContent = info.title;
  document.getElementById("database").textContent = info.database_host ?? "—";
  document.getElementById("storage").textContent = info.storage;
  document.getElementById("version").textContent = info.version;
  showHost(info.hostname);
}

async function loadStats() {
  const stats = await request("/api/stats");
  const figure = (value, name, className = "") =>
    element("div", { className: "stat" }, [
      element("span", { className: "value", text: value.toLocaleString("en") }),
      element("span", { className: `name ${className}`, text: name }),
    ]);
  document.getElementById("stats").replaceChildren(
    figure(stats.total, "total"),
    ...STATUSES.map((status) => figure(stats.by_status[status], label(status), `swatch ${status}`)),
    figure(stats.delivered_today, "delivered today"),
  );
}

function statusSelect(delivery) {
  const select = element(
    "select",
    { className: `status ${delivery.status}`, "aria-label": `Status of ${delivery.tracking_code}` },
    STATUSES.map((status) => element("option", { value: status, text: label(status) })),
  );
  select.value = delivery.status;
  select.addEventListener("change", async () => {
    try {
      await request(`/api/deliveries/${delivery.id}`, {
        method: "PATCH",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ status: select.value }),
      });
      await refresh();
    } catch (error) {
      select.value = delivery.status;
      showError(error);
    }
  });
  return select;
}

function photoCell(delivery) {
  if (delivery.has_photo) {
    const view = element("button", { type: "button", className: "text", text: "View" });
    view.addEventListener("click", async () => {
      try {
        const link = await request(`/api/deliveries/${delivery.id}/photo`);
        window.open(link.url, "_blank", "noopener");
      } catch (error) {
        showError(error);
      }
    });
    return view;
  }
  const input = element("input", { type: "file", accept: "image/*", hidden: "" });
  const upload = element("button", { type: "button", className: "text", text: "Upload" });
  upload.addEventListener("click", () => input.click());
  input.addEventListener("change", async () => {
    if (input.files.length === 0) return;
    const form = new FormData();
    form.append("file", input.files[0]);
    upload.disabled = true;
    upload.textContent = "Uploading…";
    try {
      await request(`/api/deliveries/${delivery.id}/photo`, { method: "PUT", body: form });
      await refresh();
    } catch (error) {
      input.value = "";
      upload.disabled = false;
      upload.textContent = "Upload";
      showError(error);
    }
  });
  return element("span", {}, [upload, input]);
}

function deliveryRow(delivery) {
  const created = new Date(delivery.created_at);
  return element("tr", {}, [
    element("td", { className: "code", text: delivery.tracking_code }),
    element("td", { text: delivery.customer }),
    element("td", {}, [
      delivery.origin_city,
      element("span", { className: "arrow", text: " → " }),
      delivery.destination_city,
    ]),
    element("td", { className: "num", text: `${weight.format(delivery.weight_kg)} kg` }),
    element("td", { className: "muted", text: day.format(created), title: moment.format(created) }),
    element("td", {}, [statusSelect(delivery)]),
    element("td", {}, [photoCell(delivery)]),
  ]);
}

async function loadDeliveries() {
  const status = document.getElementById("status-filter").value;
  const query = new URLSearchParams({ limit: String(PAGE_SIZE), ...(status && { status }) });
  const deliveries = await request(`/api/deliveries?${query}`);
  const rows = deliveries.map(deliveryRow);
  if (rows.length === 0) {
    const text = status ? `No ${label(status)} deliveries.` : "No deliveries yet.";
    rows.push(element("tr", {}, [element("td", { className: "empty", colspan: "7", text })]));
  }
  document.getElementById("rows").replaceChildren(...rows);
  document.getElementById("list-note").textContent =
    deliveries.length === PAGE_SIZE ? `Showing the ${PAGE_SIZE} most recent.` : "";
}

async function refresh() {
  try {
    await loadInfo();
    await Promise.all([loadStats(), loadDeliveries()]);
    showError(null);
  } catch (error) {
    showError(error);
  }
}

document.getElementById("status-filter").addEventListener("change", refresh);

document.getElementById("create-form").addEventListener("submit", async (event) => {
  event.preventDefault();
  const form = event.currentTarget;
  const data = Object.fromEntries(new FormData(form));
  try {
    await request("/api/deliveries", {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ ...data, weight_kg: Number(data.weight_kg) }),
    });
    form.reset();
    await refresh();
  } catch (error) {
    showError(error);
  }
});

refresh();
setInterval(() => loadInfo().catch(showError), 5000);
