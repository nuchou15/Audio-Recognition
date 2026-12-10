import sqlite3
from pathlib import Path

db = sqlite3.connect(Path(__file__).parent / "songs.db")
with db:
    db.execute("DELETE FROM songs WHERE id NOT IN (SELECT MIN(id) FROM songs GROUP BY title)")
    db.execute("CREATE UNIQUE INDEX IF NOT EXISTS idx_song_title ON songs(title)")
db.close()