# Launch film

`BareCut launch film.mp4` is the finished film: 1 min 15 s, 1920 x 1080. It ends with "Download for Mac", so post it only once there is a download.

## Change it

You need Python 3, ffmpeg, the Inter font, and: `pip install playwright numpy scipy soundfile pyloudnorm && playwright install chromium`

From `source/`:

1. `bash prepare.sh` unpacks the filmed pictures. Run it once.
2. `python3 shoot.py stills 5,26,47` draws single moments into `st/`.
3. `bash render.sh` makes the whole film.

| File | What it holds |
| --- | --- |
| `page.py` | Words and design of each scene |
| `film.js` | Movement |
| `audio.py` | Spoken lines, music and timing |
| `vo/` | The spoken lines. The voice is made by a computer |
| `footage/` | Camera clips and sample apps. All data in the sample apps is made up |

To change a spoken line, change it in `audio.py`, delete its file in `vo/`, install `kokoro-onnx`, put its two model files (`kokoro-v1.0.onnx` and `voices-v1.0.bin`) in `source/tts/`, and run `python3 audio.py vo`.
