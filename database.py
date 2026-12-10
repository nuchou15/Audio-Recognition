# Song database

import sqlite3
import numpy as np
from pathlib import Path
from pydub import AudioSegment # to convert our files to mono 
from pydub.utils import mediainfo # to get the names, artist, etc of our files

AUDIO_TYPE = {".mp3"} # if we have other file types we can add it here

def audio_files(song_folder):
    '''
    Gather the files from the folder I have saved on computer with audio files
    '''
    return sorted(p for p in Path(song_folder).iterdir() if p.suffix.lower() in AUDIO_TYPE)

def convert_songs_to_mono(input_folder, output_folder, rate=11025):
    '''
    Save a mono WAV (.wav file type) copy of every audio file
    '''
    output_path = Path(output_folder) # where we're putting the new files
    output_path.mkdir(parents=True, exist_ok=True) # create any missing parent folders and don't throw error if folder already exists
    for path in audio_files(input_folder):
        try:
            audio = AudioSegment.from_file(path) # load audio
            # set_channels changes it from stereo to mono; we standardize sampling frequency, and set the sample width to 2 bytes
            audio = audio.set_channels(1).set_frame_rate(rate).set_sample_width(2)
            audio.export(output_path / f"{path.stem}.wav", format="wav") # save and export as WAV format 
        except Exception as e: 
            print(f"Skipped {path.name}: {e}") # handle errors

def get_file_data(path):
    '''
    Unlikely we will have file tags, so we will use 'Artist - Name.mp3' filename.
    We should make sure to label our files as so.
    '''
    tags = {k.lower(): v for k, v in mediainfo(str(path)).get("TAG", {}).items()} # if we do have tags/media info.. i might nuke this because I highly doubt we will.
    artist, sep, title = path.stem.partition(" - ")
    if not sep: 
        artist, title = "Unkown Artist or Name", path.stem
    return tags.get("title") or title, tags.get("artist") or artist # choose whichever info to use

def register_songs(song_folder, db_path = "songs.db"):
    '''
    give every song an ID, title, and artist name in the database
    '''
    db = sqlite3.connect(db_path) # connect to sqlite's database
    # database table
    with db: 
        db.execute("""CREATE TABLE IF NOT EXISTS songs (
            id INTEGER PRIMARY KEY,
            title TEXT,
            artist TEXT,
            path TEXT UNIQUE)""")
        for path in audio_files(song_folder):
            title, artist = get_file_data(path)
            # insert new row into the database
            db.execute(
                "INSERT OR IGNORE INTO songs (title, artist, path) VALUES (?, ?, ?)",
                (title, artist, str(path.resolve())),
            )
    for row in db.execute("SELECT id, title, artist FROM songs"):
        print(row)
    db.close()

if __name__ == "__main__":
# Change "songs" to folder
    convert_songs_to_mono("songs", "songs_mono") # may change "songs" to a diff name later based on folder name
    register_songs("songs")

        


    


