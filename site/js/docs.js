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
