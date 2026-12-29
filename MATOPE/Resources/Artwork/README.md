# Artwork

Put illustration files here, named after the `artwork` value in
`Resources/Data/onomatopoeia.json` (for example `00001_01.webp`).

- Formats: webp (recommended), png, jpg, heic
- Square, about 1600 × 1600 px, transparent background is fine
- No text inside the image (the app draws the Japanese and romaji)

A word can have alternate pictures: `00001_01b.webp`, then `_01c`, `_01d`.
Each launch shows one of them at random (the same one all launch long);
no data change is needed (`Services/ArtworkVariants.swift`).

Until a file exists, the app draws that word's placeholder art.
This README is excluded from the app bundle.
