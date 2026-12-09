# WORDMARCH (working title)

Martin, 2026-12-09: "I like the idea of these Scrabble auto battlers." An auto battler where you
buy letters, spell words, and the words march and fight on their own. Built as a first guess:
"Go make some assumptions, build the project, and then push it."

## v0.1: what's in (ALL numbers and rules are my defaults unless quoted)

- Shop: 6 letters drawn from the Scrabble bag (Scrabble's letter counts, no blanks). Reroll 1 gold.
- Price by Scrabble value: value 1 = 1 gold, 2-3 = 2, 4-5 = 3, 8-10 = 4.
- Start 10 gold ("you do need to have at least enough to buy for a word to start with").
  Win +10, lose +8, 3 lives.
- Rack: 7 letters, as in Scrabble (Martin: storage has to be bigger than other auto battlers).
- Field: 5 word slots, slot 0 marches at the front. Words 2-7 letters, checked against the ENABLE
  word list (public domain, the classic Scrabble-style list).
- Tap rack letters to spell; WRITE puts the word on the field. Tap a word on the field to pick it
  up again: add letters (CAT + S = CATS), move it to another slot (swaps with what's there), take
  it apart (BACK), or SELL its letters (price less 1, at least 1).
- Each letter is one soldier. What it becomes (tile colour shows it):
  - sword: A E I O U L N R S T (the common letters)
  - shield: D G M (block half of shots)
  - spear: B C P (thrown, medium range)
  - bow: V W Y (long range)
  - fire: F H X Z (lobbed, burns for 3 beats)
  - horse: K J Q (fast, charge hits x3)
- Rarer letters are stronger: +15% hp and damage per Scrabble point.
- Pair: two side by side of the same kind (not swords), or the same letter twice, hit x1.5
  (Martin's "if you do two together then there's some sort of bonus").
- Seven-letter word: every letter x1.5 hp and damage (Scrabble's 50-point bingo).
- Enemies: random real words bought with a budget that grows each stage.
- Battle: Warbeat's beat battle (0.5 s beat, shots every other beat, walk past allies).

## Not in yet / open questions for Martin

- Word kinds (nouns = units, verbs = mods, as in Towers of Babble?). Needs a word list with parts
  of speech; left out until we decide.
- Shop upgrades that widen which letters show up, or keep it fully random from the bag?
- Levelling: right now a longer word is the upgrade. Anything else?
- Which letters do what, and the letter groups themselves, are all my guesses.
- Fight length and army size.
