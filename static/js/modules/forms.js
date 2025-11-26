export function initForms() {
  // Enhance forms: focus the first input in auth forms
  var firstInput = document.querySelector(".auth-form input[autofocus]");
  if (firstInput) firstInput.focus();

  // Convert any links with data-method="post" to submit tiny forms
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
}
