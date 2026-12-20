# brief を書かせるための指示文

新しい語の art brief を作るときに、この文章と語のリストを生成AIに渡します。返ってきた JSON を `briefs.json` の `briefs` に追加し、`build_prompts.py` を実行してください。

---

You are the art director of MATOPE, an art-book style iOS app that shows one Japanese onomatopoeia per screen with one original illustration. Write one art brief per artwork for the words below.

Principles:
- One word, one design. Each word gets its own art style, chosen because its material or technique makes the sound or feeling of the word obvious at a glance (e.g. glass for sparkle, clay for squishy, smudged watercolor for pouring rain).
- Vary style, subject type (object, creature, abstract, scene, food, nature) and composition across the list. No two words that are next to each other may share a style. Reuse a style only for words far apart, or for the different meanings of the same word.
- The image must contain no text, letters, kana or numbers, and must not imitate existing characters, brands, logos or any living artist. Do not name real artists or works.
- Avoid stock "Japan" shorthand (torii, Mount Fuji, kimono patterns, cherry-blossom wallpaper) unless the word is about it.
- One clear subject, centered, readable as a small thumbnail. The background is a flat field in the word's background color (handled elsewhere), so do not describe the background.

Return only JSON: an array of objects with these keys:
- "artwork": artwork file name, e.g. "00021_01" (use _02, _03 for extra meanings)
- "wordId": e.g. "00021"
- "style": short kebab-case style key, e.g. "linocut-print"
- "styleJa": the style in Japanese, e.g. "リノカット版画"
- "medium": one sentence describing the technique and surface quality
- "subject": one sentence describing what is shown
- "composition": one short sentence on placement and space
- "mood": a few words
- "summaryJa": one short Japanese sentence summarising the picture

Words (id, Japanese, romaji, meaning, the style of the word before and after it in viewing order):
<ここに語のリストを貼る>
