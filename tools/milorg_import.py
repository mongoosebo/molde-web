#!/usr/bin/env python3
"""Brings the soldier of Milorg 2032 (~/Work/milorg-2032, the main project for him) into Molde.

Copies his scripts, scene, model, clips and weapons to milorg/ with the resource paths rewritten
(res://scripts/x -> res://milorg/scripts/x and so on). Nothing under milorg/ is edited by hand:
what Molde needs differently is done from scripts/soldier.gd. Run again to take a newer version:

    .venv/bin/python tools/milorg_import.py [path to milorg-2032]
"""
import os, re, shutil, subprocess, sys

SOURCE = os.path.expanduser(sys.argv[1] if len(sys.argv) > 1 else "~/Work/milorg-2032")
HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TARGET = os.path.join(HERE, "milorg")
START = ["scenes/player.tscn", "scripts/hud.gd", "scripts/player.gd", "scripts/rocket.gd",
	"scripts/sounds.gd", "scripts/acoustics.gd"]
TEXT = (".gd", ".tscn", ".tres", ".gdshader")
PATH = re.compile(r"res://((?:scripts|scenes|assets|shaders)/[A-Za-z0-9_/.\-]+)")


def main() -> None:
	seen, todo = set(), list(START)
	while todo:
		name = todo.pop()
		if name in seen:
			continue
		if not os.path.exists(os.path.join(SOURCE, name)):
			sys.exit("missing in the source: " + name)
		seen.add(name)
		if name.endswith(TEXT):
			with open(os.path.join(SOURCE, name)) as f:
				todo += [m.rstrip(".") for m in PATH.findall(f.read())]
	shutil.rmtree(TARGET, ignore_errors=True)
	size = 0
	for name in sorted(seen):
		to = os.path.join(TARGET, name)
		os.makedirs(os.path.dirname(to), exist_ok=True)
		if name.endswith(TEXT):
			with open(os.path.join(SOURCE, name)) as f:
				text = PATH.sub(lambda m: "res://milorg/" + m.group(1), f.read())
			# (Scenes name their parts by uid first; the uids are Milorg's own.)
			text = re.sub(r' uid="uid://[a-z0-9]+"', "", text)
			with open(to, "w") as f:
				f.write(text)
		else:
			shutil.copyfile(os.path.join(SOURCE, name), to)
		size += os.path.getsize(to)
	version = subprocess.run(["git", "-C", SOURCE, "log", "-1", "--format=%h %cs %s"],
		capture_output=True, text=True).stdout.strip()
	with open(os.path.join(TARGET, "VERSION"), "w") as f:
		f.write("Milorg 2032 at " + version + "\n")
	print("%d files, %.0f MB, from %s" % (len(seen), size / 1e6, version))


main()
