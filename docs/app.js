// Nest Music website: small progressive enhancements, no dependencies.
(() => {
  const header = document.getElementById("site-header");
  const toggle = document.querySelector(".menu-toggle");
  const nav = document.getElementById("site-nav");

  const updateHeader = () => {
    if (header) header.classList.toggle("is-scrolled", window.scrollY > 8);
  };
  window.addEventListener("scroll", updateHeader, { passive: true });
  updateHeader();

  const closeMenu = () => {
    if (!toggle || !nav) return;
    nav.classList.remove("is-open");
    toggle.setAttribute("aria-expanded", "false");
    toggle.textContent = "Menu";
  };

  if (toggle && nav) {
    toggle.addEventListener("click", () => {
      const open = nav.classList.toggle("is-open");
      toggle.setAttribute("aria-expanded", String(open));
      toggle.textContent = open ? "Close" : "Menu";
    });

    nav.querySelectorAll("a").forEach((link) => link.addEventListener("click", closeMenu));

    document.addEventListener("keydown", (event) => {
      if (event.key === "Escape") closeMenu();
    });

    const desktop = window.matchMedia("(min-width: 841px)");
    const onBreakpoint = (event) => {
      if (event.matches) closeMenu();
    };
    if (desktop.addEventListener) desktop.addEventListener("change", onBreakpoint);
  }

  document.querySelectorAll("[data-year]").forEach((el) => {
    el.textContent = String(new Date().getFullYear());
  });

  // Show the current release tag when the public GitHub API answers; keep the static fallback otherwise.
  const releaseLinks = document.querySelectorAll("[data-latest-release]");
  if (releaseLinks.length) {
    fetch("https://api.github.com/repos/Davidix07TV/Nest-Music/releases/latest", {
      headers: { Accept: "application/vnd.github+json" },
    })
      .then((response) => (response.ok ? response.json() : Promise.reject(new Error("release"))))
      .then((release) => {
        const tag = release && release.tag_name;
        if (typeof tag === "string" && /^v?\d/.test(tag)) {
          releaseLinks.forEach((el) => {
            el.textContent = tag;
          });
        }
      })
      .catch(() => {});
  }
})();
