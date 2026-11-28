"""Post-process the Godot Web export for reliable installed-app updates."""

from __future__ import annotations

import hashlib
import re
import shutil
from pathlib import Path


REPO = Path(__file__).resolve().parent.parent
WEB = REPO / "web-build"


def main() -> None:
	page_path = WEB / "index.html"
	pack_path = WEB / "index.pck"
	worker_path = WEB / "index.service.worker.js"

	page = page_path.read_text(encoding="utf-8")
	pack = pack_path.read_bytes()
	versioned_pack = f"wayward-{hashlib.sha256(pack).hexdigest()[:12]}.pck"
	for previous_pack in WEB.glob("wayward-*.pck"):
		if previous_pack.name != versioned_pack:
			previous_pack.unlink()
	shutil.copyfile(pack_path, WEB / versioned_pack)
	page, count = re.subn(
		r'("executable":"index",)',
		rf'\1"mainPack":"{versioned_pack}",',
		page,
		count=1,
	)
	if count != 1:
		raise RuntimeError("Could not add the versioned PCK name to GODOT_CONFIG")
	page_path.write_text(page, encoding="utf-8", newline="\n")

	worker = worker_path.read_text(encoding="utf-8")
	old_install = "event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)));"
	new_install = "event.waitUntil(Promise.all([caches.open(CACHE_NAME).then((cache) => cache.addAll(CACHED_FILES)), self.skipWaiting()]));"
	if old_install in worker:
		worker = worker.replace(old_install, new_install, 1)
	elif "self.skipWaiting()" not in worker:
		raise RuntimeError("Could not enable immediate service-worker activation")

	old_activate_tail = "return ('navigationPreload' in self.registration) ? self.registration.navigationPreload.enable() : Promise.resolve();\n\t}));"
	old_navigating_activate_tail = "return ('navigationPreload' in self.registration) ? self.registration.navigationPreload.enable() : Promise.resolve();\n\t}).then(() => self.clients.claim()).then(async () => {\n\t\tconst clients = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });\n\t\tawait Promise.all(clients.map((client) => client.navigate(client.url)));\n\t}));"
	new_activate_tail = "return ('navigationPreload' in self.registration) ? self.registration.navigationPreload.enable() : Promise.resolve();\n\t}).then(() => self.clients.claim()));"
	if old_navigating_activate_tail in worker:
		worker = worker.replace(old_navigating_activate_tail, new_activate_tail, 1)
	elif old_activate_tail in worker:
		worker = worker.replace(old_activate_tail, new_activate_tail, 1)
	elif "self.clients.claim()" not in worker:
		raise RuntimeError("Could not enable existing-window reload on service-worker update")
	worker = worker.replace(
		"self.skipWaiting().then(() => self.clients.claim()).then(() => self.clients.matchAll()).then((all) => all.forEach((c) => c.navigate(c.url)));",
		"self.skipWaiting().then(() => self.clients.claim());",
		1,
	)
	worker_path.write_text(worker, encoding="utf-8", newline="\n")
	print(f"Prepared {versioned_pack} and an update-aware service worker")


if __name__ == "__main__":
	main()
