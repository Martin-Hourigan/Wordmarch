class_name Run
extends RefCounted
## One run: gold, lives, the stage, the shop, your rack of letters, the word
## you're spelling, and your words on the field (slot 0 marches at the front).
## All numbers are placeholders.

const START_GOLD := 10
const LIVES := 3
const SLOTS := 5
const RACK := 7  # as in Scrabble
const SHOP_SIZE := 6
const REROLL := 1
const WIN_GOLD := 10
const LOSE_GOLD := 8

var gold := START_GOLD
var lives := LIVES
var stage := 1
var words: Array[String] = []  # one per slot, "" = empty
var rack: Array[String] = []
var draft: Array[String] = []  # the word being spelled
var lifted := -1  # the slot the draft's word was picked up from
var shop: Array[String] = []  # "" = bought
var enemy: Array = []
var rng := RandomNumberGenerator.new()


func _init(seed_value := -1) -> void:
	if seed_value >= 0:
		rng.seed = seed_value
	else:
		rng.randomize()
	for i in SLOTS:
		words.append("")
	restock()
	enemy = wave(stage)


func restock() -> void:
	shop.clear()
	for i in SHOP_SIZE:
		shop.append(Letters.draw(rng))


func buy(i: int) -> bool:
	if i < 0 or i >= shop.size() or shop[i] == "" or rack.size() >= RACK:
		return false
	var c := Letters.price(shop[i])
	if gold < c:
		return false
	gold -= c
	rack.append(shop[i])
	shop[i] = ""
	return true


func reroll() -> bool:
	if gold < REROLL:
		return false
	gold -= REROLL
	restock()
	return true


func spell(i: int) -> void:
	if i >= 0 and i < rack.size() and draft.size() < Letters.MAX_LEN:
		draft.append(rack[i])
		rack.remove_at(i)


func unspell(i: int) -> void:
	if i >= 0 and i < draft.size() and rack.size() < RACK:
		rack.append(draft[i])
		draft.remove_at(i)


func drafted() -> String:
	return "".join(draft)


func valid() -> bool:
	return Letters.is_word(drafted())


## Picks a word up off the field to change it.
func lift(slot: int) -> void:
	if not draft.is_empty() or words[slot] == "":
		return
	for l in words[slot]:
		draft.append(l)
	words[slot] = ""
	lifted = slot


## Puts the spelled word on the field: in the slot it came from, or the
## foremost empty one, or a given slot (a word already there moves to where
## this one came from).
func write(slot := -1) -> bool:
	if not valid():
		return false
	if slot < 0:
		slot = lifted if lifted >= 0 else words.find("")
	if slot < 0:
		return false
	if words[slot] != "":
		if lifted < 0:
			return false
		words[lifted] = words[slot]
	words[slot] = drafted()
	draft.clear()
	lifted = -1
	return true


## Back to the rack, if it all fits.
func clear() -> void:
	if rack.size() + draft.size() > RACK:
		return
	rack.append_array(draft)
	draft.clear()
	lifted = -1


## What a letter sells for: its price less one, at least one.
static func refund(l: String) -> int:
	return maxi(1, Letters.price(l) - 1)


func sell_draft() -> void:
	for l in draft:
		gold += refund(l)
	draft.clear()
	lifted = -1


func army() -> Array:
	return words.filter(func(w): return w != "")


## The enemy for a stage: words bought with a budget that grows each stage.
func wave(n: int) -> Array:
	var budget := 6 + n * 5
	var out: Array = []
	var longest := mini(Letters.MAX_LEN, 3 + n / 2)
	for tries in 300:
		if out.size() >= SLOTS:
			break
		var w := Letters.random_word(rng.randi_range(3, longest), rng)
		var c := Letters.cost(w)
		if c <= budget:
			budget -= c
			out.append(w)
	return out


## After a fight: a win moves on a stage; a loss costs a life. Either way, gold
## and a fresh shop.
func result(won: bool) -> void:
	if won:
		stage += 1
		gold += WIN_GOLD
	else:
		lives -= 1
		gold += LOSE_GOLD
	restock()
	enemy = wave(stage)


func over() -> bool:
	return lives <= 0
