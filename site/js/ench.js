/* Build whispers and a preview cart locally. Only an explicit copy writes to the clipboard. */
(function () {
  "use strict";
  const guide = document.querySelector(".ench-guide");
  if (!guide) return;
  const fr = document.documentElement.lang === "fr";
  const copy = fr ? "Copier" : "Copy";
  const status = guide.querySelector("#ec-feedback");
  let timer;
  function notify(message) {
    clearTimeout(timer);
    status.textContent = message;
    timer = setTimeout(() => { status.textContent = ""; }, 2400);
  }
  function label(button, code) {
    button.title = copy + " " + code.textContent;
    button.setAttribute("aria-label", button.title);
  }
  function addCopy(command) {
    const code = command.querySelector("code");
    const button = document.createElement("button");
    button.type = "button";
    button.className = "ec-copy";
    label(button, code);
    button.addEventListener("click", async () => {
      const text = code.textContent;
      try {
        await navigator.clipboard.writeText(text);
        notify((fr ? "Commande copiée · " : "Copied · ") + text);
      } catch {
        const selection = window.getSelection();
        const range = document.createRange();
        range.selectNodeContents(code);
        selection.removeAllRanges();
        selection.addRange(range);
        notify(fr ? "Copiez le texte sélectionné." : "Copy the selected command.");
      }
    });
    command.appendChild(button);
  }

  guide.querySelectorAll(".ec-command").forEach(addCopy);
  const book = window.bffWhispers;
  if (!book || !window.bffSearch) return;
  const lang = fr ? 1 : 0;
  const builder = guide.querySelector("#builder"), cart = guide.querySelector("#example");
  const input = builder.querySelector("#ec-search"), slots = builder.querySelector("#ec-slot");
  const recipes = builder.querySelector("#ec-recipe"), preview = builder.querySelector("#ec-preview");
  const include = builder.querySelector("#ec-include"), picks = cart.querySelector(".ec-picks");
  const example = cart.querySelector(".ec-reset"), clear = document.createElement("button");
  const selected = new Map(), limit = 12;
  const byId = new Map(book.recipes.map(r => [r.id, r]));
  const upper = s => s[0].toUpperCase() + s.slice(1);
  const slot = r => upper(book.slots[r.slot][lang]);
  const find = window.bffSearch(book.recipes.map(r => ({
    item: r, fields: [[r.lookup[lang], 6], [r.effect[lang], 5], [r.name, 4], [slot(r), 4], [r.add[lang], 2], ["enchant", 1]]
  })));
  const count = () => [...selected.values()].reduce((a,b) => a + b, 0);
  const chosen = () => byId.get(Number(recipes.value));
  let quantity = 1;

  // Named ranks can have identical bonuses. Keep the distinguishing tier visible.
  const key = r => r.slot + ":" + r.effect[lang];
  const ranks = new Map();
  for (const r of book.recipes) ranks.set(key(r), (ranks.get(key(r)) || 0) + 1);
  function display(r) {
    const effect = upper(r.effect[lang]);
    return ranks.get(key(r)) > 1 ? effect + " · " + r.lookup[lang].split(" ").slice(1).join(" ") : effect;
  }
  function command(code, value) {
    code.textContent = value;
    label(code.parentElement.querySelector("button"), code);
  }
  function materials(panel, items) {
    const totals = new Map();
    for (const [id, n] of items) {
      for (const [key, amount] of Object.entries(byId.get(id).mats)) {
        totals.set(key, (totals.get(key) || 0) + amount * n);
      }
    }
    const ul = panel.querySelector(".ec-sum ul");
    ul.replaceChildren();
    for (const [key, amount] of totals) {
      const row = document.createElement("li"), name = document.createElement("span"), total = document.createElement("strong");
      name.textContent = book.materials[key][lang];
      total.textContent = amount;
      row.append(name, total);
      ul.append(row);
    }
    return [...totals.keys()].some(key => book.materials[key][0].startsWith("Item #"));
  }
  function show() {
    const r = chosen();
    recipes.disabled = preview.hidden = !r;
    builder.querySelector("#ec-none").hidden = !!r;
    if (!r) return;
    builder.querySelector("#ec-name").textContent = slot(r) + " · " + display(r);
    command(builder.querySelector("#ec-lookup"), r.lookup[lang]);
    command(builder.querySelector("#ec-add"), r.add[lang] + " " + quantity);
    builder.querySelector("output").value = quantity;
    builder.querySelector('[data-step="-1"]').disabled = quantity === 1;
    builder.querySelector('[data-step="1"]').disabled = quantity === limit;
    builder.querySelector("#ec-quantity").textContent = "× " + quantity;
    builder.querySelector("#ec-unknown").hidden = !materials(builder, [[r.id, quantity]]);
    include.disabled = count() + quantity > limit;
    builder.querySelector("#ec-full").hidden = !include.disabled;
  }
  function filter(prefer) {
    const query = input.value.trim();
    const matches = query ? find(query).map(result => result.item) : book.recipes;
    const available = matches.filter(r => !slots.value || r.slot === slots.value);
    recipes.replaceChildren();
    for (const r of available) {
      const name = (slots.value ? "" : slot(r) + " · ") + display(r);
      recipes.add(new Option(name, r.id));
    }
    builder.querySelector("#ec-matches").textContent = "(" + available.length + ")";
    if (available.some(r => r.id === prefer)) recipes.value = prefer;
    show();
  }
  function draw() {
    const total = count();
    for (const row of [...picks.children]) {
      if (!selected.has(Number(row.dataset.id))) row.remove();
    }
    for (const [id, n] of selected) {
      const r = byId.get(id);
      let row = picks.querySelector('[data-id="' + id + '"]');
      if (!row) {
        row = document.createElement("li");
        row.dataset.id = id;
        row.innerHTML = '<div><strong></strong><span class="ec-command"><code></code></span></div>' +
          '<div class="ec-step"><button type="button" data-step="-1">−</button><output></output><button type="button" data-step="1">+</button></div>';
        const title = slot(r) + " · " + display(r);
        row.querySelector("strong").textContent = title;
        addCopy(row.querySelector(".ec-command"));
        for (const button of row.querySelectorAll("[data-step]")) {
          const delta = Number(button.dataset.step);
          const action = delta < 0 ? (fr ? "Retirer" : "Remove one") : (fr ? "Ajouter" : "Add one");
          button.setAttribute("aria-label", action + " · " + title);
          button.addEventListener("click", () => {
            const amount = selected.get(id) + delta;
            if (amount) selected.set(id, amount);
            else selected.delete(id);
            draw();
          });
        }
        picks.append(row);
      }
      command(row.querySelector("code"), r.add[lang] + " " + n);
      row.querySelector("output").value = n;
      row.querySelector('[data-step="1"]').disabled = total >= limit;
    }
    cart.querySelector("#ec-count").textContent = total + " / " + limit;
    cart.querySelector("#ec-empty").hidden = total > 0;
    clear.hidden = !total;
    example.hidden = total > 0;
    cart.querySelector("#ec-cart-unknown").hidden = !materials(cart, selected);
    show();
  }

  slots.add(new Option(fr ? "Toutes" : "All slots", ""));
  for (const [id, names] of Object.entries(book.slots)) slots.add(new Option(upper(names[lang]), id));
  input.addEventListener("input", () => filter());
  slots.addEventListener("change", () => filter());
  recipes.addEventListener("change", show);
  for (const button of builder.querySelectorAll("[data-step]")) {
    button.addEventListener("click", () => { quantity += Number(button.dataset.step); show(); });
  }
  include.addEventListener("click", () => {
    const r = chosen();
    if (!r || count() + quantity > limit) return;
    selected.set(r.id, (selected.get(r.id) || 0) + quantity);
    quantity = 1;
    draw();
    notify((fr ? "Ajouté à l’aperçu · " : "Added to preview · ") + count() + " / " + limit);
  });
  const sample = [[13917, 1], [13935, 1], [13898, 2]];
  example.textContent = fr ? "Charger un exemple" : "Load example cart";
  example.hidden = false;
  example.addEventListener("click", () => { for (const [id,n] of sample) selected.set(id,n); draw(); });
  clear.className = "ec-reset";
  clear.type = "button";
  clear.textContent = fr ? "Vider l’aperçu" : "Clear preview";
  clear.addEventListener("click", () => { selected.clear(); draw(); });
  cart.append(clear);
  cart.querySelector(".ec-kicker").remove();
  cart.querySelector(".ec-format").remove();
  cart.querySelector("#example-title").textContent = fr ? "Aperçu du panier" : "Preview cart";
  cart.querySelector("p").textContent = fr
    ? "Pour reproduire cet aperçu, envoyez chaque commande !ajouter une fois au même vendeur, puis !panier."
    : "To recreate this preview, whisper each !add line once to the same seller, then check !cart.";
  cart.querySelector(".ec-note").remove();
  const warning = builder.querySelector("#ec-unknown").cloneNode(true);
  warning.id = "ec-cart-unknown";
  cart.querySelector(".ec-sum").append(warning);
  picks.replaceChildren();
  filter(20031);
  draw();
  builder.hidden = guide.querySelector('a[href="#builder"]').hidden = false;
  guide.classList.add("with-builder");
  if (location.hash === "#builder" || location.hash === "#example") {
    document.getElementById(location.hash.slice(1)).scrollIntoView({behavior: "instant"});
  }
})();
