// enable userChrome.css / userContent.css (added 2026-12-05)
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);

// CachyOS build bug: browser/omni.ja defaults signatures to true, overriding
// LibreWolf's intended false. Allow unsigned add-ons (e.g. caelus theme).
user_pref("xpinstall.signatures.required", false);

// Sidebery: collapsed sidebar strip expands on mouse hover (overlay mode)
user_pref("sidebar.expandOnHover", true);
