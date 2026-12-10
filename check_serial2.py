import time
import numpy as np
import serial

ser = serial.Serial("/dev/ttyUSB0", 921600, timeout=3)
time.sleep(2)
ser.reset_input_buffer()
data = ser.read(4200)          # a bit over four packets
ser.close()
print(len(data), "bytes")

idx = [i for i in range(len(data) - 2) if data[i] == 0xAA and data[i + 1] == 0x55]
print("AA 55 at offsets:", idx)
print("gaps (expect 1027):", np.diff(idx))
print("seq bytes:", [data[i + 2] for i in idx])

if idx and idx[0] + 3 + 1024 <= len(data):
    s = np.frombuffer(data[idx[0] + 3: idx[0] + 3 + 1024], dtype="<i2")
    print("samples: min", s.min(), "max", s.max(), "mean", round(s.mean(), 1))
    print("distinct values:", len(set(s.tolist())), "of", len(s))
    print("first 30:", s[:30].tolist())
