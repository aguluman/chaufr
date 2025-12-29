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
          // Only add logout form if one doesn't already exist (server may have rendered it)
          if (!header.querySelector(".logout-form")) {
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

  // Ride request form handling
  var rideRequestForm = document.getElementById("ride-request-form");
  if (rideRequestForm) {
    rideRequestForm.addEventListener("submit", function (e) {
      e.preventDefault();
      var form = e.target;
      var formData = new FormData(form);
      var body = new URLSearchParams(formData);
      var messageDiv = document.getElementById("form-message");
      var submitBtn = form.querySelector('button[type="submit"]');

      submitBtn.disabled = true;
      var originalBtnText = submitBtn.textContent;
      submitBtn.textContent = "Submitting...";
      messageDiv.style.display = "none";

      fetch(form.action, {
        method: "POST",
        body: body,
        credentials: "same-origin",
        headers: {
          Accept: "application/json",
        },
      })
        .then(function (response) {
          return response.json();
        })
        .then(function (data) {
          if (data.success) {
            messageDiv.textContent = "Ride request created successfully!";
            messageDiv.className = "alert alert-success";
            messageDiv.style.display = "block";
            form.reset();
          } else {
            messageDiv.textContent = "Error: " + data.message;
            messageDiv.className = "alert alert-error";
            messageDiv.style.display = "block";
          }
        })
        .catch(function (error) {
          console.error("Error:", error);
          messageDiv.textContent =
            "An unexpected error occurred. Please try again.";
          messageDiv.className = "alert alert-error";
          messageDiv.style.display = "block";
        })
        .finally(function () {
          submitBtn.disabled = false;
          submitBtn.textContent = originalBtnText;
        });
    });
  }

  // Driver Dashboard - load and display pending rides
  var pendingRidesContainer = document.getElementById("pending-rides");
  var csrfTokenInput = document.getElementById("csrf-token");

  // Pagination state
  var currentPage = 1;
  var pageLimit = 10;
  var hasMoreRides = false;
  var totalRides = 0;

  if (pendingRidesContainer) {
    loadPendingRides(1);
  }

  function loadPendingRides(page) {
    // Show loading state
    if (page === 1) {
      pendingRidesContainer.innerHTML =
        '<p class="loading-text">Loading ride requests...</p>';
    }

    fetch("/api/rides/pending?page=" + page + "&limit=" + pageLimit, {
      credentials: "same-origin",
    })
      .then(function (res) {
        return res.json();
      })
      .then(function (data) {
        if (!data.success) {
          pendingRidesContainer.innerHTML =
            '<p class="alert alert-error">Error loading rides: ' +
            data.message +
            "</p>";
          return;
        }

        // Update pagination state
        currentPage = data.page;
        hasMoreRides = data.has_more;
        totalRides = data.total;

        if (data.rides.length === 0 && page === 1) {
          pendingRidesContainer.innerHTML =
            '<p class="no-rides-message">No pending ride requests at the moment. Check back later!</p>';
          return;
        }

        // Build rides HTML
        var ridesHtml = "";
        data.rides.forEach(function (ride) {
          ridesHtml += renderRideCard(ride);
        });

        if (page === 1) {
          // First page - replace content
          pendingRidesContainer.innerHTML =
            '<div class="pagination-info">' +
            "<span>Showing " +
            data.count +
            " of " +
            data.total +
            " pending requests</span>" +
            "</div>" +
            '<div class="rides-grid" id="rides-grid">' +
            ridesHtml +
            "</div>" +
            renderPaginationControls(data);
        } else {
          // Subsequent pages - append to grid
          var ridesGrid = document.getElementById("rides-grid");
          if (ridesGrid) {
            ridesGrid.insertAdjacentHTML("beforeend", ridesHtml);
          }
          // Update pagination info and controls
          var paginationInfo =
            pendingRidesContainer.querySelector(".pagination-info");
          if (paginationInfo) {
            var shownCount =
              pendingRidesContainer.querySelectorAll(".ride-card").length;
            paginationInfo.innerHTML =
              "<span>Showing " +
              shownCount +
              " of " +
              data.total +
              " pending requests</span>";
          }
          // Update load more button
          var paginationControls = pendingRidesContainer.querySelector(
            ".pagination-controls",
          );
          if (paginationControls) {
            paginationControls.outerHTML = renderPaginationControls(data);
          }
        }

        // Attach event listeners to new accept buttons
        pendingRidesContainer
          .querySelectorAll(".accept-ride-btn:not([data-listener])")
          .forEach(function (btn) {
            btn.setAttribute("data-listener", "true");
            btn.addEventListener("click", function () {
              var rideId = btn.getAttribute("data-ride-id");
              acceptRide(rideId, btn);
            });
          });

        // Attach load more button listener
        var loadMoreBtn = document.getElementById("load-more-btn");
        if (loadMoreBtn) {
          loadMoreBtn.addEventListener("click", function () {
            loadMoreBtn.disabled = true;
            loadMoreBtn.textContent = "Loading...";
            loadPendingRides(currentPage + 1);
          });
        }
      })
      .catch(function (err) {
        console.error("Error loading pending rides:", err);
        pendingRidesContainer.innerHTML =
          '<p class="alert alert-error">Failed to load ride requests. Please refresh the page.</p>';
      });
  }

  function renderPaginationControls(data) {
    if (!data.has_more) {
      return '<div class="pagination-controls"></div>';
    }
    return (
      '<div class="pagination-controls">' +
      '<button id="load-more-btn" class="btn btn-secondary">' +
      "Load More (" +
      (data.total - data.page * data.limit) +
      " remaining)" +
      "</button>" +
      "</div>"
    );
  }

  function renderRideCard(ride) {
    var requestedTime = new Date(ride.requested_time).toLocaleString();
    var vehicleNotes = ride.vehicle_notes || "No additional notes";
    var userPhone = ride.user_phone || "Not provided";
    // Handle status being an array
    var statusStr = Array.isArray(ride.status) ? ride.status[0] : ride.status;

    return (
      '<div class="ride-card" data-ride-id="' +
      ride.id +
      '">' +
      '<div class="ride-card-header">' +
      '<span class="ride-status status-' +
      statusStr.toLowerCase().replace("_", "-") +
      '">' +
      formatStatus(ride.status) +
      "</span>" +
      "</div>" +
      '<div class="ride-card-body">' +
      '<div class="ride-location">' +
      "<strong>Pickup:</strong> <span>" +
      escapeHtml(ride.pickup_location) +
      "</span>" +
      "</div>" +
      '<div class="ride-location">' +
      "<strong>Dropoff:</strong> <span>" +
      escapeHtml(ride.dropoff_location) +
      "</span>" +
      "</div>" +
      '<div class="ride-time">' +
      "<strong>Requested Time:</strong> <span>" +
      requestedTime +
      "</span>" +
      "</div>" +
      '<div class="ride-phone">' +
      "<strong>Owner Phone:</strong> <span>" +
      escapeHtml(userPhone) +
      "</span>" +
      "</div>" +
      '<div class="ride-notes">' +
      "<strong>Vehicle Notes:</strong> <span>" +
      escapeHtml(vehicleNotes) +
      "</span>" +
      "</div>" +
      "</div>" +
      '<div class="ride-card-footer">' +
      '<button class="btn btn-primary accept-ride-btn" data-ride-id="' +
      ride.id +
      '">Accept Ride</button>' +
      "</div>" +
      "</div>"
    );
  }

  function formatStatus(status) {
    // Handle status being an array (from OCaml variant serialization)
    var statusStr = Array.isArray(status) ? status[0] : status;

    switch (statusStr) {
      case "Not_Started":
        return "Pending";
      case "Requested":
        return "Requested";
      case "Accepted":
        return "Accepted";
      case "In_Progress":
        return "In Progress";
      case "Completed":
        return "Completed";
      case "Cancelled":
        return "Cancelled";
      default:
        return statusStr;
    }
  }

  function escapeHtml(text) {
    var div = document.createElement("div");
    div.textContent = text;
    return div.innerHTML;
  }

  function acceptRide(rideId, btn) {
    var originalText = btn.textContent;
    btn.disabled = true;
    btn.textContent = "Accepting...";

    var csrfToken = csrfTokenInput ? csrfTokenInput.value : "";

    fetch("/api/rides/" + rideId + "/accept", {
      method: "POST",
      credentials: "same-origin",
      headers: {
        "Content-Type": "application/x-www-form-urlencoded",
        Accept: "application/json",
      },
      body: "dream.csrf=" + encodeURIComponent(csrfToken),
    })
      .then(function (res) {
        return res.json();
      })
      .then(function (data) {
        if (data.success) {
          // server asks client to navigate
          if (data.redirect) {
            window.location.href = data.redirect;
            return;
          }

          // existing UI update when no redirect
          totalRides = Math.max(0, totalRides - 1);

          // Remove the card from the UI
          var card = btn.closest(".ride-card");
          if (card) {
            card.style.transition = "opacity 0.3s";
            card.style.opacity = "0";
            setTimeout(function () {
              card.remove();

              // Update pagination info
              var paginationInfo =
                pendingRidesContainer.querySelector(".pagination-info");
              if (paginationInfo) {
                var shownCount =
                  pendingRidesContainer.querySelectorAll(".ride-card").length;
                if (shownCount > 0) {
                  paginationInfo.innerHTML =
                    "<span>Showing " +
                    shownCount +
                    " of " +
                    totalRides +
                    " pending requests</span>";
                }
              }

              // Check if there are any rides left
              var remainingCards =
                pendingRidesContainer.querySelectorAll(".ride-card");
              if (remainingCards.length === 0) {
                if (hasMoreRides) {
                  // Load more if available
                  loadPendingRides(currentPage);
                } else {
                  pendingRidesContainer.innerHTML =
                    '<p class="no-rides-message">No pending ride requests at the moment. Check back later!</p>';
                }
              }
            }, 300);
          }
        } else {
          alert("Failed to accept ride: " + data.message);
          btn.disabled = false;
          btn.textContent = originalText;
        }
      })
      .catch(function (err) {
        console.error("Error accepting ride:", err);
        alert("An error occurred while accepting the ride. Please try again.");
        btn.disabled = false;
        btn.textContent = originalText;
      });
  }

  // Driver Accepted Page - load and display accepted rides
  var acceptedRidesContainer = document.getElementById("accepted-rides");
  var csrfTokenInput = document.getElementById("csrf-token");

  // Pagination state for accepted rides
  var currentAcceptedPage = 1;
  var acceptedPageLimit = 10;
  var hasMoreAcceptedRides = false;
  var totalAcceptedRides = 0;

  if (acceptedRidesContainer) {
    loadAcceptedRides(1);
  }

  function loadAcceptedRides(page) {
    // Show loading state
    if (page === 1) {
      acceptedRidesContainer.innerHTML =
        '<p class="loading-text">Loading accepted ride requests...</p>';
    }

    fetch("/api/rides/accepted?page=" + page + "&limit=" + acceptedPageLimit, {
      credentials: "same-origin",
    })
      .then(function (res) {
        return res.json();
      })
      .then(function (data) {
        if (!data.success) {
          acceptedRidesContainer.innerHTML =
            '<p class="alert alert-error">Error loading rides: ' +
            data.message +
            "</p>";
          return;
        }

        // Update pagination state
        currentAcceptedPage = data.page;
        hasMoreAcceptedRides = data.has_more;
        totalAcceptedRides = data.total;

        if (data.rides.length === 0 && page === 1) {
          acceptedRidesContainer.innerHTML =
            '<p class="no-rides-message">No accepted ride requests at the moment.</p>';
          return;
        }

        // Build rides HTML
        var ridesHtml = "";
        data.rides.forEach(function (ride) {
          ridesHtml += renderAcceptedRideCard(ride);
        });

        if (page === 1) {
          // First page - replace content
          acceptedRidesContainer.innerHTML =
            '<div class="pagination-info">' +
            "<span>Showing " +
            data.count +
            " of " +
            data.total +
            " accepted requests</span>" +
            "</div>" +
            '<div class="rides-grid" id="accepted-rides-grid">' +
            ridesHtml +
            "</div>" +
            renderAcceptedPaginationControls(data);
        } else {
          // Subsequent pages - append to grid
          var ridesGrid = document.getElementById("accepted-rides-grid");
          if (ridesGrid) {
            ridesGrid.insertAdjacentHTML("beforeend", ridesHtml);
          }
          // Update pagination info and controls
          var paginationInfo =
            acceptedRidesContainer.querySelector(".pagination-info");
          if (paginationInfo) {
            var shownCount =
              acceptedRidesContainer.querySelectorAll(".ride-card").length;
            paginationInfo.innerHTML =
              "<span>Showing " +
              shownCount +
              " of " +
              data.total +
              " accepted requests</span>";
          }
          // Update load more button
          var paginationControls = acceptedRidesContainer.querySelector(
            ".pagination-controls",
          );
          if (paginationControls) {
            paginationControls.outerHTML =
              renderAcceptedPaginationControls(data);
          }
        }

        // Attach load more button listener
        var loadMoreBtn = document.getElementById("load-more-accepted-btn");
        if (loadMoreBtn) {
          loadMoreBtn.addEventListener("click", function () {
            loadMoreBtn.disabled = true;
            loadMoreBtn.textContent = "Loading...";
            loadAcceptedRides(currentAcceptedPage + 1);
          });
        }
      })
      .catch(function (err) {
        console.error("Error loading accepted rides:", err);
        acceptedRidesContainer.innerHTML =
          '<p class="alert alert-error">Failed to load accepted ride requests. Please refresh the page.</p>';
      });
  }

  function renderAcceptedPaginationControls(data) {
    if (!data.has_more) {
      return '<div class="pagination-controls"></div>';
    }
    return (
      '<div class="pagination-controls">' +
      '<button id="load-more-accepted-btn" class="btn btn-secondary">' +
      "Load More (" +
      (data.total - data.page * data.limit) +
      " remaining)" +
      "</button>" +
      "</div>"
    );
  }

  function renderAcceptedRideCard(ride) {
    var requestedTime = new Date(ride.requested_time).toLocaleString();
    var vehicleNotes = ride.vehicle_notes || "No additional notes";
    var userPhone = ride.user_phone || "Not provided";
    // Handle status being an array
    var statusStr = Array.isArray(ride.status) ? ride.status[0] : ride.status;

    return (
      '<div class="ride-card" data-ride-id="' +
      ride.id +
      '">' +
      '<div class="ride-card-header">' +
      '<span class="ride-status status-' +
      statusStr.toLowerCase().replace("_", "-") +
      '">' +
      formatStatus(ride.status) +
      "</span>" +
      "</div>" +
      '<div class="ride-card-body">' +
      '<div class="ride-location">' +
      "<strong>Pickup:</strong> <span>" +
      escapeHtml(ride.pickup_location) +
      "</span>" +
      "</div>" +
      '<div class="ride-location">' +
      "<strong>Dropoff:</strong> <span>" +
      escapeHtml(ride.dropoff_location) +
      "</span>" +
      "</div>" +
      '<div class="ride-time">' +
      "<strong>Requested Time:</strong> <span>" +
      requestedTime +
      "</span>" +
      "</div>" +
      '<div class="ride-phone">' +
      "<strong>Owner Phone:</strong> <span>" +
      escapeHtml(userPhone) +
      "</span>" +
      "</div>" +
      '<div class="ride-notes">' +
      "<strong>Vehicle Notes:</strong> <span>" +
      escapeHtml(vehicleNotes) +
      "</span>" +
      "</div>" +
      "</div>" +
      '<div class="ride-card-footer">' +
      '<button class="btn btn-primary start-ride-btn" data-ride-id="' +
      ride.id +
      '">Start Ride</button>' +
      "</div>" +
      "</div>"
    );
  }
});
