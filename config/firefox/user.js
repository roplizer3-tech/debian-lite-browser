// Default Firefox ESR preferences for the Astro Debian Lite desktop.
user_pref("browser.shell.checkDefaultBrowser", false);
user_pref("browser.aboutwelcome.enabled", false);
user_pref("browser.startup.homepage", "file:///opt/astro/start.html");
user_pref("browser.startup.page", 1);
user_pref("browser.startup.homepage_override.mstone", "ignore");
user_pref("browser.sessionstore.resume_from_crash", false);
user_pref("browser.sessionstore.restore_on_demand", false);
user_pref("browser.sessionstore.max_resumed_crashes", 0);
user_pref("datareporting.policy.dataSubmissionEnabled", false);
user_pref("toolkit.telemetry.enabled", false);
user_pref("app.update.enabled", false);
user_pref("browser.tabs.warnOnClose", false);
user_pref("browser.fullscreen.autohide", false);
user_pref("browser.download.folderList", 2);
user_pref("browser.download.dir", "/home/astro/Downloads");
user_pref("browser.download.useDownloadDir", true);
// Lower CPU/GPU load under VNC software rendering -> smoother noVNC stream
user_pref("toolkit.cosmeticAnimations.enabled", false);
user_pref("general.smoothScroll", false);
user_pref("media.hardware-video-decoding.enabled", false);
user_pref("gfx.webrender.software", true);
user_pref("browser.tabs.unloadOnLowMemory", true);
