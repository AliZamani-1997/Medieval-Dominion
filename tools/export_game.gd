extends SceneTree
## S14 release export: runs the Godot exporter for a preset from `export_presets.cfg`.
## Usage:
##   godot --headless --path . --script res://tools/export_game.gd -- [--dry-run] [--preset "Windows Desktop"] [--out path]
## `--dry-run` only validates the preset and the export templates and prints the command.
## Exit codes: 0 exported (or dry run ok), 1 export failed, 2 export templates missing,
## 3 preset missing or incomplete.
## Export templates are not part of the repository: install the matching Godot version from
## Editor > Manage Export Templates (or unzip the templates archive into
## %APPDATA%/Godot/export_templates/<version>/ on Windows, ~/.local/share/godot/export_templates/<version>/ on Linux).

const PRESETS_PATH := "res://export_presets.cfg"


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var dry_run := args.has("--dry-run")
	var preset_name := "Windows Desktop"
	var out_override := ""
	var index := 0
	while index < args.size():
		match args[index]:
			"--preset":
				if index + 1 < args.size():
					preset_name = args[index + 1]
					index += 1
			"--out":
				if index + 1 < args.size():
					out_override = args[index + 1]
					index += 1
		index += 1
	quit(run(preset_name, out_override, dry_run))


func run(preset_name: String, out_override: String, dry_run: bool) -> int:
	var info := preset_info(preset_name)
	if info.is_empty():
		printerr("EXPORT preset '%s' not found in %s" % [preset_name, PRESETS_PATH])
		return 3
	var project_path := ProjectSettings.globalize_path("res://")
	var export_path := out_override if out_override != "" else str(info.get("export_path", ""))
	if export_path == "":
		printerr("EXPORT preset '%s' has no export_path" % preset_name)
		return 3
	if not export_path.is_absolute_path():
		export_path = project_path.path_join(export_path)
	var templates_dir := templates_directory()
	var template_file := template_name(str(info.get("platform", "")))
	var templates_ok := template_file != "" and FileAccess.file_exists(templates_dir.path_join(template_file))
	print("EXPORT preset=%s platform=%s path=%s templates=%s (%s)" % [
		preset_name, str(info.get("platform", "")), export_path,
		"ok" if templates_ok else "missing", templates_dir])
	if dry_run:
		return 0
	if not templates_ok:
		printerr("EXPORT templates missing: %s" % templates_dir.path_join(template_file))
		printerr("Install the Godot %s export templates (Editor > Manage Export Templates) and run again." % template_version())
		return 2
	DirAccess.make_dir_recursive_absolute(export_path.get_base_dir())
	var output: Array = []
	var arguments := PackedStringArray([
		"--headless", "--path", project_path, "--export-release", preset_name, export_path,
	])
	var code := OS.execute(OS.get_executable_path(), arguments, output, true)
	for chunk in output:
		print(str(chunk).strip_edges())
	if code != 0 or not FileAccess.file_exists(export_path):
		printerr("EXPORT failed with code %d" % code)
		return 1
	var exported := FileAccess.open(export_path, FileAccess.READ)
	var size := exported.get_length() if exported != null else 0
	print("EXPORT ok: %s (%d bytes)" % [export_path, size])
	return 0


static func preset_info(preset_name: String) -> Dictionary:
	## Reads `export_presets.cfg` and returns {platform, export_path} of the named preset, or {}.
	var config := ConfigFile.new()
	if config.load(PRESETS_PATH) != OK:
		return {}
	for section in config.get_sections():
		if not section.begins_with("preset.") or section.ends_with(".options"):
			continue
		if str(config.get_value(section, "name", "")) != preset_name:
			continue
		return {
			"platform": str(config.get_value(section, "platform", "")),
			"export_path": str(config.get_value(section, "export_path", "")),
		}
	return {}


static func template_version() -> String:
	## Template folder name of the running editor, e.g. "4.8.stable" or "4.8.1.stable".
	var info := Engine.get_version_info()
	var text := "%d.%d" % [int(info.get("major", 4)), int(info.get("minor", 0))]
	var patch := int(info.get("patch", 0))
	if patch > 0:
		text += ".%d" % patch
	return "%s.%s" % [text, str(info.get("status", "stable"))]


static func templates_directory() -> String:
	return OS.get_data_dir().path_join("Godot").path_join("export_templates").path_join(template_version())


static func template_name(platform: String) -> String:
	## Release template file that must exist for the platform; empty when unknown.
	match platform:
		"Windows Desktop":
			return "windows_release_x86_64.exe"
		"Linux":
			return "linux_release.x86_64"
		"macOS":
			return "macos.zip"
	return ""
