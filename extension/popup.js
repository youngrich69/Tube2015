(() => {
  "use strict";
  const byId = id => document.getElementById(id);
  const toggle = byId("toggle"), state = byId("state"), error = byId("error");
  const light = byId("light"), dark = byId("dark");
  const storage = (globalThis.browser ?? globalThis.chrome).storage;
  let saved, revision = 0;
  function render(prefs) {
    saved = {enabled: prefs.enabled !== false, mode: prefs.mode === "dark" ? "dark" : "light"};
    document.documentElement.dataset.mode = saved.mode;
    toggle.setAttribute("aria-checked", String(saved.enabled));
    state.textContent = saved.enabled ? "Включена" : "Выключена";
    light.setAttribute("aria-pressed", String(saved.enabled && saved.mode === "light"));
    dark.setAttribute("aria-pressed", String(saved.enabled && saved.mode === "dark"));
    error.hidden = true;
  }

  async function sync(prefs) {
    const current = ++revision;
    toggle.disabled = light.disabled = dark.disabled = true;
    try {
      if (prefs) await storage.local.set(prefs);
      const actual = await storage.local.get(["enabled", "mode"]);
      if (current === revision) render(actual);
    } catch {
      if (current !== revision) return;
      if (!saved) state.textContent = "Загрузить ещё раз";
      error.textContent = "Настройки недоступны. Нажмите ещё раз.";
      error.hidden = false;
    } finally {
      if (current === revision) toggle.disabled = light.disabled = dark.disabled = false;
    }
  }

  storage.onChanged.addListener((changes, area) => {
    if (area === "local" && (changes.enabled || changes.mode)) sync();
  });
  toggle.addEventListener("click", () => sync(saved && {...saved, enabled: !saved.enabled}));
  for (const button of [light, dark]) {
    button.addEventListener("click", () => sync({enabled: true, mode: button.id}));
  }
  sync();
})();
