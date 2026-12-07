// "Random question" drill: on pages with a #random-question button, open one random
// collapsed question (a details.question block), so you answer it out loud before peeking.
(function () {
  function init() {
    var btn = document.getElementById("random-question");
    if (!btn || btn.dataset.ready) return;
    btn.dataset.ready = "1";
    var timerEl = document.getElementById("answer-timer");
    var timer = null;
    btn.addEventListener("click", function () {
      var qs = Array.prototype.slice.call(document.querySelectorAll(".md-content details.question"));
      if (!qs.length) return;
      qs.forEach(function (d) { d.open = false; d.classList.remove("drill-pick"); });
      var pick = qs[Math.floor(Math.random() * qs.length)];
      pick.classList.add("drill-pick");
      pick.scrollIntoView({ behavior: "smooth", block: "center" });
      // 2 minutes to answer out loud; then the answer opens
      var left = 120;
      clearInterval(timer);
      if (timerEl) timerEl.textContent = "⏱ 2:00: answer out loud, then the answer opens";
      timer = setInterval(function () {
        left -= 1;
        if (timerEl) timerEl.textContent = "⏱ " + Math.floor(left / 60) + ":" + String(left % 60).padStart(2, "0");
        if (left <= 0) { clearInterval(timer); pick.open = true; if (timerEl) timerEl.textContent = "⏱ time! compare with the answer"; }
      }, 1000);
    });
  }
  if (window.document$) window.document$.subscribe(init);
  else document.addEventListener("DOMContentLoaded", init);
})();
