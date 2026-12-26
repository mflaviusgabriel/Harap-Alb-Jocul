extends SceneTree

const Rules = preload("res://game_state.gd")

var failures := 0
var chapter: Dictionary


func _initialize() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://story/chapter-one.json"))
	if not parsed is Dictionary:
		push_error("Povestea nu s-a încărcat.")
		quit(1)
		return
	chapter = parsed
	guarded_escape()
	riskier_escape()
	failure_and_retry()
	if failures == 0:
		print("PASS: garda, fereastra de o tură, costurile, recitirea și reluarea confruntării.")
	quit(1 if failures else 0)


func encounter() -> Rules:
	var run := Rules.new(chapter)
	expect(run.boss_view().is_empty() and not run.fight(0), "Confruntarea nu poate începe din meniu.")
	run.start()
	for _beat in chapter.prologue:
		run.next()
	for index in chapter.scenes.size():
		if index > 0:
			expect(run.visit(index), "Poate vizita următoarea scenă.")
		for beat in chapter.scenes[index].beats:
			if beat.has("choices"):
				run.choose(0)
			expect(run.next(), "Scena avansează după lectură.")
		if run.mode == "fight":
			break
	expect(run.mode == "fight" and run.completed == 4, "Confruntarea începe după primele patru locuri.")
	return run


func act(run: Rules, id: String) -> void:
	var actions: Array = run.boss_view().get("actions", [])
	for index in actions.size():
		if actions[index].id == id:
			expect(run.fight(index), "Acțiunea din meniu este executabilă: %s." % id)
			return
	expect(false, "Acțiunea lipsește din meniu: %s." % id)


func guarded_escape() -> void:
	var run := encounter()
	expect(run.boss_view().get("hp", 0) == 4, "Pornește cu cel mult patru puncte de rezistență.")
	expect(not run.boss_view().get("awake", true), "Ursul doarme la începerea probei.")
	act(run, "observe")
	act(run, "gather")
	expect(run.boss_view().get("awake", false), "Ursul se trezește când eroul ia sălățile.")
	expect(run.boss_view().get("art") == "urs-trezit", "Năvala folosește cadrul ursului treaz.")
	act(run, "guard")
	expect(run.boss_view().get("hp", 0) == 4, "Garda ferește jucătorul de năvală.")
	act(run, "throw_hide")
	var staggered := run.boss_view()
	var remembered := run.feedback
	expect(staggered.get("stagger", 0) == 1, "Pielea abate atenția ursului pentru o tură.")
	expect(staggered.get("turn", 0) == 5, "Ruta cu gardă ajunge la ieșire în tura a cincea.")
	expect(run.visit(0) and run.mode == "revisit", "Poate reciti o scenă terminată între ture.")
	expect(run.boss_view().is_empty() and not run.fight(0), "Recitirea nu permite executarea unei acțiuni din luptă.")
	expect(run.return_to_progress(), "Poate reveni la confruntare.")
	expect(run.boss_view() == staggered and run.feedback == remembered, "Recitirea păstrează rezistența, tura, deschiderea și feedbackul.")
	act(run, "escape")
	expect(run.mode == "ending" and run.boss_view().is_empty(), "Scăparea încheie confruntarea și trece la epilog.")


func riskier_escape() -> void:
	var run := encounter()
	act(run, "gather")
	expect(run.boss_view().get("hp", 0) == 3, "Graba înainte de observare costă un punct.")
	act(run, "throw_hide")
	expect(run.boss_view().get("hp", 0) == 1 and run.boss_view().get("stagger", 0) == 1, "Aruncarea prin năvală costă două puncte și distrage ursul.")
	act(run, "escape")
	expect(run.mode == "ending", "Ruta riscantă rămâne posibilă.")


func failure_and_retry() -> void:
	var run := encounter()
	var previous_notes := run.notes.duplicate()
	act(run, "observe")
	act(run, "gather")
	act(run, "escape")
	expect(run.boss_view().get("hp", 0) == 2, "Fuga înainte ca ursul să fie distras costă două puncte.")
	act(run, "escape")
	var lost := run.boss_view()
	expect(lost.get("failed", false) and lost.get("hp", -1) == 0, "A doua năvală epuizează rezistența.")
	expect(lost.get("art") == "urs-trezit", "Înfrângerea arată ursul treaz.")
	expect(run.mode == "fight" and lost.get("actions", []).size() == 1, "Înfrângerea oferă reluarea confruntării.")
	expect(not run.fight(-1) and not run.fight(1) and run.boss_view() == lost, "Un indice invalid nu avansează tura.")
	act(run, "retry")
	var fresh := run.boss_view()
	expect(fresh.get("hp", 0) == 4 and fresh.get("turn", 0) == 1 and not fresh.get("failed", true), "Reluarea reface rezistența și tura.")
	expect(fresh.get("art") == "gradina", "Reluarea arată din nou ursul adormit.")
	expect(run.completed == 4 and run.notes == previous_notes, "Reluarea păstrează scenele și fișele din jurnal.")


func expect(condition: bool, detail: String) -> void:
	if not condition:
		failures += 1
		push_error(detail)
