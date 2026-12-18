// The links also work as direct downloads when scripting is unavailable.
(function () {
  "use strict";
  const picker = document.querySelector(".download-picker");
  if (!picker) return;
  const main = picker.querySelector(".download-main");
  const menu = picker.querySelector("details");
  const toggle = menu.querySelector("summary");
  const panel = menu.querySelector(".download-options");
  const options = Array.from(panel.querySelectorAll("a"));

  function positionMenu() {
    if (!menu.open) return;
    const rect = picker.getBoundingClientRect();
    const header = document.querySelector(".site-header");
    const above = rect.top - Math.max(0, header.getBoundingClientRect().bottom);
    const below = window.innerHeight - rect.bottom;
    const flip = below < panel.scrollHeight + 20 && above > below;
    panel.classList.toggle("above", flip);
    panel.style.maxHeight = Math.max(120, (flip ? above : below) - 20) + "px";
  }
  menu.addEventListener("toggle", positionMenu);
  window.addEventListener("resize", positionMenu);

  function select(choice) {
    main.href = choice.href;
    main.querySelector(".download-name").textContent = choice.querySelector("b").textContent;
    main.querySelector("small").textContent = choice.dataset.label + " · " +
      choice.querySelector(".download-version").textContent;
    options.forEach(option => option.setAttribute("aria-pressed", String(option === choice)));
  }

  options.forEach(option => {
    option.setAttribute("role", "button");
    option.addEventListener("click", event => {
      event.preventDefault();
      select(option);
      menu.open = false;
      main.focus({preventScroll: true});
    });
  });
  select(options[0]);

  menu.addEventListener("keydown", event => {
    const index = options.indexOf(event.target);
    if (event.key === "Escape" && menu.open) {
      menu.open = false;
      toggle.focus();
    } else if (event.key === " " && index >= 0) {
      event.preventDefault();
      event.target.click();
    } else if (event.key === "ArrowDown" || event.key === "ArrowUp") {
      event.preventDefault();
      menu.open = true;
      positionMenu();
      const step = event.key === "ArrowDown" ? 1 : -1;
      const next = index < 0 ? (step === 1 ? 0 : options.length - 1) :
        (index + step + options.length) % options.length;
      options[next].focus();
    }
  });

  function dismiss(event) {
    if (menu.open && !menu.contains(event.target)) menu.open = false;
  }
  document.addEventListener("click", dismiss);
  document.addEventListener("focusin", dismiss);
})();
