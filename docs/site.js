(function () {
  "use strict";

  var screen = document.getElementById("demo-screen");
  var crop = document.getElementById("crop-window");
  if (!screen || !crop) return;

  var sizeLabel = document.getElementById("crop-size");
  var statusLabel = document.getElementById("demo-status");
  var statusSize = document.getElementById("status-size");
  var presets = {
    conservative: { left: 26, top: 16, width: 56, height: 52, text: "Conservative inset · edges clear" },
    balanced: { left: 22, top: 20, width: 56, height: 59, text: "Ready to preview · edges clear" },
    larger: { left: 17, top: 15, width: 65, height: 66, text: "Larger workspace · check edges" }
  };
  var state = { left: 22, top: 20, width: 56, height: 59 };
  var drag = null;

  function clamp(value, min, max) { return Math.max(min, Math.min(max, value)); }
  function render(message) {
    crop.style.left = state.left + "%";
    crop.style.top = state.top + "%";
    crop.style.width = state.width + "%";
    crop.style.height = state.height + "%";
    var pxWidth = 2 * Math.floor(1440 * state.width / 100);
    var pxHeight = 2 * Math.floor(932 * state.height / 100);
    sizeLabel.textContent = pxWidth + " × " + pxHeight;
    statusSize.textContent = pxWidth + " × " + pxHeight + " px";
    crop.setAttribute("aria-valuenow", String(Math.round(state.left)));
    crop.setAttribute("aria-valuetext", "Safe rectangle, " + Math.round(state.width) + " percent wide, " + Math.round(state.height) + " percent tall");
    crop.setAttribute("aria-valuemax", String(Math.round(100 - state.width)));
    if (message) statusLabel.textContent = message;
  }
  function updateFromPreset(name) {
    var preset = presets[name];
    if (!preset) return;
    state.left = preset.left; state.top = preset.top; state.width = preset.width; state.height = preset.height;
    render(preset.text);
    document.querySelectorAll("[data-preset]").forEach(function (button) {
      var active = button.dataset.preset === name;
      button.classList.toggle("active", active);
      button.setAttribute("aria-pressed", String(active));
    });
  }
  function begin(pointer, handle) {
    var box = screen.getBoundingClientRect();
    drag = { x: pointer.clientX, y: pointer.clientY, box: box, start: Object.assign({}, state), handle: handle };
    crop.classList.add("is-dragging");
    if (crop.setPointerCapture) crop.setPointerCapture(pointer.pointerId);
  }
  function move(pointer) {
    if (!drag) return;
    var dx = (pointer.clientX - drag.x) / drag.box.width * 100;
    var dy = (pointer.clientY - drag.y) / drag.box.height * 100;
    var start = drag.start;
    var minW = 1600 / 28.8, minH = 960 / 18.64;
    if (!drag.handle) {
      state.left = clamp(start.left + dx, 0, 100 - start.width);
      state.top = clamp(start.top + dy, 4, 100 - start.height);
    } else {
      var h = drag.handle;
      var right = start.left + start.width, bottom = start.top + start.height;
      if (h.indexOf("w") !== -1) { state.left = clamp(start.left + dx, 0, right - minW); state.width = right - state.left; }
      if (h.indexOf("e") !== -1) { state.width = clamp(start.width + dx, minW, 100 - start.left); }
      if (h.indexOf("n") !== -1) { state.top = clamp(start.top + dy, 4, bottom - minH); state.height = bottom - state.top; }
      if (h.indexOf("s") !== -1) { state.height = clamp(start.height + dy, minH, 100 - start.top); }
    }
    render("Adjusting safe rectangle · check every edge");
  }
  function end() { if (!drag) return; drag = null; crop.classList.remove("is-dragging"); }

  crop.addEventListener("pointerdown", function (event) {
    var handle = event.target.dataset && event.target.dataset.handle;
    begin(event, handle || null);
    event.preventDefault();
  });
  screen.addEventListener("pointermove", move);
  screen.addEventListener("pointerup", end);
  screen.addEventListener("pointercancel", end);
  screen.addEventListener("pointerleave", function (event) { if (drag && event.pointerType === "mouse") move(event); });
  document.querySelectorAll("[data-preset]").forEach(function (button) { button.addEventListener("click", function () { updateFromPreset(button.dataset.preset); }); });
  crop.addEventListener("keydown", function (event) {
    var step = event.shiftKey ? 3 : 1;
    var changed = true;
    if (event.key === "ArrowLeft") state.left = clamp(state.left - step, 0, 100 - state.width);
    else if (event.key === "ArrowRight") state.left = clamp(state.left + step, 0, 100 - state.width);
    else if (event.key === "ArrowUp") state.top = clamp(state.top - step, 4, 100 - state.height);
    else if (event.key === "ArrowDown") state.top = clamp(state.top + step, 4, 100 - state.height);
    else changed = false;
    if (changed) { event.preventDefault(); render("Keyboard nudge · check every edge"); }
  });
  render();
}());
