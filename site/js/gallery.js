/* Mage's BFF site: a screenshot link (a.zoom) opens the picture full size in a dialog, with the other pictures of the
   same data-gallery one arrow key, button or swipe away. Without this script the link opens the picture itself. */
(function () {
  "use strict";
  var links = Array.prototype.slice.call(document.querySelectorAll("a.zoom"));
  if (!links.length || typeof HTMLDialogElement !== "function") return;

  var fr = document.documentElement.lang === "fr";
  var T = fr ? { close: "Fermer", prev: "Image précédente", next: "Image suivante", box: "Capture d'écran en grand" }
             : { close: "Close", prev: "Previous picture", next: "Next picture", box: "Screenshot, full size" };
  var ICON = {
    close: '<path d="M6 6l12 12M18 6L6 18"/>',
    prev: '<path d="M15 5l-7 7 7 7"/>',
    next: '<path d="M9 5l7 7-7 7"/>'
  };
  function button(cls, key) {
    return '<button type="button" class="lb-btn ' + cls + '" aria-label="' + T[key] + '">' +
      '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">' +
      ICON[key] + '</svg></button>';
  }

  var box = document.createElement("dialog");
  box.className = "lightbox";
  box.setAttribute("aria-label", T.box);
  box.innerHTML = '<figure><img alt=""><figcaption><strong></strong><span></span><small></small></figcaption></figure>' +
    button("lb-prev", "prev") + button("lb-next", "next") + button("lb-close", "close");
  document.body.appendChild(box);

  var img = box.querySelector("img");
  var title = box.querySelector("figcaption strong");
  var text = box.querySelector("figcaption span");
  var count = box.querySelector("figcaption small");
  var prev = box.querySelector(".lb-prev");
  var next = box.querySelector(".lb-next");
  var group = [], at = 0, opener = null;

  function part(a, sel) {
    var f = a.closest("figure");
    var el = f && f.querySelector(sel);
    return el ? el.textContent.replace(/\s+/g, " ").trim() : "";
  }
  function preload(n) {
    var a = group[(n + group.length) % group.length];
    if (a) { var i = new Image(); i.src = a.href; }
  }
  function show(n) {
    at = (n + group.length) % group.length;
    var a = group[at];
    img.src = a.href;
    img.alt = (a.querySelector("img") || {}).alt || "";
    title.textContent = part(a, ".cap-t");
    text.textContent = part(a, ".cap-d");
    count.textContent = group.length > 1 ? (at + 1) + " / " + group.length : "";
    prev.hidden = next.hidden = group.length < 2;
    if (group.length > 1) { preload(at + 1); preload(at - 1); }
  }

  links.forEach(function (a) {
    a.addEventListener("click", function (e) {
      if (e.button !== 0 || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
      e.preventDefault();
      var g = a.getAttribute("data-gallery") || "";
      group = links.filter(function (b) { return (b.getAttribute("data-gallery") || "") === g; });
      opener = a;
      show(group.indexOf(a));
      box.showModal();
    });
  });

  prev.addEventListener("click", function () { show(at - 1); });
  next.addEventListener("click", function () { show(at + 1); });
  box.querySelector(".lb-close").addEventListener("click", function () { box.close(); });
  box.addEventListener("click", function (e) { if (e.target === box) box.close(); });
  box.addEventListener("keydown", function (e) {
    if (group.length < 2) return;
    if (e.key === "ArrowLeft") { e.preventDefault(); show(at - 1); }
    else if (e.key === "ArrowRight") { e.preventDefault(); show(at + 1); }
  });
  var x0 = null;
  box.addEventListener("touchstart", function (e) { x0 = e.touches.length === 1 ? e.touches[0].clientX : null; }, { passive: true });
  box.addEventListener("touchend", function (e) {
    if (x0 === null || group.length < 2) return;
    var dx = e.changedTouches[0].clientX - x0;
    x0 = null;
    if (Math.abs(dx) > 50) show(dx < 0 ? at + 1 : at - 1);
  });
  box.addEventListener("close", function () {
    img.removeAttribute("src");
    if (opener) opener.focus();
  });
})();
