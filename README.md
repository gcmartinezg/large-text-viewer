# Large Text Viewer

Show any text in a huge font, one character per cell, straight from your browser. Handy for reading a phone number, a Wi-Fi password or an IP address from across the room.

## Usage

Type in the box at the top, or put the text in the URL fragment:

```
index.html#P4$$w0rd
index.html#%E8%90%BD%E3%81%A1%E7%9D%80%E3%81%8F
```

The text lives only in the URL fragment, which browsers never send to a server. Rendering happens locally, there is no analytics and no backend.

## How it works

- **One cell per character.** Text is split into grapheme clusters with `Intl.Segmenter`, so emoji, accents and Devanagari conjuncts stay whole.
- **Fit by measurement.** The font size is the largest one at which every cell fits the viewport; text wraps onto more rows as needed. If even the smallest size does not fit, the page scrolls.
- **Script-aware cells.** Joining scripts (Arabic, Syriac, N'Ko, Mandaic, traditional Mongolian) keep each word in one cell so letters stay connected. Right-to-left text is laid out right to left, and traditional Mongolian is vertical.

## Development

It is a single static file with no build step:

```
python3 -m http.server 8000
```

Then open http://localhost:8000/.

Checked in Chrome 153 on macOS only. Safari and Firefox are untested, and older engines may split Devanagari conjuncts.

## License

MIT, see [LICENSE](LICENSE).
