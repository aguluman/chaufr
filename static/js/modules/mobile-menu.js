export function initMobileMenu() {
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
}
