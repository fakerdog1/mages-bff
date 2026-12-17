/* A worked cart for the three recipes on this page. No character data, chat or external requests. */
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
  for (const command of guide.querySelectorAll(".ec-command")) {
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

  const rows = [...guide.querySelectorAll(".ec-picks li")];
  const materials = guide.querySelectorAll(".ec-sum li");
  const reset = guide.querySelector(".ec-reset");
  const initial = rows.map(row => Number(row.querySelector("output").value));
  let counts = initial.slice();
  function draw() {
    const casts = counts.reduce((total, n) => total + n, 0);
    rows.forEach((row, i) => {
      const amount = counts[i];
      row.querySelector("output").value = amount;
      row.querySelector('[data-step="-1"]').disabled = !amount;
      row.querySelector('[data-step="1"]').disabled = casts >= 12;
      const code = row.querySelector("code");
      code.textContent = row.dataset.base + " " + amount;
      code.parentElement.hidden = !amount;
      label(row.querySelector(".ec-copy"), code);
    });
    const [chest, boots, fiery] = counts;
    const totals = [chest + boots, 2 * fiery, fiery];
    materials.forEach((row, i) => {
      row.hidden = !totals[i];
      row.querySelector("strong").textContent = totals[i];
    });
    guide.querySelector("#ec-count").textContent = casts + " / 12";
    guide.querySelector("#ec-empty").hidden = casts > 0;
  }
  rows.forEach((row, i) => {
    for (const button of row.querySelectorAll("[data-step]")) {
      button.hidden = false;
      button.addEventListener("click", () => {
        counts[i] += Number(button.dataset.step);
        draw();
      });
    }
  });
  reset.hidden = false;
  reset.addEventListener("click", () => { counts = initial.slice(); draw(); });
  draw();
})();
