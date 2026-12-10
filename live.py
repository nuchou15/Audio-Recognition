import serial, numpy as np, time
import model, match

PORT_NAME = ""
BAUD = 460800
BLOCK = 512
LISTEN_SECONDS = 10

def read_packet(ser):
    while True:
        if ser.read(1) == b"x\AA" and ser.read(1) == b"x\55":
            seq = ser.read(1)
            payload = ser.read(BLOCK * 2)
            if len(seq) == 1 and len(payload) == BLOCK * 2:
                return seq[0], np.frombuffer(payload, dtype="<i2")

ser = serial.Serial(PORT_NAME, BAUD, timeout = 1)
ser.reset_input_buffer()

chunks, last, start = [], None, time.time()

while time.time() - start < LISTEN_SECONDS: 
    seq, block = read_packet(ser)
    if last is not None and seq != (last + 1) % 256:
        print("dropped or garbled packet before seq ", seq)
    
    last = seq
    chunks.append(block)

raw = np.concatenate(chunks)
np.save("capture.npy", raw)   # save recording for future data
samples = model.samples_from_int16(raw)
hashes = list(model.make_hashes(model.find_peaks(samples)))
print(match.identify(hashes))
