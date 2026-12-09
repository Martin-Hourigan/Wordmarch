class_name Letters
extends RefCounted
## Letters: what each one costs, what soldier it becomes, and the word list.
## Values and the bag are Scrabble's. Roles, stats and bonuses are placeholders.

const VALUE := {
	"A": 1, "E": 1, "I": 1, "O": 1, "U": 1, "L": 1, "N": 1, "R": 1, "S": 1, "T": 1,
	"D": 2, "G": 2, "B": 3, "C": 3, "M": 3, "P": 3, "F": 4, "H": 4, "V": 4, "W": 4,
	"Y": 4, "K": 5, "J": 8, "X": 8, "Q": 10, "Z": 10,
}
## How many of each letter are in the bag the shop draws from.
const BAG := {
	"A": 9, "B": 2, "C": 2, "D": 4, "E": 12, "F": 2, "G": 3, "H": 2, "I": 9, "J": 1,
	"K": 1, "L": 4, "M": 2, "N": 6, "O": 8, "P": 2, "Q": 1, "R": 6, "S": 4, "T": 6,
	"U": 4, "V": 2, "W": 2, "X": 1, "Y": 2, "Z": 1,
}
const ROLE := {
	"A": "sword", "E": "sword", "I": "sword", "O": "sword", "U": "sword",
	"L": "sword", "N": "sword", "R": "sword", "S": "sword", "T": "sword",
	"D": "shield", "G": "shield", "M": "shield",
	"B": "spear", "C": "spear", "P": "spear",
	"V": "bow", "W": "bow", "Y": "bow",
	"F": "fire", "H": "fire", "X": "fire", "Z": "fire",
	"K": "horse", "J": "horse", "Q": "horse",
}
const ROLES := {
	"sword": {"hp": 30.0, "dmg": 6.0, "range": 10.0, "every": 2, "speed": 16.0, "shot": ""},
	"shield": {"hp": 55.0, "dmg": 4.0, "range": 10.0, "every": 2, "speed": 14.0, "shot": "", "block": 0.5},
	"spear": {"hp": 26.0, "dmg": 9.0, "range": 70.0, "every": 2, "speed": 16.0, "shot": "spear"},
	"bow": {"hp": 16.0, "dmg": 5.0, "range": 150.0, "every": 2, "speed": 16.0, "shot": "arrow"},
	"fire": {"hp": 20.0, "dmg": 4.0, "range": 110.0, "every": 2, "speed": 16.0, "shot": "fire", "burn": 2.0},
	"horse": {"hp": 45.0, "dmg": 10.0, "range": 12.0, "every": 2, "speed": 36.0, "shot": "", "charge": 3.0},
}
const RARE := 0.15  # each point of a letter's value adds this much to its hp and damage
const PAIR := 1.5  # damage for two side by side of the same kind (or the same letter)
const BINGO := 1.5  # hp and damage for every letter of a seven-letter word
const BURN_BEATS := 3
const MIN_LEN := 2
const MAX_LEN := 7

static var _words := {}
static var _by_len := {}


## A letter's price in gold.
static func price(l: String) -> int:
	var v: int = VALUE[l]
	if v == 1:
		return 1
	if v <= 3:
		return 2
	if v <= 5:
		return 3
	return 4


static func power(l: String) -> float:
	return 1.0 + RARE * (VALUE[l] - 1)


## Hp and damage multipliers for each letter of a word: rarer letters are
## stronger, pairs hit harder, seven letters make everyone stronger.
static func soldiers(word: String) -> Array:
	var out := []
	var n := word.length()
	for i in n:
		var l := word[i]
		var dmg := power(l)
		var hp := power(l)
		for j in [i - 1, i + 1]:
			if j >= 0 and j < n and paired(l, word[j]):
				dmg *= PAIR
				break
		if n >= MAX_LEN:
			dmg *= BINGO
			hp *= BINGO
		out.append({"letter": l, "role": ROLE[l], "dmg": dmg, "hp": hp})
	return out


static func paired(a: String, b: String) -> bool:
	return a == b or (ROLE[a] == ROLE[b] and ROLE[a] != "sword")


static func _load() -> void:
	if not _words.is_empty():
		return
	var f := FileAccess.open("res://data/words.txt", FileAccess.READ)
	for w in f.get_as_text().split("\n", false):
		_words[w] = true
		if not _by_len.has(w.length()):
			_by_len[w.length()] = []
		_by_len[w.length()].append(w)


static func is_word(w: String) -> bool:
	_load()
	return w.length() >= MIN_LEN and w.length() <= MAX_LEN and _words.has(w)


static func random_word(length: int, rng: RandomNumberGenerator) -> String:
	_load()
	var list: Array = _by_len[length]
	return list[rng.randi() % list.size()]


static func cost(w: String) -> int:
	var c := 0
	for l in w:
		c += price(l)
	return c


## A random letter, as often as it's in the bag.
static func draw(rng: RandomNumberGenerator) -> String:
	var total := 0
	for l in BAG:
		total += BAG[l]
	var r := rng.randi() % total
	for l in BAG:
		r -= BAG[l]
		if r < 0:
			return l
	return "E"
