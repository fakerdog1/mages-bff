/* Features page: the entry being read lights up in the list at the side, with its section, and the list follows along.
   Without this script the list is a plain list of links. */
(function () {
  "use strict";
  var nav = document.querySelector(".docs-nav");
  if (!nav) return;
  var items = [];
  Array.prototype.forEach.call(nav.querySelectorAll('a[href^="#"]'), function (a) {
    var el = document.getElementById(a.getAttribute("href").slice(1));
    var sub = a.closest("ol ol");
    if (el) items.push({ a: a, el: el, section: sub ? sub.parentNode.querySelector("a") : null });
  });
  if (!items.length) return;
  var calm = matchMedia("(prefers-reduced-motion: reduce)");
  var now = null, held = null, waiting = false;

  function reading() {
    var root = document.documentElement, high = window.innerHeight;
    // an entry counts as read once its top is a little under the page header; over the last screen that line
    // slides down to the bottom, because the last entries can never reach the top
    var line = Math.min(150, high / 3);
    var left = root.scrollHeight - high - window.scrollY;
    if (left < high) line += (high - line) * (1 - Math.max(0, left) / high);
    var found = null;
    for (var i = 0; i < items.length; i++) {
      if (items[i].el.getBoundingClientRect().top > line) break;
      found = items[i];
    }
    return found;
  }
  function follow(a) {
    if (nav.scrollHeight <= nav.clientHeight) return;
    var box = nav.getBoundingClientRect(), at = a.getBoundingClientRect(), room = 48;
    if (at.top >= box.top + room && at.bottom <= box.bottom - room) return;
    nav.scrollTo({ top: nav.scrollTop + at.top - box.top - (nav.clientHeight - at.height) / 2, behavior: calm.matches ? "auto" : "smooth" });
  }
  function show() {
    waiting = false;
    var next = held || reading();
    if (next === now) return;
    if (now) { now.a.removeAttribute("aria-current"); if (now.section) now.section.classList.remove("in"); }
    now = next;
    if (!now) return;
    now.a.setAttribute("aria-current", "location");
    if (now.section) now.section.classList.add("in");
    follow(now.a);
  }
  function soon() { if (!waiting) { waiting = true; requestAnimationFrame(show); } }
  function let_go() { held = null; }

  // a link in the list lights up at once and stays lit until the reader scrolls on
  nav.addEventListener("click", function (e) {
    var a = e.target.closest("a");
    var hit = items.filter(function (x) { return x.a === a; })[0];
    if (hit && !e.ctrlKey && !e.metaKey && !e.shiftKey) { held = hit; soon(); }
  });
  ["wheel", "touchmove", "keydown", "mousedown"].forEach(function (k) { addEventListener(k, let_go, { passive: true }); });
  addEventListener("scroll", soon, { passive: true });
  addEventListener("resize", soon);
  addEventListener("load", soon);
  soon();
})();

/* Search the rendered reference so new features and translated commands stay searchable. */
(function () {
  "use strict";
  const box = document.querySelector(".feature-search");
  if (!box || !window.bffSearch) return;
  const fr = document.documentElement.lang === "fr";
  const field = box.querySelector("input"), clear = box.querySelector("button");
  const panel = box.querySelector(".feature-results"), list = panel.querySelector("ol");
  const status = panel.querySelector('[role="status"]');
  const entries = [];
  for (const section of document.querySelectorAll(".docs-section")) {
    const heading = section.querySelector("h2");
    const category = heading.firstChild.textContent.trim();
    const nodes = section.querySelectorAll(".entry, .terms > div, .panel");
    for (const node of nodes) {
      const target = node.querySelector("h3") || (node.id ? node : heading);
      const title = (node.querySelector("h3, dt") || heading).textContent.trim();
      const summary = (node.querySelector(".what, dd, p") || node).textContent.trim();
      const text = sel => [...node.querySelectorAll(sel)].map(n => n.textContent.trim()).join(" ");
      const fields = [[title, 6], [summary, 3], [text("code"), 4], [text(".ui"), 4],
        [category, 2], [text("dd a[href*=builder]"), 4], [text("dd, li"), 1]];
      entries.push({item: {target, title, summary, category}, fields});
    }
  }
  const find = window.bffSearch(entries);
  function close() { panel.hidden = true; }
  function update() {
    const query = field.value.trim();
    clear.hidden = !field.value;
    box.classList.toggle("filled", !!field.value);
    list.replaceChildren();
    if (!query) return close();
    const results = find(query);
    status.textContent = results.length
      ? results.length + (fr ? " résultat" : " result") + (results.length === 1 ? "" : "s")
      : fr ? "Aucun résultat. Essayez un autre mot ou une commande." : "No results. Try a shorter word or a command.";
    for (const {item} of results) {
      const li = document.createElement("li"), link = document.createElement("a");
      link.href = "#" + item.target.id;
      const title = document.createElement("strong"), tag = document.createElement("span"), detail = document.createElement("small");
      title.textContent = item.title;
      tag.textContent = item.category;
      detail.textContent = item.summary;
      link.append(title, tag, detail);
      link.addEventListener("click", e => {
        if (e.ctrlKey || e.metaKey || e.shiftKey) return;
        close();
        item.target.tabIndex = -1;
        item.target.focus({preventScroll: true});
      });
      li.append(link);
      list.append(li);
    }
    panel.hidden = false;
    list.scrollTop = 0;
  }
  field.addEventListener("input", update);
  field.addEventListener("focus", update);
  field.addEventListener("click", () => { if (panel.hidden) update(); });
  clear.addEventListener("click", () => { field.value = ""; field.focus(); update(); });
  box.addEventListener("focusout", e => { if (!box.contains(e.relatedTarget)) close(); });
  box.addEventListener("keydown", e => {
    if (e.isComposing) return;
    if (e.key === "Escape") {
      e.preventDefault();
      clear.click();
    } else if (e.target === field && e.key === "Enter" && !panel.hidden) {
      e.preventDefault();
      list.querySelector("a")?.click();
    } else if (["ArrowDown", "ArrowUp"].includes(e.key) && !panel.hidden) {
      const links = [...list.querySelectorAll("a")];
      if (!links.length) return;
      e.preventDefault();
      const i = links.indexOf(e.target);
      const next = e.key === "ArrowDown" ? Math.min(i + 1, links.length - 1) : i === -1 ? links.length - 1 : i - 1;
      (links[next] || field).focus();
    }
  });
  document.addEventListener("keydown", e => {
    if (e.key !== "/" || e.metaKey || e.ctrlKey || e.altKey || e.target.isContentEditable ||
        e.target.closest("input,textarea,select,dialog,[role=dialog]")) return;
    e.preventDefault();
    field.scrollIntoView({block: "center", behavior: "instant"});
    field.focus({preventScroll: true});
    field.select();
  });
  box.hidden = false;
  update();
})();
