# Study mode

Opened from the stacked-cards button at the top of the viewer.

## How a session works (rebuilt 2026-12-25 on the owner's word)

Owner: 「問題モードって、例文の中に入る言葉を入れる4択だけでいいのでは？」 → one question type only. Then: 「音声つきの問題と、音声がない問題を出すかんじ（duolingoとかもそうじゃない？）」.

1. **Meet:** the session's new words, 10 / 15 / 20 (setting, minimum 10), one card each: artwork, word, romaji, meaning, example, sound. "NEW WORD 3 / 10", Back allowed. Words already seen in the viewer come first. Each new word is shown once, before it is asked.
2. **Fill the gap:** every new word once + due reviews (up to 10 / 20 / 30, setting), shuffled together. The word shown last is never asked first.
   - One of the word's example sentences, with the word taken out (`＿＿＿`). Several appearances (ぽっくりぽっくり) make one gap, and ひらがな / カタカナ count as the same word.
   - The English sentence underneath.
   - Four words to pick from: the answer and three others with different meanings, same category first.
   - About 2 in 5 questions play the sentence as they appear ("LISTEN AND FILL THE GAP", with a replay button). The rest are read only. Either way the sentence is played once answered, with the word back in place and the romaji shown. With the Sound switch off, all questions are read only and nothing plays.
3. Right = Good, a miss = Again (scheduler unchanged: SM-2 with Anki's default steps). A missed word comes back at the end, in another of its sentences when it has one (at most twice).

Removed on 2026-12-25: meaning choice, word-from-English choice, "what do you hear?" (word only), recall cards with Again / Hard / Good / Easy, and the "quick check" screen between the two parts.

Question count = new words + reviews due (capped). With the defaults: 10 new words → 10 questions when nothing is due, up to 20 when 10+ reviews are due.

Only open words take part (free, earned by reward video, or bought). Locked words join by themselves once opened. Scope can be all open words or Your Collection.

"Practice anyway" (when nothing is due) runs the same questions over studied words, weakest first, without changing the schedule.

Every word in the app must have at least one example that contains the word itself (`DataIntegrityTests.testEveryWordCanBeAskedInAnExampleSentence`). All 2,587 examples in the app and WordBank do today (one matches only as ひらがな / カタカナ).

Left out on purpose (from the original brief): streaks, XP, leagues, hearts, reminders.

## Files

- `Models/StudyScheduler.swift` — ratings, card state, intervals
- `Services/StudyStore.swift` — progress and options in UserDefaults (`matope.study.*`)
- `ViewModels/AppModel+Study.swift` — pool, due/new lists, forecast, wrong-answer picking
- `ViewModels/StudySession.swift` — one session's queue and answers, and `StudyCloze` (cutting the sentence at the word)
- `Views/Study/` — home, session screens, summary

## Sources

- Anki manual, deck options (FSRS, default desired retention 90%, Again/Hard/Good/Easy): https://docs.ankiweb.net/deck-options.html
- Quizlet Help, Learn: https://help.quizlet.com/hc/articles/360030986971
- Drops review (5-minute sessions, Review Dojo, swipe to discard known words): https://www.fluentu.com/blog/reviews/drops-language-app-review/
