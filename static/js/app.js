// Minimal frontend enhancements for Chaufr
document.addEventListener("DOMContentLoaded", function () {
  // Enhance forms: focus the first input in auth forms
  var firstInput = document.querySelector(".auth-form input[autofocus]");
  if (firstInput) firstInput.focus();

  // Convert any links with data-method="post" to submit tiny forms (progressive enhancement)
  Array.from(document.querySelectorAll('a[data-method="post"]')).forEach(
    function (a) {
      a.addEventListener("click", function (ev) {
        ev.preventDefault();
        var form = document.createElement("form");
        form.method = "post";
        form.action = a.href;
        document.body.appendChild(form);
        form.submit();
      });
    },
  );

  // Mobile menu toggle: toggle .open on .header-nav
  var mobileToggle = document.querySelector(".mobile-nav-toggle");
  var headerNav = document.querySelector(".header-nav");
  if (mobileToggle && headerNav) {
    // set ARIA attributes and ensure the nav starts closed
    try {
      mobileToggle.setAttribute("aria-label", "Menu");
      mobileToggle.setAttribute("aria-controls", "header-nav");
      mobileToggle.setAttribute("aria-expanded", "false");
      headerNav.classList.remove("open");
      headerNav.classList.add("close");
      headerNav.setAttribute("aria-hidden", "true");
    } catch (e) {
      // ignore if attributes can't be set
    }

    mobileToggle.addEventListener("click", function (ev) {
      ev.preventDefault();
      var isOpen = headerNav.classList.toggle("open");
      if (isOpen) {
        headerNav.classList.remove("close");
        mobileToggle.setAttribute("aria-expanded", "true");
        headerNav.setAttribute("aria-hidden", "false");
        document.body.classList.add("nav-open");
      } else {
        headerNav.classList.add("close");
        mobileToggle.setAttribute("aria-expanded", "false");
        headerNav.setAttribute("aria-hidden", "true");
        document.body.classList.remove("nav-open");
      }
    });

    // close on Escape key
    document.addEventListener("keydown", function (ev) {
      if (ev.key === "Escape" && headerNav.classList.contains("open")) {
        headerNav.classList.remove("open");
        headerNav.classList.add("close");
        mobileToggle.setAttribute("aria-expanded", "false");
        headerNav.setAttribute("aria-hidden", "true");
        document.body.classList.remove("nav-open");
        mobileToggle.focus();
      }
    });

    // close when clicking outside the nav
    document.addEventListener("click", function (ev) {
      if (headerNav.classList.contains("open")) {
        var target = ev.target;
        if (!headerNav.contains(target) && !mobileToggle.contains(target)) {
          headerNav.classList.remove("open");
          headerNav.classList.add("close");
          mobileToggle.setAttribute("aria-expanded", "false");
          headerNav.setAttribute("aria-hidden", "true");
          document.body.classList.remove("nav-open");
        }
      }
    });
  }

  // Auth-aware header: check session and swap login/signup for logout when authenticated
  fetch("/api/session", { credentials: "same-origin" })
    .then(function (res) {
      return res.json();
    })
    .then(function (json) {
      if (json && json.authenticated) {
        var header = document.querySelector(".header-nav");
        if (header) {
          // remove existing auth links
          Array.from(
            header.querySelectorAll(
              'a[href="/auth/login"], a[href="/auth/signup"]',
            ),
          ).forEach(function (el) {
            el.remove();
          });
          // add logout form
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
      // ignore errors silently
      console.debug("session check failed", err);
    });
});
