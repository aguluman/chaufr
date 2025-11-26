document.addEventListener("DOMContentLoaded", function () {
  try {
    var mod = document.createElement("script");
    mod.type = "module";
    mod.src = "static/js/modules/main.module.js";
    document.body.appendChild(mod);
  } catch (e) {
    // fallback: load non-module bundle if you add one later
    console.debug("module injection failed", e);
  }
});
