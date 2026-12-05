// enable userChrome.css / userContent.css (added 2026-12-05)
user_pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);

// CachyOS build bug: browser/omni.ja defaults signatures to true, overriding
// LibreWolf's intended false. Allow unsigned add-ons (e.g. caelus theme).
user_pref("xpinstall.signatures.required", false);

// Always open the sidebar with Sidebery (tab bar). Without this, a startup
// race can reset the panel to History, and the hidden switcher can't fix it.
user_pref("sidebar.backupState", "{\"command\":\"_3c078156-979c-498b-8990-85f7987dd929_-sidebar-action\",\"panelOpen\":true,\"panelWidth\":284,\"bookmarksExpandedFolders\":[],\"launcherWidth\":0,\"launcherExpanded\":false,\"userLauncherVisible\":false}");
