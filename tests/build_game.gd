extends SceneTree


func _initialize() -> void:
	var build := PurrBuild.new()
	var ok := build.run(true)
	var explained := false
	for problem in build.diagnostics:
		printerr(PurrDock.line_of(problem))
		if problem.severity == "error":
			explained = true
	if not ok and not explained:
		printerr("Simulation build failed. " + build.output)
	quit(0 if ok and build.diagnostics.is_empty() else 1)
