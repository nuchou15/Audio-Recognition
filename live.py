import serial, numpy as np, time
import model, matcher
import sqlite3

PORT_NAME = "/dev/ttyUSB0"
BAUD = 921600
BLOCK = 512
LISTEN_SECONDS = 10

def read_packet(ser):
    while True:
        if ser.read(1) == b"\xAA" and ser.read(1) == b"\x55":
            seq = ser.read(1)
            payload = ser.read(BLOCK * 2)
            if len(seq) == 1 and len(payload) == BLOCK * 2:
                return seq[0], np.frombuffer(payload, dtype="<i2")

def main(): 
    ser = serial.Serial(PORT_NAME, BAUD, timeout = 1)
    time.sleep(2)
    ser.reset_input_buffer()

    chunks, last, start = [], None, time.time()

    while time.time() - start < LISTEN_SECONDS: 
        seq, block = read_packet(ser)
        if last is not None and seq != (last + 1) % 256:
            print("dropped or garbled packet before seq ", seq)
        
        last = seq
        chunks.append(block)
    ser.close()

    raw = np.concatenate(chunks)
    np.save("capture.npy", raw)   # save recording for future data
    samples = model.samples_from_int16(raw)

    db = sqlite3.connect(matcher.BASE / "songs.db")
    ranked, total = matcher.rank_songs(samples, db)

    if not ranked:
        print("No hashes matched anything")
        return
    for song_id, n, off in ranked[:3]:
        print(f"  {matcher.title_of(db, song_id)}: {n} aligned hashes "
              f"({100 * n / total:.1f}% of clip), "
              f"offset {off * model.INCREMENT / model.FS:.1f} s")

if __name__ == "__main__":
    main()
