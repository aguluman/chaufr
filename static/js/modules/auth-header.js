export function initAuthHeader() {
  fetch("/api/session", { credentials: "same-origin" })
    .then(function (res) {
      return res.json();
    })
    .then(function (json) {
      if (json && json.authenticated) {
        var header = document.querySelector(".header-nav");
        if (header) {
          Array.from(
            header.querySelectorAll(
              'a[href="/auth/login"], a[href="/auth/signup"]',
            ),
          ).forEach(function (el) {
            el.remove();
          });

          var spacer = header.querySelector(".nav-spacer");
          if (!spacer) {
            spacer = document.createElement("span");
            spacer.className = "nav-spacer";
            header.appendChild(spacer);
          }
          var form = document.createElement("form");
          form.method = "post";
          form.action = "/auth/logout";
          form.className = "logout-form";
          var btn = document.createElement("button");
          btn.type = "submit";
          btn.className = "nav-link btn-link";
          btn.textContent = "Logout";
          form.appendChild(btn);
          header.appendChild(form);
        }
      }
    })
    .catch(function (err) {
      console.debug("session check failed", err);
    });
}
