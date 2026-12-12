/* "Copy the guide" for people whose AI assistant cannot open a web address: puts the plain-text guide (the file the link
   points at) on the clipboard. Without this script, or when the browser refuses the clipboard, the link opens the file. */
(function () {
  "use strict";
  var links = Array.prototype.slice.call(document.querySelectorAll("a[data-ai-guide]"));
  if (!links.length || !navigator.clipboard || typeof fetch !== "function") return;
  var fr = document.documentElement.lang === "fr";
  var SAY = fr ? { wait: "Copie…", done: "Copié. Collez-le dans la conversation avec votre IA, puis posez votre question." }
               : { wait: "Copying…", done: "Copied. Paste it into the chat with your AI, then ask your question." };
  var guide;
  function load(url) {
    guide = guide || fetch(url).then(function (r) { if (!r.ok) throw new Error(r.status); return r.text(); });
    guide.catch(function () { guide = null; });
    return guide;
  }
  function copy(url) {
    // the text is handed over as a promise, so the browser still counts it as done by the click
    if (typeof ClipboardItem === "function" && navigator.clipboard.write) {
      try {
        var blob = load(url).then(function (t) { return new Blob([t], { type: "text/plain" }); });
        return navigator.clipboard.write([new ClipboardItem({ "text/plain": blob })])
          .catch(function () { return load(url).then(function (t) { return navigator.clipboard.writeText(t); }); });
      } catch (e) { /* the older way */ }
    }
    return load(url).then(function (t) { return navigator.clipboard.writeText(t); });
  }
  links.forEach(function (a) {
    var status = a.parentNode.querySelector("[role=status]");
    a.addEventListener("click", function (e) {
      if (e.ctrlKey || e.metaKey || e.shiftKey || e.button) return;
      e.preventDefault();
      if (status) status.textContent = SAY.wait;
      copy(a.href).then(function () { if (status) status.textContent = SAY.done; },
        function () { location.href = a.href; });
    });
  });
})();
