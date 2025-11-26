import { initForms } from "./forms.js";
import { initMobileMenu } from "./mobile-menu.js";
import { initAuthHeader } from "./auth-header.js";

document.addEventListener("DOMContentLoaded", function () {
  initForms();
  initMobileMenu();
  initAuthHeader();
});
