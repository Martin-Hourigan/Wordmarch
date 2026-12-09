extends SceneTree
## Headless checks: the shop, spelling, and fights that end.
## Run: godot --headless --path . --script res://tests/sim.gd

var fails := 0


func check(ok: bool, what: String, got := "") -> void:
	if not ok:
		fails += 1
		print("FAIL: ", what, ("  (got %s)" % got) if got != "" else "")


func _initialize() -> void:
	check(Letters.is_word("CAT") and Letters.is_word("QUARTZ") and not Letters.is_word("XQZT"), "the word list")
	var run := Run.new(1)
	var g := run.gold
	var l := run.shop[0]
	check(run.buy(0) and run.rack == [l] and run.gold == g - Letters.price(l), "buying a letter", str(run.rack))
	check(not run.buy(0), "the same letter twice")
	# Spelling and writing.
	run.rack.assign(["T", "A", "C"])
	for i in [2, 0, 0]:
		run.spell(i)
	check(run.drafted() == "CTA" and not run.valid(), "spelling in tap order", run.drafted())
	run.unspell(1)
	run.unspell(1)
	run.spell(1)
	run.spell(0)
	check(run.drafted() == "CAT" and run.valid() and run.write() and run.words[0] == "CAT", "writing CAT to the front", str(run.words))
	# Picking a word up, adding a letter, writing it back where it was.
	run.words[1] = "DOG"
	run.rack.assign(["S"])
	run.lift(0)
	run.spell(0)
	check(run.write() and run.words[0] == "CATS" and run.words[1] == "DOG", "CAT + S = CATS in its own slot", str(run.words))
	# Moving a word onto another slot swaps them.
	run.lift(1)
	check(run.write(0) and run.words[0] == "DOG" and run.words[1] == "CATS", "swapping by writing onto a word", str(run.words))
	g = run.gold
	run.lift(1)
	run.sell_draft()
	check(run.words[1] == "" and run.gold == g + 4, "selling CATS", str(run.gold))
	run.rack.assign(["A", "B", "C", "D", "E", "F", "G"])
	check(not run.buy(0), "a full rack takes no more")
	# What letters become.
	var s := Letters.soldiers("FFZ")
	check(s[0]["dmg"] > Letters.power("F") and s[2]["dmg"] > Letters.power("Z"), "a pair hits harder", str(s))
	check(Letters.soldiers("CAT")[1]["dmg"] == 1.0, "a lone A is plain")
	check(Letters.soldiers("QUARTZY")[0]["hp"] > Letters.power("Q"), "seven letters make everyone stronger")
	check(not run.enemy.is_empty() and Letters.is_word(run.enemy[0]), "an enemy to fight", str(run.enemy))
	# Fights end, both ways.
	var big := Battle.new([["GUARD", "FLAME", "BOWS", "JOKE", "SWORD"], ["AT"]], 3)
	check(big.play_out() == 0, "five words beat one", str(big.winner))
	var small := Battle.new([["AT"], ["GUARD", "FLAME", "BOWS"]], 3)
	check(small.play_out() == 1, "one word loses to three", str(small.winner))
	for i in 5:
		var r := Run.new(i)
		var b := Battle.new([r.wave(4), r.wave(4)], i)
		check(b.play_out() >= 0, "stage-4 armies finish within the time limit", str(b.t))
	for i in Run.LIVES:
		run.result(false)
	check(run.over(), "three losses end the run")
	print("DONE fails=%d" % fails)
	quit()
