"""Matcher and self-test. Needs model.py and songs.db (run model.py first).

  python match.py clip "songs/a.mp3" 45 10      cut a 10 s clip starting at 45 s
  python match.py match clip.wav                identify a clip
  python match.py selftest 20 10 0.02           cut 10 s from 20 s of every song,
                                                add noise (std 0.02), report hit rate
"""
import sqlite3
import sys
from collections import Counter
from pathlib import Path

import numpy as np
from pydub import AudioSegment

from model import FS, INCREMENT, find_peaks, load_samples, make_hashes

BASE = Path(__file__).parent


def make_clip(song_path, start_s, length_s, out="clip.wav"):
    audio = AudioSegment.from_file(song_path)
    audio[int(start_s * 1000):int((start_s + length_s) * 1000)].export(out, format="wav")
    print(f"Saved {out} ({length_s} s starting at {start_s} s)")


def rank_songs(samples, db):
    """Return (ranked, n_hashes). ranked = [(song_id, aligned_votes, offset_frames)]."""
    hashes = list(make_hashes(find_peaks(samples)))
    votes = Counter()
    for h, t_clip in hashes:
        rows = db.execute(
            "SELECT song_id, time_offset FROM model_hashes WHERE hash = ?", (h,))
        for song_id, t_song in rows:
            votes[(song_id, t_song - t_clip)] += 1
    best = {}  # strongest single offset per song
    for (song_id, offset), n in votes.items():
        if n > best.get(song_id, (0, 0))[0]:
            best[song_id] = (n, offset)
    ranked = sorted(((s, n, off) for s, (n, off) in best.items()), key=lambda r: -r[1])
    return ranked, len(hashes)


def title_of(db, song_id):
    title, artist = db.execute(
        "SELECT title, artist FROM songs WHERE id = ?", (song_id,)).fetchone()
    return f"{title} by {artist}"


def match(clip_path):
    db = sqlite3.connect(BASE / "songs.db")
    ranked, total = rank_songs(load_samples(clip_path), db)
    print(f"Clip produced {total} hashes")
    if not ranked:
        print("No hashes matched anything")
        return
    for song_id, n, off in ranked[:3]:
        print(f"  {title_of(db, song_id)}: {n} aligned hashes "
              f"({100 * n / total:.1f}% of clip), offset {off * INCREMENT / FS:.1f} s")


def selftest(start_s, length_s, noise_std):
    db = sqlite3.connect(BASE / "songs.db")
    rng = np.random.default_rng(0)
    songs = db.execute("SELECT id, path FROM songs").fetchall()
    correct = 0
    for song_id, path in songs:
        make_clip(path, start_s, length_s, "clip_test.wav")
        samples = load_samples("clip_test.wav")
        samples = samples + rng.normal(0, noise_std, len(samples))
        ranked, total = rank_songs(samples, db)
        if not ranked:
            print(f"  {title_of(db, song_id)}: no matches")
            continue
        top = ranked[0]
        second = ranked[1][1] if len(ranked) > 1 else 0
        ok = top[0] == song_id
        correct += ok
        print(f"  {'OK  ' if ok else 'MISS'} {title_of(db, song_id)}: "
              f"best {top[1]} votes, runner-up {second}, hashes {total}")
    print(f"Hit rate: {correct}/{len(songs)}")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args[:1] == ["clip"] and len(args) == 4:
        make_clip(args[1], float(args[2]), float(args[3]))
    elif args[:1] == ["match"] and len(args) == 2:
        match(args[1])
    elif args[:1] == ["selftest"] and len(args) == 4:
        selftest(float(args[1]), float(args[2]), float(args[3]))
    else:
        sys.exit(__doc__)