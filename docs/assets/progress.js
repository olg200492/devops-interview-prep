// Remembers ticked lab checkboxes in this browser (localStorage), per page.
(function () {
  function init() {
    var boxes = document.querySelectorAll(".md-content .task-list-item input[type=checkbox]");
    if (!boxes.length) return;
    var key = "lab-progress:" + location.pathname;
    var saved = {};
    try { saved = JSON.parse(localStorage.getItem(key) || "{}"); } catch (e) {}
    boxes.forEach(function (box, i) {
      box.disabled = false;
      if (saved[i] !== undefined) box.checked = saved[i];
      box.addEventListener("change", function () {
        saved[i] = box.checked;
        localStorage.setItem(key, JSON.stringify(saved));
        renderBar();
      });
    });
    var bar = document.createElement("div");
    bar.className = "lab-progress";
    var h1 = document.querySelector(".md-content h1");
    if (h1) h1.insertAdjacentElement("afterend", bar);
    function renderBar() {
      var done = Array.prototype.filter.call(boxes, function (b) { return b.checked; }).length;
      var pct = Math.round((done / boxes.length) * 100);
      bar.innerHTML = '<div class="lab-progress__fill" style="width:' + pct + '%"></div>' +
        '<span>' + done + " / " + boxes.length + " exercises done</span>";
    }
    renderBar();
  }
  if (window.document$) window.document$.subscribe(init);
  else document.addEventListener("DOMContentLoaded", init);
})();
