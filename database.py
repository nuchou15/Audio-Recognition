# Song database

import sqlite3
import numpy as np
from pathlib import path
from pydub import AudioSegment # to convert our files to mono 
from pydub.utils import mediainfo # to get the names, artist, etc of our files

AUDIO_TYPE = {".mp3"} # if we have other file types we can add it here

def audio_files(folder):
    '''
    gather the files from the folder i have saved on computer with audio files
    '''
    return sorted(p for p in Path(folder).iterdir() if p.suffix.lower() in AUDIO_TYPE)

def convert_songs_to_mono(input_folder, output_folder, rate=11025):
    '''
    Save a mono WAV (.wav file type) copy of every audio file
    '''
    out = Path(output_folder) # where we're putting the new files I assume
    out.mkdir(parents=True, exist_ok=True)
    for path in audio_files(input_folder):
        try:
            audio = AudioSegment.from_file(path)
            audio = audio.set_channels(1).set_frame_rate(rate).set_sample_width(2)
            audio.export(out / f"{path_stem}.wav", format="wav") # turn to WAV format 
        except Exception as e: 
            print(f"Skipped {path.name}: {e}") # incase something ..

def get_file_data(path):
    '''
    Unlikely we will have file tags, so we will use 'Artist - Name.mp3' filename.
    We should make sure to label our files as so.
    '''
    tags = {k.lower(): v for k, v in mediainfo(str(path)).get("TAG", {}).items()} # if we do have tags.. i might nuke this because I highly doubt we will.
    artist, sep, title = path.stem.partition(" - ")
    if not sep: 
        artist, title = "Unkown Artist or Name", path.sem
    return tags.get("title") or title, tags.get("artist") or artist

    


