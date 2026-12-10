# reference model for the FPGA model 

import sqlite3
from pathlib import Path

import numpy as np
from pydub import AudioSegment

# FPGA must use same values as these. We can play around a bit to optimize for both
# Peaks are listed by frame and then from low band to high
FS = 15625
N = 1024 # FFT Size N
INCREMENT = 512 # frame advances by this many samples
FREQ_BINS = [(8, 20), (20, 40), (40, 80), (80, 160), (160, 360)]  # FFT bins / frequency regions [lo, hi)
CUTOFF = 1e-6 # (tune with our mic) prevent weak signals or background noises from being counted as peaks (FPGA: A minimum threshold comparator)
RATIO = 18 # determine how strong a peak must be relative to the average frame power. (FPGA: A multiplier and comparator)
MAX_GEN = 2 # max number of fingerprint pairings generated from one peak (FPGA: A pairing counter and control logic)
MAX_GAP = 63 # max time separation btwn two peaks being paired (FPGA: A six-bit frame-gap counter/comparator.)

BASE = Path(__file__).parent

def resolve(path):
    """Map a stored path (even a Windows one) to the songs/ folder next to this file."""
    name = str(path).replace("\\", "/").split("/")[-1]
    return BASE / "songs" / name

HANN = 0.5 - 0.5 * np.cos(2 * np.pi * np.arange(N) / N) # calculating Hann window

BIT_WIDTH = 32768.0

def load_samples(path):
    audio = AudioSegment.from_file(path)
    audio = audio.set_channels(1).set_frame_rate(FS).set_sample_width(2)
    return np.array(audio.get_array_of_samples()) / BIT_WIDTH

def samples_from_int16(x):
    x = np.asarray(x, dtype=np.float64)
    return (x - x.mean()) / BIT_WIDTH    #remove mic dc offset

def frames(samples):
    for start in range(0, len(samples) - N + 1, INCREMENT):
        yield samples [start:start + N]

def fft(x):
    '''
    Iterative radix-2 Cooley-Turkey FFT, halving at each stage (output = DFT / N)
    '''
    n = len(x) # no. of input signals
    # Bit reversal
    bits = n.bit_length()-1 # bits needed
    order = [int(f"{i:0{bits}b}"[::-1], 2) for i in range(n)] # generate a list of indices in bit-reversed order
    a = np.asarray(x, dtype = complex)[order] # create the reordered array containing complex numbers for Fourier transform 
    # Butterfly operations, processing progressively larger groups
    size = 2
    while size <=n:
        half = size // 2
        w = np.exp(-2j * np.pi * np.arange(half) / size) # calculating the twiddle factors 
        blocks = a.reshape(-1, size) # reshape into blocks w/o changing order of elements
        top = blocks[:, :half].copy()
        bottom = blocks[:, half:]*w
        # Scaling
        blocks[:, :half] = (top + bottom) / 2
        blocks[:, half:] = (top - bottom ) / 2
        size *= 2
    return a


def frame_peaks(spectrum):
    '''
    Find at most one strong freq. peak per freq. band
    Only analyzing one audio frame, not at prev. or future frames
    '''

    # calculate the power of each freq. 
    # np.abs(spectrum) gets the mag. of each FFT value
    power = np.abs(spectrum[:N // 2]) ** 2
    # calculate the threshold that a frequency must exceed to be considered a significant peak
    # cutoff: min allowed threshold, ratio*power.mean is avg. thredhold power
    threshold = max(CUTOFF, RATIO * power.mean())
    peaks = []
    # frequency ranges
    for lo, hi in FREQ_BINS:
        # Find the frequency bin with the highest power inside the current frequency band
        k = lo + int(np.argmax(power[lo:hi]))
        if power[k] > threshold:
            peaks.append(k)
    return peaks


def find_peaks(samples):
    '''
    Go through every audio frame and multiply by Hann window, caluclate its FFT, and find the strong freq. peaks
    '''
    return [(t, k) for t, frame in enumerate(frames(samples))
            for k in frame_peaks(fft(frame * HANN))]


def make_hashes(peaks):
    '''
    Generate a 24-bit hash from pairs of freq. peaks
    '''
    for i, (t1, f1) in enumerate(peaks):
        paired = 0
        for t2, f2 in peaks[i + 1:]:
            gap = t2 - t1
            if gap > MAX_GAP or paired == MAX_GEN:
                break
            if gap > 0:
                yield (f1 << 15) | (f2 << 6) | gap, t1
                paired += 1


def build_database():
    '''
    Store fingerprints
    '''
    db = sqlite3.connect(BASE / "songs.db")
    songs = db.execute("SELECT id, title, path FROM songs").fetchall()
    with db:
        db.execute("DROP TABLE IF EXISTS model_hashes")
        db.execute("""CREATE TABLE model_hashes (
            hash INTEGER, song_id INTEGER, time_offset INTEGER)""")
        for song_id, title, path in songs:
            rows = [(h, song_id, t)
                    for h, t in make_hashes(find_peaks(load_samples(resolve(path))))]
            db.executemany("INSERT INTO model_hashes VALUES (?, ?, ?)", rows)
            print(f"{title}: {len(rows)} hashes")
        db.execute("CREATE INDEX idx_model_hash ON model_hashes(hash)")
    db.close()


if __name__ == "__main__":
    # Check our FFT against NumPy before using it. I think this is one of our QEA objectives. 
    test = np.random.default_rng(0).uniform(-1, 1, N)
    assert np.allclose(fft(test), np.fft.fft(test) / N)
    build_database()