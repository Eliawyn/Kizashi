extends SceneTree
## Lancement : godot --headless --path . --script res://tests/run_tests.gd
## Option : -- --suite=projection pour n'exécuter qu'une suite.

const SuiteBase := preload("res://tests/suite_base.gd")
const SUITES: Array[String] = ["projection", "regles", "ennemis", "connaissance", "reprise", "audio", "scene",
	"marais", "gardien", "run", "progression", "cplus", "jalon_d", "jalon_e"]


## Une erreur de script interrompt un test sans le faire échouer : on les compte donc à part.
class ErrorCounter extends Logger:
	var messages: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
			_editor: bool, _type: int, _traces: Array[ScriptBacktrace]) -> void:
		messages.append("erreur moteur %s:%d %s %s" % [file, line, code, rationale])


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--suite="):
			only = arg.trim_prefix("--suite=")
	var total: int = 0
	var passed: int = 0
	var assertions: int = 0
	var logger: ErrorCounter = ErrorCounter.new()
	OS.add_logger(logger)
	for name: String in SUITES:
		if only != "" and name != only:
			continue
		print("\n[%s]" % name)
		var script: GDScript = load("res://tests/suite_%s.gd" % name)
		if script == null or not script.can_instantiate():
			total += 1
			print("  ÉCHEC  suite illisible")
			continue
		var suite: SuiteBase = script.new()
		suite.tree = self
		for method: Dictionary in script.get_script_method_list():
			var title: String = method["name"]
			if not title.begins_with("test_"):
				continue
			suite.failures.clear()
			logger.messages.clear()
			var before: int = suite.assertions
			await suite.call(title)
			total += 1
			suite.failures.append_array(logger.messages)
			if suite.failures.is_empty() and suite.assertions > before:
				passed += 1
				print("  ok     %s (%d)" % [title.trim_prefix("test_"), suite.assertions - before])
			else:
				print("  ÉCHEC  %s" % title.trim_prefix("test_"))
				if suite.assertions == before:
					print("         interrompu avant toute vérification")
				for failure: String in suite.failures.slice(0, 8):
					print("         %s" % failure)
		assertions += suite.assertions
	print("\n%d tests exécutés, %d réussis, %d échoués, %d vérifications" % [
		total, passed, total - passed, assertions])
	# Le serveur audio ne lâche ses lectures qu'au mixage suivant.
	await create_timer(0.3).timeout
	quit(0 if passed == total and total > 0 else 1)
