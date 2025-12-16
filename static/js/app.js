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
<<<<<<< HEAD
=======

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

  // Signup role toggle: show/hide driver-specific fields
  var driverFields = document.getElementById("driver_fields");
  var roleUser = document.getElementById("role_user");
  var roleDriver = document.getElementById("role_driver");
  function updateDriverFields() {
    if (!driverFields) return;
    var isDriver = roleDriver && roleDriver.checked;
    driverFields.style.display = isDriver ? "block" : "none";
  }
  // Also hide vehicle_description when driver selected
  var vehicleDescription = document.getElementById("vehicle_description");
  function updateVehicleDescription() {
    if (!vehicleDescription) return;
    var container =
      vehicleDescription.closest(".form-group") ||
      vehicleDescription.parentElement;
    if (!container) return;
    var isDriver = roleDriver && roleDriver.checked;
    container.style.display = isDriver ? "none" : "block";
  }
  if (roleUser || roleDriver) {
    // initialize
    updateDriverFields();
    updateVehicleDescription();
    // update next input for driver two-stage onboarding
    var nextInput = document.getElementById("next_input");
    var driversLicense = document.getElementById("drivers_license_number");
    var experienceYears = document.getElementById("experience_years");
    var locationInput = document.getElementById("location");

    function updateNextForDriver() {
      if (!nextInput) return;
      var isDriver = roleDriver && roleDriver.checked;
      if (!isDriver) {
        // clear next when not driver
        nextInput.value = "";
        return;
      }

      // If any required driver field is empty, set next to driver profile completion
      var licenseMissing =
        !driversLicense ||
        !driversLicense.value ||
        driversLicense.value.trim() === "";
      var locationMissing =
        !locationInput ||
        !locationInput.value ||
        locationInput.value.trim() === "";
      // experienceYears is optional, but license and location are required by server-side validation
      if (licenseMissing || locationMissing) {
        nextInput.value = "/driver/profile";
      } else {
        // clear next so server handles signup normally (no redirect)
        nextInput.value = "";
      }
    }
    // listen for changes
    [roleUser, roleDriver].forEach(function (el) {
      if (!el) return;
      el.addEventListener("change", function () {
        updateDriverFields();
        updateVehicleDescription();
        updateNextForDriver();
      });
    });

    // also update when driver fields change so the `next` gets cleared when user fills them
    [driversLicense, locationInput, experienceYears].forEach(function (el) {
      if (!el) return;
      el.addEventListener("input", function () {
        updateNextForDriver();
      });
    });

    // initial check
    updateNextForDriver();
  }
>>>>>>> staging
});
